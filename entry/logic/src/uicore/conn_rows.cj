package reddy_logic.uicore

import std.collection.ArrayList
import reddy_engine.{folderPathIsUnder, folderPathLeaf, folderPathParent, folderPathsNormalized}

/*
 * 连接文件夹树（一级）的行模型。
 * 把「档案标签 + 分组 + 文件夹列表 + 折叠集合 + 描述」摊平成一串可渲染的行：
 *   folder 行：文件夹标题（可展开/折叠）+ 子项计数；
 *   entry 行：具体连接（带 entryIndex 指回原数组，indent 表示在文件夹内）+ 地址描述行。
 * 纯逻辑，便于单测；UI 只按行渲染。
 */

public class ConnRow {
    public let kind: String
    public let label: String
    public let group: String
    public let entryIndex: Int64
    public let expanded: Bool
    public let indent: Bool
    public let desc: String
    public let count: Int64
    public let topology: String
    public let tls: Bool
    public let pending: Bool
    public let depth: Int64

    public init(kind: String, label: String, group: String, entryIndex: Int64, expanded: Bool, indent: Bool,
        desc!: String = "", count!: Int64 = 0, topology!: String = "", tls!: Bool = false,
        pending!: Bool = false, depth!: Int64 = 0) {
        this.kind = kind
        this.label = label
        this.group = group
        this.entryIndex = entryIndex
        this.expanded = expanded
        this.indent = indent
        this.desc = desc
        this.count = count
        this.topology = topology
        this.tls = tls
        this.pending = pending
        this.depth = depth
    }
}

public let CONN_UNGROUPED: String = "未分组"

func listHas(items: ArrayList<String>, value: String): Bool {
    for (item in items) {
        if (item == value) {
            return true
        }
    }
    return false
}

func groupAt(groups: ArrayList<String>, index: Int64): String {
    if (index < groups.size) {
        return groups[index]
    }
    return ""
}

func textAt(items: ArrayList<String>, index: Int64): String {
    if (index < items.size) {
        return items[index]
    }
    return ""
}

func boolAt(items: ArrayList<Bool>, index: Int64): Bool {
    if (index >= 0 && index < items.size) {
        return items[index]
    }
    return false
}

/** 文件夹自身 + 全部后代的连接数（父分组计数包含子分组）。 */
func countFolderSubtree(groups: ArrayList<String>, folder: String): Int64 {
    var total: Int64 = 0
    for (g in groups) {
        if (g.size > 0 && folderPathIsUnder(g, folder)) {
            total += 1
        }
    }
    return total
}

func appendEntryRow(rows: ArrayList<ConnRow>, index: Int64, group: String, depth: Int64,
    labels: ArrayList<String>, descs: ArrayList<String>, topologies: ArrayList<String>,
    tlsFlags: ArrayList<Bool>, pendingFlags: ArrayList<Bool>): Unit {
    rows.add(ConnRow("entry", labels[index], group, index, true, depth > 0, desc: textAt(descs, index),
        topology: textAt(topologies, index), tls: boolAt(tlsFlags, index),
        pending: boolAt(pendingFlags, index), depth: depth))
}

func childFolders(folders: ArrayList<String>, parent: String): ArrayList<String> {
    let out = ArrayList<String>()
    for (folder in folders) {
        if (folderPathParent(folder) == parent) {
            out.add(folder)
        }
    }
    return out
}

func appendFolderRows(rows: ArrayList<ConnRow>, folder: String, depth: Int64, expanded: ArrayList<String>,
    groups: ArrayList<String>, folders: ArrayList<String>, labels: ArrayList<String>,
    descs: ArrayList<String>, topologies: ArrayList<String>, tlsFlags: ArrayList<Bool>,
    pendingFlags: ArrayList<Bool>): Unit {
    // `expanded` 记录「已展开」的文件夹路径；新文件夹默认折叠。
    let opened = listHas(expanded, folder)
    rows.add(ConnRow("folder", folderPathLeaf(folder), folder, -1, opened, depth > 0,
        count: countFolderSubtree(groups, folder), depth: depth))
    if (!opened) {
        return
    }
    var i: Int64 = 0
    while (i < labels.size) {
        if (groupAt(groups, i) == folder) {
            appendEntryRow(rows, i, folder, depth + 1, labels, descs, topologies, tlsFlags, pendingFlags)
        }
        i += 1
    }
    for (child in childFolders(folders, folder)) {
        appendFolderRows(rows, child, depth + 1, expanded, groups, folders, labels, descs, topologies, tlsFlags,
            pendingFlags)
    }
}

public func buildConnRows(labels: ArrayList<String>, groups: ArrayList<String>, folders: ArrayList<String>,
    collapsed: ArrayList<String>, descs!: ArrayList<String> = ArrayList<String>(),
    topologies!: ArrayList<String> = ArrayList<String>(),
    tlsFlags!: ArrayList<Bool> = ArrayList<Bool>(),
    pendingFlags!: ArrayList<Bool> = ArrayList<Bool>()): ArrayList<ConnRow> {
    let rows = ArrayList<ConnRow>()
    // 兼容只存叶子的老数据：补全 A / B 的父级 A，树才能正确分层。
    let treeFolders = folderPathsNormalized(folders)
    var i: Int64 = 0
    while (i < labels.size) {
        let g = groupAt(groups, i)
        if (g.size == 0 || !listHas(treeFolders, g)) {
            // 参考版没有「未分组」表头：顶层连接直接铺卡片，不缩进、不带引导线。
            appendEntryRow(rows, i, "", 0, labels, descs, topologies, tlsFlags, pendingFlags)
        }
        i += 1
    }
    for (folder in treeFolders) {
        if (folderPathParent(folder).size == 0) {
            appendFolderRows(rows, folder, 0, collapsed, groups, treeFolders, labels, descs, topologies, tlsFlags,
                pendingFlags)
        }
    }
    return rows
}
