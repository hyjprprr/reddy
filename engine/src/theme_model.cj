package reddy_engine

import reddy_engine.i18n.tr

/**
 * 主题与字号档位的纯逻辑：三档解析、跟系统深色组合、非法值回落。
 * 落盘与 setColorMode 仍由宿主负责，这里只回答「该用哪档」。
 */

public let THEME_SYSTEM: String = "system"
public let THEME_LIGHT: String = "light"
public let THEME_DARK: String = "dark"

public let FONT_SCALE_SMALL: Float64 = 0.86
public let FONT_SCALE_MEDIUM: Float64 = 1.0
public let FONT_SCALE_LARGE: Float64 = 1.16

/** 脏数据（旧版本、手改配置）一律回落到跟随系统，而不是白屏或黑屏。 */
public func normalizeThemeMode(value: String): String {
    if (value == THEME_LIGHT || value == THEME_DARK) {
        return value
    }
    return THEME_SYSTEM
}

public func resolveDark(mode: String, systemDark: Bool): Bool {
    let safe = normalizeThemeMode(mode)
    if (safe == THEME_DARK) {
        return true
    }
    if (safe == THEME_LIGHT) {
        return false
    }
    return systemDark
}

public func themeModeLabel(mode: String): String {
    let safe = normalizeThemeMode(mode)
    if (safe == THEME_LIGHT) {
        return tr("settings.general.theme.light")
    }
    if (safe == THEME_DARK) {
        return tr("settings.general.theme.dark")
    }
    return tr("settings.general.theme.system")
}

/** 点一下顶栏按钮：跟随系统 → 浅色 → 深色 → 跟随系统。 */
public func nextThemeMode(mode: String): String {
    let safe = normalizeThemeMode(mode)
    if (safe == THEME_SYSTEM) {
        return THEME_LIGHT
    }
    if (safe == THEME_LIGHT) {
        return THEME_DARK
    }
    return THEME_SYSTEM
}

public func themeModes(): Array<String> {
    return [THEME_SYSTEM, THEME_LIGHT, THEME_DARK]
}

/** 把设置档位映射成倍数；未知值一律回落中档。 */
public func fontScaleFor(pref: String): Float64 {
    if (pref == "small") {
        return FONT_SCALE_SMALL
    }
    if (pref == "large") {
        return FONT_SCALE_LARGE
    }
    return FONT_SCALE_MEDIUM
}

/** 把基准字号按倍数缩放，保留一位小数。 */
public func scaledFont(base: Float64, scale: Float64): Float64 {
    if (scale == FONT_SCALE_MEDIUM || base == 0.0) {
        return base
    }
    let tenths = Int64(base * scale * 10.0 + 0.5)
    return Float64(tenths) / 10.0
}
