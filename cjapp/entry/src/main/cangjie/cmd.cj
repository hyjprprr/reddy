package ohos_app_cangjie_entry

import std.collection.ArrayList
import ohos.data.preferences.*
import kit.AbilityKit.UIAbilityContext

/*
 * Console: command line parsing, execution and history.
 * Parsing only understands quotes and whitespace, enough for `SET k "a b"`.
 */
class CmdResult {
    var lines: ArrayList<String>
    var isError: Bool

    init(lines: ArrayList<String>, isError: Bool) {
        this.lines = lines
        this.isError = isError
    }
}

let HISTORY_STORE: String = "reddy_ui"
let HISTORY_KEY: String = "cmd.history"
let HISTORY_LIMIT: Int64 = 40
let HISTORY_SEP: String = "\u{1F}"

func parseCommandLine(line: String): ArrayList<String> {
    let tokens = ArrayList<String>()
    let current = ArrayList<UInt8>()
    var quoteCode: UInt8 = 0
    var started = false
    for (ch in line.toArray()) {
        let code = ch
        let isQuote = code == 0x22 || code == 0x27
        let isSpace = code == 0x20 || code == 0x09
        if (isQuote && quoteCode == 0) {
            quoteCode = code
            started = true
            continue
        }
        if (isQuote && quoteCode == code) {
            quoteCode = 0
            continue
        }
        if (isSpace && quoteCode == 0) {
            if (started) {
                tokens.add(String.fromUtf8(current.toArray()))
                current.clear()
                started = false
            }
            continue
        }
        current.add(ch)
        started = true
    }
    if (started) {
        tokens.add(String.fromUtf8(current.toArray()))
    }
    return tokens
}

func executeCommandLine(conn: RedisConn, line: String): CmdResult {
    let tokens = parseCommandLine(line.trimAscii())
    if (tokens.size == 0) {
        return CmdResult(ArrayList<String>(), false)
    }
    let command = tokens[0].toAsciiUpper()
    let args = ArrayList<String>()
    for (i in 1..tokens.size) {
        args.add(tokens[i])
    }
    let reply = conn.runArray(command, args)
    if (reply.size == 1 && reply[0].startsWith("ERR")) {
        return CmdResult(reply, true)
    }
    return CmdResult(reply, false)
}

func loadHistory(context: UIAbilityContext): ArrayList<String> {
    let result = ArrayList<String>()
    try {
        let preferences = Preferences.getPreferences(context, HISTORY_STORE)
        let value = preferences.get(HISTORY_KEY, StringData(""))
        var text = ""
        match (value) {
            case StringData(raw) => text = raw
            case _ => text = ""
        }
        if (text.size == 0) {
            return result
        }
        for (part in text.split(HISTORY_SEP)) {
            if (part.size > 0) {
                result.add(part)
            }
        }
    } catch (err: Exception) {
        ()
    }
    return result
}

func saveHistory(context: UIAbilityContext, items: ArrayList<String>): Unit {
    try {
        var text = ""
        for (item in items) {
            if (text.size > 0) {
                text = text + HISTORY_SEP
            }
            text = text + item
        }
        let preferences = Preferences.getPreferences(context, HISTORY_STORE)
        preferences.put(HISTORY_KEY, StringData(text))
        preferences.flush()
    } catch (err: Exception) {
        ()
    }
}

func pushHistory(items: ArrayList<String>, line: String): ArrayList<String> {
    let next = ArrayList<String>()
    let trimmed = line.trimAscii()
    if (trimmed.size > 0) {
        next.add(trimmed)
    }
    for (item in items) {
        if (item != trimmed && next.size < HISTORY_LIMIT) {
            next.add(item)
        }
    }
    return next
}
