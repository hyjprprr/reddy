package reddy_logic.test

import reddy_logic.uicore.*
import std.collection.ArrayList
import std.unittest.*
import std.unittest.testmacro.*

@Test
func testUngroupedOnly(): Unit {
    let labels = ArrayList<String>()
    labels.add("a")
    labels.add("b")
    let rows = buildConnRows(labels, ArrayList<String>(), ArrayList<String>(), ArrayList<String>())
    @Expect(rows.size, 3)
    @Expect(rows[0].kind, "folder")
    @Expect(rows[0].label, CONN_UNGROUPED)
    @Expect(rows[1].kind, "entry")
    @Expect(rows[1].entryIndex, 0)
    @Expect(rows[2].entryIndex, 1)
}

@Test
func testFolderGroupsEntries(): Unit {
    let labels = ArrayList<String>()
    labels.add("a")
    labels.add("b")
    let groups = ArrayList<String>()
    groups.add("prod")
    groups.add("")
    let folders = ArrayList<String>()
    folders.add("prod")
    let rows = buildConnRows(labels, groups, folders, ArrayList<String>())
    // 未分组(含 b) + prod(含 a)：folder, entry(b), folder, entry(a)
    @Expect(rows.size, 4)
    @Expect(rows[0].label, CONN_UNGROUPED)
    @Expect(rows[1].entryIndex, 1)
    @Expect(rows[2].label, "prod")
    @Expect(rows[3].entryIndex, 0)
    @Expect(rows[3].indent, true)
}

@Test
func testCollapsedHidesEntries(): Unit {
    let labels = ArrayList<String>()
    labels.add("a")
    let groups = ArrayList<String>()
    groups.add("prod")
    let folders = ArrayList<String>()
    folders.add("prod")
    let collapsed = ArrayList<String>()
    collapsed.add("prod")
    let rows = buildConnRows(labels, groups, folders, collapsed)
    // 无未分组；prod 折叠只剩标题
    @Expect(rows.size, 1)
    @Expect(rows[0].kind, "folder")
    @Expect(rows[0].expanded, false)
}