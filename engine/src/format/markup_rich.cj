package reddy_engine.format

import std.collection.ArrayList
import reddy_engine.i18n.tr
import reddy_engine.i18n.tf

/*
 * XML / JWT 的语法着色：和 JSON / YAML 一样输出 RichLine + 语义角色，
 * 交给值页的 Span 渲染，不引入 Web 组件、不执行外部内容。
 * XML 只做逐行词法着色（标签 / 属性 / 字符串 / 注释 / CDATA / 文本），
 * 不判断文档是否良构；JWT 解码头段与载荷后按 JSON 语法着色。
 */

/** XML 逐行扫描的跨行状态：注释与 CDATA 可能跨行。 */
class XmlScanState {
    var inComment: Bool = false
    var inCdata: Bool = false
}

func isXmlNameRune(ch: Rune): Bool {
    if ((ch >= r'a' && ch <= r'z') || (ch >= r'A' && ch <= r'Z') || (ch >= r'0' && ch <= r'9')) {
        return true
    }
    if (ch == r'_' || ch == r'-' || ch == r':' || ch == r'.') {
        return true
    }
    return Int64(UInt32(ch)) >= 128
}

func pushXmlSeg(parts: ArrayList<RichSegment>, runes: Array<Rune>, start: Int64, end: Int64,
    role: String): Unit {
    if (end <= start || start < 0) {
        return
    }
    let clippedEnd = if (end > runes.size) { runes.size } else { end }
    if (clippedEnd <= start) {
        return
    }
    parts.add(seg(runesToText(runes, start, clippedEnd), role))
}

/** 解析标签剩余部分：属性名 / `=` / 引号值 / 结束符，直到 `>`、`/>` 或 `?>`。 */
func scanXmlTagRest(parts: ArrayList<RichSegment>, runes: Array<Rune>, start: Int64,
    closing: Bool): Unit {
    var i: Int64 = start
    var afterEq = false
    while (i < runes.size) {
        let ch = runes[i]
        if (ch == r'>') {
            pushXmlSeg(parts, runes, i, i + 1, R_PUNCT)
            return
        }
        if (ch == r'?' && i + 1 < runes.size && runes[i + 1] == r'>') {
            pushXmlSeg(parts, runes, i, i + 2, R_PUNCT)
            return
        }
        if (ch == r'/' && i + 1 < runes.size && runes[i + 1] == r'>') {
            pushXmlSeg(parts, runes, i, i + 2, R_PUNCT)
            return
        }
        if (ch == r' ' || ch == r'\t' || ch == r'\r') {
            let wsStart = i
            while (i < runes.size && (runes[i] == r' ' || runes[i] == r'\t' || runes[i] == r'\r')) {
                i += 1
            }
            pushXmlSeg(parts, runes, wsStart, i, R_TEXT)
            continue
        }
        if (ch == r'=') {
            pushXmlSeg(parts, runes, i, i + 1, R_PUNCT)
            afterEq = true
            i += 1
            continue
        }
        if (ch == r'"' || ch == r'\'') {
            let endQuote = ch
            let valStart = i
            i += 1
            while (i < runes.size && runes[i] != endQuote) {
                i += 1
            }
            if (i < runes.size) {
                i += 1
            }
            pushXmlSeg(parts, runes, valStart, i, R_STRING)
            afterEq = false
            continue
        }
        // 属性名或未加引号的属性值：读到分隔符为止。
        let tokenStart = i
        while (i < runes.size && runes[i] != r'=' && runes[i] != r'>' && runes[i] != r' ' &&
            runes[i] != r'\t' && runes[i] != r'\r' && runes[i] != r'"' && runes[i] != r'\'' &&
            !(runes[i] == r'/' && i + 1 < runes.size && runes[i + 1] == r'>') &&
            !(runes[i] == r'?' && i + 1 < runes.size && runes[i + 1] == r'>')) {
            i += 1
        }
        if (i == tokenStart) {
            i += 1
            continue
        }
        let role = if (closing) { R_TEXT } else if (afterEq) { R_STRING } else { R_NUMBER }
        pushXmlSeg(parts, runes, tokenStart, i, role)
        afterEq = false
    }
}

/**
 * XML 富文本行：标签名、属性名、属性值、注释、CDATA、文本分角色着色。
 * 跨行的 `<!-- -->` 与 `<![CDATA[ ... ]]>` 用状态机续到下一行。
 */
public func xmlRichLines(xml: String, maxLines: Int64): Array<RichLine> {
    let raw = xml.split("\n")
    let lines = ArrayList<RichLine>()
    let limit = if (raw.size < maxLines - 1) { raw.size } else { maxLines - 1 }
    let state = XmlScanState()
    var lineNo: Int64 = 0
    while (lineNo < limit) {
        let source = if (runeCount(raw[lineNo]) > 4096) {
            runeSubstring(raw[lineNo], 0, 4096) + "…"
        } else {
            raw[lineNo]
        }
        let runes = source.toRuneArray()
        let parts = ArrayList<RichSegment>()
        var i: Int64 = 0
        while (i < runes.size) {
            if (state.inComment) {
                let end = runesIndexOf(runes, "-->".toRuneArray(), i)
                if (end < 0) {
                    pushXmlSeg(parts, runes, i, runes.size, R_COMMENT)
                    i = runes.size
                } else {
                    pushXmlSeg(parts, runes, i, end + 3, R_COMMENT)
                    i = end + 3
                    state.inComment = false
                }
                continue
            }
            if (state.inCdata) {
                let end = runesIndexOf(runes, "]]>".toRuneArray(), i)
                if (end < 0) {
                    pushXmlSeg(parts, runes, i, runes.size, R_STRING)
                    i = runes.size
                } else {
                    pushXmlSeg(parts, runes, i, end, R_STRING)
                    pushXmlSeg(parts, runes, end, end + 3, R_PUNCT)
                    i = end + 3
                    state.inCdata = false
                }
                continue
            }
            // 文本节点：直到下一个 '<'
            if (runes[i] != r'<') {
                let textStart = i
                while (i < runes.size && runes[i] != r'<') {
                    i += 1
                }
                pushXmlSeg(parts, runes, textStart, i, R_TEXT)
                continue
            }
            // 注释
            if (runesStartsWithAt(runes, i, "<!--".toRuneArray())) {
                let end = runesIndexOf(runes, "-->".toRuneArray(), i + 4)
                if (end < 0) {
                    pushXmlSeg(parts, runes, i, runes.size, R_COMMENT)
                    i = runes.size
                    state.inComment = true
                } else {
                    pushXmlSeg(parts, runes, i, end + 3, R_COMMENT)
                    i = end + 3
                }
                continue
            }
            // CDATA 起点
            if (runesStartsWithAt(runes, i, "<![CDATA[".toRuneArray())) {
                pushXmlSeg(parts, runes, i, i + 9, R_PUNCT)
                i += 9
                state.inCdata = true
                continue
            }
            // DOCTYPE / 其它声明：整段按注释色
            if (runesStartsWithAt(runes, i, "<!".toRuneArray())) {
                let end = runesIndexOf(runes, ">".toRuneArray(), i + 2)
                if (end < 0) {
                    pushXmlSeg(parts, runes, i, runes.size, R_COMMENT)
                    i = runes.size
                } else {
                    pushXmlSeg(parts, runes, i, end + 1, R_COMMENT)
                    i = end + 1
                }
                continue
            }
            // 处理指令 <?xml ... ?>
            if (runesStartsWithAt(runes, i, "<?".toRuneArray())) {
                pushXmlSeg(parts, runes, i, i + 2, R_PUNCT)
                i += 2
                let nameStart = i
                while (i < runes.size && isXmlNameRune(runes[i])) {
                    i += 1
                }
                pushXmlSeg(parts, runes, nameStart, i, R_KEY)
                scanXmlTagRest(parts, runes, i, false)
                i = runes.size
                continue
            }
            // 元素标签 <tag ...> 或 </tag>
            let closing = runesStartsWithAt(runes, i, "</".toRuneArray())
            if (closing) {
                pushXmlSeg(parts, runes, i, i + 2, R_PUNCT)
                i += 2
            } else {
                pushXmlSeg(parts, runes, i, i + 1, R_PUNCT)
                i += 1
            }
            let nameStart = i
            while (i < runes.size && isXmlNameRune(runes[i])) {
                i += 1
            }
            pushXmlSeg(parts, runes, nameStart, i, R_KEY)
            scanXmlTagRest(parts, runes, i, closing)
            i = runes.size
        }
        if (parts.size == 0) {
            parts.add(seg(" ", R_TEXT))
        }
        lines.add(RichLine(lineNo + 1, 0, "$xml-" + lineNo.toString(), Array<String>(), false, -1,
            parts.toArray()))
        lineNo += 1
    }
    if (raw.size > limit) {
        return numberLines(lines, maxLines)
    }
    return lines.toArray()
}

/** 把一个 JSON 文档的富文本行重新编号并加上路径前缀，便于拼进同一视图。 */
func appendJsonRich(out: ArrayList<RichLine>, node: JsonNode, prefix: String, maxLines: Int64): Unit {
    let jsonLines = jsonRichLines(node, maxLines)
    for (line in jsonLines) {
        let parents = ArrayList<String>()
        for (parent in line.parents) {
            parents.add(prefix + parent)
        }
        out.add(RichLine(out.size + 1, line.depth, prefix + line.path, parents.toArray(),
            line.collapsible, line.foldedCount, line.segments))
    }
}

func appendJwtLabel(out: ArrayList<RichLine>, title: String, role: String, hint: String): Unit {
    let parts = ArrayList<RichSegment>()
    parts.add(seg(title, role))
    if (runeCount(hint) > 0) {
        parts.add(seg("  " + hint, R_COMMENT))
    }
    out.add(RichLine(out.size + 1, 0, "$jwt-sec-" + out.size.toString(), Array<String>(), false, -1,
        parts.toArray()))
}

func appendJwtBlank(out: ArrayList<RichLine>): Unit {
    out.add(RichLine(out.size + 1, 0, "$jwt-blank-" + out.size.toString(), Array<String>(), false, -1,
        [seg(" ", R_TEXT)]))
}

/**
 * JWT 富文本行：头段与载荷分别解码后按 JSON 语法着色，签名单独一段。
 * 颜色分段：Header=accent / Payload=success / Signature=warn。
 */
public func jwtRichLines(token: String, jwt: JwtParts, maxLines: Int64): Array<RichLine> {
    let out = ArrayList<RichLine>()
    let segments = trimText(token).split(".")

    appendJwtLabel(out, "Header", R_KEY, tr("fmt.jwt.decoded"))
    let headerParsed = parseJson(jwt.header)
    if (headerParsed.ok && (headerParsed.top == J_OBJECT || headerParsed.top == J_ARRAY)) {
        appendJsonRich(out, headerParsed.node, "hdr:", maxLines)
    } else {
        out.add(RichLine(out.size + 1, 0, "$jwt-hdr-raw", Array<String>(), false, -1,
            [seg(jwt.header, R_TEXT)]))
    }

    appendJwtBlank(out)
    appendJwtLabel(out, "Payload", R_STRING, tr("fmt.jwt.decoded"))
    let payloadParsed = parseJson(jwt.payload)
    if (payloadParsed.ok && (payloadParsed.top == J_OBJECT || payloadParsed.top == J_ARRAY)) {
        appendJsonRich(out, payloadParsed.node, "pay:", maxLines)
    } else if (runeCount(jwt.payload) > 0) {
        out.add(RichLine(out.size + 1, 0, "$jwt-pay-raw", Array<String>(), false, -1,
            [seg(jwt.payload, R_TEXT)]))
    }

    appendJwtBlank(out)
    appendJwtLabel(out, "Signature", R_NUMBER, tr("fmt.jwt.unverified"))
    if (segments.size == 3) {
        out.add(RichLine(out.size + 1, 0, "$jwt-sig", Array<String>(), false, -1,
            [seg(segments[2], R_NUMBER)]))
    }
    if (out.size > maxLines - 1) {
        return numberLines(out, maxLines)
    }
    return out.toArray()
}
