package reddy_engine.test

import reddy_engine.*
import reddy_engine.format.*
import reddy_engine.shell.*
import std.unittest.*
import std.unittest.testmacro.*

@Test
func testFormatSkeletonExposesKnownFormats(): Unit {
    let formats = KNOWN_FORMATS
    @Expect(formats.size, 14)
    @Expect(formats[0], F_TEXT)
    @Expect(formats[1], F_JSON)
    @Expect(formats.contains(F_HEX), true)
    @Expect(formats.contains(F_BINARY), true)
    @Expect(confidenceText(0.973), "97%")
}

@Test
func testDataSkeletonPageRequest(): Unit {
    let request = PageRequest.first(64)
    request.cursor = "0"
    @Expect(request.cursor, "0")
    @Expect(request.offset, 0)
    @Expect(request.limit, 64)
    @Expect(knownTypes().contains(T_UNKNOWN), true)
}

@Test
func testShellSkeletonTreeRow(): Unit {
    let group = TreeRow(TREE_ROW_GROUP, "user:", "user", 3)
    let leaf = TreeRow(TREE_ROW_KEY, "user:1", "1", 1)
    @Expect(isGroupRow(group), true)
    @Expect(isGroupRow(leaf), false)
}
