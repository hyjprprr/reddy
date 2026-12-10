import {
  RespValue, RespErrorReply, RespSimple, RespBulk, RespInteger, RespMap, RespArray
} from '../../protocol/resp/RespValue.ts';
import { RespMapEntry } from '../../protocol/resp/RespValue.ts';
import { ConnectionOptions, RESP2, RESP3 } from './ConnectionOptions.ts';

/**
 * 连接握手：协议协商 + 认证 + 选库。
 *
 * 这段逻辑之所以独立于 `RedisConnection`，是因为它的正确性完全取决于
 * 「服务端返回了哪一条错误」，而错误分类是纯判断。把它做成 `exec` 注入的纯函数，
 * 就能在 Node 里用假服务端覆盖十几种真实世界的错误组合（Redis 5、requirepass、
 * ACL、无密码却给了密码……），不必为每种情况启动一个实例。
 *
 * 顺序很关键：先 HELLO 再 AUTH。反过来做的话，如果服务端根本没设密码，
 * `AUTH` 会返回「no password is set」，把「连接成功」误判成「认证失败」。
 */

/**
 * 执行一条命令的最小接口。
 *
 * 调用处统一写成 `const pending: Promise<RespValue> = exec(...); await pending;`。
 * 静态检查（code-linter 的 `await-thenable`）看不清函数类型别名的返回值，
 * 直接 `await exec(...)` 会被判成「await 了非 Promise」，显式标注可消除这条误报。
 */
export type HandshakeExecutor = (args: string[]) => Promise<RespValue>;

export const ERR_AUTH_REQUIRED: string = 'auth_required';
export const ERR_AUTH_FAILED: string = 'auth_failed';
export const ERR_SELECT_FAILED: string = 'select_failed';
export const ERR_PROTOCOL: string = 'protocol';

/** 带分类码的握手错误：界面据此决定是弹密码框、提示版本过低，还是显示服务端原文。 */
export class HandshakeError extends Error {
  readonly code: string;

  constructor(code: string, message: string) {
    super(message);
    this.code = code;
  }
}

export class HandshakeResult {
  /** `'3'` 或 `'2'`，即实际生效的 RESP 版本。 */
  readonly protocol: string;
  readonly serverVersion: string;
  readonly authenticated: boolean;
  readonly db: number;
  /** 协商过程中值得告知用户的事实（回落原因等），非错误。 */
  readonly notes: string[];

  constructor(protocol: string, serverVersion: string, authenticated: boolean, db: number, notes: string[]) {
    this.protocol = protocol;
    this.serverVersion = serverVersion;
    this.authenticated = authenticated;
    this.db = db;
    this.notes = notes;
  }

  describe(): string {
    const parts: string[] = ['RESP' + this.protocol];
    if (this.serverVersion.length > 0) {
      parts.push('Redis ' + this.serverVersion);
    }
    if (this.authenticated) {
      parts.push('已认证');
    }
    parts.push('db' + this.db.toString());
    let text: string = parts.join(' · ');
    if (this.notes.length > 0) {
      text = text + '（' + this.notes.join('；') + '）';
    }
    return text;
  }
}

export async function performHandshake(options: ConnectionOptions,
  exec: HandshakeExecutor): Promise<HandshakeResult> {
  const notes: string[] = [];
  let protocol: string = RESP2;
  let authenticated: boolean = false;
  let serverVersion: string = '';

  if (options.respMode === RESP2) {
    notes.push('按配置固定为 RESP2');
  } else {
    const helloPending: Promise<RespValue> = exec(options.helloArgs());
    const hello: RespValue = await helloPending;
    if (hello instanceof RespErrorReply) {
      const message: string = hello.message;
      if (isNoPasswordSet(message)) {
        throw new HandshakeError(ERR_AUTH_FAILED, '服务端未启用密码，但连接配置提供了密码');
      }
      if (isWrongPass(message)) {
        throw new HandshakeError(ERR_AUTH_FAILED, '认证失败：' + message);
      }
      if (isNoAuth(message)) {
        // 服务端要求先登录才能协商协议：先认证，再重试一次 HELLO
        await authenticate(options, exec);
        authenticated = true;
        const retryPending: Promise<RespValue> = exec(helloArgsWithoutAuth(options));
        const retry: RespValue = await retryPending;
        if (!(retry instanceof RespErrorReply)) {
          protocol = RESP3;
          serverVersion = readField(retry, 'version');
        } else if (isNoProto(retry.message) || isUnknownCommand(retry.message)) {
          protocol = RESP2;
          notes.push('已认证，但该服务端不支持 RESP3');
        } else {
          throw new HandshakeError(ERR_PROTOCOL, 'HELLO 重试失败：' + retry.message);
        }
      } else if (isUnknownCommand(message)) {
        protocol = RESP2;
        notes.push('服务端无 HELLO 命令（低于 6.0），回落 RESP2');
      } else if (isNoProto(message)) {
        protocol = RESP2;
        notes.push('服务端不支持 RESP3，回落 RESP2');
      } else {
        throw new HandshakeError(ERR_PROTOCOL, 'HELLO 握手失败：' + message);
      }
    } else {
      protocol = RESP3;
      serverVersion = readField(hello, 'version');
      // 凭据是内联在 HELLO 里的，成功即等于已认证；不置位会再发一次 AUTH，
      // 而「服务端无密码却给了密码」的实例会因此报错——连接明明已经可用。
      authenticated = options.hasPassword();
    }

    if (options.respMode === RESP3 && protocol !== RESP3) {
      throw new HandshakeError(ERR_PROTOCOL, '该服务端不支持 RESP3，但连接配置要求 RESP3');
    }
  }

  if (!authenticated) {
    if (options.hasPassword()) {
      await authenticate(options, exec);
      authenticated = true;
    } else if (protocol === RESP2) {
      // 仅在回落 RESP2 时探测：HELLO 3 成功本身已经证明服务端接受了这条未认证的连接，
      // 再发 PING 只会白白多一次往返。而 RESP2 路径没有等价证据（Redis 5 的 HELLO
      // 不可用），必须探一次——否则用户会以为连上了，直到点开第一个键才看到 NOAUTH。
      const probePending: Promise<RespValue> = exec(['PING']);
      const probe: RespValue = await probePending;
      if (probe instanceof RespErrorReply) {
        if (isNoAuth(probe.message)) {
          throw new HandshakeError(ERR_AUTH_REQUIRED, '该实例要求认证，请填写密码');
        }
        throw new HandshakeError(ERR_PROTOCOL, '连通性校验失败：' + probe.message);
      }
    }
  }

  if (options.db !== 0) {
    const selectPending: Promise<RespValue> = exec(['SELECT', options.db.toString()]);
    const selected: RespValue = await selectPending;
    if (selected instanceof RespErrorReply) {
      throw new HandshakeError(ERR_SELECT_FAILED,
        'SELECT ' + options.db.toString() + ' 失败：' + selected.message);
    }
  }

  return new HandshakeResult(protocol, serverVersion, authenticated, options.db, notes);
}

/** 建立连接后的第一条命令，单独导出便于测试断言「认证信息内联在 HELLO 里」。 */
export function helloArgsWithoutAuth(options: ConnectionOptions): string[] {
  const args: string[] = ['HELLO', RESP3];
  if (options.clientName.length > 0) {
    args.push('SETNAME');
    args.push(options.clientName);
  }
  return args;
}

async function authenticate(options: ConnectionOptions, exec: HandshakeExecutor): Promise<void> {
  if (!options.hasPassword()) {
    throw new HandshakeError(ERR_AUTH_REQUIRED, '该实例要求认证，请填写密码');
  }
  const authPending: Promise<RespValue> = exec(options.authArgs());
  const reply: RespValue = await authPending;
  if (!(reply instanceof RespErrorReply)) {
    return;
  }
  const message: string = reply.message;
  if (isNoPasswordSet(message)) {
    throw new HandshakeError(ERR_AUTH_FAILED, '服务端未启用密码，但连接配置提供了密码');
  }
  throw new HandshakeError(ERR_AUTH_FAILED, '认证失败：' + message);
}

/** 从 `HELLO` 回复里取字段。RESP3 是映射，RESP2 是扁平的键值数组，两种都要认。 */
function readField(reply: RespValue, name: string): string {
  if (reply instanceof RespMap) {
    const entries: RespMapEntry[] = reply.entries;
    for (let i: number = 0; i < entries.length; i++) {
      if (textOf(entries[i].key) === name) {
        return textOf(entries[i].value);
      }
    }
    return '';
  }
  if (reply instanceof RespArray) {
    const items: RespValue[] = reply.items;
    for (let i: number = 0; i + 1 < items.length; i += 2) {
      if (textOf(items[i]) === name) {
        return textOf(items[i + 1]);
      }
    }
  }
  return '';
}

function textOf(value: RespValue): string {
  if (value instanceof RespBulk) {
    return value.text();
  }
  if (value instanceof RespSimple) {
    return value.text;
  }
  if (value instanceof RespInteger) {
    return value.raw;
  }
  return '';
}

// ---- 错误分类：只认服务端原文里的特征串，不猜状态码 ----

function upper(text: string): string {
  return text.toUpperCase();
}

function isNoAuth(message: string): boolean {
  return upper(message).indexOf('NOAUTH') >= 0;
}

function isWrongPass(message: string): boolean {
  const text: string = upper(message);
  return text.indexOf('WRONGPASS') >= 0 || text.indexOf('INVALID USERNAME-PASSWORD') >= 0;
}

/** 服务端根本没设密码，客户端却发了 AUTH / HELLO AUTH。 */
function isNoPasswordSet(message: string): boolean {
  const text: string = upper(message);
  return text.indexOf('NO PASSWORD IS SET') >= 0 ||
    text.indexOf('WITHOUT ANY PASSWORD') >= 0 ||
    text.indexOf("DID YOU MEAN AUTH") >= 0;
}

function isUnknownCommand(message: string): boolean {
  return upper(message).indexOf('UNKNOWN COMMAND') >= 0;
}

function isNoProto(message: string): boolean {
  return upper(message).indexOf('NOPROTO') >= 0;
}
