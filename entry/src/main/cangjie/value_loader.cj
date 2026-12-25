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

/** 读取一页结构化值；rawType 来自 TYPE，override 为空表示按类型自动判定。 */
func loadCollectionValue(conn: RedisConn, key: String, rawType: String, override: String): LoadedValue {
    let loaded = LoadedValue()
    let meta = KeyMeta()
    meta.key = key
    meta.rawType = rawType
    meta.typeId = rawType
    let reader = ValueReader(ConnBatchExecutor(conn), false)
    let view = reader.read(meta, PageRequest.first(100), override)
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
