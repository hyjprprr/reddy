package reddy_engine.data

/**
 * 数据模型层骨架：W3 起承载类型判定、分页读值、写回与键元信息。
 * W1 只固化类型标签与分页入参，供后续 DTO 共用。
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
public const SIZE_UNKNOWN: Int64 = -1

public class PageRequest {
    public let key: String
    public let cursor: String
    public let count: Int64

    public init(key: String, cursor: String, count: Int64) {
        this.key = key
        this.cursor = cursor
        this.count = count
    }
}

public func knownTypes(): Array<String> {
    return [T_STRING, T_HASH, T_LIST, T_SET, T_ZSET, T_STREAM, T_BITMAP, T_HLL, T_GEO, T_JSON, T_UNKNOWN]
}
