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
    let collapsed = ArrayList<String>()
    collapsed.add("prod")
    let rows = buildConnRows(labels, groups, folders, collapsed)
    // 未分组(含 b) + prod(已展开, 含 a)：folder, entry(b), folder, entry(a)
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
    // 命名文件夹默认折叠：即使状态集合为空，也只出标题行
    let rows = buildConnRows(labels, groups, folders, ArrayList<String>())
    @Expect(rows.size, 1)
    @Expect(rows[0].kind, "folder")
    @Expect(rows[0].expanded, false)
}

@Test
func testDescAndFolderCount(): Unit {
    let labels = ArrayList<String>()
    labels.add("a")
    labels.add("b")
    labels.add("c")
    let groups = ArrayList<String>()
    groups.add("prod")
    groups.add("prod")
    groups.add("")
    let folders = ArrayList<String>()
    folders.add("prod")
    let descs = ArrayList<String>()
    descs.add("redis://1.1.1.1:6379/0")
    descs.add("redis://2.2.2.2:6379/1")
    descs.add("redis://3.3.3.3:6379/2")
    let openedFolders = ArrayList<String>()
    openedFolders.add("prod")
    let rows = buildConnRows(labels, groups, folders, openedFolders, descs: descs)
    // 未分组(c,count=1) + prod 已展开(a,b,count=2)
    @Expect(rows.size, 5)
    @Expect(rows[0].kind, "folder")
    @Expect(rows[0].count, 1)
    @Expect(rows[1].label, "c")
    @Expect(rows[1].desc, "redis://3.3.3.3:6379/2")
    @Expect(rows[2].label, "prod")
    @Expect(rows[2].count, 2)
    @Expect(rows[3].desc, "redis://1.1.1.1:6379/0")
    @Expect(rows[4].desc, "redis://2.2.2.2:6379/1")
}