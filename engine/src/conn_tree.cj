package reddy_engine

import std.collection.ArrayList
import reddy_engine.i18n.tr
import std.collection.HashMap
import reddy_engine.core.trimWhitespace

/**
 * 连接列表的树形分组模型。
 *
 * 文件夹是独立实体（id + 名字），层级与顺序由 nodes 这张「节点全序表」表达：
 * 每个节点带 kind/parentId，数组里的相对顺序就是同辈兄弟的展示顺序。
 * 界面不递归渲染树：treeRows 把树摊成带 depth 的平铺行。
 */
public const CONN_TREE_FOLDER: String = "folder"
public const CONN_TREE_ENTRY: String = "entry"
public const UNGROUPED_LABEL: String = "未分组" // i18n-ignore: tech
/** 树能嵌套的最大层数。 */
public const MAX_CONN_DEPTH: Int64 = 6

public class ConnFolder {
    public let id: String
    public let name: String

    public init(id: String, name: String) {
        this.id = id
        this.name = name
    }
}

public class ConnTreeNode {
    public let kind: String
    public let id: String
    public let parentId: String

    public init(kind: String, id: String, parentId: String) {
        this.kind = kind
        this.id = id
        this.parentId = parentId
    }
}

/** 连接实体：引擎侧只保留展示与状态需要的字段。 */
public class ConnNode {
    public let id: String
    public var name: String
    public var host: String
    public var port: Int64
    public var status: String = "idle"
    public var serverVersion: String = ""
    public var serverRole: String = ""
    public var serverMode: String = ""

    public init(id: String, name: String, host: String, port: Int64) {
        this.id = id
        this.name = name
        this.host = host
        this.port = port
    }

    public func displayName(): String {
        let value = trimWhitespace(this.name)
        if (value.size > 0) {
            return value
        }
        return this.host + ":" + this.port.toString()
    }

    public func applyServerInfo(version: String, role: String, mode: String): Bool {
        let nextVersion = if (trimWhitespace(version).size > 0) { trimWhitespace(version) } else { this.serverVersion }
        let nextRole = trimWhitespace(role)
        let nextMode = trimWhitespace(mode)
        if (nextVersion == this.serverVersion && nextRole == this.serverRole && nextMode == this.serverMode) {
            return false
        }
        this.serverVersion = nextVersion
        this.serverRole = nextRole
        this.serverMode = nextMode
        return true
    }

    public func roleModeHint(): String {
        if (this.serverRole.size > 0 && this.serverMode.size > 0) {
            return this.serverRole + " · " + this.serverMode
        }
        if (this.serverRole.size > 0) {
            return this.serverRole
        }
        if (this.serverMode.size > 0) {
            return this.serverMode
        }
        return this.status
    }

    public func statusLabel(): String {
        if (this.status == "connecting") {
            return tr("conn.state.connecting")
        }
        if (this.status == "reconnecting") {
            return tr("conn.row.reconnecting")
        }
        if (this.status == "ok") {
            return tr("conn.row.connected")
        }
        if (this.status == "failed") {
            return tr("conn.status.failed")
        }
        return tr("conn.state.disconnected")
    }
}

public class ConnTreeRow {
    public var kind: String = CONN_TREE_ENTRY
    public var id: String = ""
    public var parentId: String = ""
    public var name: String = ""
    public var depth: Int64 = 0
    public var expanded: Bool = false
    public var count: Int64 = 0
    public var entry: ?ConnNode = None

    public init() {}
}

public class ConnTreeMutation {
    public var nodes: Array<ConnTreeNode> = Array<ConnTreeNode>()
    public var folders: Array<ConnFolder> = Array<ConnFolder>()
    public var changed: Bool = false
    public var removedEntries: Array<String> = Array<String>()

    public init() {}
}

// ---------------------------------------------------------------- 查询

public func connNameOf(entry: ConnNode): String {
    return entry.displayName()
}

public func folderNameOf(folders: Array<ConnFolder>, id: String): String {
    for (folder in folders) {
        if (folder.id == id) {
            return folder.name
        }
    }
    return ""
}

public func connIsExpanded(expanded: Array<String>, id: String): Bool {
    for (item in expanded) {
        if (item == id) {
            return true
        }
    }
    return false
}

public func connToggleExpanded(expanded: Array<String>, id: String): Array<String> {
    let next = ArrayList<String>()
    var found = false
    for (item in expanded) {
        if (item == id) {
            found = true
        } else {
            next.add(item)
        }
    }
    if (!found) {
        next.add(id)
    }
    return next.toArray()
}

/** folderId 与它的全部后代文件夹 id（含自己）。 */
public func folderSubtreeIds(nodes: Array<ConnTreeNode>, folderId: String): Array<String> {
    let out = ArrayList<String>()
    out.add(folderId)
    var frontier = ArrayList<String>()
    frontier.add(folderId)
    while (frontier.size > 0) {
        let next = ArrayList<String>()
        for (node in nodes) {
            if (node.kind != CONN_TREE_FOLDER) {
                continue
            }
            if (frontier.contains(node.parentId) && !out.contains(node.id)) {
                out.add(node.id)
                next.add(node.id)
            }
        }
        frontier = next
    }
    return out.toArray()
}

// ---------------------------------------------------------------- 平铺渲染

func connFindNode(nodes: Array<ConnTreeNode>, id: String): ?ConnTreeNode {
    for (node in nodes) {
        if (node.id == id) {
            return Some(node)
        }
    }
    return None
}

func hasFolderNode(nodes: Array<ConnTreeNode>, id: String): Bool {
    for (node in nodes) {
        if (node.kind == CONN_TREE_FOLDER && node.id == id) {
            return true
        }
    }
    return false
}

func connNodeDepth(nodes: Array<ConnTreeNode>, startId: String): Int64 {
    var current = startId
    var depth: Int64 = 0
    let seen = ArrayList<String>()
    while (current.size > 0) {
        if (seen.contains(current)) {
            return depth
        }
        seen.add(current)
        match (connFindNode(nodes, current)) {
            case Some(node) => current = node.parentId
            case None => return depth
        }
        depth += 1
    }
    return depth
}

func connSubtreeHeight(nodes: Array<ConnTreeNode>, folderId: String): Int64 {
    var height: Int64 = 1
    for (node in nodes) {
        if (node.parentId != folderId) {
            continue
        }
        let childHeight = if (node.kind == CONN_TREE_FOLDER) {
            1 + connSubtreeHeight(nodes, node.id)
        } else {
            1
        }
        if (childHeight > height) {
            height = childHeight
        }
    }
    return height
}

func validDepth(nodes: Array<ConnTreeNode>, folders: Array<ConnFolder>, startId: String): Int64 {
    var current = startId
    var depth: Int64 = 0
    let seen = ArrayList<String>()
    while (current.size > 0) {
        if (seen.contains(current)) {
            return -1
        }
        seen.add(current)
        match (connFindNode(nodes, current)) {
            case Some(node) =>
                if (node.parentId.size == 0) {
                    return depth
                }
                match (connFindNode(nodes, node.parentId)) {
                    case Some(parent) =>
                        if (parent.kind != CONN_TREE_FOLDER || folderNameOf(folders, parent.id).size == 0) {
                            return -1
                        }
                    case None => return -1
                }
                current = node.parentId
                depth += 1
            case None => return -1
        }
    }
    return -1
}

/**
 * 把树摊成平铺行。坏数据也不能让界面消失：
 * 父链断裂 / 成环 / 父不是文件夹一律挂回顶层；缺名字的文件夹跳过；
 * 找不到连接的 entry 跳过；重号只认第一个。
 */
public func connTreeRows(nodes: Array<ConnTreeNode>, folders: Array<ConnFolder>,
    entries: Array<ConnNode>, expanded: Array<String>): Array<ConnTreeRow> {
    let entryById = HashMap<String, ConnNode>()
    for (entry in entries) {
        entryById[entry.id] = entry
    }
    let nameById = HashMap<String, String>()
    for (folder in folders) {
        nameById[folder.id] = folder.name
    }
    let nodeById = HashMap<String, ConnTreeNode>()
    for (node in nodes) {
        if (!nodeById.contains(node.id)) {
            nodeById[node.id] = node
        }
    }

    let kids = HashMap<String, ArrayList<ConnTreeNode>>()
    let claimed = ArrayList<String>()
    for (node in nodes) {
        if (claimed.contains(node.id)) {
            continue
        }
        claimed.add(node.id)
        var parentId = node.parentId
        if (parentId.size > 0 && validDepth(nodes, folders, node.id) < 0) {
            parentId = ""
        }
        match (kids.get(parentId)) {
            case Some(list) => list.add(node)
            case None =>
                let list = ArrayList<ConnTreeNode>()
                list.add(node)
                kids[parentId] = list
        }
    }

    let rows = ArrayList<ConnTreeRow>()
    emitConnRows(rows, kids, nameById, entryById, expanded, "", 0)
    return rows.toArray()
}

func emitConnRows(rows: ArrayList<ConnTreeRow>, kids: HashMap<String, ArrayList<ConnTreeNode>>,
    nameById: HashMap<String, String>, entryById: HashMap<String, ConnNode>,
    expanded: Array<String>, parentId: String, depth: Int64): Unit {
    match (kids.get(parentId)) {
        case Some(list) =>
            for (node in list) {
                if (node.kind == CONN_TREE_FOLDER) {
                    match (nameById.get(node.id)) {
                        case Some(name) =>
                            if (name.size == 0) {
                                continue
                            }
                            let row = ConnTreeRow()
                            row.kind = CONN_TREE_FOLDER
                            row.id = node.id
                            row.parentId = parentId
                            row.name = name
                            row.depth = depth
                            row.expanded = connIsExpanded(expanded, node.id)
                            row.count = match (kids.get(node.id)) {
                                case Some(children) => children.size
                                case None => 0
                            }
                            rows.add(row)
                            if (row.expanded) {
                                emitConnRows(rows, kids, nameById, entryById, expanded, node.id, depth + 1)
                            }
                        case None => continue
                    }
                } else {
                    match (entryById.get(node.id)) {
                        case Some(entry) =>
                            let row = ConnTreeRow()
                            row.kind = CONN_TREE_ENTRY
                            row.id = node.id
                            row.parentId = parentId
                            row.depth = depth
                            row.entry = Some(entry)
                            rows.add(row)
                        case None => continue
                    }
                }
            }
        case None => ()
    }
}

// ---------------------------------------------------------------- 结构变更

/** 移动一个节点（连接或文件夹）：换父 + 插到 beforeId 之前。 */
public func connMoveNode(nodes: Array<ConnTreeNode>, dragId: String, targetParentId: String,
    beforeId: String): Array<ConnTreeNode> {
    match (connFindNode(nodes, dragId)) {
        case Some(dragged) =>
            if (dragId == beforeId) {
                return nodes
            }
            if (dragged.kind == CONN_TREE_FOLDER && targetParentId.size > 0) {
                if (folderSubtreeIds(nodes, dragId).contains(targetParentId)) {
                    return nodes
                }
            }
            let rest = ArrayList<ConnTreeNode>()
            for (node in nodes) {
                if (node.id != dragId) {
                    rest.add(node)
                }
            }
            if (targetParentId.size > 0 && !hasFolderNode(rest.toArray(), targetParentId)) {
                return nodes
            }
            if (targetParentId.size > 0) {
                let targetDepth = connNodeDepth(rest.toArray(), targetParentId)
                let span = if (dragged.kind == CONN_TREE_FOLDER) {
                    connSubtreeHeight(rest.toArray(), dragId)
                } else {
                    1
                }
                if (targetDepth + span > MAX_CONN_DEPTH) {
                    return nodes
                }
            }
            let moved = ConnTreeNode(dragged.kind, dragged.id, targetParentId)
            if (beforeId.size > 0) {
                var i: Int64 = 0
                while (i < rest.size) {
                    let sibling = rest[i]
                    if (sibling.id == beforeId && sibling.parentId == targetParentId) {
                        rest.add(moved)
                        // 把插入点之后的内容后移
                        var j = rest.size - 1
                        while (j > i) {
                            rest[j] = rest[j - 1]
                            j -= 1
                        }
                        rest[i] = moved
                        return rest.toArray()
                    }
                    i += 1
                }
            }
            var last: Int64 = -1
            var i: Int64 = 0
            while (i < rest.size) {
                if (rest[i].parentId == targetParentId) {
                    last = i
                }
                i += 1
            }
            rest.add(moved)
            var j = rest.size - 1
            while (j > last + 1) {
                rest[j] = rest[j - 1]
                j -= 1
            }
            rest[last + 1] = moved
            return rest.toArray()
        case None => return nodes
    }
}

/** 新建文件夹：补发 id、挂到 parentId 下（空串 = 顶层）。 */
public func addFolder(nodes: Array<ConnTreeNode>, folders: Array<ConnFolder>, parentId: String,
    name: String, id: String): ConnTreeMutation {
    let result = ConnTreeMutation()
    result.nodes = nodes
    result.folders = folders
    let trimmed = trimWhitespace(name)
    if (trimmed.size == 0 || trimmed == UNGROUPED_LABEL) {
        return result
    }
    var parent = parentId
    if (parent.size > 0 && !hasFolderNode(nodes, parent)) {
        parent = ""
    }
    for (node in nodes) {
        if (node.parentId != parent || node.kind != CONN_TREE_FOLDER) {
            continue
        }
        if (folderNameOf(folders, node.id) == trimmed) {
            return result
        }
    }
    if (parent.size > 0 && connNodeDepth(nodes, parent) + 1 >= MAX_CONN_DEPTH) {
        return result
    }
    let folderList = ArrayList<ConnFolder>()
    for (folder in folders) {
        folderList.add(folder)
    }
    folderList.add(ConnFolder(id, trimmed))
    result.folders = folderList.toArray()
    let nodeList = ArrayList<ConnTreeNode>()
    for (node in nodes) {
        nodeList.add(node)
    }
    nodeList.add(ConnTreeNode(CONN_TREE_FOLDER, id, parent))
    result.nodes = nodeList.toArray()
    result.changed = true
    return result
}

/** 重命名文件夹：连接与子文件夹记的是 id，什么都不用跟着改。 */
public func renameFolder(folders: Array<ConnFolder>, id: String, name: String): ConnTreeMutation {
    let result = ConnTreeMutation()
    let trimmed = trimWhitespace(name)
    if (trimmed.size == 0 || trimmed == UNGROUPED_LABEL) {
        result.folders = folders
        return result
    }
    let next = ArrayList<ConnFolder>()
    var changed = false
    for (folder in folders) {
        if (folder.id == id && folder.name != trimmed) {
            next.add(ConnFolder(folder.id, trimmed))
            changed = true
        } else {
            next.add(folder)
        }
    }
    result.folders = next.toArray()
    result.changed = changed
    return result
}

/**
 * 删除文件夹：整棵子树（含嵌套子文件夹）的文件夹节点一起消失。
 * 子树的连接按 withChildren 分流：保留则挂到被删文件夹的父级；否则报告 id 清单。
 */
public func deleteFolder(nodes: Array<ConnTreeNode>, folders: Array<ConnFolder>, id: String,
    withChildren: Bool): ConnTreeMutation {
    let result = ConnTreeMutation()
    let doomed = folderSubtreeIds(nodes, id)
    var rescueTo = ""
    match (connFindNode(nodes, id)) {
        case Some(self) =>
            if (self.kind == CONN_TREE_FOLDER) {
                rescueTo = self.parentId
            }
        case None => ()
    }
    let keptNodes = ArrayList<ConnTreeNode>()
    let removed = ArrayList<String>()
    for (node in nodes) {
        if (node.kind == CONN_TREE_FOLDER && doomed.contains(node.id)) {
            continue
        }
        if (node.kind == CONN_TREE_ENTRY && doomed.contains(node.parentId)) {
            if (withChildren) {
                removed.add(node.id)
                continue
            }
            keptNodes.add(ConnTreeNode(CONN_TREE_ENTRY, node.id, rescueTo))
            continue
        }
        keptNodes.add(node)
    }
    let keptFolders = ArrayList<ConnFolder>()
    for (folder in folders) {
        if (!doomed.contains(folder.id)) {
            keptFolders.add(folder)
        }
    }
    result.nodes = keptNodes.toArray()
    result.folders = keptFolders.toArray()
    result.removedEntries = removed.toArray()
    result.changed = true
    return result
}

/** 删除连接时清掉它的节点。 */
public func removeEntryNode(nodes: Array<ConnTreeNode>, id: String): Array<ConnTreeNode> {
    let next = ArrayList<ConnTreeNode>()
    for (node in nodes) {
        if (node.id != id) {
            next.add(node)
        }
    }
    return next.toArray()
}
