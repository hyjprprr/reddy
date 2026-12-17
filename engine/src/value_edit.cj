package reddy_engine

import std.collection.ArrayList
import std.convert.Parsable

/**
 * 行编辑的纯逻辑：索引换算、当前页排序、写入成功后的就地更新。
 * 这里刻意不依赖 UI 与连接：list 的界面索引就是写命令下标，这个约定一旦
 * 散落到组件里，分页之后「改索引 3」很容易打到第 103 个元素。把换算收在
 * 一个函数里，再用单测钉死，界面和写命令共用同一个来源。
 */

/** list 行 id 即绝对下标；hash 行 id 是字段名，返回 -1 表示不适用。 */
public func rowIndex(rowId: String): Int64 {
    if (rowId.size == 0) {
        return -1
    }
    for (r in rowId.toRuneArray()) {
        if (r < r'0' || r > r'9') {
            return -1
        }
    }
    try {
        return Int64.parse(rowId)
    } catch (err: Exception) {
        return -1
    }
}

/**
 * 当前页排序：hash 可按字段或值，list 可按索引或值。
 * 只排已加载的行，不越界改分页游标；入参不变。
 */
public func sortValueRows(rows: Array<ValueRow>, by: String, desc: Bool): Array<ValueRow> {
    let out = ArrayList<ValueRow>()
    for (row in rows) {
        out.add(row)
    }
    let col: Int64 = if (by == "value") { 1 } else { 0 }
    var i: Int64 = 1
    while (i < out.size) {
        let current = out[i]
        var j = i - 1
        while (j >= 0 && compareRows(out[j], current, by, col) > 0) {
            out[j + 1] = out[j]
            j -= 1
        }
        out[j + 1] = current
        i += 1
    }
    if (desc) {
        var left: Int64 = 0
        var right: Int64 = out.size - 1
        while (left < right) {
            let tmp = out[left]
            out[left] = out[right]
            out[right] = tmp
            left += 1
            right -= 1
        }
    }
    return out.toArray()
}

func compareRows(a: ValueRow, b: ValueRow, by: String, col: Int64): Int64 {
    if (by == "index") {
        let ai = rowIndex(a.id)
        let bi = rowIndex(b.id)
        return if (ai < bi) { -1 } else if (ai > bi) { 1 } else { 0 }
    }
    let av = if (a.cells.size > col) { a.cells[col] } else { "" }
    let bv = if (b.cells.size > col) { b.cells[col] } else { "" }
    if (av < bv) {
        return -1
    }
    if (av > bv) {
        return 1
    }
    return 0
}

/** 写入成功后就地更新视图；失败时不要调用，输入由界面原样保留。 */
public func applyWriteToView(view: ValueView, kind: String, field: String,
    value: String, index: Int64, rowId: String): ValueView {
    let next = ValueView()
    next.typeId = view.typeId
    next.label = view.label
    for (column in view.columns) {
        next.columns.add(column)
    }
    next.text = view.text
    next.cursor = view.cursor
    next.hasMore = view.hasMore
    next.note = view.note
    next.truncated = view.truncated
    next.total = view.total
    for (row in view.rows) {
        next.rows.add(row)
    }

    if (kind == W_ADD) {
        let id = if (view.typeId == T_LIST) {
            if (view.total > 0) { view.total.toString() } else { "0" }
        } else {
            field
        }
        let cells: Array<String> = if (view.typeId == T_LIST) { [id, value] } else { [field, value] }
        next.rows.add(ValueRow(id, cells, true))
        next.total = if (view.total >= 0) { view.total + 1 } else { -1 }
        return next
    }
    if (kind == W_UPDATE) {
        var i: Int64 = 0
        while (i < next.rows.size) {
            let row = next.rows[i]
            let hit = if (view.typeId == T_LIST) {
                rowIndex(row.id) == index
            } else {
                row.id == rowId
            }
            if (hit) {
                let cells = ArrayList<String>()
                for (cell in row.cells) {
                    cells.add(cell)
                }
                if (cells.size > 0) {
                    cells[cells.size - 1] = value
                }
                next.rows[i] = ValueRow(row.id, cells.toArray(), true)
                break
            }
            i += 1
        }
        return next
    }
    if (kind == W_REMOVE) {
        let kept = ArrayList<ValueRow>()
        for (row in next.rows) {
            if (row.id != rowId) {
                kept.add(row)
            }
        }
        next.rows.clear()
        for (row in kept) {
            next.rows.add(row)
        }
        next.total = if (view.total > 0) { view.total - 1 } else { 0 }
    }
    return next
}
