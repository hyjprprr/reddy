package reddy_engine

import std.collection.ArrayList
import std.convert.Parsable
import reddy_engine.core.trimWhitespace
import reddy_engine.i18n.tr
import reddy_engine.format.parseJson
import reddy_engine.format.JsonNode
import reddy_engine.format.J_OBJECT

/**
 * 日志脱敏与内存环形缓冲的纯逻辑。
 * 只要连接配置、命令与错误消息进入日志，就有把密码写进磁盘的风险；
 * 宁可多遮一处，也不要少遮一处。落盘与 hilog 仍由宿主负责。
 */
public let REDACTED: String = "<redacted>"
public let MAX_LOG_BUFFER: Int64 = 400
public let MAX_LOG_FILE_BYTES: Int64 = 256 * 1024
let SENSITIVE_FIELDS: Array<String> = [
    "password",
    "passwd",
    "pwd",
    "token",
    "secret",
    "requirepass",
    "masterauth",
    "authorization"
]
public let LOG_CATEGORIES: Array<String> = ["app", "conn", "data", "ui"]

func runeLower(value: Rune): Rune {
    if (value >= r'A' && value <= r'Z') {
        return Rune(UInt32(Int64(UInt32(value)) + 32))
    }
    return value
}

func runesEqualIgnoreCase(text: Array<Rune>, start: Int64, word: String): Bool {
    let target = word.toRuneArray()
    if (start + target.size > text.size) {
        return false
    }
    var i: Int64 = 0
    while (i < target.size) {
        if (runeLower(text[start + i]) != runeLower(target[i])) {
            return false
        }
        i += 1
    }
    return true
}

func runesEqual(text: Array<Rune>, start: Int64, word: String): Bool {
    let target = word.toRuneArray()
    if (start + target.size > text.size) {
        return false
    }
    var i: Int64 = 0
    while (i < target.size) {
        if (text[start + i] != target[i]) {
            return false
        }
        i += 1
    }
    return true
}

func runeIsSpace(value: Rune): Bool {
    return value == r' ' || value == r'\t' || value == r'\n' || value == r'\r'
}

func runeIsValueEnd(value: Rune): Bool {
    return value == r'"' || runeIsSpace(value) || value == r',' || value == r';' || value == r'}' || value == r']'
}

func appendRunes(builder: StringBuilder, runes: Array<Rune>, from: Int64, to: Int64): Unit {
    var i = from
    while (i < to) {
        builder.append(runes[i])
        i += 1
    }
}

func indexOfUpper(args: Array<String>, word: String): Int64 {
    var i: Int64 = 0
    while (i < args.size) {
        if (args[i].toAsciiUpper() == word) {
            return i
        }
        i += 1
    }
    return -1
}

func isSensitiveField(name: String): Bool {
    return SENSITIVE_FIELDS.contains(name.toAsciiLower())
}

/** 按命令语义脱敏参数，保留命令名与非敏感参数，便于排查。 */
public func redactArgs(args: Array<String>): Array<String> {
    let out = ArrayList<String>()
    for (arg in args) {
        out.add(arg)
    }
    if (out.size == 0) {
        return out.toArray()
    }
    let command = out[0].toAsciiUpper()
    if (command == "AUTH") {
        if (out.size == 2) {
            out[1] = REDACTED
        } else if (out.size >= 3) {
            out[2] = REDACTED
        }
        return out.toArray()
    }
    if (command == "HELLO") {
        let authAt = indexOfUpper(out.toArray(), "AUTH")
        if (authAt >= 0 && authAt + 2 < out.size) {
            out[authAt + 2] = REDACTED
        }
        return out.toArray()
    }
    if (command == "CONFIG" && out.size >= 4 && out[1].toAsciiUpper() == "SET") {
        if (isSensitiveField(out[2])) {
            out[3] = REDACTED
        }
        return out.toArray()
    }
    if (command == "ACL" && out.size >= 3 && out[1].toAsciiUpper() == "SETUSER") {
        var i: Int64 = 2
        while (i < out.size) {
            let token = out[i]
            if (token.startsWith(">") || token.startsWith("#") || token.startsWith("<")) {
                out[i] = token[0..1] + REDACTED
            }
            i += 1
        }
        return out.toArray()
    }
    if (command == "MIGRATE") {
        let authAt = indexOfUpper(out.toArray(), "AUTH")
        if (authAt >= 0 && authAt + 1 < out.size) {
            out[authAt + 1] = REDACTED
        }
        let auth2At = indexOfUpper(out.toArray(), "AUTH2")
        if (auth2At >= 0 && auth2At + 2 < out.size) {
            out[auth2At + 2] = REDACTED
        }
        return out.toArray()
    }
    return out.toArray()
}

func redactSensitivePairs(runes: Array<Rune>): String {
    let builder = StringBuilder()
    var i: Int64 = 0
    while (i < runes.size) {
        var matched = false
        for (field in SENSITIVE_FIELDS) {
            if (!runesEqualIgnoreCase(runes, i, field)) {
                continue
            }
            var cursor = i + field.toRuneArray().size
            if (cursor < runes.size && runes[cursor] == r'"') {
                cursor += 1
            }
            while (cursor < runes.size && runeIsSpace(runes[cursor])) {
                cursor += 1
            }
            if (cursor >= runes.size || (runes[cursor] != r':' && runes[cursor] != r'=')) {
                continue
            }
            cursor += 1
            while (cursor < runes.size && runeIsSpace(runes[cursor])) {
                cursor += 1
            }
            if (cursor >= runes.size) {
                continue
            }
            if (runes[cursor] == r'"') {
                cursor += 1
            }
            let valueStart = cursor
            while (cursor < runes.size && !runeIsValueEnd(runes[cursor])) {
                cursor += 1
            }
            if (cursor == valueStart) {
                continue
            }
            appendRunes(builder, runes, i, valueStart)
            builder.append(REDACTED)
            i = cursor
            matched = true
            break
        }
        if (!matched) {
            builder.append(runes[i])
            i += 1
        }
    }
    return builder.toString()
}

func redactRedisUrls(text: String): String {
    let runes = text.toRuneArray()
    let builder = StringBuilder()
    var i: Int64 = 0
    while (i < runes.size) {
        if (runesEqual(runes, i, "redis://") || runesEqual(runes, i, "rediss://")) {
            let prefixLength = if (runesEqual(runes, i, "rediss://")) {
                9
            } else {
                8
            }
            var cursor = i + prefixLength
            var authEnd: Int64 = -1
            while (cursor < runes.size && !runeIsSpace(runes[cursor]) && runes[cursor] != r'/') {
                if (runes[cursor] == r'@') {
                    authEnd = cursor
                    break
                }
                cursor += 1
            }
            if (authEnd > 0) {
                var colon: Int64 = -1
                var k = i + prefixLength
                while (k < authEnd) {
                    if (runes[k] == r':') {
                        colon = k
                        break
                    }
                    k += 1
                }
                if (colon >= 0) {
                    appendRunes(builder, runes, i, colon + 1)
                    builder.append(REDACTED)
                    i = authEnd
                    continue
                }
            }
        }
        builder.append(runes[i])
        i += 1
    }
    return builder.toString()
}

/** 按文本模式脱敏，用于日志消息、错误消息与导出的诊断信息。 */
public func redactLine(text: String): String {
    if (text.size == 0) {
        return text
    }
    return redactRedisUrls(redactSensitivePairs(text.toRuneArray()))
}

/** 分类标签按当前生效语言取文案；历史日志正文仍保持生成时原文。 */
public func logCategoryLabel(category: String): String {
    if (category == "conn") {
        return tr("log.category.conn")
    }
    if (category == "data") {
        return tr("log.category.data")
    }
    if (category == "ui") {
        return tr("log.category.ui")
    }
    return tr("log.category.app")
}

public func normalizeLogCategory(category: String): String {
    if (LOG_CATEGORIES.contains(category)) {
        return category
    }
    return "app"
}

/** 单条日志：时间为毫秒时间戳，消息已经过 Logger 的脱敏管线。 */
public class LogEntry {
    public var time: Int64 = 0
    public var level: String = "I"
    public var category: String = "app"
    public var message: String = ""

    public init() {}

    public init(time: Int64, level: String, category: String, message: String) {
        this.time = time
        this.level = level
        this.category = category
        this.message = message
    }
}

public func serializeLogEntry(entry: LogEntry): String {
    return "{\"time\":" + entry.time.toString() + ",\"level\":\"" + escapeLogJson(entry.level) + "\",\"category\":\"" +
        escapeLogJson(entry.category) + "\",\"message\":\"" + escapeLogJson(entry.message) + "\"}"
}

func escapeLogJson(text: String): String {
    let builder = StringBuilder()
    for (r in text.toRuneArray()) {
        if (r == r'"') {
            builder.append("\\\"")
        } else if (r == r'\\') {
            builder.append("\\\\")
        } else if (r == r'\n') {
            builder.append("\\n")
        } else if (r == r'\r') {
            builder.append("\\r")
        } else if (r == r'\t') {
            builder.append("\\t")
        } else {
            builder.append(r)
        }
    }
    return builder.toString()
}

func logTimeOf(node: JsonNode): ?Int64 {
    let raw = node.text
    if (raw.size == 0) {
        return None
    }
    try {
        return Some(Int64.parse(raw))
    } catch (err: Exception) {
        return None
    }
}

/** 解析一行磁盘日志；乱码/损坏行返回 None。 */
public func parseLogLine(line: String): ?LogEntry {
    let trimmed = trimWhitespace(line)
    if (trimmed.size == 0) {
        return None
    }
    let parsed = parseJson(trimmed)
    if (!parsed.ok || parsed.top != J_OBJECT) {
        return None
    }
    let root = parsed.node
    let timeNode = fieldOf(root, "time")
    let messageNode = fieldOf(root, "message")
    if (timeNode.isNone() || messageNode.isNone()) {
        return None
    }
    let time = match (timeNode) {
        case Some(node) => match (logTimeOf(node)) {
            case Some(value) => value
            case None => return None
        }
        case None => return None
    }
    let message = match (messageNode) {
        case Some(node) => node.text
        case None => ""
    }
    let entry = LogEntry(time, textOfNode(fieldOf(root, "level")),
        normalizeLogCategory(textOfNode(fieldOf(root, "category"))), message)
    if (entry.level.size == 0) {
        entry.level = "I"
    }
    return Some(entry)
}

/** 内存环形缓冲：达到上限淘汰最旧记录；供设置页日志栏即时查看。 */
public class LogBuffer {
    private let buffer = ArrayList<LogEntry>()
    private var limit: Int64 = MAX_LOG_BUFFER

    public init() {}

    /** 调整保留上限：立即按新上限淘汰最旧记录。 */
    public func setLimit(value: Int64): Unit {
        if (value <= 0) {
            return
        }
        this.limit = value
        this.trim()
    }

    public func capacity(): Int64 {
        return this.limit
    }

    public func record(level: String, category: String, message: String, time: Int64): Unit {
        this.buffer.add(LogEntry(time, level, normalizeLogCategory(category), message))
        this.trim()
    }

    public func loadLine(line: String): Bool {
        match (parseLogLine(line)) {
            case Some(entry) =>
                this.buffer.add(entry)
                this.trim()
                return true
            case None => return false
        }
    }

    public func entries(): Array<LogEntry> {
        let out = ArrayList<LogEntry>()
        for (entry in this.buffer) {
            let copy = LogEntry(entry.time, entry.level, entry.category, entry.message)
            out.add(copy)
        }
        return out.toArray()
    }

    public func size(): Int64 {
        return this.buffer.size
    }

    public func clear(): Unit {
        this.buffer.clear()
    }

    func trim(): Unit {
        while (this.buffer.size > this.limit) {
            this.buffer.remove(at: 0)
        }
    }
}
