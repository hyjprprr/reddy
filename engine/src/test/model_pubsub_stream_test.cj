package reddy_engine.test

import reddy_engine.*
import reddy_engine.core.*
import reddy_engine.i18n.{tr, tf}
import std.collection.ArrayList
import std.unittest.*
import std.unittest.testmacro.*

@Test
func testSubscriptionSetDedupAndCommands(): Unit {
    let set = SubscriptionSet()
    @Expect(set.add(SUB_EXACT, "orders:paid"), true)
    @Expect(set.add(SUB_EXACT, "orders:paid"), false)
    @Expect(set.add(SUB_PATTERN, "sensor:*"), true)
    @Expect(set.size(), 2)
    @Expect(set.has(SUB_PATTERN, "sensor:*"), true)
    @Expect(set.has(SUB_EXACT, "sensor:*"), false)
    let commands = set.subscribeCommands()
    @Expect(commands.size, 2)
    @Expect(commands[0][0], "SUBSCRIBE")
    @Expect(commands[1][0], "PSUBSCRIBE")
    @Expect(set.remove(SUB_EXACT, "orders:paid"), true)
    @Expect(set.remove(SUB_EXACT, "orders:paid"), false)
    @Expect(set.size(), 1)
    set.clear()
    @Expect(set.size(), 0)
}

@Test
func testPubMessageFramesAndFiltering(): Unit {
    match (messageFromFrame(["subscribe", "x", "1"], "t")) {
        case None => @Expect(true, true)
        case Some(_) => @Expect("ack-should-be-none", "none")
    }
    match (messageFromFrame(["pong"], "t")) {
        case None => @Expect(true, true)
        case Some(_) => @Expect("pong-should-be-none", "none")
    }
    match (messageFromFrame(["message", "orders:paid", "hello"], "10:00")) {
        case Some(msg) =>
            @Expect(msg.channel, "orders:paid")
            @Expect(msg.payload, "hello")
            @Expect(msg.isPatternHit(), false)
        case None => @Expect("missing", "message")
    }
    match (messageFromFrame(["pmessage", "sensor:*", "sensor:temp", "26"], "t")) {
        case Some(msg) =>
            @Expect(msg.channel, "sensor:temp")
            @Expect(msg.pattern, "sensor:*")
            @Expect(msg.isPatternHit(), true)
        case None => @Expect("missing", "pmessage")
    }
    let msgs: Array<PubMessage> = [
        PubMessage("message", "orders:paid", "", "hello", "t"),
        PubMessage("message", "orders:refund", "", "refund done", "t"),
        PubMessage("message", "sensor:temp", "", "26", "t")
    ]
    @Expect(filterMessages(msgs, "", "").size, 3)
    @Expect(filterMessages(msgs, "orders", "").size, 2)
    @Expect(filterMessages(msgs, "orders", "refund").size, 1)
    @Expect(filterMessages(msgs, "ORDERS", "REFUND").size, 1)
    @Expect(isAcknowledgement(["subscribe", "x", "1"]), true)
    @Expect(isAcknowledgement(["message", "x", "y"]), false)
}

@Test
func testPublishValidationAndReceipts(): Unit {
    @Expect(validatePublish("", "hi"), tr("pubsub.err.channelRequired"))
    @Expect(validatePublish("c", ""), tr("pubsub.err.payloadRequired"))
    @Expect(validatePublish("c", "hi"), "")
    let first = PublishReceipt("c", "one", 3, "t1")
    let second = PublishReceipt("c", "two", 1, "t2")
    let recent = rememberPublish([first], second, 5)
    @Expect(recent.size, 2)
    @Expect(rememberPublish(recent, first, 2).size, 2)
    @Expect(second.detail().contains("1 个订阅端"), true)
    @Expect(second.summary().contains("c"), true)
}

@Test
func testUnreadAndDrawerHelpers(): Unit {
    @Expect(shouldCountUnread(3, "subs", WORKBENCH_MODE_CHANNEL), false)
    @Expect(shouldCountUnread(3, CHANNEL_PANE_MESSAGES, WORKBENCH_MODE_CHANNEL), false)
    @Expect(shouldCountUnread(2, "subs", WORKBENCH_MODE_CHANNEL), true)
    @Expect(shouldCountUnread(2, CHANNEL_PANE_MESSAGES, WORKBENCH_MODE_CHANNEL), false)
    @Expect(shouldCountUnread(2, "subs", "stream"), true)
    @Expect(unreadTabLabel(0), tr("pubsub.unread.tab"))
    @Expect(unreadTabLabel(3), tf("pubsub.unread.tabCount", ["3"]))
    @Expect(capDrawerHeight(800, 60), 800 - 60 - DRAWER_TOP_INSET)
    @Expect(capDrawerHeight(800, 0), 800 - DRAWER_TOP_INSET)
    @Expect(capDrawerHeight(40, 60), 0)
    @Expect(shouldRescanStream(2, 2), false)
    @Expect(shouldRescanStream(1, 2), true)
    @Expect(shouldRebuildSession("", "k"), false)
    @Expect(shouldRebuildSession("a", "b"), true)
}

@Test
func testSubscriptionPersistenceRoundTrip(): Unit {
    let subs: Array<Subscription> = [
        Subscription(SUB_EXACT, "orders:paid"),
        Subscription(SUB_PATTERN, "sensor:*"),
        Subscription(SUB_EXACT, "weird\\name\twith\nchars")
    ]
    let encoded = serializeSubscriptions(subs)
    let restored = parseSubscriptions(encoded)
    @Expect(restored.size, 3)
    @Expect(restored[0].name, "orders:paid")
    @Expect(restored[1].kind, SUB_PATTERN)
    @Expect(restored[2].name, "weird\\name\twith\nchars")
    @Expect(parseSubscriptions("").size, 0)
    @Expect(parseSubscriptions("bad").size, 0)
}

@Test
func testStreamEntryCountAndXadd(): Unit {
    let entries: Array<StreamEntry> = [
        StreamEntry("1-0", [["a", "b"]]),
        StreamEntry("2-0", [])
    ]
    @Expect(countEntries(entries), 2)
    @Expect(countEntries(Array<StreamEntry>()), 0)
    let command = xaddCommand("stream:orders", [["event", "created"], ["id", "S1"]])
    @Expect(command.size, 7)
    @Expect(command[2], "*")
    @Expect(validateXadd("", [["a", "b"]]), tr("stream.err.keyRequired"))
    @Expect(validateXadd("k", Array<Array<String>>()), tr("stream.err.fieldRequired"))
    @Expect(validateXadd("k", [["", "b"]]), tr("stream.err.fieldNameEmpty"))
    @Expect(validateXadd("k", [["a", ""]]), tr("stream.err.fieldValueEmpty"))
    @Expect(validateXadd("k", [["a", "b"]]), "")

    let pairs: Array<FieldPair> = [FieldPair("a", "b"), FieldPair("", "")]
    @Expect(fieldPairsToArgs(pairs).size, 1)
    let filtered = filterFieldPairs([FieldPair("a", "b"), FieldPair("c", "d")], 0)
    @Expect(filtered.size, 1)
    @Expect(filtered[0].field, "c")
    @Expect(filterFieldPairs(pairs, 9).size, 2)
    @Expect(nextFieldPair().field, "")
}

@Test
func testStreamGroupsPendingAndCommands(): Unit {
    let group = groupFromPairs([["name", "billing"], ["consumers", "2"], ["pending", "3"], ["lag", "5"]])
    @Expect(group.name, "billing")
    @Expect(group.consumers, 2)
    @Expect(group.pending, 3)
    @Expect(group.lagText(), "5")
    let noLag = groupFromPairs([["name", "notify"], ["consumers", "1"], ["pending", "0"]])
    @Expect(noLag.lagText(), tr("stream.unknown"))

    let pending = ArrayList<PendingEntry>()
    pending.add(PendingEntry("1712345600000-0", "c1", 4200, 3))
    let ackGroup = groupFromPairs([["name", "g"], ["pending", "2"]])
    @Expect(ackPending(pending, ackGroup, "1712345600000-0"), true)
    @Expect(ackGroup.pending, 1)
    @Expect(ackPending(pending, ackGroup, "1712345600000-0"), false)

    @Expect(PendingEntry("1-0", "c1", 4200, 3).idleText(), "4.2s")
    @Expect(PendingEntry("1-0", "c1", 125000, 1).idleText(), "2m")
    @Expect(PendingEntry("1-0", "c1", 7200000, 1).idleText(), "2h")

    @Expect(xgroupCreateCommand("k", "g")[4], "0")
    @Expect(xgroupDestroyCommand("k", "g")[1], "DESTROY")
    @Expect(xreadGroupCommand("k", "g", "c1", 5, true)[8], ">")
    @Expect(xreadGroupCommand("k", "g", "c1", 0, false)[5], STREAM_CONSUME_COUNT.toString())
    @Expect(xclaimCommand("k", "g", "c2", 10000, ["1-0", "2-0"]).size, 7)
    @Expect(validateConsumerName("  "), tr("stream.err.consumerRequired"))
    @Expect(validateConsumerName("worker-1"), "")
    @Expect(xackCommand("k", "g", "1-0").size, 4)
}

func streamBulk(text: String): RespValue {
    return RespBulk(utf8Encode(text))
}

func streamInteger(value: Int64): RespValue {
    return RespInteger(value, value.toString())
}

@Test
func testStreamGroupReplyParsing(): Unit {
    let groupsReply = RespArray([
        RespArray([
            streamBulk("name"), streamBulk("billing"),
            streamBulk("consumers"), streamInteger(2),
            streamBulk("pending"), streamInteger(3),
            streamBulk("lag"), streamInteger(5)
        ]),
        RespMap([
            RespMapEntry(streamBulk("name"), streamBulk("notify")),
            RespMapEntry(streamBulk("consumers"), streamInteger(1)),
            RespMapEntry(streamBulk("pending"), streamInteger(0))
        ])
    ])
    let groups = parseConsumerGroups(groupsReply)
    @Expect(groups.size, 2)
    @Expect(groups[0].name, "billing")
    @Expect(groups[0].consumers, 2)
    @Expect(groups[0].pending, 3)
    @Expect(groups[0].lagText(), "5")
    @Expect(groups[1].name, "notify")
    @Expect(groups[1].lagText(), tr("stream.unknown"))
    @Expect(parseConsumerGroups(RespError("ERR no such key")).size, 0)

    let pendingReply = RespArray([
        RespArray([streamBulk("1-0"), streamBulk("c1"), streamInteger(4200), streamInteger(3)]),
        RespArray([streamBulk("2-0")])
    ])
    let pending = parsePendingEntries(pendingReply)
    @Expect(pending.size, 2)
    @Expect(pending[0].id, "1-0")
    @Expect(pending[0].consumer, "c1")
    @Expect(pending[0].idleText(), "4.2s")
    @Expect(pending[0].deliveries, 3)
    @Expect(pending[1].id, "2-0")
    @Expect(pending[1].idleMs, -1)

    let readReply = RespArray([
        RespArray([
            streamBulk("stream:orders"),
            RespArray([
                RespArray([streamBulk("1-0"), RespArray([streamBulk("f1"), streamBulk("v1")])])
            ])
        ])
    ])
    let read = parseStreamReadEntries(readReply)
    @Expect(read.size, 1)
    @Expect(read[0].id, "1-0")
    @Expect(read[0].fields.size, 1)
    @Expect(read[0].fields[0][1], "v1")
    let readMap = RespMap([
        RespMapEntry(streamBulk("stream:orders"), RespArray([
            RespArray([streamBulk("2-0"), RespArray([streamBulk("f2"), streamBulk("v2")])])
        ]))
    ])
    let readFromMap = parseStreamReadEntries(readMap)
    @Expect(readFromMap.size, 1)
    @Expect(readFromMap[0].id, "2-0")
    @Expect(parseStreamReadEntries(RespNull).size, 0)
}

@Test
func testStreamMergeAndClaim(): Unit {
    let old = StreamEntry("100-0", [["event", "old"]])
    let fresh: Array<StreamEntry> = [StreamEntry("102-0", Array<Array<String>>()),
        StreamEntry("101-0", Array<Array<String>>())]
    let merged = mergeNewEntries([old], fresh)
    @Expect(merged.size, 3)
    @Expect(merged[0].id, "102-0")
    @Expect(merged[1].id, "101-0")
    @Expect(merged[2].id, "100-0")
    @Expect(mergeNewEntries(merged, fresh).size, 3)
    @Expect(mergeNewEntries(merged, Array<StreamEntry>()).size, 3)

    let pending = PendingEntry("102-0", "c1", 30000, 1)
    @Expect(claimPending([pending], "102-0", "c2"), true)
    @Expect(pending.consumer, "c2")
    @Expect(pending.deliveries, 2)
    @Expect(pending.idleText(), "0ms")
    @Expect(claimPending([pending], "999-0", "c2"), false)
}
