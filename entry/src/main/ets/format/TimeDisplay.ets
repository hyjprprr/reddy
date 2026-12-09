/**
 * 显示偏好中的时间格式（纯逻辑，不依赖系统 API）。
 *
 * 调用方负责用 `systemDateTime.getTime()` 提供当前毫秒数；这里只做换算，
 * 避免界面里到处 `new Date()`，也让三种格式可以在 Node 单测里逐条断言。
 */

export const TIME_RELATIVE: string = 'relative';
export const TIME_LOCAL: string = 'local';
export const TIME_UTC: string = 'utc';

/** 民用日期换算：输入为 1970-01-01 起的天数，输出年月日。 */
function civilFromDays(days: number): number[] {
  const z: number = days + 719468;
  const era: number = Math.floor((z >= 0 ? z : z - 146096) / 146097);
  const doe: number = z - era * 146097;
  const yoe: number = Math.floor((doe - Math.floor(doe / 1460) +
    Math.floor(doe / 36524) - Math.floor(doe / 146096)) / 365);
  let y: number = yoe + era * 400;
  const doy: number = doe - (365 * yoe + Math.floor(yoe / 4) - Math.floor(yoe / 100));
  const mp: number = Math.floor((5 * doy + 2) / 153);
  const d: number = doy - Math.floor((153 * mp + 2) / 5) + 1;
  const m: number = mp + (mp < 10 ? 3 : -9);
  y += m <= 2 ? 1 : 0;
  return [y, m, d];
}

function pad(value: number, width: number): string {
  let text: string = Math.abs(Math.trunc(value)).toString();
  while (text.length < width) {
    text = '0' + text;
  }
  return text;
}

/** 绝对时间文本。`localOffsetMinutes` 传 `systemDateTime.getTimezoneOffset()`。 */
export function formatTimestamp(epochMs: number, mode: string, localOffsetMinutes: number): string {
  // Date.getTimezoneOffset() 的语义是「本地时间加多少分钟等于 UTC」，
  // 东八区返回 -480，因此本地时间要减去这个偏移。
  const offsetMinutes: number = mode === TIME_LOCAL ? localOffsetMinutes : 0;
  const seconds: number = Math.floor(epochMs / 1000) - offsetMinutes * 60;
  let days: number = Math.floor(seconds / 86400);
  let rem: number = seconds - days * 86400;
  if (rem < 0) {
    rem += 86400;
    days -= 1;
  }
  const civil: number[] = civilFromDays(days);
  const hour: number = Math.floor(rem / 3600);
  const minute: number = Math.floor((rem % 3600) / 60);
  const second: number = rem % 60;
  return pad(civil[0], 4) + '-' + pad(civil[1], 2) + '-' + pad(civil[2], 2) + ' ' +
    pad(hour, 2) + ':' + pad(minute, 2) + ':' + pad(second, 2) +
    (mode === TIME_UTC ? ' UTC' : ' 本地');
}

/**
 * 消息时间码 `HH:mm:ss.SSS`（本地时区）。
 *
 * 调用方用 `systemDateTime.getTime()` 提供毫秒、用 `new Date().getTimezoneOffset()` 提供偏移；
 * 这里只做换算，便于在 Node 单测里逐条断言，也让消息流与终端回显共用一套时间源。
 */
export function formatClockMs(epochMs: number, localOffsetMinutes: number): string {
  // getTimezoneOffset() 东八区返回 -480：本地时间 = UTC + (-offset) 分钟
  const shifted: number = epochMs - localOffsetMinutes * 60000;
  const seconds: number = Math.floor(shifted / 1000);
  let days: number = Math.floor(seconds / 86400);
  let rem: number = seconds - days * 86400;
  if (rem < 0) {
    rem += 86400;
    days -= 1;
  }
  const millis: number = ((shifted % 1000) + 1000) % 1000;
  const hour: number = Math.floor(rem / 3600);
  const minute: number = Math.floor((rem % 3600) / 60);
  const second: number = rem % 60;
  return pad(hour, 2) + ':' + pad(minute, 2) + ':' + pad(second, 2) + '.' + pad(millis, 3);
}

/** TTL 展示：相对时间保留秒数，绝对时间换算成到期时刻。 */
export function formatTtl(ttl: number, nowMs: number, mode: string, offsetMinutes: number): string {
  if (ttl === -1) {
    return '永久';
  }
  if (ttl <= 0) {
    return '已过期';
  }
  if (mode === TIME_RELATIVE) {
    return 'TTL ' + ttl.toString() + 's';
  }
  return '到期 ' + formatTimestamp(nowMs + ttl * 1000, mode, offsetMinutes);
}
