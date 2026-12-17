import {
  cjThemeLabelValue, cjThemeNextValue, cjThemeNormalizeValue, cjThemeResolveDarkValue
} from '../cj/CangjieBridge';

/**
 * 主题取值的薄适配；三档归一与系统深色组合规则在仓颉引擎的 `theme_model.cj` 中。
 */
export const THEME_SYSTEM: string = 'system';
export const THEME_LIGHT: string = 'light';
export const THEME_DARK: string = 'dark';

export function normalizeThemeMode(value: string): string {
  return cjThemeNormalizeValue(value);
}

export function resolveDark(mode: string, systemDark: boolean): boolean {
  return cjThemeResolveDarkValue(mode, systemDark);
}

export function themeModeLabel(mode: string): string {
  return cjThemeLabelValue(mode);
}

export function nextThemeMode(mode: string): string {
  return cjThemeNextValue(mode);
}

export function themeModes(): string[] {
  return [THEME_SYSTEM, THEME_LIGHT, THEME_DARK];
}
