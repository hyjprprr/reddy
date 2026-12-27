package reddy_engine.format

import std.collection.ArrayList

/**
 * 基于码位的字符串工具集。
 *
 * 仓颉 String 没有 trim / substring / charAt 这类按字符的 API，
 * 探测与解析层统一以 rune 数组为基准做切片，保证多字节字符不被从中间切断。
 */

let FORM_FEED: Rune = Rune(UInt32(0x0C))
let VERTICAL_TAB: Rune = Rune(UInt32(0x0B))
let EOF_RUNE: Rune = Rune(UInt32(0))

/** 是否为空白码位：空格、制表、换行、回车、换页、垂直制表。 */
func isSpaceRune(r: Rune): Bool {
    return r == r' ' || r == r'\t' || r == r'\n' || r == r'\r' || r == FORM_FEED || r == VERTICAL_TAB
}

/** rune 数组切片转文本，区间为 [start, end)，越界部分自动收敛。 */
public func runesToText(runes: Array<Rune>, start: Int64, end: Int64): String {
    var from = start
    var to = end
    if (from < 0) {
        from = 0
    }
    if (to > runes.size) {
        to = runes.size
    }
    if (from >= to) {
        return ""
    }
    let part = ArrayList<Rune>()
    var i = from
    while (i < to) {
        part.add(runes[i])
        i += 1
    }
    return String(part.toArray())
}

/** 按码位切片文本，区间为 [start, end)。 */
public func runeSubstring(text: String, start: Int64, end: Int64): String {
    return runesToText(text.toRuneArray(), start, end)
}

/** 去掉首尾空白。 */
public func trimText(text: String): String {
    let runes = text.toRuneArray()
    var start: Int64 = 0
    var end: Int64 = runes.size
    while (start < end && isSpaceRune(runes[start])) {
        start += 1
    }
    while (end > start && isSpaceRune(runes[end - 1])) {
        end -= 1
    }
    return runesToText(runes, start, end)
}

/** 码位个数。 */
public func runeCount(text: String): Int64 {
    return text.toRuneArray().size
}

/** 单码位文本。 */
public func runeText(r: Rune): String {
    let runes: Array<Rune> = [r]
    return String(runes)
}

/** 从 from 起查找 target 首次出现的码位下标；找不到返回 -1。 */
public func runeIndexOf(runes: Array<Rune>, target: Rune, from: Int64): Int64 {
    var i = from
    while (i < runes.size) {
        if (runes[i] == target) {
            return i
        }
        i += 1
    }
    return -1
}

/** runes 的 [pos, pos+prefix.size) 是否等于 prefix。 */
public func runesStartsWithAt(runes: Array<Rune>, pos: Int64, prefix: Array<Rune>): Bool {
    if (pos < 0 || pos + prefix.size > runes.size) {
        return false
    }
    var i: Int64 = 0
    while (i < prefix.size) {
        if (runes[pos + i] != prefix[i]) {
            return false
        }
        i += 1
    }
    return true
}

/** 从 from 起查找 needle 首次出现的码位下标；找不到返回 -1。 */
public func runesIndexOf(runes: Array<Rune>, needle: Array<Rune>, from: Int64): Int64 {
    if (needle.size == 0) {
        return from
    }
    var i = from
    while (i + needle.size <= runes.size) {
        if (runesStartsWithAt(runes, i, needle)) {
            return i
        }
        i += 1
    }
    return -1
}

/** 拼接字符串数组。 */
public func joinStrings(parts: Array<String>, sep: String): String {
    let sb = StringBuilder()
    var i: Int64 = 0
    while (i < parts.size) {
        if (i > 0) {
            sb.append(sep)
        }
        sb.append(parts[i])
        i += 1
    }
    return sb.toString()
}

/** 纯数字串（0-9）转 Int64；空串或含非数字返回 None。 */
public func parseDecimal(text: String): ?Int64 {
    let runes = text.toRuneArray()
    if (runes.size == 0) {
        return None
    }
    var value: Int64 = 0
    var i: Int64 = 0
    while (i < runes.size) {
        let r = runes[i]
        if (r < r'0' || r > r'9') {
            return None
        }
        value = value * 10 + (Int64(UInt32(r)) - Int64(UInt32(r'0')))
        i += 1
    }
    return Some(value)
}

/** 非负整数十进制文本，前导零补齐到 width 位。 */
public func padNumber(value: Int64, width: Int64): String {
    var text = value.toString()
    while (runeCount(text) < width) {
        text = "0" + text
    }
    return text
}

/** 向下取整除法（除数为正）。 */
public func floorDiv(value: Int64, divisor: Int64): Int64 {
    let q = value / divisor
    if (value % divisor != 0 && value < 0) {
        return q - 1
    }
    return q
}

/** 与 floorDiv 配套的非负余数。 */
public func floorMod(value: Int64, divisor: Int64): Int64 {
    return value - floorDiv(value, divisor) * divisor
}

/** 十六进制码位转数值；非法返回 -1。 */
public func hexRuneValue(r: Rune): Int64 {
    if (r >= r'0' && r <= r'9') {
        return Int64(UInt32(r)) - 48
    }
    if (r >= r'a' && r <= r'f') {
        return Int64(UInt32(r)) - 97 + 10
    }
    if (r >= r'A' && r <= r'F') {
        return Int64(UInt32(r)) - 65 + 10
    }
    return -1
}

/** 非负整数的十六进制大写文本（不补零），用于错误提示。 */
public func hexUpper(value: Int64): String {
    if (value == 0) {
        return "0"
    }
    var v = value
    var out = ""
    while (v > 0) {
        out = HEX_CHARS[Int64(v % 16)] + out
        v /= 16
    }
    return out
}
