package ohos_app_cangjie_entry

import std.collection.ArrayList
import reddy_engine.*
import reddy_engine.core.RespValue

/*
 * 值页数据装载：把 RedisConn 的结构化回包接到引擎 ValueReader，
 * 由类型处理器产出带列/行的 ValueView（hash/list/set/zset/stream 等）。
 * 单值类型（string/json/bitmap/hll）仍走格式管线 ValueViewer。
 */

class ConnBatchExecutor <: BatchExecutor {
    private let conn: RedisConn

    init(conn: RedisConn) {
        this.conn = conn
    }

    public func executeBatch(commands: Array<Array<String>>): Array<RespValue> {
        return this.conn.runBatch(commands)
    }
}

/** 一页结构化值：供 UI 直接铺表格，不依赖 ValueView 的类引用。 */
class LoadedValue {
    var typeId: String = ""
    var label: String = ""
    var columns: ArrayList<String> = ArrayList<String>()
    var rows: ArrayList<ArrayList<String>> = ArrayList<ArrayList<String>>()
    var rowIds: ArrayList<String> = ArrayList<String>()
    var text: String = ""
    var note: String = ""
    var total: Int64 = -1
    var hasMore: Bool = false
}

/** 需要在客户端按类型分批读取的集合类型（TYPE 结果）。 */
func isCollectionType(typeId: String): Bool {
    return typeId == T_HASH || typeId == T_LIST || typeId == T_SET || typeId == T_ZSET || typeId == T_STREAM
}

/** 用户输入的子串改成 MATCH 模式：空串不限，否则两端补 `*`，与参考版 valueQuery 一致。 */
func valueMatchPattern(query: String): String {
    let trimmed = query.trimAscii()
    if (trimmed.size == 0) {
        return ""
    }
    return "*" + trimmed + "*"
}

/**
 * 读取一页结构化值；rawType 来自 TYPE，override 为空表示按类型自动判定。
 *
 * `pattern` 走服务端 MATCH（hash/set 的 SCAN 族支持，其余类型忽略），`offset` 只对
 * list 的 LRANGE 区间有意义；hash/set/zset 仍由游标翻页，第一页传 0 即可。
 */
func loadCollectionValue(conn: RedisConn, key: String, rawType: String, override: String,
    pattern: String, limit: Int64, offset: Int64): LoadedValue {
    let loaded = LoadedValue()
    let meta = KeyMeta()
    meta.key = key
    meta.rawType = rawType
    meta.typeId = rawType
    let reader = ValueReader(ConnBatchExecutor(conn), false)
    let page = PageRequest.first(if (limit > 0) { limit } else { VALUE_PAGE_LIMIT })
    page.pattern = pattern
    page.offset = if (offset > 0) { offset } else { 0 }
    let view = reader.read(meta, page, override)
    loaded.typeId = view.typeId
    loaded.label = view.label
    loaded.text = view.text
    loaded.note = view.note
    loaded.total = view.total
    loaded.hasMore = view.hasMore
    for (column in view.columns) {
        loaded.columns.add(column)
    }
    for (row in view.rows) {
        loaded.rowIds.add(row.id)
        let cells = ArrayList<String>()
        for (cell in row.cells) {
            cells.add(cell)
        }
        loaded.rows.add(cells)
    }
    return loaded
}
