package ohos_app_cangjie_entry

import std.collection.ArrayList
import reddy_engine.KeyRow

/**
 * 键浏览：SCAN 分页 + 类型 + 值预览。
 *
 * 故意不用 KEYS：本机库 10 万键，KEYS 会直接把实例卡住。
 */
class KeyPage {
    var cursor: String
    var keys: ArrayList<String>
    /** SCAN 失败原因；空串表示成功。 */
    var error: String

    init(cursor: String, keys: ArrayList<String>, error!: String = "") {
        this.cursor = cursor
        this.keys = keys
        this.error = error
    }
}

class KeyPreview {
    var key: String
    var keyType: String
    var sizeText: String
    var body: String

    init(key: String, keyType: String, sizeText: String, body: String) {
        this.key = key
        this.keyType = keyType
        this.sizeText = sizeText
        this.body = body
    }
}

let PREVIEW_CHARS: Int64 = 1200

func scanKeys(conn: RedisConn, pattern: String, cursor: String, count: Int64): KeyPage {
    // 走 hostkit 的 scanOnSession 拿「结构化」回包：扁平化数组在 SCAN 上容易把
    // cursor 与键名混在一起，分页游标一旦读错就再也翻不到后面的键。
    var matchPattern = pattern
    if (matchPattern.size == 0) {
        matchPattern = "*"
    }
    let (next, keys) = conn.scan(cursor, count, matchPattern)
    if (conn.lastScanError.size > 0) {
        return KeyPage("0", keys, error: conn.lastScanError)
    }
    if (next.size == 0) {
        return KeyPage("0", keys)
    }
    return KeyPage(next, keys)
}

/**
 * 带 MATCH 的 SCAN 可能连续多页都为空（10 万键里找一个具体键就是这样），
 * 单页扫描会让「过滤后扫描」看起来像坏了。这里在空页时继续翻，直到命中或回卷。
 */
func scanKeysLoop(conn: RedisConn, pattern: String, cursor: String, count: Int64,
    maxPages: Int64): KeyPage {
    let collected = ArrayList<String>()
    var next = cursor
    var pages: Int64 = 0
    var failure = ""
    while (pages < maxPages) {
        let page = scanKeys(conn, pattern, next, count)
        if (page.error.size > 0) {
            failure = page.error
            break
        }
        for (key in page.keys) {
            collected.add(key)
        }
        next = page.cursor
        pages += 1
        if (collected.size > 0 || next == "0") {
            break
        }
    }
    return KeyPage(next, collected, error: failure)
}

/** SCAN 只返回键名；类型由 `fetchKeyTypes` 补一批 TYPE，列表按类型着色。 */
func toKeyRows(keys: ArrayList<String>, types: ArrayList<String>): Array<KeyRow> {
    let rows = ArrayList<KeyRow>()
    var index: Int64 = 0
    for (key in keys) {
        let typeId = if (index < types.size) { types[index] } else { "" }
        rows.add(KeyRow(key, typeId, -1, 0))
        index += 1
    }
    return rows.toArray()
}

/** 为当前扫描页补类型；失败或未连接时返回空表，列表仍可展示键名。 */
func fetchKeyTypes(conn: RedisConn, keys: ArrayList<String>): ArrayList<String> {
    return conn.keyTypes(keys.toArray())
}

func keyType(conn: RedisConn, key: String): String {
    let args = ArrayList<String>()
    args.add(key)
    let reply = conn.runArray("TYPE", args)
    if (reply.size == 0 || reply[0].startsWith("ERR")) {
        return "?"
    }
    return reply[0].trimAscii()
}

func keyExists(conn: RedisConn, key: String): Bool {
    return keyType(conn, key) != "none"
}

func readPreview(conn: RedisConn, key: String): KeyPreview {
    let kind = keyType(conn, key)
    let args = ArrayList<String>()
    args.add(key)
    if (kind == "string") {
        let raw = conn.run("GET", args)
        let text = clipText(raw, PREVIEW_CHARS)
        return KeyPreview(key, kind, "chars=${raw.size}", text)
    }
    if (kind == "hash") {
        let flat = conn.runArray("HGETALL", args)
        let pairs = flat.size / 2
        return KeyPreview(key, kind, "fields=${pairs}", joinPairs(flat))
    }
    if (kind == "list") {
        let raw = conn.run("LLEN", args)
        return KeyPreview(key, kind, "length=${raw.trimAscii()}", "")
    }
    if (kind == "set") {
        let raw = conn.run("SCARD", args)
        return KeyPreview(key, kind, "members=${raw.trimAscii()}", "")
    }
    if (kind == "zset") {
        let raw = conn.run("ZCARD", args)
        return KeyPreview(key, kind, "members=${raw.trimAscii()}", "")
    }
    if (kind == "stream") {
        let raw = conn.run("XLEN", args)
        return KeyPreview(key, kind, "entries=${raw.trimAscii()}", "")
    }
    return KeyPreview(key, kind, "", "")
}

func joinPairs(flat: ArrayList<String>): String {
    var text = ""
    var i = 0
    while (i + 1 < flat.size && i < 40) {
        if (text.size > 0) {
            text = text + "\n"
        }
        text = text + flat[i] + " = " + flat[i + 1]
        i = i + 2
    }
    return clipText(text, PREVIEW_CHARS)
}

func clipText(text: String, limit: Int64): String {
    if (text.size <= limit) {
        return text
    }
    return text[..limit] + "…"
}
