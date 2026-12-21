package ohos_app_cangjie_entry

import std.collection.ArrayList
import ohos.data.preferences.*
import kit.AbilityKit.UIAbilityContext
import reddy_engine.ConsoleShortcuts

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

let SHORTCUT_STORE: String = "reddy_ui"
let SHORTCUT_KEY: String = "cmd.shortcuts"

/** 常用命令表：补全只按前缀匹配，不做语法校验。 */
let REDIS_COMMANDS: Array<String> = [
    "APPEND", "AUTH", "BITCOUNT", "BITFIELD", "BITOP", "BITPOS", "BLPOP", "BRPOP",
    "CLIENT", "CLUSTER", "COMMAND", "CONFIG", "DBSIZE", "DECR", "DECRBY", "DEL",
    "DUMP", "ECHO", "EVAL", "EVALSHA", "EXISTS", "EXPIRE", "EXPIREAT", "FLUSHALL",
    "FLUSHDB", "GEOADD", "GEODIST", "GEOHASH", "GEOPOS", "GEOSEARCH", "GET", "GETDEL",
    "GETRANGE", "GETSET", "HDEL", "HEXISTS", "HGET", "HGETALL", "HINCRBY", "HKEYS",
    "HLEN", "HMGET", "HMSET", "HRANDFIELD", "HSCAN", "HSET", "HSETNX", "HSTRLEN",
    "HVALS", "INCR", "INCRBY", "INCRBYFLOAT", "INFO", "KEYS", "LASTSAVE", "LATENCY",
    "LINDEX", "LINSERT", "LLEN", "LPOP", "LPOS", "LPUSH", "LPUSHX", "LRANGE",
    "LREM", "LSET", "LTRIM", "MEMORY", "MGET", "MOVE", "MSET", "MSETNX",
    "MULTI", "OBJECT", "PERSIST", "PEXPIRE", "PFADD", "PFCOUNT", "PFMERGE", "PING",
    "PSETEX", "PSUBSCRIBE", "PTTL", "PUBLISH", "PUBSUB", "PUNSUBSCRIBE", "QUIT", "RANDOMKEY",
    "RENAME", "RENAMENX", "RESTORE", "ROLE", "RPOP", "RPOPLPUSH", "RPUSH", "RPUSHX",
    "SADD", "SCAN", "SCARD", "SCRIPT", "SDIFF", "SDIFFSTORE", "SELECT", "SET",
    "SETBIT", "SETEX", "SETNX", "SETRANGE", "SHUTDOWN", "SINTER", "SINTERSTORE", "SISMEMBER",
    "SLAVEOF", "SLOWLOG", "SMEMBERS", "SMISMEMBER", "SMOVE", "SORT", "SPOP", "SRANDMEMBER",
    "SREM", "SSCAN", "STRLEN", "SUBSCRIBE", "SUNION", "SUNIONSTORE", "SWAPDB", "TIME",
    "TOUCH", "TTL", "TYPE", "UNLINK", "UNSUBSCRIBE", "UNWATCH", "WATCH", "XACK",
    "XADD", "XAUTOCLAIM", "XCLAIM", "XDEL", "XGROUP", "XINFO", "XLEN", "XPENDING",
    "XRANGE", "XREAD", "XREADGROUP", "XREVRANGE", "XTRIM", "ZADD", "ZCARD", "ZCOUNT",
    "ZDIFF", "ZINCRBY", "ZINTER", "ZLEXCOUNT", "ZMSCORE", "ZPOPMAX", "ZPOPMIN", "ZRANDMEMBER",
    "ZRANGE", "ZRANGEBYLEX", "ZRANGEBYSCORE", "ZRANK", "ZREM", "ZREMRANGEBYLEX", "ZREMRANGEBYRANK",
    "ZREMRANGEBYSCORE", "ZREVRANGE", "ZREVRANGEBYLEX", "ZREVRANGEBYSCORE", "ZREVRANK", "ZSCAN", "ZSCORE",
    "ZUNION"
]

func arrayToList(items: Array<String>): ArrayList<String> {
    let out = ArrayList<String>()
    for (item in items) {
        out.add(item)
    }
    return out
}

func loadShortcutStats(): ConsoleShortcuts {
    return ConsoleShortcuts.fromJson(readPreference(SHORTCUT_STORE, SHORTCUT_KEY))
}

func saveShortcutStats(stats: ConsoleShortcuts): Unit {
    writePreference(SHORTCUT_STORE, SHORTCUT_KEY, stats.toJson())
}
