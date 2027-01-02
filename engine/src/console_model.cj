package reddy_engine

import std.collection.ArrayList
import reddy_engine.i18n.{tr, tf}
import std.collection.HashMap
import std.convert.Parsable
import reddy_engine.core.*

/**
 * 命令行切分与补全。
 *
 * 终端里一条命令最终要变成 string[] 交给协议层，而值里带空格是常态
 * （`SET k "hello world"`）。空白分隔、双引号包裹、反斜杠转义；
 * 引号没闭合就报错而不是猜一个结果。
 */
public class SplitResult {
    public var args: Array<String> = Array<String>()
    /** 非空表示这一行不能执行，内容即为原因。 */
    public var error: String = ""

    public init() {}
}

public func splitCommand(line: String): SplitResult {
    let result = SplitResult()
    let args = ArrayList<String>()
    var current = ""
    var quoted = false
    var started = false
    let runes = line.toRuneArray()
    var i: Int64 = 0
    while (i < runes.size) {
        let ch = runes[i]
        if (ch == r'\\' && i + 1 < runes.size) {
            let next = runes[i + 1]
            if (next == r'"' || next == r'\\') {
                current = current + next.toString()
                started = true
                i += 2
                continue
            }
        }
        if (ch == r'"') {
            quoted = !quoted
            started = true
            i += 1
            continue
        }
        if (!quoted && (ch == r' ' || ch == r'\t')) {
            if (started || current.size > 0) {
                args.add(current)
                current = ""
                started = false
            }
            i += 1
            continue
        }
        current = current + ch.toString()
        started = true
        i += 1
    }
    if (quoted) {
        result.args = Array<String>()
        result.error = tr("console.err.unclosedQuote")
        return result
    }
    if (started || current.size > 0) {
        args.add(current)
    }
    result.args = args.toArray()
    return result
}

/** 按任意空白切分，模拟 `line.split(/\s+/)`。 */
func splitWhitespaceTokens(line: String): Array<String> {
    let out = ArrayList<String>()
    let runes = line.toRuneArray()
    var current = ArrayList<Rune>()
    for (r in runes) {
        if (r == r' ' || r == r'\t' || r == r'\n' || r == r'\r') {
            if (current.size > 0) {
                out.add(runesToText(current.toArray()))
                current = ArrayList<Rune>()
            }
        } else {
            current.add(r)
        }
    }
    if (current.size > 0) {
        out.add(runesToText(current.toArray()))
    }
    return out.toArray()
}

func runesToText(runes: Array<Rune>): String {
    let builder = StringBuilder()
    for (r in runes) {
        builder.append(r)
    }
    return builder.toString()
}

func tokenJoin(parts: Array<String>, from: Int64, to: Int64, separator: String): String {
    var out = ""
    var i = from
    while (i < to) {
        if (i > from) {
            out += separator
        }
        out += parts[i]
        i += 1
    }
    return out
}

/**
 * 按当前光标位置生成补全候选。
 * 第一个 token 补命令名，其余补键名；只做前缀匹配。
 */
public func completeInput(line: String, commands: Array<String>, keys: Array<String>): Array<String> {
    let parts = splitWhitespaceTokens(line)
    let atFirst = parts.size <= 1
    let prefix = if (parts.size == 0) { "" } else { parts[parts.size - 1] }
    let source = if (atFirst) { commands } else { keys }
    let out = ArrayList<String>()
    for (item in source) {
        if (out.size >= 8) {
            break
        }
        if (item.startsWith(prefix) && item != prefix) {
            out.add(item)
        }
    }
    return out.toArray()
}

/** 用候选替换最后一个 token，保留前面已经输入好的参数。 */
public func replaceLastToken(line: String, candidate: String): String {
    let parts = splitWhitespaceTokens(line)
    if (parts.size <= 1) {
        return candidate + " "
    }
    return tokenJoin(parts, 0, parts.size - 1, " ") + " " + candidate + " "
}

/**
 * 控制台输出行模型。
 * 渲染层只按 kind 上色和缩进，不在这里拼 HTML 或依赖任何 UI API。
 */
public class ConsoleLine {
    public var text: String
    public var kind: String
    public var indent: Int64

    public init(text: String, kind: String, indent: Int64) {
        this.text = text
        this.kind = kind
        this.indent = indent
    }
}

public let MAX_CONSOLE_CHILDREN: Int64 = 200

func replyText(reply: RespValue): String {
    match (reply) {
        case RespBulk(bytes) => return utf8Text(bytes)
        case _ => return respTextOf(reply)
    }
}

func utf8Text(bytes: Array<UInt8>): String {
    return utf8Decode(bytes)
}

/** 把任意 RESP 值展开成带缩进的行；超过上限只展开前若干项并给出提示。 */
public func replyLines(reply: RespValue): Array<ConsoleLine> {
    return replyLines(reply, 0)
}

public func replyLines(reply: RespValue, indent: Int64): Array<ConsoleLine> {
    let out = ArrayList<ConsoleLine>()
    match (reply) {
        case RespError(message) =>
            out.add(ConsoleLine(message, "err", indent))
            return out.toArray()
        case RespNull =>
            out.add(ConsoleLine("(nil)", "nil", indent))
            return out.toArray()
        case RespArray(items) => return collectionLines(items, tr("console.collection.array"), indent)
        case RespSet(items) => return collectionLines(items, tr("console.collection.array"), indent)
        case RespPush(items) => return collectionLines(items, tr("console.collection.array"), indent)
        case RespMap(entries) =>
            if (entries.size == 0) {
                out.add(ConsoleLine(tr("console.collection.emptyMap"), "empty", indent))
                return out.toArray()
            }
            out.add(ConsoleLine(tf("console.collection.map", [entries.size.toString()]), "meta", indent))
            let limit = if (entries.size < MAX_CONSOLE_CHILDREN) { entries.size } else { MAX_CONSOLE_CHILDREN }
            var i: Int64 = 0
            while (i < limit) {
                let key = respTextOf(entries[i].key)
                let valueLines = replyLines(entries[i].value, indent + 1)
                if (valueLines.size > 0) {
                    valueLines[0].text = key + ": " + valueLines[0].text
                    for (line in valueLines) {
                        out.add(line)
                    }
                }
                i += 1
            }
            if (entries.size > limit) {
                out.add(ConsoleLine(tf("console.omitted", [(entries.size - limit).toString()]),
                    "note", indent + 1))
            }
            return out.toArray()
        case _ =>
            let text = replyText(reply)
            for (part in text.split("\n")) {
                out.add(ConsoleLine(part, "value", indent))
            }
            if (out.size == 0) {
                out.add(ConsoleLine("", "value", indent))
            }
            return out.toArray()
    }
}

func isScalarReply(value: RespValue): Bool {
    match (value) {
        case RespArray(_) => return false
        case RespSet(_) => return false
        case RespPush(_) => return false
        case RespMap(_) => return false
        case _ => return true
    }
}

func collectionLines(items: Array<RespValue>, label: String, indent: Int64): Array<ConsoleLine> {
    let out = ArrayList<ConsoleLine>()
    if (items.size == 0) {
        out.add(ConsoleLine("(empty array)", "empty", indent))
        return out.toArray()
    }
    let limit = if (items.size < MAX_CONSOLE_CHILDREN) { items.size } else { MAX_CONSOLE_CHILDREN }
    // 扁平标量数组（KEYS / LRANGE / SMEMBERS 等）按 redis-cli 习惯一行一个元素，
    // 不再套「数组[N] + 1. 「」」这层调试包装。
    var allScalar = true
    var s: Int64 = 0
    while (s < items.size) {
        if (!isScalarReply(items[s])) {
            allScalar = false
            break
        }
        s += 1
    }
    if (allScalar) {
        var i: Int64 = 0
        while (i < limit) {
            let text = replyText(items[i])
            if (text.size == 0) {
                out.add(ConsoleLine("(nil)", "nil", indent))
            } else {
                for (part in text.split("\n")) {
                    out.add(ConsoleLine(part, "value", indent))
                }
            }
            i += 1
        }
        if (items.size > limit) {
            out.add(ConsoleLine(tf("console.omitted", [(items.size - limit).toString()]), "note", indent))
        }
        return out.toArray()
    }
    out.add(ConsoleLine(label + "[" + items.size.toString() + "]", "meta", indent))
    var i: Int64 = 0
    while (i < limit) {
        let child = replyLines(items[i], indent + 1)
        if (child.size > 0) {
            child[0].text = (i + 1).toString() + ". " + child[0].text
            for (line in child) {
                out.add(line)
            }
        }
        i += 1
    }
    if (items.size > limit) {
        out.add(ConsoleLine(tf("console.omitted", [(items.size - limit).toString()]),
            "note", indent + 1))
    }
    return out.toArray()
}

/** 命令回显与错误提示也统一成行，便于输出上限按同一套规则统计。 */
public func textLine(text: String): ConsoleLine {
    return ConsoleLine(text, "value", 0)
}

public func textLineKind(text: String, kind: String): ConsoleLine {
    return ConsoleLine(text, kind, 0)
}

// ---------------------------------------------------------------- 快捷键

public const ACT_NONE: String = ""
public const ACT_TERMINAL: String = "terminal"
public const ACT_SEARCH: String = "search"
public const ACT_REFRESH: String = "refresh"
public const ACT_BACK: String = "back"

public const LAYER_NONE: String = "none"
public const LAYER_MODAL: String = "modal"
public const LAYER_OVERLAY: String = "overlay"
public const LAYER_DRAWER: String = "drawer"
public const LAYER_PAGE: String = "page"

/** 给定当前层级状态，决定 Esc 应该退哪一层。 */
public func backTarget(hasModal: Bool, overlayKind: String, drawerOpen: Bool): String {
    if (hasModal) {
        return LAYER_MODAL
    }
    if (overlayKind.size > 0 && overlayKind != LAYER_NONE) {
        return LAYER_OVERLAY
    }
    if (drawerOpen) {
        return LAYER_DRAWER
    }
    return LAYER_PAGE
}

public const KEY_K_SHORTCUT: Int64 = 2027
public const KEY_F_SHORTCUT: Int64 = 2022
public const KEY_R_SHORTCUT: Int64 = 2034
public const KEY_ESCAPE_SHORTCUT: Int64 = 2070
public const KEY_SLASH_SHORTCUT: Int64 = 2064

/** 判定一个按键；PC 上 Ctrl 与 Cmd 都接受。 */
public func shortcutOf(keyCode: Int64, ctrl: Bool, meta: Bool, shift: Bool): String {
    let mod = ctrl || meta
    if (keyCode == KEY_ESCAPE_SHORTCUT) {
        return ACT_BACK
    }
    if (!mod) {
        return ACT_NONE
    }
    if (keyCode == KEY_K_SHORTCUT) {
        return ACT_TERMINAL
    }
    if (keyCode == KEY_F_SHORTCUT) {
        return ACT_SEARCH
    }
    if (keyCode == KEY_R_SHORTCUT && !shift) {
        return ACT_REFRESH
    }
    return ACT_NONE
}

/** 界面上展示的按键提示。 */
public func shortcutHint(action: String): String {
    if (action == ACT_TERMINAL) {
        return "Ctrl+K"
    }
    if (action == ACT_SEARCH) {
        return "Ctrl+F"
    }
    if (action == ACT_REFRESH) {
        return "Ctrl+R"
    }
    if (action == ACT_BACK) {
        return "Esc"
    }
    return ""
}

// ---------------------------------------------------------------- 常用指令

public let MAX_SHORTCUT_ENTRIES: Int64 = 50

public class ConsoleShortcutEntry {
    public let name: String
    public var count: Int64
    public var lastUsed: Int64

    public init(name: String, count: Int64, lastUsed: Int64) {
        this.name = name
        this.count = count
        this.lastUsed = lastUsed
    }
}

/** 取第一个 token 大写归一；空输入返回空串。 */
public func normalizeCommandName(text: String): String {
    let trimmed = trimWhitespace(text)
    if (trimmed.size == 0) {
        return ""
    }
    let parts = splitWhitespaceTokens(trimmed)
    return if (parts.size > 0) { parts[0].toAsciiUpper() } else { "" }
}

public class ConsoleShortcuts {
    private let entries = HashMap<String, ConsoleShortcutEntry>()

    public init() {}

    /** 记录一次真实下发；nowMs 由调用方给，逻辑层不碰系统时钟。 */
    public func record(text: String, nowMs: Int64): Unit {
        let name = normalizeCommandName(text)
        if (name.size == 0) {
            return
        }
        match (this.entries.get(name)) {
            case Some(existing) =>
                existing.count += 1
                existing.lastUsed = nowMs
            case None =>
                this.entries[name] = ConsoleShortcutEntry(name, 1, nowMs)
        }
        if (this.entries.size > MAX_SHORTCUT_ENTRIES) {
            var oldestName = ""
            var oldest = 9223372036854775807
            for ((key, entry) in this.entries) {
                if (entry.lastUsed < oldest) {
                    oldest = entry.lastUsed
                    oldestName = key
                }
            }
            if (oldestName.size > 0) {
                this.entries.remove(oldestName)
            }
        }
    }

    /** 次数降序；次数相同按最近使用降序。 */
    public func top(limit: Int64): Array<String> {
        let list = ArrayList<ConsoleShortcutEntry>()
        for ((_key, entry) in this.entries) {
            list.add(entry)
        }
        // 插入排序：次数降序、最近使用降序
        var i: Int64 = 1
        while (i < list.size) {
            let current = list[i]
            var j = i - 1
            while (j >= 0 && comesBefore(current, list[j])) {
                list[j + 1] = list[j]
                j -= 1
            }
            list[j + 1] = current
            i += 1
        }
        let out = ArrayList<String>()
        var k: Int64 = 0
        while (k < list.size && k < limit) {
            out.add(list[k].name)
            k += 1
        }
        return out.toArray()
    }

    /** 手写序列化而非 JSON：指令名是大写字母数字，用分隔符格式最省事。 */
    public func toJson(): String {
        let parts = ArrayList<String>()
        for ((_key, entry) in this.entries) {
            parts.add(entry.name + ":" + entry.count.toString() + ":" + entry.lastUsed.toString())
        }
        return "v1|" + joinText(parts.toArray(), ",")
    }

    /** 损坏数据回退为空统计：一个坏字节不该让终端打不开。 */
    public static func fromJson(text: String): ConsoleShortcuts {
        let stats = ConsoleShortcuts()
        if (!text.startsWith("v1|")) {
            return stats
        }
        let body = text[3..text.size]
        if (body.size == 0) {
            return stats
        }
        for (part in body.split(",")) {
            let fields = part.split(":")
            if (fields.size != 3 || fields[0].size == 0) {
                continue
            }
            var count: Int64 = 0
            var lastUsed: Int64 = 0
            try {
                count = Int64.parse(fields[1])
                lastUsed = Int64.parse(fields[2])
            } catch (err: Exception) {
                continue
            }
            if (count <= 0) {
                continue
            }
            stats.entries[fields[0]] = ConsoleShortcutEntry(fields[0], count, lastUsed)
        }
        return stats
    }
}

func comesBefore(a: ConsoleShortcutEntry, b: ConsoleShortcutEntry): Bool {
    if (a.count != b.count) {
        return a.count > b.count
    }
    return a.lastUsed > b.lastUsed
}

