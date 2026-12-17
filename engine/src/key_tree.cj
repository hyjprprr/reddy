package reddy_engine

import std.collection.ArrayList
import std.collection.HashMap

/**
 * 按 `:` 把键名折成目录树。
 *
 * 只建「目录桶」而不是每个目录一个完整节点对象：桶里存子目录计数与叶子键，
 * 只有真正展开的路径才会被摊平成界面行。10 万个键默认只显示顶层分组，
 * 否则光是把 10 万个二级目录铺成 TreeRow 就会把主线程堵死。
 */
public const KEY_TREE_ROW_GROUP: String = "group"
public const KEY_TREE_ROW_KEY: String = "key"
/** 内部路径分隔符，不会与键名里的 `:` 混淆。 */
public const TREE_PATH_SEP: String = "\u{1}"

public class TreeBucket {
    public var path: String = ""
    public var depth: Int64 = 0
    /** 该目录下的键总数（含所有子目录）。 */
    public var count: Int64 = 0
    /** 子目录名 → 键数。 */
    public let children = HashMap<String, Int64>()
    /** 子目录的首次出现顺序。 */
    public let childOrder = ArrayList<String>()
    public let keys = ArrayList<KeyRow>()
    public let keyMap = HashMap<String, Bool>()

    public init() {}
}

public class KeyTreeIndex {
    public let root = TreeBucket()
    /** 内部路径 → 桶；根目录的 key 是空串。 */
    public let buckets = HashMap<String, TreeBucket>()

    public init() {}
}

public class KeyTreeRow {
    public var kind: String = KEY_TREE_ROW_KEY
    /** 目录名或键名的最后一段。 */
    public var label: String = ""
    /** 键的完整名字，打开值时用它。 */
    public var fullKey: String = ""
    /** 目录行的内部路径，展开/折叠用它。 */
    public var path: String = ""
    public var depth: Int64 = 0
    public var count: Int64 = 0
    public var row: ?KeyRow = None

    public init() {}
}

func leafLabel(key: String): String {
    let parts = key.split(":")
    return if (parts.size > 1) { parts[parts.size - 1] } else { key }
}

public func isExpanded(expanded: Array<String>, path: String): Bool {
    for (item in expanded) {
        if (item == path) {
            return true
        }
    }
    return false
}

public func toggleExpanded(expanded: Array<String>, path: String): Array<String> {
    let next = ArrayList<String>()
    var found = false
    for (item in expanded) {
        if (item == path) {
            found = true
        } else {
            next.add(item)
        }
    }
    if (!found) {
        next.add(path)
    }
    return next.toArray()
}

/** 取路径的父级；顶层目录的父级是空串。 */
func parentOf(path: String): String {
    let runes = path.toRuneArray()
    var i = runes.size - 1
    while (i >= 0) {
        if (runes[i] == Rune(1)) {
            let builder = StringBuilder()
            var k: Int64 = 0
            while (k < i) {
                builder.append(runes[k])
                k += 1
            }
            return builder.toString()
        }
        i -= 1
    }
    return ""
}

/** 内部路径转回键名前缀（带尾部 `:`），供目录行的右键菜单复制/过滤用。 */
public func keyPrefixOf(path: String): String {
    if (path.size == 0) {
        return ""
    }
    let parts = path.split(TREE_PATH_SEP)
    var out = ""
    var i: Int64 = 0
    while (i < parts.size) {
        if (i > 0) {
            out += ":"
        }
        out += parts[i]
        i += 1
    }
    return out + ":"
}

/**
 * 手风琴展开：同一层只留一个展开的分支。
 * 点开一个目录时收起它的同级兄弟（parent 相同），但保留祖先；
 * 再点一次自己则收起自己，并连带收起它的子孙。
 */
public func accordionToggle(expanded: Array<String>, path: String): Array<String> {
    if (isExpanded(expanded, path)) {
        let collapsed = ArrayList<String>()
        for (item in expanded) {
            if (item != path && !item.startsWith(path + TREE_PATH_SEP)) {
                collapsed.add(item)
            }
        }
        return collapsed.toArray()
    }
    let parent = parentOf(path)
    let next = ArrayList<String>()
    for (item in expanded) {
        let sameParent = parentOf(item) == parent
        let isDescendant = item.startsWith(path + TREE_PATH_SEP)
        if (sameParent || isDescendant) {
            continue
        }
        next.add(item)
    }
    next.add(path)
    return next.toArray()
}

/** 默认一层都不展开：10 万个键的首帧只有六行。 */
public func defaultExpanded(rows: Array<KeyRow>): Array<String> {
    return Array<String>()
}

public func buildKeyIndex(rows: Array<KeyRow>): KeyTreeIndex {
    let index = KeyTreeIndex()
    index.buckets[""] = index.root
    let seen = HashMap<String, Bool>()

    for (row in rows) {
        let key = row.key
        if (seen.contains(key)) {
            continue
        }
        seen[key] = true

        let parts = key.split(":")
        var bucket = index.root
        bucket.count += 1
        var path = ""

        var n: Int64 = 0
        while (n < parts.size - 1) {
            let label = parts[n]
            if (label.size > 0) {
                let childPath = if (path.size == 0) { label } else { path + TREE_PATH_SEP + label }
                match (bucket.children.get(label)) {
                    case Some(oldCount) => bucket.children[label] = oldCount + 1
                    case None =>
                        bucket.children[label] = 1
                        bucket.childOrder.add(label)
                        let created = TreeBucket()
                        created.path = childPath
                        created.depth = bucket.depth + 1
                        index.buckets[childPath] = created
                }
                match (index.buckets.get(childPath)) {
                    case Some(nextBucket) =>
                        bucket = nextBucket
                        bucket.count += 1
                        path = childPath
                    case None => break
                }
            }
            n += 1
        }

        if (!bucket.keyMap.contains(key)) {
            bucket.keys.add(row)
            bucket.keyMap[key] = true
        }
    }
    return index
}

func emitBucket(target: ArrayList<KeyTreeRow>, index: KeyTreeIndex, bucket: TreeBucket,
    expanded: Array<String>): Unit {
    for (label in bucket.childOrder) {
        let path = if (bucket.path.size == 0) { label } else { bucket.path + TREE_PATH_SEP + label }
        let count = match (bucket.children.get(label)) {
            case Some(value) => value
            case None => 0
        }
        let group = KeyTreeRow()
        group.kind = KEY_TREE_ROW_GROUP
        group.label = label
        group.path = path
        group.depth = bucket.depth
        group.count = count
        target.add(group)
        if (!isExpanded(expanded, path)) {
            continue
        }
        match (index.buckets.get(path)) {
            case Some(child) => emitBucket(target, index, child, expanded)
            case None => ()
        }
    }

    for (source in bucket.keys) {
        let leaf = KeyTreeRow()
        leaf.kind = KEY_TREE_ROW_KEY
        leaf.label = leafLabel(source.key)
        leaf.fullKey = source.key
        leaf.depth = bucket.depth
        leaf.row = Some(source)
        target.add(leaf)
    }
}

public func flattenIndex(index: KeyTreeIndex, expanded: Array<String>): Array<KeyTreeRow> {
    let rows = ArrayList<KeyTreeRow>()
    emitBucket(rows, index, index.root, expanded)
    return rows.toArray()
}
