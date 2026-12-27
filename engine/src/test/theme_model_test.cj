package reddy_engine.test

import reddy_engine.*
import std.unittest.*
import std.unittest.testmacro.*

@Test
func testThemeNormalizationAndSystemDark(): Unit {
    @Expect(normalizeThemeMode("light"), "light")
    @Expect(normalizeThemeMode("dark"), "dark")
    @Expect(normalizeThemeMode("purple"), "system")
    @Expect(normalizeThemeMode(""), "system")
    @Expect(resolveDark("system", true), true)
    @Expect(resolveDark("system", false), false)
    @Expect(resolveDark("dark", false), true)
    @Expect(resolveDark("light", true), false)
    @Expect(resolveDark("junk", true), true)
    @Expect(themeModeLabel("light"), "浅色")
    @Expect(themeModeLabel("dark"), "深色")
    @Expect(themeModeLabel("bad"), "跟随系统")
    @Expect(nextThemeMode("system"), "light")
    @Expect(nextThemeMode("light"), "dark")
    @Expect(nextThemeMode("dark"), "system")
    @Expect(nextThemeMode("bad"), "light")
    @Expect(themeModes().size, 3)
    @Expect(themeModes()[0], "system")
}

@Test
func testFontScaleTiersFallbackMedium(): Unit {
    @Expect(fontScaleFor("small"), FONT_SCALE_SMALL)
    @Expect(fontScaleFor("medium"), FONT_SCALE_MEDIUM)
    @Expect(fontScaleFor("large"), FONT_SCALE_LARGE)
    @Expect(fontScaleFor("huge"), FONT_SCALE_MEDIUM)
    @Expect(fontScaleFor(""), FONT_SCALE_MEDIUM)
    @Expect(scaledFont(12.0, FONT_SCALE_MEDIUM), 12.0)
    @Expect(scaledFont(0.0, FONT_SCALE_LARGE), 0.0)
    @Expect(scaledFont(10.0, FONT_SCALE_SMALL), 8.6)
    @Expect(scaledFont(10.0, FONT_SCALE_LARGE), 11.6)
    @Expect(scaledFont(11.5, FONT_SCALE_LARGE), 13.3)
}
