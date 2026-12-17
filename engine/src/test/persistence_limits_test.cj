package reddy_engine.test

import reddy_engine.*
import reddy_engine.format.*
import std.collection.ArrayList
import std.unittest.*
import std.unittest.testmacro.*

@Test
func testViewPreferenceEvictionOrder(): Unit {
    let prefs = ViewPreferences()
    var i: Int64 = 0
    while (i < 200) {
        prefs.rememberKey("k" + i.toString(), "hex")
        i += 1
    }
    @Expect(prefs.size(), 200)
    @Expect(prefs.resolve("k0"), "hex")
    // 重新记忆即“最近使用”，不会被优先淘汰
    prefs.rememberKey("k0", "json")
    prefs.rememberKey("k200", "hex")
    @Expect(prefs.size(), 200)
    @Expect(prefs.resolve("k0"), "json")
    @Expect(prefs.resolve("k1"), "")
    let restored = ViewPreferences.fromJson(prefs.toJson())
    @Expect(restored.size(), 200)
    @Expect(restored.resolve("k0"), "json")
    @Expect(restored.resolve("k200"), "hex")
    @Expect(restored.resolve("k1"), "")
}

@Test
func testViewPreferencePrefixCapAndClear(): Unit {
    let prefs = ViewPreferences()
    var i: Int64 = 0
    while (i < 201) {
        prefs.rememberPrefix("p" + i.toString() + ":", "hex")
        i += 1
    }
    @Expect(prefs.resolve("p0:x"), "")
    @Expect(prefs.resolve("p200:x"), "hex")
    prefs.rememberPrefix("p200:", "")
    @Expect(prefs.resolve("p200:x"), "")
    let restored = ViewPreferences.fromJson("{\"version\":1,\"exact\":{\"a\":\"hex\"}," +
        "\"prefix\":{\"a\":\"json\"}}")
    @Expect(restored.resolve("a"), "hex")
    @Expect(restored.resolve("abc"), "json")
    @Expect(ViewPreferences.fromJson("{\"exact\":{\"a\":\"\"}}").size(), 0)
    @Expect(ViewPreferences.fromJson("garbage").size(), 0)
}

@Test
func testConsoleShortcutEvictionKeepsRecent(): Unit {
    let stats = ConsoleShortcuts()
    var i: Int64 = 0
    while (i < 50) {
        stats.record("cmd" + i.toString(), i + 1)
        i += 1
    }
    // 已存在命令再次使用：计数加一并刷新最近使用时间
    stats.record("CMD0 arg", 100)
    stats.record("cmd50", 101)
    @Expect(stats.top(100).size, 50)
    let top = stats.top(50)
    @Expect(top[0], "CMD0")
    var hasCmd1 = false
    var hasCmd50 = false
    for (name in top) {
        if (name == "CMD1") {
            hasCmd1 = true
        }
        if (name == "CMD50") {
            hasCmd50 = true
        }
    }
    @Expect(hasCmd1, false)
    @Expect(hasCmd50, true)
}

@Test
func testConsoleShortcutRoundTripAndCorruption(): Unit {
    let stats = ConsoleShortcuts()
    stats.record("  get  user:1 ", 10)
    stats.record("set k v", 20)
    stats.record("GET other", 30)
    let restored = ConsoleShortcuts.fromJson(stats.toJson())
    let top = restored.top(5)
    @Expect(top.size, 2)
    @Expect(top[0], "GET")
    @Expect(top[1], "SET")
    @Expect(ConsoleShortcuts.fromJson("v1|BAD:0:1,NO:1:bad,OK:2:3").top(5).size, 1)
    @Expect(ConsoleShortcuts.fromJson("nope").top(5).size, 0)
    @Expect(ConsoleShortcuts.fromJson("v1|").top(5).size, 0)
}
