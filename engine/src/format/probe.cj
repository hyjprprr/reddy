package reddy_engine.format

import reddy_engine.text.utf8Decode
import reddy_engine.i18n.tr
import reddy_engine.i18n.tf
import reddy_engine.text.hasInvalidUtf8
import std.collection.ArrayList
import std.sort.sort

/**
 * 探测管线。
 *
 * 输入只有值的头部字节（默认 ≤ 4 KB），输出一组按置信度排序的候选。
 * 三条约束贯穿全文件：
 *
 * 1) **不猜**。只有解析成功才给高置信度；解析失败仍列出候选但压到 0.3 以下，
 *    并写清失败原因。用户看到「JSON 40%」比看到「无效 JSON」更困惑。
 * 2) **兜底恒在**。任何输入都至少有十六进制视图，因此界面永远有东西可画。
 * 3) **只做只读判断**。这里不碰网络、不碰服务端，纯字节进纯候选出。
 */

/** 控制字符与非法 UTF-8 判定：与数据层的 `Detect.looksBinary` 同义，但本层不依赖 data 层。 */
public func looksBinary(bytes: Array<UInt8>): Bool {
    for (b in bytes) {
        let v = Int64(b)
        if (v == 0 || v < 9 || (v > 13 && v < 32) || v == 127) {
            return true
        }
    }
    return hasInvalidUtf8(bytes)
}

func rankOf(kind: String): Int64 {
    if (kind == KIND_STRUCT) {
        return 0
    }
    if (kind == KIND_ENCODED) {
        return 1
    }
    if (kind == KIND_BINARY) {
        return 2
    }
    if (kind == KIND_TEXT) {
        return 3
    }
    return 4
}

func stripBom(text: String): String {
    let runes = text.toRuneArray()
    if (runes.size > 0 && UInt32(runes[0]) == 0xFEFF) {
        return runesToText(runes, 1, runes.size)
    }
    return text
}

func candidateOrder(a: Candidate, b: Candidate): Ordering {
    if (a.confidence != b.confidence) {
        if (a.confidence > b.confidence) {
            return Ordering.LT
        }
        return Ordering.GT
    }
    let ra = rankOf(a.kind)
    let rb = rankOf(b.kind)
    if (ra < rb) {
        return Ordering.LT
    }
    if (ra > rb) {
        return Ordering.GT
    }
    return Ordering.EQ
}

public class ProbePipeline {
    /**
     * @param bytes 值头部字节（可能被 `probeBytes` 截断）
     * @param truncated 头部是否被截断。截断会显著降低结构化解析的可信度：
     *        一个被切断的 JSON 一定解析失败，不能因此断定「它不是 JSON」。
     */
    public func probe(bytes: Array<UInt8>, truncated: Bool): Array<Candidate> {
        var candidates = ArrayList<Candidate>()
        if (bytes.size == 0) {
            let empty = Candidate(F_HEX, "HEX", KIND_FALLBACK, 0.0)
            empty.note = tr("fmt.probe.empty")
            candidates.add(empty)
            return candidates.toArray()
        }

        let magic = magicId(bytes)
        let binary = looksBinary(bytes)
        let text = if (binary) { "" } else { utf8Decode(bytes) }
        // 有些客户端会把 BOM 一起写进去；不剥掉的话 `{` 前面多一个不可见字符，JSON 就被判成文本
        let trimmed = trimText(stripBom(text))

        // ---- 魔数：命中即高置信度，且不再对二进制内容做文本类猜测 ----
        if (magic == M_GZIP || magic == M_ZLIB) {
            let candidate = Candidate(magic, magicLabel(magic), KIND_ENCODED,
                if (magic == M_GZIP) { 0.99 } else { 0.92 })
            candidate.note = tf("fmt.probe.magic", [hexPreview(bytes, 4)])
            candidate.decoder = true
            candidates.add(candidate)
        } else if (magic == M_PNG || magic == M_JPEG || magic == M_PDF) {
            let candidate = Candidate(magic, magicLabel(magic), KIND_BINARY, 1.0)
            candidate.note = tf("fmt.probe.magicHex", [hexPreview(bytes, 8)])
            candidates.add(candidate)
        }

        if (!binary && runeCount(trimmed) > 0) {
            if (magic.size == 0) {
                this.probeText(trimmed, bytes, truncated, candidates)
            }
        }

        if (magic.size == 0) {
            if (binary) {
                let bin = Candidate(F_BINARY, tr("fmt.view.binary"), KIND_BINARY, 0.55)
                bin.note = tr("fmt.probe.binaryNote")
                candidates.add(bin)
            } else {
                let plain = Candidate(F_TEXT, tr("value.format.text"), KIND_TEXT, 0.5)
                plain.note = tr("fmt.probe.textNote")
                candidates.add(plain)
            }
        }

        let hex = Candidate(F_HEX, "HEX", KIND_FALLBACK, 0.05)
        hex.note = tf("fmt.probe.showBytes", [bytes.size.toString()])
        candidates.add(hex)

        let arr = candidates.toArray()
        sort(arr, by: candidateOrder, stable: true, descending: false)
        return arr
    }

    /** 文本类信号。顺序有意为之：结构化格式先判，轻量识别其次，base64 最后。 */
    private func probeText(trimmed: String, bytes: Array<UInt8>, truncated: Bool,
        candidates: ArrayList<Candidate>): Unit {
        let runes = trimmed.toRuneArray()
        let head = runes[0]

        if (head == r'{' || head == r'[') {
            let parsed = parseJson(trimmed)
            let candidate = Candidate(F_JSON, "JSON", KIND_STRUCT, 0.0)
            if (parsed.ok) {
                candidate.confidence = 0.98
                candidate.note = if (parsed.top == J_OBJECT) {
                    tf("fmt.probe.jsonParsedObj", [parsed.node.size().toString()])
                } else {
                    tf("fmt.probe.jsonParsedArr", [parsed.node.size().toString()])
                }
                candidate.bytes = bytes.size
            } else {
                // 严格 JSON 失败时再试 JSON5：注释 / 单引号 / 无引号键 / 尾逗号
                let j5 = parseJson5(trimmed)
                if (j5.ok && (j5.top == J_OBJECT || j5.top == J_ARRAY)) {
                    candidate.confidence = 0.97
                    candidate.note = (if (json5HasComments(trimmed)) { tr("fmt.probe.json5Prefix") } else { tr("fmt.probe.json5PlainPrefix") }) +
                        (if (j5.top == J_OBJECT) {
                            tf("fmt.json.objectFields", [j5.node.size().toString()])
                        } else {
                            tf("fmt.json.arrayItems", [j5.node.size().toString()])
                        })
                    candidate.bytes = bytes.size
                } else {
                    candidate.confidence = 0.3
                    candidate.note = (if (truncated) { tr("fmt.probe.truncatedHead") } else { "" }) + tf("fmt.probe.parseFailed", [parsed.error])
                }
            }
            candidates.add(candidate)
        } else if (head == r'"') {
            // 值整体被写成 JSON 字符串字面量：`"{\"a\":1}"`。
            // 客户端常把对象 JSON.stringify 后再存进 string 键，字节以 `"` 开头，
            // 上面按 `{`/`[` 判定的分支进不来，界面就只剩「文本」。
            // 解开这一层，只有解出来仍是合法对象/数组才认；`"hello"` 不会被误判。
            let unwrappedOpt = unwrapJsonString(trimmed)
            if (unwrappedOpt.isSome()) {
                let unwrapped = unwrappedOpt.getOrThrow()
                let candidate = Candidate(F_JSON, "JSON", KIND_STRUCT, 0.96)
                candidate.note = tr("fmt.probe.jsonStringUnwrap") + (if (unwrapped.top == J_OBJECT) {
                    tf("fmt.json.objectFields", [unwrapped.node.size().toString()])
                } else {
                    tf("fmt.json.arrayItems", [unwrapped.node.size().toString()])
                })
                candidate.bytes = bytes.size
                candidates.add(candidate)
            }
        }

        if (head == r'<') {
            let check = checkXml(trimmed)
            let candidate = Candidate(F_XML, "XML", KIND_STRUCT, 0.0)
            if (check.ok) {
                candidate.confidence = check.confidence
                candidate.note = tf("fmt.probe.xmlRoot", [check.root, check.elements.toString()])
            } else {
                candidate.confidence = 0.25
                candidate.note = (if (truncated) { tr("fmt.probe.truncatedHead") } else { "" }) + tf("fmt.probe.incomplete", [check.error])
            }
            candidates.add(candidate)
        }

        // YAML：JSON / XML / 引号字符串之外的块映射、块序列。
        // 只认能转成对象/数组的文档，`hello` 这类标量不会被误判成 YAML。
        if (head != r'{' && head != r'[' && head != r'<' && head != r'"') {
            if (containsAscii(trimmed, "\n") || containsAscii(trimmed, ": ")) {
                let asJson = yamlTextToJson(trimmed)
                if (runeCount(asJson) > 0) {
                    let parsed = parseJson(asJson)
                    if (parsed.ok && (parsed.top == J_OBJECT || parsed.top == J_ARRAY)) {
                        let candidate = Candidate(F_YAML, "YAML", KIND_STRUCT, 0.9)
                        candidate.note = if (parsed.top == J_OBJECT) {
                            tf("fmt.probe.jsonParsedObj", [parsed.node.size().toString()])
                        } else {
                            tf("fmt.probe.jsonParsedArr", [parsed.node.size().toString()])
                        }
                        candidate.bytes = bytes.size
                        candidates.add(candidate)
                    }
                }
            }
        }

        let jwt = inspectJwt(trimmed)
        if (jwt.valid) {
            let candidate = Candidate(F_JWT, "JWT", KIND_STRUCT, 0.95)
            candidate.note = jwt.note
            candidate.bytes = bytes.size
            candidates.add(candidate)
        }

        if (isUrl(trimmed)) {
            let candidate = Candidate(F_URL, "URL", KIND_TEXT, 0.9)
            candidate.note = tf("fmt.probe.singleLink", [runeCount(trimmed).toString()])
            candidates.add(candidate)
        }

        let stamp = timestampNote(trimmed)
        if (stamp.size > 0) {
            let candidate = Candidate(F_TIMESTAMP, tr("fmt.probe.timestamp"), KIND_TEXT, 0.85)
            candidate.note = stamp
            candidates.add(candidate)
        }

        if (isBase64Text(trimmed, false)) {
            this.probeBase64(trimmed, candidates)
        }
    }

    /**
     * base64 判定。
     *
     * 字符集合法只说明「可能是 base64」——`test`、`aaaa` 这类普通单词同样合法。
     * 因此必须解码后看内容：解出已知魔数或可读文本才算数，
     * 解出随机二进制则只列候选、不判定，避免把短单词误标成编码数据。
     */
    private func probeBase64(trimmed: String, candidates: ArrayList<Candidate>): Unit {
        let decoded = base64Decode(trimmed)
        if (!decoded.ok || decoded.bytes.size == 0) {
            return
        }
        let candidate = Candidate(F_BASE64, "Base64", KIND_ENCODED, 0.0)
        candidate.bytes = decoded.bytes.size
        candidate.decoder = true
        let innerMagic = magicId(decoded.bytes)
        if (innerMagic.size > 0) {
            candidate.confidence = 0.9
            candidate.note = tf("fmt.probe.decodedMagic", [magicLabel(innerMagic), decoded.bytes.size.toString()])
            candidates.add(candidate)
            return
        }
        if (!looksBinary(decoded.bytes) && printableRatio(decoded.bytes) >= 0.9) {
            let inner = trimText(utf8Decode(decoded.bytes))
            candidate.confidence = 0.78
            candidate.note = tf("fmt.probe.decodedBytes", [decoded.bytes.size.toString(),
                if (inner.startsWith("{") || inner.startsWith("[")) { tr("fmt.probe.looksLikeJson") } else { tr("fmt.probe.decodedText") }])
            candidates.add(candidate)
            return
        }
        candidate.confidence = 0.3
        candidate.note = tr("fmt.probe.notText")
        candidates.add(candidate)
    }
}

/**
 * 候选栏的展示顺序：文本固定在最前，其余保持探测顺序。
 *
 * 只用于界面排列，不参与判定——`bestCandidate` 仍取第一个候选，
 * 所以「判定为 JSON（96%）」不会因为把文本挪到前面就退化成文本。
 * 用户要的是「默认看文本、JSON 是一个可点入口」，文本排在第一个
 * 正好对应这个预期；十六进制兜底天然留在最后。
 */
public func displayOrder(candidates: Array<Candidate>): Array<Candidate> {
    let ordered = ArrayList<Candidate>()
    for (c in candidates) {
        if (c.id == F_TEXT) {
            ordered.add(c)
        }
    }
    for (c in candidates) {
        if (c.id != F_TEXT) {
            ordered.add(c)
        }
    }
    return ordered.toArray()
}

/** 最高置信度的候选；空输入时返回兜底项。 */
public func bestCandidate(candidates: Array<Candidate>): Candidate {
    if (candidates.size == 0) {
        return Candidate(F_HEX, "HEX", KIND_FALLBACK, 0.0)
    }
    return candidates[0]
}

/** 是否有候选过了置信度线。 */
public func hasVerdict(candidates: Array<Candidate>): Bool {
    for (c in candidates) {
        if (c.confident() && c.kind != KIND_FALLBACK) {
            return true
        }
    }
    return false
}

/** 提示条文案：`判定为 JSON（98%）`，没有结论时返回空串。 */
public func verdictText(candidates: Array<Candidate>): String {
    if (candidates.size == 0) {
        return ""
    }
    let best = candidates[0]
    if (best.kind == KIND_FALLBACK || !best.confident()) {
        return ""
    }
    return tf("fmt.probe.verdict", [best.label, Int64(best.confidence * 100.0 + 0.5).toString()])
}
