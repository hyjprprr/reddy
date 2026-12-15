import {
  cjInteropArrayValue, cjInteropBoolValue, cjInteropBytesValue, cjRedisPingValue, cjRedisTlsPingValue,
  cjSessionCloseValue, cjSessionExecuteValue, cjSessionOpenValue,
  cjSessionReadValueValue, cjSessionScanPageValue, cjSessionSetReadOnlyValue, cjSessionStateValue,
  cjSubAwaitValue, cjSubCloseValue, cjSubOpenCallbackValue, cjSubOpenPatternValue, cjSubOpenValue,
  CangjieCommandReply, CangjieScanReply, CangjieSessionState, CangjieSubMessage, CangjieValueReply
} from '../../cj/CangjieBridge';

/**
 * 仓颉数据通道的连通性探针。
 *
 * 与 ArkTS 侧的 `RedisConnection` 完全独立：这里每次调用都会新建一条
 * 仓颉 `redis-sdk` 连接，完成握手与 PING 后立即关闭，因此可以安全地
 * 用在诊断页，不会影响当前会话的库号、订阅与认证状态。
 */
export class CangjieProbeResult {
  readonly ok: boolean;
  readonly detail: string;

  constructor(ok: boolean, detail: string) {
    this.ok = ok;
    this.detail = detail;
  }
}

function parseReply(raw: string): CangjieProbeResult {
  if (raw.startsWith('ping=')) {
    return new CangjieProbeResult(true, raw);
  }
  return new CangjieProbeResult(false, raw.length > 0 ? raw : 'empty reply');
}

/** 明文连接：`AUTH` 与 `PING` 由仓颉 `redis-sdk` 完成。 */
export function cangjiePing(host: string, port: number, password: string): CangjieProbeResult {
  if (host.length === 0 || port <= 0) {
    return new CangjieProbeResult(false, 'invalid host or port');
  }
  try {
    return parseReply(cjRedisPingValue(host, port, password));
  } catch (err) {
    return new CangjieProbeResult(false, (err as Error).message);
  }
}

function verifyTypeMapping(): string {
  const boolOk: boolean = cjInteropBoolValue(true) === true;
  const input: string[] = ['alpha', 'beta', '3'];
  const output: string[] = cjInteropArrayValue(input);
  let arrayOk: boolean = output.length === input.length;
  for (let index: number = 0; index < input.length; index++) {
    if (output[index] !== input[index]) {
      arrayOk = false;
      break;
    }
  }
  const buffer: ArrayBuffer = new ArrayBuffer(4);
  const view: Uint8Array = new Uint8Array(buffer);
  view[0] = 0;
  view[1] = 1;
  view[2] = 127;
  view[3] = 255;
  const echoed: Uint8Array = new Uint8Array(cjInteropBytesValue(buffer));
  let bytesOk: boolean = echoed.length === view.length;
  for (let index: number = 0; index < view.length; index++) {
    if (echoed[index] !== view[index]) {
      bytesOk = false;
      break;
    }
  }
  return (boolOk ? 'b' : '-') + (arrayOk ? 'a' : '-') + (bytesOk ? 'n' : '-');
}

let probeSeq: number = 0;

/**
 * 会话级探针：走仓颉侧的会话生命周期（open → execute → close），
 * 用于验证互操作桥的会话接口与命令执行通道。
 */
export async function cangjieSessionProbe(host: string, port: number, password: string): Promise<CangjieProbeResult> {
  if (host.length === 0 || port <= 0) {
    return new CangjieProbeResult(false, 'invalid host or port');
  }
  probeSeq++;
  const sessionId: string = 'diag-' + Date.now().toString() + '-' + probeSeq.toString();
  const open: CangjieSessionState = cjSessionOpenValue(sessionId, host, port, password, 0, 5000);
  if (!open.ok) {
    return new CangjieProbeResult(false, 'open[' + open.errorCode + '] ' + open.errorMessage);
  }
  try {
    const noArgs: string[] = [];
    const ping: CangjieCommandReply = cjSessionExecuteValue(sessionId, 'PING', noArgs, 5000);
    if (!ping.ok) {
      return new CangjieProbeResult(false, 'ping[' + ping.errorCode + '] ' + ping.errorMessage);
    }
    const size: CangjieCommandReply = cjSessionExecuteValue(sessionId, 'DBSIZE', noArgs, 5000);
    const sizeText: string = size.ok ? size.value : ('[' + size.errorCode + '] ' + size.errorMessage);
    const page: CangjieScanReply = cjSessionScanPageValue(sessionId, '0', 5, '', 5000);
    const scanText: string = page.ok ? page.keys.length.toString() : ('[' + page.errorCode + ']');
    let readText: string = 'none';
    if (page.ok && page.keys.length > 0) {
      const value: CangjieValueReply = cjSessionReadValueValue(sessionId, page.keys[0], '0', 5, 5000);
      readText = value.ok ? (value.type + ':' + value.values.length.toString()) :
        ('[' + value.errorCode + ']');
    }
    const raw: CangjieCommandReply = cjSessionExecuteValue(sessionId, 'LOLWUT', noArgs, 5000);
    const rawText: string = raw.ok ? 'ok' : raw.errorCode;
    cjSessionSetReadOnlyValue(sessionId, true);
    const blocked: CangjieCommandReply =
      cjSessionExecuteValue(sessionId, 'SET', ['reddy:cj:readonly', 'x'], 5000);
    cjSessionSetReadOnlyValue(sessionId, false);
    const guardText: string = blocked.ok ? 'unexpected-write' : blocked.errorCode;
    const state: CangjieSessionState = cjSessionStateValue(sessionId);
    const types: string = verifyTypeMapping();
    let pubsubText: string = 'skipped';
    let pubsubOk: boolean = true;
    const subId: string = sessionId + '-sub';
    const subChannel: string = 'reddy:cj:probe:pubsub';
    const sub: CangjieSessionState = cjSubOpenValue(subId, host, port, password, subChannel);
    if (sub.ok) {
      const pub: CangjieCommandReply =
        cjSessionExecuteValue(sessionId, 'PUBLISH', [subChannel, 'probe'], 3000);
      const got: CangjieSubMessage = cjSubAwaitValue(subId, 3000);
      pubsubText = got.ok ? 'ok' : got.errorCode;
      pubsubOk = pub.ok && got.ok;
      if (!pub.ok) {
        pubsubText = 'publish:' + pub.errorCode;
      }
      cjSubCloseValue(subId);
    } else {
      pubsubText = 'skipped:' + sub.errorCode;
    }
    let patternText: string = 'skipped';
    const patId: string = subId + '-pat';
    const patChannel: string = 'reddy:cj:probe:pattern';
    const pat: CangjieSessionState =
      cjSubOpenPatternValue(patId, host, port, password, 'reddy:cj:probe:pat*');
    if (pat.ok) {
      const pub2: CangjieCommandReply =
        cjSessionExecuteValue(sessionId, 'PUBLISH', [patChannel, 'p'], 3000);
      const got2: CangjieSubMessage = cjSubAwaitValue(patId, 3000);
      patternText = got2.ok ? 'ok' : got2.errorCode;
      pubsubOk = pubsubOk && pub2.ok && got2.ok;
      cjSubCloseValue(patId);
    } else {
      patternText = 'skipped:' + pat.errorCode;
    }
    let pushText: string = 'skipped';
    const pushId: string = subId + '-push';
    const pushChannel: string = 'reddy:cj:probe:push';
    let pushed: number = 0;
    const push: CangjieSessionState = cjSubOpenCallbackValue(pushId, host, port, password, pushChannel,
      (kind: string, channel: string, message: string) => {
        if (channel === pushChannel && message === 'pushed') {
          pushed += 1;
        }
      });
    if (push.ok) {
      cjSessionExecuteValue(sessionId, 'PUBLISH', [pushChannel, 'pushed'], 3000);
      await new Promise<void>((resolve: (value: void) => void) => {
        setTimeout(() => resolve(), 1000);
      });
      pushText = pushed > 0 ? 'ok' : 'missing';
      if (pushed <= 0) {
        pubsubOk = false;
      }
      cjSubCloseValue(pushId);
    } else {
      pushText = 'skipped:' + push.errorCode;
    }
    const mute: CangjieCommandReply =
      cjSessionExecuteValue(sessionId, 'MOCK', ['SILENT', '1200', 'PING'], 1000);
    let timeoutText: string = 'n/a';
    let timeoutOk: boolean = true;
    if (mute.ok) {
      const slow: CangjieCommandReply = cjSessionExecuteValue(sessionId, 'PING', noArgs, 300);
      timeoutText = slow.ok ? 'unexpected' : slow.errorCode;
      timeoutOk = !slow.ok && slow.errorCode === 'timeout';
    }
    const detail: string = 'ping=' + ping.value + ' dbsize=' + sizeText + ' scan=' + scanText +
      ' read=' + readText + ' raw=' + rawText + ' guard=' + guardText + ' types=' + types +
      ' timeout=' + timeoutText + ' pubsub=' + pubsubText + ' pattern=' + patternText + ' push=' + pushText + ' session=' + state.state;
    return new CangjieProbeResult(types === 'ban' && timeoutOk && pubsubOk, detail);
  } finally {
    cjSessionCloseValue(sessionId);
  }
}

/** TLS 连接：使用调用方提供的 CA PEM 校验服务端证书。 */
export function cangjieTlsPing(host: string, port: number, verifyName: string, caPem: string,
  password: string): CangjieProbeResult {
  if (host.length === 0 || port <= 0 || caPem.length === 0) {
    return new CangjieProbeResult(false, 'invalid host, port or CA');
  }
  try {
    return parseReply(cjRedisTlsPingValue(host, port, verifyName, caPem, password));
  } catch (err) {
    return new CangjieProbeResult(false, (err as Error).message);
  }
}
