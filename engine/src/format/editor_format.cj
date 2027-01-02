package reddy_engine.format

import std.collection.ArrayList
import reddy_engine.i18n.tr
import reddy_engine.i18n.tf

/**
 * 编辑弹窗里的纯文本格式化：JSON / YAML / 原文互相切换。
 *
 * 与查看页的 FormatController 刻意分开：查看链路是「读字节 → 探测 → 解码 →
 * 渲染」，编辑只需要对当前这段文本做一次可逆的字符串变换，不碰连接、不发
 * 命令、也不改变 ValueView。切完点保存才写回 Redis。
 *
 * 与 ArkTS 参考实现 `format/EditorFormat.ets` 一一对应，保证同一段文本在两端
 * 切格式、保存归一化的结果一致。
 */

/** 原文视图：不做变换，用于把格式化后的内容还原回编辑时的原文。 */
public const EF_RAW: String = "raw"
/** 缩进 JSON 文本。 */
public const EF_JSON: String = "json"
/** YAML 文本。 */
public const EF_YAML: String = "yaml"

/** 原文结构基线：保存时把草稿还原成打开前的结构再提交。 */
public const BASE_COMPACT_JSON: String = "compact-json"
public const BASE_PRETTY_JSON: String = "pretty-json"
public const BASE_YAML: String = "yaml"
public const BASE_RAW: String = "raw"

/** 格式化结果：ok=false 时 text 保持原文，message 说明为什么没转成。 */
public class EditorFormatResult {
    public var ok: Bool = false
    public var text: String = ""
    public var message: String = ""
}

func efDone(text: String, message: String): EditorFormatResult {
    let result = EditorFormatResult()
    result.ok = true
    result.text = text
    result.message = message
    return result
}

func efFail(original: String, message: String): EditorFormatResult {
    let result = EditorFormatResult()
    result.ok = false
    result.text = original
    result.message = message
    return result
}

/** 探测原文的结构基线：JSON 看是否含缩进空白区分紧凑/缩进，其次认 YAML。 */
public func detectBaseFormat(text: String): String {
    let trimmed = text.trimAscii()
    if (runeCount(trimmed) == 0) {
        return BASE_RAW
    }
    let strict = parseJson(trimmed)
    if (strict.ok && (strict.top == J_OBJECT || strict.top == J_ARRAY)) {
        if (containsAscii(trimmed, "\n") || containsAscii(trimmed, "\r") || containsAscii(trimmed, "\t")) {
            return BASE_PRETTY_JSON
        }
        return BASE_COMPACT_JSON
    }
    // JSON5（注释 / 单引号 / 无引号键 / 尾逗号）按 JSON 基线处理，保存时保留注释。
    let j5 = parseJson5(trimmed)
    if (j5.ok && (j5.top == J_OBJECT || j5.top == J_ARRAY)) {
        if (containsAscii(trimmed, "\n") || containsAscii(trimmed, "\r") || containsAscii(trimmed, "\t")) {
            return BASE_PRETTY_JSON
        }
        return BASE_COMPACT_JSON
    }
    let asJson = yamlTextToJson(trimmed)
    if (runeCount(asJson) > 0) {
        return BASE_YAML
    }
    return BASE_RAW
}

/** 把解析树序列化成紧凑 JSON（无空白），用于还原紧凑基线。 */
func compactJson(root: JsonNode): String {
    if (root.kind == J_OBJECT) {
        let parts = ArrayList<String>()
        var i: Int64 = 0
        while (i < root.children.size) {
            parts.add(jsonString(root.keys[i]) + ":" + compactJson(root.children[i]))
            i += 1
        }
        return "{" + joinStrings(parts.toArray(), ",") + "}"
    }
    if (root.kind == J_ARRAY) {
        let parts = ArrayList<String>()
        for (child in root.children) {
            parts.add(compactJson(child))
        }
        return "[" + joinStrings(parts.toArray(), ",") + "]"
    }
    if (root.kind == J_STRING) {
        return jsonString(root.text)
    }
    if (root.kind == J_NULL) {
        return "null"
    }
    return root.text
}

/**
 * 严格保存归一化：格式化视图下，草稿必须能转回打开时的基线格式。
 *
 * 原文视图（EF_RAW）没有格式约束，草稿就是基线文本，原样通过。
 */
public func serializeForSaveStrict(draft: String, base: String, format: String): EditorFormatResult {
    if (format == EF_RAW || base == BASE_RAW) {
        return efDone(draft, "")
    }
    // 草稿里带注释时，重排会把这些注释丢掉。优先按基线做「保留注释」的互转，
    // 转不动再按草稿原文保存——总之先保证注释不丢。
    if (base == BASE_YAML && format == EF_JSON && json5HasComments(draft)) {
        let yaml = json5TextToYamlPreserving(draft)
        if (runeCount(yaml) > 0) {
            return efDone(yaml, "")
        }
    }
    if ((base == BASE_PRETTY_JSON || base == BASE_COMPACT_JSON) && format == EF_YAML &&
        yamlHasComments(draft)) {
        let json = yamlTextToJsonPreserving(draft)
        if (runeCount(json) > 0) {
            return efDone(json, "")
        }
    }
    if ((format == EF_JSON && json5HasComments(draft)) ||
        (format == EF_YAML && yamlHasComments(draft))) {
        return efDone(draft, "")
    }
    let trimmed = draft.trimAscii()
    if (runeCount(trimmed) == 0) {
        return efFail(draft, tr("fmt.edit.emptySave"))
    }
    var source = trimmed
    if (format == EF_YAML) {
        source = yamlTextToJson(trimmed)
        if (runeCount(source) == 0) {
            return efFail(draft, tr("fmt.edit.yamlBadSave"))
        }
    }
    let parsed = parseJson(source)
    if (!parsed.ok || (parsed.top != J_OBJECT && parsed.top != J_ARRAY)) {
        return efFail(draft, if (format == EF_YAML) {
            tr("fmt.edit.yamlNotKvSave")
        } else {
            tr("fmt.edit.jsonBadSave")
        })
    }
    if (base == BASE_COMPACT_JSON) {
        return efDone(compactJson(parsed.node), "")
    }
    if (base == BASE_PRETTY_JSON) {
        return efDone(jsonNodePretty(parsed.node), "")
    }
    if (base == BASE_YAML) {
        let yaml = jsonNodeToYaml(parsed.node)
        if (runeCount(yaml) > 0) {
            return efDone(yaml, "")
        }
        return efFail(draft, tr("fmt.edit.yamlConvertFail"))
    }
    return efDone(draft, "")
}

/** 宽松保存归一化：失败一律保留草稿原文，绝不吞掉用户编辑的内容。 */
public func serializeForSave(draft: String, base: String): String {
    if (base == BASE_RAW) {
        return draft
    }
    let trimmed = draft.trimAscii()
    if (base == BASE_COMPACT_JSON || base == BASE_PRETTY_JSON) {
        let strict = parseJson(trimmed)
        if (strict.ok && (strict.top == J_OBJECT || strict.top == J_ARRAY)) {
            if (base == BASE_COMPACT_JSON) {
                return compactJson(strict.node)
            }
            return jsonNodePretty(strict.node)
        }
        if (startsWithAscii(trimmed, "{") || startsWithAscii(trimmed, "[")) {
            return draft
        }
        let asJson = yamlTextToJson(trimmed)
        if (runeCount(asJson) == 0) {
            return draft
        }
        let converted = parseJson(asJson)
        if (!converted.ok) {
            return draft
        }
        return if (base == BASE_COMPACT_JSON) {
            compactJson(converted.node)
        } else {
            asJson
        }
    }
    let json = toPrettyJson(draft)
    if (!json.ok) {
        return draft
    }
    let parsed = parseJson(json.text)
    if (!parsed.ok) {
        return draft
    }
    if (base == BASE_YAML) {
        let yaml = jsonNodeToYaml(parsed.node)
        if (runeCount(yaml) > 0) {
            return yaml
        }
        return draft
    }
    return draft
}

func startsWithAscii(text: String, prefix: String): Bool {
    let runes = text.toRuneArray()
    let needle = prefix.toRuneArray()
    if (runes.size < needle.size) {
        return false
    }
    var i: Int64 = 0
    while (i < needle.size) {
        if (runes[i] != needle[i]) {
            return false
        }
        i += 1
    }
    return true
}

/** 把一段文本归一成缩进 JSON：本身是 JSON 就严格解析后重排，否则按 YAML 解析。 */
func toPrettyJson(text: String): EditorFormatResult {
    let trimmed = text.trimAscii()
    if (runeCount(trimmed) == 0) {
        return efFail(text, tr("fmt.edit.empty"))
    }
    let strict = parseJson(trimmed)
    if (strict.ok && (strict.top == J_OBJECT || strict.top == J_ARRAY)) {
        // 严格解析树已确认整段是对象/数组，直接按两空格缩进输出，
        // 不走 yamlTextToJson——后者只接受 YAML，喂 JSON 会返回空串。
        return efDone(jsonNodePretty(strict.node), tr("fmt.edit.formattedJson"))
    }
    let fromYaml = yamlTextToJson(trimmed)
    if (runeCount(fromYaml) > 0) {
        return efDone(fromYaml, tr("fmt.edit.yamlToJson"))
    }
    return efFail(text, tr("fmt.edit.notJsonOrYaml"))
}

/** 按目标格式转换文本；raw 不需要校验，切回原文永远成功。 */
public func formatForEdit(text: String, target: String): EditorFormatResult {
    if (target == EF_RAW) {
        return efDone(text, "")
    }
    // 先看 JSON5：带注释时不能解析成树重排（会丢注释）。
    let j5 = parseJson5(text)
    if (j5.ok && (j5.top == J_OBJECT || j5.top == J_ARRAY)) {
        if (target == EF_JSON) {
            if (json5HasComments(text)) {
                return efDone(text, tr("fmt.edit.json5CommentsKept"))
            }
            return efDone(jsonNodePretty(j5.node), tr("fmt.edit.formattedJson"))
        }
        if (target == EF_YAML) {
            let withComments = if (json5HasComments(text)) {
                json5TextToYamlPreserving(text)
            } else {
                jsonNodeToYaml(j5.node)
            }
            if (runeCount(withComments) == 0) {
                return efFail(text, tr("fmt.edit.yamlConvertFail"))
            }
            return efDone(withComments, tr("fmt.edit.formattedYaml"))
        }
    }
    let json = toPrettyJson(text)
    if (!json.ok) {
        return json
    }
    if (target == EF_JSON) {
        // YAML 带注释：转到 JSON 时把注释搬过去，别在切换视图时丢掉。
        if (yamlHasComments(text) && !json5HasComments(text)) {
            let preserved = yamlTextToJsonPreserving(text)
            if (runeCount(preserved) > 0) {
                return efDone(preserved, tr("fmt.edit.yamlToJsonComments"))
            }
        }
        return json
    }
    if (target == EF_YAML) {
        // 原文本来就是 YAML 且带注释：保持原样，不再经 JSON 中转丢注释。
        if (yamlHasComments(text)) {
            return efDone(text, tr("fmt.edit.alreadyYamlComments"))
        }
        let parsed = parseJson(json.text)
        if (!parsed.ok) {
            return efFail(text, tf("fmt.edit.jsonConvertFail", [parsed.error]))
        }
        let yaml = jsonNodeToYaml(parsed.node)
        if (runeCount(yaml) == 0) {
            return efFail(text, tr("fmt.edit.yamlConvertFail"))
        }
        return efDone(yaml, tr("fmt.edit.formattedYaml"))
    }
    return efFail(text, tr("fmt.edit.unknownFormat"))
}


/** 编辑区着色分段：覆盖原文每一个字符（含换行与缩进），只替换角色。 */
public func editorHighlightSegments(text: String, format: String): Array<RichSegment> {
    if (format == EF_JSON) {
        let parsed = parseJson(text.trimAscii())
        if (parsed.ok && (parsed.top == J_OBJECT || parsed.top == J_ARRAY)) {
            return jsonTextSegments(text)
        }
        let j5 = parseJson5(text.trimAscii())
        if (j5.ok && (j5.top == J_OBJECT || j5.top == J_ARRAY)) {
            return jsonTextSegments(text)
        }
    }
    if (format == EF_YAML) {
        return yamlTextSegments(text)
    }
    return [RichSegment(text, R_TEXT)]
}

func appendSeg(out: ArrayList<RichSegment>, text: String, role: String): Unit {
    if (runeCount(text) == 0) {
        return
    }
    if (out.size > 0 && out[out.size - 1].role == role) {
        let last = out[out.size - 1]
        out[out.size - 1] = RichSegment(last.text + text, role)
    } else {
        out.add(RichSegment(text, role))
    }
}

func jsonTextSegments(text: String): Array<RichSegment> {
    let runes = text.toRuneArray()
    let out = ArrayList<RichSegment>()
    var i: Int64 = 0
    while (i < runes.size) {
        let ch = runes[i]
        if (ch == r'/' && i + 1 < runes.size && runes[i + 1] == r'/') {
            var end = i + 2
            while (end < runes.size && runes[end] != r'\n') {
                end += 1
            }
            appendSeg(out, runesToText(runes, i, end), R_COMMENT)
            i = end
            continue
        }
        if (ch == r'/' && i + 1 < runes.size && runes[i + 1] == r'*') {
            var end = i + 2
            while (end + 1 < runes.size && !(runes[end] == r'*' && runes[end + 1] == r'/')) {
                end += 1
            }
            end = if (end + 1 < runes.size) { end + 2 } else { runes.size }
            appendSeg(out, runesToText(runes, i, end), R_COMMENT)
            i = end
            continue
        }
        if (ch == r'"') {
            let start = i
            i += 1
            var escaped = false
            while (i < runes.size) {
                let c = runes[i]
                if (escaped) {
                    escaped = false
                } else if (c == r'\\') {
                    escaped = true
                } else if (c == r'"') {
                    i += 1
                    break
                }
                i += 1
            }
            var after = i
            while (after < runes.size && (runes[after] == r' ' || runes[after] == r'\t')) {
                after += 1
            }
            let role = if (after < runes.size && runes[after] == r':') { R_KEY } else { R_STRING }
            appendSeg(out, runesToText(runes, start, i), role)
            continue
        }
        if (ch == r'{' || ch == r'}' || ch == r'[' || ch == r']') {
            appendSeg(out, runeText(ch), R_BRACE)
            i += 1
            continue
        }
        if (ch == r',' || ch == r':') {
            appendSeg(out, runeText(ch), R_PUNCT)
            i += 1
            continue
        }
        if (ch == r'\n' || ch == r'\r' || ch == r' ' || ch == r'\t') {
            appendSeg(out, runeText(ch), R_PUNCT)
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
            appendSeg(out, runesToText(runes, start, i), R_NUMBER)
            continue
        }
        if (runesStartsWithAt(runes, i, "true".toRuneArray())) {
            appendSeg(out, "true", R_BOOL)
            i += 4
            continue
        }
        if (runesStartsWithAt(runes, i, "false".toRuneArray())) {
            appendSeg(out, "false", R_BOOL)
            i += 5
            continue
        }
        if (runesStartsWithAt(runes, i, "null".toRuneArray())) {
            appendSeg(out, "null", R_NULL)
            i += 4
            continue
        }
        appendSeg(out, runeText(ch), R_TEXT)
        i += 1
    }
    return out.toArray()
}

func yamlTextSegments(text: String): Array<RichSegment> {
    let out = ArrayList<RichSegment>()
    let lines = text.split("\n")
    var i: Int64 = 0
    while (i < lines.size) {
        appendYamlLineSeg(out, lines[i])
        if (i < lines.size - 1) {
            appendSeg(out, "\n", R_PUNCT)
        }
        i += 1
    }
    return out.toArray()
}

func appendYamlLineSeg(out: ArrayList<RichSegment>, line: String): Unit {
    let runes = line.toRuneArray()
    if (runes.size == 0) {
        return
    }
    var start: Int64 = 0
    while (start < runes.size && (runes[start] == r' ' || runes[start] == r'\t')) {
        start += 1
    }
    if (start >= runes.size) {
        appendSeg(out, line, R_PUNCT)
        return
    }
    let trimmed = runesToText(runes, start, runes.size)
    if (trimmed.startsWith("#")) {
        appendSeg(out, line, R_COMMENT)
        return
    }
    if (trimmed.startsWith("---") || trimmed.startsWith("...")) {
        appendSeg(out, line, R_PUNCT)
        return
    }
    if (trimmed == "-" || trimmed.startsWith("- ")) {
        appendSeg(out, runesToText(runes, 0, start + 1), R_INDEX)
        appendYamlValueSeg(out, runesToText(runes, start + 1, runes.size))
        return
    }
    let colon = runeIndexOf(runes, r':', start)
    if (colon > start) {
        appendSeg(out, runesToText(runes, 0, colon + 1), R_KEY)
        appendYamlValueSeg(out, runesToText(runes, colon + 1, runes.size))
        return
    }
    appendSeg(out, line, R_TEXT)
}

func appendYamlValueSeg(out: ArrayList<RichSegment>, value: String): Unit {
    let runes = value.toRuneArray()
    var commentAt: Int64 = -1
    var i: Int64 = 0
    var quoteRune: Rune = r' '
    var inQuote = false
    while (i < runes.size) {
        let ch = runes[i]
        if (inQuote) {
            if (ch == quoteRune) {
                inQuote = false
            }
        } else if (ch == r'"' || ch == r'\'') {
            quoteRune = ch
            inQuote = true
        } else if (ch == r'#' && i > 0 && runes[i - 1] == r' ') {
            commentAt = i
            break
        }
        i += 1
    }
    let body = if (commentAt >= 0) { runesToText(runes, 0, commentAt) } else { value }
    let bodyRunes = body.toRuneArray()
    var lead: Int64 = 0
    while (lead < bodyRunes.size && (bodyRunes[lead] == r' ' || bodyRunes[lead] == r'\t')) {
        lead += 1
    }
    var tail = bodyRunes.size
    while (tail > lead && (bodyRunes[tail - 1] == r' ' || bodyRunes[tail - 1] == r'\t')) {
        tail -= 1
    }
    if (lead > 0) {
        appendSeg(out, runesToText(bodyRunes, 0, lead), R_PUNCT)
    }
    let core = runesToText(bodyRunes, lead, tail)
    if (runeCount(core) > 0) {
        appendSeg(out, core, yamlScalarRole(core))
    }
    if (tail < bodyRunes.size) {
        appendSeg(out, runesToText(bodyRunes, tail, bodyRunes.size), R_PUNCT)
    }
    if (commentAt >= 0) {
        appendSeg(out, runesToText(runes, commentAt, runes.size), R_COMMENT)
    }
}
