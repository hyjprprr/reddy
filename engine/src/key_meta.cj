package reddy_engine

import reddy_engine.core.*
import std.collection.ArrayList

/** 一批命令中的一条，带标签以便解码时按语义取值而不靠下标硬编码。 */
public class PlanStep {
    public let index: Int64
    public let label: String
    public let command: Array<String>

    public init(index: Int64, label: String, command: Array<String>) {
        this.index = index
        this.label = label
        this.command = command
    }
}

/** 一次批量读取计划：命令顺序发送，解码时按 `steps` 的同一顺序消费回复。 */
public class BatchPlan {
    public let steps = ArrayList<PlanStep>()

    public init() {}

    public func commands(): Array<Array<String>> {
        let out = ArrayList<Array<String>>()
        for (step in this.steps) {
            out.add(step.command)
        }
        return out.toArray()
    }

    public func add(index: Int64, label: String, command: Array<String>): Unit {
        this.steps.add(PlanStep(index, label, command))
    }
}

/**
 * 键元信息读取。
 *
 * 分两轮而不是一轮：想知道「用哪条命令估算体积」必须先知道 TYPE，想知道「是不是 HLL」
 * 必须先拿到值头部。硬凑成一轮只能对所有键盲发所有命令，其中大半会返回 WRONGTYPE，
 * 既浪费往返也让日志充满噪声。两轮仍然是批量流水线，10 个键是 6 条命令/轮，
 * 不是 10 次串行往返。
 *
 * 体积一律走低成本命令，绝不为了估算而取值：`STRLEN`、`HLEN`、`LLEN`、`SCARD`、`ZCARD`、`XLEN`
 * 都是 O(1)；`MEMORY USAGE` 只在没有更便宜的选择时使用（JSON）。
 */
public class KeyMetaReader {
    /**
     * 第一轮：类型、编码、TTL。
     * TTL 返回 -2 表示键已不存在——这是并发删除的信号，必须让上层知道，
     * 否则界面会继续显示一个已经被别人删掉的键。
     */
    public static func phaseOnePlan(keys: Array<String>): BatchPlan {
        let plan = BatchPlan()
        var i: Int64 = 0
        while (i < keys.size) {
            plan.add(i, "type", ["TYPE", keys[i]])
            plan.add(i, "encoding", ["OBJECT", "ENCODING", keys[i]])
            plan.add(i, "ttl", ["TTL", keys[i]])
            i += 1
        }
        return plan
    }

    public static func decodePhaseOne(plan: BatchPlan, replies: Array<RespValue>, keys: Array<String>): Array<KeyMeta> {
        let metas = ArrayList<KeyMeta>()
        for (key in keys) {
            let meta = KeyMeta()
            meta.key = key
            metas.add(meta)
        }
        var s: Int64 = 0
        while (s < plan.steps.size) {
            let step = plan.steps[s]
            let meta = metas[step.index]
            match (respAt(replies, s)) {
                case Some(reply) =>
                    if (step.label == "type") {
                        let raw = respTextOf(reply)
                        meta.rawType = if (raw.size > 0) { asciiLower(raw) } else { T_UNKNOWN }
                        meta.typeId = meta.rawType
                    } else if (step.label == "encoding") {
                        meta.encoding = if (respIsError(reply)) { "" } else { respTextOf(reply) }
                    } else if (step.label == "ttl") {
                        let ttl = respIntOf(reply)
                        meta.ttl = ttl
                        if (ttl == -2) {
                            meta.exists = false
                            meta.rawType = T_UNKNOWN
                            meta.typeId = T_UNKNOWN
                        }
                    }
                case None => ()
            }
            s += 1
        }
        return metas.toArray()
    }

    /**
     * 第二轮：按类型的体积命令，以及判定用的极小样本。
     * 样本只有 16 字节（string）或 3 个分值（zset），与「不得为估算拉全量值」不冲突。
     */
    public static func phaseTwoPlan(metas: Array<KeyMeta>, hasJson: Bool): BatchPlan {
        let plan = BatchPlan()
        var i: Int64 = 0
        while (i < metas.size) {
            let meta = metas[i]
            if (meta.exists) {
                let typeId = TypeRegistry(hasJson).resolve(meta.rawType, meta.encoding, TypeSample(), "")
                match (handlerFor(typeId, hasJson)) {
                    case Some(handler) =>
                        let sizeCommand = handler.sizeCommand(meta.key)
                        if (sizeCommand.size > 0) {
                            plan.add(i, "size", sizeCommand)
                        }
                    case None => ()
                }
                if (meta.rawType == "string") {
                    plan.add(i, "head", ["GETRANGE", meta.key, "0", "15"])
                } else if (meta.rawType == "zset") {
                    plan.add(i, "score", ["ZRANGE", meta.key, "0", "2", "WITHSCORES"])
                }
            }
            i += 1
        }
        return plan
    }

    /**
     * 解第二轮并回填元信息。
     *
     * `OBJECT ENCODING` 对不存在的键会报错，此时 encoding 留空——
     * 界面显示「—」比显示一条 ERR 更有用，错误本身已经由 `exists=false` 表达了。
     */
    public static func decodePhaseTwo(plan: BatchPlan, replies: Array<RespValue>, metas: Array<KeyMeta>,
        hasJson: Bool): Array<KeyMeta> {
        let registry = TypeRegistry(hasJson)
        var s: Int64 = 0
        while (s < plan.steps.size) {
            let step = plan.steps[s]
            let meta = metas[step.index]
            match (respAt(replies, s)) {
                case Some(reply) =>
                    if (step.label == "size") {
                        if (respIsError(reply)) {
                            meta.size = -1
                            meta.sizeKind = SIZE_UNKNOWN
                        } else {
                            meta.size = respIntOf(reply)
                            let typeId = registry.resolve(meta.rawType, meta.encoding, TypeSample(), "")
                            match (handlerFor(typeId, hasJson)) {
                                case Some(handler) => meta.sizeKind = handler.sizeKind()
                                case None => meta.sizeKind = SIZE_UNKNOWN
                            }
                            meta.sizeSource = step.command[0]
                        }
                    } else if (step.label == "head") {
                        let sample = TypeSample()
                        sample.headBytes = Some(bulkBytesOf(reply))
                        meta.typeId = registry.resolve(meta.rawType, meta.encoding, sample, "")
                    } else if (step.label == "score") {
                        let sample = TypeSample()
                        sample.scores = scoresOf(reply)
                        meta.typeId = registry.resolve(meta.rawType, meta.encoding, sample, "")
                        meta.suggestGeo = TypeRegistry.geoSuggestion(sample)
                    }
                case None => ()
            }
            s += 1
        }
        // 没有体积命令的类型（未知类型）也不能留着 -1 被误读成「0 字节」
        for (meta in metas) {
            if (meta.exists && meta.sizeSource.size == 0) {
                meta.sizeKind = SIZE_UNKNOWN
                if (meta.rawType == "string") {
                    meta.sizeKind = SIZE_BYTES
                }
            }
        }
        return metas
    }
}

func bulkBytesOf(reply: RespValue): Array<UInt8> {
    match (reply) {
        case RespBulk(bytes) => return bytes
        case _ => return Array<UInt8>()
    }
}

func scoresOf(reply: RespValue): Array<Float64> {
    let out = ArrayList<Float64>()
    let items = respItemsOf(reply)
    if (items.size > 0 && respKind(items[0]) == KIND_ARRAY) {
        for (item in items) {
            let pair = respItemsOf(item)
            if (pair.size >= 2) {
                out.add(respNumOf(pair[1]))
            }
        }
        return out.toArray()
    }
    var i: Int64 = 1
    while (i < items.size) {
        out.add(respNumOf(items[i]))
        i += 2
    }
    return out.toArray()
}

/** 供单测断言「体积命令是否与类型匹配」。 */
public func sizeCommandOf(meta: KeyMeta, hasJson: Bool): String {
    let typeId = TypeRegistry(hasJson).resolve(meta.rawType, meta.encoding, TypeSample(), "")
    match (handlerFor(typeId, hasJson)) {
        case Some(handler) => return joinCommand(handler.sizeCommand(meta.key))
        case None => return ""
    }
}

/** 错误文本透传（体积命令失败时用）。 */
public func sizeError(reply: RespValue): String {
    return if (respIsError(reply)) { respErrorText(reply) } else { "" }
}

func joinCommand(command: Array<String>): String {
    var out = ""
    var i: Int64 = 0
    while (i < command.size) {
        if (i > 0) {
            out += " "
        }
        out += command[i]
        i += 1
    }
    return out
}
