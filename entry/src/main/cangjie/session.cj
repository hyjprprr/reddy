package ohos_app_cangjie_entry

import std.collection.ArrayList
import std.collection.HashMap
import std.convert.Parsable
import reddy_engine.*
import redis_sdk.client.*
import redis_sdk.client.api.*
import stdx.net.tls.*

class CangjieSessionSlot {
    var client: ?UnifiedRedisClient = None
    var state: String = "closed"
    var readOnly: Bool = false
}

class RedisServerReplyException <: Exception {
    let reply: String

    init(reply: String) {
        super(reply)
        this.reply = reply
    }
}

class ReadOnlyViolationException <: Exception {
    init(commandName: String) {
        super("read-only mode rejects write command: ${commandName}")
    }
}

let cangjieSessions = HashMap<String, CangjieSessionSlot>()

func getOrCreateSlot(id: String): CangjieSessionSlot {
    match (cangjieSessions.get(id)) {
        case Some(slot) => slot
        case None =>
            let created = CangjieSessionSlot()
            cangjieSessions[id] = created
            created
    }
}

func closeSlot(slot: CangjieSessionSlot): Unit {
    if (let Some(client) <- slot.client) {
        try {
            client.close()
        } catch (err: Exception) {
            ()
        }
        slot.client = None
    }
    slot.state = "closed"
}

func selectDb(client: UnifiedRedisClient, db: Int64): Unit {
    let args = CommandArgs()
    args.add(db.toString())
    let reply = client.getCommandExecutor().executeCommand(RedisCommand(CommandType.SELECT, args))
    match (reply) {
        case err: ErrorRedisMessage => throw RedisException(err.getValue())
        case _ => ()
    }
}

func openSession(id: String, host: String, port: UInt16, credential: String, db: Int64, timeoutMs: Int64,
    tlsConfig: ?TlsClientConfig): String {
    let slot = getOrCreateSlot(id)
    closeSlot(slot)
    let config = RedisClientConfig()
    config.host = Some(host)
    config.port = Some(port)
    if (credential.size > 0) {
        config.password = Some(credential.toArray())
    }
    if (timeoutMs > 0) {
        config.waitResponseTimeout = Duration.millisecond * timeoutMs
    }
    if (let Some(tls) <- tlsConfig) {
        config.tlsEnabled = true
        config.tlsClientConfig = Some(tls)
    }
    let client = RedisClientBuilder.builder(config).build()
    slot.client = Some(client)
    client.ping()
    if (db > 0) {
        selectDb(client, db)
    }
    slot.state = "connected"
    return slot.state
}

func openSessionMode(id: String, mode: String, host: String, port: UInt16, masterName: String, credential: String,
    db: Int64, timeoutMs: Int64, tlsConfig: ?TlsClientConfig): String {
    if (mode == "sentinel") {
        let slot = getOrCreateSlot(id)
        closeSlot(slot)
        let hosts = ArrayList<HostAndPort>()
        hosts.add(HostAndPort(host, port))
        let builder = SentinelRedisClientBuilder.builder(masterName)
        builder.addSentinelHostAndPorts(hosts.toArray())
        if (credential.size > 0) {
            builder.masterPassword(credential)
        }
        if (let Some(tls) <- tlsConfig) {
            builder.tlsEnabled(true)
            builder.tlsClientConfig(tls)
        }
        let client: RedisClient = builder.build()
        slot.client = Some(client)
        client.ping()
        if (db > 0) {
            selectDb(client, db)
        }
        slot.state = "connected"
        return slot.state
    }
    if (mode == "cluster") {
        let slot = getOrCreateSlot(id)
        closeSlot(slot)
        let builder = ClusterRedisClientBuilder.builder()
        builder.addClusterHostAndPort(host, port)
        if (credential.size > 0) {
            builder.password(credential)
        }
        if (let Some(tls) <- tlsConfig) {
            builder.tlsEnabled(true)
            builder.tlsClientConfig(tls)
        }
        let client: ClusterRedisClient = builder.build()
        slot.client = Some(client)
        client.ping()
        slot.state = "connected"
        return slot.state
    }
    return openSession(id, host, port, credential, db, timeoutMs, tlsConfig)
}

func requireSlot(id: String): CangjieSessionSlot {
    match (cangjieSessions.get(id)) {
        case Some(found) => found
        case None => throw RedisException("session ${id} not found")
    }
}

func requireClient(id: String): UnifiedRedisClient {
    let slot = requireSlot(id)
    match (slot.client) {
        case Some(found) => found
        case None => throw RedisException("session ${id} not connected")
    }
}

func executeOnSession(id: String, commandName: String, args: Array<String>, timeoutMs: Int64): (String, String) {
    let slot = requireSlot(id)
    let client = requireClient(id)
    if (slot.readOnly && isWriteCommand(commandName)) {
        throw ReadOnlyViolationException(commandName)
    }
    if (commandName.size == 0) {
        throw RedisException("empty command name")
    }
    let commandArgs = CommandArgs()
    for (arg in args) {
        commandArgs.add(arg)
    }
    let command = match (resolveCommandType(commandName)) {
        case Some(found) => RedisCommand(found, commandArgs)
        case None => RedisCommand(commandName, commandArgs)
    }
    let executor = client.getCommandExecutor()
    if (timeoutMs > 0) {
        executor.setWaitResponseTimeout(Duration.millisecond * timeoutMs)
    }
    let reply = executor.executeCommand(command)
    match (reply) {
        case err: ErrorRedisMessage => throw RedisServerReplyException(err.getValue())
        case _ => (reply.getType().toString(), reply.toString())
    }
}

func scanOnSession(id: String, cursor: String, count: Int64, pattern: String, timeoutMs: Int64): (String, Array<String>) {
    let client = requireClient(id)
    let commandArgs = CommandArgs()
    commandArgs.add(cursor)
    commandArgs.add("COUNT")
    commandArgs.add(count)
    if (pattern.size > 0) {
        commandArgs.add("MATCH")
        commandArgs.add(pattern)
    }
    let executor = client.getCommandExecutor()
    if (timeoutMs > 0) {
        executor.setWaitResponseTimeout(Duration.millisecond * timeoutMs)
    }
    let reply = executor.executeCommand(RedisCommand(CommandType.SCAN, commandArgs))
    match (reply) {
        case err: ErrorRedisMessage => throw RedisServerReplyException(err.getValue())
        case arr: ArraysRedisMessage =>
            let children = match (arr.getValue()) {
                case Some(list) => list
                case None => throw RedisException("empty SCAN reply")
            }
            if (children.size < 2) {
                throw RedisException("malformed SCAN reply")
            }
            let nextCursor = children[0].toString()
            let keys = ArrayList<String>()
            match (children[1]) {
                case keysArray: ArraysRedisMessage =>
                    if (let Some(list) <- keysArray.getValue()) {
                        for (item in list) {
                            keys.add(item.toString())
                        }
                    }
                case _ => ()
            }
            return (nextCursor, keys.toArray())
        case _ => throw RedisException("malformed SCAN reply")
    }
}

class ReadValuePage {
    let valueType: String
    let cursor: String
    let values: Array<String>
    let truncated: Bool

    init(valueType: String, cursor: String, values: Array<String>, truncated: Bool) {
        this.valueType = valueType
        this.cursor = cursor
        this.values = values
        this.truncated = truncated
    }
}

func executeRaw(client: UnifiedRedisClient, commandType: CommandType, args: CommandArgs, timeoutMs: Int64): RedisMessage {
    let executor = client.getCommandExecutor()
    if (timeoutMs > 0) {
        executor.setWaitResponseTimeout(Duration.millisecond * timeoutMs)
    }
    let reply = executor.executeCommand(RedisCommand(commandType, args))
    match (reply) {
        case err: ErrorRedisMessage => throw RedisServerReplyException(err.getValue())
        case _ => reply
    }
}

func arrayChildren(message: RedisMessage): ArrayList<RedisMessage> {
    match (message) {
        case arr: ArraysRedisMessage => match (arr.getValue()) {
            case Some(list) => list
            case None => ArrayList<RedisMessage>()
        }
        case _ => ArrayList<RedisMessage>()
    }
}

func arrayStrings(message: RedisMessage): Array<String> {
    let result = ArrayList<String>()
    for (item in arrayChildren(message)) {
        result.add(item.toString())
    }
    return result.toArray()
}

func emptyStrings(): Array<String> {
    return ArrayList<String>().toArray()
}

func singleArg(value: String): CommandArgs {
    let args = CommandArgs()
    args.add(value)
    return args
}

func parseOffset(cursor: String): Int64 {
    if (cursor.size == 0) {
        return 0
    }
    try {
        return Int64.parse(cursor)
    } catch (err: Exception) {
        return 0
    }
}

func readValueOnSession(id: String, key: String, cursor: String, count: Int64, timeoutMs: Int64): ReadValuePage {
    let client = requireClient(id)
    var batch = count
    if (batch <= 0) {
        batch = 64
    }
    let valueType = executeRaw(client, CommandType.TYPE, singleArg(key), timeoutMs).toString()
    match (valueType) {
        case "string" =>
            let value = executeRaw(client, CommandType.GET, singleArg(key), timeoutMs).toString()
            return ReadValuePage(valueType, "0", [value], false)
        case "list" =>
            let offset = parseOffset(cursor)
            let args = CommandArgs()
            args.add(key)
            args.add(offset)
            args.add(offset + batch - 1)
            let values = arrayStrings(executeRaw(client, CommandType.LRANGE, args, timeoutMs))
            let next = nextListCursor(offset, batch, values.size)
            return ReadValuePage(valueType, next, values, next != "0")
        case "hash" =>
            let args = CommandArgs()
            args.add(key)
            args.add(cursor)
            args.add("COUNT")
            args.add(batch)
            let page = arrayChildren(executeRaw(client, CommandType.HSCAN, args, timeoutMs))
            if (page.size < 2) {
                throw RedisException("malformed HSCAN reply")
            }
            let next = page[0].toString()
            return ReadValuePage(valueType, next, arrayStrings(page[1]), next != "0")
        case "set" =>
            let args = CommandArgs()
            args.add(key)
            args.add(cursor)
            args.add("COUNT")
            args.add(batch)
            let page = arrayChildren(executeRaw(client, CommandType.SSCAN, args, timeoutMs))
            if (page.size < 2) {
                throw RedisException("malformed SSCAN reply")
            }
            let next = page[0].toString()
            return ReadValuePage(valueType, next, arrayStrings(page[1]), next != "0")
        case "zset" =>
            let offset = parseOffset(cursor)
            let args = CommandArgs()
            args.add(key)
            args.add(offset)
            args.add(offset + batch - 1)
            args.add("WITHSCORES")
            let values = arrayStrings(executeRaw(client, CommandType.ZRANGE, args, timeoutMs))
            let hasMore = zsetPageHasMore(values.size, batch)
            let next = if (hasMore) {
                (offset + batch).toString()
            } else {
                "0"
            }
            return ReadValuePage(valueType, next, values, hasMore)
        case "none" => return ReadValuePage(valueType, "0", emptyStrings(), false)
        case _ => throw RedisException("unsupported value type: ${valueType}")
    }
}

func executeBatchOnSession(id: String, commands: Array<Array<String>>, timeoutMs: Int64): Array<RedisMessage> {
    let slot = requireSlot(id)
    let client = requireClient(id)
    let executor = client.getCommandExecutor()
    if (timeoutMs > 0) {
        executor.setWaitResponseTimeout(Duration.millisecond * timeoutMs)
    }
    let results = ArrayList<RedisMessage>()
    for (command in commands) {
        if (command.size == 0) {
            throw RedisException("empty command")
        }
        let name = command[0]
        if (slot.readOnly && isWriteCommand(name)) {
            throw ReadOnlyViolationException(name)
        }
        let args = CommandArgs()
        var index: Int64 = 1
        while (index < command.size) {
            args.add(command[index])
            index = index + 1
        }
        let reply = match (resolveCommandType(name)) {
            case Some(found) => executor.executeCommand(RedisCommand(found, args))
            case None => executor.executeCommand(RedisCommand(name, args))
        }
        results.add(reply)
    }
    return results.toArray()
}

class KeyMeta {
    let key: String
    let valueType: String
    let ttl: Int64

    init(key: String, valueType: String, ttl: Int64) {
        this.key = key
        this.valueType = valueType
        this.ttl = ttl
    }
}

func keyMetaOnSession(id: String, keys: Array<String>, timeoutMs: Int64): Array<KeyMeta> {
    let client = requireClient(id)
    let result = ArrayList<KeyMeta>()
    for (key in keys) {
        let typeReply = executeRaw(client, CommandType.TYPE, singleArg(key), timeoutMs)
        var typeName = typeReply.toString()
        if (typeName.size == 0) {
            typeName = "string"
        }
        let ttlReply = executeRaw(client, CommandType.TTL, singleArg(key), timeoutMs)
        var ttl: Int64 = -1
        try {
            ttl = Int64.parse(ttlReply.toString())
        } catch (err: Exception) {
            ttl = -1
        }
        result.add(KeyMeta(key, typeName, ttl))
    }
    return result.toArray()
}

func setSessionReadOnly(id: String, readOnly: Bool): String {
    let slot = requireSlot(id)
    slot.readOnly = readOnly
    if (readOnly) {
        return "read-only"
    }
    return "read-write"
}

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
