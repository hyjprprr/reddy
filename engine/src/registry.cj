package reddy_engine

/**
 * 类型注册表。
 *
 * 分派规则按「证据强度」排序，宁可不识别也不要识别错：
 * - `HYLL` 魔数 → HLL，这是唯一强证据；
 * - 含控制字节的 string → 位图（启发式，可能误判，因此界面允许切回文本）；
 * - geo 不自动判定。任何整数 zset 分值都能「解码」成经纬度，
 *   毫秒时间戳分值会被解成非洲西海岸的某个点——自动判定必然误伤。
 *   因此 geo 只能由用户显式切换，注册表只提供 `GEO` 的入口。
 */

/** 判定逻辑类型所需的样本：只有少量字节与首个分值，绝不拉全量值。 */
public class TypeSample {
    /** string 的头部字节，用于认 `HYLL` 魔数与二进制特征。 */
    public var headBytes: ?Array<UInt8> = None
    /** zset 前几个分值，仅用于「是否建议按 geo 查看」。 */
    public var scores: Array<Float64> = Array<Float64>()
}

public class TypeRegistry {
    private let hasJson: Bool

    public init(hasJson: Bool) {
        this.hasJson = hasJson
    }

    /**
     * 按 TYPE / 编码 / 样本分派逻辑类型。
     *
     * `override` 非空时直接采用（用户在详情页手动选择「按 geo 查看」或「按文本查看」）。
     * 手动选择优先于自动判定，是这类启发式识别唯一可靠的安全阀。
     */
    public func resolve(rawType: String, encoding: String, sample: TypeSample, override: String): String {
        if (override.size > 0 && byId(override)) {
            return override
        }
        let lowered = asciiLower(rawType)
        if (lowered == T_STRING) {
            match (sample.headBytes) {
                case Some(bytes) =>
                    if (isHllHead(bytes)) {
                        return T_HLL
                    }
                    if (looksBinaryValue(bytes)) {
                        return T_BITMAP
                    }
                case None => ()
            }
            return T_STRING
        }
        if (lowered == T_HASH) {
            return T_HASH
        }
        if (lowered == T_LIST) {
            return T_LIST
        }
        if (lowered == T_SET) {
            return T_SET
        }
        if (lowered == T_ZSET) {
            return T_ZSET
        }
        if (lowered == T_STREAM) {
            return T_STREAM
        }
        // KeyMetaReader 会把 TYPE 统一转小写，这里必须按小写匹配，
        // 否则 RedisJSON 的 ReJSON-RL 永远落到 unknown，用户看到「暂不支持」却无从下手。
        if (lowered == "rejson-rl" || lowered == "json" || lowered == "rejson") {
            return if (this.hasJson) { T_JSON } else { T_UNKNOWN }
        }
        return T_UNKNOWN
    }

    /**
     * 是否值得提示「这个 zset 看起来像地理集合」。只提示，不自动切换。
     *
     * 加了 `1e9` 下限：普通 zset 的分值多是 1、2、100 这类小整数，
     * 它们同样能「解码」出合法经纬度，但那种提示只是噪声。
     * 即使如此仍会误报（毫秒时间戳分值约 1.7e12），所以它只是提示，用户点一下即可回到 zset 视图。
     */
    public static func geoSuggestion(sample: TypeSample): Bool {
        if (sample.scores.size == 0) {
            return false
        }
        for (score in sample.scores) {
            if (!looksLikeGeoScore(score) || score < 1000000000.0) {
                return false
            }
        }
        return true
    }
}

/** 界面的视图切换只认这个：给什么 id 就认什么类型，不再做类型推断。 */
public func byId(id: String): Bool {
    return id == T_STRING || id == T_JSON || id == T_HASH || id == T_LIST || id == T_SET ||
        id == T_ZSET || id == T_GEO || id == T_STREAM || id == T_BITMAP || id == T_HLL
}

/** 只做 ASCII 小写：服务端类型名都是 ASCII，避免依赖 locale。 */
public func asciiLower(text: String): String {
    return text.toAsciiLower()
}
