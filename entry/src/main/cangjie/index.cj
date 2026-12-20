package ohos_app_cangjie_entry

import ohos.ark_interop.JSModule
import ohos.ark_interop.JSContext
import ohos.ark_interop.JSCallInfo
import ohos.ark_interop.JSValue
import std.collection.ArrayList
import reddy_engine.core.*
import stdx.net.tls.*
import stdx.net.tls.common.*
import stdx.crypto.x509.*
import stdx.crypto.common.*
import redis_sdk.client.*
import redis_sdk.client.api.*
import reddy_engine.*
import reddy_engine.core.*

func cjAddImpl(runtime: JSContext, callInfo: JSCallInfo): JSValue {
    let a: Float64 = callInfo[0].toNumber()
    let b: Float64 = callInfo[1].toNumber()
    runtime.number(a + b).toJSValue()
}

func cjEchoImpl(runtime: JSContext, callInfo: JSCallInfo): JSValue {
    let result = "cangjie:${callInfo[0].toString()}"
    runtime.string(result).toJSValue()
}

func cjPingImpl(runtime: JSContext, _: JSCallInfo): JSValue {
    runtime.string("pong").toJSValue()
}

func buildTlsConfig(verifyName: String, ca: String): TlsClientConfig {
    let certs = X509Certificate.decodeFromPem(ca)
    let caList = ArrayList<Certificate>()
    for (cert in certs) {
        caList.add(cert)
    }
    var config = TlsClientConfig()
    config.verifyMode = CertificateVerifyMode.CustomCA(caList.toArray())
    config.serverName = Some(verifyName)
    return config
}

func sdkTcpRedisPing(host: String, port: UInt16, credential: String): String {
    var client: ?RedisClient = None
    try {
        let redis = RedisClientBuilder.builder().host(host).port(port).password(credential).build()
        client = Some(redis)
        let pong = redis.ping()
        redis.close()
        return "ping=${pong}"
    } catch (err: Exception) {
        if (let Some(redis) <- client) {
            redis.close()
        }
        return "error=${err.message}"
    }
}

/**
 * 向支持回显的 TLS 测试端点查询服务端实际收到的 SNI。
 * 真实 Redis 不认识该命令，返回错误时静默忽略，不影响 PING 结论。
 */
func tlsSniReport(client: RedisClient): String {
    try {
        let reply = client.getCommandExecutor().executeCommand(RedisCommand("SNI", CommandArgs()))
        match (reply) {
            case _: ErrorRedisMessage => return ""
            case _ => return " sni=" + reply.toString()
        }
    } catch (err: Exception) {
        return ""
    }
}

func sdkTlsRedisPing(host: String, port: UInt16, verifyName: String, ca: String, credential: String): String {
    var client: ?RedisClient = None
    try {
        let config = RedisClientConfig()
        config.host = Some(host)
        config.port = Some(port)
        config.password = Some(credential.toArray())
        config.tlsEnabled = true
        config.tlsClientConfig = Some(buildTlsConfig(verifyName, ca))
        let redis = RedisClientBuilder.builder(config).build()
        client = Some(redis)
        let pong = redis.ping()
        let sni = tlsSniReport(redis)
        redis.close()
        return "ping=${pong}${sni}"
    } catch (err: Exception) {
        if (let Some(redis) <- client) {
            redis.close()
        }
        return "error=${err.message}"
    }
}

func cjRedisPingImpl(runtime: JSContext, callInfo: JSCallInfo): JSValue {
    let host = callInfo[0].toString()
    let port = UInt16(callInfo[1].toNumber())
    let credential = callInfo[2].toString()
    runtime.string(sdkTcpRedisPing(host, port, credential)).toJSValue()
}

func cjRedisTlsPingImpl(runtime: JSContext, callInfo: JSCallInfo): JSValue {
    let host = callInfo[0].toString()
    let port = UInt16(callInfo[1].toNumber())
    let verifyName = callInfo[2].toString()
    let ca = callInfo[3].toString()
    let credential = callInfo[4].toString()
    runtime.string(sdkTlsRedisPing(host, port, verifyName, ca, credential)).toJSValue()
}

func sessionStatusResult(runtime: JSContext, ok: Bool, state: String, code: String, message: String): JSValue {
    let obj = runtime.object()
    obj.setProperty("ok", runtime.boolean(ok).toJSValue())
    obj.setProperty("state", runtime.string(state).toJSValue())
    obj.setProperty("errorCode", runtime.string(code).toJSValue())
    obj.setProperty("errorMessage", runtime.string(message).toJSValue())
    return obj.toJSValue()
}

func commandResult(runtime: JSContext, ok: Bool, typeName: String, value: String, code: String, message: String): JSValue {
    let obj = runtime.object()
    obj.setProperty("ok", runtime.boolean(ok).toJSValue())
    obj.setProperty("type", runtime.string(typeName).toJSValue())
    obj.setProperty("value", runtime.string(value).toJSValue())
    obj.setProperty("errorCode", runtime.string(code).toJSValue())
    obj.setProperty("errorMessage", runtime.string(message).toJSValue())
    return obj.toJSValue()
}

func readStringArray(value: JSValue): Array<String> {
    let result = ArrayList<String>()
    if (!value.isObject()) {
        return result.toArray()
    }
    let arr = value.asArray()
    var index: Int64 = 0
    while (index < arr.size) {
        result.add(arr[index].toString())
        index = index + 1
    }
    return result.toArray()
}

func parsePort(value: JSValue): ?UInt16 {
    let raw = value.toNumber()
    if (raw <= 0.0 || raw > 65535.0) {
        return None
    }
    return Some(UInt16(raw))
}

/**
 * 会话状态回调随 open 一起传入，在建连前挂好，避免漏掉「连接中」事件。
 * 不单独导出注册函数，是为了保持原生模块导出表稳定。
 */
func attachStateCallback(runtime: JSContext, id: String, callInfo: JSCallInfo, index: Int64): Unit {
    // 不用 callInfo.count：部分 SDK 的 ark_interop 兼容层没有该访问器，
    // 直接按下标取并在越界时忽略即可。
    try {
        let value = callInfo[index]
        if (value.isFunction()) {
            getOrCreateSlot(id).setCallback(runtime, value.asFunction())
        }
    } catch (err: Exception) {
        ()
    }
}

func cjConnOpenImpl(runtime: JSContext, callInfo: JSCallInfo): JSValue {
    let id = callInfo[0].toString()
    let host = callInfo[1].toString()
    attachStateCallback(runtime, id, callInfo, 6)
    let port = parsePort(callInfo[2])
    let credential = callInfo[3].toString()
    let db = Int64(callInfo[4].toNumber())
    let timeoutMs = Int64(callInfo[5].toNumber())
    match (port) {
        case None => return sessionStatusResult(runtime, false, "closed", "invalid_argument", "port out of range")
        case Some(parsedPort) => try {
            let state = openSession(id, host, parsedPort, credential, db, timeoutMs, None)
            return sessionStatusResult(runtime, true, state, "", "")
        } catch (err: Exception) {
            return sessionStatusResult(runtime, false, "closed", "connect_failed", err.message)
        }
    }
}

func cjConnOpenTlsImpl(runtime: JSContext, callInfo: JSCallInfo): JSValue {
    let id = callInfo[0].toString()
    let host = callInfo[1].toString()
    attachStateCallback(runtime, id, callInfo, 8)
    let port = parsePort(callInfo[2])
    let verifyName = callInfo[3].toString()
    let ca = callInfo[4].toString()
    let credential = callInfo[5].toString()
    let db = Int64(callInfo[6].toNumber())
    let timeoutMs = Int64(callInfo[7].toNumber())
    match (port) {
        case None => return sessionStatusResult(runtime, false, "closed", "invalid_argument", "port out of range")
        case Some(parsedPort) => try {
            let tlsConfig = Some(buildTlsConfig(verifyName, ca))
            let state = openSession(id, host, parsedPort, credential, db, timeoutMs, tlsConfig)
            return sessionStatusResult(runtime, true, state, "", "")
        } catch (err: Exception) {
            return sessionStatusResult(runtime, false, "closed", "connect_failed", err.message)
        }
    }
}

func cjConnOpenModeImpl(runtime: JSContext, callInfo: JSCallInfo): JSValue {
    let id = callInfo[0].toString()
    let mode = callInfo[1].toString()
    attachStateCallback(runtime, id, callInfo, 8)
    let host = callInfo[2].toString()
    let port = parsePort(callInfo[3])
    let masterName = callInfo[4].toString()
    let credential = callInfo[5].toString()
    let db = Int64(callInfo[6].toNumber())
    let timeoutMs = Int64(callInfo[7].toNumber())
    match (port) {
        case None => return sessionStatusResult(runtime, false, "closed", "invalid_argument", "port out of range")
        case Some(parsedPort) => try {
            let state = openSessionMode(id, mode, host, parsedPort, masterName, credential, db, timeoutMs, None)
            return sessionStatusResult(runtime, true, state, "", "")
        } catch (err: Exception) {
            return sessionStatusResult(runtime, false, "closed", "connect_failed", err.message)
        }
    }
}

func cjConnOpenModeTlsImpl(runtime: JSContext, callInfo: JSCallInfo): JSValue {
    let id = callInfo[0].toString()
    let mode = callInfo[1].toString()
    attachStateCallback(runtime, id, callInfo, 10)
    let host = callInfo[2].toString()
    let port = parsePort(callInfo[3])
    let masterName = callInfo[4].toString()
    let verifyName = callInfo[5].toString()
    let ca = callInfo[6].toString()
    let credential = callInfo[7].toString()
    let db = Int64(callInfo[8].toNumber())
    let timeoutMs = Int64(callInfo[9].toNumber())
    match (port) {
        case None => return sessionStatusResult(runtime, false, "closed", "invalid_argument", "port out of range")
        case Some(parsedPort) => try {
            let tls = buildTlsConfig(verifyName, ca)
            let state = openSessionMode(id, mode, host, parsedPort, masterName, credential, db, timeoutMs, Some(tls))
            return sessionStatusResult(runtime, true, state, "", "")
        } catch (err: Exception) {
            return sessionStatusResult(runtime, false, "closed", "connect_failed", err.message)
        }
    }
}

func cjConnCloseImpl(runtime: JSContext, callInfo: JSCallInfo): JSValue {
    let id = callInfo[0].toString()
    match (cangjieSessions.get(id)) {
        case Some(slot) => closeSlot(slot)
        case None => ()
    }
    return sessionStatusResult(runtime, true, "closed", "", "")
}

func cjConnStateImpl(runtime: JSContext, callInfo: JSCallInfo): JSValue {
    let id = callInfo[0].toString()
    match (cangjieSessions.get(id)) {
        case Some(slot) => return sessionStatusResult(runtime, true, slot.state, "", "")
        case None => return sessionStatusResult(runtime, true, "missing", "", "")
    }
}

func cjCmdExecuteImpl(runtime: JSContext, callInfo: JSCallInfo): JSValue {
    let id = callInfo[0].toString()
    let commandName = callInfo[1].toString()
    let args = readStringArray(callInfo[2])
    let timeoutMs = Int64(callInfo[3].toNumber())
    try {
        let (typeName, value) = executeOnSession(id, commandName, args, timeoutMs)
        return commandResult(runtime, true, typeName, value, "", "")
    } catch (err: ReadOnlyViolationException) {
        return commandResult(runtime, false, "", "", "read_only", err.message)
    } catch (err: RedisTimeoutException) {
        return commandResult(runtime, false, "", "", "timeout", err.message)
    } catch (err: RedisServerReplyException) {
        return commandResult(runtime, false, "", "", classifyServerError(err.reply), err.reply)
    } catch (err: Exception) {
        return commandResult(runtime, false, "", "", "command_failed", err.message)
    }
}

func emptyKeys(): Array<String> {
    return ArrayList<String>().toArray()
}

func scanPageResult(runtime: JSContext, ok: Bool, cursor: String, keys: Array<String>, code: String, message: String): JSValue {
    let values = ArrayList<JSValue>()
    for (key in keys) {
        values.add(runtime.string(key).toJSValue())
    }
    let obj = runtime.object()
    obj.setProperty("ok", runtime.boolean(ok).toJSValue())
    obj.setProperty("cursor", runtime.string(cursor).toJSValue())
    obj.setProperty("keys", runtime.array(values.toArray()).toJSValue())
    obj.setProperty("errorCode", runtime.string(code).toJSValue())
    obj.setProperty("errorMessage", runtime.string(message).toJSValue())
    return obj.toJSValue()
}

func cjKeyScanPageImpl(runtime: JSContext, callInfo: JSCallInfo): JSValue {
    let id = callInfo[0].toString()
    let cursor = callInfo[1].toString()
    let count = Int64(callInfo[2].toNumber())
    let pattern = callInfo[3].toString()
    let timeoutMs = Int64(callInfo[4].toNumber())
    if (count <= 0) {
        return scanPageResult(runtime, false, "0", emptyKeys(), "invalid_argument", "count must be positive")
    }
    try {
        let (nextCursor, keys) = scanOnSession(id, cursor, count, pattern, timeoutMs)
        return scanPageResult(runtime, true, nextCursor, keys, "", "")
    } catch (err: RedisTimeoutException) {
        return scanPageResult(runtime, false, "0", emptyKeys(), "timeout", err.message)
    } catch (err: RedisServerReplyException) {
        return scanPageResult(runtime, false, "0", emptyKeys(), classifyServerError(err.reply), err.reply)
    } catch (err: Exception) {
        return scanPageResult(runtime, false, "0", emptyKeys(), "command_failed", err.message)
    }
}

func cjKeyScanAllKeysImpl(runtime: JSContext, callInfo: JSCallInfo): JSValue {
    let id = callInfo[0].toString()
    let pattern = callInfo[1].toString()
    let count = Int64(callInfo[2].toNumber())
    let timeoutMs = Int64(callInfo[3].toNumber())
    try {
        let keys = scanAllOnSession(id, pattern, count, timeoutMs)
        return scanPageResult(runtime, true, "0", keys, "", "")
    } catch (err: RedisTimeoutException) {
        return scanPageResult(runtime, false, "0", emptyKeys(), "timeout", err.message)
    } catch (err: RedisServerReplyException) {
        return scanPageResult(runtime, false, "0", emptyKeys(), classifyServerError(err.reply), err.reply)
    } catch (err: Exception) {
        return scanPageResult(runtime, false, "0", emptyKeys(), "command_failed", err.message)
    }
}

func readValueResult(runtime: JSContext, ok: Bool, valueType: String, cursor: String, values: Array<String>,
    truncated: Bool, code: String, message: String): JSValue {
    let items = ArrayList<JSValue>()
    for (value in values) {
        items.add(runtime.string(value).toJSValue())
    }
    let obj = runtime.object()
    obj.setProperty("ok", runtime.boolean(ok).toJSValue())
    obj.setProperty("type", runtime.string(valueType).toJSValue())
    obj.setProperty("cursor", runtime.string(cursor).toJSValue())
    obj.setProperty("values", runtime.array(items.toArray()).toJSValue())
    obj.setProperty("truncated", runtime.boolean(truncated).toJSValue())
    obj.setProperty("errorCode", runtime.string(code).toJSValue())
    obj.setProperty("errorMessage", runtime.string(message).toJSValue())
    return obj.toJSValue()
}

func cjValueReadPageImpl(runtime: JSContext, callInfo: JSCallInfo): JSValue {
    let id = callInfo[0].toString()
    let key = callInfo[1].toString()
    let cursor = callInfo[2].toString()
    let count = Int64(callInfo[3].toNumber())
    let timeoutMs = Int64(callInfo[4].toNumber())
    try {
        let page = readValueOnSession(id, key, cursor, count, timeoutMs)
        return readValueResult(runtime, true, page.valueType, page.cursor, page.values, page.truncated, "", "")
    } catch (err: RedisTimeoutException) {
        return readValueResult(runtime, false, "", "0", emptyKeys(), false, "timeout", err.message)
    } catch (err: RedisServerReplyException) {
        return readValueResult(runtime, false, "", "0", emptyKeys(), false, classifyServerError(err.reply), err.reply)
    } catch (err: Exception) {
        return readValueResult(runtime, false, "", "0", emptyKeys(), false, "command_failed", err.message)
    }
}

func cjConnSetReadOnlyImpl(runtime: JSContext, callInfo: JSCallInfo): JSValue {
    let id = callInfo[0].toString()
    let readOnly = callInfo[1].toBoolean()
    try {
        let mode = setSessionReadOnly(id, readOnly)
        return sessionStatusResult(runtime, true, mode, "", "")
    } catch (err: Exception) {
        return sessionStatusResult(runtime, false, "unknown", "command_failed", err.message)
    }
}

func cjConnDrainStatesImpl(runtime: JSContext, callInfo: JSCallInfo): JSValue {
    let id = callInfo[0].toString()
    let values = ArrayList<JSValue>()
    match (cangjieSessions.get(id)) {
        case Some(slot) => for (event in slot.drainEvents()) {
            let obj = runtime.object()
            obj.setProperty("state", runtime.string(event.state).toJSValue())
            obj.setProperty("errorCode", runtime.string(event.code).toJSValue())
            obj.setProperty("errorMessage", runtime.string(event.message).toJSValue())
            values.add(obj.toJSValue())
        }
        case None => ()
    }
    return runtime.array(values.toArray()).toJSValue()
}

func messageNodesToWire(items: ArrayList<RedisMessage>): Array<WireNode> {
    let nodes = ArrayList<WireNode>()
    for (item in items) {
        nodes.add(messageToWire(item))
    }
    return nodes.toArray()
}

/** 把 redis-sdk 的消息树映射成跨界 DTO；映射规则见 `reddy_engine.wire`。 */
func messageToWire(message: RedisMessage): WireNode {
    match (message) {
        case item: IntegerRedisMessage => return wireInt(item.getValue())
        case item: StringRedisMessage => return wireText(item.getValue())
        case item: BulkStringRedisMessage => match (item.getByteArray()) {
            case Some(bytes) => return wireBytes(bytes)
            case None => return wireNull()
        }
        case item: ErrorRedisMessage => return wireError(item.getValue())
        case item: BulkErrorRedisMessage => return wireError(item.getValue())
        case _: NullRedisMessage => return wireNull()
        case _: NullArraysRedisMessage => return wireNull()
        case item: BooleanRedisMessage => return wireBool(item.getValue())
        case item: DoubleRedisMessage => return wireDouble(item.getValue())
        case item: BigNumberRedisMessage => return wireBigNumber(item.getValue())
        case item: VerbatimRedisMessage => return wireVerbatim(item.getStringContent())
        case item: ArraysRedisMessage => match (item.getValue()) {
            case Some(children) => return wireArray(messageNodesToWire(children))
            case None => return wireNull()
        }
        case item: SetRedisMessage => return wireSet(messageNodesToWire(item.getValue()))
        case item: PushesRedisMessage => return wirePush(messageNodesToWire(item.getValue()))
        case item: MapRedisMessage =>
            let pairs = ArrayList<WireNode>()
            for (pair in item.getValue()) {
                pairs.add(messageToWire(pair.getKey()))
                pairs.add(messageToWire(pair.getValue()))
            }
            return wireMap(pairs.toArray())
        case _ => return wireText(message.toString())
    }
}

func wireNodesToJS(runtime: JSContext, nodes: Array<WireNode>): JSValue {
    let values = ArrayList<JSValue>()
    for (node in nodes) {
        values.add(wireToJS(runtime, node))
    }
    return runtime.array(values.toArray()).toJSValue()
}

/** DTO 到 JS 对象：标签必带，二进制与子节点/文本按标签择一挂载。 */
func wireToJS(runtime: JSContext, node: WireNode): JSValue {
    let obj = runtime.object()
    obj.setProperty("t", runtime.string(node.t).toJSValue())
    if (node.t == "b") {
        obj.setProperty("b", runtime.arrayBuffer(node.b).toJSValue())
    } else if (node.nodes.size > 0) {
        obj.setProperty("nodes", wireNodesToJS(runtime, node.nodes))
    } else if (node.v.size > 0) {
        obj.setProperty("v", runtime.string(node.v).toJSValue())
    }
    return obj.toJSValue()
}

func messageToJS(runtime: JSContext, message: RedisMessage): JSValue {
    return wireToJS(runtime, messageToWire(message))
}

func emptyNodes(): Array<JSValue> {
    return ArrayList<JSValue>().toArray()
}

func batchResult(runtime: JSContext, ok: Bool, nodes: Array<JSValue>, code: String, message: String): JSValue {
    let obj = runtime.object()
    obj.setProperty("ok", runtime.boolean(ok).toJSValue())
    obj.setProperty("nodes", runtime.array(nodes).toJSValue())
    obj.setProperty("errorCode", runtime.string(code).toJSValue())
    obj.setProperty("errorMessage", runtime.string(message).toJSValue())
    return obj.toJSValue()
}

func cjCmdExecuteBatchImpl(runtime: JSContext, callInfo: JSCallInfo): JSValue {
    let id = callInfo[0].toString()
    let raw = callInfo[1].asArray()
    let commands = ArrayList<Array<String>>()
    var index: Int64 = 0
    while (index < raw.size) {
        commands.add(readStringArray(raw[index]))
        index = index + 1
    }
    let timeoutMs = Int64(callInfo[2].toNumber())
    try {
        let replies = executeBatchOnSession(id, commands.toArray(), timeoutMs)
        let nodes = ArrayList<JSValue>()
        for (item in replies) {
            nodes.add(messageToJS(runtime, item))
        }
        return batchResult(runtime, true, nodes.toArray(), "", "")
    } catch (err: ReadOnlyViolationException) {
        return batchResult(runtime, false, emptyNodes(), "read_only", err.message)
    } catch (err: RedisTimeoutException) {
        return batchResult(runtime, false, emptyNodes(), "timeout", err.message)
    } catch (err: RedisServerReplyException) {
        return batchResult(runtime, false, emptyNodes(), classifyServerError(err.reply), err.reply)
    } catch (err: Exception) {
        return batchResult(runtime, false, emptyNodes(), "command_failed", err.message)
    }
}

func keyMetaResult(runtime: JSContext, ok: Bool, items: Array<SessionKeyMeta>, code: String, message: String): JSValue {
    let values = ArrayList<JSValue>()
    for (item in items) {
        let obj = runtime.object()
        obj.setProperty("key", runtime.string(item.key).toJSValue())
        obj.setProperty("type", runtime.string(item.valueType).toJSValue())
        obj.setProperty("ttl", runtime.number(Float64(item.ttl)).toJSValue())
        values.add(obj.toJSValue())
    }
    let root = runtime.object()
    root.setProperty("ok", runtime.boolean(ok).toJSValue())
    root.setProperty("items", runtime.array(values.toArray()).toJSValue())
    root.setProperty("errorCode", runtime.string(code).toJSValue())
    root.setProperty("errorMessage", runtime.string(message).toJSValue())
    return root.toJSValue()
}

func cjValueKeyMetaImpl(runtime: JSContext, callInfo: JSCallInfo): JSValue {
    let id = callInfo[0].toString()
    let keys = readStringArray(callInfo[1])
    let timeoutMs = Int64(callInfo[2].toNumber())
    try {
        let metas = keyMetaOnSession(id, keys, timeoutMs)
        return keyMetaResult(runtime, true, metas, "", "")
    } catch (err: RedisTimeoutException) {
        return keyMetaResult(runtime, false, emptyKeyMeta(), "timeout", err.message)
    } catch (err: RedisServerReplyException) {
        return keyMetaResult(runtime, false, emptyKeyMeta(), classifyServerError(err.reply), err.reply)
    } catch (err: Exception) {
        return keyMetaResult(runtime, false, emptyKeyMeta(), "command_failed", err.message)
    }
}

func emptyKeyMeta(): Array<SessionKeyMeta> {
    return ArrayList<SessionKeyMeta>().toArray()
}

func asyncOkText(ok: Bool): String {
    if (ok) {
        return "true"
    }
    return "false"
}

func asyncJsonStringArray(values: Array<String>): String {
    let sb = StringBuilder()
    sb.append("[")
    var first = true
    for (value in values) {
        if (!first) {
            sb.append(",")
        }
        first = false
        sb.append("\"")
        sb.append(escapeBridgeJson(value))
        sb.append("\"")
    }
    sb.append("]")
    return sb.toString()
}

func keyScanPageJson(ok: Bool, cursor: String, keys: Array<String>, code: String, message: String): String {
    return "{\"ok\":" + asyncOkText(ok) + ",\"cursor\":\"" + escapeBridgeJson(cursor) +
        "\",\"keys\":" + asyncJsonStringArray(keys) +
        ",\"errorCode\":\"" + escapeBridgeJson(code) +
        "\",\"errorMessage\":\"" + escapeBridgeJson(message) + "\"}"
}

func emptyStreamStats(): Array<StreamKeyStat> {
    return ArrayList<StreamKeyStat>().toArray()
}

func streamKeysJson(ok: Bool, stats: Array<StreamKeyStat>, code: String, message: String): String {
    let sb = StringBuilder()
    sb.append("{\"ok\":")
    sb.append(asyncOkText(ok))
    sb.append(",\"items\":[")
    var first = true
    for (stat in stats) {
        if (!first) {
            sb.append(",")
        }
        first = false
        sb.append("{\"key\":\"")
        sb.append(escapeBridgeJson(stat.name))
        sb.append("\",\"len\":")
        sb.append(stat.len.toString())
        sb.append(",\"groups\":")
        sb.append(stat.groups.toString())
        sb.append("}")
    }
    sb.append("],\"errorCode\":\"")
    sb.append(escapeBridgeJson(code))
    sb.append("\",\"errorMessage\":\"")
    sb.append(escapeBridgeJson(message))
    sb.append("\"}")
    return sb.toString()
}

func keyMetaJson(ok: Bool, items: Array<SessionKeyMeta>, code: String, message: String): String {
    let sb = StringBuilder()
    sb.append("{\"ok\":")
    sb.append(asyncOkText(ok))
    sb.append(",\"items\":[")
    var first = true
    for (item in items) {
        if (!first) {
            sb.append(",")
        }
        first = false
        sb.append("{\"key\":\"")
        sb.append(escapeBridgeJson(item.key))
        sb.append("\",\"type\":\"")
        sb.append(escapeBridgeJson(item.valueType))
        sb.append("\",\"ttl\":")
        sb.append(Int64(item.ttl).toString())
        sb.append("}")
    }
    sb.append("],\"errorCode\":\"")
    sb.append(escapeBridgeJson(code))
    sb.append("\",\"errorMessage\":\"")
    sb.append(escapeBridgeJson(message))
    sb.append("\"}")
    return sb.toString()
}

/// 异步取一页 SCAN 键名：工作线程执行，结果经 Async 回调通道按 requestId 送回，
/// 不阻塞 UI 线程（同步版本在 10 万键真库上会卡住主线程数秒）。
func cjKeyScanPageAsyncImpl(runtime: JSContext, callInfo: JSCallInfo): JSValue {
    let requestId = callInfo[0].toString()
    let id = callInfo[1].toString()
    let cursor = callInfo[2].toString()
    let count = Int64(callInfo[3].toNumber())
    let pattern = callInfo[4].toString()
    let timeoutMs = Int64(callInfo[5].toNumber())
    runFormatAsync(requestId) {
        =>
        if (count <= 0) {
            return keyScanPageJson(false, "0", emptyKeys(), "invalid_argument", "count must be positive")
        }
        var result = ""
        try {
            let (nextCursor, keys) = scanOnSession(id, cursor, count, pattern, timeoutMs)
            result = keyScanPageJson(true, nextCursor, keys, "", "")
        } catch (err: RedisTimeoutException) {
            result = keyScanPageJson(false, "0", emptyKeys(), "timeout", err.message)
        } catch (err: RedisServerReplyException) {
            result = keyScanPageJson(false, "0", emptyKeys(), classifyServerError(err.reply), err.reply)
        } catch (err: Exception) {
            result = keyScanPageJson(false, "0", emptyKeys(), "command_failed", err.message)
        }
        return result
    }
    return runtime.string("accepted").toJSValue()
}

/// 异步取一批键的 TYPE/TTL：同上，替代会阻塞 UI 线程的同步封装。
func cjValueKeyMetaAsyncImpl(runtime: JSContext, callInfo: JSCallInfo): JSValue {
    let requestId = callInfo[0].toString()
    let id = callInfo[1].toString()
    let keys = readStringArray(callInfo[2])
    let timeoutMs = Int64(callInfo[3].toNumber())
    runFormatAsync(requestId) {
        =>
        var result = ""
        try {
            let metas = keyMetaOnSession(id, keys, timeoutMs)
            result = keyMetaJson(true, metas, "", "")
        } catch (err: RedisTimeoutException) {
            result = keyMetaJson(false, emptyKeyMeta(), "timeout", err.message)
        } catch (err: RedisServerReplyException) {
            result = keyMetaJson(false, emptyKeyMeta(), classifyServerError(err.reply), err.reply)
        } catch (err: Exception) {
            result = keyMetaJson(false, emptyKeyMeta(), "command_failed", err.message)
        }
        return result
    }
    return runtime.string("accepted").toJSValue()
}

/// 异步扫全库的 stream key：SCAN TYPE 过滤在后台跑完再回传，UI 不阻塞。
func cjStreamKeysAsyncImpl(runtime: JSContext, callInfo: JSCallInfo): JSValue {
    let requestId = callInfo[0].toString()
    let id = callInfo[1].toString()
    let batch = Int64(callInfo[2].toNumber())
    let timeoutMs = Int64(callInfo[3].toNumber())
    runFormatAsync(requestId) {
        =>
        var result = ""
        try {
            let stats = streamKeyStatsOnSession(id, batch, timeoutMs)
            result = streamKeysJson(true, stats, "", "")
        } catch (err: RedisTimeoutException) {
            result = streamKeysJson(false, emptyStreamStats(), "timeout", err.message)
        } catch (err: RedisServerReplyException) {
            result = streamKeysJson(false, emptyStreamStats(), classifyServerError(err.reply), err.reply)
        } catch (err: Exception) {
            result = streamKeysJson(false, emptyStreamStats(), "command_failed", err.message)
        }
        return result
    }
    return runtime.string("accepted").toJSValue()
}

func subEventResult(runtime: JSContext, ok: Bool, kind: String, channel: String, message: String, code: String,
    detail: String): JSValue {
    let obj = runtime.object()
    obj.setProperty("ok", runtime.boolean(ok).toJSValue())
    obj.setProperty("kind", runtime.string(kind).toJSValue())
    obj.setProperty("channel", runtime.string(channel).toJSValue())
    obj.setProperty("message", runtime.string(message).toJSValue())
    obj.setProperty("errorCode", runtime.string(code).toJSValue())
    obj.setProperty("errorMessage", runtime.string(detail).toJSValue())
    return obj.toJSValue()
}

func cjSubCreateImpl(runtime: JSContext, callInfo: JSCallInfo): JSValue {
    let id = callInfo[0].toString()
    let host = callInfo[1].toString()
    let port = parsePort(callInfo[2])
    let credential = callInfo[3].toString()
    if (!callInfo[4].isFunction()) {
        return sessionStatusResult(runtime, false, "closed", "invalid_argument", "callback is not a function")
    }
    match (port) {
        case None => return sessionStatusResult(runtime, false, "closed", "invalid_argument", "port out of range")
        case Some(parsedPort) => try {
            createSubscriber(id, host, parsedPort, credential)
            setSubscriberCallback(id, runtime, callInfo[4].asFunction())
            return sessionStatusResult(runtime, true, "ready", "", "")
        } catch (err: Exception) {
            return sessionStatusResult(runtime, false, "closed", "subscribe_failed", err.message)
        }
    }
}

func cjSubCreateTlsImpl(runtime: JSContext, callInfo: JSCallInfo): JSValue {
    let id = callInfo[0].toString()
    let host = callInfo[1].toString()
    let port = parsePort(callInfo[2])
    let verifyName = callInfo[3].toString()
    let caPem = callInfo[4].toString()
    let credential = callInfo[5].toString()
    if (!callInfo[6].isFunction()) {
        return sessionStatusResult(runtime, false, "closed", "invalid_argument", "callback is not a function")
    }
    match (port) {
        case None => return sessionStatusResult(runtime, false, "closed", "invalid_argument", "port out of range")
        case Some(parsedPort) => try {
            createSubscriberTls(id, host, parsedPort, verifyName, caPem, credential)
            setSubscriberCallback(id, runtime, callInfo[6].asFunction())
            return sessionStatusResult(runtime, true, "ready", "", "")
        } catch (err: Exception) {
            return sessionStatusResult(runtime, false, "closed", "subscribe_failed", err.message)
        }
    }
}

func cjSubCreateModeImpl(runtime: JSContext, callInfo: JSCallInfo): JSValue {
    let id = callInfo[0].toString()
    let mode = callInfo[1].toString()
    let host = callInfo[2].toString()
    let port = parsePort(callInfo[3])
    let masterName = callInfo[4].toString()
    let credential = callInfo[5].toString()
    if (!callInfo[6].isFunction()) {
        return sessionStatusResult(runtime, false, "closed", "invalid_argument", "callback is not a function")
    }
    match (port) {
        case None => return sessionStatusResult(runtime, false, "closed", "invalid_argument", "port out of range")
        case Some(parsedPort) => try {
            createSubscriberMode(id, mode, host, parsedPort, masterName, credential)
            setSubscriberCallback(id, runtime, callInfo[6].asFunction())
            return sessionStatusResult(runtime, true, "ready", "", "")
        } catch (err: Exception) {
            return sessionStatusResult(runtime, false, "closed", "subscribe_failed", err.message)
        }
    }
}

func cjSubCreateModeTlsImpl(runtime: JSContext, callInfo: JSCallInfo): JSValue {
    let id = callInfo[0].toString()
    let mode = callInfo[1].toString()
    let host = callInfo[2].toString()
    let port = parsePort(callInfo[3])
    let masterName = callInfo[4].toString()
    let verifyName = callInfo[5].toString()
    let caPem = callInfo[6].toString()
    let credential = callInfo[7].toString()
    if (!callInfo[8].isFunction()) {
        return sessionStatusResult(runtime, false, "closed", "invalid_argument", "callback is not a function")
    }
    match (port) {
        case None => return sessionStatusResult(runtime, false, "closed", "invalid_argument", "port out of range")
        case Some(parsedPort) => try {
            createSubscriberModeTls(id, mode, host, parsedPort, masterName, verifyName, caPem, credential)
            setSubscriberCallback(id, runtime, callInfo[8].asFunction())
            return sessionStatusResult(runtime, true, "ready", "", "")
        } catch (err: Exception) {
            return sessionStatusResult(runtime, false, "closed", "subscribe_failed", err.message)
        }
    }
}

func cjSubSubscribeImpl(runtime: JSContext, callInfo: JSCallInfo): JSValue {
    let id = callInfo[0].toString()
    let kind = callInfo[1].toString()
    let name = callInfo[2].toString()
    try {
        subscribeOnSubscriber(id, kind, name)
        return sessionStatusResult(runtime, true, "subscribed", "", "")
    } catch (err: Exception) {
        return sessionStatusResult(runtime, false, "ready", "subscribe_failed", err.message)
    }
}

func cjSubUnsubscribeImpl(runtime: JSContext, callInfo: JSCallInfo): JSValue {
    let id = callInfo[0].toString()
    let kind = callInfo[1].toString()
    let name = callInfo[2].toString()
    try {
        unsubscribeOnSubscriber(id, kind, name)
        return sessionStatusResult(runtime, true, "ready", "", "")
    } catch (err: Exception) {
        return sessionStatusResult(runtime, false, "ready", "unsubscribe_failed", err.message)
    }
}

func cjSubOpenImpl(runtime: JSContext, callInfo: JSCallInfo): JSValue {
    let id = callInfo[0].toString()
    let host = callInfo[1].toString()
    let port = parsePort(callInfo[2])
    let credential = callInfo[3].toString()
    let channel = callInfo[4].toString()
    match (port) {
        case None => return sessionStatusResult(runtime, false, "closed", "invalid_argument", "port out of range")
        case Some(parsedPort) => try {
            openSubscriber(id, host, parsedPort, credential, channel)
            return sessionStatusResult(runtime, true, "subscribed", "", "")
        } catch (err: Exception) {
            return sessionStatusResult(runtime, false, "closed", "subscribe_failed", err.message)
        }
    }
}

func cjSubOpenPatternImpl(runtime: JSContext, callInfo: JSCallInfo): JSValue {
    let id = callInfo[0].toString()
    let host = callInfo[1].toString()
    let port = parsePort(callInfo[2])
    let credential = callInfo[3].toString()
    let pattern = callInfo[4].toString()
    match (port) {
        case None => return sessionStatusResult(runtime, false, "closed", "invalid_argument", "port out of range")
        case Some(parsedPort) => try {
            openPatternSubscriber(id, host, parsedPort, credential, pattern)
            return sessionStatusResult(runtime, true, "subscribed", "", "")
        } catch (err: Exception) {
            return sessionStatusResult(runtime, false, "closed", "subscribe_failed", err.message)
        }
    }
}

func cjSubOpenCallbackImpl(runtime: JSContext, callInfo: JSCallInfo): JSValue {
    let id = callInfo[0].toString()
    let host = callInfo[1].toString()
    let port = parsePort(callInfo[2])
    let credential = callInfo[3].toString()
    let channel = callInfo[4].toString()
    if (!callInfo[5].isFunction()) {
        return sessionStatusResult(runtime, false, "closed", "invalid_argument", "callback is not a function")
    }
    match (port) {
        case None => return sessionStatusResult(runtime, false, "closed", "invalid_argument", "port out of range")
        case Some(parsedPort) => try {
            openSubscriber(id, host, parsedPort, credential, channel)
            setSubscriberCallback(id, runtime, callInfo[5].asFunction())
            return sessionStatusResult(runtime, true, "subscribed", "", "")
        } catch (err: Exception) {
            return sessionStatusResult(runtime, false, "closed", "subscribe_failed", err.message)
        }
    }
}

func cjSubAwaitImpl(runtime: JSContext, callInfo: JSCallInfo): JSValue {
    let id = callInfo[0].toString()
    let timeoutMs = Int64(callInfo[1].toNumber())
    try {
        match (awaitSubscriber(id, timeoutMs)) {
            case Some(event) => return subEventResult(runtime, true, event.kind, event.channel, event.message, "", "")
            case None => return subEventResult(runtime, false, "", "", "", "timeout", "no message in time")
        }
    } catch (err: Exception) {
        return subEventResult(runtime, false, "", "", "", "command_failed", err.message)
    }
}

func cjSubCloseImpl(runtime: JSContext, callInfo: JSCallInfo): JSValue {
    closeSubscriber(callInfo[0].toString())
    return sessionStatusResult(runtime, true, "closed", "", "")
}

func cjInteropBoolImpl(runtime: JSContext, callInfo: JSCallInfo): JSValue {
    let value = callInfo[0].toBoolean()
    return runtime.boolean(value).toJSValue()
}

func cjCmdIsWriteImpl(runtime: JSContext, callInfo: JSCallInfo): JSValue {
    let args = readStringArray(callInfo[0])
    runtime.boolean(isWriteCommandArgs(args)).toJSValue()
}

func cjCmdNeedsConfirmImpl(runtime: JSContext, callInfo: JSCallInfo): JSValue {
    let args = readStringArray(callInfo[0])
    let strategy = callInfo[1].toString()
    let exempt = callInfo[2].toBoolean()
    runtime.boolean(needsConfirm(args, strategy, exempt)).toJSValue()
}

func cjCmdConfirmScopeImpl(runtime: JSContext, callInfo: JSCallInfo): JSValue {
    let args = readStringArray(callInfo[0])
    let db = Int64(callInfo[1].toNumber())
    let keyCount = Int64(callInfo[2].toNumber())
    runtime.string(confirmScope(args, db, keyCount)).toJSValue()
}

func cjCmdDangerousLabelsImpl(runtime: JSContext, _: JSCallInfo): JSValue {
    let items = ArrayList<JSValue>()
    for (label in DANGEROUS_LABELS) {
        items.add(runtime.string(label).toJSValue())
    }
    return runtime.array(items.toArray()).toJSValue()
}

func cjInteropArrayImpl(runtime: JSContext, callInfo: JSCallInfo): JSValue {
    let values = readStringArray(callInfo[0])
    let items = ArrayList<JSValue>()
    for (value in values) {
        items.add(runtime.string(value).toJSValue())
    }
    return runtime.array(items.toArray()).toJSValue()
}

func cjInteropBytesImpl(runtime: JSContext, callInfo: JSCallInfo): JSValue {
    let buffer = callInfo[0].asArrayBuffer()
    let bytes = buffer.readBytes()
    return runtime.arrayBuffer(bytes).toJSValue()
}

let EXPORT_MODULE = JSModule.registerModule {
    runtime, exports =>
        exports["cjAdd"] = runtime.function(cjAddImpl).toJSValue()
        exports["cjEcho"] = runtime.function(cjEchoImpl).toJSValue()
        exports["cjPing"] = runtime.function(cjPingImpl).toJSValue()
        exports["cjRedisPing"] = runtime.function(cjRedisPingImpl).toJSValue()
        exports["cjRedisTlsPing"] = runtime.function(cjRedisTlsPingImpl).toJSValue()
        exports["cjConnOpenMode"] = runtime.function(cjConnOpenModeImpl).toJSValue()
        exports["cjConnOpenModeTls"] = runtime.function(cjConnOpenModeTlsImpl).toJSValue()
        exports["cjConnOpen"] = runtime.function(cjConnOpenImpl).toJSValue()
        exports["cjConnOpenTls"] = runtime.function(cjConnOpenTlsImpl).toJSValue()
        exports["cjConnClose"] = runtime.function(cjConnCloseImpl).toJSValue()
        exports["cjConnState"] = runtime.function(cjConnStateImpl).toJSValue()
        exports["cjCmdExecute"] = runtime.function(cjCmdExecuteImpl).toJSValue()
        exports["cjKeyScanPage"] = runtime.function(cjKeyScanPageImpl).toJSValue()
        exports["cjKeyScanPageAsync"] = runtime.function(cjKeyScanPageAsyncImpl).toJSValue()
        exports["cjKeyScanAllKeys"] = runtime.function(cjKeyScanAllKeysImpl).toJSValue()
        exports["cjValueReadPage"] = runtime.function(cjValueReadPageImpl).toJSValue()
        exports["cjValueKeyMeta"] = runtime.function(cjValueKeyMetaImpl).toJSValue()
        exports["cjValueKeyMetaAsync"] = runtime.function(cjValueKeyMetaAsyncImpl).toJSValue()
        exports["cjStreamKeysAsync"] = runtime.function(cjStreamKeysAsyncImpl).toJSValue()
        exports["cjCmdExecuteBatch"] = runtime.function(cjCmdExecuteBatchImpl).toJSValue()
        exports["cjSubCreateTls"] = runtime.function(cjSubCreateTlsImpl).toJSValue()
        exports["cjSubCreateMode"] = runtime.function(cjSubCreateModeImpl).toJSValue()
        exports["cjSubCreateModeTls"] = runtime.function(cjSubCreateModeTlsImpl).toJSValue()
        exports["cjSubCreate"] = runtime.function(cjSubCreateImpl).toJSValue()
        exports["cjSubSubscribe"] = runtime.function(cjSubSubscribeImpl).toJSValue()
        exports["cjSubUnsubscribe"] = runtime.function(cjSubUnsubscribeImpl).toJSValue()
        exports["cjSubOpen"] = runtime.function(cjSubOpenImpl).toJSValue()
        exports["cjSubOpenPattern"] = runtime.function(cjSubOpenPatternImpl).toJSValue()
        exports["cjSubOpenCallback"] = runtime.function(cjSubOpenCallbackImpl).toJSValue()
        exports["cjSubAwait"] = runtime.function(cjSubAwaitImpl).toJSValue()
        exports["cjSubClose"] = runtime.function(cjSubCloseImpl).toJSValue()
        exports["cjConnSetReadOnly"] = runtime.function(cjConnSetReadOnlyImpl).toJSValue()
        exports["cjConnDrainStates"] = runtime.function(cjConnDrainStatesImpl).toJSValue()
        exports["cjCmdIsWrite"] = runtime.function(cjCmdIsWriteImpl).toJSValue()
        exports["cjCmdNeedsConfirm"] = runtime.function(cjCmdNeedsConfirmImpl).toJSValue()
        exports["cjCmdConfirmScope"] = runtime.function(cjCmdConfirmScopeImpl).toJSValue()
        exports["cjCmdDangerousLabels"] = runtime.function(cjCmdDangerousLabelsImpl).toJSValue()
        exports["cjInteropBool"] = runtime.function(cjInteropBoolImpl).toJSValue()
        exports["cjInteropArray"] = runtime.function(cjInteropArrayImpl).toJSValue()
        exports["cjInteropBytes"] = runtime.function(cjInteropBytesImpl).toJSValue()
        exports["cjHostInit"] = runtime.function(cjHostInitImpl).toJSValue()
        exports["cjHostProbe"] = runtime.function(cjHostProbeImpl).toJSValue()
        exports["cjHostAdapterProbe"] = runtime.function(cjHostAdapterProbeImpl).toJSValue()
        exports["cjAsyncSetCallback"] = runtime.function(cjAsyncSetCallbackImpl).toJSValue()
        exports["cjAsyncBegin"] = runtime.function(cjAsyncBeginImpl).toJSValue()
        exports["cjFormatOpen"] = runtime.function(cjFormatOpenImpl).toJSValue()
        exports["cjFormatSwitch"] = runtime.function(cjFormatSwitchImpl).toJSValue()
        exports["cjFormatLayer"] = runtime.function(cjFormatLayerImpl).toJSValue()
        exports["cjFormatLoadAll"] = runtime.function(cjFormatLoadAllImpl).toJSValue()
        exports["cjFormatRemember"] = runtime.function(cjFormatRememberImpl).toJSValue()
        exports["cjFormatClose"] = runtime.function(cjFormatCloseImpl).toJSValue()
        exports["cjFormatCell"] = runtime.function(cjFormatCellImpl).toJSValue()
        exports["cjFormatSelfCheck"] = runtime.function(cjFormatSelfCheckImpl).toJSValue()
    exports["cjValueProfile"] = runtime.function(cjValueProfileImpl).toJSValue()
    exports["cjValueWrite"] = runtime.function(cjValueWriteImpl).toJSValue()
    exports["cjKeyScanMatch"] = runtime.function(cjKeyScanMatchImpl).toJSValue()
    exports["cjKeyTreeDefaultExpanded"] = runtime.function(cjKeyTreeDefaultExpandedImpl).toJSValue()
    exports["cjKeyTreeIsExpanded"] = runtime.function(cjKeyTreeIsExpandedImpl).toJSValue()
    exports["cjKeyTreeAccordion"] = runtime.function(cjKeyTreeAccordionImpl).toJSValue()
    exports["cjKeyTreePrefix"] = runtime.function(cjKeyTreePrefixImpl).toJSValue()
    exports["cjConsoleSplit"] = runtime.function(cjConsoleSplitImpl).toJSValue()
    exports["cjConsoleComplete"] = runtime.function(cjConsoleCompleteImpl).toJSValue()
    exports["cjConsoleReplaceLast"] = runtime.function(cjConsoleReplaceLastImpl).toJSValue()
    exports["cjThemeNormalize"] = runtime.function(cjThemeNormalizeImpl).toJSValue()
    exports["cjThemeResolveDark"] = runtime.function(cjThemeResolveDarkImpl).toJSValue()
    exports["cjThemeLabel"] = runtime.function(cjThemeLabelImpl).toJSValue()
    exports["cjThemeNext"] = runtime.function(cjThemeNextImpl).toJSValue()
    exports["cjFontScale"] = runtime.function(cjFontScaleImpl).toJSValue()
    exports["cjRefreshParse"] = runtime.function(cjRefreshParseImpl).toJSValue()
    exports["cjRefreshLabel"] = runtime.function(cjRefreshLabelImpl).toJSValue()
    exports["cjRefreshPreset"] = runtime.function(cjRefreshPresetImpl).toJSValue()
    exports["cjRefreshCountdown"] = runtime.function(cjRefreshCountdownImpl).toJSValue()
    exports["cjDbNormalizeAliases"] = runtime.function(cjDbNormalizeAliasesImpl).toJSValue()
    exports["cjDbAliasesToRecord"] = runtime.function(cjDbAliasesToRecordImpl).toJSValue()
    exports["cjDbBuildEntries"] = runtime.function(cjDbBuildEntriesImpl).toJSValue()
    exports["cjDbParseKeyspace"] = runtime.function(cjDbParseKeyspaceImpl).toJSValue()
    exports["cjDbSelectSucceeded"] = runtime.function(cjDbSelectSucceededImpl).toJSValue()
    exports["cjConnNormalizePem"] = runtime.function(cjConnNormalizePemImpl).toJSValue()
    exports["cjProfileNewFolderId"] = runtime.function(cjProfileNewFolderIdImpl).toJSValue()
    exports["cjProfileDisplayName"] = runtime.function(cjProfileDisplayNameImpl).toJSValue()
    exports["cjProfileGroupName"] = runtime.function(cjProfileGroupNameImpl).toJSValue()
    exports["cjProfileNormalizeFolders"] = runtime.function(cjProfileNormalizeFoldersImpl).toJSValue()
    exports["cjProfileNormalizeAliases"] = runtime.function(cjProfileNormalizeAliasesImpl).toJSValue()
    exports["cjRedactArgs"] = runtime.function(cjRedactArgsImpl).toJSValue()
    exports["cjRedactLine"] = runtime.function(cjRedactLineImpl).toJSValue()
    exports["cjLogCategoryLabel"] = runtime.function(cjLogCategoryLabelImpl).toJSValue()
    exports["cjLogNormalizeCategory"] = runtime.function(cjLogNormalizeCategoryImpl).toJSValue()
        exports["cjValueSelfCheck"] = runtime.function(cjValueSelfCheckImpl).toJSValue()
        exports["cjValueMeta"] = runtime.function(cjValueMetaImpl).toJSValue()
        exports["cjValuePage"] = runtime.function(cjValuePageImpl).toJSValue()
        exports["cjServerProbe"] = runtime.function(cjServerProbeImpl).toJSValue()
        exports["cjConnSelect"] = runtime.function(cjConnSelectImpl).toJSValue()
        exports["cjConsoleRun"] = runtime.function(cjConsoleRunImpl).toJSValue()
        exports["cjKeyTreeFlat"] = runtime.function(cjKeyTreeFlatImpl).toJSValue()
        exports["cjConnName"] = runtime.function(cjConnNameImpl).toJSValue()
        exports["cjConnFolderName"] = runtime.function(cjConnFolderNameImpl).toJSValue()
        exports["cjConnIsExpanded"] = runtime.function(cjConnIsExpandedImpl).toJSValue()
        exports["cjConnToggle"] = runtime.function(cjConnToggleImpl).toJSValue()
        exports["cjConnSubtree"] = runtime.function(cjConnSubtreeImpl).toJSValue()
        exports["cjConnTreeRows"] = runtime.function(cjConnTreeRowsImpl).toJSValue()
        exports["cjConnMove"] = runtime.function(cjConnMoveImpl).toJSValue()
        exports["cjConnAddFolder"] = runtime.function(cjConnAddFolderImpl).toJSValue()
        exports["cjConnRenameFolder"] = runtime.function(cjConnRenameFolderImpl).toJSValue()
        exports["cjConnDeleteFolder"] = runtime.function(cjConnDeleteFolderImpl).toJSValue()
        exports["cjConnRemoveEntry"] = runtime.function(cjConnRemoveEntryImpl).toJSValue()
        exports["cjBreakpointOf"] = runtime.function(cjBreakpointOfImpl).toJSValue()
        exports["cjBreakpointLabel"] = runtime.function(cjBreakpointLabelImpl).toJSValue()
        exports["cjLayoutPlan"] = runtime.function(cjLayoutPlanImpl).toJSValue()
        exports["cjScreenAfterResize"] = runtime.function(cjScreenAfterResizeImpl).toJSValue()
        exports["cjClampConnsWidth"] = runtime.function(cjClampConnsWidthImpl).toJSValue()
        exports["cjClampKeysWidth"] = runtime.function(cjClampKeysWidthImpl).toJSValue()
        exports["cjNavPush"] = runtime.function(cjNavPushImpl).toJSValue()
        exports["cjNavPop"] = runtime.function(cjNavPopImpl).toJSValue()
        exports["cjNavDescribe"] = runtime.function(cjNavDescribeImpl).toJSValue()
        exports["cjShortcutBack"] = runtime.function(cjShortcutBackImpl).toJSValue()
        exports["cjShortcutOf"] = runtime.function(cjShortcutOfImpl).toJSValue()
        exports["cjShortcutHint"] = runtime.function(cjShortcutHintImpl).toJSValue()
        exports["cjConsoleNormalizeName"] = runtime.function(cjConsoleNormalizeNameImpl).toJSValue()
        exports["cjConsoleShortcutRecord"] = runtime.function(cjConsoleShortcutRecordImpl).toJSValue()
        exports["cjConsoleShortcutTop"] = runtime.function(cjConsoleShortcutTopImpl).toJSValue()
        exports["cjConsoleShortcutSanitize"] = runtime.function(cjConsoleShortcutSanitizeImpl).toJSValue()
        exports["cjSubFilter"] = runtime.function(cjSubFilterImpl).toJSValue()
        exports["cjSubMessageFromFrame"] = runtime.function(cjSubMessageFromFrameImpl).toJSValue()
        exports["cjSubIsAck"] = runtime.function(cjSubIsAckImpl).toJSValue()
        exports["cjSubValidatePublish"] = runtime.function(cjSubValidatePublishImpl).toJSValue()
        exports["cjSubRemember"] = runtime.function(cjSubRememberImpl).toJSValue()
        exports["cjSubShouldCountUnread"] = runtime.function(cjSubShouldCountUnreadImpl).toJSValue()
        exports["cjSubUnreadLabel"] = runtime.function(cjSubUnreadLabelImpl).toJSValue()
        exports["cjSubCapDrawer"] = runtime.function(cjSubCapDrawerImpl).toJSValue()
        exports["cjSubShouldRescan"] = runtime.function(cjSubShouldRescanImpl).toJSValue()
        exports["cjSubShouldRebuild"] = runtime.function(cjSubShouldRebuildImpl).toJSValue()
        exports["cjSubSerialize"] = runtime.function(cjSubSerializeImpl).toJSValue()
        exports["cjSubParse"] = runtime.function(cjSubParseImpl).toJSValue()
        exports["cjSubSetApply"] = runtime.function(cjSubSetApplyImpl).toJSValue()
        exports["cjSubSetHas"] = runtime.function(cjSubSetHasImpl).toJSValue()
        exports["cjSubSetCommands"] = runtime.function(cjSubSetCommandsImpl).toJSValue()
        exports["cjStreamCount"] = runtime.function(cjStreamCountImpl).toJSValue()
        exports["cjStreamXadd"] = runtime.function(cjStreamXaddImpl).toJSValue()
        exports["cjStreamValidateXadd"] = runtime.function(cjStreamValidateXaddImpl).toJSValue()
        exports["cjStreamPairsToArgs"] = runtime.function(cjStreamPairsToArgsImpl).toJSValue()
        exports["cjStreamFilterPairs"] = runtime.function(cjStreamFilterPairsImpl).toJSValue()
        exports["cjStreamXack"] = runtime.function(cjStreamXackImpl).toJSValue()
        exports["cjStreamGroupFromPairs"] = runtime.function(cjStreamGroupFromPairsImpl).toJSValue()
        exports["cjStreamXgroupCreate"] = runtime.function(cjStreamXgroupCreateImpl).toJSValue()
        exports["cjStreamXgroupDestroy"] = runtime.function(cjStreamXgroupDestroyImpl).toJSValue()
        exports["cjStreamXreadGroup"] = runtime.function(cjStreamXreadGroupImpl).toJSValue()
        exports["cjStreamXclaim"] = runtime.function(cjStreamXclaimImpl).toJSValue()
        exports["cjStreamValidateConsumer"] = runtime.function(cjStreamValidateConsumerImpl).toJSValue()
        exports["cjStreamMerge"] = runtime.function(cjStreamMergeImpl).toJSValue()
        exports["cjStreamAck"] = runtime.function(cjStreamAckImpl).toJSValue()
        exports["cjStreamClaim"] = runtime.function(cjStreamClaimImpl).toJSValue()
        exports["cjSettingsDefs"] = runtime.function(cjSettingsDefsImpl).toJSValue()
        exports["cjSettingsEmpty"] = runtime.function(cjSettingsEmptyImpl).toJSValue()
        exports["cjSettingsDefault"] = runtime.function(cjSettingsDefaultImpl).toJSValue()
        exports["cjSettingsParse"] = runtime.function(cjSettingsParseImpl).toJSValue()
        exports["cjSettingsMigrate"] = runtime.function(cjSettingsMigrateImpl).toJSValue()
        exports["cjSettingsResolve"] = runtime.function(cjSettingsResolveImpl).toJSValue()
        exports["cjSettingsFollows"] = runtime.function(cjSettingsFollowsImpl).toJSValue()
        exports["cjSettingsValidate"] = runtime.function(cjSettingsValidateImpl).toJSValue()
        exports["cjSettingsApply"] = runtime.function(cjSettingsApplyImpl).toJSValue()
        exports["cjSettingsClearOverride"] = runtime.function(cjSettingsClearOverrideImpl).toJSValue()
        exports["cjSettingsResetGroup"] = runtime.function(cjSettingsResetGroupImpl).toJSValue()
        exports["cjSettingsKeys"] = runtime.function(cjSettingsKeysImpl).toJSValue()
        exports["cjProfileParse"] = runtime.function(cjProfileParseImpl).toJSValue()
        exports["cjProfileImport"] = runtime.function(cjProfileImportImpl).toJSValue()
        exports["cjProfileExport"] = runtime.function(cjProfileExportImpl).toJSValue()
        exports["cjProfileSummary"] = runtime.function(cjProfileSummaryImpl).toJSValue()
        ()
}
