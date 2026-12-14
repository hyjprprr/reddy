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

func cjPingImpl(runtime: JSContext, callInfo: JSCallInfo): JSValue {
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

func sdkTcpRedisPing(host: String, port: UInt16, password: String): String {
    var client: ?RedisClient = None
    try {
        let redis = RedisClientBuilder.builder().host(host).port(port).password(password).build()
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

func sdkTlsRedisPing(host: String, port: UInt16, verifyName: String, ca: String, password: String): String {
    var client: ?RedisClient = None
    try {
        let config = RedisClientConfig()
        config.host = Some(host)
        config.port = Some(port)
        config.password = Some(password.toArray())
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
    let password = callInfo[2].toString()
    runtime.string(sdkTcpRedisPing(host, port, password)).toJSValue()
}

func cjRedisTlsPingImpl(runtime: JSContext, callInfo: JSCallInfo): JSValue {
    let host = callInfo[0].toString()
    let port = UInt16(callInfo[1].toNumber())
    let verifyName = callInfo[2].toString()
    let ca = callInfo[3].toString()
    let password = callInfo[4].toString()
    runtime.string(sdkTlsRedisPing(host, port, verifyName, ca, password)).toJSValue()
}

let EXPORT_MODULE = JSModule.registerModule {
    runtime, exports =>
        exports["cjAdd"] = runtime.function(cjAddImpl).toJSValue()
        exports["cjEcho"] = runtime.function(cjEchoImpl).toJSValue()
        exports["cjPing"] = runtime.function(cjPingImpl).toJSValue()
        exports["cjRedisPing"] = runtime.function(cjRedisPingImpl).toJSValue()
        exports["cjRedisTlsPing"] = runtime.function(cjRedisTlsPingImpl).toJSValue()
        ()
}
