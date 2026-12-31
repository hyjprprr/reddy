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
    // 顶层连接直接铺卡片，不再有「未分组」表头。
    @Expect(rows.size, 2)
    @Expect(rows[0].kind, "entry")
    @Expect(rows[0].entryIndex, 0)
    @Expect(rows[0].indent, false)
    @Expect(rows[1].entryIndex, 1)
    @Expect(rows[1].indent, false)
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
    // 未分组 b 直接铺卡片 + prod(已展开, 含 a)：entry(b), folder(prod), entry(a)
    @Expect(rows.size, 3)
    @Expect(rows[0].kind, "entry")
    @Expect(rows[0].entryIndex, 1)
    @Expect(rows[0].indent, false)
    @Expect(rows[1].label, "prod")
    @Expect(rows[2].entryIndex, 0)
    @Expect(rows[2].indent, true)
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
func testNestedFoldersFlattenWithDepth(): Unit {
    let labels = ArrayList<String>()
    labels.add("child-entry")
    let groups = ArrayList<String>()
    groups.add("A / B")
    let folders = ArrayList<String>()
    folders.add("A")
    folders.add("A / B")
    let expanded = ArrayList<String>()
    expanded.add("A")
    expanded.add("A / B")
    let rows = buildConnRows(labels, groups, folders, expanded)
    @Expect(rows.size, 3)
    @Expect(rows[0].kind, "folder")
    @Expect(rows[0].label, "A")
    @Expect(rows[0].depth, 0)
    @Expect(rows[0].count, 1)
    @Expect(rows[1].label, "B")
    @Expect(rows[1].depth, 1)
    @Expect(rows[2].label, "child-entry")
    @Expect(rows[2].depth, 2)
}

@Test
func testNestedFolderHiddenWhenParentCollapsed(): Unit {
    let labels = ArrayList<String>()
    labels.add("child-entry")
    let groups = ArrayList<String>()
    groups.add("A / B")
    let folders = ArrayList<String>()
    folders.add("A")
    folders.add("A / B")
    let expanded = ArrayList<String>()
    expanded.add("A / B")
    let rows = buildConnRows(labels, groups, folders, expanded)
    // 父 A 未展开：只显示 A，子文件夹与连接都不出现。
    @Expect(rows.size, 1)
    @Expect(rows[0].label, "A")
    @Expect(rows[0].expanded, false)
}

@Test
func testPendingFlagFollowsEntry(): Unit {
    let labels = ArrayList<String>()
    labels.add("a")
    labels.add("b")
    let groups = ArrayList<String>()
    groups.add("prod")
    groups.add("")
    let folders = ArrayList<String>()
    folders.add("prod")
    let opened = ArrayList<String>()
    opened.add("prod")
    let pendingFlags = ArrayList<Bool>()
    pendingFlags.add(true)
    pendingFlags.add(false)
    let rows = buildConnRows(labels, groups, folders, opened, pendingFlags: pendingFlags)
    // 未分组 b（不待补全）+ prod 已展开 a（待补全）
    @Expect(rows.size, 3)
    @Expect(rows[0].label, "b")
    @Expect(rows[0].pending, false)
    @Expect(rows[2].label, "a")
    @Expect(rows[2].pending, true)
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
    // 未分组 c 直接铺卡片 + prod 已展开(a,b,count=2)
    @Expect(rows.size, 4)
    @Expect(rows[0].kind, "entry")
    @Expect(rows[0].label, "c")
    @Expect(rows[0].desc, "redis://3.3.3.3:6379/2")
    @Expect(rows[1].label, "prod")
    @Expect(rows[1].count, 2)
    @Expect(rows[2].desc, "redis://1.1.1.1:6379/0")
    @Expect(rows[3].desc, "redis://2.2.2.2:6379/1")
}