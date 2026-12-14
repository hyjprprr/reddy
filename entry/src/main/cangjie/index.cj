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
        return commandResult(runtime, false, "", "", "server_error", err.reply)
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
        return scanPageResult(runtime, false, "0", emptyKeys(), "server_error", err.reply)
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
        return readValueResult(runtime, false, "", "0", emptyKeys(), false, "server_error", err.reply)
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
        exports["cjSessionOpen"] = runtime.function(cjSessionOpenImpl).toJSValue()
        exports["cjSessionOpenTls"] = runtime.function(cjSessionOpenTlsImpl).toJSValue()
        exports["cjSessionClose"] = runtime.function(cjSessionCloseImpl).toJSValue()
        exports["cjSessionState"] = runtime.function(cjSessionStateImpl).toJSValue()
        exports["cjSessionExecute"] = runtime.function(cjSessionExecuteImpl).toJSValue()
        exports["cjSessionScanPage"] = runtime.function(cjSessionScanPageImpl).toJSValue()
        exports["cjSessionReadValue"] = runtime.function(cjSessionReadValueImpl).toJSValue()
        exports["cjSessionSetReadOnly"] = runtime.function(cjSessionSetReadOnlyImpl).toJSValue()
        exports["cjInteropBool"] = runtime.function(cjInteropBoolImpl).toJSValue()
        exports["cjInteropArray"] = runtime.function(cjInteropArrayImpl).toJSValue()
        exports["cjInteropBytes"] = runtime.function(cjInteropBytesImpl).toJSValue()
        ()
}
