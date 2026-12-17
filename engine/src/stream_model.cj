package reddy_engine

import std.collection.ArrayList
import reddy_engine.core.trimWhitespace
import std.convert.Parsable

/**
 * Stream 工作台的纯逻辑：key 摘要、entry 时间线、消费组计数与写入命令生成。
 * 真正的 RESP 解析仍复用值 Handler；这里只钉住「计数同源」「lag 缺失不显示零」
 * 「XADD 用服务端 ID」这些容易看错的行为。
 */

public class StreamKeyInfo {
    public let name: String
    public let len: Int64
    public let groups: Int64

    public init(name: String, len: Int64, groups: Int64) {
        this.name = name
        this.len = len
        this.groups = groups
    }
}

/** 一条 entry：ID + 字段对。 */
public class StreamEntry {
    public let id: String
    public let fields: Array<Array<String>>

    public init(id: String, fields: Array<Array<String>>) {
        this.id = id
        this.fields = fields
    }

    public func fieldCount(): Int64 {
        return this.fields.size
    }
}

/** XPENDING 返回的一条待确认条目。 */
public class PendingEntry {
    public let id: String
    public var consumer: String
    public var idleMs: Int64
    public var deliveries: Int64

    public init(id: String, consumer: String, idleMs: Int64, deliveries: Int64) {
        this.id = id
        this.consumer = consumer
        this.idleMs = idleMs
        this.deliveries = deliveries
    }

    public func idleText(): String {
        if (this.idleMs < 0) {
            return "未知"
        }
        if (this.idleMs < 1000) {
            return this.idleMs.toString() + "ms"
        }
        if (this.idleMs < 60000) {
            let seconds = Float64(this.idleMs) / 1000.0
            return fixed1(seconds) + "s"
        }
        if (this.idleMs < 3600000) {
            return (this.idleMs / 60000).toString() + "m"
        }
        return (this.idleMs / 3600000).toString() + "h"
    }
}

func fixed1(value: Float64): String {
    let scaled = Int64(value * 10.0 + 0.5)
    return (scaled / 10).toString() + "." + (scaled % 10).toString()
}

/** 一个消费组摘要。lag 为 -1 表示服务端未返回。 */
public class ConsumerGroup {
    public let name: String
    public let consumers: Int64
    public var pending: Int64
    public let lag: Int64

    public init(name: String, consumers: Int64, pending: Int64, lag: Int64) {
        this.name = name
        this.consumers = consumers
        this.pending = pending
        this.lag = lag
    }

    public func lagText(): String {
        return if (this.lag < 0) { "未知" } else { this.lag.toString() }
    }
}

/** 按 entry 计算 key 的条目数：key 列表与时间线顶部必须用同一个来源。 */
public func countEntries(entries: Array<StreamEntry>): Int64 {
    return entries.size
}

/** XADD 命令：`*` 让服务端生成 ID。 */
public func xaddCommand(key: String, fields: Array<Array<String>>): Array<String> {
    let args = ArrayList<String>()
    args.add("XADD")
    args.add(key)
    args.add("*")
    for (pair in fields) {
        if (pair.size >= 2) {
            args.add(pair[0])
            args.add(pair[1])
        }
    }
    return args.toArray()
}

/** XADD 输入校验：key 为空或字段不完整时不能下发。 */
public func validateXadd(key: String, fields: Array<Array<String>>): String {
    if (trimWhitespace(key).size == 0) {
        return "请填写 stream key"
    }
    if (fields.size == 0) {
        return "请填写至少一个字段"
    }
    for (pair in fields) {
        if (pair.size < 2 || trimWhitespace(pair[0]).size == 0) {
            return "字段名不能为空"
        }
        if (pair[1].size == 0) {
            return "字段值不能为空"
        }
    }
    return ""
}

/** XADD 表单里的一对字段 / 值。 */
public class FieldPair {
    public var field: String
    public var value: String

    public init(field: String, value: String) {
        this.field = field
        this.value = value
    }
}

public func nextFieldPair(): FieldPair {
    return FieldPair("", "")
}

/** 字段对 → XADD 需要的 string[][]，保持输入顺序。 */
public func fieldPairsToArgs(pairs: Array<FieldPair>): Array<Array<String>> {
    let out = ArrayList<Array<String>>()
    for (pair in pairs) {
        if (trimWhitespace(pair.field).size == 0 && pair.value.size == 0) {
            continue
        }
        out.add([pair.field, pair.value])
    }
    return out.toArray()
}

/** 删除指定下标的字段对；越界时原样返回。 */
public func filterFieldPairs(pairs: Array<FieldPair>, index: Int64): Array<FieldPair> {
    if (index < 0 || index >= pairs.size) {
        return pairs
    }
    let out = ArrayList<FieldPair>()
    var i: Int64 = 0
    while (i < pairs.size) {
        if (i != index) {
            out.add(FieldPair(pairs[i].field, pairs[i].value))
        }
        i += 1
    }
    return out.toArray()
}

public func xackCommand(key: String, group: String, id: String): Array<String> {
    return ["XACK", key, group, id]
}

/** 从 XINFO GROUPS 的扁平字段解析消费组。 */
public func groupFromPairs(pairs: Array<Array<String>>): ConsumerGroup {
    var name = ""
    var consumers: Int64 = 0
    var pending: Int64 = 0
    var lag: Int64 = -1
    var hasLag = false
    for (pair in pairs) {
        let field = pair[0]
        let value = if (pair.size > 1) { pair[1] } else { "" }
        if (field == "name") {
            name = value
        } else if (field == "consumers") {
            consumers = streamParseInt(value, 0)
        } else if (field == "pending") {
            pending = streamParseInt(value, 0)
        } else if (field == "lag") {
            try {
                lag = Int64.parse(value)
                hasLag = true
            } catch (err: Exception) {
                hasLag = false
            }
        }
    }
    return ConsumerGroup(name, consumers, pending, if (hasLag) { lag } else { -1 })
}

func streamParseInt(text: String, fallback: Int64): Int64 {
    try {
        return Int64.parse(text)
    } catch (err: Exception) {
        return fallback
    }
}

/** 确认成功后从 pending 列表移除该 entry，并把计数减一。 */
public func ackPending(pending: ArrayList<PendingEntry>, group: ConsumerGroup, id: String): Bool {
    var i: Int64 = 0
    while (i < pending.size) {
        if (pending[i].id == id) {
            pending.remove(at: i)
            group.pending = if (group.pending > 0) { group.pending - 1 } else { 0 }
            return true
        }
        i += 1
    }
    return false
}

public const STREAM_POLL_MS: Int64 = 2000
public const STREAM_CONSUME_COUNT: Int64 = 10
public const STREAM_CLAIM_IDLE_MS: Int64 = 10000

public func xgroupCreateCommand(key: String, group: String): Array<String> {
    return ["XGROUP", "CREATE", key, group, "0", "MKSTREAM"]
}

public func xgroupDestroyCommand(key: String, group: String): Array<String> {
    return ["XGROUP", "DESTROY", key, group]
}

public func xreadGroupCommand(key: String, group: String, consumer: String,
    count: Int64, newMessages: Bool): Array<String> {
    let n = if (count > 0) { count } else { STREAM_CONSUME_COUNT }
    return ["XREADGROUP", "GROUP", group, consumer, "COUNT", n.toString(),
        "STREAMS", key, if (newMessages) { ">" } else { "0" }]
}

public func xclaimCommand(key: String, group: String, consumer: String,
    minIdleMs: Int64, ids: Array<String>): Array<String> {
    let args = ArrayList<String>()
    args.add("XCLAIM")
    args.add(key)
    args.add(group)
    args.add(consumer)
    args.add((if (minIdleMs > 0) { minIdleMs } else { 0 }).toString())
    for (id in ids) {
        args.add(id)
    }
    return args.toArray()
}

public func validateConsumerName(name: String): String {
    return if (trimWhitespace(name).size == 0) { "请填写消费者名称" } else { "" }
}

/** 定时轮询拉回的新条目合并进时间线：按 ID 去重，新条目在最前。 */
public func mergeNewEntries(existing: Array<StreamEntry>, incoming: Array<StreamEntry>): Array<StreamEntry> {
    let seen = ArrayList<String>()
    for (entry in existing) {
        seen.add(entry.id)
    }
    let fresh = ArrayList<StreamEntry>()
    for (entry in incoming) {
        if (!seen.contains(entry.id)) {
            fresh.add(entry)
            seen.add(entry.id)
        }
    }
    if (fresh.size == 0) {
        return existing
    }
    for (entry in existing) {
        fresh.add(entry)
    }
    return fresh.toArray()
}

/** XCLAIM 成功后更新 pending 行的消费者、投递次数与空闲时长。 */
public func claimPending(pending: Array<PendingEntry>, id: String, newConsumer: String): Bool {
    for (entry in pending) {
        if (entry.id == id) {
            entry.consumer = newConsumer
            entry.deliveries += 1
            entry.idleMs = 0
            return true
        }
    }
    return false
}
