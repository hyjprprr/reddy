package reddy_engine

import reddy_engine.text.hasInvalidUtf8

/**
 * 逻辑类型的判定规则。
 *
 * Redis 只有五种底层类型，界面却要呈现十种形态：bitmap 与 HyperLogLog 都是 string，
 * geo 是 zset。判定必须保守——把普通字符串误判成位图，用户看到的是一屏乱码方块，
 * 这比「没自动识别、需要手动切换」糟糕得多。因此每条规则都只认明确的证据：
 * HLL 认 `HYLL` 魔数，geo 认 geohash 分数落在有效经纬度范围内，bitmap 认控制字节
 * 或非法 UTF-8 序列（仅高位字节不算，合法中文不能被误伤）。
 */
public const HLL_MAGIC: String = "HYLL"

/** HyperLogLog 的头部固定为 `HYLL`，这是 Redis 的实现细节，但也是唯一可靠的信号。 */
public func isHllHead(bytes: Array<UInt8>): Bool {
    if (bytes.size < 4) {
        return false
    }
    return Int64(bytes[0]) == 72 && Int64(bytes[1]) == 89 && Int64(bytes[2]) == 76 && Int64(bytes[3]) == 76
}

/**
 * 是否像二进制。
 *
 * 两类证据：① 文本里几乎不会出现的控制字节（制表、换行、回车放行，
 * 高位字节放行，因为可能是 UTF-8 中文）；② 非法 UTF-8 序列。
 * 后者必须查——SETBIT 写出的位图常是 0xDB 0x6D 这类高位字节组合，
 * 单看字节值全是「可放行」范围，但拼不成合法 UTF-8，按文本解码就是乱码。
 * 含 NUL 一定不是文本。
 */
public func looksBinaryValue(bytes: Array<UInt8>): Bool {
    if (bytes.size == 0) {
        return false
    }
    for (b in bytes) {
        let value = Int64(b)
        if (value == 0 || value < 9 || (value > 13 && value < 32) || value == 127) {
            return true
        }
    }
    return hasInvalidUtf8(bytes)
}

public const GEO_LAT_MIN: Float64 = -85.05112878
public const GEO_LAT_MAX: Float64 = 85.05112878
public const GEO_LON_MIN: Float64 = -180.0
public const GEO_LON_MAX: Float64 = 180.0
public const GEO_BITS: Int64 = 26
/** 2^52；geohash 分值上限。 */
public const GEO_MAX_SCORE: Float64 = 4503599627370496.0

public class GeoPoint {
    public var lon: Float64 = 0.0
    public var lat: Float64 = 0.0
    public var ok: Bool = false
}

/**
 * 把 Redis 的 geohash 分值还原成经纬度。
 *
 * 分值是一个 52 位整数，由纬度、经度的 26 位交错而成。注意交错顺序：
 * Redis 的 `geohashEncode` 调用的是 `interleave64(lat_offset, long_offset)`，
 * 因此**偶数位是纬度、奇数位是经度**。反过来解会得到一组「看起来也合法」的坐标，
 * 但落在完全错误的位置——这类错误不会报错，只会静默指向错误的地方。
 *
 * 52 位超出 Float64 的精确整数范围，所以用 Int64 整除取位，不能用位移跨过 26 位。
 */
public func decodeGeoScore(score: Float64): GeoPoint {
    let point = GeoPoint()
    if (score.isNaN() || score < 0.0 || score > GEO_MAX_SCORE) {
        return point
    }
    let whole: Int64 = Int64(score)
    var latBits: Int64 = 0
    var lonBits: Int64 = 0
    var latFactor: Int64 = 1
    var lonFactor: Int64 = 2
    var i: Int64 = 0
    while (i < GEO_BITS) {
        let latBit = (whole / latFactor) % 2
        let lonBit = (whole / lonFactor) % 2
        var bitValue: Int64 = 1
        var k: Int64 = 0
        while (k < i) {
            bitValue = bitValue * 2
            k += 1
        }
        latBits += latBit * bitValue
        lonBits += lonBit * bitValue
        latFactor = latFactor * 4
        lonFactor = lonFactor * 4
        i += 1
    }
    var cells: Float64 = 1.0
    var c: Int64 = 0
    while (c < GEO_BITS) {
        cells = cells * 2.0
        c += 1
    }
    point.lon = GEO_LON_MIN + (Float64(lonBits) + 0.5) / cells * (GEO_LON_MAX - GEO_LON_MIN)
    point.lat = GEO_LAT_MIN + (Float64(latBits) + 0.5) / cells * (GEO_LAT_MAX - GEO_LAT_MIN)
    point.ok = true
    return point
}

/**
 * 分值是否像一个 geohash。
 *
 * 这不是证明，只是「值得自动按 geo 展示」的阈值：整数、在 52 位范围内、
 * 还原出的经纬度落在合法区间。普通 zset 的整数分值（如 100、2000）同样会命中 0,0 附近，
 * 因此调用方仍需允许用户手动切回 zset 视图——自动判定错误时要有退路。
 */
public func looksLikeGeoScore(score: Float64): Bool {
    if (score.isNaN() || score.isInf() || score <= 0.0 || score > GEO_MAX_SCORE) {
        return false
    }
    if (score != Float64(Int64(score))) {
        return false
    }
    let point = decodeGeoScore(score)
    return point.ok && point.lat >= GEO_LAT_MIN && point.lat <= GEO_LAT_MAX &&
        point.lon >= GEO_LON_MIN && point.lon <= GEO_LON_MAX
}

/** 经纬度格式化为 6 位小数：Redis GEO 本身只有厘米级精度，再多位是假精确。 */
public func formatCoord(value: Float64): String {
    if (value.isNaN()) {
        return "nan"
    }
    if (value.isInf()) {
        return if (value > 0.0) { "inf" } else { "-inf" }
    }
    let scaled = Int64(value * 1000000.0 + if (value >= 0.0) { 0.5 } else { -0.5 })
    let negative = scaled < 0
    let abs: Int64 = if (negative) { -scaled } else { scaled }
    let whole = abs / 1000000
    var frac = (abs % 1000000).toString()
    while (frac.size < 6) {
        frac = "0" + frac
    }
    let sign = if (negative) { "-" } else { "" }
    return sign + whole.toString() + "." + frac
}
