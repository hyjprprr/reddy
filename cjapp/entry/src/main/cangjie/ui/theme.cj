package ohos_app_cangjie_entry.ui

import reddy_engine.fontScaleFor
import reddy_ui_core.*

/**
 * UI 子包主题入口。
 * 当前 token 由设置页触发切换；各面板统一从 UI_TOKENS 取色。
 * 「跟随系统」由调用方传入系统深浅色后解析。
 */

public var UI_TOKENS: ThemeTokens = resolveTokens("dark", true)

/** 全局字体缩放倍率；面板统一通过 fsz() 取字号。 */
public var UI_FONT_SCALE: Float64 = 1.0

/** 按主题模式与系统深浅色切换全局 token；调用方需触发一次界面刷新。 */
public func applyThemeMode(mode: String, systemDark: Bool): Unit {
    UI_TOKENS = resolveTokens(mode, systemDark)
}

/** 按设置里的字体档位更新全局缩放倍率。 */
public func applyFontScale(mode: String): Unit {
    UI_FONT_SCALE = fontScaleFor(mode)
}

/** 把基础字号换算成当前缩放后的字号。 */
public func fsz(base: Float64): Float64 {
    return base * UI_FONT_SCALE
}

/** 整数基础字号的便捷重载，避免每个调用点写 12.0。 */
public func fsz(base: Int64): Float64 {
    return Float64(base) * UI_FONT_SCALE
}
