import { fileIo as fs } from '@kit.CoreFileKit';
import { common, Want } from '@kit.AbilityKit';
import { hilog } from '@kit.PerformanceAnalysisKit';
import { util } from '@kit.ArkTS';
import { cangjieSessionProbe, cangjieTlsPing, CangjieProbeResult } from '../service/session/CangjieProbe';
import { CangjieSession } from '../service/session/CangjieSession';
import { ConnectionOptions } from '../service/session/ConnectionOptions';
import { replyText } from '../domain/resp/ReplyText';
import { RespValue } from '../domain/resp/RespValue';
import {
  cjSubAwaitValue, cjSubCloseValue, cjSubCreateModeValue, cjSubCreateValue, cjSubSubscribeValue,
  CangjieSessionState, CangjieSubMessage, cjAsyncBeginValue, cjAsyncSetCallbackValue
} from './CangjieBridge';

const DOMAIN = 0x0000;
const TAG = 'cjProbe';

/**
 * 引擎集成测试的启动契约。
 *
 * `tools/verify-engine-integration.mjs` 用 `aa start --ps cjProbe 1 --ps cjHost ...
 * --ps cjPort ...` 拉起应用，应用跑一遍会话自检并把 JSON 报告写到沙箱，
 * 脚本再经 hdc 取回报告做断言。这样集成测试不依赖界面元素，也不读 mock 服务端。
 */
export interface CangjieProbeReport {
  ok: boolean;
  host: string;
  port: number;
  detail: string;
  path: string;
}

function paramText(want: Want, key: string): string {
  const params: Record<string, Object> | undefined = want.parameters;
  if (params === undefined) {
    return '';
  }
  const value: Object | undefined = params[key];
  return value === undefined ? '' : String(value);
}

export function isIntegrationRequest(want: Want): boolean {
  return paramText(want, 'cjProbe') === '1';
}

function parsePortText(raw: string): number {
  if (raw.length === 0) {
    return 0;
  }
  const value: number = Number(raw);
  if (isNaN(value) || value <= 0 || value > 65535) {
    return 0;
  }
  return Math.floor(value);
}

function writeReport(ctx: common.UIAbilityContext, report: CangjieProbeReport): void {
  const path: string = ctx.filesDir + '/cj-probe.json';
  try {
    const file: fs.File = fs.openSync(path, fs.OpenMode.CREATE | fs.OpenMode.READ_WRITE | fs.OpenMode.TRUNC);
    fs.writeSync(file.fd, JSON.stringify(report));
    fs.closeSync(file);
  } catch (err) {
    hilog.error(DOMAIN, TAG, 'report write failed: %{public}s', (err as Error).message);
  }
}

/** 按 Want 参数跑一次引擎自检；结果同时写沙箱文件与 hilog。 */
function decodeBase64Text(text: string): string {
  if (text.length === 0) {
    return '';
  }
  try {
    const bytes: Uint8Array = new util.Base64Helper().decodeSync(text);
    const decoder: util.TextDecoder = util.TextDecoder.create('utf-8');
    return decoder.decodeToString(bytes);
  } catch (err) {
    return '';
  }
}

/** 走 UI 同款 CangjieSession：连接、类型化命令、全量 SCAN、切库/集群/哨兵路由。 */
async function runSessionSmoke(host: string, port: number, password: string, topology: string,
  masterName: string, probeKey: string): Promise<string> {
  const options: ConnectionOptions = new ConnectionOptions(host, port);
  options.password = password;
  options.connectTimeoutMs = 5000;
  options.topology = topology;
  options.masterName = masterName;
  const session: CangjieSession = new CangjieSession(topology);
  try {
    await session.connectWith(options);
    const ping: string = await session.ping(5000);
    const keys: string[] = await session.scanAllKeys('', 5000);
    let extra: string = '';
    if (topology === 'cluster') {
      const info: RespValue = await session.execute(['CLUSTER', 'INFO'], 5000);
      const state: string = replyText(info).includes('cluster_state:ok') ? 'ok' : 'bad';
      extra = ',state:' + state;
      if (probeKey.length > 0) {
        const got: RespValue = await session.execute(['GET', probeKey], 5000);
        extra = extra + ',get:' + replyText(got);
      }
    } else if (topology === 'sentinel') {
      const info: RespValue = await session.execute(['INFO', 'replication'], 5000);
      const role: string = replyText(info).includes('role:master') ? 'master' : 'other';
      await session.execute(['SET', 'ui:sentinel:smoke', 'v-sentinel'], 5000);
      const got: RespValue = await session.execute(['GET', 'ui:sentinel:smoke'], 5000);
      await session.execute(['DEL', 'ui:sentinel:smoke'], 5000);
      extra = ',role:' + role + ',get:' + replyText(got);
    } else {
      const size: RespValue = await session.execute(['DBSIZE'], 5000);
      const router = session.getRouter();
      await router.execute(['SELECT', '2'], 5000);
      const db: number = router.currentDb();
      await router.execute(['SELECT', '0'], 5000);
      extra = ',dbsize:' + replyText(size) + ',db:' + db.toString();
    }
    return 'ping:' + ping + ',keys:' + keys.length.toString() + extra;
  } finally {
    await session.close();
  }
}

function delay(ms: number): Promise<void> {
  return new Promise<void>((resolve: (value: void) => void) => {
    setTimeout(() => resolve(), ms);
  });
}

/** W0 原型：5000 次异步请求，校验主线程回调不丢失、不重复。 */
const ASYNC_TOTAL: number = 5000;

async function runAsyncCheck(): Promise<string> {
  const seen: Set<string> = new Set<string>();
  let received: number = 0;
  let duplicated: number = 0;
  cjAsyncSetCallbackValue((requestId: string, result: string): void => {
    received = received + 1;
    if (seen.has(requestId)) {
      duplicated = duplicated + 1;
    } else {
      seen.add(requestId);
    }
    if (result.length === 0) {
      duplicated = duplicated + 1;
    }
  });
  for (let i: number = 0; i < ASYNC_TOTAL; i++) {
    cjAsyncBeginValue('req-' + i.toString(), 'p');
  }
  const deadline: number = Date.now() + 15000;
  while (Date.now() < deadline && received < ASYNC_TOTAL) {
    await delay(50);
  }
  return 'async=sent:' + ASYNC_TOTAL.toString() + ',recv:' + received.toString() +
    ',dup:' + duplicated.toString() + ',lost:' + (ASYNC_TOTAL - received).toString();
}

/** 三种拓扑的订阅冒烟：建订阅 → 发布 → 等主线程回调 → 退订。 */
async function runSubSmoke(topology: string, host: string, port: number, masterName: string,
  password: string): Promise<string> {
  const id: string = 'sub-smoke-' + Date.now().toString();
  const channel: string = 'ui:probe:' + topology;
  const payload: string = 'hello-' + topology;
  let received: string = '';
  const callback = (kind: string, ch: string, msg: string): void => {
    if (ch === channel) {
      received = msg;
    }
  };
  let state: CangjieSessionState;
  if (topology === 'standalone') {
    state = cjSubCreateValue(id, host, port, password, callback);
  } else {
    state = cjSubCreateModeValue(id, topology, host, port, masterName, password, callback);
  }
  if (!state.ok) {
    return 'sub=create-failed:' + state.errorCode;
  }
  const subscribed: CangjieSessionState = cjSubSubscribeValue(id, 'exact', channel);
  if (!subscribed.ok) {
    cjSubCloseValue(id);
    return 'sub=subscribe-failed:' + subscribed.errorCode;
  }
  // 哨兵订阅要等 master 订阅连接就绪；给订阅回执留出窗口再发布。
  await delay(600);
  const options: ConnectionOptions = new ConnectionOptions(host, port);
  options.password = password;
  options.connectTimeoutMs = 5000;
  options.topology = topology;
  options.masterName = masterName;
  const publisher: CangjieSession = new CangjieSession(topology);
  try {
    await publisher.connectWith(options);
    await publisher.execute(['PUBLISH', channel, payload], 5000);
    const deadline: number = Date.now() + 4000;
    while (Date.now() < deadline && received.length === 0) {
      await delay(100);
    }
    if (received.length === 0) {
      // 回调未命中时用拉取兜底，同时区分是投递问题还是回调问题。
      const queued: CangjieSubMessage = cjSubAwaitValue(id, 2000);
      if (queued.ok) {
        received = queued.message + '#pull';
      }
    }
  } catch (err) {
    return 'sub=publish-failed:' + (err as Error).message;
  } finally {
    await publisher.close();
    cjSubCloseValue(id);
  }
  const via: string = received.endsWith('#pull') ? '#pull' : '#callback';
  return 'sub=' + (received.replace('#pull', '') === payload ? 'ok' : 'missing') + ':' + channel + ':' +
    received + ':' + via;
}

export async function runIntegrationProbe(ctx: common.UIAbilityContext, want: Want): Promise<void> {
  const host: string = paramText(want, 'cjHost');
  const port: number = parsePortText(paramText(want, 'cjPort'));
  const password: string = paramText(want, 'cjPassword');
  const topology: string = paramText(want, 'cjTopology').length > 0
    ? paramText(want, 'cjTopology') : 'standalone';
  let result: CangjieProbeResult;
  const asyncOnly: boolean = paramText(want, 'cjAsyncProbe') === '1';
  if (host.length === 0 || port <= 0) {
    result = asyncOnly ? new CangjieProbeResult(true, 'async-only')
      : new CangjieProbeResult(false, 'missing cjHost/cjPort');
  } else if (topology !== 'standalone') {
    // 单机自检里的 SELECT/CLIENT PAUSE 不适用于集群；拓扑场景由下面的会话冒烟覆盖。
    result = new CangjieProbeResult(true, 'topology=' + topology);
  } else {
    result = await cangjieSessionProbe(host, port, password);
  }
  let ok: boolean = result.ok;
  let detail: string = result.detail;
  // 可选 TLS/SNI 校验：脚本传入 base64 CA 与域名，服务端用 SNI 命令回显实际收到的名称。
  const tlsPort: number = parsePortText(paramText(want, 'cjTlsPort'));
  const tlsName: string = paramText(want, 'cjTlsName');
  const tlsCa: string = decodeBase64Text(paramText(want, 'cjTlsCaB64'));
  if (tlsPort > 0 && tlsName.length > 0 && tlsCa.length > 0) {
    const tlsTarget: string = host.length > 0 ? host : '127.0.0.1';
    // TLS 测试端点通常无鉴权：独立密码参数，避免拿 Redis 密码去打 mock 服务端。
    const tlsPassword: string = paramText(want, 'cjTlsPassword');
    const tls: CangjieProbeResult = cangjieTlsPing(tlsTarget, tlsPort, tlsName, tlsCa, tlsPassword);
    detail = detail + ' tls=' + tls.detail;
    ok = ok && tls.ok && tls.detail.includes('sni=' + tlsName);
  }
  const masterName: string = paramText(want, 'cjMasterName');
  if (paramText(want, 'cjSessionSmoke') === '1' && host.length > 0 && port > 0) {
    try {
      detail = detail + ' smoke=' + await runSessionSmoke(host, port, password, topology,
        masterName, paramText(want, 'cjProbeKey'));
    } catch (err) {
      detail = detail + ' smoke=error:' + (err as Error).message;
      ok = false;
    }
  }
  if (paramText(want, 'cjSubSmoke') === '1' && host.length > 0 && port > 0) {
    try {
      const subResult: string = await runSubSmoke(topology, host, port, masterName, password);
      detail = detail + ' ' + subResult;
      if (!subResult.startsWith('sub=ok')) {
        ok = false;
      }
    } catch (err) {
      detail = detail + ' sub=error:' + (err as Error).message;
      ok = false;
    }
  }
  if (asyncOnly) {
    try {
      const asyncResult: string = await runAsyncCheck();
      detail = detail + ' ' + asyncResult;
      ok = ok && asyncResult.includes('recv:5000') && asyncResult.includes('dup:0') &&
        asyncResult.includes('lost:0');
    } catch (err) {
      detail = detail + ' async=error:' + (err as Error).message;
      ok = false;
    }
  }
  const path: string = ctx.filesDir + '/cj-probe.json';
  const report: CangjieProbeReport = {
    ok: ok,
    host: host,
    port: port,
    detail: detail,
    path: path
  };
  writeReport(ctx, report);
  hilog.info(DOMAIN, TAG, 'report ok=%{public}s path=%{public}s detail=%{public}s',
    String(report.ok), path, report.detail);
}
