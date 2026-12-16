/**
 * 连接参数。
 *
 * 单独抽成一个类，而不是让 `connect()` 接八个位置参数：调用点一旦写成
 * `connect(host, port, 5000, false, 'user', 'pwd')`，就没人能看出第四位是什么，
 * 而密码和超时被写反时又不会报错——只是会连不上或认证失败。
 */

/** 自动协商：先试 RESP3，服务端不支持则回落 RESP2。 */
export const RESP_AUTO: string = 'auto';
export const RESP2: string = '2';
export const RESP3: string = '3';

/**
 * 规整 PEM：单行粘贴的证书按 64 字符折行，多行保持原样。
 * 空串和无法识别的文本原样返回，交给 TLS 层报错。
 */
export function normalizePem(pem: string): string {
  const text: string = pem.trim();
  if (text.length === 0 || text.indexOf('\n') >= 0) {
    return text;
  }
  const begin: string = '-----BEGIN CERTIFICATE-----';
  const end: string = '-----END CERTIFICATE-----';
  if (!text.startsWith(begin) || !text.endsWith(end)) {
    return text;
  }
  const body: string = text.substring(begin.length, text.length - end.length)
    .replace(/\s+/g, '');
  const parts: string[] = [];
  for (let i: number = 0; i < body.length; i += 64) {
    parts.push(body.substring(i, i + 64));
  }
  return begin + '\n' + parts.join('\n') + '\n' + end;
}

export class ConnectionOptions {
  host: string;
  port: number;
  /** 是否走 TLS（`rediss://`）。 */
  tls: boolean = false;
  /** 自定义 CA（PEM）；为空时使用系统 CA。仅 TLS 生效。 */
  caPem: string = '';
  /** ACL 用户名；留空表示使用旧式 `AUTH <password>`。 */
  username: string = '';
  password: string = '';
  /** 连接建立后要切换到的库号。 */
  db: number = 0;
  respMode: string = RESP_AUTO;
  /** `CLIENT SETNAME` 的名字，便于在服务端 `CLIENT LIST` 里认出本应用。 */
  clientName: string = 'reddy';
  connectTimeoutMs: number = 8000;
  commandTimeoutMs: number = 5000;
  /** `standalone` / `sentinel` / `cluster`。拓扑决定由谁来解释 host:port。 */
  topology: string = 'standalone';
  /** Sentinel 下被监控的 master 名称；其他拓扑留空。 */
  masterName: string = '';
  /**
   * 断线是否自动重连。
   *
   * 默认开启：交互式工具最常见的场景是笔记本合盖／切网，用户不希望每次都回来点一次「连接」。
   * 但「只读排障」这种会话可以关掉它，避免后台重连把本来已经结束的排查搅乱。
   */
  autoReconnect: boolean = true;
  reconnectMaxAttempts: number = 10;

  constructor(host: string, port: number) {
    this.host = host;
    this.port = port;
  }

  hasPassword(): boolean {
    return this.password.length > 0;
  }

  isSentinel(): boolean {
    return this.topology === 'sentinel';
  }

  /** `AUTH` 参数：有用户名走 ACL 形式，否则走旧式单密码形式。 */
  authArgs(): string[] {
    if (this.username.length > 0) {
      return ['AUTH', this.username, this.password];
    }
    return ['AUTH', this.password];
  }

  /**
   * `HELLO` 参数，有凭据时内联 `AUTH`。
   *
   * 内联而不是「先 AUTH 再 HELLO」：省一次往返，而且避免出现
   * 「认证成功但 HELLO 失败」这种只完成一半的中间状态。
   */
  helloArgs(): string[] {
    const args: string[] = ['HELLO', RESP3];
    if (this.hasPassword()) {
      args.push('AUTH');
      args.push(this.username.length > 0 ? this.username : 'default');
      args.push(this.password);
    }
    if (this.clientName.length > 0) {
      args.push('SETNAME');
      args.push(this.clientName);
    }
    return args;
  }

  /**
   * 用于状态栏、日志与诊断信息的描述文本。
   *
   * 刻意不拼接密码，也不拼接用户名以外的凭据：这个方法会被直接显示在界面上
   * 并可能被用户复制进问题反馈，任何一次「顺手把 password 也带上」都是事故。
   */
  describe(): string {
    if (this.isSentinel()) {
      const user2: string = this.username.length > 0 ? this.username + '@' : '';
      return 'sentinel://' + user2 + this.host + ':' + this.port.toString() +
        '/' + this.masterName + '/' + this.db.toString();
    }
    const scheme: string = this.tls ? 'rediss://' : 'redis://';
    const user: string = this.username.length > 0 ? this.username + '@' : '';
    return scheme + user + this.host + ':' + this.port.toString() + '/' + this.db.toString();
  }
}

/**
 * 复制一份连接参数。
 *
 * 必须复制而不是共享引用：重连、Sentinel 切换主节点、切库都会改 host/port/db，
 * 一旦改在共享对象上，用户「取消重连」后配置就永久变成了那个临时地址。
 */
export function cloneOptions(source: ConnectionOptions): ConnectionOptions {
  const copy: ConnectionOptions = new ConnectionOptions(source.host, source.port);
  copy.tls = source.tls;
  copy.caPem = source.caPem;
  copy.username = source.username;
  copy.password = source.password;
  copy.db = source.db;
  copy.respMode = source.respMode;
  copy.clientName = source.clientName;
  copy.connectTimeoutMs = source.connectTimeoutMs;
  copy.commandTimeoutMs = source.commandTimeoutMs;
  copy.topology = source.topology;
  copy.masterName = source.masterName;
  copy.autoReconnect = source.autoReconnect;
  copy.reconnectMaxAttempts = source.reconnectMaxAttempts;
  return copy;
}
