/**
 * 值页自动刷新的纯规则：档位、用户输入校验、按钮与菜单文案。
 *
 * 唯一事实源是 SettingsStore 的 KEY_REFRESH_INTERVAL。这里只做解析和展示，
 * 不碰 preferences、不碰定时器，方便在 Node 侧逐条验证。
 */

/** 下拉菜单的固定档位，0 表示关闭。 */
export const REFRESH_PRESETS: number[] = [0, 1, 3, 5, 10];

/** 自定义秒数上限：超过一小时刷新只会白白耗电。 */
export const REFRESH_MAX_SECONDS: number = 3600;

/** 解析用户输入；非法值一律按关闭处理，不让 0 之外的脏数据进入定时器。 */
export function parseRefreshSeconds(raw: string): number {
  const text: string = raw.trim();
  if (text.length === 0) {
    return 0;
  }
  const seconds: number = Number(text);
  if (!Number.isInteger(seconds) || seconds < 0 || seconds > REFRESH_MAX_SECONDS) {
    return 0;
  }
  return seconds;
}

/** 档位文案：关闭 / 1s / 自定义秒数。 */
export function refreshLabel(seconds: number): string {
  if (seconds <= 0) {
    return '关闭';
  }
  return seconds.toString() + 's';
}

/** 是否为菜单里的预设档；自定义值不画勾选。 */
export function isPreset(seconds: number): boolean {
  for (let i: number = 0; i < REFRESH_PRESETS.length; i++) {
    if (REFRESH_PRESETS[i] === seconds) {
      return true;
    }
  }
  return false;
}

/**
 * 刷新按钮上的倒计时文案。关闭时显示「手动」，暂停时冻结在剩余秒数上，
 * 避免用户以为定时器坏了。
 */
export function countdownText(seconds: number, left: number, paused: boolean): string {
  if (seconds <= 0) {
    return '手动';
  }
  if (paused) {
    return '暂停';
  }
  return Math.max(0, left).toString() + 's';
}
