package reddy_engine.format

import std.collection.ArrayList

/**
 * Base64 编解码（标准字母表与 URL 安全字母表）。
 *
 * 判定「这段文本是不是 base64」需要对字符集与长度做严格校验——
 * 系统解码器遇到非法输入的行为因版本而异，不适合拿来当判定依据，
 * 因此这里手写实现，探测行为可在宿主单测直接断言。
 */

const ALPHABET: String = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"

let ALPHABET_RUNES: Array<Rune> = ALPHABET.toRuneArray()

public class Base64Result {
    public var ok: Bool = false
    public var bytes: Array<UInt8> = Array<UInt8>()
    public var error: String = ""
}

func valueOf(ch: Rune, urlSafe: Bool): Int64 {
    if (ch >= r'A' && ch <= r'Z') {
        return Int64(UInt32(ch)) - 65
    }
    if (ch >= r'a' && ch <= r'z') {
        return Int64(UInt32(ch)) - 97 + 26
    }
    if (ch >= r'0' && ch <= r'9') {
        return Int64(UInt32(ch)) - 48 + 52
    }
    if (ch == r'+') {
        return 62
    }
    if (ch == r'/') {
        return 63
    }
    if (urlSafe && ch == r'-') {
        return 62
    }
    if (urlSafe && ch == r'_') {
        return 63
    }
    return -1
}

/** 去掉空格、制表、换行与回车：PEM、邮件头里的 base64 常按 64 列折行。 */
public func stripBase64Space(text: String): String {
    let out = ArrayList<Rune>()
    for (r in text.toRuneArray()) {
        if (r == r' ' || r == r'\t' || r == r'\n' || r == r'\r') {
            continue
        }
        out.add(r)
    }
    return String(out.toArray())
}

/** 字符集与长度是否构成合法 base64（不判断解码后的内容是否有意义）。 */
public func isBase64Text(text: String, urlSafe: Bool): Bool {
    let runes = stripBase64Space(text).toRuneArray()
    if (runes.size < 8) {
        return false
    }
    var end = runes.size
    var padding: Int64 = 0
    while (end > 0 && runes[end - 1] == r'=') {
        padding += 1
        end -= 1
        if (padding > 2) {
            return false
        }
    }
    // 填充可以省略（`aGVsbG8` 就是合法的），因此只校验字符集与「残余 1 字符」这种硬错误
    var i: Int64 = 0
    while (i < end) {
        if (valueOf(runes[i], urlSafe) < 0) {
            return false
        }
        i += 1
    }
    // 只剩 1 个有效字符时无法构成一个字节
    if ((end + padding) % 4 == 1) {
        return false
    }
    return true
}

func decodeBody(body: String, urlSafe: Bool): Base64Result {
    let result = Base64Result()
    let runes = body.toRuneArray()
    var end = runes.size
    while (end > 0 && runes[end - 1] == r'=') {
        end -= 1
    }
    let out = ArrayList<UInt8>()
    var i: Int64 = 0
    while (i + 4 <= end) {
        let c0 = valueOf(runes[i], urlSafe)
        let c1 = valueOf(runes[i + 1], urlSafe)
        let c2 = valueOf(runes[i + 2], urlSafe)
        let c3 = valueOf(runes[i + 3], urlSafe)
        if (c0 < 0 || c1 < 0 || c2 < 0 || c3 < 0) {
            result.error = "包含 base64 字母表之外的字符" // i18n-ignore: tech
            return result
        }
        let packed = (c0 << 18) | (c1 << 12) | (c2 << 6) | c3
        out.add(UInt8((packed >> 16) & 0xFF))
        out.add(UInt8((packed >> 8) & 0xFF))
        out.add(UInt8(packed & 0xFF))
        i += 4
    }
    let rest = end - i
    if (rest == 2) {
        let c0 = valueOf(runes[i], urlSafe)
        let c1 = valueOf(runes[i + 1], urlSafe)
        if (c0 < 0 || c1 < 0) {
            result.error = "尾部字符非法" // i18n-ignore: tech
            return result
        }
        out.add(UInt8(((c0 << 2) | (c1 >> 4)) & 0xFF))
    } else if (rest == 3) {
        let c0 = valueOf(runes[i], urlSafe)
        let c1 = valueOf(runes[i + 1], urlSafe)
        let c2 = valueOf(runes[i + 2], urlSafe)
        if (c0 < 0 || c1 < 0 || c2 < 0) {
            result.error = "尾部字符非法" // i18n-ignore: tech
            return result
        }
        out.add(UInt8(((c0 << 2) | (c1 >> 4)) & 0xFF))
        out.add(UInt8(((c1 << 4) | (c2 >> 2)) & 0xFF))
    } else if (rest == 1) {
        result.error = "长度不合法" // i18n-ignore: tech
        return result
    }
    result.bytes = out.toArray()
    result.ok = true
    return result
}

/** 标准 alphabet + `+` `/`。 */
public func base64Decode(text: String): Base64Result {
    let body = stripBase64Space(text)
    if (!isBase64Text(body, false)) {
        let result = Base64Result()
        result.error = "不是合法的 base64 文本" // i18n-ignore: tech
        return result
    }
    return decodeBody(body, false)
}

/** URL 安全 alphabet + `-` `_`，JWT 用的就是这种（且不带填充）。 */
public func base64UrlDecode(text: String): Base64Result {
    let body = stripBase64Space(text)
    if (!isBase64Text(body, true)) {
        let result = Base64Result()
        result.error = "不是合法的 base64url 文本" // i18n-ignore: tech
        return result
    }
    return decodeBody(body, true)
}

/** 编码：没有填充需求时省略 `=`，便于在提示里展示紧凑形式。 */
public func base64Encode(bytes: Array<UInt8>, padding: Bool): String {
    let out = ArrayList<Rune>()
    var i: Int64 = 0
    while (i + 3 <= bytes.size) {
        let packed = (Int64(bytes[i]) << 16) | (Int64(bytes[i + 1]) << 8) | Int64(bytes[i + 2])
        out.add(ALPHABET_RUNES[(packed >> 18) & 0x3F])
        out.add(ALPHABET_RUNES[(packed >> 12) & 0x3F])
        out.add(ALPHABET_RUNES[(packed >> 6) & 0x3F])
        out.add(ALPHABET_RUNES[packed & 0x3F])
        i += 3
    }
    let rest = bytes.size - i
    if (rest == 1) {
        let packed = Int64(bytes[i]) << 16
        out.add(ALPHABET_RUNES[(packed >> 18) & 0x3F])
        out.add(ALPHABET_RUNES[(packed >> 12) & 0x3F])
        if (padding) {
            out.add(r'=')
            out.add(r'=')
        }
    } else if (rest == 2) {
        let packed = (Int64(bytes[i]) << 16) | (Int64(bytes[i + 1]) << 8)
        out.add(ALPHABET_RUNES[(packed >> 18) & 0x3F])
        out.add(ALPHABET_RUNES[(packed >> 12) & 0x3F])
        out.add(ALPHABET_RUNES[(packed >> 6) & 0x3F])
        if (padding) {
            out.add(r'=')
        }
    }
    return String(out.toArray())
}
