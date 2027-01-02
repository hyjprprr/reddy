package reddy_engine.format

import reddy_engine.text.utf8Decode
import reddy_engine.i18n.tr
import reddy_engine.i18n.tf
import std.collection.ArrayList

/**
 * 低层特征识别：魔数、字符集、轻量格式（JWT / URL / 时间戳 / XML 结构）。
 *
 * 每个函数都只回答「这段字节像不像 X」，不负责排序或置信度——那是 `probe.cj` 的事。
 * 拆开的原因是这些判定要能单独测：一个魔数写错，会让整类内容在界面上消失。
 */

public const M_GZIP: String = "gzip"
public const M_ZLIB: String = "zlib"
public const M_PNG: String = "png"
public const M_JPEG: String = "jpeg"
public const M_PDF: String = "pdf"

public func startsWithBytes(bytes: Array<UInt8>, prefix: Array<Int64>): Bool {
    if (bytes.size < prefix.size) {
        return false
    }
    var i: Int64 = 0
    while (i < prefix.size) {
        if (Int64(bytes[i]) != prefix[i]) {
            return false
        }
        i += 1
    }
    return true
}

public func startsWithAscii(bytes: Array<UInt8>, text: String): Bool {
    let runes = text.toRuneArray()
    if (bytes.size < runes.size) {
        return false
    }
    var i: Int64 = 0
    while (i < runes.size) {
        if (Int64(bytes[i]) != Int64(UInt32(runes[i]))) {
            return false
        }
        i += 1
    }
    return true
}

let ZLIB_SECOND_BYTES: Array<UInt8> = [0x01, 0x5E, 0x9C, 0xDA]

func isZlibSecondByte(value: UInt8): Bool {
    for (b in ZLIB_SECOND_BYTES) {
        if (b == value) {
            return true
        }
    }
    return false
}

/** 魔数识别。返回空串表示没有命中任何已知二进制格式。 */
public func magicId(bytes: Array<UInt8>): String {
    if (bytes.size >= 2 && bytes[0] == 0x1F && bytes[1] == 0x8B) {
        return M_GZIP
    }
    if (bytes.size >= 2 && bytes[0] == 0x78 && isZlibSecondByte(bytes[1]) &&
        ((Int64(bytes[0]) << 8) | Int64(bytes[1])) % 31 == 0) {
        return M_ZLIB
    }
    if (startsWithBytes(bytes, [0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A])) {
        return M_PNG
    }
    if (startsWithBytes(bytes, [0xFF, 0xD8, 0xFF])) {
        return M_JPEG
    }
    if (startsWithAscii(bytes, "%PDF-")) {
        return M_PDF
    }
    return ""
}

public func magicLabel(id: String): String {
    if (id == M_GZIP) {
        return tr("fmt.magic.gzip")
    }
    if (id == M_ZLIB) {
        return tr("fmt.magic.zlib")
    }
    if (id == M_PNG) {
        return tr("fmt.magic.png")
    }
    if (id == M_JPEG) {
        return tr("fmt.magic.jpeg")
    }
    if (id == M_PDF) {
        return tr("fmt.magic.pdf")
    }
    return tr("fmt.view.binary")
}

/** ISO 8601 风格的时间文本，保留秒即可：毫秒在排查缓存时没有意义。 */
func pad2(value: Int64): String {
    return padNumber(value, 2)
}

func formatDate(epochMs: Int64): String {
    let seconds = floorDiv(epochMs, 1000)
    let days = floorDiv(seconds, 86400)
    let rem = seconds - days * 86400
    let (y, m, d) = civilFromDays(days)
    return y.toString() + "-" + pad2(m) + "-" + pad2(d) + " " +
        pad2(rem / 3600) + ":" + pad2((rem % 3600) / 60) + ":" + pad2(rem % 60) + " UTC"
}

/**
 * 时间戳识别：只认 10 位（秒）与 13 位（毫秒）纯数字，且落在 2000–2100 年之间。
 * 这个区间是有意的窄：`1234567890` 是 2009 年，而 `100` 这种值更可能是计数器，
 * 把它显示成 1970 年只会误导。
 */
public func timestampNote(text: String): String {
    let trimmed = trimText(text)
    let runes = trimmed.toRuneArray()
    if (runes.size == 0) {
        return ""
    }
    for (r in runes) {
        if (r < r'0' || r > r'9') {
            return ""
        }
    }
    let digits = runes.size
    if (digits != 10 && digits != 13) {
        return ""
    }
    let rawOpt = parseDecimal(trimmed)
    if (rawOpt.isNone()) {
        return ""
    }
    let raw = rawOpt.getOrThrow()
    let epochMs = if (digits == 10) { raw * 1000 } else { raw }
    if (epochMs < 946684800000 || epochMs > 4102444800000) {
        return ""
    }
    return tf("fmt.magic.timestamp", [formatDate(epochMs), tr(if (digits == 10) { "fmt.time.seconds" } else { "fmt.time.milliseconds" })])
}

public func isUrl(text: String): Bool {
    let trimmed = trimText(text)
    let count = runeCount(trimmed)
    if (count == 0 || count > 2048) {
        return false
    }
    let schemes: Array<String> = ["http://", "https://", "redis://", "rediss://", "ftp://", "ws://", "wss://"]
    for (scheme in schemes) {
        if (trimmed.startsWith(scheme)) {
            let runes = trimmed.toRuneArray()
            var k = runeCount(scheme)
            while (k < runes.size) {
                let ch = runes[k]
                if (ch == r' ' || ch == r'\n' || ch == r'\t' || ch == r'\r') {
                    return false
                }
                k += 1
            }
            return runes.size > runeCount(scheme)
        }
    }
    return false
}

public class JwtParts {
    public var valid: Bool = false
    public var header: String = ""
    public var payload: String = ""
    public var note: String = ""
}

/**
 * JWT 识别：三段 base64url，头段必须解出带 `alg` 的 JSON 对象。
 * 只按「三个点」判断会把 `a.b.c` 这种普通字符串也算进来，必须解开头段才有证据。
 */
public func inspectJwt(text: String): JwtParts {
    let parts = JwtParts()
    let trimmed = trimText(text)
    let segments = trimmed.split(".")
    if (segments.size != 3) {
        return parts
    }
    var i: Int64 = 0
    while (i < 3) {
        if (runeCount(segments[i]) == 0) {
            return parts
        }
        i += 1
    }
    let head = decodeBase64UrlText(segments[0])
    if (runeCount(head) == 0) {
        return parts
    }
    let headJson = parseJson(head)
    if (!headJson.ok || headJson.top != J_OBJECT) {
        return parts
    }
    var hasAlg = false
    for (key in headJson.node.keys) {
        if (key == "alg") {
            hasAlg = true
        }
    }
    if (!hasAlg) {
        return parts
    }
    parts.valid = true
    parts.header = head
    parts.payload = decodeBase64UrlText(segments[1])
    parts.note = tf("fmt.magic.jwtNote", [runeCount(segments[2]).toString()])
    return parts
}

func decodeBase64UrlText(segment: String): String {
    let decoded = base64UrlDecode(segment)
    if (!decoded.ok) {
        return ""
    }
    // 用 UTF-8 解码：JWT 里的中文声明必须原样显示
    return utf8Decode(decoded.bytes)
}

let XML_COMMENT_OPEN: Array<Rune> = "<!--".toRuneArray()
let XML_COMMENT_CLOSE: Array<Rune> = "-->".toRuneArray()
let XML_CDATA_OPEN: Array<Rune> = "<![CDATA[".toRuneArray()
let XML_CDATA_CLOSE: Array<Rune> = "]]>".toRuneArray()
let XML_DOCTYPE_UPPER: Array<Rune> = "<!DOCTYPE".toRuneArray()
let XML_DOCTYPE_LOWER: Array<Rune> = "<!doctype".toRuneArray()
let XML_PI_OPEN: Array<Rune> = "<?".toRuneArray()
let XML_PI_CLOSE: Array<Rune> = "?>".toRuneArray()
let XML_DECL: Array<Rune> = "<?xml".toRuneArray()
let XML_CLOSE_OPEN: Array<Rune> = "</".toRuneArray()

public class XmlCheck {
    public var ok: Bool = false
    /** 结构完整时的置信度；`<?xml` 声明再加一点。 */
    public var confidence: Float64 = 0.0
    public var error: String = ""
    public var root: String = ""
    public var elements: Int64 = 0
}

/**
 * XML 结构检查。
 *
 * 不做完整的 XML 解析（DTD、实体、命名空间都不在探测范围内），
 * 只验证「标签成对、只有一个根、注释与 CDATA 不干扰」——这足以区分
 * 真正的 XML 与「恰好以 `<` 开头的文本」，后者在日志里非常常见。
 */
public func checkXml(text: String): XmlCheck {
    let check = XmlCheck()
    let trimmed = trimText(text)
    let runes = trimmed.toRuneArray()
    if (runes.size == 0 || runes[0] != r'<') {
        return check
    }
    var pos: Int64 = 0
    let stack = ArrayList<String>()
    var roots: Int64 = 0
    var elements: Int64 = 0
    var sawDeclaration = false

    while (pos < runes.size) {
        if (runes[pos] != r'<') {
            // 文本内容：跳过，直到下一个标签。顶层出现非空白文本即不是良构 XML。
            var next = runeIndexOf(runes, r'<', pos)
            if (next < 0) {
                next = runes.size
            }
            let textPart = runesToText(runes, pos, next)
            if (stack.size == 0 && runeCount(trimText(textPart)) > 0) {
                check.error = "根元素之外存在文本内容" // i18n-ignore: tech
                return check
            }
            pos = next
            continue
        }
        if (runesStartsWithAt(runes, pos, XML_COMMENT_OPEN)) {
            let end = runesIndexOf(runes, XML_COMMENT_CLOSE, pos + 4)
            if (end < 0) {
                check.error = "注释未闭合" // i18n-ignore: tech
                return check
            }
            pos = end + 3
            continue
        }
        if (runesStartsWithAt(runes, pos, XML_CDATA_OPEN)) {
            let end = runesIndexOf(runes, XML_CDATA_CLOSE, pos + 9)
            if (end < 0) {
                check.error = "CDATA 未闭合" // i18n-ignore: tech
                return check
            }
            pos = end + 3
            continue
        }
        if (runesStartsWithAt(runes, pos, XML_DOCTYPE_UPPER) || runesStartsWithAt(runes, pos, XML_DOCTYPE_LOWER)) {
            let end = runeIndexOf(runes, r'>', pos)
            if (end < 0) {
                check.error = "DOCTYPE 未闭合" // i18n-ignore: tech
                return check
            }
            pos = end + 1
            continue
        }
        if (runesStartsWithAt(runes, pos, XML_PI_OPEN)) {
            let end = runesIndexOf(runes, XML_PI_CLOSE, pos + 2)
            if (end < 0) {
                check.error = "处理指令未闭合" // i18n-ignore: tech
                return check
            }
            if (pos == 0) {
                sawDeclaration = runesStartsWithAt(runes, 0, XML_DECL)
            }
            pos = end + 2
            continue
        }
        if (runesStartsWithAt(runes, pos, XML_CLOSE_OPEN)) {
            let end = runeIndexOf(runes, r'>', pos + 2)
            if (end < 0) {
                check.error = "结束标签未闭合" // i18n-ignore: tech
                return check
            }
            let name = trimText(runesToText(runes, pos + 2, end))
            if (stack.size == 0 || stack[stack.size - 1] != name) {
                check.error = "结束标签 </" + name + "> 与开始标签不匹配" // i18n-ignore: tech
                return check
            }
            stack.remove(at: stack.size - 1)
            pos = end + 1
            continue
        }
        let end = runeIndexOf(runes, r'>', pos + 1)
        if (end < 0) {
            check.error = "开始标签未闭合" // i18n-ignore: tech
            return check
        }
        var body = runesToText(runes, pos + 1, end)
        var bodyRunes = body.toRuneArray()
        let selfClosing = bodyRunes.size > 0 && bodyRunes[bodyRunes.size - 1] == r'/'
        if (selfClosing) {
            body = runesToText(bodyRunes, 0, bodyRunes.size - 1)
            bodyRunes = body.toRuneArray()
        }
        let nameEnd = nameEndOf(body)
        let name = runesToText(bodyRunes, 0, nameEnd)
        if (runeCount(name) == 0) {
            check.error = "标签名为空" // i18n-ignore: tech
            return check
        }
        elements += 1
        if (stack.size == 0) {
            roots += 1
            if (check.root.size == 0) {
                check.root = name
            }
        }
        if (!selfClosing) {
            stack.add(name)
        }
        pos = end + 1
    }
    if (stack.size > 0) {
        check.error = "标签 <" + stack[stack.size - 1] + "> 未闭合" // i18n-ignore: tech
        return check
    }
    if (roots != 1) {
        check.error = if (roots == 0) { "没有根元素" } else { "存在多个根元素" } // i18n-ignore: tech
        return check
    }
    check.ok = true
    check.elements = elements
    check.confidence = if (sawDeclaration) { 0.97 } else { 0.85 }
    return check
}

func nameEndOf(body: String): Int64 {
    let runes = body.toRuneArray()
    var i: Int64 = 0
    while (i < runes.size) {
        let ch = runes[i]
        if (ch == r' ' || ch == r'\t' || ch == r'\n' || ch == r'\r' || ch == r'/') {
            return i
        }
        i += 1
    }
    return runes.size
}
