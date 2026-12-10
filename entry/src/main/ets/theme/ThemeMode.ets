/**
 * 主题取值的解析。
 *
 * 三档（跟随系统 / 浅色 / 深色）里只有「跟随系统」需要读系统外观，
 * 判定逻辑单独放这里，是为了让「系统深色 + 用户选浅色 = 浅色」这类
 * 组合能在单测里逐个跑一遍——主题错了用户不会报 bug，只会觉得刺眼。
 */

export const THEME_SYSTEM: string = 'system';
export const THEME_LIGHT: string = 'light';
export const THEME_DARK: string = 'dark';

/** 脏数据（旧版本、手改配置文件）一律回落到跟随系统，而不是白屏或黑屏。 */
export function normalizeThemeMode(value: string): string {
  if (value === THEME_LIGHT || value === THEME_DARK) {
    return value;
  }
  return THEME_SYSTEM;
}

export function resolveDark(mode: string, systemDark: boolean): boolean {
  const safe: string = normalizeThemeMode(mode);
  if (safe === THEME_DARK) {
    return true;
  }
  if (safe === THEME_LIGHT) {
    return false;
  }
  return systemDark;
}

export function themeModeLabel(mode: string): string {
  const safe: string = normalizeThemeMode(mode);
  if (safe === THEME_LIGHT) {
    return '浅色';
  }
  if (safe === THEME_DARK) {
    return '深色';
  }
  return '跟随系统';
}

/** 点一下顶栏的按钮：跟随系统 → 浅色 → 深色 → 跟随系统。 */
export function nextThemeMode(mode: string): string {
  const safe: string = normalizeThemeMode(mode);
  if (safe === THEME_SYSTEM) {
    return THEME_LIGHT;
  }
  if (safe === THEME_LIGHT) {
    return THEME_DARK;
  }
  return THEME_SYSTEM;
}

/** 三档设置项的顺序，设置页与自检共用。 */
export function themeModes(): string[] {
  return [THEME_SYSTEM, THEME_LIGHT, THEME_DARK];
}
