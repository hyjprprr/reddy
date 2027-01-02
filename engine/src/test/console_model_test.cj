package reddy_engine.test

import reddy_engine.*
import reddy_engine.core.*
import reddy_engine.i18n.{tr, tf}
import std.collection.ArrayList
import std.unittest.*
import std.unittest.testmacro.*

func cBulk(text: String): RespValue {
    return RespBulk(utf8Encode(text))
}

@Test
func testSplitCommandQuotesAndErrors(): Unit {
    let split = splitCommand("SET k \"hello world\"")
    @Expect(split.args.size, 3)
    @Expect(split.args[0], "SET")
    @Expect(split.args[2], "hello world")
    let empty = splitCommand("SET k \"\"")
    @Expect(empty.args.size, 3)
    @Expect(empty.args[2], "")
    let broken = splitCommand("SET k \"oops")
    @Expect(broken.args.size, 0)
    @Expect(broken.error.size > 0, true)
    let escaped = splitCommand("SET k \"a\\\"b\"")
    @Expect(escaped.args[2], "a\"b")
}

@Test
func testCompletionAndReplacement(): Unit {
    let commands = ["GET", "GETSET", "SET", "SCAN"]
    let keys = ["user:1", "user:2", "order:1"]
    let first = completeInput("GE", commands, keys)
    @Expect(first.size, 2)
    @Expect(first[0], "GET")
    @Expect(first[1], "GETSET")
    let params = completeInput("GET user:", commands, keys)
    @Expect(params.size, 2)
    @Expect(params[0], "user:1")
    @Expect(params[1], "user:2")
    @Expect(completeInput("GET", commands, keys).size, 1)
    @Expect(replaceLastToken("GET user:1", "user:2"), "GET user:2 ")
    @Expect(replaceLastToken("GE", "GET"), "GET ")
}

@Test
func testReplyLinesStructure(): Unit {
    let bulk = replyLines(cBulk("line1\nline2"), 0)
    @Expect(bulk.size, 2)
    @Expect(bulk[1].text, "line2")
    @Expect(replyLines(RespNull, 0)[0].text, "(nil)")
    @Expect(replyLines(RespArray(Array<RespValue>()), 0)[0].text, "空列表")

    let array = replyLines(RespArray([cBulk("a"), RespInteger(2, "2")]), 0)
    @Expect(array[0].text, "数组[2]")
    @Expect(array[1].text, "1. a")
    @Expect(array[1].indent, 1)
    @Expect(array[2].text, "2. 2")

    let map = replyLines(RespMap([
        RespMapEntry(cBulk("f1"), cBulk("v1")),
        RespMapEntry(cBulk("f2"), RespArray([cBulk("a"), cBulk("b")]))
    ]), 0)
    @Expect(map[0].text, "映射[2]")
    @Expect(map[1].text, "f1: v1")
    @Expect(map[2].text, "f2: 数组[2]")
    @Expect(map[3].indent, 2)
    @Expect(map[3].text, "1. a")

    let failed = replyLines(RespError("WRONGTYPE bad"), 0)
    @Expect(failed[0].text, "WRONGTYPE bad")
    @Expect(failed[0].kind, "err")
}

@Test
func testReplyLinesTruncatesLargeArray(): Unit {
    let many = ArrayList<RespValue>()
    var i: Int64 = 0
    while (i < 205) {
        many.add(cBulk("v" + i.toString()))
        i += 1
    }
    let lines = replyLines(RespArray(many.toArray()), 0)
    @Expect(lines.size, 202)
    @Expect(lines[lines.size - 1].text.contains(tf("console.omitted", ["5"])), true)
}

@Test
func testShortcutMapping(): Unit {
    @Expect(shortcutOf(KEY_K_SHORTCUT, true, false, false), ACT_TERMINAL)
    @Expect(shortcutOf(KEY_K_SHORTCUT, false, true, false), ACT_TERMINAL)
    @Expect(shortcutOf(KEY_K_SHORTCUT, false, false, false), ACT_NONE)
    @Expect(shortcutOf(KEY_F_SHORTCUT, true, false, false), ACT_SEARCH)
    @Expect(shortcutOf(KEY_R_SHORTCUT, true, false, false), ACT_REFRESH)
    @Expect(shortcutOf(KEY_R_SHORTCUT, true, false, true), ACT_NONE)
    @Expect(shortcutOf(KEY_ESCAPE_SHORTCUT, false, false, false), ACT_BACK)
    @Expect(shortcutOf(KEY_ESCAPE_SHORTCUT, true, false, false), ACT_BACK)
    @Expect(shortcutOf(2017, true, false, false), ACT_NONE)
    @Expect(shortcutHint(ACT_TERMINAL), "Ctrl+K")
    @Expect(shortcutHint("nope"), "")
    @Expect(backTarget(true, LAYER_OVERLAY, true), LAYER_MODAL)
    @Expect(backTarget(false, LAYER_OVERLAY, true), LAYER_OVERLAY)
    @Expect(backTarget(false, LAYER_NONE, true), LAYER_DRAWER)
    @Expect(backTarget(false, LAYER_NONE, false), LAYER_PAGE)
}

@Test
func testConsoleShortcutsRankingAndPersistence(): Unit {
    let stats = ConsoleShortcuts()
    stats.record("get user:1", 100)
    stats.record("SET k v", 110)
    stats.record("get user:2", 120)
    stats.record("GET user:3", 130)
    let top = stats.top(3)
    @Expect(top.size, 2)
    @Expect(top[0], "GET")
    @Expect(top[1], "SET")

    let encoded = stats.toJson()
    let restored = ConsoleShortcuts.fromJson(encoded)
    @Expect(restored.top(1)[0], "GET")
    @Expect(ConsoleShortcuts.fromJson("bad").top(1).size, 0)
    @Expect(ConsoleShortcuts.fromJson("v1|").top(1).size, 0)
    @Expect(normalizeCommandName("  hget  k f "), "HGET")
    @Expect(normalizeCommandName("   "), "")
}
