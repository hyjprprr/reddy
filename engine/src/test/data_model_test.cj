package reddy_engine.test

import reddy_engine.*
import reddy_engine.core.*
import std.unittest.*
import std.unittest.testmacro.*

func dataHead(text: String): Array<UInt8> {
    return utf8Encode(text)
}

func dataSample(bytes: Array<UInt8>): TypeSample {
    let sample = TypeSample()
    sample.headBytes = Some(bytes)
    return sample
}

func dataEmptySample(): TypeSample {
    return TypeSample()
}

func nearValue(actual: Float64, expected: Float64): Bool {
    let diff = if (actual > expected) { actual - expected } else { expected - actual }
    return diff < 0.00001
}

@Test
func testRegistryResolvesBaseTypes(): Unit {
    let registry = TypeRegistry(true)
    @Expect(registry.resolve(T_STRING, "embstr", dataSample(dataHead("hello")), ""), T_STRING)
    @Expect(registry.resolve(T_HASH, "listpack", dataEmptySample(), ""), T_HASH)
    @Expect(registry.resolve(T_LIST, "quicklist", dataEmptySample(), ""), T_LIST)
    @Expect(registry.resolve(T_SET, "hashtable", dataEmptySample(), ""), T_SET)
    @Expect(registry.resolve(T_ZSET, "listpack", dataEmptySample(), ""), T_ZSET)
    @Expect(registry.resolve(T_STREAM, "stream", dataEmptySample(), ""), T_STREAM)
}

@Test
func testRegistryDetectsSpecialStrings(): Unit {
    let registry = TypeRegistry(true)
    @Expect(registry.resolve(T_STRING, "raw", dataSample(dataHead("HYLLxxxx")), ""), T_HLL)
    @Expect(registry.resolve(T_STRING, "raw", dataSample([0x00, 0x01]), ""), T_BITMAP)
    @Expect(registry.resolve(T_STRING, "raw", dataSample([0xDB, 0x6D, 0x0D, 0x0A]), ""), T_BITMAP)
    @Expect(registry.resolve(T_STRING, "raw", dataSample([0x80, 0x41]), ""), T_BITMAP)
    @Expect(registry.resolve(T_STRING, "raw", dataSample([0xC0, 0xAF]), ""), T_BITMAP)
}

@Test
func testRegistryKeepsValidUtf8AsString(): Unit {
    let registry = TypeRegistry(true)
    @Expect(registry.resolve(T_STRING, "raw", dataSample(dataHead("中文值")), ""), T_STRING)
    @Expect(registry.resolve(T_STRING, "raw", dataSample(dataHead("🙂ok")), ""), T_STRING)
    @Expect(registry.resolve(T_STRING, "raw", dataSample([0xE4, 0xB8]), ""), T_STRING)
    @Expect(registry.resolve(T_STRING, "embstr", dataEmptySample(), ""), T_STRING)
}

@Test
func testRegistryJsonAndUnknown(): Unit {
    @Expect(TypeRegistry(true).resolve("ReJSON-RL", "raw", dataEmptySample(), ""), T_JSON)
    @Expect(TypeRegistry(false).resolve("ReJSON-RL", "raw", dataEmptySample(), ""), T_UNKNOWN)
    @Expect(TypeRegistry(true).resolve("mymodule-type", "", dataEmptySample(), ""), T_UNKNOWN)
    @Expect(TypeRegistry(true).resolve("STRING", "", dataEmptySample(), ""), T_STRING)
}

@Test
func testRegistryManualOverrideWins(): Unit {
    let registry = TypeRegistry(true)
    @Expect(registry.resolve(T_STRING, "raw", dataSample(dataHead("HYLLxxxx")), T_STRING), T_STRING)
    @Expect(registry.resolve(T_STRING, "raw", dataSample(dataHead("HYLLxxxx")), T_GEO), T_GEO)
    @Expect(registry.resolve(T_STRING, "raw", dataSample(dataHead("HYLLxxxx")), "bogus"), T_HLL)
    @Expect(byId(T_JSON), true)
    @Expect(byId("bogus"), false)
}

@Test
func testGeoScoreDecodeAndSuggestion(): Unit {
    let palermo = decodeGeoScore(3479099956230698.0)
    @Expect(palermo.ok, true)
    @Expect(nearValue(palermo.lon, 13.36138934), true)
    @Expect(nearValue(palermo.lat, 38.11555640), true)
    @Expect(looksLikeGeoScore(3479099956230698.0), true)
    @Expect(looksLikeGeoScore(100.0), true)
    @Expect(looksLikeGeoScore(1.5), false)
    @Expect(looksLikeGeoScore(-1.0), false)

    let sample = TypeSample()
    sample.scores = [3479099956230698.0, 3479099956230699.0]
    @Expect(TypeRegistry.geoSuggestion(sample), true)
    let tiny = TypeSample()
    tiny.scores = [100.0, 200.0]
    @Expect(TypeRegistry.geoSuggestion(tiny), false)
    @Expect(TypeRegistry.geoSuggestion(TypeSample()), false)
    @Expect(formatCoord(13.36138934), "13.361389")
    @Expect(formatCoord(38.11555640), "38.115556")
}

@Test
func testRespReadHelpers(): Unit {
    @Expect(respTextOf(RespSimple("OK")), "OK")
    @Expect(respTextOf(RespBulk(utf8Encode("值"))), "值")
    @Expect(respTextOf(RespInteger(42, "42")), "42")
    @Expect(respTextOf(RespBool(true)), "true")
    @Expect(respIntOf(RespInteger(7, "7")), 7)
    @Expect(respIntOf(RespNull), -1)
    @Expect(respIsNull(RespNull), true)
    @Expect(respIsError(RespError("ERR bad")), true)
    @Expect(respErrorText(RespError("ERR bad")), "ERR bad")
    @Expect(respItemsOf(RespArray([RespInteger(1, "1")])).size, 1)
    @Expect(respItemsOf(RespSimple("x")).size, 0)
    @Expect(respScoreText(2.0), "2")
    @Expect(respScoreText(2.5), "2.5")
    @Expect(respScoreText(2.0000004), "2")
}

@Test
func testWireIntegerKeepsNumericValue(): Unit {
    let reply = wireToResp(wireInt(42))
    @Expect(respIntOf(reply), 42)
    match (reply) {
        case RespInteger(parsed, raw) =>
            @Expect(parsed, 42)
            @Expect(raw, "42")
        case _ => @Expect("not-integer", "integer")
    }
}

@Test
func testPageRequestPaging(): Unit {
    let first = PageRequest.first(50)
    @Expect(first.limit, 50)
    @Expect(first.cursor, "0")
    let second = first.next("42", 50)
    @Expect(second.cursor, "42")
    @Expect(second.offset, 50)
    @Expect(second.limit, 50)
    let reset = second.reset()
    @Expect(reset.cursor, "0")
    @Expect(reset.offset, 0)
}
