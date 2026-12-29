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

/** 重排结果：order 是新顺序对应的原下标序列；groups 是新顺序下各位置的 group。 */
public class ProfileReorder {
    public let order: ArrayList<Int64>
    public let groups: ArrayList<String>

    public init(order: ArrayList<Int64>, groups: ArrayList<String>) {
        this.order = order
        this.groups = groups
    }
}

/** 把 from 处元素移动到 to 处后的原下标序列；越界或原地返回恒等序列。 */
public func reorderOrder(count: Int64, from: Int64, to: Int64): ArrayList<Int64> {
    let order = ArrayList<Int64>()
    var i: Int64 = 0
    while (i < count) {
        order.add(i)
        i += 1
    }
    if (from < 0 || from >= count || to < 0 || to >= count || from == to) {
        return order
    }
    order.remove(at: from)
    order.add(from, at: to)
    return order
}

/** 连接档案重排：把 from 移到 to，并把被移项归到 targetGroup（跨组归组/移出顶层共用）。 */
public func reorderProfile(groups: ArrayList<String>, from: Int64, to: Int64,
    targetGroup: String): ProfileReorder {
    let order = reorderOrder(groups.size, from, to)
    let nextGroups = ArrayList<String>()
    let valid = from >= 0 && from < groups.size && to >= 0 && to < groups.size
    for (idx in order) {
        if (valid && idx == from) {
            nextGroups.add(targetGroup)
        } else if (idx >= 0 && idx < groups.size) {
            nextGroups.add(groups[idx])
        }
    }
    return ProfileReorder(order, nextGroups)
}

/** 文件夹顺序重排：把 from 移到 to；越界或原地返回原列表拷贝。 */
public func reorderFolder(folders: ArrayList<String>, from: Int64, to: Int64): ArrayList<String> {
    let next = ArrayList<String>()
    for (folder in folders) {
        next.add(folder)
    }
    if (from < 0 || from >= next.size || to < 0 || to >= next.size || from == to) {
        return next
    }
    let moved = next.remove(at: from)
    next.add(moved, at: to)
    return next
}

/** 仅修改 from 位置的 group（位置不变）；越界返回原列表拷贝。 */
public func moveToGroup(groups: ArrayList<String>, from: Int64, group: String): ArrayList<String> {
    let next = ArrayList<String>()
    var i: Int64 = 0
    for (g in groups) {
        if (i == from) {
            next.add(group)
        } else {
            next.add(g)
        }
        i += 1
    }
    return next
}
