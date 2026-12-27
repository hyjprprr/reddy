package ohos_app_cangjie_entry.ui

import reddy_engine.{fontScaleFor, resolveDark}
import reddy_logic.uicore.*

/**
 * UI 子包主题入口：把「主题模式（system/light/dark）+ 系统深浅色」解析成一套 token。
 *
 * token 表（深/浅两套静态值）在 `reddy_logic.uicore`（`theme_tokens.cj`），取值逐项对齐
 * ArkTS 版 `resources/{base,dark}/element/color.json`；模式判定复用引擎的
 * `resolveDark`，避免界面与引擎各写一套规则。
 *
 * 用法：`applyThemeMode(mode, systemDark)` 换表，再让界面按最新 `UI_TOKENS` 重绘
 * （整棵 UI 树按 `themeVersion` 重建，因为全局 token 不是响应式状态）。
 */

/** 全局 token 表：默认先用浅色，窗口出现后由设置里的主题模式覆盖。 */
public var UI_TOKENS: ThemeTokens = resolveTokens("light", false)

/** 品牌兔子标：resources/base/media/reddy_mark.svg 的 base64，用 fillColor 随主题着色。 */
public let BRAND_MARK_URI: String = "data:image/svg+xml;base64,PHN2ZyB3aWR0aD0iMTAyNCIgaGVpZ2h0PSIxMDI0IiB2aWV3Qm94PSIwIDAgMTAyNCAxMDI0IiB4bWxucz0iaHR0cDovL3d3dy53My5vcmcvMjAwMC9zdmciPgogIDxwYXRoIGZpbGw9IiNGRkZGRkYiIGQ9Ik00NTUgNDAwIEMzNTAgMzQwIDMxNSAxNTAgMzYwIDgwIEM0NTUgMTIwIDQ4MCAzMDAgNDcwIDQyMCBaIi8+CiAgPHBhdGggZmlsbD0iI0ZGRkZGRiIgZD0iTTU2OSA0MDAgQzY3NCAzNDAgNzA5IDE1MCA2NjQgODAgQzU2OSAxMjAgNTQ0IDMwMCA1NTQgNDIwIFoiLz4KICA8Y2lyY2xlIGN4PSI1MTIiIGN5PSI2MDAiIHI9IjI2MCIgZmlsbD0iI0ZGRkZGRiIvPgo8L3N2Zz4K"

/** 全局字体缩放倍率；面板统一通过 fsz() 取字号。 */
public var UI_FONT_SCALE: Float64 = 1.0

/** 当前是否为深色：系统栏前景色等需要知道明暗的地方用它。 */
public func isDarkTheme(mode: String, systemDark: Bool): Bool {
    return resolveDark(mode, systemDark)
}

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
