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

func joinOrder(order: ArrayList<Int64>): String {
    var out = ""
    for (idx in order) {
        if (out.size > 0) {
            out += ","
        }
        out += idx.toString()
    }
    return out
}

func joinGroups(groups: ArrayList<String>): String {
    var out = ""
    for (g in groups) {
        if (out.size > 0) {
            out += ","
        }
        out += "[" + g + "]"
    }
    return out
}

func strList(items: Array<String>): ArrayList<String> {
    let list = ArrayList<String>()
    for (item in items) {
        list.add(item)
    }
    return list
}

@Test
func testReorderOrderForward(): Unit {
    @Expect(joinOrder(reorderOrder(3, 0, 2)), "1,2,0")
}

@Test
func testReorderOrderBackward(): Unit {
    @Expect(joinOrder(reorderOrder(3, 2, 0)), "2,0,1")
}

@Test
func testReorderOrderBoundaries(): Unit {
    @Expect(joinOrder(reorderOrder(3, -1, 1)), "0,1,2")
    @Expect(joinOrder(reorderOrder(3, 0, 5)), "0,1,2")
    @Expect(joinOrder(reorderOrder(3, 1, 1)), "0,1,2")
    @Expect(joinOrder(reorderOrder(0, 0, 1)), "")
}

@Test
func testReorderProfileSameGroup(): Unit {
    let result = reorderProfile(strList(["", "", ""]), 0, 2, "")
    @Expect(joinOrder(result.order), "1,2,0")
    @Expect(joinGroups(result.groups), "[],[],[]")
}

@Test
func testReorderProfileWithinFolder(): Unit {
    let result = reorderProfile(strList(["f", "f", "f"]), 0, 1, "f")
    @Expect(joinOrder(result.order), "1,0,2")
    @Expect(joinGroups(result.groups), "[f],[f],[f]")
}

@Test
func testReorderProfileCrossGroupIntoFolder(): Unit {
    let result = reorderProfile(strList(["", "f", "f"]), 0, 2, "f")
    @Expect(joinOrder(result.order), "1,2,0")
    @Expect(joinGroups(result.groups), "[f],[f],[f]")
}

@Test
func testReorderProfileMoveOutToUngrouped(): Unit {
    let result = reorderProfile(strList(["f", "", "g"]), 0, 1, "")
    @Expect(joinOrder(result.order), "1,0,2")
    @Expect(joinGroups(result.groups), "[],[],[g]")
}

@Test
func testReorderProfileTopAndBottomEdge(): Unit {
    let top = reorderProfile(strList(["f", "f"]), 1, 0, "")
    @Expect(joinOrder(top.order), "1,0")
    @Expect(joinGroups(top.groups), "[],[f]")
    let bottom = reorderProfile(strList(["f", "u"]), 0, 1, "")
    @Expect(joinOrder(bottom.order), "1,0")
    @Expect(joinGroups(bottom.groups), "[u],[]")
}

@Test
func testReorderProfileBoundaries(): Unit {
    let low = reorderProfile(strList(["", "f"]), -1, 1, "f")
    @Expect(joinOrder(low.order), "0,1")
    @Expect(joinGroups(low.groups), "[],[f]")
    let high = reorderProfile(strList(["", "f"]), 0, 5, "f")
    @Expect(joinOrder(high.order), "0,1")
    @Expect(joinGroups(high.groups), "[],[f]")
    let empty = reorderProfile(ArrayList<String>(), 0, 1, "f")
    @Expect(joinOrder(empty.order), "")
    @Expect(joinGroups(empty.groups), "")
}

@Test
func testMoveToGroup(): Unit {
    let moved = moveToGroup(strList(["", "f", ""]), 0, "f")
    @Expect(joinGroups(moved), "[f],[f],[]")
    let invalid = moveToGroup(strList(["", "f"]), 9, "f")
    @Expect(joinGroups(invalid), "[],[f]")
}

@Test
func testReorderFolder(): Unit {
    @Expect(joinGroups(reorderFolder(strList(["a", "b", "c"]), 2, 0)), "[c],[a],[b]")
    @Expect(joinGroups(reorderFolder(strList(["a", "b", "c"]), 0, 2)), "[b],[c],[a]")
    @Expect(joinGroups(reorderFolder(strList(["a", "b", "c"]), -1, 1)), "[a],[b],[c]")
    @Expect(joinGroups(reorderFolder(strList(["a", "b", "c"]), 0, 5)), "[a],[b],[c]")
    @Expect(joinGroups(reorderFolder(strList(["a", "b", "c"]), 1, 1)), "[a],[b],[c]")
}
