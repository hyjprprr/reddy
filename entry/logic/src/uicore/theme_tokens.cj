package reddy_logic.uicore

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
    public let bgSurfaceTertiary: Int64
    public let border: Int64
    public let textPrimary: Int64
    public let textSecondary: Int64
    public let textTertiary: Int64
    public let accent: Int64
    public let accentWash: Int64
    public let accentWashSoft: Int64
    public let accentSoft: Int64
    public let accentBorder: Int64
    public let success: Int64
    public let warn: Int64
    public let danger: Int64
    /** 文件夹图标主体（连接页与键树共用同一套蓝色剪影）。 */
    public let folderBody: Int64
    /** 展开时露出的内页：比主体浅一档。 */
    public let folderInner: Int64
    /** dock 边缘描边：深色偏亮半透白、浅色偏深细边，用于与页面背景区分。 */
    public let dockRim: Int64
    /** dock 投影色（含透明度），制造悬浮层次。 */
    public let dockShadow: Int64
    /** 玻璃透镜顶部亮面：模拟曲面反光的高光带。 */
    public let glassLume: Int64
    /** 玻璃透镜主体：半透明底色，靠 backdropBlur 让身后内容透上来。 */
    public let glassBody: Int64
    /** 玻璃透镜底部暗面：与上亮面组成「上亮下暗」透镜渐变。 */
    public let glassShade: Int64
    /** 顶栏玻璃底色：比 dock 稍实，保证文字对比度。 */
    public let glassHeader: Int64
    /** 激活图标的轮廓辉光色。 */
    public let glassGlow: Int64
    /** dock 触及 tab 放大镜：顶部浅高光。 */
    public let lensLume: Int64
    /** dock 触及 tab 放大镜：底部浅洗，避免明显光圈。 */
    public let lensShade: Int64
    /** dock 触及 tab 放大镜：细亮描边。 */
    public let lensRim: Int64
    /** dock 放大镜边缘羽化色：多层低透明度同心圆柔化边界。 */
    public let lensHalo: Int64

    public init(bgPage: Int64, bgRail: Int64, bgSurface: Int64, bgSurfaceTertiary: Int64, border: Int64,
        textPrimary: Int64,
        textSecondary: Int64, textTertiary: Int64, accent: Int64, accentWash: Int64, accentWashSoft: Int64,
        accentSoft: Int64, accentBorder: Int64,
        success: Int64,
        warn: Int64, danger: Int64, folderBody: Int64, folderInner: Int64, dockRim: Int64, dockShadow: Int64,
        glassLume: Int64, glassBody: Int64, glassShade: Int64, glassHeader: Int64, glassGlow: Int64,
        lensLume: Int64, lensShade: Int64, lensRim: Int64, lensHalo: Int64) {
        this.bgPage = bgPage
        this.bgRail = bgRail
        this.bgSurface = bgSurface
        this.bgSurfaceTertiary = bgSurfaceTertiary
        this.border = border
        this.textPrimary = textPrimary
        this.textSecondary = textSecondary
        this.textTertiary = textTertiary
        this.accent = accent
        this.accentWash = accentWash
        this.accentWashSoft = accentWashSoft
        this.accentSoft = accentSoft
        this.accentBorder = accentBorder
        this.success = success
        this.warn = warn
        this.danger = danger
        this.folderBody = folderBody
        this.folderInner = folderInner
        this.dockRim = dockRim
        this.dockShadow = dockShadow
        this.glassLume = glassLume
        this.glassBody = glassBody
        this.glassShade = glassShade
        this.glassHeader = glassHeader
        this.glassGlow = glassGlow
        this.lensLume = lensLume
        this.lensShade = lensShade
        this.lensRim = lensRim
        this.lensHalo = lensHalo
    }
}

public func darkTokens(): ThemeTokens {
    return ThemeTokens(0xFF0E1014, 0xFF13161B, 0xFF171A20, 0xFF1E222A, 0xFF282D36, 0xFFE7EAEE, 0xFF8D97A5,
        0xFF68717E, 0xFF6B9BFF, 0x2E6B9BFF, 0x146B9BFF, 0xFF1A2333, 0xFF2C3D5C, 0xFF4ADE80, 0xFFF5A623,
        0xFFF07470, 0xFF6B9BFF, 0xFF3F5B99, 0x40FFFFFF, 0x66000000,
        0x30FFFFFF, 0x8A171A20, 0xA814171D, 0xC0171A20, 0x666B9BFF,
        0x2EFFFFFF, 0x0AFFFFFF, 0x48FFFFFF, 0x22FFFFFF)
}

public func lightTokens(): ThemeTokens {
    return ThemeTokens(0xFFF4F5F7, 0xFFF0F2F5, 0xFFFFFFFF, 0xFFF0F2F5, 0xFFE3E7ED, 0xFF15181D, 0xFF667085,
        0xFF98A2B3, 0xFF2563EB, 0x242563EB, 0x0A2563EB, 0xFFEAF1FF, 0xFFC7DAFC, 0xFF16A34A, 0xFFD97706,
        0xFFDC2626, 0xFF2563EB, 0xFF9DBBF5, 0xFFD7DCE4, 0x22000000,
        0xB8FFFFFF, 0xCFFFFFFF, 0xC4E4EAF2, 0xE6EEF4F8, 0x332563EB,
        0x9CC8D6E8, 0x52B8C9DE, 0xA6A8B8CE, 0x42A8B8CE)
}

/** 主题模式 + 系统深浅 → 选中的 token 表。 */
public func resolveTokens(mode: String, systemDark: Bool): ThemeTokens {
    if (resolveDark(mode, systemDark)) {
        return darkTokens()
    }
    return lightTokens()
}

/*
 * 尺寸 token：圆角、间距、字号、行高、顶栏/导航高度、卡片内边距。
 * 尺寸与主题无关，深浅两套共用同一张表，避免两处各写一套数值而逐渐漂移。
 */
public class Metrics {
    public let brandMarkSize: Int64
    public let brandMarkRadius: Int64
    public let topBarHeight: Int64
    public let dockHeight: Int64
    public let dockRadius: Int64
    public let dockItemHeight: Int64
    public let pillRadius: Int64
    public let pillHeight: Int64
    public let iconButtonWidth: Int64
    public let iconButtonHeight: Int64
    public let cardRadius: Int64
    public let cardPadding: Int64
    public let cardGap: Int64
    public let sectionGap: Int64
    public let titleFont: Int64
    public let bodyFont: Int64
    public let captionFont: Int64
    public let microFont: Int64
    public let lineHeightBody: Int64

    public init(brandMarkSize: Int64, brandMarkRadius: Int64, topBarHeight: Int64, dockHeight: Int64,
        dockRadius: Int64, dockItemHeight: Int64, pillRadius: Int64, pillHeight: Int64,
        iconButtonWidth: Int64, iconButtonHeight: Int64, cardRadius: Int64, cardPadding: Int64,
        cardGap: Int64, sectionGap: Int64, titleFont: Int64, bodyFont: Int64, captionFont: Int64,
        microFont: Int64, lineHeightBody: Int64) {
        this.brandMarkSize = brandMarkSize
        this.brandMarkRadius = brandMarkRadius
        this.topBarHeight = topBarHeight
        this.dockHeight = dockHeight
        this.dockRadius = dockRadius
        this.dockItemHeight = dockItemHeight
        this.pillRadius = pillRadius
        this.pillHeight = pillHeight
        this.iconButtonWidth = iconButtonWidth
        this.iconButtonHeight = iconButtonHeight
        this.cardRadius = cardRadius
        this.cardPadding = cardPadding
        this.cardGap = cardGap
        this.sectionGap = sectionGap
        this.titleFont = titleFont
        this.bodyFont = bodyFont
        this.captionFont = captionFont
        this.microFont = microFont
        this.lineHeightBody = lineHeightBody
    }
}

public func metrics(): Metrics {
    return Metrics(18, 0, 48, 64, 32, 52, 8, 24, 24, 24, 12, 12, 10, 18, 15, 13, 11, 10, 20)
}

/** 尺寸与主题无关：深浅两套返回同一组数值。 */
public func resolveMetrics(mode: String, systemDark: Bool): Metrics {
    return metrics()
}

/*
 * 动效 token：时长（毫秒）与曲线名。曲线字符串由 UI 侧映射到系统 Curve，
 * 这里只存语义名，便于单测断言与后续统一替换。
 */
public class Motion {
    public let quickMs: Int64
    public let normalMs: Int64
    public let navMs: Int64
    public let themeMs: Int64
    public let curveStandard: String
    public let curveEmphasized: String
    public let pressScale: Float64
    public let pressOpacity: Float64

    public init(quickMs: Int64, normalMs: Int64, navMs: Int64, themeMs: Int64, curveStandard: String,
        curveEmphasized: String, pressScale: Float64, pressOpacity: Float64) {
        this.quickMs = quickMs
        this.normalMs = normalMs
        this.navMs = navMs
        this.themeMs = themeMs
        this.curveStandard = curveStandard
        this.curveEmphasized = curveEmphasized
        this.pressScale = pressScale
        this.pressOpacity = pressOpacity
    }
}

public func motion(): Motion {
    return Motion(120, 200, 220, 260, "ease-out", "friction", 0.97, 0.85)
}

