package reddy_engine.format

import std.collection.ArrayList
import reddy_engine.i18n.tr
import reddy_engine.i18n.tf
import reddy_engine.text.utf8Decode

/**
 * 格式化控制器：把「读字节 → 探测 → 解码链路 → 渲染」串起来，并保证切换视图不发命令。
 *
 * 关键点是**字节只读一次，之后所有切换都是本地重渲染**。用户在同一份内容上
 * 来回点「文本 / JSON / 十六进制」时，服务端不应该看到任何命令。
 *
 * 另一点是**探测只取 4 KB，展示取 64 KB**：两个上限各管一件事，
 * 前者决定「我认为它是什么」，后者决定「给你看多少」。
 */
public func isKnownFormat(id: String): Bool {
    for (known in KNOWN_FORMATS) {
        if (known == id) {
            return true
        }
    }
    return false
}

/**
 * 键前缀：截到最后一个 `:` 或 `/`（含分隔符）。
 * `cache:page:home` → `cache:page:`；没有分隔符时返回空串（不提供前缀记忆）。
 */
public func prefixOfKey(key: String): String {
    let runes = key.toRuneArray()
    var i = runes.size - 1
    while (i >= 0) {
        if (runes[i] == r':' || runes[i] == r'/') {
            return runesToText(runes, 0, i + 1)
        }
        i -= 1
    }
    return ""
}

func appendNote(existing: String, addition: String): String {
    if (runeCount(addition) == 0) {
        return existing
    }
    if (runeCount(existing) == 0) {
        return addition
    }
    if (runeIndexText(existing, addition) >= 0) {
        return existing
    }
    return existing + "\n" + addition
}

func runeIndexText(text: String, needle: String): Int64 {
    return runesIndexOf(text.toRuneArray(), needle.toRuneArray(), 0)
}

func oneLineText(text: String): String {
    let flat = joinStrings(text.split("\n"), " ")
    if (runeCount(flat) > 120) {
        return runeSubstring(flat, 0, 120) + "…"
    }
    return flat
}

/** JWT 载荷展开成行：声明名 + 值，嵌套对象继续下钻。 */
func jwtRows(payloadText: String): Array<FormatRow> {
    let parsed = parseJson(payloadText)
    if (!parsed.ok) {
        return [FormatRow("payload", 0, tr("fmt.row.payload"), oneLineText(payloadText), "string")]
    }
    let node = parsed.node
    if (node.kind != J_OBJECT && node.kind != J_ARRAY) {
        return [FormatRow("payload", 0, tr("fmt.row.payload"), payloadText, node.kind)]
    }
    return flattenJson(node, 500)
}

func limitedBytes(bytes: Array<UInt8>, maxBytes: Int64): Array<UInt8> {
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

public class FormatController {
    private let reader: ValueSourceReader
    private let limits: FormatLimits
    private let prefs: ViewPreferences
    private let pipeline = ProbePipeline()
    private var state: FormatState = FormatState()
    /** 当前展示层的字节；切换视图只读它，不再访问网络。 */
    private var layerBytes: Array<UInt8> = Array<UInt8>()
    private var key: String = ""
    /** 打开/加载时算出的基础提示（判定、截断、解码失败），每次渲染从这里重新拼。 */
    private var baseNote: String = ""
    /** 全局显示偏好：时间格式与二进制渲染方式；切换后只本地重渲染。 */
    private var display: DisplayPreferences = DisplayPreferences()

    public init(source: FormatSource, limits: FormatLimits, prefs: ViewPreferences) {
        this.reader = ValueSourceReader(source, limits)
        this.limits = limits
        this.prefs = prefs
    }

    /**
     * 打开一个键。
     *
     * @param key 键名
     * @param override 用户刚刚手动选择的格式；空串表示按「记忆 → 探测结论」决定
     */
    public func open(key: String, override: String): FormatState {
        this.key = key
        let head = this.reader.head(key)
        if (runeCount(head.error) > 0) {
            let failed = FormatState()
            failed.key = key
            failed.note = head.error
            failed.steps = [ChainStep("raw", tr("value.format.text"), Array<UInt8>())]
            this.state = failed
            this.baseNote = head.error
            return failed
        }

        // 探测严格只用头部：这里传入的 truncated 会写进提示，解释「为什么判定不完整」
        let probeCandidates = this.pipeline.probe(head.bytes, head.truncated)

        // 展示字节：值不超过探测上限时两者同一份，省掉一次往返
        var displayBytes = head.bytes
        if (head.total > head.bytes.size) {
            let displayChunk = this.reader.slice(key, this.limits.viewBytes)
            if (runeCount(displayChunk.error) == 0) {
                displayBytes = displayChunk.bytes
            }
        }

        // 压缩数据必须整段解码；超过解码上限就只展示不解码，并说明原因
        let top = bestCandidate(probeCandidates)
        var decodeBytes = displayBytes
        var needsFullForDecode = false
        if ((top.id == F_GZIP || top.id == F_ZLIB) && head.total > displayBytes.size) {
            if (head.total <= this.limits.maxDecodeBytes) {
                let progress = LoadProgress()
                let whole = this.reader.full(key, progress)
                if (runeCount(whole.error) == 0) {
                    decodeBytes = whole.bytes
                }
            } else {
                needsFullForDecode = true
            }
        }

        let chain = DecodeChain(this.limits.maxDecodeDepth, this.limits.maxDecodeBytes).run(decodeBytes)

        let state = FormatState()
        state.key = key
        // 展示字节通常是 64 KB：判定用它而不是 4 KB 探测样本，
        // 否则一个 8 KB 的 JSON 会因为「只看了 4 KB」被判成解析失败
        state.candidates = this.pipeline.probe(decodeBytes, head.total > decodeBytes.size)
        state.viewCandidates = displayOrder(state.candidates)
        state.steps = chain.steps
        state.failures = chain.failures
        state.depthCapped = chain.depthCapped
        state.total = head.total
        state.loaded = displayBytes.size

        let policy = planLoad(head.total, this.limits)
        state.truncated = head.total > displayBytes.size
        state.canLoadAll = state.truncated && policy.allowAll
        state.hardBlocked = !policy.allowAll

        let notes = ArrayList<String>()
        let verdict = verdictText(state.candidates)
        if (runeCount(verdict) > 0) {
            notes.add(verdict)
        }
        if (state.truncated && runeCount(policy.hint) > 0) {
            notes.add(policy.hint)
        }
        if (needsFullForDecode) {
            notes.add(tf("fmt.note.compressedLimit", [formatBytes(head.total)]))
        }
        if (head.truncated && head.total > head.bytes.size && head.bytes.size > 0) {
            notes.add(tf("fmt.note.probeLimit", [formatBytes(head.bytes.size)]))
        }
        for (failure in chain.failures) {
            notes.add(tf("fmt.cell.unavailable", [failure.label, failure.reason]))
        }
        if (chain.depthCapped) {
            notes.add(depthHint(this.limits.maxDecodeDepth))
        }
        state.note = joinStrings(notes.toArray(), "\n")
        state.verdict = verdict
        // 顶部类型 chip：只认最后一层字节的结论，且只接受结构化类型
        let typeBest = bestCandidate(this.pipeline.probe(state.steps[state.steps.size - 1].bytes, false))
        state.detectedType = if (typeBest.confident() && typeBest.kind == KIND_STRUCT) {
            typeBest.id
        } else {
            ""
        }
        state.chainText = this.chainTextOf(state.steps)
        this.baseNote = state.note

        this.state = state
        // 初始视图要按「链路最后一层的字节」决定
        let lastBytes = state.steps[state.steps.size - 1].bytes
        let lastCandidates = this.pipeline.probe(lastBytes, false)
        let remembered = if (runeCount(override) > 0) {
            override
        } else {
            this.prefs.resolve(key)
        }
        let chosen = runeCount(remembered) > 0 && isKnownFormat(remembered) && this.suitable(remembered, lastCandidates)
        var initial = if (chosen) {
            remembered
        } else {
            this.pickFormat("", lastCandidates)
        }
        // 原始字节本身就是 JSON 时，识别只用来「挂徽章 + 给一个 JSON 入口」，默认仍显示原文
        if (!chosen && initial == F_JSON && state.steps.size == 1) {
            initial = F_TEXT
        }
        return this.render(initial, state.steps.size - 1)
    }

    /** 用户切换格式：只改本地渲染，不发命令。 */
    public func switchTo(formatId: String): FormatState {
        return this.render(formatId, this.state.layer)
    }

    /** 更新显示偏好（时间/二进制），并立即按当前格式重渲染。 */
    public func setDisplay(prefs: DisplayPreferences): FormatState {
        this.display = prefs
        return this.render(this.state.format, this.state.layer)
    }

    /** 用户切到链路某一层：同样只读本地字节。 */
    public func selectLayer(layer: Int64): FormatState {
        let safe = if (layer < 0) {
            0
        } else if (layer >= this.state.steps.size) {
            this.state.steps.size - 1
        } else {
            layer
        }
        let candidates = this.pipeline.probe(this.state.steps[safe].bytes, false)
        var format = this.state.format
        if (!this.suitable(format, candidates)) {
            // 上一层是 JSON、这一层是 gzip 字节时，继续用 JSON 视图只会显示「解析失败」
            format = this.pickFormat("", candidates)
        }
        return this.render(format, safe)
    }

    /**
     * 该格式在这一层是否有意义。
     *
     * 只有文本与十六进制是「任何字节都能看」的视图；其余格式都要求这一层确实
     * 有对应候选。否则从 JSON 层切到 gzip 字节层时，界面会继续用 JSON 视图
     * 显示一段压缩数据，用户看到的是「解析失败」，而不是「这是压缩数据」。
     */
    private func suitable(format: String, candidates: Array<Candidate>): Bool {
        if (format == F_TEXT || format == F_HEX) {
            return true
        }
        for (candidate in candidates) {
            if (candidate.id == format) {
                return true
            }
        }
        return false
    }

    /** 记住当前格式。`scope` 为 `prefix` 时记到键前缀上。 */
    public func remember(scope: String): String {
        let format = this.state.format
        if (scope == "prefix") {
            let prefix = prefixOfKey(this.key)
            if (runeCount(prefix) == 0) {
                return tr("fmt.pref.noSeparator")
            }
            this.prefs.rememberPrefix(prefix, format)
            return tf("fmt.pref.rememberedPrefix", [prefix, format])
        }
        this.prefs.rememberKey(this.key, format)
        return tf("fmt.pref.rememberedKey", [format])
    }

    /**
     * 全量加载：用于截断提示里的「加载全部」。
     * 重新对完整字节跑一遍链路——半截的 base64 解出来的东西不能当作最终内容。
     */
    public func loadAll(progress: LoadProgress): FormatState {
        let chunk = this.reader.full(this.key, progress)
        if (runeCount(chunk.error) > 0) {
            this.state.note = appendNote(this.state.note, chunk.error)
            return this.state
        }
        let chain = DecodeChain(this.limits.maxDecodeDepth, this.limits.maxDecodeBytes).run(chunk.bytes)
        let state = FormatState()
        state.key = this.key
        state.candidates = this.pipeline.probe(chunk.bytes, false)
        state.viewCandidates = displayOrder(state.candidates)
        state.steps = chain.steps
        state.failures = chain.failures
        state.depthCapped = chain.depthCapped
        state.total = chunk.total
        state.loaded = chunk.bytes.size
        state.truncated = false
        state.canLoadAll = false
        state.verdict = verdictText(state.candidates)
        let notes = ArrayList<String>()
        if (runeCount(state.verdict) > 0) {
            notes.add(state.verdict)
        }
        notes.add(tf("fmt.note.loadedAll", [formatBytes(chunk.bytes.size)]))
        for (failure in chain.failures) {
            notes.add(tf("fmt.cell.unavailable", [failure.label, failure.reason]))
        }
        if (chain.depthCapped) {
            notes.add(depthHint(this.limits.maxDecodeDepth))
        }
        state.note = joinStrings(notes.toArray(), "\n")
        let typeBest = bestCandidate(this.pipeline.probe(state.steps[state.steps.size - 1].bytes, false))
        state.detectedType = if (typeBest.confident() && typeBest.kind == KIND_STRUCT) {
            typeBest.id
        } else {
            ""
        }
        state.chainText = this.chainTextOf(state.steps)
        this.baseNote = state.note
        this.state = state
        return this.render(this.state.format, state.steps.size - 1)
    }

    public func current(): FormatState {
        return this.state
    }

    /** 当前层可用的候选；界面据此渲染格式切换条。 */
    public func availableFormats(): Array<Candidate> {
        return this.pipeline.probe(this.layerBytes, false)
    }

    /**
     * 链路摘要：`文本 → base64 → gzip → JSON`。
     * 最后一环是「最后一层解出来是什么」，而不是又一次解码——它是链路的目的，不是链路的一步。
     */
    private func chainTextOf(steps: Array<ChainStep>): String {
        let parts = ArrayList<String>()
        var i: Int64 = 0
        while (i < steps.size) {
            parts.add(if (i == 0) {
                tr("value.format.text")
            } else {
                stepShortName(steps[i].id)
            })
            i += 1
        }
        if (steps.size > 0) {
            let best = bestCandidate(this.pipeline.probe(steps[steps.size - 1].bytes, false))
            if (best.kind != KIND_FALLBACK && best.confident()) {
                parts.add(best.label)
            }
        }
        return joinStrings(parts.toArray(), " → ")
    }

    private func pickFormat(remembered: String, candidates: Array<Candidate>): String {
        if (runeCount(remembered) > 0 && isKnownFormat(remembered)) {
            return remembered
        }
        let best = bestCandidate(candidates)
        if (best.kind == KIND_FALLBACK) {
            return F_TEXT
        }
        if (!best.confident()) {
            return if (best.id == F_BINARY) {
                F_HEX
            } else {
                F_TEXT
            }
        }
        // 结构化类型只做「探测结论 + 可选视图」：默认仍展示原文，
        // 用户主动切到 JSON / YAML 才按对应格式排版与着色。
        if (best.id == F_JSON || best.id == F_YAML) {
            return F_TEXT
        }
        return best.id
    }

    /** 渲染指定层的指定格式。所有分支都从 `steps[layer].bytes` 出发。 */
    private func render(formatId: String, layer: Int64): FormatState {
        let state = this.state
        if (state.steps.size == 0) {
            // 读取失败的键没有链路；补一层空字节，视图仍然可用而不是直接崩在这里
            state.steps = [ChainStep("raw", tr("value.format.text"), Array<UInt8>())]
        }
        let safeLayer = if (layer < 0) {
            0
        } else if (layer >= state.steps.size) {
            state.steps.size - 1
        } else {
            layer
        }
        let step = state.steps[safeLayer]
        this.layerBytes = step.bytes
        state.layer = safeLayer
        state.format = if (isKnownFormat(formatId)) {
            formatId
        } else {
            F_HEX
        }
        state.text = ""
        state.rows = Array<FormatRow>()
        state.lines = Array<RichLine>()
        state.note = this.baseNote

        let viewLimit = this.limits.viewBytes
        let limited = limitedBytes(step.bytes, viewLimit)

        if (state.format == F_HEX || state.format == F_PNG || state.format == F_JPEG || state.format == F_PDF ||
            state.format == F_GZIP || state.format == F_ZLIB) {
            state.text = hexDump(limited, viewLimit)
            if (state.format == F_PNG || state.format == F_JPEG || state.format == F_PDF) {
                state.note = appendNote(state.note, tr("fmt.note.imageNotDecoded"))
            }
            return state
        }

        if (state.format == F_BINARY) {
            state.text = if (this.display.printableBinary()) {
                printableDump(limited, viewLimit)
            } else {
                binaryDump(limited, viewLimit)
            }
            return state
        }

        if (state.format == F_BASE64) {
            state.text = base64Encode(limited, true)
            return state
        }

        if (state.format == F_JSON) {
            let text = utf8Decode(limited)
            // 值可能是被 JSON.stringify 两遍的字符串字面量：`"{\"a\":1}"`
            let unwrapped = unwrapJsonString(text)
            var parsed = match (unwrapped) {
                case Some(found) => found
                case None => parseJson(text)
            }
            let textIsJson = runeCount(text) > 0 && (text.toRuneArray()[0] == r'{' || text.toRuneArray()[0] == r'[')
            if (!parsed.ok || (parsed.top != J_OBJECT && parsed.top != J_ARRAY)) {
                // JSON5：注释 / 单引号 / 无引号键 / 尾逗号。带注释时直接对原文高亮，
                // 从结构上保证注释原样可见，而不是解析成树后丢掉。
                let j5 = parseJson5(text)
                if (j5.ok && (j5.top == J_OBJECT || j5.top == J_ARRAY)) {
                    state.text = text
                    state.rows = flattenJson(j5.node, 2000)
                    state.lines = json5RichLines(text, 2000)
                    state.note = appendNote(state.note,
                        (if (json5HasComments(text)) { tr("fmt.json5.withComments") } else { tr("fmt.json5.plain") }) + tr("fmt.json.comma") +
                        (if (j5.top == J_OBJECT) {
                            tf("fmt.json.objectFields", [j5.node.size().toString()])
                        } else {
                            tf("fmt.json.arrayItems", [j5.node.size().toString()])
                        }))
                    return state
                }
                // 源值是 YAML 时先转成标准 JSON，再复用同一套树渲染，不显示报错
                let asJson = yamlTextToJson(text)
                if (runeCount(asJson) > 0) {
                    let fromYaml = parseJson(asJson)
                    if (fromYaml.ok && (fromYaml.top == J_OBJECT || fromYaml.top == J_ARRAY)) {
                        parsed = fromYaml
                        // YAML 带注释时把注释搬到 JSON，改走原文高亮保住注释
                        if (yamlHasComments(text)) {
                            let withComments = injectKeyComments(asJson, false,
                                collectKeyComments(text, true))
                            state.text = withComments
                            state.rows = flattenJson(fromYaml.node, 2000)
                            state.lines = json5RichLines(withComments, 2000)
                            state.note = appendNote(state.note,
                                tf("fmt.yaml.toJsonComments", [fromYaml.node.size().toString()]))
                            return state
                        }
                    }
                }
            }
            if (parsed.ok && (parsed.top == J_OBJECT || parsed.top == J_ARRAY)) {
                // 与 hash 单元格的 JSON 视图同源：带行号、缩进、折叠点与语义分色
                state.rows = flattenJson(parsed.node, 2000)
                state.lines = jsonRichLines(parsed.node, 2000)
                let yamlConverted = !textIsJson
                state.note = appendNote(state.note,
                    (if (unwrapped.isSome()) {
                        tr("fmt.json.stringUnwrap")
                    } else {
                        ""
                    }) + (if (yamlConverted) {
                        tr("fmt.yaml.toJsonComma")
                    } else {
                        ""
                    }) + tf("fmt.json.treeTop", [parsed.node.size().toString()]))
            } else {
                state.text = text
                state.note = appendNote(state.note, tf("fmt.json.notDisplayable", [if (parsed.ok) {
                    tr("fmt.json.topNotObjArr")
                } else {
                    parsed.error
                }]))
            }
            return state
        }

        if (state.format == F_YAML) {
            let text = utf8Decode(limited)
            let parsed = parseJson(text)
            if (parsed.ok && (parsed.top == J_OBJECT || parsed.top == J_ARRAY)) {
                let yaml = jsonNodeToYaml(parsed.node)
                if (runeCount(yaml) > 0) {
                    state.text = yaml
                    state.lines = yamlRichLines(yaml, 2000)
                    state.note = appendNote(state.note, tr("fmt.json.toYaml"))
                } else {
                    state.text = text
                    state.lines = yamlRichLines(text, 2000)
                    state.note = appendNote(state.note, tr("fmt.json.toYamlFail"))
                }
                return state
            }
            // JSON5（含注释）：转成 YAML 时把注释搬过去，避免切视图后注释消失。
            let j5 = parseJson5(text)
            if (j5.ok && (j5.top == J_OBJECT || j5.top == J_ARRAY)) {
                let yaml = jsonNodeToYaml(j5.node)
                if (runeCount(yaml) > 0) {
                    let withComments = if (json5HasComments(text)) {
                        injectKeyComments(yaml, true, collectKeyComments(text, false))
                    } else {
                        yaml
                    }
                    state.text = withComments
                    state.lines = yamlRichLines(withComments, 2000)
                    state.note = appendNote(state.note, if (json5HasComments(text)) {
                        tr("fmt.json5.toYamlComments")
                    } else {
                        tr("fmt.json5.toYaml")
                    })
                    return state
                }
            }
            state.text = text
            state.lines = yamlRichLines(text, 2000)
            state.note = appendNote(state.note, tr("fmt.yaml.raw"))
            return state
        }

        if (state.format == F_JWT) {
            let jwt = inspectJwt(utf8Decode(limited))
            if (jwt.valid) {
                state.rows = jwtRows(jwt.payload)
                state.lines = jwtRichLines(utf8Decode(limited), jwt, 2000)
                state.note = appendNote(state.note, tf("fmt.jwt.header", [oneLineText(jwt.header)]))
            } else {
                state.text = utf8Decode(limited)
                state.lines = textRichLines(state.text, 2000)
                state.note = appendNote(state.note, tr("fmt.jwt.notThreeParts"))
            }
            return state
        }

        // 文本 / XML / URL / 时间戳：原样显示，附上识别依据
        state.text = utf8Decode(limited)
        // 文本视图也给行号，和 JSON/YAML 视图保持同一种阅读节奏；
        // XML 走标签/属性/字符串/注释着色，其余仍是单色文本。
        if (state.format == F_XML) {
            state.lines = xmlRichLines(state.text, 2000)
        } else {
            state.lines = textRichLines(state.text, 2000)
        }
        let best = bestCandidate(state.candidates)
        if (state.format == F_URL) {
            state.note = appendNote(state.note, tr("fmt.singleLink"))
        } else if (state.format == F_TIMESTAMP) {
            let stamp = describeEpoch(utf8Decode(limited), this.display.timeMode, this.display.localOffsetMinutes,
                this.display.nowMs)
            if (runeCount(stamp) > 0) {
                state.note = appendNote(state.note,
                    tf("fmt.timePrefix", [stamp]) + (if (this.display.timeMode == TIME_RELATIVE) {
                        ""
                    } else {
                        "（" + this.display.timeMode + "）"
                    }))
            }
            if (best.id == F_TIMESTAMP) {
                state.note = appendNote(state.note, best.note)
            }
        } else if (state.format == F_XML) {
            if (best.id == F_XML && best.confident()) {
                state.note = appendNote(state.note, best.note)
            }
        }
        return state
    }
}
