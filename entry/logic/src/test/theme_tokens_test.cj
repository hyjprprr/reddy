package reddy_logic.test

import reddy_logic.uicore.*
import std.unittest.*
import std.unittest.testmacro.*

@Test
func testDarkModeSelectsDarkTokens(): Unit {
    @Expect(resolveTokens("dark", false).bgPage, darkTokens().bgPage)
    @Expect(resolveTokens("dark", true).bgPage, darkTokens().bgPage)
}

@Test
func testLightModeSelectsLightTokens(): Unit {
    @Expect(resolveTokens("light", true).bgPage, lightTokens().bgPage)
    @Expect(resolveTokens("light", false).bgPage, lightTokens().bgPage)
}

@Test
func testSystemModeFollowsSystemDark(): Unit {
    @Expect(resolveTokens("system", true).bgPage, darkTokens().bgPage)
    @Expect(resolveTokens("system", false).bgPage, lightTokens().bgPage)
}

@Test
func testDarkAndLightDiffer(): Unit {
    @Expect(darkTokens().bgPage != lightTokens().bgPage, true)
    @Expect(darkTokens().textPrimary != lightTokens().textPrimary, true)
    @Expect(darkTokens().accent != lightTokens().accent, true)
}

@Test
func testMetricsSharedAcrossThemes(): Unit {
    let dark = resolveMetrics("dark", true)
    let light = resolveMetrics("light", false)
    @Expect(dark.topBarHeight, light.topBarHeight)
    @Expect(dark.dockHeight, light.dockHeight)
    @Expect(dark.dockRadius, light.dockRadius)
    @Expect(dark.cardRadius, light.cardRadius)
    @Expect(dark.cardPadding, light.cardPadding)
    @Expect(dark.titleFont, light.titleFont)
    @Expect(dark.lineHeightBody, light.lineHeightBody)
    @Expect(dark.topBarHeight, 48)
    @Expect(dark.dockHeight, 64)
    @Expect(dark.pillHeight, 24)
}

@Test
func testMotionTokens(): Unit {
    let m = motion()
    @Expect(m.navMs >= 200 && m.navMs <= 250, true)
    @Expect(m.quickMs > 0 && m.quickMs < m.normalMs, true)
    @Expect(m.normalMs <= m.themeMs, true)
    @Expect(m.curveStandard.size > 0, true)
    @Expect(m.curveEmphasized.size > 0, true)
    @Expect(m.pressScale < 1.0 && m.pressScale > 0.9, true)
}
