package ohos_app_cangjie_entry.host

import std.collection.ArrayList
import std.collection.HashMap
import std.convert.Parsable
import std.sync.Mutex
import reddy_engine.*
import reddy_engine.core.*
import redis_sdk.client.*
import redis_sdk.client.api.*
import stdx.net.tls.*
import reddy_logic.host_core.*

/** 一次会话状态变迁：状态 + 可选的错误码/原因。 */
public class SessionStateEvent {
    public let state: String
    public let code: String
    public let message: String

    public init(state: String, code: String, message: String) {
        this.state = state
        this.code = code
        this.message = message
    }
}

class SessionSlot {
    var client: ?UnifiedRedisClient = None
    var state: String = "idle"
    var readOnly: Bool = false
    var mode: String = "standalone"
    var host: String = ""
    var port: UInt16 = 0
    var credential: String = ""
    var tlsConfig: ?TlsClientConfig = None
    var sink: ?SessionSink = None
    private let stateEvents = ArrayList<SessionStateEvent>()
    private let eventMutex = Mutex()
    /** 同一会话的打开/关闭与命令执行串行化（TLS 的 stdx 流不是线程安全的，并发读写会导致 TLS failed to read data）。 */
    let cmdMutex = Mutex()

    /**
     * 状态事件先入队（供拉取兜底），再投递给宿主注入的 SessionSink。
     * 网络线程与主线程都可能调用它，所以队列与 sink 读取都走同一把锁。
     * 主线程投递由 sink 实现自行负责（entry 用 ohos.base.launch，cjapp 直接更新 @State）。
     */
    func notify(code: String, message: String): Unit {
        let snapshot = state
        var sinkCopy: ?SessionSink = None
        synchronized(eventMutex) {
            stateEvents.add(SessionStateEvent(snapshot, code, message))
            sinkCopy = sink
        }
        if (let Some(target) <- sinkCopy) {
            try {
                target.onState(snapshot, code, message)
            } catch (err: Exception) {
                ()
            }
        }
    }

    func setSink(target: SessionSink): Unit {
        synchronized(eventMutex) {
            sink = Some(target)
        }
    }

    func drainEvents(): Array<SessionStateEvent> {
        synchronized(eventMutex) {
            let copy = stateEvents.toArray()
            stateEvents.clear()
            return copy
        }
    }
}

func setSessionState(slot: SessionSlot, state: String, code: String, message: String): Unit {
    slot.state = state
    slot.notify(code, message)
}

public class RedisServerReplyException <: Exception {
    public let reply: String

    init(reply: String) {
        super(reply)
        this.reply = reply
    }
}

public class ReadOnlyViolationException <: Exception {
    init(commandName: String) {
        super("read-only mode rejects write command: ${commandName}")
    }
}

let cangjieSessions = HashMap<String, SessionSlot>()

func getOrCreateSlot(id: String): SessionSlot {
    match (cangjieSessions.get(id)) {
        case Some(slot) => slot
        case None =>
            let created = SessionSlot()
            cangjieSessions[id] = created
            created
    }
}

func releaseClient(slot: SessionSlot): Unit {
    if (let Some(client) <- slot.client) {
        try {
            client.close()
        } catch (err: Exception) {
            ()
        }
        slot.client = None
    }
}

func closeSlotLocked(slot: SessionSlot): Unit {
    releaseClient(slot)
    setSessionState(slot, "idle", "", "")
}

func closeSlot(slot: SessionSlot): Unit {
    synchronized(slot.cmdMutex) {
        closeSlotLocked(slot)
    }
}

/** 前端在 open 之前挂好事件出口；slot 不存在则创建，保证能收到「连接中」事件。 */
public func setSessionSink(id: String, sink: SessionSink): Unit {
    getOrCreateSlot(id).setSink(sink)
}

/** 按 id 关闭会话；不存在则忽略。 */
public func closeSessionById(id: String): Unit {
    match (cangjieSessions.get(id)) {
        case Some(slot) => closeSlot(slot)
        case None => ()
    }
}

/** 读取当前会话状态；不存在返回 `missing`。 */
public func sessionStateOf(id: String): String {
    match (cangjieSessions.get(id)) {
        case Some(slot) => slot.state
        case None => "missing"
    }
}

/** 拉取并清空会话状态事件（供前端兜底轮询）。 */
public func drainSessionEvents(id: String): Array<SessionStateEvent> {
    match (cangjieSessions.get(id)) {
        case Some(slot) => slot.drainEvents()
        case None => ArrayList<SessionStateEvent>().toArray()
    }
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

func openStandaloneLocked(slot: SessionSlot, host: String, port: UInt16, credential: String, db: Int64,
    timeoutMs: Int64, tlsConfig: ?TlsClientConfig): String {
    closeSlotLocked(slot)
    slot.mode = "standalone"
    slot.host = host
    slot.port = port
    slot.credential = credential
    slot.tlsConfig = tlsConfig
    setSessionState(slot, "connecting", "", "")
    try {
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
        setSessionState(slot, "connected", "", "")
        return slot.state
    } catch (err: Exception) {
        releaseClient(slot)
        setSessionState(slot, "failed", "connect_failed", err.message)
        throw err
    }
}

func openSentinelLocked(slot: SessionSlot, mode: String, host: String, port: UInt16, masterName: String,
    credential: String, db: Int64, tlsConfig: ?TlsClientConfig): String {
    closeSlotLocked(slot)
    slot.mode = mode
    slot.host = host
    slot.port = port
    slot.credential = credential
    slot.tlsConfig = tlsConfig
    setSessionState(slot, "connecting", "", "")
    try {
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
        setSessionState(slot, "connected", "", "")
        return slot.state
    } catch (err: Exception) {
        releaseClient(slot)
        setSessionState(slot, "failed", "connect_failed", err.message)
        throw err
    }
}

func openClusterLocked(slot: SessionSlot, mode: String, host: String, port: UInt16,
    credential: String, tlsConfig: ?TlsClientConfig): String {
    closeSlotLocked(slot)
    slot.mode = mode
    slot.host = host
    slot.port = port
    slot.credential = credential
    slot.tlsConfig = tlsConfig
    setSessionState(slot, "connecting", "", "")
    try {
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
        setSessionState(slot, "connected", "", "")
        return slot.state
    } catch (err: Exception) {
        releaseClient(slot)
        setSessionState(slot, "failed", "connect_failed", err.message)
        throw err
    }
}

public func openSession(id: String, host: String, port: UInt16, credential: String, db: Int64, timeoutMs: Int64,
    tlsConfig: ?TlsClientConfig): String {
    let slot = getOrCreateSlot(id)
    var state = ""
    synchronized(slot.cmdMutex) {
        state = openStandaloneLocked(slot, host, port, credential, db, timeoutMs, tlsConfig)
    }
    return state
}

public func openSessionMode(id: String, mode: String, host: String, port: UInt16, masterName: String, credential: String,
    db: Int64, timeoutMs: Int64, tlsConfig: ?TlsClientConfig): String {
    let slot = getOrCreateSlot(id)
    let topology = normalizeTopology(mode)
    var state = ""
    synchronized(slot.cmdMutex) {
        if (topology == "sentinel") {
            state = openSentinelLocked(slot, mode, host, port, masterName, credential, db, tlsConfig)
        } else if (topology == "cluster") {
            state = openClusterLocked(slot, mode, host, port, credential, tlsConfig)
        } else {
            state = openStandaloneLocked(slot, host, port, credential, db, timeoutMs, tlsConfig)
        }
    }
    return state
}

func requireSlot(id: String): SessionSlot {
    match (cangjieSessions.get(id)) {
        case Some(found) => found
        case None => throw RedisException("session ${id} not found")
    }
}

public func requireClient(id: String): UnifiedRedisClient {
    let slot = requireSlot(id)
    match (slot.client) {
        case Some(found) => found
        case None => throw RedisException("session ${id} not connected")
    }
}

public func executeOnSession(id: String, commandName: String, args: Array<String>, timeoutMs: Int64): (String, String) {
    let slot = requireSlot(id)
    var outType = ""
    var outText = ""
    synchronized(slot.cmdMutex) {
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
            case _ =>
                outType = reply.getType().toString()
                outText = reply.toString()
        }
    }
    return (outType, outText)
}

/**
 * 执行命令并把回复展平成字符串数组：数组逐层展开，非数组回复转成单元素。
 * 供需要「原样多行结果」的前端（如 cjapp 的键预览、控制台）复用，避免在 UI 侧重写解析。
 */
public func executeArrayOnSession(id: String, commandName: String, args: Array<String>, timeoutMs: Int64): Array<String> {
    let slot = requireSlot(id)
    var out = Array<String>()
    synchronized(slot.cmdMutex) {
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
            case _ => out = flattenReplyStrings(reply)
        }
    }
    return out
}

func flattenReplyStrings(message: RedisMessage): Array<String> {
    let out = ArrayList<String>()
    match (message) {
        case arr: ArraysRedisMessage =>
            match (arr.getValue()) {
                case Some(children) =>
                    for (child in children) {
                        match (child) {
                            case inner: ArraysRedisMessage =>
                                for (item in flattenReplyStrings(inner)) {
                                    out.add(item)
                                }
                            case _ => out.add(child.toString())
                        }
                    }
                case None => ()
            }
        case _ => out.add(message.toString())
    }
    return out.toArray()
}

public func scanOnSession(id: String, cursor: String, count: Int64, pattern: String, timeoutMs: Int64): (String, Array<String>) {
    let slot = requireSlot(id)
    var nextCursor = ""
    var keys = Array<String>()
    synchronized(slot.cmdMutex) {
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
                nextCursor = children[0].toString()
                let found = ArrayList<String>()
                match (children[1]) {
                    case keysArray: ArraysRedisMessage =>
                        if (let Some(list) <- keysArray.getValue()) {
                            for (item in list) {
                                found.add(item.toString())
                            }
                        }
                    case _ => ()
                }
                keys = found.toArray()
            case _ => throw RedisException("malformed SCAN reply")
        }
    }
    return (nextCursor, keys)
}

/** 从 `CLUSTER NODES` 文本里挑出所有主节点的地址。 */
func clusterMasterAddresses(nodesText: String): ArrayList<HostAndPort> {
    let result = ArrayList<HostAndPort>()
    for (line in nodesText.split("\n")) {
        if (line.size == 0) {
            continue
        }
        let fields = line.split(" ")
        if (fields.size < 3) {
            continue
        }
        let flags = fields[2]
        if (!flags.contains("master") || flags.contains("fail") || flags.contains("handshake")) {
            continue
        }
        // 地址形如 `ip:port@busport`，只取客户端端口
        let addrPart = fields[1].split("@")[0]
        let hostPort = addrPart.split(":")
        if (hostPort.size != 2) {
            continue
        }
        try {
            result.add(HostAndPort(hostPort[0], UInt16(Int64.parse(hostPort[1]))))
        } catch (err: Exception) {
            ()
        }
    }
    return result
}

func openTempClient(slot: SessionSlot, host: String, port: UInt16): RedisClient {
    let config = RedisClientConfig()
    config.host = Some(host)
    config.port = Some(port)
    if (slot.credential.size > 0) {
        config.password = Some(slot.credential.toArray())
    }
    if (let Some(tls) <- slot.tlsConfig) {
        config.tlsEnabled = true
        config.tlsClientConfig = Some(tls)
    }
    return RedisClientBuilder.builder(config).build()
}

/** 在单条连接上按游标扫完整个库。 */
func scanAllWithClient(client: RedisClient, pattern: String, count: Int64, timeoutMs: Int64): ArrayList<String> {
    let keys = ArrayList<String>()
    var cursor = "0"
    let executor = client.getCommandExecutor()
    if (timeoutMs > 0) {
        executor.setWaitResponseTimeout(Duration.millisecond * timeoutMs)
    }
    while (true) {
        let args = CommandArgs()
        args.add(cursor)
        args.add("COUNT")
        args.add(count)
        if (pattern.size > 0) {
            args.add("MATCH")
            args.add(pattern)
        }
        let reply = executor.executeCommand(RedisCommand(CommandType.SCAN, args))
        match (reply) {
            case arr: ArraysRedisMessage =>
                let children = match (arr.getValue()) {
                    case Some(list) => list
                    case None => throw RedisException("empty SCAN reply")
                }
                if (children.size < 2) {
                    break
                }
                cursor = children[0].toString()
                match (children[1]) {
                    case keysArray: ArraysRedisMessage =>
                        if (let Some(list) <- keysArray.getValue()) {
                            for (item in list) {
                                keys.add(item.toString())
                            }
                        }
                    case _ => ()
                }
            case err: ErrorRedisMessage => throw RedisServerReplyException(err.getValue())
            case _ => throw RedisException("malformed SCAN reply")
        }
        if (cursor == "0") {
            break
        }
    }
    return keys
}

/**
 * 全量扫键：单机/哨兵在当前连接上循环 SCAN；集群按 `CLUSTER NODES`
 * 找到所有主节点，逐个建临时连接扫完再合并去重（单扫入口节点会漏键）。
 */
public func scanAllOnSession(id: String, pattern: String, count: Int64, timeoutMs: Int64): Array<String> {
    let slot = requireSlot(id)
    var batch = count
    if (batch <= 0) {
        batch = 200
    }
    let result = ArrayList<String>()
    if (slot.mode != "cluster") {
        var cursor = "0"
        while (true) {
            let (next, page) = scanOnSession(id, cursor, batch, pattern, timeoutMs)
            for (key in page) {
                result.add(key)
            }
            cursor = next
            if (cursor == "0") {
                break
            }
        }
        return result.toArray()
    }
    var nodesText = ""
    synchronized(slot.cmdMutex) {
        nodesText = executeRaw(requireClient(id), CommandType.CLUSTER, singleArg("NODES"), timeoutMs).toString()
    }
    let masters = clusterMasterAddresses(nodesText)
    let seen = HashMap<String, Bool>()
    for (master in masters) {
        let temp = openTempClient(slot, master.host, master.port)
        try {
            for (key in scanAllWithClient(temp, pattern, batch, timeoutMs)) {
                if (!seen.contains(key)) {
                    seen[key] = true
                    result.add(key)
                }
            }
        } finally {
            temp.close()
        }
    }
    return result.toArray()
}

/**
 * 扫出所有 stream 类型 key。优先用 SCAN 的 TYPE 过滤器一次扫完；
 * 服务端不认识 TYPE 选项（Redis 6 以下）时退回全量 SCAN 后逐个 TYPE 判定。
 * 放在后台线程执行，避免十万键的库把 UI 线程拖到无响应。
 */
func scanStreamKeysOnSession(id: String, count: Int64, timeoutMs: Int64): Array<String> {
    let slot = requireSlot(id)
    // 页大小与「要返回几条」无关：COUNT 太小会在十万键的库上翻上千页，
    // 而循环上限又会把后半段 keyspace 整个截断（表现为后建的 stream 找不到）。
    var batch: Int64 = 512
    if (count > batch) {
        batch = count
    }
    let result = ArrayList<String>()
    if (slot.mode != "cluster") {
        var scanned = Array<String>()
        synchronized(slot.cmdMutex) {
            scanned = scanStreamKeysWithClient(requireClient(id), batch, timeoutMs)
        }
        for (key in scanned) {
            result.add(key)
        }
        return result.toArray()
    }
    var nodesText = ""
    synchronized(slot.cmdMutex) {
        nodesText = executeRaw(requireClient(id), CommandType.CLUSTER, singleArg("NODES"), timeoutMs).toString()
    }
    let masters = clusterMasterAddresses(nodesText)
    let seen = HashMap<String, Bool>()
    for (master in masters) {
        let temp = openTempClient(slot, master.host, master.port)
        try {
            for (key in scanStreamKeysWithClient(temp, batch, timeoutMs)) {
                if (!seen.contains(key)) {
                    seen[key] = true
                    result.add(key)
                }
            }
        } finally {
            temp.close()
        }
    }
    return result.toArray()
}

func scanStreamKeysWithClient(client: UnifiedRedisClient, batch: Int64, timeoutMs: Int64): Array<String> {
    let result = ArrayList<String>()
    // SCAN 翻页期间 keyspace 变化会让同一个 key 出现在多页里，这里必须自己去重，
    // 否则界面上会出现重复的 stream 条目（数量也会比实际多）。
    let seen = HashMap<String, Bool>()
    var cursor = "0"
    var typed = true
    var pages = 0
    let executor = client.getCommandExecutor()
    if (timeoutMs > 0) {
        executor.setWaitResponseTimeout(Duration.millisecond * timeoutMs)
    }
    while (true) {
        let commandArgs = CommandArgs()
        commandArgs.add(cursor)
        commandArgs.add("COUNT")
        commandArgs.add(batch)
        if (typed) {
            commandArgs.add("TYPE")
            commandArgs.add("stream")
        }
        let reply = executor.executeCommand(RedisCommand(CommandType.SCAN, commandArgs))
        match (reply) {
            case err: ErrorRedisMessage =>
                if (typed && pages == 0) {
                    typed = false
                    cursor = "0"
                    continue
                }
                throw RedisServerReplyException(err.getValue())
            case arr: ArraysRedisMessage =>
                let children = match (arr.getValue()) {
                    case Some(list) => list
                    case None => throw RedisException("empty SCAN reply")
                }
                if (children.size < 2) {
                    throw RedisException("malformed SCAN reply")
                }
                cursor = children[0].toString()
                match (children[1]) {
                    case keysArray: ArraysRedisMessage =>
                        if (let Some(list) <- keysArray.getValue()) {
                            for (item in list) {
                                let name = item.toString()
                                if (seen.contains(name)) {
                                    continue
                                }
                                if (typed) {
                                    seen[name] = true
                                    result.add(name)
                                } else if (isStreamKey(client, name, timeoutMs)) {
                                    seen[name] = true
                                    result.add(name)
                                }
                            }
                        }
                    case _ => ()
                }
            case _ => throw RedisException("malformed SCAN reply")
        }
        pages += 1
        // 512/页 × 400 页 ≈ 20 万键，覆盖十万键库的全量扫描；TYPE 不支持时的
        // 逐键判定代价高，仍保持较低上限。
        if (cursor == "0" || pages >= (if (typed) { 400 } else { 200 })) {
            break
        }
    }
    return result.toArray()
}

func isStreamKey(client: UnifiedRedisClient, key: String, timeoutMs: Int64): Bool {
    try {
        let typeReply = executeRaw(client, CommandType.TYPE, singleArg(key), timeoutMs)
        return typeReply.toString() == "stream"
    } catch (err: Exception) {
        return false
    }
}

public class StreamKeyStat {
    public let name: String
    public let len: Int64
    public let groups: Int64

    init(name: String, len: Int64, groups: Int64) {
        this.name = name
        this.len = len
        this.groups = groups
    }
}

/** 扫 stream key 并顺带取 XLEN / XINFO GROUPS 摘要，供选择器直接展示。 */
public func streamKeyStatsOnSession(id: String, count: Int64, timeoutMs: Int64): Array<StreamKeyStat> {
    let slot = requireSlot(id)
    let names = scanStreamKeysOnSession(id, count, timeoutMs)
    let result = ArrayList<StreamKeyStat>()
    synchronized(slot.cmdMutex) {
        let client = requireClient(id)
        for (name in names) {
            var len: Int64 = 0
            try {
                len = Int64.parse(executeRaw(client, CommandType.XLEN, singleArg(name), timeoutMs).toString())
            } catch (err: Exception) {
                len = 0
            }
            var groups: Int64 = 0
            try {
                let groupArgs = CommandArgs()
                groupArgs.add("GROUPS")
                groupArgs.add(name)
                groups = replyArraySize(executeRaw(client, CommandType.XINFO, groupArgs, timeoutMs))
            } catch (err: Exception) {
                groups = 0
            }
            result.add(StreamKeyStat(name, len, groups))
        }
    }
    return result.toArray()
}

/** XRANGE 原始条目：id + 字段对，供 Stream 工作台时间线使用。 */
public func streamEntriesOnSession(id: String, key: String, start: String, end: String, count: Int64,
    timeoutMs: Int64): Array<StreamEntry> {
    let slot = requireSlot(id)
    let args = CommandArgs()
    args.add(key)
    args.add(start)
    args.add(end)
    if (count > 0) {
        args.add("COUNT")
        args.add(count)
    }
    let entries = ArrayList<StreamEntry>()
    synchronized(slot.cmdMutex) {
        let reply = executeRaw(requireClient(id), CommandType.XRANGE, args, timeoutMs)
        for (item in arrayChildren(reply)) {
            let parts = arrayChildren(item)
            if (parts.size < 2) {
                continue
            }
            let entryId = parts[0].toString()
            let flat = arrayChildren(parts[1])
            let fields = ArrayList<Array<String>>()
            var i: Int64 = 0
            while (i + 1 < flat.size) {
                fields.add([flat[i].toString(), flat[i + 1].toString()])
                i += 2
            }
            entries.add(StreamEntry(entryId, fields.toArray()))
        }
    }
    return entries.toArray()
}

func replyArraySize(reply: RedisMessage): Int64 {    match (reply) {
        case arr: ArraysRedisMessage => match (arr.getValue()) {
            case Some(list) => return Int64(list.size)
            case None => return 0
        }
        case _ => return 0
    }
}

public class ReadValuePage {
    public let valueType: String
    public let cursor: String
    public let values: Array<String>
    public let truncated: Bool

    init(valueType: String, cursor: String, values: Array<String>, truncated: Bool) {
        this.valueType = valueType
        this.cursor = cursor
        this.values = values
        this.truncated = truncated
    }
}

public func executeRaw(client: UnifiedRedisClient, commandType: CommandType, args: CommandArgs, timeoutMs: Int64): RedisMessage {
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

public func singleArg(value: String): CommandArgs {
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

func readValueWithClient(client: UnifiedRedisClient, key: String, cursor: String, count: Int64,
    timeoutMs: Int64): ReadValuePage {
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

public func readValueOnSession(id: String, key: String, cursor: String, count: Int64, timeoutMs: Int64): ReadValuePage {
    let slot = requireSlot(id)
    var page: ?ReadValuePage = None
    synchronized(slot.cmdMutex) {
        page = Some(readValueWithClient(requireClient(id), key, cursor, count, timeoutMs))
    }
    match (page) {
        case Some(found) => return found
        case None => throw RedisException("read value failed")
    }
}

public func executeBatchOnSession(id: String, commands: Array<Array<String>>, timeoutMs: Int64): Array<RedisMessage> {
    let slot = requireSlot(id)
    let results = ArrayList<RedisMessage>()
    synchronized(slot.cmdMutex) {
        let client = requireClient(id)
        let executor = client.getCommandExecutor()
        if (timeoutMs > 0) {
            executor.setWaitResponseTimeout(Duration.millisecond * timeoutMs)
        }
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
    }
    return results.toArray()
}

/** 把 SDK 的 RedisMessage 还原成引擎数据层的 RespValue，保留数组/整数/二进制结构。 */
func toRespValue(message: RedisMessage): RespValue {
    match (message) {
        case m: IntegerRedisMessage => return RespInteger(m.getValue(), m.getValue().toString())
        case m: BulkStringRedisMessage =>
            match (m.getByteArray()) {
                case Some(bytes) => return RespBulk(bytes)
                case None => return RespNull
            }
        case m: StringRedisMessage => return RespSimple(m.getValue())
        case m: ErrorRedisMessage => return RespError(m.getValue())
        case m: ArraysRedisMessage =>
            match (m.getValue()) {
                case Some(children) =>
                    let items = ArrayList<RespValue>()
                    for (child in children) {
                        items.add(toRespValue(child))
                    }
                    return RespArray(items.toArray())
                case None => return RespNull
            }
        case _: NullRedisMessage => return RespNull
        case _: NullArraysRedisMessage => return RespNull
        case _ => return RespSimple(message.toString())
    }
}

/** 批量执行命令并返回结构化回包；供值页按类型解码（ValueReader）使用。 */
public func executeRespBatchOnSession(id: String, commands: Array<Array<String>>, timeoutMs: Int64): Array<RespValue> {
    let messages = executeBatchOnSession(id, commands, timeoutMs)
    let out = ArrayList<RespValue>()
    for (message in messages) {
        out.add(toRespValue(message))
    }
    return out.toArray()
}

public class SessionKeyMeta {
    public let key: String
    public let valueType: String
    public let ttl: Int64

    init(key: String, valueType: String, ttl: Int64) {
        this.key = key
        this.valueType = valueType
        this.ttl = ttl
    }
}

public func keyMetaOnSession(id: String, keys: Array<String>, timeoutMs: Int64): Array<SessionKeyMeta> {
    let slot = requireSlot(id)
    let result = ArrayList<SessionKeyMeta>()
    synchronized(slot.cmdMutex) {
        let client = requireClient(id)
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
            result.add(SessionKeyMeta(key, typeName, ttl))
        }
    }
    return result.toArray()
}

/** 只取 TYPE 的批量版本：扫描页列表着色用，省掉 TTL 的一次往返。 */
public func keyTypesOnSession(id: String, keys: Array<String>, timeoutMs: Int64): Array<String> {
    let slot = requireSlot(id)
    let out = ArrayList<String>()
    synchronized(slot.cmdMutex) {
        let client = requireClient(id)
        let executor = client.getCommandExecutor()
        if (timeoutMs > 0) {
            executor.setWaitResponseTimeout(Duration.millisecond * timeoutMs)
        }
        for (key in keys) {
            let reply = executor.executeCommand(RedisCommand(CommandType.TYPE, singleArg(key)))
            match (reply) {
                case err: ErrorRedisMessage => out.add("")
                case _ => out.add(reply.toString())
            }
        }
    }
    return out.toArray()
}

/** 原始字节读取结果：Bulk String 不再经过 UTF-8 解码，二进制值可完整参与探测。 */
public class RawRead {
    public let bytes: Array<UInt8>
    public let error: String

    init(bytes: Array<UInt8>, error: String) {
        this.bytes = bytes
        this.error = error
    }
}

public func strlenOnSession(id: String, key: String, timeoutMs: Int64): Int64 {
    let slot = requireSlot(id)
    var result: Int64 = -1
    synchronized(slot.cmdMutex) {
        let reply = executeRaw(requireClient(id), CommandType.STRLEN, singleArg(key), timeoutMs)
        try {
            result = Int64.parse(reply.toString())
        } catch (err: Exception) {
            result = -1
        }
    }
    return result
}

/** 只读区间读取；返回原始字节，失败时 error 给出可读原因。 */
public func readRangeOnSession(id: String, key: String, start: Int64, end: Int64, timeoutMs: Int64): RawRead {
    let slot = requireSlot(id)
    let args = CommandArgs()
    args.add(key)
    args.add(start)
    args.add(end)
    var raw = RawRead(Array<UInt8>(), "GETRANGE reply is not a bulk string")
    synchronized(slot.cmdMutex) {
        let reply = executeRaw(requireClient(id), CommandType.GETRANGE, args, timeoutMs)
        match (reply) {
            case bulk: BulkStringRedisMessage =>
                match (bulk.getByteArray()) {
                    case Some(bytes) => raw = RawRead(bytes, "")
                    case None => raw = RawRead(Array<UInt8>(), "")
                }
            case _ => raw = RawRead(Array<UInt8>(), "GETRANGE reply is not a bulk string")
        }
    }
    return raw
}

public func setSessionReadOnly(id: String, readOnly: Bool): String {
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
