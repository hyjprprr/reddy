package reddy_logic.uicore

import std.collection.ArrayList

/*
 * 连接/文件夹的复制命名与排序辅助（纯逻辑，便于单测）。
 * 复制语义：只作用于当前对象；文件夹复制为空壳，不含子连接。
 */

func namesHas(items: ArrayList<String>, value: String): Bool {
    for (item in items) {
        if (item == value) {
            return true
        }
    }
    return false
}

/** 复制名：`<base>_Copy`。 */
public func copyName(base: String): String {
    return base + "_Copy"
}

/** 生成唯一复制名：`<base>_Copy` / `<base>_Copy2` / `<base>_Copy3`…，避开 existing。 */
public func uniqueCopyName(base: String, existing: ArrayList<String>): String {
    let first = base + "_Copy"
    if (!namesHas(existing, first)) {
        return first
    }
    var n: Int64 = 2
    var result = first
    var done = false
    while (!done) {
        let candidate = base + "_Copy" + n.toString()
        if (!namesHas(existing, candidate)) {
            result = candidate
            done = true
        } else {
            n += 1
        }
    }
    return result
}

/** 复制文件夹的空壳名（命名规则与连接一致）。 */
public func uniqueFolderCopyName(name: String, folders: ArrayList<String>): String {
    return uniqueCopyName(name, folders)
}
