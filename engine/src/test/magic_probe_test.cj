package reddy_engine.test

import reddy_engine.*
import reddy_engine.i18n.tr
import reddy_engine.i18n.tf
import reddy_engine.core.*
import reddy_engine.format.*
import std.unittest.*
import std.unittest.testmacro.*

func findByFormat(candidates: Array<Candidate>, id: String): ?Candidate {
    for (c in candidates) {
        if (c.id == id) {
            return Some(c)
        }
    }
    return None
}

@Test
func testMagicIds(): Unit {
    @Expect(magicId([0x1F, 0x8B]), M_GZIP)
    @Expect(magicId([0x78, 0x9C, 0x00]), M_ZLIB)
    @Expect(magicId([0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A, 0x00]), M_PNG)
    @Expect(magicId([0xFF, 0xD8, 0xFF, 0xE0]), M_JPEG)
    @Expect(magicId(utf8Encode("%PDF-1.7\n")), M_PDF)
    @Expect(magicId(utf8Encode("hello")), "")
    @Expect(magicLabel(M_GZIP), "gzip 压缩数据")
    @Expect(magicLabel(M_PNG), "PNG 图片")
    @Expect(magicLabel(""), tr("fmt.view.binary"))
}

@Test
func testCheckXml(): Unit {
    @Expect(checkXml("<?xml version=\"1.0\"?><root><a>1</a></root>").confidence, 0.97)
    @Expect(checkXml("<root><a/></root>").ok, true)
    // 未闭合的标签不算 XML
    @Expect(checkXml("<root><a></root>").ok, false)
    // 多根不算 XML
    @Expect(checkXml("<a/><b/>").ok, false)
    // 注释与 CDATA 不干扰
    @Expect(checkXml("<r><!-- <x> --><![CDATA[ <y> ]]></r>").ok, true)
    // 根元素之外的文本不算
    @Expect(checkXml("hello<a/>").ok, false)
    // 结束标签不匹配
    @Expect(checkXml("<a></b>").ok, false)
}

@Test
func testInspectJwt(): Unit {
    let jwt = inspectJwt("eyJhbGciOiJub25lIn0.eyJzdWIiOiIxIn0.sig")
    @Expect(jwt.valid, true)
    @Expect(jwt.header.contains("alg"), true)
    @Expect(jwt.payload.contains("sub"), true)
    @Expect(jwt.note.contains("签名为"), true)
    // 头段不是 JSON 的三段式不算 JWT
    @Expect(inspectJwt("aaa.bbb.ccc").valid, false)
    // 头段没有 alg 也不算
    @Expect(inspectJwt("e30.e30.sig").valid, false)
}

@Test
func testTimestampNote(): Unit {
    @Expect(timestampNote("1731600000").contains("2024-11-14"), true)
    @Expect(timestampNote("1731600000123").contains("毫秒"), true)
    @Expect(timestampNote("1731600000").contains("秒级时间戳"), true)
    @Expect(timestampNote("100"), "")
    @Expect(timestampNote("1731600000x"), "")
}

@Test
func testIsUrl(): Unit {
    @Expect(isUrl("https://redis.io/docs"), true)
    @Expect(isUrl("https://redis.io/ docs"), false)
    @Expect(isUrl("redis.io"), false)
    @Expect(isUrl(""), false)
}

@Test
func testProbeEmptyInput(): Unit {
    let pipeline = ProbePipeline()
    let empty = pipeline.probe(Array<UInt8>(), false)
    @Expect(empty.size, 1)
    @Expect(empty[0].id, F_HEX)
    @Expect(empty[0].confidence, 0.0)
    @Expect(verdictText(empty), "")
}

@Test
func testProbeRandomBinaryHasNoVerdict(): Unit {
    let pipeline = ProbePipeline()
    let data = Array<UInt8>(512, repeat: 0)
    // 与 verify-format.mjs 的 pseudoBytes(512, 99) 同算法
    var state: Int64 = 99
    var i: Int64 = 0
    while (i < 512) {
        state = state ^ ((state << 13) & 0xFFFFFFFF)
        state = state & 0xFFFFFFFF
        state = state ^ (state >> 17)
        state = state ^ ((state << 5) & 0xFFFFFFFF)
        state = state & 0xFFFFFFFF
        data[i] = UInt8(state & 0xFF)
        i += 1
    }
    let random = pipeline.probe(data, false)
    var high: Int64 = 0
    for (c in random) {
        if (c.kind != KIND_FALLBACK && c.confidence >= 0.6) {
            high += 1
        }
    }
    @Expect(high, 0)
    @Expect(random[random.size - 1].id, F_HEX)
}

@Test
func testLooksBinaryOnInvalidUtf8(): Unit {
    // SETBIT 写出的位图常见形态：高位字节本身不是控制字符，但拼不成合法 UTF-8
    let bitBytes: Array<UInt8> = [0xDB, 0x6D, 0x0D, 0x0A]
    @Expect(looksBinary(bitBytes), true)
    let pipeline = ProbePipeline()
    let bitCands = pipeline.probe(bitBytes, false)
    @Expect(findByFormat(bitCands, F_TEXT).isNone(), true)
    @Expect(bitCands[bitCands.size - 1].id, F_HEX)
    // 合法中文不判为二进制
    @Expect(looksBinary(utf8Encode("中文值")), false)
    // 末尾截断多字节不判为二进制
    @Expect(looksBinary([0xE4, 0xB8]), false)
}

@Test
func testProbeJsonConfidence(): Unit {
    let pipeline = ProbePipeline()
    let jsonCands = pipeline.probe(utf8Encode("{\"name\":\"redis_easy\",\"n\":7}"), false)
    @Expect(jsonCands[0].id, F_JSON)
    @Expect(jsonCands[0].confidence >= 0.95, true)
    @Expect(jsonCands[0].note.contains("解析成功"), true)
    @Expect(verdictText(jsonCands), "判定为 JSON（98%）")
}

@Test
func testProbeJsonStringLiteral(): Unit {
    let pipeline = ProbePipeline()
    // 客户端先 JSON.stringify 再存进 string 键：值整体是 `"{\"a\":1}"`
    let wrapped = pipeline.probe(
        utf8Encode("\"{\\\"name\\\":\\\"redis_easy\\\",\\\"n\\\":7}\""), false)
    @Expect(wrapped[0].id, F_JSON)
    @Expect(wrapped[0].confidence >= 0.95, true)
    @Expect(wrapped[0].note.contains("解包"), true)
    // 数组字符串字面量
    let wrappedArr = pipeline.probe(utf8Encode("\"[1,2,3]\""), false)
    @Expect(wrappedArr[0].id, F_JSON)
    // 真机形态：手工拼接时内部引号没转义 `"{"a":1}"`
    let badWrapped = pipeline.probe(utf8Encode("\"{\"name\":\"redis_easy\",\"n\":7}\""), false)
    @Expect(badWrapped[0].id, F_JSON)
    @Expect(badWrapped[0].confidence >= 0.95, true)
    let badArr = pipeline.probe(utf8Encode("\"[1,2,3]\""), false)
    @Expect(badArr[0].id, F_JSON)
    // 普通字符串字面量不误判为 JSON
    let plainQuoted = pipeline.probe(utf8Encode("\"hello\""), false)
    @Expect(plainQuoted[0].id, F_TEXT)
    let jsonCandidate = findByFormat(plainQuoted, F_JSON)
    @Expect(jsonCandidate.isNone() || jsonCandidate.getOrThrow().confidence < 0.6, true)
}

@Test
func testProbeBrokenAndTruncatedJson(): Unit {
    let pipeline = ProbePipeline()
    let brokenCands = pipeline.probe(utf8Encode("{\"a\":1,"), false)
    let brokenJson = findByFormat(brokenCands, F_JSON)
    // 残缺 JSON 仍出现在候选里，但低于阈值
    @Expect(brokenJson.isSome(), true)
    @Expect(brokenJson.getOrThrow().confidence < 0.6, true)
    @Expect(verdictText(brokenCands), "")
    // 截断提示写入依据
    let cutCands = pipeline.probe(utf8Encode("{\"a\":1,\"b\":"), true)
    @Expect(findByFormat(cutCands, F_JSON).getOrThrow().note.contains("头部被截断"), true)
}

@Test
func testProbePlainAndBase64(): Unit {
    let pipeline = ProbePipeline()
    // 纯文本兜底为文本视图
    let plain = pipeline.probe(utf8Encode("hello world"), false)
    @Expect(plain[0].id, F_TEXT)
    // 可读内容的 base64 被识别
    let encoded = base64Encode(utf8Encode("this is a base64 payload for probing"), true)
    let encodedCands = pipeline.probe(utf8Encode(encoded), false)
    let b64 = findByFormat(encodedCands, F_BASE64)
    @Expect(b64.isSome(), true)
    @Expect(b64.getOrThrow().confidence >= 0.6, true)
    @Expect(b64.getOrThrow().decoder, true)
    @Expect(b64.getOrThrow().note.contains("解码后"), true)
    // 解出二进制时不判定 base64（`testtest` 是合法字符集的普通单词）
    let wordCands = pipeline.probe(utf8Encode("testtest"), false)
    let wordB64 = findByFormat(wordCands, F_BASE64)
    @Expect(wordB64.isNone() || wordB64.getOrThrow().confidence < 0.6, true)
}

@Test
func testProbePngTopConfidence(): Unit {
    let pipeline = ProbePipeline()
    let png: Array<UInt8> = [0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A, 0x00, 0x00, 0x00, 0x0D]
    let pngCands = pipeline.probe(png, false)
    @Expect(pngCands[0].id, F_PNG)
    @Expect(pngCands[0].confidence, 1.0)
}

@Test
func testDisplayOrderKeepsTextFirst(): Unit {
    let pipeline = ProbePipeline()
    let cands = pipeline.probe(utf8Encode("{\"name\":\"redis_easy\",\"n\":7}"), false)
    let ordered = displayOrder(cands)
    @Expect(ordered[0].id, F_TEXT)
    @Expect(ordered[ordered.size - 1].id, F_HEX)
    // 判定仍取 candidates 的第一个，不被展示顺序带偏
    @Expect(cands[0].id, F_JSON)
    @Expect(bestCandidate(cands).id, F_JSON)
    @Expect(hasVerdict(cands), true)
}

@Test
func testProfileValueBasics(): Unit {
    let json = profileValue("{\"a\":1,\"b\":\"x\"}")
    @Expect(json.encoding, ENC_UTF8)
    @Expect(json.typeName, "JSON")
    @Expect(json.typeKind, KIND_STRUCT)
    @Expect(json.note.size > 0, true)
    @Expect(profileLabel(json), "UTF-8 · JSON")

    let plain = profileValue("hello")
    @Expect(plain.encoding, ENC_UTF8)
    @Expect(plain.typeName, tr("value.format.text"))
    @Expect(plain.typeKind, KIND_TEXT)

    // 5 位数字不是时间戳，默认按文本
    @Expect(profileValue("10000").typeName, tr("value.format.text"))

    let b64 = profileValue(base64Encode(utf8Encode("data to be encoded"), true))
    @Expect(b64.typeName, "Base64")
    @Expect(b64.typeKind, KIND_ENCODED)

    // 含控制字节 / gzip 魔数 → Binary
    let binaryRunes: Array<Rune> = [Rune(UInt32(0x1F)), Rune(UInt32(0x8B)), Rune(UInt32(0)), Rune(UInt32(1))]
    let binary = profileValue(String(binaryRunes))
    @Expect(binary.encoding, ENC_BINARY)
    @Expect(binary.typeName != tr("value.format.text"), true)
}
