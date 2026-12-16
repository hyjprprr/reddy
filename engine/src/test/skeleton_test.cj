package reddy_engine.test

import reddy_engine.format.*
import reddy_engine.data.*
import reddy_engine.shell.*
import std.unittest.*
import std.unittest.testmacro.*

@Test
func testFormatSkeletonExposesKnownFormats(): Unit {
    let formats = knownFormats()
    @Expect(formats.size, 4)
    @Expect(formats[0], FORMAT_TEXT)
    @Expect(formats[1], FORMAT_JSON)
}

@Test
func testDataSkeletonPageRequest(): Unit {
    let request = PageRequest("user:1", "0", 64)
    @Expect(request.key, "user:1")
    @Expect(request.cursor, "0")
    @Expect(request.count, 64)
    @Expect(knownTypes().contains(T_UNKNOWN), true)
}

@Test
func testShellSkeletonTreeRow(): Unit {
    let group = TreeRow(TREE_ROW_GROUP, "user:", "user", 3)
    let leaf = TreeRow(TREE_ROW_KEY, "user:1", "1", 1)
    @Expect(isGroupRow(group), true)
    @Expect(isGroupRow(leaf), false)
}
