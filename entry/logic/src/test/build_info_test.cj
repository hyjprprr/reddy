package reddy_logic.test

import reddy_logic.uicore.*
import std.unittest.*
import std.unittest.testmacro.*

@Test
func testParseBuildInfoFields(): Unit {
    let raw = "{\n  \"APP_VERSION\": \"2.0.0\",\n  \"BUILD_TIME\": \"2026-12-23 20:00\",\n" +
        "  \"BUILD_ID\": \"202612232000\",\n  \"TARGET_API\": \"26\"\n}\n"
    let info = parseBuildInfo(raw)
    @Expect(info.version, "2.0.0")
    @Expect(info.buildTime, "2026-12-23 20:00")
    @Expect(info.buildId, "202612232000")
    @Expect(info.targetApi, "26")
}

@Test
func testParseBuildInfoMissingFallsBack(): Unit {
    let empty = parseBuildInfo("")
    @Expect(empty.version, BUILD_INFO_FALLBACK)
    @Expect(empty.targetApi, BUILD_INFO_FALLBACK)

    let partial = parseBuildInfo("{\n  \"APP_VERSION\": \"2.0.0\"\n}\n")
    @Expect(partial.version, "2.0.0")
    @Expect(partial.buildTime, BUILD_INFO_FALLBACK)
}
