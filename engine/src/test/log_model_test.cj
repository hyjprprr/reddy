package reddy_engine.test

import reddy_engine.*
import std.unittest.*
import std.unittest.testmacro.*

@Test
func testRedactArgsByCommand(): Unit {
    let auth = redactArgs(["AUTH", "secret-pass"])
    @Expect(auth[1], REDACTED)
    let authUser = redactArgs(["auth", "app", "secret-pass"])
    @Expect(authUser[2], REDACTED)
    @Expect(authUser[0], "auth")
    let hello = redactArgs(["HELLO", "3", "AUTH", "app", "secret-pass", "SETNAME", "x"])
    @Expect(hello[4], REDACTED)
    @Expect(hello[5], "SETNAME")
    let config = redactArgs(["CONFIG", "set", "requirepass", "hunter2"])
    @Expect(config[3], REDACTED)
    let configSafe = redactArgs(["CONFIG", "SET", "maxmemory", "100"])
    @Expect(configSafe[3], "100")
    let acl = redactArgs(["ACL", "SETUSER", "app", ">pass", "#hash", "<old", "~*"])
    @Expect(acl[3], ">" + REDACTED)
    @Expect(acl[4], "#" + REDACTED)
    @Expect(acl[5], "<" + REDACTED)
    @Expect(acl[6], "~*")
    let migrate = redactArgs(["MIGRATE", "h", "6379", "k", "0", "5000", "AUTH", "pass", "AUTH2", "u", "pass2"])
    @Expect(migrate[7], REDACTED)
    @Expect(migrate[9], "u")
    @Expect(migrate[10], REDACTED)
    @Expect(redactArgs(Array<String>()).size, 0)
}

@Test
func testRedactLinePatterns(): Unit {
    @Expect(redactLine("password=hunter2"), "password=" + REDACTED)
    @Expect(redactLine("pwd: hunter2"), "pwd: " + REDACTED)
    @Expect(redactLine("\"token\":\"abc123\""), "\"token\":\"" + REDACTED + "\"")
    @Expect(redactLine("Authorization=Bearer xyz;"), "Authorization=" + REDACTED + " xyz;")
    @Expect(redactLine("connect redis://user:secret@host:6379/0"),
        "connect redis://user:" + REDACTED + "@host:6379/0")
    @Expect(redactLine("rediss://:secret@host"), "rediss://:" + REDACTED + "@host")
    @Expect(redactLine("plain text"), "plain text")
    @Expect(redactLine(""), "")
    @Expect(redactLine("maxmemory=100"), "maxmemory=100")
}

@Test
func testLogBufferEvictsOldest(): Unit {
    let buffer = LogBuffer()
    var i: Int64 = 0
    while (i < MAX_LOG_BUFFER + 5) {
        buffer.record("I", "conn", "line " + i.toString(), i)
        i += 1
    }
    @Expect(buffer.size(), MAX_LOG_BUFFER)
    let entries = buffer.entries()
    @Expect(entries[0].message, "line 5")
    @Expect(entries[entries.size - 1].message, "line " + (MAX_LOG_BUFFER + 4).toString())
    @Expect(entries[0].category, "conn")
    buffer.record("I", "unknown", "x", 999)
    @Expect(buffer.entries()[buffer.size() - 1].category, "app")
    buffer.clear()
    @Expect(buffer.size(), 0)
}

@Test
func testLogBufferConfigurableLimit(): Unit {
    let buffer = LogBuffer()
    buffer.setLimit(5)
    @Expect(buffer.capacity(), 5)
    var i: Int64 = 0
    while (i < 8) {
        buffer.record("I", "app", "m" + i.toString(), i)
        i += 1
    }
    @Expect(buffer.size(), 5)
    @Expect(buffer.entries()[0].message, "m3")
    buffer.setLimit(3)
    @Expect(buffer.size(), 3)
    @Expect(buffer.entries()[0].message, "m5")
    // 非法上限（<=0）被忽略，保持上一次的有效值
    buffer.setLimit(0)
    @Expect(buffer.capacity(), 3)
}

@Test
func testLogLineRoundTripAndCorruption(): Unit {
    let entry = LogEntry(123, "W", "data", "a\nb \"quoted\"")
    let line = serializeLogEntry(entry)
    let parsed = parseLogLine(line)
    @Expect(parsed.isSome(), true)
    match (parsed) {
        case Some(value) =>
            @Expect(value.time, 123)
            @Expect(value.level, "W")
            @Expect(value.category, "data")
            @Expect(value.message, "a\nb \"quoted\"")
        case None => ()
    }
    @Expect(parseLogLine("{ broken").isNone(), true)
    @Expect(parseLogLine("").isNone(), true)
    @Expect(parseLogLine("{\"level\":\"I\"}").isNone(), true)
    @Expect(parseLogLine("{\"time\":\"abc\",\"message\":\"m\"}").isNone(), true)
    let buffer = LogBuffer()
    @Expect(buffer.loadLine(line), true)
    @Expect(buffer.loadLine("not json"), false)
    @Expect(buffer.size(), 1)
    @Expect(logCategoryLabel("conn"), "连接")
    @Expect(logCategoryLabel("data"), "存储")
    @Expect(logCategoryLabel("ui"), "界面")
    @Expect(logCategoryLabel("other"), "应用")
}
