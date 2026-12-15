package ohos_app_cangjie_entry

import ohos.ark_interop.JSModule
import ohos.ark_interop.JSContext
import ohos.ark_interop.JSCallInfo
import ohos.ark_interop.JSValue
import std.collection.ArrayList
import stdx.net.tls.*
import stdx.net.tls.common.*
import stdx.crypto.x509.*
import stdx.crypto.common.*
import redis_sdk.client.*
import redis_sdk.client.api.*
import reddy_engine.*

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
        redis.close()
        return "ping=${pong}"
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

func cjSessionOpenImpl(runtime: JSContext, callInfo: JSCallInfo): JSValue {
    let id = callInfo[0].toString()
    let host = callInfo[1].toString()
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

func cjSessionOpenTlsImpl(runtime: JSContext, callInfo: JSCallInfo): JSValue {
    let id = callInfo[0].toString()
    let host = callInfo[1].toString()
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

func cjSessionOpenModeImpl(runtime: JSContext, callInfo: JSCallInfo): JSValue {
    let id = callInfo[0].toString()
    let mode = callInfo[1].toString()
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

func cjSessionOpenModeTlsImpl(runtime: JSContext, callInfo: JSCallInfo): JSValue {
    let id = callInfo[0].toString()
    let mode = callInfo[1].toString()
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

func cjSessionCloseImpl(runtime: JSContext, callInfo: JSCallInfo): JSValue {
    let id = callInfo[0].toString()
    match (cangjieSessions.get(id)) {
        case Some(slot) => closeSlot(slot)
        case None => ()
    }
    return sessionStatusResult(runtime, true, "closed", "", "")
}

func cjSessionStateImpl(runtime: JSContext, callInfo: JSCallInfo): JSValue {
    let id = callInfo[0].toString()
    match (cangjieSessions.get(id)) {
        case Some(slot) => return sessionStatusResult(runtime, true, slot.state, "", "")
        case None => return sessionStatusResult(runtime, true, "missing", "", "")
    }
}

func cjSessionExecuteImpl(runtime: JSContext, callInfo: JSCallInfo): JSValue {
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

func cjSessionScanPageImpl(runtime: JSContext, callInfo: JSCallInfo): JSValue {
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

func cjSessionReadValueImpl(runtime: JSContext, callInfo: JSCallInfo): JSValue {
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

func cjSessionSetReadOnlyImpl(runtime: JSContext, callInfo: JSCallInfo): JSValue {
    let id = callInfo[0].toString()
    let readOnly = callInfo[1].toBoolean()
    try {
        let mode = setSessionReadOnly(id, readOnly)
        return sessionStatusResult(runtime, true, mode, "", "")
    } catch (err: Exception) {
        return sessionStatusResult(runtime, false, "unknown", "command_failed", err.message)
    }
}

func messageArrayToJS(runtime: JSContext, items: ArrayList<RedisMessage>): JSValue {
    let values = ArrayList<JSValue>()
    for (item in items) {
        values.add(messageToJS(runtime, item))
    }
    return runtime.array(values.toArray()).toJSValue()
}

func messageToJS(runtime: JSContext, message: RedisMessage): JSValue {
    let obj = runtime.object()
    match (message) {
        case item: IntegerRedisMessage =>
            obj.setProperty("t", runtime.string("i").toJSValue())
            obj.setProperty("v", runtime.string(item.getValue().toString()).toJSValue())
        case item: StringRedisMessage =>
            obj.setProperty("t", runtime.string("s").toJSValue())
            obj.setProperty("v", runtime.string(item.getValue()).toJSValue())
        case item: BulkStringRedisMessage => match (item.getByteArray()) {
            case Some(bytes) =>
                obj.setProperty("t", runtime.string("b").toJSValue())
                obj.setProperty("b", runtime.arrayBuffer(bytes).toJSValue())
            case None => obj.setProperty("t", runtime.string("n").toJSValue())
        }
        case item: ErrorRedisMessage =>
            obj.setProperty("t", runtime.string("e").toJSValue())
            obj.setProperty("v", runtime.string(item.getValue()).toJSValue())
        case item: BulkErrorRedisMessage =>
            obj.setProperty("t", runtime.string("e").toJSValue())
            obj.setProperty("v", runtime.string(item.getValue()).toJSValue())
        case _: NullRedisMessage => obj.setProperty("t", runtime.string("n").toJSValue())
        case _: NullArraysRedisMessage => obj.setProperty("t", runtime.string("n").toJSValue())
        case item: BooleanRedisMessage =>
            obj.setProperty("t", runtime.string("bool").toJSValue())
            obj.setProperty("v", runtime.string(if (item.getValue()) {
                "true"
            } else {
                "false"
            }).toJSValue())
        case item: DoubleRedisMessage =>
            obj.setProperty("t", runtime.string("d").toJSValue())
            obj.setProperty("v", runtime.string(item.toString()).toJSValue())
        case item: BigNumberRedisMessage =>
            obj.setProperty("t", runtime.string("bignum").toJSValue())
            obj.setProperty("v", runtime.string(item.getValue()).toJSValue())
        case item: VerbatimRedisMessage =>
            obj.setProperty("t", runtime.string("verb").toJSValue())
            obj.setProperty("v", runtime.string(item.getStringContent()).toJSValue())
        case item: ArraysRedisMessage =>
            obj.setProperty("t", runtime.string("a").toJSValue())
            match (item.getValue()) {
                case Some(children) => obj.setProperty("nodes", messageArrayToJS(runtime, children))
                case None => obj.setProperty("t", runtime.string("n").toJSValue())
            }
        case item: SetRedisMessage =>
            obj.setProperty("t", runtime.string("set").toJSValue())
            obj.setProperty("nodes", messageArrayToJS(runtime, item.getValue()))
        case item: PushesRedisMessage =>
            obj.setProperty("t", runtime.string("push").toJSValue())
            obj.setProperty("nodes", messageArrayToJS(runtime, item.getValue()))
        case item: MapRedisMessage =>
            let pairs = ArrayList<JSValue>()
            for (pair in item.getValue()) {
                pairs.add(messageToJS(runtime, pair.getKey()))
                pairs.add(messageToJS(runtime, pair.getValue()))
            }
            obj.setProperty("t", runtime.string("m").toJSValue())
            obj.setProperty("nodes", runtime.array(pairs.toArray()).toJSValue())
        case _ =>
            obj.setProperty("t", runtime.string("s").toJSValue())
            obj.setProperty("v", runtime.string(message.toString()).toJSValue())
    }
    return obj.toJSValue()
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

func cjSessionExecuteBatchImpl(runtime: JSContext, callInfo: JSCallInfo): JSValue {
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

func keyMetaResult(runtime: JSContext, ok: Bool, items: Array<KeyMeta>, code: String, message: String): JSValue {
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

func cjSessionKeyMetaImpl(runtime: JSContext, callInfo: JSCallInfo): JSValue {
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

func emptyKeyMeta(): Array<KeyMeta> {
    return ArrayList<KeyMeta>().toArray()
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
        exports["cjSessionOpenMode"] = runtime.function(cjSessionOpenModeImpl).toJSValue()
        exports["cjSessionOpenModeTls"] = runtime.function(cjSessionOpenModeTlsImpl).toJSValue()
        exports["cjSessionOpen"] = runtime.function(cjSessionOpenImpl).toJSValue()
        exports["cjSessionOpenTls"] = runtime.function(cjSessionOpenTlsImpl).toJSValue()
        exports["cjSessionClose"] = runtime.function(cjSessionCloseImpl).toJSValue()
        exports["cjSessionState"] = runtime.function(cjSessionStateImpl).toJSValue()
        exports["cjSessionExecute"] = runtime.function(cjSessionExecuteImpl).toJSValue()
        exports["cjSessionScanPage"] = runtime.function(cjSessionScanPageImpl).toJSValue()
        exports["cjSessionReadValue"] = runtime.function(cjSessionReadValueImpl).toJSValue()
        exports["cjSessionKeyMeta"] = runtime.function(cjSessionKeyMetaImpl).toJSValue()
        exports["cjSessionExecuteBatch"] = runtime.function(cjSessionExecuteBatchImpl).toJSValue()
        exports["cjSubCreateTls"] = runtime.function(cjSubCreateTlsImpl).toJSValue()
        exports["cjSubCreate"] = runtime.function(cjSubCreateImpl).toJSValue()
        exports["cjSubSubscribe"] = runtime.function(cjSubSubscribeImpl).toJSValue()
        exports["cjSubUnsubscribe"] = runtime.function(cjSubUnsubscribeImpl).toJSValue()
        exports["cjSubOpen"] = runtime.function(cjSubOpenImpl).toJSValue()
        exports["cjSubOpenPattern"] = runtime.function(cjSubOpenPatternImpl).toJSValue()
        exports["cjSubOpenCallback"] = runtime.function(cjSubOpenCallbackImpl).toJSValue()
        exports["cjSubAwait"] = runtime.function(cjSubAwaitImpl).toJSValue()
        exports["cjSubClose"] = runtime.function(cjSubCloseImpl).toJSValue()
        exports["cjSessionSetReadOnly"] = runtime.function(cjSessionSetReadOnlyImpl).toJSValue()
        exports["cjInteropBool"] = runtime.function(cjInteropBoolImpl).toJSValue()
        exports["cjInteropArray"] = runtime.function(cjInteropArrayImpl).toJSValue()
        exports["cjInteropBytes"] = runtime.function(cjInteropBytesImpl).toJSValue()
        ()
}
