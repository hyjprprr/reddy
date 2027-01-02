package reddy_engine.format

import std.collection.ArrayList
import reddy_engine.i18n.tr
import reddy_engine.i18n.tf
import reddy_engine.text.utf8Encode
import reddy_engine.text.utf8Decode

/**
 * 单元格值的结构化查看：把一段「已经拿到的字符串」渲染成可切格式的 FormatState。
 *
 * 与 FormatController 的区别：Controller 会从数据源读键，服务的是 string/json
 * 这类整键值；这里输入是 hash 字段值 / list 元素 / stream 字段这种已在内存里的片段，
 * 不发任何命令。两者共用 ProbePipeline、DecodeChain 与 flattenJson，
 * 保证「同一段 JSON 在整键视图和表格单元格里长得一样」。
 */

/** 单元格片段不解码超大内容：值本身已经在内存里，上限只为防止 UI 卡死。 */
const CELL_DECODE_MAX: Int64 = 2 * 1024 * 1024
const CELL_VIEW_MAX: Int64 = 64 * 1024
const CELL_JSON_ROWS: Int64 = 500

/** 查看浮层固定的视图栏：和探测候选分开，任何值都能切过去看。 */
public let CELL_VIEWS: Array<String> = [
    F_TEXT, F_ASCII, F_BINARY, F_JSON, F_UNICODE, F_YAML, F_HEX, F_BASE64
]

public func cellViewLabel(id: String): String {
    if (id == F_TEXT) {
        return tr("value.format.text")
    }
    if (id == F_ASCII) {
        return "ASCII"
    }
    if (id == F_BINARY) {
        return tr("fmt.view.binary")
    }
    if (id == F_JSON) {
        return tr("fmt.view.json")
    }
    if (id == F_UNICODE) {
        return "Unicode"
    }
    if (id == F_YAML) {
        return "YAML"
    }
    if (id == F_HEX) {
        return "HEX"
    }
    if (id == F_BASE64) {
        return "Base64"
    }
    return id
}

let CELL_PIPELINE = ProbePipeline()

func cellSuitable(format: String): Bool {
    for (id in CELL_VIEWS) {
        if (id == format) {
            return true
        }
    }
    return false
}

/**
 * 进入详情的默认格式：固定文本。
 * 后台的编码/类型预判只做角标提示，不替用户决定看哪种视图。
 */
public func cellInitialFormat(_candidates: Array<Candidate>): String {
    return F_TEXT
}

func cellLimitedBytes(bytes: Array<UInt8>, maxBytes: Int64): Array<UInt8> {
    if (bytes.size <= maxBytes) {
        return bytes
    }
    let out = ArrayList<UInt8>()
    var i: Int64 = 0
    while (i < maxBytes) {
        out.add(bytes[i])
        i += 1
    }
    return out.toArray()
}

func linesText(lines: Array<RichLine>): String {
    let parts = ArrayList<String>()
    for (line in lines) {
        parts.add(line.text())
    }
    return joinStrings(parts.toArray(), "\n")
}

func chainPartsText(steps: Array<ChainStep>): String {
    let parts = ArrayList<String>()
    var i: Int64 = 0
    while (i < steps.size) {
        parts.add(if (i == 0) { tr("value.format.text") } else { stepShortName(steps[i].id) })
        i += 1
    }
    return joinStrings(parts.toArray(), " → ")
}

/**
 * 把一段字符串渲染为 FormatState。
 *
 * @param text 单元格原文（已经是解码后的可读字符串）
 * @param format 目标视图；传空串表示按探测结论
 * @param layer 解码链层级；默认最后一层
 */
public func renderCellValue(text: String, format: String, layer: Int64): FormatState {
    let state = FormatState()
    let bytes = utf8Encode(text)
    let chain = DecodeChain(6, CELL_DECODE_MAX).run(bytes)
    state.steps = chain.steps
    state.failures = chain.failures
    state.depthCapped = chain.depthCapped
    state.total = bytes.size
    state.loaded = bytes.size

    let safeLayer = if (layer < 0) {
        0
    } else if (layer >= chain.steps.size) {
        chain.steps.size - 1
    } else {
        layer
    }
    let step = chain.steps[safeLayer]
    let candidates = CELL_PIPELINE.probe(step.bytes, false)
    state.candidates = candidates
    state.layer = safeLayer
    state.total = step.bytes.size

    let chosen = if (runeCount(format) == 0) { cellInitialFormat(candidates) } else { format }
    state.format = if (cellSuitable(chosen)) { chosen } else { F_TEXT }

    let notes = ArrayList<String>()
    for (failure in chain.failures) {
        notes.add(tf("fmt.cell.unavailable", [failure.label, failure.reason]))
    }
    if (chain.depthCapped) {
        notes.add(tr("fmt.cell.depthLimit"))
    }
    let limited = cellLimitedBytes(step.bytes, CELL_VIEW_MAX)
    if (limited.size < step.bytes.size) {
        notes.add(tf("fmt.cell.previewLimit", [formatBytes(CELL_VIEW_MAX)]))
    }

    if (state.format == F_HEX) {
        state.text = hexDump(limited, CELL_VIEW_MAX)
        state.lines = hexRichLines(limited, CELL_JSON_ROWS)
    } else if (state.format == F_BINARY) {
        state.lines = binaryRichLines(limited, CELL_JSON_ROWS)
        state.text = linesText(state.lines)
    } else if (state.format == F_ASCII) {
        state.lines = asciiRichLines(limited, CELL_JSON_ROWS)
        state.text = linesText(state.lines)
    } else if (state.format == F_UNICODE) {
        let decoded = utf8Decode(limited)
        state.text = decoded
        state.lines = unicodeRichLines(decoded, CELL_JSON_ROWS)
    } else if (state.format == F_BASE64) {
        state.text = codecBase64(limited)
        state.lines = textRichLines(state.text, CELL_JSON_ROWS)
    } else if (state.format == F_JSON) {
        let decoded = utf8Decode(limited)
        var parsed = parseJson(decoded)
        var jsonText = decoded
        var json5Mode = false
        if (!parsed.ok || (parsed.top != J_OBJECT && parsed.top != J_ARRAY)) {
            // JSON5 先于 YAML：注释 / 单引号 / 无引号键 / 尾逗号 / .015 都无法被严格 JSON 解析。
            let j5 = parseJson5(decoded)
            if (j5.ok && (j5.top == J_OBJECT || j5.top == J_ARRAY)) {
                parsed = j5
                json5Mode = true
            } else {
                // 源值是 YAML 时先转成标准 JSON，再复用同一套树渲染，不显示报错。
                let asJson = yamlTextToJson(decoded)
                if (runeCount(asJson) > 0) {
                    let fromYaml = parseJson(asJson)
                    if (fromYaml.ok && (fromYaml.top == J_OBJECT || fromYaml.top == J_ARRAY)) {
                        parsed = fromYaml
                        jsonText = asJson
                    }
                }
            }
        }
        state.text = jsonText
        if (parsed.ok && (parsed.top == J_OBJECT || parsed.top == J_ARRAY)) {
            state.rows = flattenJson(parsed.node, CELL_JSON_ROWS)
            // JSON5 带注释时直接对原文高亮，避免转树后丢注释。
            state.lines = if (json5Mode) {
                json5RichLines(decoded, CELL_JSON_ROWS)
            } else {
                jsonRichLines(parsed.node, CELL_JSON_ROWS)
            }
            notes.add((if (json5Mode) {
                (if (json5HasComments(decoded)) { tr("fmt.json5.withComments") } else { tr("fmt.json5.plain") }) + tr("fmt.json.comma")
            } else if (jsonText != decoded) {
                tr("fmt.yaml.toJson") + tr("fmt.json.comma")
            } else {
                ""
            }) + tf("fmt.json.treeTop", [parsed.node.size().toString()]))
        } else {
            state.lines = textRichLines(decoded, CELL_JSON_ROWS)
            notes.add(tf("fmt.json.notDisplayable", [if (parsed.ok) { tr("fmt.json.topNotObjArr") } else { parsed.error }]))
        }
    } else if (state.format == F_YAML) {
        let decoded = utf8Decode(limited)
        let parsed = parseJson(decoded)
        if (parsed.ok && (parsed.top == J_OBJECT || parsed.top == J_ARRAY)) {
            let yaml = jsonNodeToYaml(parsed.node)
            if (runeCount(yaml) > 0) {
                state.text = yaml
                state.lines = yamlRichLines(yaml, CELL_JSON_ROWS)
                notes.add(tr("fmt.json.toYaml"))
            } else {
                // 转换失败也要给出可读的结构化视图，而不是把值打回纯文本。
                state.text = decoded
                state.lines = yamlRichLines(decoded, CELL_JSON_ROWS)
                notes.add(tr("fmt.json.toYamlFail"))
            }
        } else {
            // YAML 视图是「按 YAML 语法着色」的视图，不是 JSON 的附赠品。
            state.text = decoded
            state.lines = yamlRichLines(decoded, CELL_JSON_ROWS)
            notes.add(tr("fmt.yaml.raw"))
        }
    } else {
        state.text = utf8Decode(limited)
        state.lines = textRichLines(state.text, CELL_JSON_ROWS)
    }

    state.chainText = chainPartsText(chain.steps)
    state.note = joinStrings(notes.toArray(), "\n")
    state.verdict = bestCandidate(candidates).label
    return state
}

/** 把多行文本压成一行摘要，避免表格单元格被换行撑高。 */
func cellOneLineText(text: String): String {
    let out = ArrayList<Rune>()
    for (r in text.toRuneArray()) {
        if (r == r'\n') {
            out.add(r'\\')
            out.add(r'n')
        } else if (r != r'\r') {
            out.add(r)
        }
    }
    return String(out.toArray())
}

/** 值是否值得给「查看结构」入口：文本证据不足时也给，反正能看十六进制。 */
public func cellHasStructure(text: String): Bool {
    let runes = text.toRuneArray()
    var start: Int64 = 0
    while (start < runes.size && (runes[start] == r' ' || runes[start] == r'\t' ||
        runes[start] == r'\n' || runes[start] == r'\r')) {
        start += 1
    }
    if (start >= runes.size) {
        return false
    }
    let head = runesToText(runes, start, runes.size)
    let headRunes = head.toRuneArray()
    if (headRunes[0] == r'{' || headRunes[0] == r'[') {
        return true
    }
    return containsAscii(head, "\":") || containsAscii(head, "):")
}

func containsAscii(text: String, needle: String): Bool {
    return runesIndexOf(text.toRuneArray(), needle.toRuneArray(), 0) >= 0
}

/** 摘要：结构化值显示类型和成员数，别把 300 字符 JSON 铺在表格里。 */
public func cellSummary(text: String): String {
    let runes = text.toRuneArray()
    var start: Int64 = 0
    while (start < runes.size && (runes[start] == r' ' || runes[start] == r'\t' ||
        runes[start] == r'\n' || runes[start] == r'\r')) {
        start += 1
    }
    if (start >= runes.size) {
        return tr("fmt.cell.empty")
    }
    let head = runesToText(runes, start, runes.size)
    let headRunes = head.toRuneArray()
    if (headRunes[0] == r'{' || headRunes[0] == r'[') {
        let parsed = parseJson(text)
        if (parsed.ok) {
            return if (headRunes[0] == r'{') {
                tf("fmt.cell.objectFields", [parsed.node.size().toString()])
            } else {
                tf("fmt.cell.arrayItems", [parsed.node.size().toString()])
            }
        }
    }
    return cellOneLineText(text)
}
