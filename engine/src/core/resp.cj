package reddy_engine.core

import std.collection.ArrayList
import std.convert.Parsable

/**
 * RESP 值模型与 UTF-8 编解码。
 * 与 ArkTS 侧 `domain/resp` 的语义一一对应：值按字节保留、文本解码按 WHATWG 容错、
 * 展示文本按类型给出「值」而不是类型名。所有能力都不依赖 `ohos.*`，可在宿主单测。
 */
public const KIND_SIMPLE: String = "simple"
public const KIND_ERROR: String = "error"
public const KIND_INTEGER: String = "integer"
public const KIND_BULK: String = "bulk"
public const KIND_NULL: String = "null"
public const KIND_ARRAY: String = "array"
public const KIND_MAP: String = "map"
public const KIND_SET: String = "set"
public const KIND_DOUBLE: String = "double"
public const KIND_BOOLEAN: String = "boolean"
public const KIND_BIGNUM: String = "bignum"
public const KIND_VERBATIM: String = "verbatim"
public const KIND_PUSH: String = "push"

public class RespMapEntry {
    public let key: RespValue
    public let value: RespValue

    public init(key: RespValue, value: RespValue) {
        this.key = key
        this.value = value
    }
}

public enum RespValue {
    | RespNull
    | RespSimple(String)
    | RespError(String)
    | RespBulk(Array<UInt8>)
    | RespInteger(Int64, String)
    | RespDouble(Float64, String)
    | RespBool(Bool)
    | RespBigNumber(String)
    | RespVerbatim(String, String)
    | RespArray(Array<RespValue>)
    | RespMap(Array<RespMapEntry>)
    | RespSet(Array<RespValue>)
    | RespPush(Array<RespValue>)
}

public func emptyByteArray(): Array<UInt8> {
    return ArrayList<UInt8>().toArray()
}

/** 值 -> 类型判别名（与 ArkTS `kind` 字段一致）。 */
public func respKind(value: RespValue): String {
    match (value) {
        case RespNull => return KIND_NULL
        case RespSimple(_) => return KIND_SIMPLE
        case RespError(_) => return KIND_ERROR
        case RespBulk(_) => return KIND_BULK
        case RespInteger(_, _) => return KIND_INTEGER
        case RespDouble(_, _) => return KIND_DOUBLE
        case RespBool(_) => return KIND_BOOLEAN
        case RespBigNumber(_) => return KIND_BIGNUM
        case RespVerbatim(_, _) => return KIND_VERBATIM
        case RespArray(_) => return KIND_ARRAY
        case RespMap(_) => return KIND_MAP
        case RespSet(_) => return KIND_SET
        case RespPush(_) => return KIND_PUSH
    }
}

/** 任意回复压成一行展示文本：每种类型都给「值」，容器只给规模。 */
public func respText(value: RespValue): String {
    match (value) {
        case RespSimple(text) => return text
        case RespError(message) => return "ERR " + message
        case RespBulk(bytes) => return truncateText(utf8Decode(bytes), 120, bytes.size)
        case RespInteger(_, raw) => return raw
        case RespNull => return "(nil)"
        case RespArray(items) => return "数组[${items.size}]" // i18n-ignore: tech
        case RespSet(items) => return "集合[${items.size}]" // i18n-ignore: tech
        case RespMap(entries) => return "映射[${entries.size}]" // i18n-ignore: tech
        case RespPush(items) => return "推送[${items.size}]" // i18n-ignore: tech
        case RespBool(flag) =>
            if (flag) {
                return "true"
            }
            return "false"
        case RespDouble(_, raw) => return raw
        case RespBigNumber(digits) => return digits
        case RespVerbatim(_, text) => return text
    }
}

public func bytesToText(bytes: Array<UInt8>): String {
    return utf8Decode(bytes)
}

/** 按字符截断，避免把多字节字符切成非法序列。 */
func truncateText(text: String, limit: Int64, byteLength: Int64): String {
    var out = ""
    var count: Int64 = 0
    for (rune in text.runes()) {
        if (count >= limit) {
            return out + "…（共 ${byteLength} 字节）" // i18n-ignore: tech
        }
        let runes: Array<Rune> = [rune]
        out = out + String(runes)
        count = count + 1
    }
    return out
}

/** 字符串编码为 UTF-8 字节（含代理项时按替换字符处理）。 */
public func utf8Encode(input: String): Array<UInt8> {
    let out = ArrayList<UInt8>()
    for (rune in input.runes()) {
        appendCodePoint(out, UInt32(rune))
    }
    return out.toArray()
}

func appendCodePoint(out: ArrayList<UInt8>, cp: UInt32): Unit {
    if (cp < 0x80) {
        out.add(UInt8(cp))
    } else if (cp < 0x800) {
        out.add(UInt8(0xC0 | (cp >> 6)))
        out.add(UInt8(0x80 | (cp & 0x3F)))
    } else if (cp < 0x10000) {
        out.add(UInt8(0xE0 | (cp >> 12)))
        out.add(UInt8(0x80 | ((cp >> 6) & 0x3F)))
        out.add(UInt8(0x80 | (cp & 0x3F)))
    } else {
        out.add(UInt8(0xF0 | (cp >> 18)))
        out.add(UInt8(0x80 | ((cp >> 12) & 0x3F)))
        out.add(UInt8(0x80 | ((cp >> 6) & 0x3F)))
        out.add(UInt8(0x80 | (cp & 0x3F)))
    }
}

/** UTF-8 解码：非法或截断序列替换为 U+FFFD，不抛异常。 */
public func utf8Decode(bytes: Array<UInt8>): String {
    let out = ArrayList<UInt8>()
    var index: Int64 = 0
    while (index < bytes.size) {
        let b0 = bytes[index]
        if (b0 < 0x80) {
            out.add(b0)
            index = index + 1
            continue
        }
        var need: Int64 = 0
        var cp: UInt32 = 0
        var min: UInt32 = 0
        if (b0 >= 0xC2 && b0 <= 0xDF) {
            need = 1
            cp = UInt32(b0 & 0x1F)
            min = 0x80
        } else if (b0 >= 0xE0 && b0 <= 0xEF) {
            need = 2
            cp = UInt32(b0 & 0x0F)
            min = 0x800
        } else if (b0 >= 0xF0 && b0 <= 0xF4) {
            need = 3
            cp = UInt32(b0 & 0x07)
            min = 0x10000
        } else {
            appendReplacement(out)
            index = index + 1
            continue
        }
        if (index + need >= bytes.size) {
            appendReplacement(out)
            index = index + 1
            continue
        }
        var valid = true
        var k: Int64 = 1
        while (k <= need) {
            let b = bytes[index + k]
            if ((b & 0xC0) != 0x80) {
                valid = false
                break
            }
            cp = (cp << 6) | UInt32(b & 0x3F)
            k = k + 1
        }
        if (!valid || cp < min || cp > 0x10FFFF || (cp >= 0xD800 && cp <= 0xDFFF)) {
            appendReplacement(out)
            index = index + 1
            continue
        }
        var emit: Int64 = 0
        while (emit <= need) {
            out.add(bytes[index + emit])
            emit = emit + 1
        }
        index = index + need + 1
    }
    return String.fromUtf8(out.toArray())
}

func appendReplacement(out: ArrayList<UInt8>): Unit {
    out.add(0xEF)
    out.add(0xBF)
    out.add(0xBD)
}

/** 统计字符的 UTF-8 字节数，不分配中间数组。 */
public func utf8Length(input: String): Int64 {
    var total: Int64 = 0
    for (rune in input.runes()) {
        total = total + Rune.utf8Size(rune)
    }
    return total
}

/** 是否存在明确的非法 UTF-8 序列；末尾截断不算证据（采样可能切在字符中间）。 */
public func hasInvalidUtf8(bytes: Array<UInt8>): Bool {
    var index: Int64 = 0
    while (index < bytes.size) {
        let b0 = bytes[index]
        if (b0 < 0x80) {
            index = index + 1
            continue
        }
        var need: Int64 = 0
        var lower: UInt8 = 0x80
        var upper: UInt8 = 0xBF
        if (b0 >= 0xC2 && b0 <= 0xDF) {
            need = 1
        } else if (b0 >= 0xE0 && b0 <= 0xEF) {
            need = 2
            if (b0 == 0xE0) {
                lower = 0xA0
            } else if (b0 == 0xED) {
                upper = 0x9F
            }
        } else if (b0 >= 0xF0 && b0 <= 0xF4) {
            need = 3
            if (b0 == 0xF0) {
                lower = 0x90
            } else if (b0 == 0xF4) {
                upper = 0x8F
            }
        } else {
            return true
        }
        var k: Int64 = 1
        while (k <= need) {
            if (index + k >= bytes.size) {
                return false
            }
            let b = bytes[index + k]
            let min: UInt8 = if (k == 1) {
                lower
            } else {
                0x80
            }
            let max: UInt8 = if (k == 1) {
                upper
            } else {
                0xBF
            }
            if (b < min || b > max) {
                return true
            }
            k = k + 1
        }
        index = index + need + 1
    }
    return false
}

/** 值 -> 跨界 WireNode，供桥与引擎出口共用。 */
public func respToWire(value: RespValue): WireNode {
    match (value) {
        case RespNull => return wireNull()
        case RespSimple(text) => return wireText(text)
        case RespError(message) => return wireError(message)
        case RespBulk(bytes) => return wireBytes(bytes)
        case RespInteger(_, raw) => return wireIntRaw(raw)
        case RespDouble(_, raw) => return wireDoubleRaw(raw)
        case RespBool(flag) => return wireBool(flag)
        case RespBigNumber(digits) => return wireBigNumber(digits)
        case RespVerbatim(format, text) => return wireVerbatim(format + ":" + text)
        case RespArray(items) => return wireArray(respChildrenToWire(items))
        case RespSet(items) => return wireSet(respChildrenToWire(items))
        case RespPush(items) => return wirePush(respChildrenToWire(items))
        case RespMap(entries) =>
            let pairs = ArrayList<WireNode>()
            for (entry in entries) {
                pairs.add(respToWire(entry.key))
                pairs.add(respToWire(entry.value))
            }
            return wireMap(pairs.toArray())
    }
}

func respChildrenToWire(items: Array<RespValue>): Array<WireNode> {
    let nodes = ArrayList<WireNode>()
    for (item in items) {
        nodes.add(respToWire(item))
    }
    return nodes.toArray()
}

/** WireNode -> 值；未知标签按数组处理，与 ArkTS 桥保持一致。 */
public func wireToResp(node: WireNode): RespValue {
    match (node.t) {
        case "i" => return integerFromWire(node)
        case "s" => return RespSimple(node.v)
        case "e" => return RespError(node.v)
        case "n" => return RespNull
        case "b" => return RespBulk(node.b)
        case "d" => return RespDouble(0.0, node.v)
        case "bool" => return RespBool(node.v == "true")
        case "bignum" => return RespBigNumber(node.v)
        case "verb" => return RespVerbatim("txt", node.v)
        case "set" => return RespSet(wireChildrenToResp(node.nodes))
        case "push" => return RespPush(wireChildrenToResp(node.nodes))
        case "m" =>
            let flat = wireChildrenToResp(node.nodes)
            let entries = ArrayList<RespMapEntry>()
            var index: Int64 = 0
            while (index + 1 < flat.size) {
                entries.add(RespMapEntry(flat[index], flat[index + 1]))
                index = index + 2
            }
            return RespMap(entries.toArray())
        case _ => return RespArray(wireChildrenToResp(node.nodes))
    }
}

func wireChildrenToResp(nodes: Array<WireNode>): Array<RespValue> {
    let values = ArrayList<RespValue>()
    for (node in nodes) {
        values.add(wireToResp(node))
    }
    return values.toArray()
}

/** 去掉首尾空白（空格、制表、回车、换行）。 */
public func trimWhitespace(text: String): String {
    let runes = text.toRuneArray()
    var start: Int64 = 0
    while (start < runes.size && isWhitespaceRune(runes[start])) {
        start += 1
    }
    var end = runes.size
    while (end > start && isWhitespaceRune(runes[end - 1])) {
        end -= 1
    }
    if (start >= end) {
        return ""
    }
    let builder = StringBuilder()
    var i = start
    while (i < end) {
        builder.append(runes[i])
        i += 1
    }
    return builder.toString()
}

func isWhitespaceRune(r: Rune): Bool {
    return r == r' ' || r == r'\t' || r == r'\r' || r == r'\n'
}

/** 整数节点：保留服务端原文，同时把数值解析出来，供分页/计数直接使用。 */
func integerFromWire(node: WireNode): RespValue {
    try {
        return RespInteger(Int64.parse(node.v), node.v)
    } catch (err: Exception) {
        return RespInteger(0, node.v)
    }
}