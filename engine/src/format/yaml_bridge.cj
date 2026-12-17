package reddy_engine.format

import std.collection.ArrayList

/**
 * JSON ⇄ YAML 转换桥（引擎内实现的最小 YAML 1.2 子集）。
 *
 * ArkTS 侧原先依赖 ohpm 的 `yaml` 包；迁移后引擎不引入第三方依赖，
 * 只覆盖「配置中心/消息载荷」里实际会出现的写法：块映射、块序列、
 * 流式映射/序列、引号标量、块标量标记与行尾注释。
 * 两个方向都以严格解析树 JsonNode 或 JSON 文本为中介，
 * 不执行任何 YAML 标签，也没有任意对象反序列化风险。
 */

/** 以两空格缩进输出 JSON，与 ArkTS 侧 JSON.stringify(value, null, 2) 保持一致。 */
public func jsonNodePretty(root: JsonNode): String {
    return prettyJson(root, 0, "")
}

func prettyJson(node: JsonNode, depth: Int64, prefix: String): String {
    if (node.kind == J_OBJECT) {
        if (node.size() == 0) {
            return prefix + "{}"
        }
        let parts = ArrayList<String>()
        var i: Int64 = 0
        while (i < node.size()) {
            parts.add(prettyJson(node.children[i], depth + 1,
                yamlIndent(depth + 1) + jsonString(node.keys[i]) + ": "))
            i += 1
        }
        return prefix + "{\n" + joinStrings(parts.toArray(), ",\n") + "\n" + yamlIndent(depth) + "}"
    }
    if (node.kind == J_ARRAY) {
        if (node.size() == 0) {
            return prefix + "[]"
        }
        let parts = ArrayList<String>()
        for (child in node.children) {
            parts.add(prettyJson(child, depth + 1, yamlIndent(depth + 1)))
        }
        return prefix + "[\n" + joinStrings(parts.toArray(), ",\n") + "\n" + yamlIndent(depth) + "]"
    }
    return prefix + prettyScalar(node)
}

func prettyScalar(node: JsonNode): String {
    if (node.kind == J_STRING) {
        return jsonString(node.text)
    }
    if (node.kind == J_NULL) {
        return "null"
    }
    return node.text
}
/** 生成 YAML 文本；失败时返回空串，让调用方显示可读提示。 */
public func jsonNodeToYaml(root: JsonNode): String {
    let out = ArrayList<String>()
    emitYaml(root, 0, out)
    return joinStrings(out.toArray(), "\n")
}

func yamlIndent(depth: Int64): String {
    let sb = StringBuilder()
    var i: Int64 = 0
    while (i < depth * 2) {
        sb.append(" ")
        i += 1
    }
    return sb.toString()
}

func yamlNeedsQuote(text: String): Bool {
    if (runeCount(text) == 0) {
        return true
    }
    let runes = text.toRuneArray()
    let first = runes[0]
    if (first == r' ' || first == r'\t' || first == r'-' || first == r'?' || first == r':' ||
        first == r'[' || first == r']' || first == r'{' || first == r'}' || first == r',' ||
        first == r'&' || first == r'*' || first == r'#' || first == r'!' || first == r'|' ||
        first == r'>' || first == r'@' || first == r'`' || first == r'"' || first == r'\'') {
        return true
    }
    let last = runes[runes.size - 1]
    if (last == r' ' || last == r'\t' || last == r':') {
        return true
    }
    var i: Int64 = 0
    while (i < runes.size) {
        let r = runes[i]
        if (r == r'\n' || r == r'\r') {
            return true
        }
        if (r == r':' && i + 1 < runes.size && runes[i + 1] == r' ') {
            return true
        }
        if (r == r'#' && i > 0 && runes[i - 1] == r' ') {
            return true
        }
        i += 1
    }
    return false
}

func yamlScalarText(node: JsonNode): String {
    if (node.kind == J_STRING) {
        if (yamlNeedsQuote(node.text)) {
            return "\"" + escapeYamlDouble(node.text) + "\""
        }
        return node.text
    }
    if (node.kind == J_NULL) {
        return "null"
    }
    return node.text
}

func escapeYamlDouble(text: String): String {
    let sb = StringBuilder()
    for (r in text.toRuneArray()) {
        if (r == r'"') {
            sb.append("\\\"")
        } else if (r == r'\\') {
            sb.append("\\\\")
        } else if (r == r'\n') {
            sb.append("\\n")
        } else if (r == r'\r') {
            sb.append("\\r")
        } else if (r == r'\t') {
            sb.append("\\t")
        } else {
            sb.append(runeText(r))
        }
    }
    return sb.toString()
}

func emitYaml(node: JsonNode, depth: Int64, out: ArrayList<String>): Unit {
    if (node.kind == J_OBJECT) {
        if (node.size() == 0) {
            out.add(yamlIndent(depth) + "{}")
            return
        }
        var i: Int64 = 0
        while (i < node.size()) {
            let child = node.children[i]
            let key = node.keys[i]
            let prefix = yamlIndent(depth) + yamlKeyText(key) + ":"
            if (child.kind == J_OBJECT || child.kind == J_ARRAY) {
                if (child.size() == 0) {
                    out.add(prefix + (if (child.kind == J_OBJECT) { " {}" } else { " []" }))
                } else {
                    out.add(prefix)
                    emitYaml(child, depth + 1, out)
                }
            } else {
                out.add(prefix + " " + yamlScalarText(child))
            }
            i += 1
        }
        return
    }
    if (node.kind == J_ARRAY) {
        if (node.size() == 0) {
            out.add(yamlIndent(depth) + "[]")
            return
        }
        for (child in node.children) {
            if (child.kind == J_OBJECT || child.kind == J_ARRAY) {
                if (child.size() == 0) {
                    out.add(yamlIndent(depth) + "- " +
                        (if (child.kind == J_OBJECT) { "{}" } else { "[]" }))
                } else {
                    out.add(yamlIndent(depth) + "-")
                    emitYaml(child, depth + 1, out)
                }
            } else {
                out.add(yamlIndent(depth) + "- " + yamlScalarText(child))
            }
        }
        return
    }
    out.add(yamlIndent(depth) + yamlScalarText(node))
}

func yamlKeyText(key: String): String {
    if (yamlNeedsQuote(key)) {
        return "\"" + escapeYamlDouble(key) + "\""
    }
    return key
}

// ---- YAML → JSON ---------------------------------------------------------

class YamlLine {
    let indent: Int64
    let text: String

    init(indent: Int64, text: String) {
        this.indent = indent
        this.text = text
    }
}

class YamlParser {
    let lines: Array<YamlLine>
    var index: Int64 = 0
    var invalid: Bool = false

    init(lines: Array<YamlLine>) {
        this.lines = lines
    }

    func parseDocument(): String {
        if (this.lines.size == 0) {
            return ""
        }
        let value = this.parseBlock(this.lines[0].indent)
        if (value.size == 0 || this.invalid || this.index < this.lines.size) {
            return ""
        }
        let runes = value.toRuneArray()
        if (runes.size == 0 || (runes[0] != r'{' && runes[0] != r'[')) {
            return ""
        }
        return value
    }

    func parseBlock(indent: Int64): String {
        if (this.index >= this.lines.size || this.lines[this.index].indent < indent) {
            return "null"
        }
        let line = this.lines[this.index]
        if (line.text.startsWith("- ") || line.text == "-") {
            return this.parseSequence(indent)
        }
        return this.parseMapping(indent)
    }

    func parseSequence(indent: Int64): String {
        let items = ArrayList<String>()
        while (this.index < this.lines.size && this.lines[this.index].indent == indent &&
            (this.lines[this.index].text.startsWith("- ") || this.lines[this.index].text == "-")) {
            let line = this.lines[this.index]
            let rest = if (line.text == "-") { "" } else { runeSubstring(line.text, 2, runeCount(line.text)) }
            this.index += 1
            if (runeCount(trimText(rest)) == 0) {
                if (this.index < this.lines.size && this.lines[this.index].indent > indent) {
                    items.add(this.parseBlock(this.lines[this.index].indent))
                } else {
                    items.add("null")
                }
                continue
            }
            let colon = yamlKeyColon(rest)
            if (colon > 0) {
                items.add(this.parseMappingWithFirst(indent + 2, rest))
            } else {
                items.add(parseScalarOrFlow(rest))
            }
        }
        return "[" + joinStrings(items.toArray(), ",") + "]"
    }

    func parseMapping(indent: Int64): String {
        let pairs = ArrayList<String>()
        while (this.index < this.lines.size && this.lines[this.index].indent == indent &&
            !this.lines[this.index].text.startsWith("- ")) {
            this.parsePair(this.lines[this.index].text, indent, pairs, true)
        }
        if (pairs.size == 0) {
            return "null"
        }
        return "{" + joinStrings(pairs.toArray(), ",") + "}"
    }

    func parseMappingWithFirst(indent: Int64, first: String): String {
        let pairs = ArrayList<String>()
        this.parsePair(first, indent, pairs, false)
        while (this.index < this.lines.size && this.lines[this.index].indent == indent &&
            !this.lines[this.index].text.startsWith("- ")) {
            this.parsePair(this.lines[this.index].text, indent, pairs, true)
        }
        return "{" + joinStrings(pairs.toArray(), ",") + "}"
    }

    func parsePair(text: String, indent: Int64, pairs: ArrayList<String>, fromLine: Bool): Unit {
        let colon = yamlKeyColon(text)
        if (colon <= 0) {
            if (fromLine) {
                this.index += 1
            }
            return
        }
        let key = trimYamlQuotes(trimText(runeSubstring(text, 0, colon)))
        let rest = trimText(runeSubstring(text, colon + 1, runeCount(text)))
        if (fromLine) {
            this.index += 1
        }
        var value = ""
        if (runeCount(rest) == 0) {
            if (this.index < this.lines.size && this.lines[this.index].indent > indent) {
                value = this.parseBlock(this.lines[this.index].indent)
            } else {
                value = "null"
            }
        } else if (rest == "|" || rest == ">" || rest == "|-" || rest == ">-" ||
            rest == "|+" || rest == ">+") {
            value = this.consumeBlockScalar(indent, rest.startsWith(">"))
        } else {
            value = parseScalarOrFlow(rest)
            if (value.size == 0) {
                this.invalid = true
                value = "null"
            }
        }
        pairs.add(jsonString(key) + ":" + value)
    }

    func consumeBlockScalar(parentIndent: Int64, folded: Bool): String {
        let collected = ArrayList<String>()
        while (this.index < this.lines.size && this.lines[this.index].indent > parentIndent) {
            collected.add(this.lines[this.index].text)
            this.index += 1
        }
        let joiner = if (folded) { " " } else { "\n" }
        return jsonString(joinStrings(collected.toArray(), joiner))
    }
}

/** 查找键值分隔冒号：跳过引号内与 `://` 这类非分隔冒号。 */
func yamlKeyColon(text: String): Int64 {
    let runes = text.toRuneArray()
    var quoteCh: Rune = EOF_RUNE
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
            i += 1
            continue
        }
        if (ch == r':') {
            if (i + 1 >= runes.size || runes[i + 1] == r' ') {
                return i
            }
        }
        i += 1
    }
    return -1
}

func trimYamlQuotes(text: String): String {
    let runes = text.toRuneArray()
    if (runes.size >= 2) {
        let first = runes[0]
        let last = runes[runes.size - 1]
        if ((first == r'"' && last == r'"') || (first == r'\'' && last == r'\'')) {
            return runesToText(runes, 1, runes.size - 1)
        }
    }
    return text
}

func stripTrailingComment(text: String): String {
    let runes = text.toRuneArray()
    var quoteCh: Rune = EOF_RUNE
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
            i += 1
            continue
        }
        if (ch == r'#' && i > 0 && runes[i - 1] == r' ') {
            return trimText(runesToText(runes, 0, i))
        }
        i += 1
    }
    return text
}

func jsonString(text: String): String {
    let sb = StringBuilder()
    sb.append("\"")
    for (r in text.toRuneArray()) {
        let code = Int64(UInt32(r))
        if (r == r'"') {
            sb.append("\\\"")
        } else if (r == r'\\') {
            sb.append("\\\\")
        } else if (r == r'\n') {
            sb.append("\\n")
        } else if (r == r'\r') {
            sb.append("\\r")
        } else if (r == r'\t') {
            sb.append("\\t")
        } else if (code < 0x20) {
            sb.append("\\u" + padNumber(code, 4))
        } else {
            sb.append(runeText(r))
        }
    }
    sb.append("\"")
    return sb.toString()
}

func parseScalarOrFlow(raw: String): String {
    let value = trimText(stripTrailingComment(raw))
    if (runeCount(value) == 0) {
        return "null"
    }
    let runes = value.toRuneArray()
    if (runes[0] == r'{' || runes[0] == r'[') {
        let parser = FlowParser(value)
        let parsed = parser.parseValue()
        if (parsed.size == 0 || parser.position() < runes.size) {
            return ""
        }
        return parsed
    }
    if (runes[0] == r'"' || runes[0] == r'\'') {
        return jsonString(trimYamlQuotes(value))
    }
    if (asciiEqualsIgnoreCase(value, "null") || value == "~") {
        return "null"
    }
    if (asciiEqualsIgnoreCase(value, "true")) {
        return "true"
    }
    if (asciiEqualsIgnoreCase(value, "false")) {
        return "false"
    }
    if (isYamlNumber(value)) {
        return value
    }
    return jsonString(value)
}

/** 解析流式映射/序列，返回 JSON 文本；不完整时返回空串。 */
class FlowParser {
    let runes: Array<Rune>
    var pos: Int64 = 0

    init(text: String) {
        this.runes = text.toRuneArray()
    }

    func position(): Int64 {
        return this.pos
    }

    func skipSpaces(): Unit {
        while (this.pos < this.runes.size &&
            (this.runes[this.pos] == r' ' || this.runes[this.pos] == r'\t')) {
            this.pos += 1
        }
    }

    func parseValue(): String {
        this.skipSpaces()
        if (this.pos >= this.runes.size) {
            return ""
        }
        let ch = this.runes[this.pos]
        if (ch == r'{') {
            return this.parseMap()
        }
        if (ch == r'[') {
            return this.parseArray()
        }
        return this.readScalar()
    }

    func parseMap(): String {
        this.pos += 1
        let parts = ArrayList<String>()
        this.skipSpaces()
        if (this.pos < this.runes.size && this.runes[this.pos] == r'}') {
            this.pos += 1
            return "{}"
        }
        while (this.pos < this.runes.size) {
            this.skipSpaces()
            let keyStart = this.pos
            var quoteCh: Rune = EOF_RUNE
            while (this.pos < this.runes.size) {
                let c = this.runes[this.pos]
                if (quoteCh != EOF_RUNE) {
                    if (c == quoteCh) {
                        quoteCh = EOF_RUNE
                    }
                } else if (c == r'"' || c == r'\'') {
                    quoteCh = c
                } else if (c == r':' || c == r',' || c == r'}') {
                    break
                }
                this.pos += 1
            }
            if (this.pos >= this.runes.size || this.runes[this.pos] != r':') {
                return ""
            }
            let key = trimYamlQuotes(trimText(runesToText(this.runes, keyStart, this.pos)))
            this.pos += 1
            let value = this.parseValue()
            if (value.size == 0) {
                return ""
            }
            parts.add(jsonString(key) + ":" + value)
            this.skipSpaces()
            if (this.pos < this.runes.size && this.runes[this.pos] == r',') {
                this.pos += 1
                continue
            }
            if (this.pos < this.runes.size && this.runes[this.pos] == r'}') {
                this.pos += 1
                return "{" + joinStrings(parts.toArray(), ",") + "}"
            }
            return ""
        }
        return ""
    }

    func parseArray(): String {
        this.pos += 1
        let parts = ArrayList<String>()
        this.skipSpaces()
        if (this.pos < this.runes.size && this.runes[this.pos] == r']') {
            this.pos += 1
            return "[]"
        }
        while (this.pos < this.runes.size) {
            let value = this.parseValue()
            if (value.size == 0) {
                return ""
            }
            parts.add(value)
            this.skipSpaces()
            if (this.pos < this.runes.size && this.runes[this.pos] == r',') {
                this.pos += 1
                continue
            }
            if (this.pos < this.runes.size && this.runes[this.pos] == r']') {
                this.pos += 1
                return "[" + joinStrings(parts.toArray(), ",") + "]"
            }
            return ""
        }
        return ""
    }

    func readScalar(): String {
        let ch = this.runes[this.pos]
        if (ch == r'"' || ch == r'\'') {
            let quoteCh = ch
            let start = this.pos + 1
            this.pos += 1
            while (this.pos < this.runes.size) {
                if (this.runes[this.pos] == quoteCh) {
                    break
                }
                if (quoteCh == r'"' && this.runes[this.pos] == r'\\') {
                    this.pos += 1
                }
                this.pos += 1
            }
            if (this.pos >= this.runes.size) {
                return ""
            }
            let content = runesToText(this.runes, start, this.pos)
            this.pos += 1
            return jsonString(content)
        }
        let start = this.pos
        while (this.pos < this.runes.size) {
            let c = this.runes[this.pos]
            if (c == r',' || c == r'}' || c == r']') {
                break
            }
            this.pos += 1
        }
        let scalar = trimText(runesToText(this.runes, start, this.pos))
        if (runeCount(scalar) == 0) {
            return "null"
        }
        return parseScalarOrFlow(scalar)
    }
}

func prepareYamlLines(yaml: String): Array<YamlLine> {
    let out = ArrayList<YamlLine>()
    for (rawLine in yaml.split("\n")) {
        let trimmedEnd = trimText(rawLine)
        if (runeCount(trimmedEnd) == 0) {
            continue
        }
        if (textStartsWith(trimmedEnd, "#")) {
            continue
        }
        if (trimmedEnd == "---" || trimmedEnd == "...") {
            continue
        }
        let runes = rawLine.toRuneArray()
        var indent: Int64 = 0
        while (indent < runes.size && (runes[indent] == r' ' || runes[indent] == r'\t')) {
            indent += 1
        }
        if (indent >= runes.size) {
            continue
        }
        var text = runesToText(runes, indent, runes.size)
        // 行尾注释只在引号外、前面有空白的 `#` 处切分。
        text = stripTrailingComment(text)
        if (runeCount(text) == 0) {
            continue
        }
        out.add(YamlLine(indent, text))
    }
    return out.toArray()
}

/**
 * YAML → JSON 文本。
 *
 * 只有顶层是对象 / 数组才算「能格式化成 JSON」——YAML 标量（含空文档）返回
 * 空串，让视图保留自己的「无法按 JSON 展示」提示，而不是把 `"hello"` 当成树。
 */
public func yamlDebugLines(yaml: String): String {
    let parts = ArrayList<String>()
    for (line in prepareYamlLines(yaml)) {
        parts.add(line.indent.toString() + "|" + line.text)
    }
    return joinStrings(parts.toArray(), ";")
}

public func yamlTextToJson(yaml: String): String {
    let lines = prepareYamlLines(yaml)
    if (lines.size == 0) {
        return ""
    }
    let compact = YamlParser(lines).parseDocument()
    if (runeCount(compact) == 0) {
        return ""
    }
    let parsed = parseJson(compact)
    if (!parsed.ok) {
        return ""
    }
    return jsonNodePretty(parsed.node)
}
