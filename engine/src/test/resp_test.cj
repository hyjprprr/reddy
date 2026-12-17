package reddy_engine.test

import reddy_engine.*
import reddy_engine.core.*
import std.unittest.*
import std.unittest.testmacro.*

@Test
func testRespKindTags(): Unit {
    @Expect(respKind(RespNull), KIND_NULL)
    @Expect(respKind(RespSimple("OK")), KIND_SIMPLE)
    @Expect(respKind(RespError("ERR bad")), KIND_ERROR)
    @Expect(respKind(RespBulk(emptyByteArray())), KIND_BULK)
    @Expect(respKind(RespInteger(1, "1")), KIND_INTEGER)
    @Expect(respKind(RespDouble(1.5, "1.5")), KIND_DOUBLE)
    @Expect(respKind(RespBool(true)), KIND_BOOLEAN)
    @Expect(respKind(RespBigNumber("123")), KIND_BIGNUM)
    @Expect(respKind(RespVerbatim("txt", "hi")), KIND_VERBATIM)
    @Expect(respKind(RespArray([])), KIND_ARRAY)
    @Expect(respKind(RespMap([])), KIND_MAP)
    @Expect(respKind(RespSet([])), KIND_SET)
    @Expect(respKind(RespPush([])), KIND_PUSH)
}

@Test
func testRespTextFallsBackToValue(): Unit {
    @Expect(respText(RespSimple("OK")), "OK")
    @Expect(respText(RespError("WRONGTYPE bad")), "ERR WRONGTYPE bad")
    @Expect(respText(RespInteger(42, "42")), "42")
    @Expect(respText(RespNull), "(nil)")
    @Expect(respText(RespBool(true)), "true")
    @Expect(respText(RespDouble(1.5, "1.5")), "1.5")
    @Expect(respText(RespBigNumber("12345678901234567890")), "12345678901234567890")
    @Expect(respText(RespVerbatim("txt", "hello")), "hello")
    @Expect(respText(RespArray([RespInteger(1, "1"), RespInteger(2, "2")])), "数组[2]")
    @Expect(respText(RespSet([])), "集合[0]")
    @Expect(respText(RespMap([])), "映射[0]")
    @Expect(respText(RespPush([])), "推送[0]")
}

@Test
func testBulkKeepsBytesAndTruncatesText(): Unit {
    let bytes = utf8Encode("hello")
    let bulk = RespBulk(bytes)
    @Expect(respText(bulk), "hello")
    var longText = ""
    var index: Int64 = 0
    while (index < 150) {
        longText = longText + "a"
        index = index + 1
    }
    let longBytes = utf8Encode(longText)
    let truncated = respText(RespBulk(longBytes))
    @Expect(truncated.contains("共 150 字节"), true)
}

@Test
func testUtf8RoundTripForAsciiAndMultibyte(): Unit {
    let source = "reddy 中文 😀"
    let bytes = utf8Encode(source)
    @Expect(utf8Decode(bytes), source)
    @Expect(utf8Length(source), bytes.size)
    @Expect(hasInvalidUtf8(bytes), false)
}

@Test
func testUtf8ReplacesInvalidSequences(): Unit {
    let bytes: Array<UInt8> = [0xDB, 0x6D]
    @Expect(hasInvalidUtf8(bytes), true)
    @Expect(utf8Decode(bytes).contains("�"), true)
}

@Test
func testUtf8TruncatedTailIsNotInvalid(): Unit {
    let bytes: Array<UInt8> = [0xE4, 0xB8]
    @Expect(hasInvalidUtf8(bytes), false)
}

@Test
func testWireRoundTripPreservesShape(): Unit {
    let source = RespArray(
        [
            RespSimple("OK"),
            RespInteger(42, "42"),
            RespBulk(utf8Encode("值")),
            RespNull,
            RespBool(false),
            RespDouble(2.5, "2.5"),
            RespBigNumber("12345678901234567890"),
            RespVerbatim("txt", "hello")
        ]
    )
    let restored = wireToResp(respToWire(source))
    @Expect(respKind(restored), KIND_ARRAY)
    @Expect(respText(restored), "数组[8]")
}

@Test
func testWireMapRoundTrip(): Unit {
    let source = RespMap(
        [
            RespMapEntry(RespSimple("role"), RespSimple("master")),
            RespMapEntry(RespSimple("slaves"), RespInteger(1, "1"))
        ]
    )
    let node = respToWire(source)
    @Expect(node.t, "m")
    @Expect(node.nodes.size, 4)
    let restored = wireToResp(node)
    @Expect(respKind(restored), KIND_MAP)
    @Expect(respText(restored), "映射[2]")
}

@Test
func testUnknownWireTagBecomesArray(): Unit {
    let node = WireNode("unknown", "", emptyByteArray(), [wireInt(1)])
    @Expect(respKind(wireToResp(node)), KIND_ARRAY)
}
