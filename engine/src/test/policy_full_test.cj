package reddy_engine.test

import reddy_engine.*
import reddy_engine.i18n.tf
import std.unittest.*
import std.unittest.testmacro.*

let WRITE_SAMPLES: Array<String> = [
    "SET",
    "set",
    "SETEX",
    "SETNX",
    "GETSET",
    "GETDEL",
    "GETEX",
    "MSET",
    "DEL",
    "UNLINK",
    "EXPIRE",
    "PERSIST",
    "RENAME",
    "MOVE",
    "COPY",
    "RESTORE",
    "REPLICAOF",
    "SLAVEOF",
    "INCR",
    "DECR",
    "APPEND",
    "SETRANGE",
    "BITFIELD",
    "BITOP",
    "HSET",
    "HDEL",
    "HINCRBYFLOAT",
    "RPUSH",
    "LPUSH",
    "LSET",
    "LREM",
    "LTRIM",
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
    "ZREMRANGEBYSCORE",
    "ZINTERSTORE",
    "ZUNIONSTORE",
    "ZDIFFSTORE",
    "ZRANGESTORE",
    "XADD",
    "XDEL",
    "XACK",
    "XGROUP",
    "XREADGROUP",
    "PFADD",
    "PFMERGE",
    "GEOADD",
    "GEOSEARCHSTORE",
    "EVAL",
    "EVALSHA",
    "FCALL",
    "FLUSHDB",
    "FLUSHALL",
    "SHUTDOWN",
    "DEBUG"
]
let READ_SAMPLES: Array<String> = [
    "GET",
    "MGET",
    "TYPE",
    "TTL",
    "PTTL",
    "EXPIRETIME",
    "PEXPIRETIME",
    "OBJECT",
    "SCAN",
    "KEYS",
    "HGET",
    "HGETALL",
    "HSCAN",
    "LRANGE",
    "LLEN",
    "LPOS",
    "SMEMBERS",
    "SSCAN",
    "SMISMEMBER",
    "ZRANGE",
    "ZSCORE",
    "ZRANGEBYLEX",
    "XRANGE",
    "XINFO",
    "XREAD",
    "PFCOUNT",
    "GEOSEARCH",
    "GEOPOS",
    "BITCOUNT",
    "BITFIELD_RO",
    "LCS",
    "INFO",
    "PING",
    "DBSIZE",
    "CLIENT",
    "HELLO",
    "CONFIG",
    "SCRIPT",
    "FUNCTION",
    "MONITOR",
    "SUBSCRIBE",
    "WAIT"
]

@Test
func testAllWriteCommandsAreRejected(): Unit {
    for (command in WRITE_SAMPLES) {
        @Expect(isWriteCommandArgs([command, "k", "v"]), true)
    }
}

@Test
func testAllReadCommandsAreAllowed(): Unit {
    for (command in READ_SAMPLES) {
        @Expect(isWriteCommandArgs([command]), false)
    }
}

@Test
func testSubcommandWriteClassification(): Unit {
    @Expect(isWriteCommandArgs(["CONFIG", "GET", "maxmemory"]), false)
    @Expect(isWriteCommandArgs(["CONFIG", "SET", "maxmemory", "1gb"]), true)
    @Expect(isWriteCommandArgs(["SCRIPT", "EXISTS", "abc"]), false)
    @Expect(isWriteCommandArgs(["SCRIPT", "FLUSH"]), true)
    @Expect(isWriteCommandArgs(["FUNCTION", "LIST"]), false)
    @Expect(isWriteCommandArgs(["FUNCTION", "LOAD", "x"]), true)
    @Expect(isWriteCommandArgs(["SORT", "k", "ALPHA"]), false)
    @Expect(isWriteCommandArgs(["SORT", "k", "ALPHA", "STORE", "dst"]), true)
    @Expect(isWriteCommandArgs(["CLIENT", "GETNAME"]), false)
    @Expect(isWriteCommandArgs(["CLIENT", "SETNAME", "reddy"]), true)
    @Expect(isWriteCommandArgs(["ACL", "LIST"]), false)
    @Expect(isWriteCommandArgs(["ACL", "SETUSER", "u", "on"]), true)
    @Expect(isWriteCommandArgs(["MEMORY", "STATS"]), false)
    @Expect(isWriteCommandArgs(["MEMORY", "PURGE"]), true)
    @Expect(isWriteCommandArgs([]), false)
}

@Test
func testDangerousClassification(): Unit {
    let dangerous = ["FLUSHDB", "FLUSHALL", "SHUTDOWN", "DEBUG", "MIGRATE", "SWAPDB", "REPLICAOF", "SLAVEOF"]
    for (command in dangerous) {
        @Expect(isDangerousCommand([command]), true)
    }
    @Expect(isDangerousCommand(["CONFIG", "SET", "x", "y"]), true)
    @Expect(isDangerousCommand(["CONFIG", "REWRITE"]), true)
    @Expect(isDangerousCommand(["SCRIPT", "FLUSH"]), true)
    @Expect(isDangerousCommand(["FUNCTION", "FLUSH"]), true)
    @Expect(isDangerousCommand(["DEL", "k"]), false)
}

@Test
func testDangerousLabelsCoverBuiltinEntries(): Unit {
    let labels = ["FLUSHDB", "FLUSHALL", "SHUTDOWN", "DEBUG", "CONFIG SET", "SCRIPT FLUSH", "FUNCTION FLUSH"]
    for (label in labels) {
        var found = false
        for (item in DANGEROUS_LABELS) {
            if (item == label) {
                found = true
            }
        }
        @Expect(found, true)
    }
}

@Test
func testConfirmStrategies(): Unit {
    @Expect(needsConfirm(["DEL", "k"], CONFIRM_ALWAYS, false), true)
    @Expect(needsConfirm(["GET", "k"], CONFIRM_ALWAYS, false), false)
    @Expect(needsConfirm(["DEL", "k"], CONFIRM_HIGH, false), false)
    @Expect(needsConfirm(["FLUSHDB"], CONFIRM_HIGH, false), true)
    @Expect(needsConfirm(["FLUSHALL"], CONFIRM_OFF, false), false)
    @Expect(needsConfirm(["FLUSHALL"], CONFIRM_ALWAYS, true), false)
}

@Test
func testConfirmScopeText(): Unit {
    @Expect(confirmScope(["FLUSHDB"], 2, 42).contains("db2"), true)
    @Expect(confirmScope(["FLUSHDB"], 2, 42).contains("42"), true)
    @Expect(confirmScope(["FLUSHALL"], 0, 42), tf("cmd.scope.allDbs", ["42"]))
    @Expect(confirmScope(["SHUTDOWN"], 0, 0).contains("其他使用者"), true)
    @Expect(commandName(["  flushdb  "]), "FLUSHDB")
}
