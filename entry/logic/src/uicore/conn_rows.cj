package reddy_logic.uicore

import std.collection.ArrayList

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

    public init(kind: String, label: String, group: String, entryIndex: Int64, expanded: Bool, indent: Bool,
        desc!: String = "", count!: Int64 = 0, topology!: String = "", tls!: Bool = false) {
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

func countGroup(groups: ArrayList<String>, name: String): Int64 {
    var total: Int64 = 0
    for (g in groups) {
        if (g == name) {
            total += 1
        }
    }
    return total
}

public func buildConnRows(labels: ArrayList<String>, groups: ArrayList<String>, folders: ArrayList<String>,
    collapsed: ArrayList<String>, descs!: ArrayList<String> = ArrayList<String>(),
    topologies!: ArrayList<String> = ArrayList<String>(),
    tlsFlags!: ArrayList<Bool> = ArrayList<Bool>()): ArrayList<ConnRow> {
    let rows = ArrayList<ConnRow>()
    let ungrouped = ArrayList<Int64>()
    var i: Int64 = 0
    while (i < labels.size) {
        let g = groupAt(groups, i)
        if (g.size == 0 || !listHas(folders, g)) {
            ungrouped.add(i)
        }
        i += 1
    }
    if (ungrouped.size > 0) {
        // 参考版没有「未分组」表头：顶层连接直接铺卡片，不缩进、不带引导线。
        for (index in ungrouped) {
            rows.add(ConnRow("entry", labels[index], "", index, true, false, desc: textAt(descs, index),
                topology: textAt(topologies, index), tls: boolAt(tlsFlags, index)))
        }
    }
    for (folder in folders) {
        // 命名文件夹默认折叠；`collapsed` 集合在这里记录「已展开」的文件夹，
        // 与未分组（默认展开、集合记录「已折叠」）相反，保证新文件夹先收起来。
        let opened = listHas(collapsed, folder)
        rows.add(ConnRow("folder", folder, folder, -1, opened, false, count: countGroup(groups, folder)))
        if (opened) {
            var j: Int64 = 0
            while (j < labels.size) {
                if (groupAt(groups, j) == folder) {
                    rows.add(ConnRow("entry", labels[j], folder, j, true, true, desc: textAt(descs, j),
                        topology: textAt(topologies, j), tls: boolAt(tlsFlags, j)))
                }
                j += 1
            }
        }
    }
    return rows
}
