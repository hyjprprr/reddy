import {
  cjInteropArrayValue, cjInteropBoolValue, cjInteropBytesValue, cjRedisPingValue, cjRedisTlsPingValue,
  cjSessionCloseValue, cjSessionDrainStatesValue, cjSessionExecuteValue, cjSessionOpenValue,
  cjSessionReadValueValue, cjSessionScanPageValue, cjSessionSetReadOnlyValue,
  cjSessionStateValue,
  cjSubAwaitValue, cjSubCloseValue, cjSubOpenCallbackValue, cjSubOpenPatternValue, cjSubOpenValue,
  CangjieCommandReply, CangjieScanReply, CangjieSessionEventItem, CangjieSessionState, CangjieSubMessage,
  CangjieValueReply
} from '../../cj/CangjieBridge';

/**
 * 仓颉数据通道的连通性探针。
 *
 * 与 ArkTS 侧的 `CangjieSession` 完全独立：这里每次调用都会新建一条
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

function hasState(states: string[], wanted: string): boolean {
  for (let index: number = 0; index < states.length; index++) {
    if (states[index] === wanted) {
      return true;
    }
  }
  return false;
}

function appendStates(target: string[], drained: CangjieSessionEventItem[]): void {
  for (let index: number = 0; index < drained.length; index++) {
    target.push(drained[index].state);
  }
}

function statesText(states: string[]): string {
  let text: string = '';
  for (let index: number = 0; index < states.length; index++) {
    text = index === 0 ? states[index] : text + '>' + states[index];
  }
  return text.length === 0 ? 'none' : text;
}

function delay(ms: number): Promise<void> {
  return new Promise<void>((resolve: (value: void) => void) => {
    setTimeout(() => resolve(), ms);
  });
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
  const states: string[] = [];
  // 回调随 open 传入：否则「连接中」事件在回调挂上之前就已经发生。
  const open: CangjieSessionState = cjSessionOpenValue(sessionId, host, port, password, 0, 5000,
    (state: string, code: string, message: string): void => {
      states.push(state);
    });
  if (!open.ok) {
    appendStates(states, cjSessionDrainStatesValue(sessionId));
    const failedText: string = hasState(states, 'failed') ? 'ok' : 'missing';
    return new CangjieProbeResult(false,
      'open[' + open.errorCode + '] ' + open.errorMessage + ' states=' + statesText(states) +
        ' failedEvent=' + failedText);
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
      await delay(2000);
      pushText = pushed > 0 ? 'ok' : 'missing';
      if (pushed <= 0) {
        pubsubOk = false;
      }
      cjSubCloseValue(pushId);
    } else {
      pushText = 'skipped:' + push.errorCode;
    }

    // SCAN 增量：两页之间插入另一条命令，验证游标不会阻塞会话上的其他命令。
    let scanConcText: string = 'skip';
    let scanConcOk: boolean = true;
    const firstPage: CangjieScanReply = cjSessionScanPageValue(sessionId, '0', 2, '', 5000);
    if (firstPage.ok) {
      const interleaved: CangjieCommandReply = cjSessionExecuteValue(sessionId, 'PING', noArgs, 5000);
      const secondPage: CangjieScanReply = cjSessionScanPageValue(sessionId, firstPage.cursor, 2, '', 5000);
      scanConcOk = interleaved.ok && secondPage.ok;
      scanConcText = scanConcOk ? 'ok' : 'bad';
    } else {
      scanConcText = 'skip:' + firstPage.errorCode;
    }

    // 逻辑库切换：在 db15 写入探针键并读回，验证后续命令确实作用于新库。
    let selectText: string = 'skip';
    let selectOk: boolean = true;
    const probeKey: string = 'reddy:cj:probe:db';
    const token: string = 'probe-' + Date.now().toString();
    const sel: CangjieCommandReply = cjSessionExecuteValue(sessionId, 'SELECT', ['15'], 5000);
    if (sel.ok) {
      try {
        const wrote: CangjieCommandReply = cjSessionExecuteValue(sessionId, 'SET', [probeKey, token], 5000);
        const readBack: CangjieCommandReply = cjSessionExecuteValue(sessionId, 'GET', [probeKey], 5000);
        const removed: CangjieCommandReply = cjSessionExecuteValue(sessionId, 'DEL', [probeKey], 5000);
        selectOk = wrote.ok && readBack.ok && readBack.value === token && removed.ok;
        selectText = selectOk ? 'ok' : 'bad';
      } finally {
        cjSessionExecuteValue(sessionId, 'SELECT', ['0'], 5000);
      }
    } else {
      selectText = 'skip:' + sel.errorCode;
    }

    // 超时：用 CLIENT PAUSE 让服务端暂缓响应，另开一条会话验证短超时返回错误，
    // 主会话在暂停结束后仍可用。集群不支持 SELECT/PAUSE 时按 skip 记录。
    let timeoutText: string = 'skip';
    let timeoutOk: boolean = true;
    const timeoutId: string = sessionId + '-to';
    const timeoutOpen: CangjieSessionState = cjSessionOpenValue(timeoutId, host, port, password, 0, 5000);
    if (timeoutOpen.ok) {
      const pause: CangjieCommandReply = cjSessionExecuteValue(sessionId, 'CLIENT', ['PAUSE', '900'], 5000);
      if (pause.ok) {
        const slow: CangjieCommandReply = cjSessionExecuteValue(timeoutId, 'PING', noArgs, 300);
        timeoutText = slow.ok ? 'unexpected' : slow.errorCode;
        timeoutOk = !slow.ok && slow.errorCode === 'timeout';
        cjSessionCloseValue(timeoutId);
        await delay(1200);
        const resume: CangjieCommandReply = cjSessionExecuteValue(sessionId, 'PING', noArgs, 5000);
        if (!resume.ok) {
          timeoutOk = false;
          timeoutText = timeoutText + '/after-' + resume.errorCode;
        }
      } else {
        timeoutText = 'skip:' + pause.errorCode;
        cjSessionCloseValue(timeoutId);
      }
    } else {
      timeoutText = 'skip:' + timeoutOpen.errorCode;
    }

    cjSessionCloseValue(sessionId);
    await delay(120);
    appendStates(states, cjSessionDrainStatesValue(sessionId));
    const stateOk: boolean = hasState(states, 'connecting') && hasState(states, 'connected') &&
      hasState(states, 'idle');

    const detail: string = 'ping=' + ping.value + ' dbsize=' + sizeText + ' scan=' + scanText +
      ' read=' + readText + ' raw=' + rawText + ' guard=' + guardText + ' types=' + types +
      ' timeout=' + timeoutText + ' pubsub=' + pubsubText + ' pattern=' + patternText + ' push=' + pushText +
      ' states=' + statesText(states) + ' scanConc=' + scanConcText + ' select=' + selectText +
      ' session=' + state.state;
    return new CangjieProbeResult(types === 'ban' && timeoutOk && pubsubOk && stateOk && scanConcOk && selectOk,
      detail);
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
