package reddy_ui_core.test

import reddy_ui_core.*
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
