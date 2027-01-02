package reddy_engine

import std.collection.ArrayList
import reddy_engine.i18n.tr

/**
 * 数据模型层骨架：W3 起承载类型判定、分页读值、写回与键元信息。
 * 这里只放纯数据与常量，不依赖任何 host 能力，供 cjpm test 直接覆盖。
 */
public const T_STRING: String = "string"
public const T_HASH: String = "hash"
public const T_LIST: String = "list"
public const T_SET: String = "set"
public const T_ZSET: String = "zset"
public const T_STREAM: String = "stream"
public const T_BITMAP: String = "bitmap"
public const T_HLL: String = "hll"
public const T_GEO: String = "geo"
public const T_JSON: String = "json"
public const T_UNKNOWN: String = "unknown"

/** 值页单页条数：list 分页偏移与 zset/hash 扫描 COUNT 共用，界面页码也按它换算。 */
public const VALUE_PAGE_LIMIT: Int64 = 100

/** 体积估算的两种含义：字节数，或元素个数。混为一谈会让用户误判容量。 */
public const SIZE_BYTES: String = "bytes"
public const SIZE_COUNT: String = "count"
public const SIZE_UNKNOWN: String = "unknown"

/** 写入操作种类。 */
public const W_SET: String = "set"
public const W_ADD: String = "add"
public const W_UPDATE: String = "update"
public const W_REMOVE: String = "remove"
public const W_TRIM: String = "trim"
public const W_INCR: String = "incr"
public const W_TTL: String = "ttl"

/** 集合类结构的排序维度。 */
public const ORDER_SCORE: String = "score"
public const ORDER_MEMBER: String = "member"

/**
 * 一页数据请求。
 *
 * `cursor` 用于 SCAN 族（哈希/集合）与 list 的起始下标，两者语义不同但在调用侧都表现为
 * 「上一页给我的继续位置」，因此合并成一个字段，避免界面为不同结构写两套翻页逻辑。
 */
public class PageRequest {
    public var cursor: String = "0"
    /** 列表起始偏移（list 用索引区间分页）。 */
    public var offset: Int64 = 0
    /** 单页上限。集合类作为 SCAN 的 COUNT 提示，list 作为区间长度。 */
    public var limit: Int64 = 100
    /** 服务端 MATCH 模式，空串表示不限。 */
    public var pattern: String = ""
    /** zset 排序维度，其余类型忽略。 */
    public var order: String = ORDER_SCORE
    public var desc: Bool = false

    public static func first(limit: Int64): PageRequest {
        let page = PageRequest()
        page.limit = limit
        return page
    }

    /** 下一页：游标沿用它自己返回的值，offset 累加已读条数。 */
    public func next(cursor: String, consumed: Int64): PageRequest {
        let page = PageRequest()
        page.cursor = cursor
        page.offset = this.offset + consumed
        page.limit = this.limit
        page.pattern = this.pattern
        page.order = this.order
        page.desc = this.desc
        return page
    }

    /** 模式变化（MATCH / 排序）必须从头开始，否则会用旧游标跳过一批数据。 */
    public func reset(): PageRequest {
        let page = PageRequest()
        page.limit = this.limit
        page.pattern = this.pattern
        page.order = this.order
        page.desc = this.desc
        return page
    }
}

/** 视图中的一行。`id` 是行身份，写入与刷新都按它定位，不依赖行号（行号会被重排打乱）。 */
public class ValueRow {
    public let id: String
    public let cells: Array<String>
    public let editable: Bool

    public init(id: String, cells: Array<String>, editable: Bool) {
        this.id = id
        this.cells = cells
        this.editable = editable
    }
}

/** 一次读取的结果。所有类型共用同一形状，界面据此渲染，不必按类型分支。 */
public class ValueView {
    public var typeId: String = T_UNKNOWN
    public var label: String = ""
    public var columns: ArrayList<String> = ArrayList<String>()
    public var rows: ArrayList<ValueRow> = ArrayList<ValueRow>()
    /** 单值类型（string / json）的正文。 */
    public var text: String = ""
    /** 继续翻页用的位置；`hasMore` 为 false 时无意义。 */
    public var cursor: String = ""
    public var hasMore: Bool = false
    /** 元素总数；-1 表示无法低成本获知。 */
    public var total: Int64 = -1
    /** 是否因单页上限而截断。 */
    public var truncated: Bool = false
    /** 需要额外说明的事（如 HLL 不可逐项读取、消费组 lag）。 */
    public var note: String = ""

    public init() {}

    public static func empty(typeId: String): ValueView {
        let view = ValueView()
        view.typeId = typeId
        return view
    }
}

/** 键的元信息。`rawType` 是 TYPE 的原话，`type` 是逻辑类型。 */
public class KeyMeta {
    public var key: String = ""
    public var rawType: String = T_UNKNOWN
    public var typeId: String = T_UNKNOWN
    public var encoding: String = ""
    /** 秒；-1 永久，-2 键不存在。 */
    public var ttl: Int64 = -1
    /** 按 `sizeKind` 解释。 */
    public var size: Int64 = -1
    public var sizeKind: String = SIZE_UNKNOWN
    /** 体积的来源命令，界面可据此说明「为什么是估算」。 */
    public var sizeSource: String = ""
    public var exists: Bool = true
    /** zset 的分值样本看起来像 geohash；仅用于提示「可按 geo 查看」，不自动切换。 */
    public var suggestGeo: Bool = false
}

/** 写入请求。字段偏多是有意的：每类结构只用自己的几个，胜过让调用方拼裸参数数组。 */
public class WriteOp {
    public var kind: String
    public var key: String
    /** hash 字段 / set 成员 / zset 成员 / stream 字段名 / geo 成员。 */
    public var field: String = ""
    /** 值 / zset 分值 / 增量 / geo 经度文本。 */
    public var value: String = ""
    /** list 下标（-1 表示不适用）。 */
    public var index: Int64 = -1
    /** zset 分值；用字符串保留 `1e400` 之类原样输入，避免被 double 改写。 */
    public var score: String = ""
    /** geo 纬度。 */
    public var lat: String = ""
    /** TTL 秒数；0 表示持久化。 */
    public var ttlSeconds: Int64 = 0

    public init(kind: String, key: String) {
        this.kind = kind
        this.key = key
    }
}

/** 写入结果。失败时必须带上服务端原文，界面不能自己编一句「保存失败」。 */
public class WriteOutcome {
    public var ok: Bool = false
    /** 被只读模式拦下，未发送任何命令。 */
    public var blocked: Bool = false
    /** 该类型不支持此操作，同样未发送命令。 */
    public var unsupported: Bool = false
    public var message: String = ""
    /** 需要界面就地更新的提示，如「分值已更新，行已重排」。 */
    public var effect: String = ""

    public init() {}

    public static func done(effect: String): WriteOutcome {
        let outcome = WriteOutcome()
        outcome.ok = true
        outcome.effect = effect
        return outcome
    }

    public static func fail(message: String): WriteOutcome {
        let outcome = WriteOutcome()
        outcome.message = message
        return outcome
    }

    public static func unsupportedOp(message: String): WriteOutcome {
        let outcome = WriteOutcome()
        outcome.unsupported = true
        outcome.message = message
        return outcome
    }

    public static func blockedByReadOnly(): WriteOutcome {
        let outcome = WriteOutcome()
        outcome.blocked = true
        outcome.message = tr("err.write.sessionReadOnly")
        return outcome
    }
}

public func knownTypes(): Array<String> {
    return [T_STRING, T_HASH, T_LIST, T_SET, T_ZSET, T_STREAM, T_BITMAP, T_HLL, T_GEO, T_JSON, T_UNKNOWN]
}
