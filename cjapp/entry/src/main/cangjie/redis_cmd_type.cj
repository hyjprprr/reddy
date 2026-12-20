package ohos_app_cangjie_entry

import std.collection.ArrayList
import redis_sdk.client.api.*

func resolveCommandType(name: String): ?CommandType {
    match (name) {
        case "PING" => Some(CommandType.PING)
        case "ECHO" => Some(CommandType.ECHO)
        case "SELECT" => Some(CommandType.SELECT)
        case "AUTH" => Some(CommandType.AUTH)
        case "QUIT" => Some(CommandType.QUIT)
        case "GET" => Some(CommandType.GET)
        case "SET" => Some(CommandType.SET)
        case "SETNX" => Some(CommandType.SETNX)
        case "SETEX" => Some(CommandType.SETEX)
        case "GETSET" => Some(CommandType.GETSET)
        case "GETDEL" => Some(CommandType.GETDEL)
        case "MGET" => Some(CommandType.MGET)
        case "MSET" => Some(CommandType.MSET)
        case "DEL" => Some(CommandType.DEL)
        case "EXISTS" => Some(CommandType.EXISTS)
        case "TYPE" => Some(CommandType.TYPE)
        case "KEYS" => Some(CommandType.KEYS)
        case "SCAN" => Some(CommandType.SCAN)
        case "RANDOMKEY" => Some(CommandType.RANDOMKEY)
        case "RENAME" => Some(CommandType.RENAME)
        case "EXPIRE" => Some(CommandType.EXPIRE)
        case "PEXPIRE" => Some(CommandType.PEXPIRE)
        case "TTL" => Some(CommandType.TTL)
        case "PTTL" => Some(CommandType.PTTL)
        case "PERSIST" => Some(CommandType.PERSIST)
        case "STRLEN" => Some(CommandType.STRLEN)
        case "APPEND" => Some(CommandType.APPEND)
        case "INCR" => Some(CommandType.INCR)
        case "DECR" => Some(CommandType.DECR)
        case "INCRBY" => Some(CommandType.INCRBY)
        case "DECRBY" => Some(CommandType.DECRBY)
        case "HGET" => Some(CommandType.HGET)
        case "HSET" => Some(CommandType.HSET)
        case "HDEL" => Some(CommandType.HDEL)
        case "HGETALL" => Some(CommandType.HGETALL)
        case "HKEYS" => Some(CommandType.HKEYS)
        case "HVALS" => Some(CommandType.HVALS)
        case "HLEN" => Some(CommandType.HLEN)
        case "HEXISTS" => Some(CommandType.HEXISTS)
        case "LRANGE" => Some(CommandType.LRANGE)
        case "LPUSH" => Some(CommandType.LPUSH)
        case "RPUSH" => Some(CommandType.RPUSH)
        case "LPOP" => Some(CommandType.LPOP)
        case "RPOP" => Some(CommandType.RPOP)
        case "LLEN" => Some(CommandType.LLEN)
        case "LINDEX" => Some(CommandType.LINDEX)
        case "SADD" => Some(CommandType.SADD)
        case "SREM" => Some(CommandType.SREM)
        case "SMEMBERS" => Some(CommandType.SMEMBERS)
        case "SCARD" => Some(CommandType.SCARD)
        case "ZADD" => Some(CommandType.ZADD)
        case "ZREM" => Some(CommandType.ZREM)
        case "ZRANGE" => Some(CommandType.ZRANGE)
        case "ZCARD" => Some(CommandType.ZCARD)
        case "ZSCORE" => Some(CommandType.ZSCORE)
        case "INFO" => Some(CommandType.INFO)
        case "DBSIZE" => Some(CommandType.DBSIZE)
        case "FLUSHDB" => Some(CommandType.FLUSHDB)
        case "FLUSHALL" => Some(CommandType.FLUSHALL)
        case "CLIENT" => Some(CommandType.CLIENT)
        case "CONFIG" => Some(CommandType.CONFIG)
        case "COMMAND" => Some(CommandType.COMMAND)
        case _ => None
    }
}

func buildRedisCommand(command: String, args: ArrayList<String>): RedisCommand {
    let commandArgs = CommandArgs()
    for (arg in args) {
        commandArgs.add(arg)
    }
    match (resolveCommandType(command.toAsciiUpper())) {
        case Some(found) => RedisCommand(found, commandArgs)
        case None => RedisCommand(command, commandArgs)
    }
}
