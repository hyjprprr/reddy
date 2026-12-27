package reddy_engine.format

import std.collection.ArrayList

/**
 * FormatState 的跨语言序列化。
 *
 * 桥只传一条 JSON 文本，ArkTS 侧一次解析成整屏模型；不逐行跨界，
 * 也不在两侧各自维护一套字段拼装逻辑。字段名与 `Index.d.ts` 的
 * `CangjieFormat*` 声明一一对应。
 */

func jsonQuote(text: String): String {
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

func candidatesJson(items: Array<Candidate>): String {
    let parts = ArrayList<String>()
    for (item in items) {
        parts.add("{\"id\":" + jsonQuote(item.id) +
            ",\"label\":" + jsonQuote(item.label) +
            ",\"kind\":" + jsonQuote(item.kind) +
            ",\"confidence\":" + item.confidence.toString() +
            ",\"note\":" + jsonQuote(item.note) +
            ",\"bytes\":" + item.bytes.toString() +
            ",\"decoder\":" + (if (item.decoder) { "true" } else { "false" }) + "}")
    }
    return "[" + joinStrings(parts.toArray(), ",") + "]"
}

func stepsJson(items: Array<ChainStep>): String {
    let parts = ArrayList<String>()
    for (item in items) {
        parts.add("{\"id\":" + jsonQuote(item.id) +
            ",\"label\":" + jsonQuote(item.label) +
            ",\"note\":" + jsonQuote(item.note) +
            ",\"ok\":" + (if (item.ok) { "true" } else { "false" }) + "}")
    }
    return "[" + joinStrings(parts.toArray(), ",") + "]"
}

func failuresJson(items: Array<ChainFailure>): String {
    let parts = ArrayList<String>()
    for (item in items) {
        parts.add("{\"id\":" + jsonQuote(item.id) +
            ",\"label\":" + jsonQuote(item.label) +
            ",\"reason\":" + jsonQuote(item.reason) + "}")
    }
    return "[" + joinStrings(parts.toArray(), ",") + "]"
}

func rowsJson(items: Array<FormatRow>): String {
    let parts = ArrayList<String>()
    for (item in items) {
        parts.add("{\"id\":" + jsonQuote(item.id) +
            ",\"depth\":" + item.depth.toString() +
            ",\"label\":" + jsonQuote(item.label) +
            ",\"value\":" + jsonQuote(item.value) +
            ",\"kind\":" + jsonQuote(item.kind) + "}")
    }
    return "[" + joinStrings(parts.toArray(), ",") + "]"
}

func segmentsJson(items: Array<RichSegment>): String {
    let parts = ArrayList<String>()
    for (item in items) {
        parts.add("{\"text\":" + jsonQuote(item.text) +
            ",\"role\":" + jsonQuote(item.role) + "}")
    }
    return "[" + joinStrings(parts.toArray(), ",") + "]"
}

func parentsJson(items: Array<String>): String {
    let parts = ArrayList<String>()
    for (item in items) {
        parts.add(jsonQuote(item))
    }
    return "[" + joinStrings(parts.toArray(), ",") + "]"
}

func linesJson(items: Array<RichLine>): String {
    let parts = ArrayList<String>()
    for (item in items) {
        parts.add("{\"no\":" + item.no.toString() +
            ",\"depth\":" + item.depth.toString() +
            ",\"path\":" + jsonQuote(item.path) +
            ",\"parents\":" + parentsJson(item.parents) +
            ",\"collapsible\":" + (if (item.collapsible) { "true" } else { "false" }) +
            ",\"foldedCount\":" + item.foldedCount.toString() +
            ",\"segments\":" + segmentsJson(item.segments) + "}")
    }
    return "[" + joinStrings(parts.toArray(), ",") + "]"
}

public func formatStateToJson(state: FormatState): String {
    return "{\"key\":" + jsonQuote(state.key) +
        ",\"candidates\":" + candidatesJson(state.candidates) +
        ",\"viewCandidates\":" + candidatesJson(state.viewCandidates) +
        ",\"layer\":" + state.layer.toString() +
        ",\"steps\":" + stepsJson(state.steps) +
        ",\"failures\":" + failuresJson(state.failures) +
        ",\"format\":" + jsonQuote(state.format) +
        ",\"text\":" + jsonQuote(state.text) +
        ",\"rows\":" + rowsJson(state.rows) +
        ",\"lines\":" + linesJson(state.lines) +
        ",\"note\":" + jsonQuote(state.note) +
        ",\"total\":" + state.total.toString() +
        ",\"loaded\":" + state.loaded.toString() +
        ",\"truncated\":" + (if (state.truncated) { "true" } else { "false" }) +
        ",\"canLoadAll\":" + (if (state.canLoadAll) { "true" } else { "false" }) +
        ",\"hardBlocked\":" + (if (state.hardBlocked) { "true" } else { "false" }) +
        ",\"chainText\":" + jsonQuote(state.chainText) +
        ",\"depthCapped\":" + (if (state.depthCapped) { "true" } else { "false" }) +
        ",\"verdict\":" + jsonQuote(state.verdict) +
        ",\"detectedType\":" + jsonQuote(state.detectedType) + "}"
}
