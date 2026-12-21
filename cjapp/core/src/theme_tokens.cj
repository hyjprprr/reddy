package reddy_ui_core

import reddy_engine.*

/*
 * 主题 token 表：把「主题模式（深/浅/跟随系统）→ 一套颜色」的解析集中在这里。
 * 颜色用 0xAARRGGBB，仓颉 UI 侧直接作为 ResourceColor 使用。
 *
 * 取值对齐 ArkTS 版 resources/{base,dark}/element/color.json，深浅两套静态表；
 * 具体模式判定复用引擎的 resolveDark，避免两处各写一套规则。
 */

public class ThemeTokens {
    public let bgPage: Int64
    public let bgRail: Int64
    public let bgSurface: Int64
    public let border: Int64
    public let textPrimary: Int64
    public let textSecondary: Int64
    public let textTertiary: Int64
    public let accent: Int64
    public let accentWash: Int64
    public let success: Int64
    public let warn: Int64
    public let danger: Int64

    public init(bgPage: Int64, bgRail: Int64, bgSurface: Int64, border: Int64, textPrimary: Int64,
        textSecondary: Int64, textTertiary: Int64, accent: Int64, accentWash: Int64, success: Int64,
        warn: Int64, danger: Int64) {
        this.bgPage = bgPage
        this.bgRail = bgRail
        this.bgSurface = bgSurface
        this.border = border
        this.textPrimary = textPrimary
        this.textSecondary = textSecondary
        this.textTertiary = textTertiary
        this.accent = accent
        this.accentWash = accentWash
        this.success = success
        this.warn = warn
        this.danger = danger
    }
}

public func darkTokens(): ThemeTokens {
    return ThemeTokens(0xFF0E1014, 0xFF13161B, 0xFF171A20, 0xFF282D36, 0xFFE7EAEE, 0xFF8D97A5, 0xFF68717E,
        0xFF6B9BFF, 0x2E6B9BFF, 0xFF4ADE80, 0xFFF5A623, 0xFFF07470)
}

public func lightTokens(): ThemeTokens {
    return ThemeTokens(0xFFF4F5F7, 0xFFF0F2F5, 0xFFFFFFFF, 0xFFE3E7ED, 0xFF15181D, 0xFF667085, 0xFF98A2B3,
        0xFF2563EB, 0x242563EB, 0xFF16A34A, 0xFFD97706, 0xFFDC2626)
}

/** 主题模式 + 系统深浅 → 选中的 token 表。 */
public func resolveTokens(mode: String, systemDark: Bool): ThemeTokens {
    if (resolveDark(mode, systemDark)) {
        return darkTokens()
    }
    return lightTokens()
}
