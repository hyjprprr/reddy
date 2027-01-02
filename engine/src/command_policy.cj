package reddy_engine

import reddy_engine.i18n.{tr, tf}

/**
 * 写命令与高危命令的内置分类表。
 * 与 ArkTS 侧 `domain/policy/CommandPolicy.ets` 保持逐项一致；W1 期间两侧共存，
 * 待命令出口全部迁入仓颉后由 ArkTS 侧删除，此处成为唯一真相源。
 */
let WRITE_COMMANDS: Array<String> = [
    "SET",
    "SETEX",
    "PSETEX",
    "SETNX",
    "GETSET",
    "GETDEL",
    "GETEX",
    "MSET",
    "MSETNX",
    "DEL",
    "UNLINK",
    "EXPIRE",
    "EXPIREAT",
    "PEXPIRE",
    "PEXPIREAT",
    "PERSIST",
    "RENAME",
    "RENAMENX",
    "MOVE",
    "COPY",
    "SWAPDB",
    "MIGRATE",
    "RESTORE",
    "REPLICAOF",
    "SLAVEOF",
    "INCR",
    "DECR",
    "INCRBY",
    "DECRBY",
    "INCRBYFLOAT",
    "APPEND",
    "SETRANGE",
    "BITFIELD",
    "SETBIT",
    "BITOP",
    "HSET",
    "HSETNX",
    "HMSET",
    "HDEL",
    "HINCRBY",
    "HINCRBYFLOAT",
    "RPUSH",
    "LPUSH",
    "RPUSHX",
    "LPUSHX",
    "LSET",
    "LINSERT",
    "LPOP",
    "RPOP",
    "LREM",
    "LTRIM",
    "RPOPLPUSH",
    "BRPOPLPUSH",
    "BLPOP",
    "BRPOP",
    "SADD",
    "SREM",
    "SMOVE",
    "SPOP",
    "SINTERSTORE",
    "SUNIONSTORE",
    "SDIFFSTORE",
    "ZADD",
    "ZINCRBY",
    "ZREM",
    "ZREMRANGEBYLEX",
    "ZREMRANGEBYRANK",
    "ZREMRANGEBYSCORE",
    "ZPOPMIN",
    "ZPOPMAX",
    "BZPOPMIN",
    "BZPOPMAX",
    "ZINTERSTORE",
    "ZUNIONSTORE",
    "ZDIFFSTORE",
    "ZRANGESTORE",
    "XADD",
    "XDEL",
    "XTRIM",
    "XACK",
    "XCLAIM",
    "XAUTOCLAIM",
    "XGROUP",
    "XSETID",
    "XREADGROUP",
    "PFADD",
    "PFMERGE",
    "GEOADD",
    "GEOSEARCHSTORE",
    "FLUSHDB",
    "FLUSHALL",
    "EVAL",
    "EVALSHA",
    "FCALL",
    "SHUTDOWN",
    "DEBUG"
]
let DANGEROUS_COMMANDS: Array<String> = [
    "FLUSHDB",
    "FLUSHALL",
    "SHUTDOWN",
    "DEBUG",
    "MIGRATE",
    "SWAPDB",
    "REPLICAOF",
    "SLAVEOF"
]

/** 设置页只读展示的内置高危清单：可查看，不提供移除入口。 */
public let DANGEROUS_LABELS: Array<String> = [
    "FLUSHDB",
    "FLUSHALL",
    "SHUTDOWN",
    "DEBUG",
    "MIGRATE",
    "SWAPDB",
    "REPLICAOF",
    "SLAVEOF",
    "CONFIG SET",
    "CONFIG REWRITE",
    "SCRIPT FLUSH",
    "FUNCTION FLUSH"
]
public const CONFIRM_ALWAYS: String = "always"
public const CONFIRM_HIGH: String = "high"
public const CONFIRM_OFF: String = "off"

func containsCommand(table: Array<String>, name: String): Bool {
    for (command in table) {
        if (command == name) {
            return true
        }
    }
    return false
}

func normalized(value: String): String {
    return value.trimAscii().toAsciiUpper()
}

public func commandName(args: Array<String>): String {
    if (args.size == 0) {
        return ""
    }
    return normalized(args[0])
}

func subcommand(args: Array<String>): String {
    if (args.size <= 1) {
        return ""
    }
    return normalized(args[1])
}

func hasArgument(args: Array<String>, value: String): Bool {
    for (arg in args) {
        if (normalized(arg) == value) {
            return true
        }
    }
    return false
}

/** 第二个参数才决定写性质：CONFIG GET 只读、CONFIG SET 写。 */
public func isSubcommandWrite(args: Array<String>): Bool {
    let name = commandName(args)
    let sub = subcommand(args)
    if (name == "CONFIG") {
        return sub == "SET" || sub == "REWRITE"
    }
    if (name == "SCRIPT") {
        return sub == "FLUSH" || sub == "LOAD" || sub == "DELETE"
    }
    if (name == "FUNCTION") {
        return sub == "LOAD" || sub == "DELETE" || sub == "FLUSH" || sub == "RESTORE"
    }
    if (name == "SORT") {
        return hasArgument(args, "STORE")
    }
    if (name == "CLIENT") {
        return sub == "SETNAME" || sub == "SETINFO" || sub == "NO-EVICT" || sub == "NO-TOUCH" || sub == "UNPAUSE" ||
            sub == "UNBLOCK" || sub == "TRACKING" || sub == "KILL"
    }
    if (name == "ACL") {
        return sub != "LIST" && sub != "GETUSER" && sub != "WHOAMI" && sub != "HELP" && sub != "CAT" && sub != "GENPASS" &&
            sub != "LOG" && sub != "DRYRUN"
    }
    if (name == "MEMORY") {
        return sub == "PURGE"
    }
    return false
}

/** 带子命令的高危判定。 */
public func isSubcommandDangerous(args: Array<String>): Bool {
    let name = commandName(args)
    let sub = subcommand(args)
    return (name == "CONFIG" && (sub == "SET" || sub == "REWRITE")) || (name == "SCRIPT" && sub == "FLUSH") || (name ==
        "FUNCTION" && sub == "FLUSH")
}

/** 按单个命令名判定（会话只读拦截沿用该入口）。 */
public func isWriteCommand(name: String): Bool {
    let normalizedName = normalized(name)
    if (normalizedName.size == 0) {
        return false
    }
    return containsCommand(WRITE_COMMANDS, normalizedName)
}

/** 按完整参数判定写性质（含子命令）。 */
public func isWriteCommandArgs(args: Array<String>): Bool {
    let name = commandName(args)
    if (name.size == 0) {
        return false
    }
    return containsCommand(WRITE_COMMANDS, name) || isSubcommandWrite(args)
}

public func isDangerousCommand(args: Array<String>): Bool {
    let name = commandName(args)
    if (name.size == 0) {
        return false
    }
    return containsCommand(DANGEROUS_COMMANDS, name) || isSubcommandDangerous(args)
}

/** 是否需要二次确认：每次=所有写命令；仅高危=高危集合；关闭=不确认。 */
public func needsConfirm(args: Array<String>, strategy: String, sessionExempt: Bool): Bool {
    if (sessionExempt || strategy == CONFIRM_OFF) {
        return false
    }
    if (isDangerousCommand(args)) {
        return true
    }
    if (strategy != CONFIRM_ALWAYS) {
        return false
    }
    return isWriteCommandArgs(args)
}

/** 确认文案里的受影响范围：FLUSHDB 类命令附带库号与当前键数。 */
public func confirmScope(args: Array<String>, db: Int64, keyCount: Int64): String {
    let name = commandName(args)
    if (name == "FLUSHALL") {
        return tf("cmd.scope.allDbs", [keyCount.toString()])
    }
    if (name == "FLUSHDB") {
        return tf("cmd.scope.currentDb", [db.toString(), keyCount.toString()])
    }
    if (name == "CONFIG" || name == "SHUTDOWN" || name == "DEBUG" || name == "SCRIPT") {
        return tr("cmd.scope.global")
    }
    return tr("cmd.scope.connection")
}

public func nextListCursor(offset: Int64, batch: Int64, returned: Int64): String {
    if (returned >= batch) {
        return (offset + batch).toString()
    }
    return "0"
}

public func zsetPageHasMore(returnedCount: Int64, batch: Int64): Bool {
    return returnedCount >= batch * 2
}
