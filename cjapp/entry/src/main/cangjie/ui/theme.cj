package ohos_app_cangjie_entry.ui

import reddy_ui_core.*

/**
 * UI 子包主题入口。
 * 当前 token 由设置页触发切换；各面板统一从 UI_TOKENS 取色。
 * 「跟随系统」在缺少系统深浅色查询 API 时回落到深色。
 */

var UI_TOKENS: ThemeTokens = resolveTokens("dark", true)

/** 按主题模式切换全局 token；调用方需触发一次界面刷新。 */
func applyThemeMode(mode: String): Unit {
    UI_TOKENS = resolveTokens(mode, true)
}

/** 按主题模式与系统深浅解析出一套 token。 */
func uiTokens(mode: String, systemDark: Bool): ThemeTokens {
    return resolveTokens(mode, systemDark)
}
