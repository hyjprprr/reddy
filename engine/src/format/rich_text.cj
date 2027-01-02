package reddy_engine.format

import std.collection.ArrayList
import reddy_engine.i18n.tf
import reddy_engine.i18n.tr

/**
 * 富文本行模型：给值查看浮层提供带行号、语义高亮与折叠信息的行。
 *
 * 这里只做纯函数，不碰 UI 状态，也不发命令。JSON 行由现有的严格解析树生成，
 * 十六进制 / ASCII / 二进制 / Unicode 行直接读当前层的字节。之所以不把整段文本
 * 丢给一个 Web 组件去高亮：值可能来自不受信任的 Redis 键，HTML 注入和额外
 * 运行时都划不来；分段 + Span 渲染既安全又能跟上 ArkUI 的深浅色。
 */

public const R_KEY: String = "key"
public const R_STRING: String = "string"
public const R_NUMBER: String = "number"
public const R_BOOL: String = "bool"
public const R_NULL: String = "null"
public const R_PUNCT: String = "punct"
public const R_INDEX: String = "index"
public const R_COMMENT: String = "comment"
public const R_BRACE: String = "brace"
public const R_TEXT: String = "text"

func seg(text: String, role: String): RichSegment {
    return RichSegment(text, role)
}

func indentSegment(depth: Int64): RichSegment {
    let sb = StringBuilder()
    var i: Int64 = 0
    while (i < depth * 2) {
        sb.append(" ")
        i += 1
    }
    return seg(sb.toString(), R_PUNCT)
}

func hexByteText(value: UInt8): String {
    return codecHex([value])
}

func numberLines(lines: ArrayList<RichLine>, maxLines: Int64): Array<RichLine> {
    let kept = ArrayList<RichLine>()
    let limit = if (maxLines - 1 < 0) { 0 } else { maxLines - 1 }
    var i: Int64 = 0
    while (i < limit && i < lines.size) {
        kept.add(lines[i])
        i += 1
    }
    kept.add(RichLine(kept.size + 1, 0, "$more", Array<String>(), false, -1,
        [seg(tf("fmt.rich.maxLines", [maxLines.toString()]), R_COMMENT)]))
    return kept.toArray()
}

func scalarSegments(node: JsonNode): Array<RichSegment> {
    if (node.kind == J_STRING) {
        return [seg("\"" + joinStrings(node.text.split("\n"), "\\n") + "\"", R_STRING)]
    }
    if (node.kind == J_NUMBER) {
        return [seg(node.text, R_NUMBER)]
    }
    if (node.kind == J_BOOLEAN) {
        return [seg(node.text, R_BOOL)]
    }
    return [seg("null", R_NULL)]
}

class JsonLineEmitter {
    let lines = ArrayList<RichLine>()
    let maxLines: Int64
    var rootClosed: Bool = false

    init(maxLines: Int64) {
        this.maxLines = maxLines
    }

    func append(path: String, parents: Array<String>, depth: Int64, collapsible: Bool,
        foldedCount: Int64, segments: Array<RichSegment>): Unit {
        if (this.lines.size >= this.maxLines - 1) {
            return
        }
        this.lines.add(RichLine(this.lines.size + 1, depth, path, parents, collapsible, foldedCount,
            segments))
    }

    /**
     * 容器本身各占一行（`{` / `}`，`[` / `]`），折叠点落在开始行；所有子节点仍然
     * 全部生成，UI 用 `parents` 过滤，这样折叠/展开不用重新解析 JSON。
     */
    func emit(node: JsonNode, path: String, parents: Array<String>, depth: Int64,
        label: String, isIndex: Bool, comma: String): Unit {
        if (this.lines.size >= this.maxLines - 1) {
            return
        }
        let container = node.kind == J_OBJECT || node.kind == J_ARRAY
        let prefix = ArrayList<RichSegment>()
        prefix.add(indentSegment(depth))
        if (runeCount(label) > 0 && !isIndex) {
            prefix.add(seg("\"" + label + "\"", R_KEY))
            prefix.add(seg(": ", R_PUNCT))
        }
        if (!container) {
            let parts = ArrayList<RichSegment>()
            for (item in prefix.toArray()) {
                parts.add(item)
            }
            for (item in scalarSegments(node)) {
                parts.add(item)
            }
            parts.add(seg(comma, R_PUNCT))
            let before = this.lines.size
            this.append(path, parents, depth, false, -1, parts.toArray())
            if (path == "$" && this.lines.size > before) {
                this.rootClosed = true
            }
            return
        }

        let open = if (node.kind == J_OBJECT) { "{" } else { "[" }
        let close = if (node.kind == J_OBJECT) { "}" } else { "]" }
        let count = node.size()
        if (count == 0) {
            let parts = ArrayList<RichSegment>()
            for (item in prefix.toArray()) {
                parts.add(item)
            }
            parts.add(seg(open, R_BRACE))
            parts.add(seg(close + comma, R_BRACE))
            let before = this.lines.size
            this.append(path, parents, depth, false, -1, parts.toArray())
            if (path == "$" && this.lines.size > before) {
                this.rootClosed = true
            }
            return
        }

        let head = ArrayList<RichSegment>()
        for (item in prefix.toArray()) {
            head.add(item)
        }
        head.add(seg(open, R_BRACE))
        this.append(path, parents, depth, true, count, head.toArray())

        let childParents = ArrayList<String>()
        for (item in parents) {
            childParents.add(item)
        }
        childParents.add(path)
        var i: Int64 = 0
        while (i < count) {
            let child = node.children[i]
            let childIsObject = node.kind == J_OBJECT
            let childLabel = if (childIsObject) { node.keys[i] } else { "[" + i.toString() + "]" }
            let childPath = path + "/" + (if (childIsObject) { childLabel } else { i.toString() })
            this.emit(child, childPath, childParents.toArray(), depth + 1, childLabel,
                !childIsObject, if (i == count - 1) { "" } else { "," })
            i += 1
        }
        let before = this.lines.size
        this.append(path, parents, depth, false, -1,
            [indentSegment(depth), seg(close + comma, R_BRACE)])
        if (path == "$" && this.lines.size > before) {
            this.rootClosed = true
        }
    }
}

public func jsonRichLines(root: JsonNode, maxLines: Int64): Array<RichLine> {
    let emitter = JsonLineEmitter(maxLines)
    emitter.emit(root, "$", Array<String>(), 0, "", false, "")
    return if (emitter.rootClosed) { emitter.lines.toArray() } else { numberLines(emitter.lines, maxLines) }
}

/** 普通文本按行编号，超长行截断，避免一行把浮层横向撑爆。 */
public func textRichLines(text: String, maxLines: Int64): Array<RichLine> {
    let raw = text.split("\n")
    let lines = ArrayList<RichLine>()
    let limit = if (raw.size < maxLines - 1) { raw.size } else { maxLines - 1 }
    var i: Int64 = 0
    while (i < limit) {
        let source = if (runeCount(raw[i]) > 4096) { runeSubstring(raw[i], 0, 4096) + "…" } else { raw[i] }
        lines.add(RichLine(i + 1, 0, "$text-" + i.toString(), Array<String>(), false, -1,
            [seg(source, R_TEXT)]))
        i += 1
    }
    if (raw.size > limit) {
        return numberLines(lines, maxLines)
    }
    return lines.toArray()
}

/** Hex 视图：每行 16 字节大写十六进制，行号由 UI 的行号槽提供，不重复显示偏移。 */
public func hexRichLines(bytes: Array<UInt8>, maxLines: Int64): Array<RichLine> {
    let lines = ArrayList<RichLine>()
    let limit = if (bytes.size < (maxLines - 1) * 16) { bytes.size } else { (maxLines - 1) * 16 }
    var offset: Int64 = 0
    while (offset < limit) {
        let count = if (16 < limit - offset) { 16 } else { limit - offset }
        let parts = ArrayList<RichSegment>()
        var i: Int64 = 0
        while (i < count) {
            parts.add(seg(hexByteText(bytes[offset + i]), R_NUMBER))
            parts.add(seg(" ", R_PUNCT))
            i += 1
        }
        lines.add(RichLine(lines.size + 1, 0, "$hex-" + offset.toString(), Array<String>(), false,
            -1, parts.toArray()))
        offset += 16
    }
    if (offset < bytes.size) {
        return numberLines(lines, maxLines)
    }
    return lines.toArray()
}

/**
 * ASCII 视图：按官方 buffer 的 ascii 解码逐字节呈现字符流。
 * 与 Hex 视图的差别在于这里只显示字符——可打印字符原样，控制字符写
 * `\\xNN` 转义（保留字节边界，不把高位字节硬拼成 UTF-8 汉字）。
 * 每行 16 字符，行号由 UI 提供；视图之间按行号对照同一位置。
 */
public func asciiRichLines(bytes: Array<UInt8>, maxLines: Int64): Array<RichLine> {
    let lines = ArrayList<RichLine>()
    let text = codecAscii(bytes)
    let textRunes = text.toRuneArray()
    let limit = if (textRunes.size < (maxLines - 1) * 16) { textRunes.size } else { (maxLines - 1) * 16 }
    var offset: Int64 = 0
    while (offset < limit) {
        let count = if (16 < limit - offset) { 16 } else { limit - offset }
        let parts = ArrayList<RichSegment>()
        var i: Int64 = 0
        while (i < count) {
            let value = Int64(bytes[offset + i])
            let printable = value >= 0x20 && value < 0x7F
            if (printable) {
                parts.add(seg(runeText(textRunes[offset + i]) + " ", R_STRING))
            } else {
                parts.add(seg("\\x" + hexByteText(bytes[offset + i]) + " ", R_COMMENT))
            }
            i += 1
        }
        lines.add(RichLine(lines.size + 1, 0, "$asc-" + offset.toString(), Array<String>(), false,
            -1, parts.toArray()))
        offset += 16
    }
    if (offset < textRunes.size) {
        return numberLines(lines, maxLines)
    }
    return lines.toArray()
}

/** 二进制视图：每字节 8 位，按 8 字节断行。 */
public func binaryRichLines(bytes: Array<UInt8>, maxLines: Int64): Array<RichLine> {
    let lines = ArrayList<RichLine>()
    let limit = if (bytes.size < (maxLines - 1) * 8) { bytes.size } else { (maxLines - 1) * 8 }
    var offset: Int64 = 0
    while (offset < limit) {
        let count = if (8 < limit - offset) { 8 } else { limit - offset }
        let parts = ArrayList<RichSegment>()
        var i: Int64 = 0
        while (i < count) {
            let value = Int64(bytes[offset + i])
            var bits = ""
            var bit: Int64 = 7
            while (bit >= 0) {
                bits = bits + (((value >> bit) & 1)).toString()
                bit -= 1
            }
            parts.add(seg(bits + " ", R_NUMBER))
            i += 1
        }
        lines.add(RichLine(lines.size + 1, 0, "$bin-" + offset.toString(), Array<String>(), false,
            -1, parts.toArray()))
        offset += 8
    }
    if (offset < bytes.size) {
        return numberLines(lines, maxLines)
    }
    return lines.toArray()
}

/**
 * Unicode 视图：把文本按 Unicode 码位列出 `U+XXXX 字符`。
 * 每行放 4 个码位，避免纯 ASCII 内容一行一个撑出几百行。
 */
public func unicodeRichLines(text: String, maxLines: Int64): Array<RichLine> {
    let lines = ArrayList<RichLine>()
    let runes = text.toRuneArray()
    let perLine: Int64 = 4
    var index: Int64 = 0
    var code: Int64 = 0
    while (index < runes.size && lines.size < maxLines - 1) {
        let parts = ArrayList<RichSegment>()
        var slot: Int64 = 0
        while (slot < perLine && index < runes.size) {
            let point = Int64(UInt32(runes[index]))
            var escaped = hexUpper(point)
            while (runeCount(escaped) < 4) {
                escaped = "0" + escaped
            }
            let glyph = if (point < 0x20 || (point >= 0x7F && point <= 0x9F)) {
                "␣"
            } else {
                runeText(runes[index])
            }
            parts.add(seg("U+" + escaped, R_NUMBER))
            parts.add(seg(" " + glyph + "  ", R_STRING))
            index += 1
            code += 1
            slot += 1
        }
        lines.add(RichLine(lines.size + 1, 0, "$u-" + code.toString(), Array<String>(), false, -1,
            parts.toArray()))
    }
    if (index < runes.size) {
        return numberLines(lines, maxLines)
    }
    return lines.toArray()
}

func asciiEqualsIgnoreCase(text: String, keyword: String): Bool {
    let runes = text.toRuneArray()
    let keyRunes = keyword.toRuneArray()
    if (runes.size != keyRunes.size) {
        return false
    }
    var i: Int64 = 0
    while (i < runes.size) {
        var a = runes[i]
        var b = keyRunes[i]
        if (a >= r'A' && a <= r'Z') {
            a = Rune(UInt32(UInt32(a) + 32))
        }
        if (b >= r'A' && b <= r'Z') {
            b = Rune(UInt32(UInt32(b) + 32))
        }
        if (a != b) {
            return false
        }
        i += 1
    }
    return true
}

func isYamlNumber(text: String): Bool {
    let runes = text.toRuneArray()
    if (runes.size == 0) {
        return false
    }
    var i: Int64 = 0
    if (runes[i] == r'-') {
        i += 1
    }
    var digits = 0
    var dots = 0
    while (i < runes.size) {
        let ch = runes[i]
        if (ch >= r'0' && ch <= r'9') {
            digits += 1
            i += 1
            continue
        }
        if (ch == r'.' && dots == 0) {
            dots += 1
            i += 1
            continue
        }
        break
    }
    if (digits == 0) {
        return false
    }
    if (i == runes.size) {
        return true
    }
    if (runes[i] == r'e' || runes[i] == r'E') {
        i += 1
        if (i < runes.size && (runes[i] == r'+' || runes[i] == r'-')) {
            i += 1
        }
        var expDigits = 0
        while (i < runes.size) {
            if (runes[i] < r'0' || runes[i] > r'9') {
                return false
            }
            expDigits += 1
            i += 1
        }
        return expDigits > 0
    }
    return false
}

/**
 * YAML 标量按值类型分角色：数字、布尔、null 与字符串必须一眼可分。
 * YAML 1.2 里 true/false 大小写不敏感、`~` 也是 null；这里只认最常见的
 * 几种写法，拿不准的一律按字符串处理，宁可少上色也不要把字段名染色。
 */
public func yamlScalarRole(value: String): String {
    let v = trimText(value)
    if (runeCount(v) == 0) {
        return R_TEXT
    }
    if (asciiEqualsIgnoreCase(v, "null") || v == "~") {
        return R_NULL
    }
    if (asciiEqualsIgnoreCase(v, "true") || asciiEqualsIgnoreCase(v, "false")) {
        return R_BOOL
    }
    if (isYamlNumber(v)) {
        return R_NUMBER
    }
    return R_STRING
}

func pushYamlPair(text: String, parts: ArrayList<RichSegment>): Unit {
    let runes = text.toRuneArray()
    let colon = runeIndexOf(runes, r':', 0)
    if (colon > 0) {
        parts.add(seg(runesToText(runes, 0, colon + 1), R_KEY))
        pushYamlValue(runesToText(runes, colon + 1, runes.size), parts)
    } else {
        pushYamlValue(text, parts)
    }
}

/** 流式集合里的标量片段：`{a: 1}` / `[1, 2]` 也要逐项着色，别整段糊成字符串色。 */
func flowScalarSegments(value: String): Array<RichSegment> {
    let parts = ArrayList<RichSegment>()
    let runes = value.toRuneArray()
    var start: Int64 = 0
    var i: Int64 = 0
    while (i < runes.size) {
        let ch = runes[i]
        if (ch != r',' && ch != r'{' && ch != r'}' && ch != r'[' && ch != r']') {
            i += 1
            continue
        }
        if (i > start) {
            pushYamlPair(runesToText(runes, start, i), parts)
        }
        parts.add(seg(runeText(ch), R_PUNCT))
        start = i + 1
        i += 1
    }
    if (start < runes.size) {
        pushYamlPair(runesToText(runes, start, runes.size), parts)
    }
    return parts.toArray()
}

/**
 * 把值部分的原始前导空白拼回第一个着色片段。
 * `key: value` 的冒号后必须保留那个空格，否则会破坏 YAML 语法。
 */
func pushYamlValue(value: String, parts: ArrayList<RichSegment>): Unit {
    let runes = value.toRuneArray()
    var leadEnd: Int64 = 0
    while (leadEnd < runes.size && (runes[leadEnd] == r' ' || runes[leadEnd] == r'\t')) {
        leadEnd += 1
    }
    let lead = runesToText(runes, 0, leadEnd)
    let before = parts.size
    pushYamlValueParts(value, parts)
    if (runeCount(lead) > 0 && parts.size > before) {
        let first = parts[before]
        parts[before] = seg(lead + first.text, first.role)
    }
}

func pushYamlValueParts(value: String, parts: ArrayList<RichSegment>): Unit {
    let trimmed = trimText(value)
    if (runeCount(trimmed) == 0) {
        return
    }
    let runes = trimmed.toRuneArray()
    var quoteCh: Rune = EOF_RUNE
    var commentAt: Int64 = -1
    var i: Int64 = 0
    while (i < runes.size) {
        let ch = runes[i]
        if (quoteCh != EOF_RUNE) {
            if (ch == quoteCh) {
                quoteCh = EOF_RUNE
            }
            i += 1
            continue
        }
        if (ch == r'"' || ch == r'\'') {
            quoteCh = ch
        } else if (ch == r'#' && i > 0 && runes[i - 1] == r' ') {
            commentAt = i
            break
        }
        i += 1
    }
    let bodyRunes = if (commentAt > 0) { runesToText(runes, 0, commentAt) } else { trimmed }
    let body = trimText(bodyRunes)
    let comment = if (commentAt > 0) { runesToText(runes, commentAt, runes.size) } else { "" }
    if (runeCount(body) > 0) {
        if (body == "|" || body == ">" || body == "|-" || body == ">-" || body == "|+" || body == ">+") {
            parts.add(seg(body, R_PUNCT))
        } else if (textStartsWith(body, "{") && textEndsWith(body, "}")) {
            parts.add(seg("{", R_BRACE))
            for (item in flowScalarSegments(runeSubstring(body, 1, runeCount(body) - 1))) {
                parts.add(item)
            }
            parts.add(seg("}", R_BRACE))
        } else if (textStartsWith(body, "[") && textEndsWith(body, "]")) {
            parts.add(seg("[", R_BRACE))
            for (item in flowScalarSegments(runeSubstring(body, 1, runeCount(body) - 1))) {
                parts.add(item)
            }
            parts.add(seg("]", R_BRACE))
        } else {
            parts.add(seg(body, yamlScalarRole(body)))
        }
    }
    if (runeCount(comment) > 0) {
        parts.add(seg(" " + comment, R_COMMENT))
    }
}

/** trimmed 是否以 prefix 开头。 */
func textStartsWith(text: String, prefix: String): Bool {
    return runesStartsWithAt(text.toRuneArray(), 0, prefix.toRuneArray())
}

func textEndsWith(text: String, suffix: String): Bool {
    let runes = text.toRuneArray()
    let suffixRunes = suffix.toRuneArray()
    if (suffixRunes.size > runes.size) {
        return false
    }
    return runesStartsWithAt(runes, runes.size - suffixRunes.size, suffixRunes)
}

/**
 * YAML 文本按语法上色：键、列表项、标量、注释、文档标记分开。
 * 缩进空格必须和第一个可见 token 拼进同一个 Span，避免 ArkUI 对纯空格 Span 的排版问题。
 */
public func yamlRichLines(yaml: String, maxLines: Int64): Array<RichLine> {
    let raw = yaml.split("\n")
    let lines = ArrayList<RichLine>()
    let limit = if (raw.size < maxLines - 1) { raw.size } else { maxLines - 1 }
    var i: Int64 = 0
    while (i < limit) {
        let line = if (runeCount(raw[i]) > 4096) { runeSubstring(raw[i], 0, 4096) + "…" } else { raw[i] }
        let runes = line.toRuneArray()
        var leadEnd: Int64 = 0
        while (leadEnd < runes.size && (runes[leadEnd] == r' ' || runes[leadEnd] == r'\t')) {
            leadEnd += 1
        }
        let indent = runesToText(runes, 0, leadEnd)
        let trimmed = runesToText(runes, leadEnd, runes.size)
        let parts = ArrayList<RichSegment>()
        if (runeCount(trimText(line)) == 0) {
            lines.add(RichLine(i + 1, 0, "$yaml-" + i.toString(), Array<String>(), false, -1,
                [seg(" ", R_TEXT)]))
            i += 1
            continue
        }
        if (textStartsWith(trimmed, "---") || textStartsWith(trimmed, "...")) {
            parts.add(seg(line, R_PUNCT))
        } else if (textStartsWith(trimmed, "#")) {
            parts.add(seg(line, R_COMMENT))
        } else if (textStartsWith(trimmed, "- ")) {
            parts.add(seg(indent + "-", R_INDEX))
            let item = runeSubstring(trimmed, 2, runeCount(trimmed))
            let itemRunes = item.toRuneArray()
            let colon = runeIndexOf(itemRunes, r':', 0)
            if (colon > 0) {
                parts.add(seg(" " + runesToText(itemRunes, 0, colon + 1), R_KEY))
                pushYamlValue(runesToText(itemRunes, colon + 1, itemRunes.size), parts)
            } else {
                pushYamlValue(" " + item, parts)
            }
        } else {
            let trimmedRunes = trimmed.toRuneArray()
            let colon = runeIndexOf(trimmedRunes, r':', 0)
            if (colon > 0) {
                parts.add(seg(indent + runesToText(trimmedRunes, 0, colon + 1), R_KEY))
                pushYamlValue(runesToText(trimmedRunes, colon + 1, trimmedRunes.size), parts)
            } else {
                parts.add(seg(line, R_TEXT))
            }
        }
        lines.add(RichLine(i + 1, 0, "$yaml-" + i.toString(), Array<String>(), false, -1,
            parts.toArray()))
        i += 1
    }
    if (raw.size > limit) {
        return numberLines(lines, maxLines)
    }
    return lines.toArray()
}
