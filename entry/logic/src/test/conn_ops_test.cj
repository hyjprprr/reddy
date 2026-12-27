package reddy_logic.test

import reddy_logic.uicore.*
import std.collection.ArrayList
import std.unittest.*
import std.unittest.testmacro.*

@Test
func testCopyNameBase(): Unit {
    @Expect(copyName("prod"), "prod_Copy")
}

@Test
func testUniqueCopyNameFree(): Unit {
    let names = ArrayList<String>()
    names.add("prod")
    @Expect(uniqueCopyName("prod", names), "prod_Copy")
}

@Test
func testUniqueCopyNameFirstCollision(): Unit {
    let names = ArrayList<String>()
    names.add("prod")
    names.add("prod_Copy")
    @Expect(uniqueCopyName("prod", names), "prod_Copy2")
}

@Test
func testUniqueCopyNameSecondCollision(): Unit {
    let names = ArrayList<String>()
    names.add("prod")
    names.add("prod_Copy")
    names.add("prod_Copy2")
    @Expect(uniqueCopyName("prod", names), "prod_Copy3")
}

@Test
func testUniqueFolderCopyNameEmptyShell(): Unit {
    let folders = ArrayList<String>()
    folders.add("cache")
    folders.add("cache_Copy")
    // 只返回空壳名，不复制子连接。
    @Expect(uniqueFolderCopyName("cache", folders), "cache_Copy2")
}
