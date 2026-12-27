package reddy_engine.test

import reddy_engine.*
import std.collection.ArrayList
import std.unittest.*
import std.unittest.testmacro.*

func connMake(id: String, name: String, host: String, port: Int64): ConnNode {
    return ConnNode(id, name, host, port)
}

func connFindRow(rows: Array<ConnTreeRow>, id: String): ?ConnTreeRow {
    for (row in rows) {
        if (row.id == id) {
            return Some(row)
        }
    }
    return None
}

@Test
func testConnNamesAndExpansion(): Unit {
    let east2 = connMake("2", "", "10.0.1.2", 6380)
    let east1 = connMake("1", "生产缓存", "10.0.1.1", 6379)
    @Expect(connNameOf(east2), "10.0.1.2:6380")
    @Expect(connNameOf(east1), "生产缓存")
    let expanded = connToggleExpanded([], "fa")
    @Expect(expanded.size, 1)
    @Expect(expanded[0], "fa")
    @Expect(connIsExpanded(connToggleExpanded(connToggleExpanded([], "fa"), "fa"), "fa"), false)
    @Expect(connIsExpanded(connToggleExpanded(connToggleExpanded([], "fa"), "fb"), "fa"), true)
}

@Test
func testConnTreeRowsCollapsedAndExpanded(): Unit {
    let east1 = connMake("1", "生产缓存", "10.0.1.1", 6379)
    let east2 = connMake("2", "", "10.0.1.2", 6380)
    let plain = connMake("3", "local", "127.0.0.1", 6379)
    let entries: Array<ConnNode> = [east1, east2, plain]
    let folders: Array<ConnFolder> = [ConnFolder("fa", "华东"), ConnFolder("fb", "空分组")]
    let nodes: Array<ConnTreeNode> = [
        ConnTreeNode(CONN_TREE_FOLDER, "fa", ""),
        ConnTreeNode(CONN_TREE_ENTRY, "1", "fa"),
        ConnTreeNode(CONN_TREE_ENTRY, "2", "fa"),
        ConnTreeNode(CONN_TREE_FOLDER, "fb", ""),
        ConnTreeNode(CONN_TREE_ENTRY, "3", "")
    ]
    let collapsed = connTreeRows(nodes, folders, entries, [])
    @Expect(collapsed.size, 3)
    @Expect(collapsed[0].name, "华东")
    @Expect(collapsed[0].count, 2)
    @Expect(collapsed[1].count, 0)
    @Expect(collapsed[2].id, "3")
    @Expect(collapsed[2].depth, 0)

    let openRows = connTreeRows(nodes, folders, entries, connToggleExpanded([], "fa"))
    @Expect(openRows.size, 5)
    @Expect(openRows[1].id, "1")
    @Expect(openRows[1].depth, 1)
    @Expect(openRows[2].id, "2")
}

@Test
func testConnMoveInsertReorderAndReject(): Unit {
    let plain = connMake("3", "local", "127.0.0.1", 6379)
    let entries: Array<ConnNode> = [connMake("1", "a", "h", 1), connMake("2", "b", "h", 2), plain]
    let folders: Array<ConnFolder> = [ConnFolder("fa", "华东"), ConnFolder("fb", "空分组")]
    let nodes: Array<ConnTreeNode> = [
        ConnTreeNode(CONN_TREE_FOLDER, "fa", ""),
        ConnTreeNode(CONN_TREE_ENTRY, "1", "fa"),
        ConnTreeNode(CONN_TREE_ENTRY, "2", "fa"),
        ConnTreeNode(CONN_TREE_FOLDER, "fb", ""),
        ConnTreeNode(CONN_TREE_ENTRY, "3", "")
    ]
    let cross = connMoveNode(nodes, "2", "", "3")
    match (connFindNodePublic(cross, "2")) {
        case Some(node) => @Expect(node.parentId, "")
        case None => @Expect("missing", "2")
    }
    let crossRows = connTreeRows(cross, folders, entries, [])
    @Expect(crossRows[2].id, "2")
    @Expect(crossRows[3].id, "3")
    match (connFindRow(crossRows, "fa")) {
        case Some(row) => @Expect(row.count, 1)
        case None => @Expect("missing", "fa")
    }
    let reorder = connMoveNode(nodes, "1", "fa", "2")
    let pair = connTreeRows(reorder, folders, entries, ["fa"])
    @Expect(pair[1].id, "1")

    let append = connMoveNode(nodes, "3", "fa", "")
    match (connFindNodePublic(append, "3")) {
        case Some(node) => @Expect(node.parentId, "fa")
        case None => @Expect("missing", "3")
    }
    let stray = connMoveNode(nodes, "3", "", "2")
    @Expect(stray.size, 5)
    let movedFolder = connMoveNode(nodes, "fb", "fa", "")
    match (connFindNodePublic(movedFolder, "fb")) {
        case Some(node) => @Expect(node.parentId, "fa")
        case None => @Expect("missing", "fb")
    }
    let intoSelf = connMoveNode(nodes, "fa", "fa", "")
    match (connFindNodePublic(intoSelf, "fa")) {
        case Some(node) => @Expect(node.parentId, "")
        case None => @Expect("missing", "fa")
    }
    let nested = connMoveNode(movedFolder, "fa", "fb", "")
    match (connFindNodePublic(nested, "fa")) {
        case Some(node) => @Expect(node.parentId, "")
        case None => @Expect("missing", "fa")
    }
    @Expect(connMoveNode(nodes, "3", "ghost", "").size, nodes.size)
}

func connFindNodePublic(nodes: Array<ConnTreeNode>, id: String): ?ConnTreeNode {
    for (node in nodes) {
        if (node.id == id) {
            return Some(node)
        }
    }
    return None
}

@Test
func testConnDepthLimit(): Unit {
    let folders: Array<ConnFolder> = [ConnFolder("fa", "华东")]
    let nodes = ArrayList<ConnTreeNode>()
    nodes.add(ConnTreeNode(CONN_TREE_FOLDER, "fa", ""))
    var prev = "fa"
    var i: Int64 = 0
    while (i < MAX_CONN_DEPTH + 2) {
        let id = "d" + i.toString()
        nodes.add(ConnTreeNode(CONN_TREE_FOLDER, id, prev))
        prev = id
        i += 1
    }
    nodes.add(ConnTreeNode(CONN_TREE_ENTRY, "x", ""))
    let deepTry = connMoveNode(nodes.toArray(), "x", prev, "")
    match (connFindNodePublic(deepTry, "x")) {
        case Some(node) => @Expect(node.parentId, "")
        case None => @Expect("missing", "x")
    }
}

@Test
func testConnFolderCreateRenameDelete(): Unit {
    let nodes: Array<ConnTreeNode> = [
        ConnTreeNode(CONN_TREE_FOLDER, "fa", ""),
        ConnTreeNode(CONN_TREE_ENTRY, "1", "fa"),
        ConnTreeNode(CONN_TREE_ENTRY, "2", "fa"),
        ConnTreeNode(CONN_TREE_FOLDER, "fb", ""),
        ConnTreeNode(CONN_TREE_ENTRY, "3", "")
    ]
    let folders: Array<ConnFolder> = [ConnFolder("fa", "华东"), ConnFolder("fb", "空分组")]
    let created = addFolder(nodes, folders, "", "华北", "fc")
    @Expect(created.changed, true)
    @Expect(created.folders.size, 3)
    @Expect(created.folders[2].name, "华北")
    match (connFindNodePublic(created.nodes, "fc")) {
        case Some(node) => @Expect(node.parentId, "")
        case None => @Expect("missing", "fc")
    }
    @Expect(addFolder(nodes, folders, "", "华东", "fd").changed, false)
    @Expect(addFolder(nodes, folders, "fa", "华东", "fd").changed, true)
    @Expect(addFolder(nodes, folders, "", "   ", "fd").changed, false)

    let renamed = renameFolder(folders, "fa", "东南")
    @Expect(renamed.changed, true)
    @Expect(renamed.folders[0].name, "东南")
    @Expect(renameFolder(folders, "fa", "  ").changed, false)

    let nestedTree: Array<ConnTreeNode> = [
        ConnTreeNode(CONN_TREE_FOLDER, "fa", ""),
        ConnTreeNode(CONN_TREE_FOLDER, "fsub", "fa"),
        ConnTreeNode(CONN_TREE_ENTRY, "1", "fa"),
        ConnTreeNode(CONN_TREE_ENTRY, "2", "fsub"),
        ConnTreeNode(CONN_TREE_ENTRY, "3", "")
    ]
    let nestedFolders: Array<ConnFolder> = [ConnFolder("fa", "华东"), ConnFolder("fsub", "子机")]
    let deleted = deleteFolder(nestedTree, nestedFolders, "fa", false)
    @Expect(deleted.changed, true)
    @Expect(deleted.folders.size, 0)
    var droppedFolder = false
    var entriesRescued = 0
    for (node in deleted.nodes) {
        if (node.id == "fsub") {
            droppedFolder = true
        }
        if (node.kind == CONN_TREE_ENTRY) {
            entriesRescued += 1
            @Expect(node.parentId, "")
        }
    }
    @Expect(droppedFolder, false)
    @Expect(entriesRescued, 3)
    @Expect(removeEntryNode(nestedTree, "1").size, 4)

    let deepTree: Array<ConnTreeNode> = [
        ConnTreeNode(CONN_TREE_FOLDER, "root", ""),
        ConnTreeNode(CONN_TREE_FOLDER, "mid", "root"),
        ConnTreeNode(CONN_TREE_FOLDER, "leaf", "mid"),
        ConnTreeNode(CONN_TREE_ENTRY, "a", "mid"),
        ConnTreeNode(CONN_TREE_ENTRY, "b", "leaf")
    ]
    let deepFolders: Array<ConnFolder> = [
        ConnFolder("root", "生产"), ConnFolder("mid", "华东"), ConnFolder("leaf", "子机")
    ]
    let deepKeep = deleteFolder(deepTree, deepFolders, "mid", false)
    var kept = 0
    for (node in deepKeep.nodes) {
        if (node.kind == CONN_TREE_ENTRY) {
            kept += 1
            @Expect(node.parentId, "root")
        }
    }
    @Expect(kept, 2)
    let deepDrop = deleteFolder(deepTree, deepFolders, "mid", true)
    @Expect(deepDrop.removedEntries.size, 2)
    for (node in deepDrop.nodes) {
        @Expect(node.kind != CONN_TREE_ENTRY, true)
    }
}

@Test
func testConnTreeBrokenDataContained(): Unit {
    let folders: Array<ConnFolder> = [ConnFolder("fa", "华东")]
    let entries: Array<ConnNode> = [connMake("1", "a", "h", 1), connMake("2", "b", "h", 2)]
    let broken: Array<ConnTreeNode> = [
        ConnTreeNode(CONN_TREE_FOLDER, "fa", ""),
        ConnTreeNode(CONN_TREE_ENTRY, "1", "fa"),
        ConnTreeNode(CONN_TREE_ENTRY, "2", "ghost"),
        ConnTreeNode(CONN_TREE_FOLDER, "fx", "fy"),
        ConnTreeNode(CONN_TREE_FOLDER, "fy", "fx"),
        ConnTreeNode(CONN_TREE_FOLDER, "fz", "fx"),
        ConnTreeNode(CONN_TREE_ENTRY, "9", "")
    ]
    let rows = connTreeRows(broken, folders, entries, [])
    var sawTwo = false
    var sawNine = false
    for (row in rows) {
        if (row.id == "2") {
            sawTwo = true
            @Expect(row.depth, 0)
        }
        if (row.id == "9") {
            sawNine = true
        }
    }
    @Expect(sawTwo, true)
    @Expect(sawNine, false)
}
