package ohos_app_cangjie_entry.ui

import reddy_ui_core.*

/**
 * UI 子包主题入口。
 *
 * M2 固定深色；后续（M6）把 DEFAULT_THEME_MODE 接到设置项与「跟随系统」后，
 * 各面板统一经 uiTokens 取色，不再各自持有颜色常量。
 */
let DEFAULT_THEME_MODE: String = "dark"

/** 当前生效的一套 token（M2 固定深色）。 */
let UI_TOKENS: ThemeTokens = resolveTokens(DEFAULT_THEME_MODE, true)

/** 按主题模式与系统深浅解析出一套 token。 */
func uiTokens(mode: String, systemDark: Bool): ThemeTokens {
    return resolveTokens(mode, systemDark)
}
