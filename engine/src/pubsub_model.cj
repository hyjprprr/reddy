package reddy_engine

import std.collection.ArrayList
import reddy_engine.i18n.{tr, tf}
import reddy_engine.core.trimWhitespace

/**
 * 发布/订阅工作台的纯逻辑：订阅集合、去重、消息过滤与送达回执。
 * 不依赖 socket：连接编排仍由宿主会话负责，这里只保证集合与过滤语义可单测。
 */
public const SUB_EXACT: String = "exact"
public const SUB_PATTERN: String = "pattern"

public class Subscription {
    public let kind: String
    public let name: String

    public init(kind: String, name: String) {
        this.kind = kind
        this.name = name
    }

    /** 去重键：带上 kind，允许同名频道与模式共存。 */
    public func key(): String {
        return this.kind + ":" + this.name
    }

    public func command(): Array<String> {
        return if (this.kind == SUB_PATTERN) { ["PSUBSCRIBE", this.name] } else { ["SUBSCRIBE", this.name] }
    }

    public func uncommand(): Array<String> {
        return if (this.kind == SUB_PATTERN) { ["PUNSUBSCRIBE", this.name] } else { ["UNSUBSCRIBE", this.name] }
    }
}

/** 一条收到的消息。pattern 为空表示精确频道命中。 */
public class PubMessage {
    public let kind: String
    public let channel: String
    public let pattern: String
    public let payload: String
    public let time: String

    public init(kind: String, channel: String, pattern: String, payload: String, time: String) {
        this.kind = kind
        this.channel = channel
        this.pattern = pattern
        this.payload = payload
        this.time = time
    }

    public func displayChannel(): String {
        return this.channel
    }

    public func isPatternHit(): Bool {
        return this.kind == "pmessage"
    }
}

/** 订阅集合管理：重复订阅同一频道不产生重复条目。 */
public class SubscriptionSet {
    private let items = ArrayList<Subscription>()

    public init() {}

    public func add(kind: String, name: String): Bool {
        if (this.has(kind, name)) {
            return false
        }
        this.items.add(Subscription(kind, name))
        return true
    }

    public func remove(kind: String, name: String): Bool {
        let target = kind + ":" + name
        var i: Int64 = 0
        while (i < this.items.size) {
            if (this.items[i].key() == target) {
                this.items.remove(at: i)
                return true
            }
            i += 1
        }
        return false
    }

    public func has(kind: String, name: String): Bool {
        let target = kind + ":" + name
        for (item in this.items) {
            if (item.key() == target) {
                return true
            }
        }
        return false
    }

    public func all(): Array<Subscription> {
        return this.items.toArray()
    }

    public func size(): Int64 {
        return this.items.size
    }

    public func clear(): Unit {
        this.items.clear()
    }

    /** 首次订阅命令：全部 SUBSCRIBE / PSUBSCRIBE。 */
    public func subscribeCommands(): Array<Array<String>> {
        let out = ArrayList<Array<String>>()
        for (item in this.items) {
            out.add(item.command())
        }
        return out.toArray()
    }
}

/** 消息过滤：频道子串 + 内容子串，两者同时满足。 */
public func filterMessages(msgs: Array<PubMessage>, channel: String, keyword: String): Array<PubMessage> {
    let ch = trimWhitespace(channel).toAsciiLower()
    let kw = trimWhitespace(keyword).toAsciiLower()
    if (ch.size == 0 && kw.size == 0) {
        return msgs
    }
    let out = ArrayList<PubMessage>()
    for (msg in msgs) {
        let channelHit = ch.size == 0 || msg.channel.toAsciiLower().contains(ch)
        let keywordHit = kw.size == 0 || msg.payload.toAsciiLower().contains(kw)
        if (channelHit && keywordHit) {
            out.add(msg)
        }
    }
    return out.toArray()
}

/**
 * 从 RESP 推送帧的文字数组构造 PubMessage，返回 None 表示这不是消息。
 * RESP2: ['message', channel, payload] / ['pmessage', pattern, channel, payload]
 */
public func messageFromFrame(items: Array<String>, time: String): ?PubMessage {
    if (items.size == 0) {
        return None
    }
    let kind = items[0]
    if (kind == "message" && items.size >= 3) {
        return Some(PubMessage(kind, items[1], "", items[2], time))
    }
    if (kind == "pmessage" && items.size >= 4) {
        return Some(PubMessage(kind, items[2], items[1], items[3], time))
    }
    return None
}

/** 确认帧判定：订阅/退订回执不进入消息流。 */
public func isAcknowledgement(items: Array<String>): Bool {
    if (items.size == 0) {
        return false
    }
    let kind = items[0].toAsciiLower()
    return kind == "subscribe" || kind == "psubscribe" || kind == "unsubscribe" ||
        kind == "punsubscribe" || kind == "pong"
}

/** 待发布内容校验：返回空串表示合法。 */
public func validatePublish(channel: String, payload: String): String {
    if (trimWhitespace(channel).size == 0) {
        return tr("pubsub.err.channelRequired")
    }
    if (payload.size == 0) {
        return tr("pubsub.err.payloadRequired")
    }
    return ""
}

/** 一次发布回执：频道、原文、送达订阅端数与时间码。 */
public class PublishReceipt {
    public let channel: String
    public let payload: String
    public let receivers: Int64
    public let time: String

    public init(channel: String, payload: String, receivers: Int64, time: String) {
        this.channel = channel
        this.payload = payload
        this.receivers = receivers
        this.time = time
    }

    public func summary(): String {
        let text = if (this.payload.size > 80) { this.payload[0..80] + "…" } else { this.payload }
        return this.channel + " · " + text
    }

    public func detail(): String {
        return tf("pubsub.receipt.summary", [this.receivers.toString(), this.time])
    }
}

/** 记录一次发布：新回执插到最前，超出上限的旧回执淘汰。 */
public func rememberPublish(list: Array<PublishReceipt>, item: PublishReceipt,
    max: Int64): Array<PublishReceipt> {
    let limit = if (max > 0) { max } else { 5 }
    let out = ArrayList<PublishReceipt>()
    out.add(item)
    for (entry in list) {
        if (out.size >= limit) {
            break
        }
        out.add(entry)
    }
    return out.toArray()
}

public const CHANNEL_PANE_MESSAGES: String = "messages"
public const WORKBENCH_MODE_CHANNEL: String = "channel"

/** 一条新消息是否该计入未读。 */
public func shouldCountUnread(columns: Int64, channelPane: String, mode: String): Bool {
    if (columns == 3) {
        return false
    }
    if (mode == WORKBENCH_MODE_CHANNEL && channelPane == CHANNEL_PANE_MESSAGES) {
        return false
    }
    return true
}

/** 「消息」分段文案：未读大于零才带数字。 */
public func unreadTabLabel(unread: Int64): String {
    return if (unread > 0) { tf("pubsub.unread.tabCount", [unread.toString()]) } else { tr("pubsub.unread.tab") }
}

/** 抽屉浮层顶部留白。 */
public const DRAWER_TOP_INSET: Int64 = 24

/** 抽屉浮层的高度上限。 */
public func capDrawerHeight(viewportHeight: Int64, bottomInset: Int64): Int64 {
    let inset = if (bottomInset > 0) { bottomInset } else { 0 }
    let available = viewportHeight - inset - DRAWER_TOP_INSET
    return if (available > 0) { available } else { 0 }
}

public func shouldRescanStream(oldDb: Int64, newDb: Int64): Bool {
    return oldDb != newDb
}

public func shouldRebuildSession(oldKey: String, newKey: String): Bool {
    if (oldKey.size == 0 || newKey.size == 0) {
        return false
    }
    return oldKey != newKey
}

public const SUB_STORE_VERSION: Int64 = 1

func escapeSubText(text: String): String {
    let builder = StringBuilder()
    for (r in text.toRuneArray()) {
        if (r == r'\\') {
            builder.append("\\\\")
        } else if (r == r'\n') {
            builder.append("\\n")
        } else if (r == r'\t') {
            builder.append("\\t")
        } else {
            builder.append(r)
        }
    }
    return builder.toString()
}

func unescapeSubText(text: String): String {
    let builder = StringBuilder()
    let runes = text.toRuneArray()
    var i: Int64 = 0
    while (i < runes.size) {
        let r = runes[i]
        if (r == r'\\' && i + 1 < runes.size) {
            let next = runes[i + 1]
            if (next == r'\\') {
                builder.append(r'\\')
                i += 2
                continue
            }
            if (next == r'n') {
                builder.append(r'\n')
                i += 2
                continue
            }
            if (next == r't') {
                builder.append(r'\t')
                i += 2
                continue
            }
        }
        builder.append(r)
        i += 1
    }
    return builder.toString()
}

/**
 * 订阅意图 → 可持久化字符串。
 * 每行一条 `kind\tname`，对控制字符与反斜杠转义，保留任意频道名。
 */
public func serializeSubscriptions(subs: Array<Subscription>): String {
    let lines = ArrayList<String>()
    let seen = ArrayList<String>()
    for (sub in subs) {
        if (sub.name.size == 0) {
            continue
        }
        if (sub.kind != SUB_EXACT && sub.kind != SUB_PATTERN) {
            continue
        }
        if (seen.contains(sub.key())) {
            continue
        }
        seen.add(sub.key())
        lines.add(sub.kind + "\t" + escapeSubText(sub.name))
    }
    return "v" + SUB_STORE_VERSION.toString() + "\n" + joinText(lines.toArray(), "\n")
}

/** 持久化字符串 → 订阅意图；坏 JSON/版本不符一律回退为空集合。 */
public func parseSubscriptions(text: String): Array<Subscription> {
    let header = "v" + SUB_STORE_VERSION.toString() + "\n"
    if (!text.startsWith(header)) {
        return Array<Subscription>()
    }
    let body = text[header.size..text.size]
    if (body.size == 0) {
        return Array<Subscription>()
    }
    let out = ArrayList<Subscription>()
    let seen = ArrayList<String>()
    for (line in body.split("\n")) {
        let parts = line.split("\t")
        if (parts.size != 2) {
            continue
        }
        let kind = parts[0]
        let name = unescapeSubText(parts[1])
        if (name.size == 0 || (kind != SUB_EXACT && kind != SUB_PATTERN)) {
            continue
        }
        let key = kind + ":" + name
        if (seen.contains(key)) {
            continue
        }
        seen.add(key)
        out.add(Subscription(kind, name))
    }
    return out.toArray()
}
