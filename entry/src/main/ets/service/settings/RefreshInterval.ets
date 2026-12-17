import {
  cjRefreshCountdownValue, cjRefreshLabelValue, cjRefreshParseValue, cjRefreshPresetValue
} from '../../cj/CangjieBridge';

/**
 * 自动刷新规则的薄适配；解析、档位与倒计时文案在仓颉引擎的 `settings_model.cj` 中。
 */
export const REFRESH_PRESETS: number[] = [0, 1, 3, 5, 10];
export const REFRESH_MAX_SECONDS: number = 3600;

export function parseRefreshSeconds(raw: string): number {
  return cjRefreshParseValue(raw);
}

export function refreshLabel(seconds: number): string {
  return cjRefreshLabelValue(seconds);
}

export function isPreset(seconds: number): boolean {
  return cjRefreshPresetValue(seconds);
}

export function countdownText(seconds: number, left: number, paused: boolean): string {
  return cjRefreshCountdownValue(seconds, left, paused);
}
