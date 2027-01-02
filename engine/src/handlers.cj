package reddy_engine

import reddy_engine.core.*
import reddy_engine.i18n.{tr, tf}
import reddy_engine.format.truncationHint
import reddy_engine.format.parseJson
import reddy_engine.format.jsonNodePretty
import std.collection.ArrayList

/**
 * 一类数据结构的读写契约。
 *
 * 只暴露「计划」与「解码」两步：`readPlan` 只拼命令不发命令，可以在单测里逐条断言
 * 命令拼得对不对；`decode` 只吃回复不碰网络，可以用构造的回复验证解错、空值、
 * 类型不符等分支。写入同理，`writePlan` 只产出命令，发送、只读拦截与错误归一
 * 由上层负责，这样「要不要写」和「写什么」是两个可以分别验证的问题。
 */
public interface ValueHandler {
    func id(): String
    func label(): String
    func sizeKind(): String
    func sizeCommand(key: String): Array<String>
    func readPlan(key: String, page: PageRequest): Array<Array<String>>
    func decode(replies: Array<RespValue>, page: PageRequest): ValueView
    func writePlan(op: WriteOp): Array<Array<String>>
}

func ttlPlan(op: WriteOp): Array<Array<String>> {
    if (op.ttlSeconds > 0) {
        return [["EXPIRE", op.key, op.ttlSeconds.toString()]]
    }
    return [["PERSIST", op.key]]
}

func emptyPlan(): Array<Array<String>> {
    return Array<Array<String>>()
}

func emptyTextArray(): Array<String> {
    return Array<String>()
}

/**
 * string 视图。
 *
 * 分页用 `GETRANGE` 而不是 `GET`：一个 100 MB 的字符串，`GET` 会把整块内容搬进内存，
 * 界面只为显示前几行却要先等几百兆。`STRLEN` 与 `GETRANGE` 都是 O(1)～O(片段)，
 * 代价稳定。
 *
 * 注意 `GETRANGE` 的偏移是字节而非字符：一页的边界可能切断一个多字节字符，
 * 界面显示会出现一个替换符，翻页时不会丢内容。这里不做对齐，
 * 因为对齐需要额外读一次并可能把整页缩得很短，得不偿失。
 */
public class StringValueHandler <: ValueHandler {
    public func id(): String {
        return T_STRING
    }

    public func label(): String {
        return "String"
    }

    public func sizeKind(): String {
        return SIZE_BYTES
    }

    public func sizeCommand(key: String): Array<String> {
        return ["STRLEN", key]
    }

    public func readPlan(key: String, page: PageRequest): Array<Array<String>> {
        let start = page.offset
        let stop = page.offset + page.limit - 1
        return [["STRLEN", key], ["GETRANGE", key, start.toString(), stop.toString()]]
    }

    public func decode(replies: Array<RespValue>, page: PageRequest): ValueView {
        let view = ValueView.empty(T_STRING)
        view.label = this.label()
        view.columns.add("值") // i18n-ignore: tech
        if (replies.size == 0) {
            return view
        }
        if (respIsError(replies[0])) {
            view.note = respErrorText(replies[0])
            return view
        }
        let total = respIntOf(replies[0])
        view.total = total
        match (respAt(replies, 1)) {
            case Some(chunk) =>
                view.text = respTextOf(chunk)
                if (respIsError(chunk)) {
                    view.note = respErrorText(chunk)
                    view.text = ""
                }
            case None =>
                view.text = respTextOf(replies[0])
        }
        view.hasMore = total > page.offset + page.limit
        view.truncated = view.hasMore
        view.cursor = if (view.hasMore) { (page.offset + page.limit).toString() } else { "" }
        if (total > page.limit && page.offset == 0) {
            view.note = truncationHint(page.limit, total)
        }
        return view
    }

    public func writePlan(op: WriteOp): Array<Array<String>> {
        if (op.kind == W_SET) {
            return [["SET", op.key, op.value]]
        }
        if (op.kind == W_TTL) {
            return ttlPlan(op)
        }
        return emptyPlan()
    }
}

/**
 * RedisJSON 模块类型。
 *
 * 只在模块存在时才会被选中；`JSON.GET` 返回的是一段 JSON 文本，
 * 这里做一次缩进以提升可读性，但如果服务端返回的不是合法 JSON（例如路径表达式的结果集），
 * 就原样显示——格式化失败不能变成「内容丢失」。
 */
public class JsonValueHandler <: ValueHandler {
    public func id(): String {
        return T_JSON
    }

    public func label(): String {
        return "JSON"
    }

    public func sizeKind(): String {
        return SIZE_BYTES
    }

    public func sizeCommand(key: String): Array<String> {
        return ["MEMORY", "USAGE", key]
    }

    public func readPlan(key: String, page: PageRequest): Array<Array<String>> {
        return [["JSON.GET", key]]
    }

    public func decode(replies: Array<RespValue>, page: PageRequest): ValueView {
        let view = ValueView.empty(T_JSON)
        view.label = this.label()
        view.columns.add("JSON")
        match (respAt(replies, 0)) {
            case Some(reply) =>
                if (respIsError(reply)) {
                    view.note = respErrorText(reply)
                    return view
                }
                let raw = respTextOf(reply)
                view.text = prettyJson(raw)
                view.total = raw.size
                view.note = tr("value.note.redisJson")
            case None => ()
        }
        return view
    }

    public func writePlan(op: WriteOp): Array<Array<String>> {
        if (op.kind == W_SET) {
            return [["JSON.SET", op.key, "$", op.value]]
        }
        if (op.kind == W_TTL) {
            return ttlPlan(op)
        }
        return emptyPlan()
    }
}

/** 缩进失败就返回原文：宁可显示一行挤在一起的 JSON，也不能显示空。 */
func prettyJson(raw: String): String {
    let parsed = parseJson(raw)
    if (!parsed.ok) {
        return raw
    }
    return jsonNodePretty(parsed.node)
}

/**
 * hash 视图。
 *
 * 用 `HSCAN` 而不是 `HGETALL`：十万字段的 hash，`HGETALL` 一次就是几十兆，
 * 而且是一个不可中断的原子操作，服务端会把这段时间的其余请求全部堵在单线程里。
 * `HSCAN` 每次只走一小段字典，代价可控，也能中途停下。
 */
public class HashValueHandler <: ValueHandler {
    public func id(): String {
        return T_HASH
    }

    public func label(): String {
        return "Hash"
    }

    public func sizeKind(): String {
        return SIZE_COUNT
    }

    public func sizeCommand(key: String): Array<String> {
        return ["HLEN", key]
    }

    public func readPlan(key: String, page: PageRequest): Array<Array<String>> {
        let scan = ArrayList<String>()
        scan.add("HSCAN")
        scan.add(key)
        scan.add(page.cursor)
        scan.add("COUNT")
        scan.add(page.limit.toString())
        if (page.pattern.size > 0) {
            scan.add("MATCH")
            scan.add(page.pattern)
        }
        return [["HLEN", key], scan.toArray()]
    }

    public func decode(replies: Array<RespValue>, page: PageRequest): ValueView {
        let view = ValueView.empty(T_HASH)
        view.label = this.label()
        view.columns.add("字段") // i18n-ignore: tech
        view.columns.add("值") // i18n-ignore: tech
        if (replies.size == 0) {
            return view
        }
        if (respIsError(replies[0])) {
            view.note = respErrorText(replies[0])
            return view
        }
        view.total = respIntOf(replies[0])
        match (respAt(replies, 1)) {
            case Some(scan) =>
                if (respIsError(scan)) {
                    view.note = respErrorText(scan)
                    return view
                }
                let parts = respItemsOf(scan)
                let cursor = respTextOf(if (parts.size > 0) { parts[0] } else { scan })
                let flat = if (parts.size > 1) { respItemsOf(parts[1]) } else { Array<RespValue>() }
                for (pair in respPairsOf(flat)) {
                    let field = respTextOf(pair[0])
                    view.rows.add(ValueRow(field, [field, respTextOf(pair[1])], true))
                }
                view.cursor = cursor
                view.hasMore = cursor != "0"
                if (view.hasMore && view.rows.size == 0) {
                    view.note = tr("value.note.noMatchFields")
                }
            case None => ()
        }
        return view
    }

    public func writePlan(op: WriteOp): Array<Array<String>> {
        if (op.kind == W_ADD || op.kind == W_UPDATE) {
            return [["HSET", op.key, op.field, op.value]]
        }
        if (op.kind == W_REMOVE) {
            return [["HDEL", op.key, op.field]]
        }
        if (op.kind == W_TTL) {
            return ttlPlan(op)
        }
        return emptyPlan()
    }
}

/**
 * list 视图。
 *
 * `LRANGE` 的区间是闭区间且支持负数下标，正好匹配「按可见范围取」。`LLEN` 先取总数，
 * 界面才知道还有没有下一页——只靠「这一页返回不满」判断是不可靠的：
 * 恰好整页取完时返回就是满的，但后面可能还有元素。
 */
public class ListValueHandler <: ValueHandler {
    public func id(): String {
        return T_LIST
    }

    public func label(): String {
        return "List"
    }

    public func sizeKind(): String {
        return SIZE_COUNT
    }

    public func sizeCommand(key: String): Array<String> {
        return ["LLEN", key]
    }

    public func readPlan(key: String, page: PageRequest): Array<Array<String>> {
        let start = page.offset
        let stop = page.offset + page.limit - 1
        return [["LLEN", key], ["LRANGE", key, start.toString(), stop.toString()]]
    }

    public func decode(replies: Array<RespValue>, page: PageRequest): ValueView {
        let view = ValueView.empty(T_LIST)
        view.label = this.label()
        view.columns.add("#")
        view.columns.add("值") // i18n-ignore: tech
        if (replies.size == 0) {
            return view
        }
        if (respIsError(replies[0])) {
            view.note = respErrorText(replies[0])
            return view
        }
        let total = respIntOf(replies[0])
        view.total = total
        match (respAt(replies, 1)) {
            case Some(slice) =>
                if (respIsError(slice)) {
                    view.note = respErrorText(slice)
                    return view
                }
                let items = respItemsOf(slice)
                var i: Int64 = 0
                while (i < items.size) {
                    let index = page.offset + i
                    view.rows.add(ValueRow(index.toString(), [index.toString(), respTextOf(items[i])], true))
                    i += 1
                }
                view.hasMore = page.offset + items.size < total
                view.cursor = if (view.hasMore) { (page.offset + items.size).toString() } else { "" }
                if (page.offset > 0 && view.rows.size == 0) {
                    view.note = tf("value.note.emptyRange", [total.toString()])
                }
            case None => ()
        }
        return view
    }

    public func writePlan(op: WriteOp): Array<Array<String>> {
        if (op.kind == W_ADD) {
            return [["RPUSH", op.key, op.value]]
        }
        if (op.kind == W_UPDATE) {
            return if (op.index >= 0) { [["LSET", op.key, op.index.toString(), op.value]] } else { emptyPlan() }
        }
        if (op.kind == W_REMOVE) {
            return if (op.value.size > 0) { [["LREM", op.key, "0", op.value]] } else { emptyPlan() }
        }
        if (op.kind == W_TRIM) {
            let bounds = op.value.split(",")
            return if (bounds.size == 2) { [["LTRIM", op.key, bounds[0], bounds[1]]] } else { emptyPlan() }
        }
        if (op.kind == W_TTL) {
            return ttlPlan(op)
        }
        return emptyPlan()
    }
}

/**
 * set 视图。
 *
 * 与 hash 同样用 `SSCAN` 分页，但 set 只有成员没有值，去重只需按成员名。
 * `SCARD` 是 O(1)，先取总数才能给「已加载 / 总数」的进度感。
 */
public class SetValueHandler <: ValueHandler {
    public func id(): String {
        return T_SET
    }

    public func label(): String {
        return "Set"
    }

    public func sizeKind(): String {
        return SIZE_COUNT
    }

    public func sizeCommand(key: String): Array<String> {
        return ["SCARD", key]
    }

    public func readPlan(key: String, page: PageRequest): Array<Array<String>> {
        let scan = ArrayList<String>()
        scan.add("SSCAN")
        scan.add(key)
        scan.add(page.cursor)
        scan.add("COUNT")
        scan.add(page.limit.toString())
        if (page.pattern.size > 0) {
            scan.add("MATCH")
            scan.add(page.pattern)
        }
        return [["SCARD", key], scan.toArray()]
    }

    public func decode(replies: Array<RespValue>, page: PageRequest): ValueView {
        let view = ValueView.empty(T_SET)
        view.label = this.label()
        view.columns.add("成员") // i18n-ignore: tech
        if (replies.size == 0) {
            return view
        }
        if (respIsError(replies[0])) {
            view.note = respErrorText(replies[0])
            return view
        }
        view.total = respIntOf(replies[0])
        match (respAt(replies, 1)) {
            case Some(scan) =>
                if (respIsError(scan)) {
                    view.note = respErrorText(scan)
                    return view
                }
                let parts = respItemsOf(scan)
                let cursor = respTextOf(if (parts.size > 0) { parts[0] } else { scan })
                let members = if (parts.size > 1) { respItemsOf(parts[1]) } else { Array<RespValue>() }
                for (item in members) {
                    let member = respTextOf(item)
                    view.rows.add(ValueRow(member, [member], true))
                }
                view.cursor = cursor
                view.hasMore = cursor != "0"
            case None => ()
        }
        return view
    }

    public func writePlan(op: WriteOp): Array<Array<String>> {
        if (op.kind == W_ADD) {
            return [["SADD", op.key, op.value]]
        }
        if (op.kind == W_UPDATE) {
            // set 没有改成员命令：先删旧成员再 add 新成员，两条命令缺一不可。
            if (op.field.size == 0 || op.value.size == 0 || op.field == op.value) {
                return emptyPlan()
            }
            return [["SREM", op.key, op.field], ["SADD", op.key, op.value]]
        }
        if (op.kind == W_REMOVE) {
            return [["SREM", op.key, op.value]]
        }
        if (op.kind == W_TTL) {
            return ttlPlan(op)
        }
        return emptyPlan()
    }
}

/**
 * zset 视图。
 *
 * 两种排序维度对应两条命令路径：按分值用 `ZRANGE ... WITHSCORES`（可带 `REV`）；
 * 按成员用 `ZRANGEBYLEX`，要求所有分值相同才有字典序意义。这一点不隐藏：
 * 成员排序时在 `note` 里说明前提，用户看到顺序不对时能知道原因。
 *
 * RESP2 与 RESP3 的 `WITHSCORES` 形状不同：前者是扁平 `[m1,s1,m2,s2]`，
 * 后者是嵌套 `[[m1,s1],[m2,s2]]`。只兼容一种，换个协议版本整个视图就错位。
 */
public class ZsetValueHandler <: ValueHandler {
    public func id(): String {
        return T_ZSET
    }

    public func label(): String {
        return "ZSet"
    }

    public func sizeKind(): String {
        return SIZE_COUNT
    }

    public func sizeCommand(key: String): Array<String> {
        return ["ZCARD", key]
    }

    public func readPlan(key: String, page: PageRequest): Array<Array<String>> {
        let start = page.offset
        let stop = page.offset + page.limit - 1
        if (page.order == ORDER_MEMBER) {
            return [["ZCARD", key], ["ZRANGEBYLEX", key, "-", "+", "LIMIT", start.toString(), page.limit.toString()]]
        }
        let range = ArrayList<String>()
        range.add("ZRANGE")
        range.add(key)
        range.add(start.toString())
        range.add(stop.toString())
        range.add("WITHSCORES")
        if (page.desc) {
            range.add("REV")
        }
        return [["ZCARD", key], range.toArray()]
    }

    public func decode(replies: Array<RespValue>, page: PageRequest): ValueView {
        let view = ValueView.empty(T_ZSET)
        view.label = this.label()
        view.columns.add("#")
        view.columns.add("成员") // i18n-ignore: tech
        view.columns.add("分值") // i18n-ignore: tech
        if (replies.size == 0) {
            return view
        }
        if (respIsError(replies[0])) {
            view.note = respErrorText(replies[0])
            return view
        }
        let total = respIntOf(replies[0])
        view.total = total
        match (respAt(replies, 1)) {
            case Some(range) =>
                if (respIsError(range)) {
                    view.note = respErrorText(range)
                    return view
                }
                let items = respItemsOf(range)
                if (page.order == ORDER_MEMBER) {
                    var i: Int64 = 0
                    while (i < items.size) {
                        let member = respTextOf(items[i])
                        view.rows.add(ValueRow(member, [(page.offset + i + 1).toString(), member, ""], true))
                        i += 1
                    }
                    view.note = tr("value.note.zsetByMember")
                } else {
                    let pairs = withScores(items)
                    var i: Int64 = 0
                    while (i < pairs.size) {
                        let member = respTextOf(pairs[i][0])
                        let score = respScoreText(respNumOf(pairs[i][1]))
                        let rank = if (page.desc) { total - page.offset - i } else { page.offset + i + 1 }
                        view.rows.add(ValueRow(member, [rank.toString(), member, score], true))
                        i += 1
                    }
                    if (page.desc) {
                        view.note = tr("value.note.zsetByScoreDesc")
                    }
                }
                view.hasMore = page.offset + view.rows.size < total
                view.cursor = if (view.hasMore) { (page.offset + view.rows.size).toString() } else { "" }
            case None => ()
        }
        return view
    }

    public func writePlan(op: WriteOp): Array<Array<String>> {
        if (op.kind == W_ADD || op.kind == W_UPDATE) {
            return if (op.score.size > 0) { [["ZADD", op.key, op.score, op.field]] } else { emptyPlan() }
        }
        if (op.kind == W_INCR) {
            return [["ZINCRBY", op.key, op.value, op.field]]
        }
        if (op.kind == W_REMOVE) {
            return [["ZREM", op.key, op.field]]
        }
        if (op.kind == W_TTL) {
            return ttlPlan(op)
        }
        return emptyPlan()
    }
}

/** 把两种应答形状统一成 `[成员, 分值]` 列表。 */
public func withScores(items: Array<RespValue>): Array<Array<RespValue>> {
    if (items.size > 0 && respKind(items[0]) == KIND_ARRAY) {
        let nested = ArrayList<Array<RespValue>>()
        for (item in items) {
            let pair = respItemsOf(item)
            if (pair.size >= 2) {
                nested.add([pair[0], pair[1]])
            }
        }
        return nested.toArray()
    }
    return respPairsOf(items)
}

/**
 * geo 视图（底层是 zset）。
 *
 * 只把分值解成经纬度列表，不渲染任何在线底图：地图瓦片涉及坐标偏移与合规问题，
 * 而这里要回答的问题只是「这个成员在哪儿」，坐标数字足够且不会误导。
 * geohash 是有损的（约 0.6 米），界面固定显示 6 位小数，不假装更精确。
 */
public class GeoValueHandler <: ValueHandler {
    public func id(): String {
        return T_GEO
    }

    public func label(): String {
        return tr("value.type.geo")
    }

    public func sizeKind(): String {
        return SIZE_COUNT
    }

    public func sizeCommand(key: String): Array<String> {
        return ["ZCARD", key]
    }

    public func readPlan(key: String, page: PageRequest): Array<Array<String>> {
        let start = page.offset
        let stop = page.offset + page.limit - 1
        return [["ZCARD", key], ["ZRANGE", key, start.toString(), stop.toString(), "WITHSCORES"]]
    }

    public func decode(replies: Array<RespValue>, page: PageRequest): ValueView {
        let view = ValueView.empty(T_GEO)
        view.label = this.label()
        view.columns.add("成员") // i18n-ignore: tech
        view.columns.add("经度") // i18n-ignore: tech
        view.columns.add("纬度") // i18n-ignore: tech
        if (replies.size == 0) {
            return view
        }
        if (respIsError(replies[0])) {
            view.note = respErrorText(replies[0])
            return view
        }
        let total = respIntOf(replies[0])
        view.total = total
        match (respAt(replies, 1)) {
            case Some(range) =>
                if (respIsError(range)) {
                    view.note = respErrorText(range)
                    return view
                }
                let pairs = withScores(respItemsOf(range))
                for (pair in pairs) {
                    let member = respTextOf(pair[0])
                    let point = decodeGeoScore(respNumOf(pair[1]))
                    if (!point.ok) {
                        view.rows.add(ValueRow(member, [member, "—", "—"], false))
                    } else {
                        view.rows.add(ValueRow(member, [member, formatCoord(point.lon), formatCoord(point.lat)], true))
                    }
                }
                view.hasMore = page.offset + view.rows.size < total
                view.cursor = if (view.hasMore) { (page.offset + view.rows.size).toString() } else { "" }
                view.note = tr("value.note.geoCoords")
            case None => ()
        }
        return view
    }

    public func writePlan(op: WriteOp): Array<Array<String>> {
        if (op.kind == W_ADD || op.kind == W_UPDATE) {
            // value 承载经度、lat 承载纬度：GEOADD 的参数顺序是 经度 纬度 成员
            return if (op.value.size > 0 && op.lat.size > 0) {
                [["GEOADD", op.key, op.value, op.lat, op.field]]
            } else {
                emptyPlan()
            }
        }
        if (op.kind == W_REMOVE) {
            return [["ZREM", op.key, op.field]]
        }
        if (op.kind == W_TTL) {
            return ttlPlan(op)
        }
        return emptyPlan()
    }

    /**
     * 半径查询。
     *
     * `FROMMEMBER` 而不是 `FROMLONLAT`：用户从列表里点某个成员，语义就是「以它为中心」。
     * 显式 `ASC`：默认顺序不保证，界面要显示「最近的在最前」就必须写出来。
     */
    public func searchPlan(key: String, member: String, radiusKm: Int64): Array<Array<String>> {
        return [["GEOSEARCH", key, "FROMMEMBER", member, "BYRADIUS", radiusKm.toString(), "km", "ASC", "WITHCOORD"]]
    }

    /** 解 `GEOSEARCH ... WITHCOORD`：`[[成员, [经度, 纬度]], …]`。 */
    public func decodeSearch(replies: Array<RespValue>): ValueView {
        let view = ValueView.empty(T_GEO)
        view.label = tr("value.label.geoRadius")
        view.columns.add("成员") // i18n-ignore: tech
        view.columns.add("经度") // i18n-ignore: tech
        view.columns.add("纬度") // i18n-ignore: tech
        match (respAt(replies, 0)) {
            case Some(reply) =>
                if (respIsError(reply)) {
                    view.note = respErrorText(reply)
                    return view
                }
                for (item in respItemsOf(reply)) {
                    let pair = respItemsOf(item)
                    if (pair.size < 2) {
                        continue
                    }
                    let member = respTextOf(pair[0])
                    let coord = respItemsOf(pair[1])
                    if (coord.size < 2) {
                        continue
                    }
                    view.rows.add(ValueRow(member, [member, formatCoord(respNumOf(coord[0])),
                        formatCoord(respNumOf(coord[1]))], false))
                }
                view.total = view.rows.size
                view.note = tr("value.note.geoDistance")
            case None => ()
        }
        return view
    }
}

/**
 * stream 视图。
 *
 * 时间线倒序：`XREVRANGE key + - COUNT n`。新消息在写入侧追加，读的人关心最新的，
 * 正序需要读完整个 stream 才知道末尾在哪，代价随长度线性增长。
 *
 * `XREVRANGE` 不支持 offset，所以「翻页」只能多取 `offset + limit` 条再切片。
 * 这对第一页没有代价，深翻页会重复读取已有部分；stream 的实际使用中深翻页很少。
 */
public class StreamValueHandler <: ValueHandler {
    public func id(): String {
        return T_STREAM
    }

    public func label(): String {
        return "Stream"
    }

    public func sizeKind(): String {
        return SIZE_COUNT
    }

    public func sizeCommand(key: String): Array<String> {
        return ["XLEN", key]
    }

    public func readPlan(key: String, page: PageRequest): Array<Array<String>> {
        let want = page.offset + page.limit
        return [["XLEN", key], ["XREVRANGE", key, "+", "-", "COUNT", want.toString()], ["XINFO", "GROUPS", key]]
    }

    public func decode(replies: Array<RespValue>, page: PageRequest): ValueView {
        let view = ValueView.empty(T_STREAM)
        view.label = this.label()
        view.columns.add("消息 ID") // i18n-ignore: tech
        view.columns.add("字段") // i18n-ignore: tech
        if (replies.size == 0) {
            return view
        }
        if (respIsError(replies[0])) {
            view.note = respErrorText(replies[0])
            return view
        }
        let total = respIntOf(replies[0])
        view.total = total
        match (respAt(replies, 1)) {
            case Some(range) =>
                if (!respIsError(range)) {
                    let messages = respItemsOf(range)
                    var i = page.offset
                    while (i < messages.size && view.rows.size < page.limit) {
                        let pair = respItemsOf(messages[i])
                        let id = respTextOf(if (pair.size > 0) { pair[0] } else { messages[i] })
                        let fields = if (pair.size > 1) { respItemsOf(pair[1]) } else { Array<RespValue>() }
                        view.rows.add(ValueRow(id, [id, joinFields(fields)], true))
                        i += 1
                    }
                    view.hasMore = total > page.offset + view.rows.size
                } else {
                    view.note = respErrorText(range)
                }
            case None => ()
        }
        match (respAt(replies, 2)) {
            case Some(groups) => view.note = describeGroups(groups, view.note)
            case None => ()
        }
        return view
    }

    /**
     * 消费组摘要。
     *
     * `lag` 与 `pending` 是判断「有没有积压」的唯一依据，比消息总数有用得多。
     * RESP2 下 `XINFO GROUPS` 返回字段值扁平数组，RESP3 下是 map；两种都解，
     * 否则换个协议版本整段摘要就变成空白。
     */
    public func describeGroups(reply: RespValue, prefix: String): String {
        if (respIsError(reply)) {
            return if (prefix.size > 0) { prefix + " · " + respErrorText(reply) } else { respErrorText(reply) }
        }
        let groups = respItemsOf(reply)
        if (groups.size == 0) {
            return if (prefix.size > 0) { prefix } else { tr("value.groups.none") }
        }
        let lines = ArrayList<String>()
        for (entry in groups) {
            let flat = if (respKind(entry) == KIND_MAP) { respMapEntriesOf(entry) } else { respItemsOf(entry) }
            let pairs = respPairsOf(flat)
            var name = ""
            var consumers: Int64 = 0
            var pending: Int64 = 0
            var lag: Int64 = -1
            for (pair in pairs) {
                let field = respTextOf(pair[0])
                if (field == "name") {
                    name = respTextOf(pair[1])
                } else if (field == "consumers") {
                    consumers = respIntOf(pair[1])
                } else if (field == "pending") {
                    pending = respIntOf(pair[1])
                } else if (field == "lag") {
                    lag = respIntOf(pair[1])
                }
            }
            lines.add(tf("value.groups.item", [name, consumers.toString(), pending.toString(),
                if (lag < 0) { tr("stream.unknown") } else { lag.toString() }]))
        }
        let summary = tf("value.groups.summary", [joinText(lines.toArray(), "；")])
        return if (prefix.size > 0) { prefix + " · " + summary } else { summary }
    }

    public func writePlan(op: WriteOp): Array<Array<String>> {
        if (op.kind == W_ADD) {
            // `*` 让服务端生成毫秒时间戳 ID：客户端本地时钟可能回拨，自己发 ID 会产生乱序
            return [["XADD", op.key, "*", op.field, op.value]]
        }
        if (op.kind == W_REMOVE) {
            return if (op.value.size > 0) { [["XDEL", op.key, op.value]] } else { emptyPlan() }
        }
        if (op.kind == W_TTL) {
            return ttlPlan(op)
        }
        return emptyPlan()
    }
}

/** stream 消息的字段是扁平 [名, 值, 名, 值…]，拼成 `a=1 b=2`。 */
func joinFields(fields: Array<RespValue>): String {
    let parts = ArrayList<String>()
    for (pair in respPairsOf(fields)) {
        parts.add(respTextOf(pair[0]) + "=" + respTextOf(pair[1]))
    }
    return joinText(parts.toArray(), "  ")
}

/** 位矩阵单次最多渲染的字节数：256 字节 = 2048 个位，足够看清结构，又不至于刷屏。 */
public const BITMAP_SAMPLE_BYTES: Int64 = 256

/**
 * bitmap 视图（底层 string）。
 *
 * 位图没有独立的类型，`TYPE` 只会说 string。真正的判定在 `looksBinary`：
 * 含控制字节的串才自动按位图展示，纯文本误判成位图的话，用户看到的是满屏方块，
 * 比「没识别出来」更糟。
 *
 * 渲染的是「字节 → 8 位」的矩阵，而不是把整串拉下来算位偏移：
 * 一个 1 MB 的位图有 800 万位，全画出来没有意义，也无法交互。
 * 置位总数用 `BITCOUNT` 直接问服务端，不自己数——自己数就等于把整串读一遍。
 */
public class BitmapValueHandler <: ValueHandler {
    public func id(): String {
        return T_BITMAP
    }

    public func label(): String {
        return tr("value.type.bitmap")
    }

    public func sizeKind(): String {
        return SIZE_BYTES
    }

    public func sizeCommand(key: String): Array<String> {
        return ["STRLEN", key]
    }

    public func readPlan(key: String, page: PageRequest): Array<Array<String>> {
        let wanted = if (page.limit > 0) { page.limit } else { BITMAP_SAMPLE_BYTES }
        let bytes = if (wanted < BITMAP_SAMPLE_BYTES) { wanted } else { BITMAP_SAMPLE_BYTES }
        return [["STRLEN", key], ["BITCOUNT", key], ["GETRANGE", key, "0", (bytes - 1).toString()]]
    }

    public func decode(replies: Array<RespValue>, page: PageRequest): ValueView {
        let view = ValueView.empty(T_BITMAP)
        view.label = this.label()
        view.columns.add("字节偏移") // i18n-ignore: tech
        view.columns.add("位（高位在左）") // i18n-ignore: tech
        view.columns.add("置位数") // i18n-ignore: tech
        if (replies.size == 0) {
            return view
        }
        if (respIsError(replies[0])) {
            view.note = respErrorText(replies[0])
            return view
        }
        let bytes = respIntOf(replies[0])
        view.total = bytes * 8
        var setBits: Int64 = -1
        match (respAt(replies, 1)) {
            case Some(countReply) =>
                if (!respIsError(countReply)) {
                    setBits = respIntOf(countReply)
                }
            case None => ()
        }
        var raw = Array<UInt8>()
        match (respAt(replies, 2)) {
            case Some(chunk) =>
                if (respIsError(chunk)) {
                    view.note = respErrorText(chunk)
                    return view
                }
                raw = bulkBytes(chunk)
            case None => return view
        }
        var ones: Int64 = 0
        var i: Int64 = 0
        while (i < raw.size) {
            let bits = binaryOf(raw[i])
            var count: Int64 = 0
            for (ch in bits.toRuneArray()) {
                if (ch == r'1') {
                    count += 1
                }
            }
            ones += count
            view.rows.add(ValueRow(i.toString(), [i.toString(), bits, count.toString()], false))
            i += 1
        }
        view.truncated = bytes > raw.size
        view.note = tf("value.note.bitmap", [if (setBits >= 0) { setBits.toString() } else { tr("stream.unknown") }]) +
            (if (view.truncated) { tf("value.note.bitmapTruncated", [raw.size.toString(), bytes.toString()]) } else { "" })
        if (setBits >= 0 && ones != setBits && bytes == raw.size) {
            view.note += tf("value.note.bitmapSampleMismatch", [ones.toString()])
        }
        return view
    }

    public func writePlan(op: WriteOp): Array<Array<String>> {
        if (op.kind == W_UPDATE || op.kind == W_ADD) {
            let bit = if (op.value == "0") { "0" } else { "1" }
            return if (op.index >= 0) { [["SETBIT", op.key, op.index.toString(), bit]] } else { emptyPlan() }
        }
        if (op.kind == W_REMOVE) {
            return if (op.index >= 0) { [["SETBIT", op.key, op.index.toString(), "0"]] } else { emptyPlan() }
        }
        if (op.kind == W_TTL) {
            return ttlPlan(op)
        }
        return emptyPlan()
    }
}

func binaryOf(byte: UInt8): String {
    var text = ""
    var i: Int64 = 7
    while (i >= 0) {
        let bit = (Int64(byte) >> i) & 1
        text += if (bit == 1) { "1" } else { "0" }
        i -= 1
    }
    return text
}

func bulkBytes(value: RespValue): Array<UInt8> {
    match (value) {
        case RespBulk(bytes) => return bytes
        case _ => return Array<UInt8>()
    }
}

/**
 * HyperLogLog 视图（底层 string）。
 *
 * HLL 是概率结构，只能回答「大约有多少个不同元素」，无法列出成员。
 * 界面必须把这一点说清楚：显示一个估算数字却不说明不可逐项读取，
 * 用户会反复尝试「展开看看」，然后以为功能坏了。
 * 识别依据是值头部的 `HYLL` 魔数，这是唯一可靠的信号。
 */
public class HllValueHandler <: ValueHandler {
    public func id(): String {
        return T_HLL
    }

    public func label(): String {
        return tr("value.type.hll")
    }

    public func sizeKind(): String {
        return SIZE_BYTES
    }

    public func sizeCommand(key: String): Array<String> {
        return ["STRLEN", key]
    }

    public func readPlan(key: String, page: PageRequest): Array<Array<String>> {
        return [["PFCOUNT", key], ["STRLEN", key]]
    }

    public func decode(replies: Array<RespValue>, page: PageRequest): ValueView {
        let view = ValueView.empty(T_HLL)
        view.label = this.label()
        view.columns.add("估算基数") // i18n-ignore: tech
        if (replies.size == 0) {
            return view
        }
        if (respIsError(replies[0])) {
            view.note = respErrorText(replies[0])
            return view
        }
        let count = respIntOf(replies[0])
        var bytes: Int64 = -1
        match (respAt(replies, 1)) {
            case Some(bytesReply) => bytes = respIntOf(bytesReply)
            case None => ()
        }
        view.text = count.toString()
        view.total = count
        view.rows.add(ValueRow("card", [tf("value.hll.cardApprox", [count.toString()])], false))
        view.note = tr("value.note.hll") +
            (if (bytes >= 0) { tf("value.note.hllBytes", [bytes.toString()]) } else { "" }) +
            tr("value.note.hllTail")
        return view
    }

    public func writePlan(op: WriteOp): Array<Array<String>> {
        if (op.kind == W_ADD) {
            return [["PFADD", op.key, op.value]]
        }
        if (op.kind == W_TTL) {
            return ttlPlan(op)
        }
        return emptyPlan()
    }
}

/**
 * 未知类型（含未安装模块的类型）的兜底。
 *
 * 不认识的类型仍然要能删、能看 TTL——否则模型键、Search 索引这类键在界面上
 * 就变成「点不动」，用户只能去命令行处理。读路径明确告知不支持，写路径拒绝。
 */
public class UnknownValueHandler <: ValueHandler {
    public func id(): String {
        return T_UNKNOWN
    }

    public func label(): String {
        return tr("value.type.unknown")
    }

    public func sizeKind(): String {
        return SIZE_UNKNOWN
    }

    public func sizeCommand(key: String): Array<String> {
        return emptyTextArray()
    }

    public func readPlan(key: String, page: PageRequest): Array<Array<String>> {
        return [["TYPE", key]]
    }

    public func decode(replies: Array<RespValue>, page: PageRequest): ValueView {
        let view = ValueView.empty(T_UNKNOWN)
        view.label = this.label()
        view.note = tr("value.note.unsupportedType")
        return view
    }

    public func writePlan(op: WriteOp): Array<Array<String>> {
        return emptyPlan()
    }
}

/** 逻辑类型 → Handler。界面的视图切换只认这个：给什么 id 就出什么 Handler。 */
public func handlerFor(typeId: String, hasJson: Bool): ?ValueHandler {
    if (typeId == T_STRING) {
        return Some(StringValueHandler())
    }
    if (typeId == T_JSON) {
        return if (hasJson) { Some(JsonValueHandler()) } else { None }
    }
    if (typeId == T_HASH) {
        return Some(HashValueHandler())
    }
    if (typeId == T_LIST) {
        return Some(ListValueHandler())
    }
    if (typeId == T_SET) {
        return Some(SetValueHandler())
    }
    if (typeId == T_ZSET) {
        return Some(ZsetValueHandler())
    }
    if (typeId == T_GEO) {
        return Some(GeoValueHandler())
    }
    if (typeId == T_STREAM) {
        return Some(StreamValueHandler())
    }
    if (typeId == T_BITMAP) {
        return Some(BitmapValueHandler())
    }
    if (typeId == T_HLL) {
        return Some(HllValueHandler())
    }
    return if (typeId == T_UNKNOWN) { Some(UnknownValueHandler()) } else { None }
}

func joinText(parts: Array<String>, separator: String): String {
    var out = ""
    var i: Int64 = 0
    while (i < parts.size) {
        if (i > 0) {
            out += separator
        }
        out += parts[i]
        i += 1
    }
    return out
}

/** 供单测直接验证扁平/映射两种消费组形态。 */
public func decodeGroupEntry(entry: RespValue): String {
    let flat = if (respKind(entry) == KIND_ARRAY || respKind(entry) == KIND_MAP) {
        if (respKind(entry) == KIND_MAP) { respMapEntriesOf(entry) } else { respItemsOf(entry) }
    } else {
        Array<RespValue>()
    }
    let parts = ArrayList<String>()
    for (pair in respPairsOf(flat)) {
        parts.add(respTextOf(pair[0]) + "=" + respTextOf(pair[1]))
    }
    return joinText(parts.toArray(), ",")
}

/** 供单测取文本用（避免测试里重复实现取值逻辑）。 */
public func bitmapByteText(byte: UInt8): String {
    return binaryOf(byte)
}

public func firstBytes(reply: RespValue): Int64 {
    match (reply) {
        case RespBulk(bytes) => return bytes.size
        case _ => return respTextOf(reply).size
    }
}
