package reddy_engine

import std.collection.ArrayList

/*
 * 文件夹层级路径工具。
 *
 * 连接档案的 group 仍然是字符串，但嵌套分组用「父 / 子」路径表达：
 *   A、A / B、A / B / C
 * 这样既兼容旧的单层 group（不含分隔符时层级为 0），也避免整体迁移
 * ConnProfile/profiles.v1 的存储结构；持久化时再按路径还原 nodes 父子关系。
 */

public let FOLDER_PATH_SEP: String = " / "

public func folderPathParts(path: String): ArrayList<String> {
    let parts = ArrayList<String>()
    for (part in path.split(FOLDER_PATH_SEP)) {
        let trimmed = part.trimAscii()
        if (trimmed.size > 0) {
            parts.add(trimmed)
        }
    }
    return parts
}

public func folderPathJoin(parent: String, leaf: String): String {
    let name = leaf.trimAscii()
    if (parent.size == 0) {
        return name
    }
    if (name.size == 0) {
        return parent
    }
    return parent + FOLDER_PATH_SEP + name
}

public func folderPathLeaf(path: String): String {
    let parts = folderPathParts(path)
    if (parts.size == 0) {
        return ""
    }
    return parts[parts.size - 1]
}

public func folderPathParent(path: String): String {
    let parts = folderPathParts(path)
    if (parts.size <= 1) {
        return ""
    }
    let builder = StringBuilder()
    var i: Int64 = 0
    while (i < parts.size - 1) {
        if (i > 0) {
            builder.append(FOLDER_PATH_SEP)
        }
        builder.append(parts[i])
        i += 1
    }
    return builder.toString()
}

public func folderPathDepth(path: String): Int64 {
    let parts = folderPathParts(path)
    if (parts.size == 0) {
        return 0
    }
    return parts.size - 1
}

/** path 是否在 ancestor 内（含自身）。 */
public func folderPathIsUnder(path: String, ancestor: String): Bool {
    if (ancestor.size == 0) {
        return true
    }
    return path == ancestor || path.startsWith(ancestor + FOLDER_PATH_SEP)
}

/** 根到自身的所有路径（A、A / B）。 */
public func folderPathAncestors(path: String): ArrayList<String> {
    let parts = folderPathParts(path)
    let out = ArrayList<String>()
    let builder = StringBuilder()
    var i: Int64 = 0
    while (i < parts.size) {
        if (i > 0) {
            builder.append(FOLDER_PATH_SEP)
        }
        builder.append(parts[i])
        out.add(builder.toString())
        i += 1
    }
    return out
}

/** 补全所有父级路径，保持原顺序；用于老数据里只存叶子路径的情况。 */
public func folderPathsNormalized(paths: ArrayList<String>): ArrayList<String> {
    let out = ArrayList<String>()
    for (path in paths) {
        for (ancestor in folderPathAncestors(path)) {
            if (!out.contains(ancestor)) {
                out.add(ancestor)
            }
        }
    }
    return out
}

/** path 自身与所有后代路径。 */
public func folderPathSubtree(paths: ArrayList<String>, path: String): ArrayList<String> {
    let out = ArrayList<String>()
    for (item in paths) {
        if (folderPathIsUnder(item, path)) {
            out.add(item)
        }
    }
    return out
}
