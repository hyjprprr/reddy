package reddy_logic.uicore

import std.collection.ArrayList

/*
 * 连接文件夹树（一级）的行模型。
 * 把「档案标签 + 分组 + 文件夹列表 + 折叠集合」摊平成一串可渲染的行：
 *   folder 行：文件夹标题（可展开/折叠）；
 *   entry 行：具体连接（带 entryIndex 指回原数组，indent 表示在文件夹内）。
 * 纯逻辑，便于单测；UI 只按行渲染。
 */

public class ConnRow {
    public let kind: String
    public let label: String
    public let group: String
    public let entryIndex: Int64
    public let expanded: Bool
    public let indent: Bool

    public init(kind: String, label: String, group: String, entryIndex: Int64, expanded: Bool, indent: Bool) {
        this.kind = kind
        this.label = label
        this.group = group
        this.entryIndex = entryIndex
        this.expanded = expanded
        this.indent = indent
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

public func buildConnRows(labels: ArrayList<String>, groups: ArrayList<String>, folders: ArrayList<String>,
    collapsed: ArrayList<String>): ArrayList<ConnRow> {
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
        let folded = listHas(collapsed, CONN_UNGROUPED)
        rows.add(ConnRow("folder", CONN_UNGROUPED, CONN_UNGROUPED, -1, !folded, false))
        if (!folded) {
            for (index in ungrouped) {
                rows.add(ConnRow("entry", labels[index], "", index, true, false))
            }
        }
    }
    for (folder in folders) {
        let folded = listHas(collapsed, folder)
        rows.add(ConnRow("folder", folder, folder, -1, !folded, false))
        if (!folded) {
            var j: Int64 = 0
            while (j < labels.size) {
                if (groupAt(groups, j) == folder) {
                    rows.add(ConnRow("entry", labels[j], folder, j, true, true))
                }
                j += 1
            }
        }
    }
    return rows
}