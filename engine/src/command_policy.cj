package reddy_engine

let WRITE_COMMANDS: Array<String> = [
    "SET",
    "SETNX",
    "SETEX",
    "GETSET",
    "GETDEL",
    "MSET",
    "DEL",
    "RENAME",
    "EXPIRE",
    "PEXPIRE",
    "PERSIST",
    "APPEND",
    "INCR",
    "DECR",
    "INCRBY",
    "DECRBY",
    "HSET",
    "HDEL",
    "LPUSH",
    "RPUSH",
    "LPOP",
    "RPOP",
    "LSET",
    "SADD",
    "SREM",
    "ZADD",
    "ZREM",
    "FLUSHDB",
    "FLUSHALL"
]

public func isWriteCommand(name: String): Bool {
    for (command in WRITE_COMMANDS) {
        if (command == name) {
            return true
        }
    }
    return false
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
