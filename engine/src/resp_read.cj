package reddy_engine

import reddy_engine.core.RespValue
import reddy_engine.core.RespMapEntry
import reddy_engine.core.utf8Decode
import std.collection.ArrayList
import std.convert.Parsable

/**
 * 回复的取值工具。
 *
 * 所有函数都不抛异常：数据层的解码面对的是服务端返回的任意字节，
 * 一个意外类型就让整页崩掉是不可接受的。取不到就返回空串 / -1，
 * 由调用方决定是显示「—」还是报错。
 */
public func respIsError(value: RespValue): Bool {
    match (value) {
        case RespError(_) => return true
        case _ => return false
    }
}

public func respErrorText(value: RespValue): String {
    match (value) {
        case RespError(message) => return message
        case _ => return ""
    }
}

/** 压成一行文本，仅用于展示与简单取值。 */
public func respTextOf(value: RespValue): String {
    match (value) {
        case RespBulk(bytes) => return utf8Decode(bytes)
        case RespSimple(text) => return text
        case RespInteger(_, raw) => return raw
        case RespDouble(_, raw) => return raw
        case RespBigNumber(digits) => return digits
        case RespVerbatim(_, text) => return text
        case RespBool(flag) => return if (flag) { "true" } else { "false" }
        case _ => return ""
    }
}

public func respIntOf(value: RespValue): Int64 {
    match (value) {
        case RespInteger(parsed, _) => return parsed
        case RespDouble(parsed, _) => return Int64(parsed)
        case _ => return parseIntOr(respTextOf(value), -1)
    }
}

public func respNumOf(value: RespValue): Float64 {
    match (value) {
        case RespDouble(parsed, _) => return parsed
        case RespInteger(parsed, _) => return Float64(parsed)
        case _ => return parseFloatOr(respTextOf(value), Float64.NaN)
    }
}

/** 数组 / 集合 / 推送三种「一串值」统一取出；其余类型返回空数组。 */
public func respItemsOf(value: RespValue): Array<RespValue> {
    match (value) {
        case RespArray(items) => return items
        case RespSet(items) => return items
        case RespPush(items) => return items
        case _ => return Array<RespValue>()
    }
}

public func respMapEntriesOf(value: RespValue): Array<RespValue> {
    let out = ArrayList<RespValue>()
    match (value) {
        case RespMap(entries) =>
            for (entry in entries) {
                out.add(entry.key)
                out.add(entry.value)
            }
        case _ => ()
    }
    return out.toArray()
}

public func respIsNull(value: RespValue): Bool {
    match (value) {
        case RespNull => return true
        case _ => return false
    }
}

/**
 * 取扁平数组里的第 n 个，越界返回 null。
 * 解码时逐项取比一次 `for` 更啰嗦，但少了「数组长度不对就静默错位」的风险。
 */
public func respAt(items: Array<RespValue>, index: Int64): ?RespValue {
    if (index < 0 || index >= items.size) {
        return None
    }
    return Some(items[index])
}

/** 扁平数组按 [键, 值, 键, 值…] 转成成对的二维数组，尾部残缺的丢掉。 */
public func respPairsOf(flat: Array<RespValue>): Array<Array<RespValue>> {
    let pairs = ArrayList<Array<RespValue>>()
    var i: Int64 = 0
    while (i + 1 < flat.size) {
        pairs.add([flat[i], flat[i + 1]])
        i += 2
    }
    return pairs.toArray()
}

/**
 * 把浮点分值格式化成「不留无意义小数」的文本。
 * `2.0` 显示成 `2`，否则 zset 里全是 `2.0000000000000004` 之类的噪声。
 */
public func respScoreText(value: Float64): String {
    if (value.isNaN()) {
        return "nan"
    }
    if (value.isInf()) {
        return if (value > 0.0) { "inf" } else { "-inf" }
    }
    let whole = Float64(Int64(value))
    if (whole == value) {
        return Int64(value).toString()
    }
    var text = formatFixed(value, 6)
    while (text.endsWith("0")) {
        text = text[0..text.size - 1]
    }
    if (text.endsWith(".")) {
        text = text[0..text.size - 1]
    }
    return text
}

func parseIntOr(text: String, fallback: Int64): Int64 {
    try {
        return Int64.parse(text)
    } catch (err: Exception) {
        return fallback
    }
}

func parseFloatOr(text: String, fallback: Float64): Float64 {
    try {
        return Float64.parse(text)
    } catch (err: Exception) {
        return fallback
    }
}

/** 固定小数位格式化：避免依赖平台格式化库，host 与真机行为一致。 */
func formatFixed(value: Float64, digits: Int64): String {
    var factor: Float64 = 1.0
    var i: Int64 = 0
    while (i < digits) {
        factor = factor * 10.0
        i += 1
    }
    let rounded = Int64(value * factor + if (value >= 0.0) { 0.5 } else { -0.5 })
    let negative = rounded < 0
    var abs: Int64 = if (negative) { -rounded } else { rounded }
    var divisor: Int64 = 1
    var j: Int64 = 0
    while (j < digits) {
        divisor = divisor * 10
        j += 1
    }
    let whole = abs / divisor
    var frac = abs % divisor
    var fracText = frac.toString()
    while (fracText.size < digits) {
        fracText = "0" + fracText
    }
    let sign = if (negative) { "-" } else { "" }
    return sign + whole.toString() + "." + fracText
}
