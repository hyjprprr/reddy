package reddy_engine.test

import reddy_engine.*
import std.collection.ArrayList
import std.unittest.*
import std.unittest.testmacro.*
import std.time.*

func kRow(key: String): KeyRow {
    return KeyRow(key, T_STRING, -1, 12)
}

func treeFind(rows: Array<KeyTreeRow>, fullKey: String): ?KeyTreeRow {
    for (row in rows) {
        if (row.fullKey == fullKey) {
            return Some(row)
        }
    }
    return None
}

@Test
func testKeyFilterWildcards(): Unit {
    for (text in ["user:1001:profile", "cache/page", "plain-key"]) {
        @Expect(hasWildcard(text), false)
        @Expect(scanMatch(text), "")
    }
    for (text in ["user:*", "user:1?01", "user:[123]", "a\\b"]) {
        @Expect(hasWildcard(text), true)
        @Expect(scanMatch(text), text)
    }
    @Expect(matchesLocal("user:1001:profile", "1001"), true)
    @Expect(matchesLocal("User:1001", "user"), false)
    @Expect(matchesLocal("anything", ""), true)
}

@Test
func testKeyListFilterAndPaging(): Unit {
    let source = KeyListModel()
    source.append([KeyRow("user:1", T_STRING, -1, 3), KeyRow("order:1", T_HASH, 60, 2),
        KeyRow("user:2", T_LIST, -1, 9)], "17", false)
    let view = source.filteredBy("user")
    @Expect(view.totalCount(), 2)
    @Expect(view.cursor, "17")
    @Expect(view.done, false)
    @Expect(source.totalCount(), 3)
    @Expect(source.filteredBy("missing").totalCount(), 0)
    @Expect(source.filteredBy("").totalCount(), 3)

    let model = KeyListModel()
    model.append([KeyRow("a:1", T_STRING, -1, 1), KeyRow("a:2", T_HASH, 60, 5)], "17", false)
    @Expect(model.totalCount(), 2)
    @Expect(model.cursor, "17")
    @Expect(model.append([KeyRow("a:2", T_HASH, 60, 5), KeyRow("b:1", T_LIST, -1, 9)], "0", true), 1)
    @Expect(model.totalCount(), 3)
    @Expect(model.done, true)
    @Expect(model.pages, 2)
    @Expect(model.indexOfKey("b:1"), 2)
    @Expect(model.indexOfKey("zzz"), -1)
}

@Test
func testKeyListAnchorAndReplace(): Unit {
    let model = KeyListModel()
    model.append([KeyRow("a:1", T_STRING, -1, 1), KeyRow("a:2", T_STRING, -1, 1)], "17", false)
    model.rememberAnchor(1)
    @Expect(model.anchorAfterReload(), 1)
    model.prepend([KeyRow("a:0", T_STRING, -1, 1), KeyRow("a:00", T_STRING, -1, 1)])
    @Expect(model.totalCount(), 4)
    @Expect(model.anchorAfterReload(), 3)
    @Expect(model.get(3).key, "a:2")

    let shrink = KeyListModel()
    shrink.append([KeyRow("k1", T_STRING, -1, 1), KeyRow("k2", T_STRING, -1, 1),
        KeyRow("k3", T_STRING, -1, 1)], "0", true)
    shrink.rememberAnchor(2)
    shrink.reset()
    shrink.append([KeyRow("k1", T_STRING, -1, 1)], "0", true)
    @Expect(shrink.anchorAfterReload(), 0)

    let live = KeyListModel()
    live.append([KeyRow("k1", T_STRING, -1, 1), KeyRow("k2", T_HASH, -1, 2),
        KeyRow("k3", T_LIST, -1, 3)], "9", false)
    live.rememberAnchor(1)
    let staged = KeyListModel()
    staged.append([KeyRow("fresh", T_STRING, -1, 1), KeyRow("k2", T_HASH, -1, 2),
        KeyRow("k3", T_LIST, -1, 3)], "0", true)
    @Expect(live.replaceWith(staged), 1)
    @Expect(live.totalCount(), 3)
    @Expect(live.get(0).key, "fresh")
    @Expect(live.cursor, "0")
    @Expect(live.done, true)
    @Expect(live.pages, 1)
    @Expect(live.append([KeyRow("fresh", T_STRING, -1, 1)], "0", true), 0)
}

@Test
func testKeyListDemoStress(): Unit {
    let stress = KeyListModel()
    let start = DateTime.now().toUnixTimeStamp().toNanoseconds()
    stress.generateDemo(100000)
    let costMs = (DateTime.now().toUnixTimeStamp().toNanoseconds() - start) / 1000000
    @Expect(stress.totalCount(), 100000)
    @Expect(stress.get(0).key, "user:1:profile")
    @Expect(stress.get(99999).key, "session:100000:profile")
    @Expect(stress.done, false)
    @Expect(costMs < 5000, true)
    @Expect(stress.append([KeyRow("user:1:profile", T_STRING, -1, 1)], "0", false), 0)
}

@Test
func testKeyTreeBuildAndFlatten(): Unit {
    let rows: Array<KeyRow> = [
        kRow("user:1001:profile"), kRow("user:1001:detail"), kRow("user:1002:profile"),
        kRow("order:9:index"), kRow("standalone")
    ]
    @Expect(defaultExpanded(rows).size, 0)
    let index = buildKeyIndex(rows)
    @Expect(index.root.count, 5)
    @Expect(index.root.childOrder.size, 2)
    @Expect(index.root.children["user"], 3)
    @Expect(index.root.children["order"], 1)
    @Expect(index.root.keys.size, 1)

    let collapsed = flattenIndex(index, [])
    @Expect(collapsed.size, 3)
    @Expect(collapsed[0].label, "user")
    @Expect(collapsed[0].count, 3)
    @Expect(collapsed[2].fullKey, "standalone")

    let sep = TREE_PATH_SEP
    let expanded = ["user", "user" + sep + "1001", "user" + sep + "1002",
        "order", "order" + sep + "9"]
    let flat = flattenIndex(index, expanded)
    @Expect(flat.size, 10)
    match (treeFind(flat, "user:1001:profile")) {
        case Some(row) => @Expect(row.label, "profile")
        case None => @Expect("missing", "profile")
    }
    match (treeFind(flat, "order:9:index")) {
        case Some(row) => @Expect(row.fullKey, "order:9:index")
        case None => @Expect("missing", "order:9:index")
    }
    var user1001Keys: Int64 = 0
    for (row in flat) {
        if (row.kind == KEY_TREE_ROW_KEY && row.fullKey.startsWith("user:1001:")) {
            user1001Keys += 1
        }
    }
    @Expect(user1001Keys, 2)
}

@Test
func testKeyTreeExpansionAndAccordion(): Unit {
    @Expect(isExpanded([], "user"), false)
    let toggled = toggleExpanded([], "user")
    @Expect(isExpanded(toggled, "user"), true)
    @Expect(isExpanded(toggleExpanded(toggled, "user"), "user"), false)

    let sep = TREE_PATH_SEP
    let acc0 = accordionToggle([], "user")
    @Expect(isExpanded(acc0, "user"), true)
    let accSibling = accordionToggle(acc0, "order")
    @Expect(isExpanded(accSibling, "user"), false)
    @Expect(isExpanded(accSibling, "order"), true)
    let accChild = accordionToggle(["user", "user" + sep + "1001"], "user" + sep + "1002")
    @Expect(isExpanded(accChild, "user"), true)
    @Expect(isExpanded(accChild, "user" + sep + "1001"), false)
    @Expect(isExpanded(accChild, "user" + sep + "1002"), true)
    @Expect(accordionToggle(["user", "user" + sep + "1001"], "user").size, 0)
    @Expect(keyPrefixOf("user" + sep + "1001"), "user:1001:")
    @Expect(keyPrefixOf(""), "")
}

@Test
func testKeyTreeHundredThousandKeysFirstFrame(): Unit {
    let big = ArrayList<KeyRow>()
    var i: Int64 = 0
    while (i < 100000) {
        big.add(kRow("user:" + (i % 1000).toString() + ":profile:" + i.toString()))
        i += 1
    }
    let start = DateTime.now().toUnixTimeStamp().toNanoseconds()
    let index = buildKeyIndex(big.toArray())
    let firstFrame = flattenIndex(index, [])
    let costMs = (DateTime.now().toUnixTimeStamp().toNanoseconds() - start) / 1000000
    @Expect(firstFrame.size, 1)
    @Expect(firstFrame[0].count, 100000)
    @Expect(flattenIndex(index, ["user"]).size, 1001)
    @Expect(costMs < 5000, true)
}
