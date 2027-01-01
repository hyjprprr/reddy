package reddy_engine.format

import std.collection.ArrayList
import std.collection.HashMap

/**
 * JSON5 支持与「注释保真」转换。
 *
 * 严格 JSON（RFC 8259）拒绝注释、单引号、无引号键与尾逗号，而真实业务里
 * 的配置文件基本都带注释。这里做两件事：
 *   1) 一个把 JSON5 归一成严格 JSON 的轻量编译器 `json5ToStrict`，供解析复用；
 *   2) 一组按「键 → 注释」映射搬运注释的工具，让 JSON⇄YAML 互转时注释不丢。
 *
 * 展示层不重排带注释的源，直接对原文按行高亮（`json5RichLines`），从结构上
 * 保证注释原样可见；只有跨格式转换才需要搬运注释。
 */

/**
 * 一条注释及其锚定的键。
 * trailing=true 表示行尾注释，否则是键前的整行注释；
 * occurrence 是同一锚点在源文档中第几次出现（从 0 起），
 * 同名键 / 重复标量值按出现次序一一配对，避免重复项错位。
 */
public class KeyComment {
    public let key: String
    public let text: String
    public let trailing: Bool
    public let occurrence: Int64

    public init(key: String, text: String, trailing: Bool, occurrence: Int64) {
        this.key = key
        this.text = text
        this.trailing = trailing
        this.occurrence = occurrence
    }
}

/** 源文本是否含有 JSON5 风格注释（`//` 行注释或块注释，字符串内不算）。 */
public func json5HasComments(text: String): Bool {
    let runes = text.toRuneArray()
    var i: Int64 = 0
    var quoteRune: Rune = r' '
    var inQuote = false
    while (i < runes.size) {
        let ch = runes[i]
        if (inQuote) {
            if (ch == r'\\' && quoteRune == r'"') {
                i += 2
                continue
            }
            if (ch == quoteRune) {
                inQuote = false
            }
            i += 1
            continue
        }
        if (ch == r'"' || ch == r'\'') {
            quoteRune = ch
            inQuote = true
            i += 1
            continue
        }
        if (ch == r'/') {
            if (i + 1 < runes.size && (runes[i + 1] == r'/' || runes[i + 1] == r'*')) {
                return true
            }
        }
        i += 1
    }
    return false
}

/** 源文本是否含有 YAML 注释（引号外的 `#`）。 */
public func yamlHasComments(text: String): Bool {
    for (line in text.split("\n")) {
        let runes = line.toRuneArray()
        var quoteRune: Rune = r' '
        var inQuote = false
        var i: Int64 = 0
        while (i < runes.size) {
            let ch = runes[i]
            if (inQuote) {
                if (ch == quoteRune) {
                    inQuote = false
                }
                i += 1
                continue
            }
            if (ch == r'"' || ch == r'\'') {
                quoteRune = ch
                inQuote = true
                i += 1
                continue
            }
            if (ch == r'#') {
                return true
            }
            i += 1
        }
    }
    return false
}

func skipTrivia(runes: Array<Rune>, from: Int64): Int64 {
    var i = from
    while (i < runes.size) {
        let ch = runes[i]
        if (ch == r' ' || ch == r'\t' || ch == r'\n' || ch == r'\r') {
            i += 1
            continue
        }
        if (ch == r'/' && i + 1 < runes.size && runes[i + 1] == r'/') {
            i += 2
            while (i < runes.size && runes[i] != r'\n') {
                i += 1
            }
            continue
        }
        if (ch == r'/' && i + 1 < runes.size && runes[i + 1] == r'*') {
            i += 2
            while (i + 1 < runes.size && !(runes[i] == r'*' && runes[i + 1] == r'/')) {
                i += 1
            }
            i += 2
            continue
        }
        break
    }
    return i
}

/** 读取一个字符串字面量，返回 [内容起始, 内容结束, 结束后的下标]。 */
func readJson5String(runes: Array<Rune>, start: Int64): (Int64, Int64, Int64) {
    let quoteRune = runes[start]
    var i = start + 1
    while (i < runes.size) {
        let ch = runes[i]
        if (quoteRune == r'"' && ch == r'\\') {
            i += 2
            continue
        }
        if (ch == quoteRune) {
            return (start + 1, i, i + 1)
        }
        i += 1
    }
    return (start + 1, runes.size, runes.size)
}

func appendJson5String(out: StringBuilder, runes: Array<Rune>, from: Int64, to: Int64): Unit {
    out.append("\"")
    var i = from
    while (i < to) {
        let ch = runes[i]
        if (ch == r'\\' && i + 1 < to) {
            out.append(runeText(ch))
            out.append(runeText(runes[i + 1]))
            i += 2
            continue
        }
        if (ch == r'"') {
            out.append("\\\"")
            i += 1
            continue
        }
        out.append(runeText(ch))
        i += 1
    }
    out.append("\"")
}

func isJson5TokenStop(ch: Rune): Bool {
    return ch == r' ' || ch == r'\t' || ch == r'\n' || ch == r'\r' || ch == r'{' ||
        ch == r'}' || ch == r'[' || ch == r']' || ch == r',' || ch == r':'
}

/** 把 JSON5 文本编译成严格 JSON 文本；失败抛出解析器可读原因由 parseJson 兜底。 */
public func json5ToStrict(text: String): String {
    let runes = text.toRuneArray()
    let out = StringBuilder()
    var i: Int64 = 0
    var brackets = ArrayList<Rune>()
    while (i < runes.size) {
        let ch = runes[i]
        if (ch == r' ' || ch == r'\t' || ch == r'\n' || ch == r'\r') {
            i += 1
            continue
        }
        if (ch == r'/' && i + 1 < runes.size && runes[i + 1] == r'/') {
            i += 2
            while (i < runes.size && runes[i] != r'\n') {
                i += 1
            }
            continue
        }
        if (ch == r'/' && i + 1 < runes.size && runes[i + 1] == r'*') {
            i += 2
            while (i + 1 < runes.size && !(runes[i] == r'*' && runes[i + 1] == r'/')) {
                i += 1
            }
            i += 2
            continue
        }
        if (ch == r'"' || ch == r'\'') {
            let (bodyStart, bodyEnd, after) = readJson5String(runes, i)
            appendJson5String(out, runes, bodyStart, bodyEnd)
            i = after
            continue
        }
        if (ch == r'{') {
            out.append("{")
            brackets.add(ch)
            i += 1
            continue
        }
        if (ch == r'[') {
            out.append("[")
            brackets.add(ch)
            i += 1
            continue
        }
        if (ch == r'}' || ch == r']') {
            if (brackets.size > 0) {
                brackets.remove(at: brackets.size - 1)
            }
            out.append(runeText(ch))
            i += 1
            continue
        }
        if (ch == r',') {
            let next = skipTrivia(runes, i + 1)
            if (next < runes.size && (runes[next] == r'}' || runes[next] == r']')) {
                i += 1
                continue
            }
            out.append(",")
            i += 1
            continue
        }
        if (ch == r':') {
            out.append(":")
            i += 1
            continue
        }
        // 标识符 / 数字 / 字面量：读到分隔符或注释起点为止。
        let tokenStart = i
        while (i < runes.size) {
            let c = runes[i]
            if (isJson5TokenStop(c)) {
                break
            }
            if (c == r'/' && i + 1 < runes.size && (runes[i + 1] == r'/' || runes[i + 1] == r'*')) {
                break
            }
            i += 1
        }
        let token = runesToText(runes, tokenStart, i)
        pushJson5BareToken(out, token)
    }
    return out.toString()
}

/**
 * JSON5 数字 → 严格 JSON 数字：允许 `+` 前缀、`.5`、`5.` 与指数。
 * 不能直接沿用 `isYamlNumber` 的原样输出——`+1024`、`.015` 对 JSON 都是非法，
 * 会让整段 JSON5 被误判为「无法按 JSON 展示」。
 */
func json5NumberToStrict(token: String): String {
    let runes = token.toRuneArray()
    if (runes.size == 0) {
        return ""
    }
    var i: Int64 = 0
    var negative = false
    if (runes[0] == r'+' || runes[0] == r'-') {
        negative = runes[0] == r'-'
        i = 1
    }
    let intStart = i
    var intDigits: Int64 = 0
    while (i < runes.size && runes[i] >= r'0' && runes[i] <= r'9') {
        intDigits += 1
        i += 1
    }
    var hasDot = false
    var fracStart = i
    var fracDigits: Int64 = 0
    if (i < runes.size && runes[i] == r'.') {
        hasDot = true
        i += 1
        fracStart = i
        while (i < runes.size && runes[i] >= r'0' && runes[i] <= r'9') {
            fracDigits += 1
            i += 1
        }
    }
    if (intDigits == 0 && fracDigits == 0) {
        return ""
    }
    var expText = ""
    if (i < runes.size && (runes[i] == r'e' || runes[i] == r'E')) {
        let expStart = i
        i += 1
        if (i < runes.size && (runes[i] == r'+' || runes[i] == r'-')) {
            i += 1
        }
        var expDigits: Int64 = 0
        while (i < runes.size && runes[i] >= r'0' && runes[i] <= r'9') {
            expDigits += 1
            i += 1
        }
        if (expDigits == 0) {
            return ""
        }
        expText = runesToText(runes, expStart, i)
    }
    if (i != runes.size) {
        return ""
    }
    let out = StringBuilder()
    if (negative) {
        out.append("-")
    }
    if (intDigits > 0) {
        out.append(runesToText(runes, intStart, intStart + intDigits))
    } else {
        out.append("0")
    }
    if (hasDot) {
        out.append(".")
        if (fracDigits > 0) {
            out.append(runesToText(runes, fracStart, fracStart + fracDigits))
        } else {
            out.append("0")
        }
    }
    out.append(expText)
    return out.toString()
}

func pushJson5BareToken(out: StringBuilder, token: String): Unit {
    if (runeCount(token) == 0) {
        return
    }
    if (token == "true" || token == "false" || token == "null") {
        out.append(token)
        return
    }
    if (token == "NaN" || token == "Infinity" || token == "+Infinity" || token == "-Infinity") {
        out.append("null")
        return
    }
    let number = json5NumberToStrict(token)
    if (number.size > 0) {
        out.append(number)
        return
    }
    out.append(jsonString(token))
}

/** JSON5 解析：先编译成严格 JSON 再复用统一解析器。 */
public func parseJson5(text: String): JsonParseResult {
    let strict = json5ToStrict(text)
    return parseJson(strict)
}

/** 单行 JSON5 着色：字符串 / 键 / 数字 / 字面量 / 括号标点 / 注释。 */
func json5LineSegments(line: String): Array<RichSegment> {
    let runes = line.toRuneArray()
    let out = ArrayList<RichSegment>()
    var i: Int64 = 0
    while (i < runes.size) {
        let ch = runes[i]
        if (ch == r'/' && i + 1 < runes.size && runes[i + 1] == r'/') {
            out.add(RichSegment(runesToText(runes, i, runes.size), R_COMMENT))
            return out.toArray()
        }
        if (ch == r'/' && i + 1 < runes.size && runes[i + 1] == r'*') {
            var end = i + 2
            while (end + 1 < runes.size && !(runes[end] == r'*' && runes[end + 1] == r'/')) {
                end += 1
            }
            end = if (end + 1 < runes.size) { end + 2 } else { runes.size }
            out.add(RichSegment(runesToText(runes, i, end), R_COMMENT))
            i = end
            continue
        }
        if (ch == r'"' || ch == r'\'') {
            let (_, _, after) = readJson5String(runes, i)
            var afterTrim = after
            while (afterTrim < runes.size && (runes[afterTrim] == r' ' || runes[afterTrim] == r'\t')) {
                afterTrim += 1
            }
            let role = if (afterTrim < runes.size && runes[afterTrim] == r':') { R_KEY } else { R_STRING }
            out.add(RichSegment(runesToText(runes, i, after), role))
            i = after
            continue
        }
        if (ch == r'{' || ch == r'}' || ch == r'[' || ch == r']') {
            out.add(RichSegment(runeText(ch), R_BRACE))
            i += 1
            continue
        }
        if (ch == r',' || ch == r':') {
            out.add(RichSegment(runeText(ch), R_PUNCT))
            i += 1
            continue
        }
        if ((ch >= r'0' && ch <= r'9') || ch == r'-') {
            let start = i
            i += 1
            while (i < runes.size) {
                let c = runes[i]
                if ((c >= r'0' && c <= r'9') || c == r'.' || c == r'e' || c == r'E' ||
                    c == r'+' || c == r'-') {
                    i += 1
                } else {
                    break
                }
            }
            out.add(RichSegment(runesToText(runes, start, i), R_NUMBER))
            continue
        }
        if (runesStartsWithAt(runes, i, "true".toRuneArray())) {
            out.add(RichSegment("true", R_BOOL))
            i += 4
            continue
        }
        if (runesStartsWithAt(runes, i, "false".toRuneArray())) {
            out.add(RichSegment("false", R_BOOL))
            i += 5
            continue
        }
        if (runesStartsWithAt(runes, i, "null".toRuneArray())) {
            out.add(RichSegment("null", R_NULL))
            i += 4
            continue
        }
        out.add(RichSegment(runeText(ch), R_TEXT))
        i += 1
    }
    return out.toArray()
}

/** 按行输出 JSON/JSON5 富文本行，注释保留为 R_COMMENT，不折叠、不重排。 */
public func json5RichLines(text: String, maxLines: Int64): Array<RichLine> {
    let raw = text.split("\n")
    let lines = ArrayList<RichLine>()
    let limit = if (raw.size < maxLines - 1) { raw.size } else { maxLines - 1 }
    var i: Int64 = 0
    while (i < limit) {
        let line = if (runeCount(raw[i]) > 4096) { runeSubstring(raw[i], 0, 4096) + "…" } else { raw[i] }
        if (runeCount(trimText(line)) == 0) {
            lines.add(RichLine(i + 1, 0, "$json5-" + i.toString(), Array<String>(), false, -1,
                [RichSegment(" ", R_TEXT)]))
        } else {
            lines.add(RichLine(i + 1, 0, "$json5-" + i.toString(), Array<String>(), false, -1,
                json5LineSegments(line)))
        }
        i += 1
    }
    if (raw.size > limit) {
        return numberLines(lines, maxLines)
    }
    return lines.toArray()
}

// ---- 注释搬运：JSON ⇄ YAML -----------------------------------------------

/** 从一行里找 JSON 注释起点（引号外的 `//` 或块注释起点）。 */
func findJsonCommentStart(runes: Array<Rune>): Int64 {
    var quoteRune: Rune = r' '
    var inQuote = false
    var i: Int64 = 0
    while (i < runes.size) {
        let ch = runes[i]
        if (inQuote) {
            if (ch == r'\\' && quoteRune == r'"') {
                i += 2
                continue
            }
            if (ch == quoteRune) {
                inQuote = false
            }
            i += 1
            continue
        }
        if (ch == r'"' || ch == r'\'') {
            quoteRune = ch
            inQuote = true
            i += 1
            continue
        }
        if (ch == r'/' && i + 1 < runes.size && (runes[i + 1] == r'/' || runes[i + 1] == r'*')) {
            return i
        }
        i += 1
    }
    return -1
}

/** 从一行里找 YAML 注释起点（引号外、前面有空白的 `#`）。 */
func findYamlCommentStart(runes: Array<Rune>): Int64 {
    var quoteRune: Rune = r' '
    var inQuote = false
    var i: Int64 = 0
    while (i < runes.size) {
        let ch = runes[i]
        if (inQuote) {
            if (ch == quoteRune) {
                inQuote = false
            }
            i += 1
            continue
        }
        if (ch == r'"' || ch == r'\'') {
            quoteRune = ch
            inQuote = true
            i += 1
            continue
        }
        if (ch == r'#' && i > 0 && (runes[i - 1] == r' ' || runes[i - 1] == r'\t')) {
            return i
        }
        i += 1
    }
    return -1
}

/** 从一行（已剔除注释）里取键名；取不到返回空串。 */
func keyOfLine(line: String, isYaml: Bool): String {
    let trimmed = trimText(line)
    if (runeCount(trimmed) == 0) {
        return ""
    }
    var body = trimmed
    if (isYaml) {
        if (body.startsWith("- ")) {
            let inner = trimText(runeSubstring(body, 2, runeCount(body)))
            let innerColon = yamlKeyColon(inner)
            if (innerColon > 0) {
                return trimYamlQuotes(trimText(runeSubstring(inner, 0, innerColon)))
            }
            // 纯标量列表项没有键，用元素值当锚点，行尾注释才能跟着走。
            return trimYamlQuotes(inner)
        }
        let colon = yamlKeyColon(body)
        if (colon <= 0) {
            return ""
        }
        return trimYamlQuotes(trimText(runeSubstring(body, 0, colon)))
    }
    let runes = body.toRuneArray()
    if (runes.size == 0 || runes[0] == r'{' || runes[0] == r'[' || runes[0] == r'}' || runes[0] == r']') {
        return ""
    }
    let colon = yamlKeyColon(body)
    if (colon <= 0) {
        // 标量数组项没有键（`"a",` / `42,` / `true,`），去掉尾逗号后用值本身当锚点，
        // 这样数组元素上的整行/行尾注释才能跟着元素走。
        var end = runes.size
        while (end > 0 && runes[end - 1] == r',') {
            end -= 1
        }
        let scalar = trimText(runesToText(runes, 0, end))
        if (runeCount(scalar) == 0) {
            return ""
        }
        return trimYamlQuotes(scalar)
    }
    let keyPart = trimText(runeSubstring(body, 0, colon))
    return trimYamlQuotes(keyPart)
}

func indentOf(line: String): String {
    let runes = line.toRuneArray()
    var end: Int64 = 0
    while (end < runes.size && (runes[end] == r' ' || runes[end] == r'\t')) {
        end += 1
    }
    return runesToText(runes, 0, end)
}

/** 收集「键 → 注释」映射。整行注释锚定到其后的第一个键，行尾注释锚定本行键。 */
public func collectKeyComments(text: String, isYaml: Bool): ArrayList<KeyComment> {
    let out = ArrayList<KeyComment>()
    let pending = ArrayList<String>()
    let seen = HashMap<String, Int64>()
    var inBlock = false
    for (line in text.split("\n")) {
        let trimmed = trimText(line)
        if (runeCount(trimmed) == 0) {
            continue
        }
        if (inBlock) {
            pending.add(trimmed)
            if (containsAscii(trimmed, "*/")) {
                inBlock = false
            }
            continue
        }
        let isCommentLine = if (isYaml) {
            trimmed.startsWith("#")
        } else {
            trimmed.startsWith("//") || trimmed.startsWith("/*")
        }
        if (isCommentLine) {
            pending.add(trimmed)
            if (!isYaml && trimmed.startsWith("/*") && !containsAscii(trimmed, "*/")) {
                inBlock = true
            }
            continue
        }
        let runes = line.toRuneArray()
        let commentAt = if (isYaml) { findYamlCommentStart(runes) } else { findJsonCommentStart(runes) }
        let cleanLine = if (commentAt >= 0) { runesToText(runes, 0, commentAt) } else { line }
        let trailing = if (commentAt >= 0) { trimText(runesToText(runes, commentAt, runes.size)) } else { "" }
        let key = keyOfLine(cleanLine, isYaml)
        if (key.size > 0) {
            let occurrence = nextOccurrence(seen, key)
            if (pending.size > 0) {
                out.add(KeyComment(key, joinStrings(pending.toArray(), "\n"), false, occurrence))
                pending.clear()
            }
            if (trailing.size > 0) {
                out.add(KeyComment(key, trailing, true, occurrence))
            }
        }
    }
    if (pending.size > 0) {
        out.add(KeyComment("", joinStrings(pending.toArray(), "\n"), false, -1))
    }
    return out
}

/** 取出某锚点当前的出现序号并将其计数加一。 */
func nextOccurrence(seen: HashMap<String, Int64>, key: String): Int64 {
    let next = match (seen.get(key)) {
        case Some(value) => value
        case None => 0
    }
    seen[key] = next + 1
    return next
}

func commentLineFor(targetIsYaml: Bool, raw: String): String {
    let text = trimText(raw)
    if (runeCount(text) == 0) {
        return ""
    }
    if (targetIsYaml) {
        if (text.startsWith("//")) {
            return "#" + runeSubstring(text, 2, runeCount(text))
        }
        if (text.startsWith("/*")) {
            var inner = runeSubstring(text, 2, runeCount(text))
            if (textEndsWith(inner, "*/")) {
                inner = runeSubstring(inner, 0, runeCount(inner) - 2)
            }
            return "# " + trimText(inner)
        }
        if (text.startsWith("#")) {
            return text
        }
        return "# " + text
    }
    if (text.startsWith("#")) {
        return "//" + runeSubstring(text, 1, runeCount(text))
    }
    if (text.startsWith("//") || text.startsWith("/*")) {
        return text
    }
    return "// " + text
}

func appendCommentBlock(out: ArrayList<String>, comment: String, targetIsYaml: Bool,
    indent: String): Unit {
    // 多行块注释按块整体还原，避免逐行当行注释拼出残块（首行只剩 /*、末行剩 // 加结尾标记）。
    if (isBlockComment(comment)) {
        let inner = blockInnerLines(comment)
        if (targetIsYaml) {
            for (raw in inner) {
                let t = trimText(raw)
                if (runeCount(t) == 0) {
                    out.add(indent + "#")
                } else {
                    out.add(indent + "# " + t)
                }
            }
        } else {
            out.add(indent + "/*")
            for (raw in inner) {
                let t = trimText(raw)
                if (runeCount(t) == 0) {
                    out.add(indent + " *")
                } else if (t.startsWith("*")) {
                    out.add(indent + " " + t)
                } else {
                    out.add(indent + " * " + t)
                }
            }
            out.add(indent + " */")
        }
        return
    }
    for (rawLine in comment.split("\n")) {
        let converted = commentLineFor(targetIsYaml, rawLine)
        if (runeCount(converted) > 0) {
            out.add(indent + converted)
        }
    }
}

// 是否为完整块注释：首个非空行以 //* 起、整体以结尾标记收（此处用行注释避免自闭合）。
func isBlockComment(comment: String): Bool {
    let text = trimText(comment)
    return text.startsWith("/*") && textEndsWith(text, "*/")
}

// 去掉首尾块注释标记后按行拆分并 trim（保留中间空行用于排版）。
func blockInnerLines(comment: String): ArrayList<String> {
    let text = trimText(comment)
    var inner = runeSubstring(text, 2, runeCount(text))
    if (textEndsWith(inner, "*/")) {
        inner = runeSubstring(inner, 0, runeCount(inner) - 2)
    }
    let out = ArrayList<String>()
    for (line in inner.split("\n")) {
        out.add(trimText(line))
    }
    return out
}

/**
 * 把注释注入到目标格式文本里：整行注释放在同名键所在行之前，行尾注释拼到该行末尾。
 * 同名键按出现顺序一一对应；注释锚定不到任何键时统一放到文档开头。
 */
public func injectKeyComments(targetText: String, targetIsYaml: Bool,
    comments: ArrayList<KeyComment>): String {
    if (comments.size == 0) {
        return targetText
    }
    let out = ArrayList<String>()
    let used = ArrayList<Bool>()
    var i: Int64 = 0
    while (i < comments.size) {
        used.add(false)
        i += 1
    }
    var r: Int64 = 0
    while (r < comments.size) {
        let c = comments[r]
        if (c.key.size == 0 && !c.trailing) {
            appendCommentBlock(out, c.text, targetIsYaml, "")
            used[r] = true
        }
        r += 1
    }
    let seen = HashMap<String, Int64>()
    for (line in targetText.split("\n")) {
        let key = keyOfLine(line, targetIsYaml)
        if (key.size > 0) {
            let occurrence = nextOccurrence(seen, key)
            let indent = indentOf(line)
            // 同一锚点按出现次序一一配对：首个未使用的同序号注释才落在此行，
            // 重复键/重复标量值不会把第二条注释也堆到第一行上。
            var k: Int64 = 0
            while (k < comments.size) {
                let c = comments[k]
                if (!used[k] && !c.trailing && c.key == key && c.occurrence == occurrence) {
                    appendCommentBlock(out, c.text, targetIsYaml, indent)
                    used[k] = true
                    break
                }
                k += 1
            }
            var result = line
            var t: Int64 = 0
            while (t < comments.size) {
                let c = comments[t]
                if (!used[t] && c.trailing && c.key == key && c.occurrence == occurrence) {
                    result = result + " " + commentLineFor(targetIsYaml, c.text)
                    used[t] = true
                    break
                }
                t += 1
            }
            out.add(result)
        } else {
            out.add(line)
        }
    }
    return joinStrings(out.toArray(), "\n")
}

/** JSON5 文本 → YAML 文本，保留注释。 */
public func json5TextToYamlPreserving(text: String): String {
    let parsed = parseJson5(text)
    if (!parsed.ok || (parsed.top != J_OBJECT && parsed.top != J_ARRAY)) {
        return ""
    }
    let yaml = jsonNodeToYaml(parsed.node)
    if (runeCount(yaml) == 0) {
        return ""
    }
    if (!json5HasComments(text)) {
        return yaml
    }
    return injectKeyComments(yaml, true, collectKeyComments(text, false))
}

/** YAML 文本 → JSON 文本，保留注释（注释转成 `//`）。 */
public func yamlTextToJsonPreserving(yaml: String): String {
    let asJson = yamlTextToJson(yaml)
    if (runeCount(asJson) == 0) {
        return ""
    }
    if (!yamlHasComments(yaml)) {
        return asJson
    }
    return injectKeyComments(asJson, false, collectKeyComments(yaml, true))
}
