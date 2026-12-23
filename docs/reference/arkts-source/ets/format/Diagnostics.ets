import { redactLine } from '../common/logger/Redact';

/**
 * 诊断信息拼装。
 *
 * 这段文本会被用户直接粘贴到 Issues 或聊天窗口里，所以它比日志更不能出错：
 * 主机地址只保留网段、密码与 Token 字段整体替换、日志只带尾部若干行。
 * 脱敏规则统一走 `redactLine`，与日志管线共用同一份实现——两处各写一套，
 * 迟早有一处会漏掉某个字段。
 */

/** 附带的日志行数上限。 */
export const DIAG_LOG_TAIL: number = 200;

export class DiagnosticInput {
  appVersion: string = '';
  buildTime: string = '';
  buildId: string = '';
  targetApi: string = '';
  deviceModel: string = '';
  osVersion: string = '';
  sdkApi: string = '';
  networkType: string = '';
  /** standalone / sentinel / cluster；未连接时为空。 */
  topology: string = '';
  host: string = '';
  port: number = 0;
  db: number = 0;
  connected: boolean = false;
  /** 已保存连接条数：反馈时说清「配置能不能复现」比贴一张截图有用。 */
  profileCount: number = 0;
  logLines: string[] = [];
}

export class LogTail {
  lines: string[] = [];
  omitted: number = 0;
}

export function topologyLabel(topology: string): string {
  if (topology === 'sentinel') {
    return 'Sentinel';
  }
  if (topology === 'cluster') {
    return 'Cluster';
  }
  if (topology === 'standalone') {
    return '单机';
  }
  return '未连接';
}

/**
 * 主机地址打码：IPv4 保留前两段（`10.20.*.*`），
 * 其余形式保留前缀，够定位「哪个网段/哪台机器」即可。
 */
export function maskHost(host: string): string {
  const value: string = host.trim();
  if (value.length === 0) {
    return '-';
  }
  const parts: string[] = value.split('.');
  if (parts.length === 4) {
    return parts[0] + '.' + parts[1] + '.*.*';
  }
  if (value.indexOf(':') >= 0) {
    // IPv6：保留第一组，后面的分组与地址空间都不该出现在反馈里
    const head: string = value.split(':')[0];
    return (head.length > 0 ? head : '::') + ':****';
  }
  if (value.length <= 3) {
    return '***';
  }
  // 域名（含 `redis-prod.internal` 这种两段写法）只留前三个字符：
  // 服务名本身也是信息，`redis-prod.***` 泄露的不比完整地址少多少
  return value.substring(0, 3) + '***';
}

/** 取日志尾部若干行，并给出被省略的行数。 */
export function tailLogs(lines: string[], limit: number): LogTail {
  const tail: LogTail = new LogTail();
  const size: number = lines.length;
  if (limit <= 0) {
    tail.omitted = size;
    return tail;
  }
  if (size <= limit) {
    tail.lines = lines.slice();
    return tail;
  }
  tail.lines = lines.slice(size - limit);
  tail.omitted = size - limit;
  return tail;
}

function pad(value: number): string {
  return value < 10 ? '0' + value.toString() : value.toString();
}

/** 本地时间戳；不依赖系统时区接口，直接按 Date 的本地字段拼。 */
export function stampOf(epochMs: number): string {
  const d: Date = new Date(epochMs);
  return d.getFullYear().toString() + '-' + pad(d.getMonth() + 1) + '-' + pad(d.getDate()) +
    ' ' + pad(d.getHours()) + ':' + pad(d.getMinutes()) + ':' + pad(d.getSeconds());
}

export function buildDiagnostics(input: DiagnosticInput, nowMs: number): string {
  const lines: string[] = [];
  lines.push('Reddy 诊断信息');
  lines.push('生成时间：' + stampOf(nowMs));
  lines.push('');
  lines.push('[应用]');
  lines.push('版本：' + (input.appVersion.length > 0 ? input.appVersion : '未注入'));
  lines.push('构建：' + (input.buildTime.length > 0 ? input.buildTime : '未注入') +
    ' / ' + (input.buildId.length > 0 ? input.buildId : '未注入'));
  lines.push('目标 API：' + (input.targetApi.length > 0 ? input.targetApi : '未注入'));
  lines.push('');
  lines.push('[设备]');
  lines.push('型号：' + (input.deviceModel.length > 0 ? input.deviceModel : '未知设备'));
  lines.push('系统：' + (input.osVersion.length > 0 ? input.osVersion : '未知版本'));
  lines.push('SDK API：' + (input.sdkApi.length > 0 ? input.sdkApi : '未知'));
  lines.push('网络：' + (input.networkType.length > 0 ? input.networkType : '未知'));
  lines.push('');
  lines.push('[连接]');
  if (input.connected) {
    lines.push('拓扑：' + topologyLabel(input.topology));
    lines.push('地址：' + maskHost(input.host) + ':' + input.port.toString());
    lines.push('库：db' + input.db.toString());
    lines.push('状态：已连接');
  } else {
    lines.push('状态：未连接');
  }
  lines.push('已保存连接：' + input.profileCount.toString() + ' 条');
  lines.push('');

  const tail: LogTail = tailLogs(input.logLines, DIAG_LOG_TAIL);
  if (tail.omitted > 0) {
    lines.push('[日志] 最近 ' + tail.lines.length.toString() + ' 行（省略较早的 ' +
      tail.omitted.toString() + ' 行）');
  } else {
    lines.push('[日志] 最近 ' + tail.lines.length.toString() + ' 行');
  }
  if (tail.lines.length === 0) {
    lines.push('（暂无日志）');
  }
  for (let i: number = 0; i < tail.lines.length; i++) {
    lines.push(redactLine(tail.lines[i]));
  }
  return lines.join('\n');
}
