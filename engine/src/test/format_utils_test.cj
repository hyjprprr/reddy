package reddy_engine.test

import reddy_engine.*
import reddy_engine.i18n.tr
import reddy_engine.i18n.tf
import reddy_engine.core.*
import reddy_engine.format.*
import std.unittest.*
import std.unittest.testmacro.*

/** 确定性伪随机，便于复现失败用例。与 verify-format.mjs 的 xorshift32 同算法。 */
func pseudoBytes(size: Int64, seed: Int64): Array<UInt8> {
    let out = Array<UInt8>(size, repeat: 0)
    var state = seed
    var i: Int64 = 0
    while (i < size) {
        state = state ^ ((state << 13) & 0xFFFFFFFF)
        state = state & 0xFFFFFFFF
        state = state ^ (state >> 17)
        state = state ^ ((state << 5) & 0xFFFFFFFF)
        state = state & 0xFFFFFFFF
        out[i] = UInt8(state & 0xFF)
        i += 1
    }
    return out
}

func sameBytes(a: Array<UInt8>, b: Array<UInt8>): Bool {
    if (a.size != b.size) {
        return false
    }
    var i: Int64 = 0
    while (i < a.size) {
        if (a[i] != b[i]) {
            return false
        }
        i += 1
    }
    return true
}

@Test
func testBase64RoundTrip(): Unit {
    let data = pseudoBytes(1000, 7)
    let encoded = base64Encode(data, true)
    let round = base64Decode(encoded)
    @Expect(round.ok, true)
    @Expect(sameBytes(round.bytes, data), true)
    @Expect(runeCount(encoded) % 4, 0)
    @Expect(runeCount(base64Encode(data, false)) <= runeCount(encoded), true)
}

@Test
func testBase64UrlDecode(): Unit {
    // {"alg":"none"} 的 base64url 形式
    let urlOut = base64UrlDecode("eyJhbGciOiJub25lIn0")
    @Expect(urlOut.ok, true)
    @Expect(utf8Decode(urlOut.bytes), "{\"alg\":\"none\"}")
}

@Test
func testBase64Guards(): Unit {
    @Expect(isBase64Text("abc$defg", false), false)
    @Expect(isBase64Text("abcde", false), false)
    @Expect(isBase64Text("abc", false), false)
    // PEM / 邮件头里的折行被忽略
    let folded = base64Decode("aGVs\nbG8g\nd29y\nbGQ=")
    @Expect(folded.ok, true)
    @Expect(utf8Decode(folded.bytes), "hello world")
}

@Test
func testHexViews(): Unit {
    @Expect(hexDump(utf8Encode("hello"), 16), "68 65 6C 6C 6F")
    let full = Array<UInt8>(32, repeat: 0x41)
    @Expect(hexDump(full, 16).contains("已省略 16 字节"), true)
    @Expect(hexPreview([0x1F, 0x8B, 0x08], 3), "1F 8B 08")
    @Expect(printableDump(utf8Encode("AB"), 16), "AB")
    @Expect(binaryDump(utf8Encode("A"), 16), "01000001")
}

@Test
func testCodecHelpers(): Unit {
    @Expect(codecHex([0x1F, 0x8B]), "1F8B")
    // ASCII 解码：高位字节清零，0xC3 -> 'C'，0xA9 -> ')'
    @Expect(codecAscii([0xC3, 0xA9, 0x41]), "C)A")
    @Expect(codecUtf8(utf8Encode("中文")), "中文")
    @Expect(codecBase64(utf8Encode("hi")), "aGk=")
    @Expect(codecBase64Decode("aGk=").ok, true)
    @Expect(utf8Decode(codecBase64Decode("aGk=").bytes), "hi")
}

@Test
func testLimitsAndPlan(): Unit {
    @Expect(formatBytes(512), "512 B")
    @Expect(formatBytes(460 * 1024), "460 KB")
    @Expect(formatBytes(100 * 1024 * 1024), "100 MB")
    let limits = FormatLimits.defaults()
    @Expect(limits.probeBytes, 4096)
    @Expect(limits.viewBytes, 64 * 1024)
    @Expect(limits.hardBytes, 64 * 1024 * 1024)
    @Expect(limits.valid(), true)
    @Expect(truncationHint(64 * 1024, 460 * 1024), tf("fmt.truncation.hint", ["64 KB", "460 KB"]))
    @Expect(planLoad(100 * 1024 * 1024, limits).allowAll, false)
    @Expect(planLoad(100 * 1024 * 1024, limits).reason.contains("超过安全上限"), true)
    @Expect(planLoad(460 * 1024, limits).allowAll, true)
}

@Test
func testTimeDisplay(): Unit {
    let (y, m, d) = civilFromDays(0)
    @Expect(y, 1970)
    @Expect(m, 1)
    @Expect(d, 1)
    @Expect(formatTimestamp(0, TIME_UTC, 0), "1970-01-01 00:00:00 UTC")
    // 东八区：getTimezoneOffset() 返回 -480，本地时间 = UTC + 8h
    @Expect(formatTimestamp(0, TIME_LOCAL, -480), "1970-01-01 08:00:00 本地")
    @Expect(formatTimestamp(1731600000000, TIME_UTC, 0), "2024-11-14 16:00:00 UTC")
    @Expect(formatClockMs(0, 0), "00:00:00.000")
    @Expect(formatClockMs(3661500, 0), "01:01:01.500")
    @Expect(formatTtl(-1, 0, TIME_RELATIVE, 0), tr("value.ttl.permanent"))
    @Expect(formatTtl(0, 0, TIME_RELATIVE, 0), "已过期")
    @Expect(formatTtl(60, 0, TIME_RELATIVE, 0), "TTL 60s")
    @Expect(formatTtl(3600, 0, TIME_UTC, 0), "到期 1970-01-01 01:00:00 UTC")
}

@Test
func testEpochDescribe(): Unit {
    @Expect(parseEpochText("1731600000").getOrThrow(), 1731600000000)
    @Expect(parseEpochText("1731600000000").getOrThrow(), 1731600000000)
    @Expect(parseEpochText("1731600000000000").getOrThrow(), 1731600000000)
    @Expect(parseEpochText("1731600000000000000").getOrThrow(), 1731600000000)
    @Expect(parseEpochText("2024-11-14").isNone(), true)
    @Expect(parseEpochText("  ").isNone(), true)
    @Expect(describeEpoch("1731600000", TIME_UTC, 0, 0), "2024-11-14 16:00:00 UTC")
    @Expect(describeEpoch("1731600000000", TIME_LOCAL, -480, 0), "2024-11-15 00:00:00 本地")
    @Expect(describeEpoch("1731600000", TIME_RELATIVE, -480, 1731600060000), "1 分钟前")
    @Expect(describeEpoch("1731599940", TIME_RELATIVE, -480, 1731600000000), "1 分钟前")
    @Expect(describeEpoch("not-a-number", TIME_UTC, 0, 0), "")
}

@Test
func testTextUtils(): Unit {
    @Expect(trimText("  中文 \t\n"), "中文")
    @Expect(runeCount("中A"), 2)
    @Expect(runeSubstring("中A文", 1, 2), "A")
    @Expect(joinStrings(["a", "b", "c"], "-"), "a-b-c")
    @Expect(parseDecimal("123456").getOrThrow(), 123456)
    @Expect(parseDecimal("12x").isNone(), true)
    @Expect(padNumber(7, 3), "007")
    @Expect(hexUpper(255), "FF")
}
