import { fileIo as fs } from '@kit.CoreFileKit';
import { common, Want } from '@kit.AbilityKit';
import { hilog } from '@kit.PerformanceAnalysisKit';
import { cangjieSessionProbe, CangjieProbeResult } from '../service/session/CangjieProbe';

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
export async function runIntegrationProbe(ctx: common.UIAbilityContext, want: Want): Promise<void> {
  const host: string = paramText(want, 'cjHost');
  const port: number = parsePortText(paramText(want, 'cjPort'));
  const password: string = paramText(want, 'cjPassword');
  let result: CangjieProbeResult;
  if (host.length === 0 || port <= 0) {
    result = new CangjieProbeResult(false, 'missing cjHost/cjPort');
  } else {
    result = await cangjieSessionProbe(host, port, password);
  }
  const path: string = ctx.filesDir + '/cj-probe.json';
  const report: CangjieProbeReport = {
    ok: result.ok,
    host: host,
    port: port,
    detail: result.detail,
    path: path
  };
  writeReport(ctx, report);
  hilog.info(DOMAIN, TAG, 'report ok=%{public}s path=%{public}s detail=%{public}s',
    String(report.ok), path, report.detail);
}
