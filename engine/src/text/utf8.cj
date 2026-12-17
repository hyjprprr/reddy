package reddy_engine.text

import std.collection.ArrayList

/**
 * UTF-8 编解码工具。
 *
 * 独立成包是为了让 `format/` 不反向依赖 `reddy_engine` 根包：
 * 应用侧把 `reddy_engine` 作为 combined module 时，根包与子包互相引用会形成环。
 */

/** 字符串编码为 UTF-8 字节。 */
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
            if (k == 1 && (b < lower || b > upper)) {
                return true
            }
            if ((b & 0xC0) != 0x80) {
                return true
            }
            k = k + 1
        }
        index = index + need + 1
    }
    return false
}
