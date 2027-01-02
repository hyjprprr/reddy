package reddy_engine.test

import reddy_engine.core.utf8Encode
import reddy_engine.i18n.tr
import reddy_engine.i18n.tf
import reddy_engine.format.*
import std.collection.ArrayList
import std.collection.HashMap
import std.unittest.*
import std.time.*
import std.unittest.testmacro.*

class MemoryFormatSource <: FormatSource {
    let entries = HashMap<String, Array<UInt8>>()

    public func length(key: String): SourceChunk {
        let chunk = SourceChunk()
        chunk.key = key
        match (this.entries.get(key)) {
            case Some(bytes) => chunk.total = bytes.size
            case None => chunk.error = "no such key"
        }
        return chunk
    }

    public func read(key: String, offset: Int64, length: Int64): SourceChunk {
        let chunk = SourceChunk()
        chunk.key = key
        match (this.entries.get(key)) {
            case Some(bytes) =>
                if (offset >= bytes.size) {
                    return chunk
                }
                let end = if (offset + length > bytes.size) {
                    bytes.size
                } else {
                    offset + length
                }
                let out = ArrayList<UInt8>()
                var i = offset
                while (i < end) {
                    out.add(bytes[i])
                    i += 1
                }
                chunk.bytes = out.toArray()
            case None => chunk.error = "no such key"
        }
        return chunk
    }
}

func textBytes(text: String): Array<UInt8> {
    return utf8Encode(text)
}

func appendByte(bytes: Array<UInt8>, value: UInt8): Array<UInt8> {
    let out = ArrayList<UInt8>()
    for (item in bytes) {
        out.add(item)
    }
    out.add(value)
    return out.toArray()
}

@Test
func testDecodeChainBase64GzipJson(): Unit {
    let body = textBytes(
        "H4sIAAAAAAAACqtWyi1OV7JSykjNyclXSCvKz1VIr8osUNJRylOyMtdRys9WsiopKk3VUcrJLC5Rsoo21DHSMY6tBQDpeHArOAAAAA==")
    let chain = DecodeChain(3, 16 * 1024 * 1024).run(body)
    @Expect(chain.steps.size, 3)
    @Expect(chain.steps[1].id, F_BASE64)
    @Expect(chain.steps[2].id, F_GZIP)
    let parsed = parseJson(codecUtf8(chain.steps[2].bytes))
    @Expect(parsed.ok, true)
    @Expect(parsed.top, J_OBJECT)
}

@Test
func testViewPreferencesExactAndPrefix(): Unit {
    let prefs = ViewPreferences()
    prefs.rememberPrefix("cache:page:", "hex")
    prefs.rememberKey("cache:page:home", "json")
    @Expect(prefs.resolve("cache:page:home"), "json")
    @Expect(prefs.resolve("cache:page:detail"), "hex")
    @Expect(prefs.resolve("user:1"), "")
    prefs.rememberPrefix("cache:", "text")
    @Expect(prefs.resolve("cache:page:list"), "hex")
    let round = ViewPreferences.fromJson(prefs.toJson())
    @Expect(round.resolve("cache:page:detail"), "hex")
    @Expect(round.resolve("cache:page:home"), "json")
    @Expect(round.size(), prefs.size())
    @Expect(ViewPreferences.fromJson("{oops").size(), 0)
    let weird = ViewPreferences()
    weird.rememberKey("a\"b\nc", "hex")
    @Expect(ViewPreferences.fromJson(weird.toJson()).resolve("a\"b\nc"), "hex")
}

@Test
func testPrefixOfKey(): Unit {
    @Expect(prefixOfKey("cache:page:home"), "cache:page:")
    @Expect(prefixOfKey("user/1001"), "user/")
    @Expect(prefixOfKey("simple"), "")
}

@Test
func testDisplayPreferencesAffectRendering(): Unit {
    let source = MemoryFormatSource()
    source.entries["bin"] = appendByte(textBytes("A"), UInt8(1))
    source.entries["ts"] = textBytes("1731600000")
    let controller = FormatController(source, FormatLimits.defaults(), ViewPreferences())
    controller.open("bin", "")
    let hex = controller.switchTo(F_BINARY)
    @Expect(hex.text.contains("01000001"), true)
    let printablePrefs = DisplayPreferences()
    printablePrefs.binaryMode = BINARY_PRINTABLE
    let printable = controller.setDisplay(printablePrefs)
    @Expect(printable.text.contains("A."), true)

    controller.open("ts", "")
    controller.switchTo(F_TIMESTAMP)
    let utcPrefs = DisplayPreferences()
    utcPrefs.timeMode = TIME_UTC
    utcPrefs.nowMs = 0
    let stamp = controller.setDisplay(utcPrefs)
    @Expect(stamp.note.contains("2024-11-14 16:00:00 UTC"), true)
    let relativePrefs = DisplayPreferences()
    relativePrefs.timeMode = TIME_RELATIVE
    relativePrefs.nowMs = 1731600060000
    let relative = controller.setDisplay(relativePrefs)
    @Expect(relative.note.contains("1 分钟前"), true)
}

@Test
func testCellJsonRichLines(): Unit {
    let sample = "{\"name\":\"reddy\",\"n\":7,\"ok\":true,\"tags\":[\"a\",\"b\"]}"
    let state = renderCellValue(sample, F_JSON, -1)
    @Expect(state.lines.size > 6, true)
    @Expect(state.lines[0].text(), "{")
    @Expect(state.lines[state.lines.size - 1].text(), "}")
    var collapsibleTags = false
    var hasKeyRole = false
    var hasArrayIndexLabel = false
    for (line in state.lines) {
        if (line.collapsible && line.foldedCount == 2) {
            collapsibleTags = true
        }
        for (segment in line.segments) {
            if (segment.role == R_KEY) {
                hasKeyRole = true
            }
        }
        if (containsAsciiText(line.text(), "[0]")) {
            hasArrayIndexLabel = true
        }
    }
    @Expect(collapsibleTags, true)
    @Expect(hasKeyRole, true)
    @Expect(hasArrayIndexLabel, false)
}

func containsAsciiText(text: String, needle: String): Bool {
    return runesIndexOf(text.toRuneArray(), needle.toRuneArray(), 0) >= 0
}

@Test
func testCellAsciiHexUnicodeBinary(): Unit {
    let ascii = renderCellValue("Hi" + String([Rune(UInt32(0))]) + "中", F_ASCII, -1)
    @Expect(containsAsciiText(ascii.lines[0].text(), "\\x00"), true)
    let asciiUpper = renderCellValue("é", F_ASCII, -1)
    @Expect(containsAsciiText(asciiUpper.lines[0].text(), "\\xC3"), true)
    @Expect(containsAsciiText(asciiUpper.lines[0].text(), "\\xA9"), true)
    let hex = renderCellValue("dark", F_HEX, -1)
    @Expect(containsAsciiText(hex.lines[0].text(), "64 61 72 6B"), true)
    let unicode = renderCellValue("中A", F_UNICODE, -1)
    @Expect(unicode.lines.size, 1)
    @Expect(containsAsciiText(unicode.lines[0].text(), "U+4E2D"), true)
    let binary = renderCellValue("A", F_BINARY, -1)
    @Expect(containsAsciiText(binary.lines[0].text(), "01000001"), true)
    @Expect(CELL_VIEWS.size, 8)
    @Expect(cellViewLabel(F_TEXT), tr("value.format.text"))
}

@Test
func testCellYamlViews(): Unit {
    let sample = "{\"name\":\"reddy\",\"n\":7,\"ok\":true,\"tags\":[\"a\",\"b\"]}"
    let yaml = renderCellValue(sample, F_YAML, -1)
    @Expect(containsAsciiText(yaml.text, "name: reddy"), true)
    @Expect(containsAsciiText(yaml.note, "JSON 已转换为 YAML"), true)
    @Expect(yamlScalarRole(" 7 "), "number")
    @Expect(yamlScalarRole("true"), "bool")
    @Expect(yamlScalarRole("FALSE"), "bool")
    @Expect(yamlScalarRole("null"), "null")
    @Expect(yamlScalarRole("~"), "null")
    @Expect(yamlScalarRole("redis"), "string")
    @Expect(yamlScalarRole(""), "text")

    let rawYaml = "# 应用配置\n---\nname: reddy\ndebug: false\nfeatures:\n  - cluster\n  - seq: 7\n" +
        "pool: {min: 2, max: 16}\nliteral: |\n  第一行\nnote: \"hello: world\" # 行尾注释"
    let bridgeJson = yamlTextToJson(rawYaml)
    @Expect(containsAsciiText(bridgeJson, "\"pool\": {\n    \"min\": 2"), true)
    let rawJson = renderCellValue(rawYaml, F_JSON, -1)
    @Expect(containsAsciiText(rawJson.note, "YAML 已转换为 JSON"), true)
    @Expect(rawJson.lines[0].text(), "{")
    @Expect(rawJson.lines[rawJson.lines.size - 1].text(), "}")
    var hasPoolParent = false
    var hasFalse = false
    var hasArrayFold = false
    for (line in rawJson.lines) {
        if (line.parents.size > 0) {
            var i: Int64 = 0
            while (i < line.parents.size) {
                if (line.parents[i] == "$/pool") {
                    hasPoolParent = true
                }
                i += 1
            }
        }
        if (containsAsciiText(line.text(), "false")) {
            hasFalse = true
        }
        if (line.collapsible && line.foldedCount == 2) {
            hasArrayFold = true
        }
    }
    @Expect(hasPoolParent, true)
    @Expect(hasFalse, true)
    @Expect(hasArrayFold, true)
    @Expect(containsAsciiText(rawJson.text, "\"debug\": false"), true)
    @Expect(containsAsciiText(rawJson.text, "---"), false)
    @Expect(containsAsciiText(rawJson.text, "行尾注释"), false)

    let seqYaml = "- seq: 1\n  action: login\n- seq: 2\n  action: view"
    let seqState = renderCellValue(seqYaml, F_JSON, -1)
    @Expect(seqState.lines[0].text(), "[")
    @Expect(containsAsciiText(seqState.note, "YAML 已转换为 JSON"), true)
    let badYaml = renderCellValue("a: [1, 2", F_JSON, -1)
    @Expect(containsAsciiText(badYaml.note, "无法按 JSON 展示"), true)
    let scalarYaml = renderCellValue("hello", F_JSON, -1)
    @Expect(containsAsciiText(scalarYaml.note, "无法按 JSON 展示"), true)
}

@Test
func testFormatterOpenSwitchNoExtraReads(): Unit {
    let source = MemoryFormatSource()
    let sample = "{\"name\":\"reddy\",\"n\":7,\"ok\":true,\"tags\":[\"a\",\"b\"]}"
    source.entries["json"] = textBytes(sample)
    let controller = FormatController(source, FormatLimits.defaults(), ViewPreferences())
    let state = controller.open("json", "")
    @Expect(state.format, F_TEXT)
    @Expect(state.detectedType, F_JSON)
    @Expect(containsAsciiText(state.verdict, "JSON"), true)
    let hexText = controller.switchTo(F_HEX).text
    @Expect(containsAsciiText(hexText, "7B"), true)
    let text = controller.switchTo(F_TEXT).text
    @Expect(text, sample)
    @Expect(controller.switchTo(F_JSON).rows.size, 6)
}

@Test
func testFormatterLargeValueTruncatesAndLoadsAll(): Unit {
    let source = MemoryFormatSource()
    let payload = ArrayListBuilder(460 * 1024)
    source.entries["big"] = payload
    let controller = FormatController(source, FormatLimits.defaults(), ViewPreferences())
    let state = controller.open("big", "")
    @Expect(state.truncated, true)
    @Expect(state.loaded, 64 * 1024)
    @Expect(state.total, 460 * 1024)
    @Expect(state.canLoadAll, true)
    @Expect(containsAsciiText(state.note, "仅加载前 64 KB"), true)
    let progress = LoadProgress()
    let full = controller.loadAll(progress)
    @Expect(full.truncated, false)
    @Expect(full.loaded, 460 * 1024)
    @Expect(progress.percent(), 100)
    @Expect(containsAsciiText(full.note, "已加载全部"), true)
}

func ArrayListBuilder(size: Int64): Array<UInt8> {
    let bytes = ArrayList<UInt8>()
    var i: Int64 = 0
    while (i < size) {
        bytes.add(UInt8(0x62))
        i += 1
    }
    return bytes.toArray()
}

@Test
func testFormatterCompressedChain(): Unit {
    let source = MemoryFormatSource()
    source.entries["chain"] = textBytes(
        "H4sIAAAAAAAACqtWyi1OV7JSykjNyclXSCvKz1VIr8osUNJRylOyMtdRys9WsiopKk3VUcrJLC5Rsoo21DHSMY6tBQDpeHArOAAAAA==")
    let controller = FormatController(source, FormatLimits.defaults(), ViewPreferences())
    let state = controller.open("chain", "")
    @Expect(state.steps.size, 3)
    @Expect(state.chainText, tr("value.format.text") + " → base64 → gzip → JSON")
    @Expect(state.format, F_JSON)
    @Expect(controller.selectLayer(2).rows.size, 7)
}

@Test
func testFormatterMissingKeyFallsBack(): Unit {
    let controller = FormatController(MemoryFormatSource(), FormatLimits.defaults(), ViewPreferences())
    let state = controller.open("missing", "")
    @Expect(containsAsciiText(state.note, "no such key"), true)
    @Expect(state.steps.size, 1)
}

@Test
func testFormatSelfCheckOffline(): Unit {
    let items = runFormatSelfCheck()
    @Expect(items.size >= 10, true)
    for (item in items) {
        if (!item.ok) {
            @Expect(item.name + ":" + item.detail, "ok")
        }
    }
}

func perfNowNanos(): Int64 {
    return DateTime.now().toUnixTimeStamp().toNanoseconds()
}

func perfElapsedMs(start: Int64): Int64 {
    return (perfNowNanos() - start) / 1000000
}

func buildJsonPayload(targetBytes: Int64): String {
    let sb = StringBuilder()
    sb.append("{")
    var i: Int64 = 0
    while (Int64(sb.size) < targetBytes) {
        if (i > 0) {
            sb.append(",")
        }
        sb.append("\"key-")
        sb.append(i.toString())
        sb.append("\":\"value-abcdefghijklmnopqrstuvwxyz-0123456789\"")
        i += 1
    }
    sb.append("}")
    return sb.toString()
}

func buildTextPayload(lines: Int64): String {
    let sb = StringBuilder()
    var i: Int64 = 0
    while (i < lines) {
        sb.append("line-")
        sb.append(i.toString())
        sb.append(": the quick brown fox jumps over the lazy dog\n")
        i += 1
    }
    return sb.toString()
}

@Test
func testFormatPipelinePerfBaseline(): Unit {
    let source = MemoryFormatSource()
    let jsonText = buildJsonPayload(1024 * 1024)
    _ = source.entries.add("perf:json:1mb", textBytes(jsonText))
    let jsonStart = perfNowNanos()
    let jsonController = FormatController(source, FormatLimits.defaults(), ViewPreferences())
    let jsonOpen = jsonController.open("perf:json:1mb", "")
    let jsonOpenMs = perfElapsedMs(jsonStart)
    let switchStart = perfNowNanos()
    let jsonView = jsonController.switchTo("json")
    let jsonSwitchMs = perfElapsedMs(switchStart)
    let textStart = perfNowNanos()
    let textView = jsonController.switchTo("text")
    let textSwitchMs = perfElapsedMs(textStart)
    let hexStart = perfNowNanos()
    let hexView = jsonController.switchTo("hex")
    let hexSwitchMs = perfElapsedMs(hexStart)

    let bigSource = MemoryFormatSource()
    let textPayload = buildTextPayload(100000)
    _ = bigSource.entries.add("perf:lines:100k", textBytes(textPayload))
    let linesStart = perfNowNanos()
    let linesController = FormatController(bigSource, FormatLimits.defaults(), ViewPreferences())
    let linesOpen = linesController.open("perf:lines:100k", "text")
    let linesOpenMs = perfElapsedMs(linesStart)
    let loadSource = MemoryFormatSource()
    let loadPayload = buildTextPayload(20000)
    _ = loadSource.entries.add("perf:lines:20k", textBytes(loadPayload))
    let loadController = FormatController(loadSource, FormatLimits.defaults(), ViewPreferences())
    _ = loadController.open("perf:lines:20k", "text")
    let loadStart = perfNowNanos()
    let progress = LoadProgress()
    let loaded = loadController.loadAll(progress)
    let loadAllMs = perfElapsedMs(loadStart)

    let selfStart = perfNowNanos()
    let items = runFormatSelfCheck()
    let selfMs = perfElapsedMs(selfStart)

    println(
        "PERF 1MB JSON bytes=" + jsonText.size.toString() + " open(ms)=" + jsonOpenMs.toString() + " switchJson(ms)=" +
            jsonSwitchMs.toString() + " switchText(ms)=" + textSwitchMs.toString() + " switchHex(ms)=" +
            hexSwitchMs.toString() + " rows=" + jsonOpen.rows.size.toString() + " jsonRows=" +
            jsonView.rows.size.toString() + " textRows=" + textView.rows.size.toString() + " hexRows=" +
            hexView.rows.size.toString())
    println(
        "PERF 100k lines bytes=" + textPayload.size.toString() + " open(ms)=" + linesOpenMs.toString() +
            " loadAll20k(ms)=" + loadAllMs.toString() + " bytes=" + loadPayload.size.toString() + " loadedRows=" +
            loaded.rows.size.toString())
    println("PERF selfcheck items=" + items.size.toString() + " ms=" + selfMs.toString())

    @Expect(textView.text.size > 0, true)
    @Expect(hexView.text.size > 0, true)
    @Expect(loaded.loaded > 0, true)
    @Expect(items.size >= 10, true)
}

@Test
func testJson5NumbersNormalize(): Unit {
    // `.015`、`+1024`、`5.` 都是合法 JSON5，但原样输出会让严格 JSON 解析失败，
    // 进而把整段内容打回纯文本（JSON 视图无高亮）——这里钉死归一化结果。
    let text = "{\n  // leading comment\n  maxConnections: +1024,\n  ratios: { hit: 0.985, miss: .015 },\n  trailing: 5.,\n  ok: true,\n}"
    let parsed = parseJson5(text)
    @Expect(parsed.ok, true)
    @Expect(parsed.top, J_OBJECT)
    let strict = json5ToStrict(text)
    @Expect(strict.contains("1024"), true)
    @Expect(strict.contains("0.015"), true)
    @Expect(strict.contains("5.0"), true)
    @Expect(strict.contains("//"), false)
}

@Test
func testCommentAnchorsFollowScalarListOccurrence(): Unit {
    // 标量列表项按「值 + 出现次序」锚定注释：重复值不会把后一条注释堆到第一项上。
    let yaml = "- a # first\n# before second\n- a\n"
    let json = yamlTextToJsonPreserving(yaml)
    @Expect(json.contains("\"a\", // first"), true)
    @Expect(json.contains("// before second\n  \"a\""), true)
    // 反向：JSON5 标量数组项的整行/行尾注释也能跟着元素搬到 YAML。
    let json5 = "[\n  // first item\n  \"a\",\n  \"a\" // second note\n]"
    let back = json5TextToYamlPreserving(json5)
    @Expect(back.contains("# first item\n- a"), true)
    @Expect(back.contains("- a # second note"), true)
}
