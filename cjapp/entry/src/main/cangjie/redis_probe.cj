package ohos_app_cangjie_entry

import std.convert.*
import redis_sdk.client.*
import redis_sdk.client.api.*

/**
 * M1 数据通道最小闭环：真机直连 Redis 做一次 PING。
 *
 * 只负责「连一次、问一句、关掉」，不持有长连接会话；
 * 长连接与命令执行在 M2 的 data/session 里统一管理。
 */
func parsePortText(text: String): UInt16 {
    try {
        return UInt16.parse(text.trimAscii())
    } catch (err: Exception) {
        return 0
    }
}

func pingRedis(host: String, portText: String, password: String): String {
    let port = parsePortText(portText)
    if (port == 0) {
        return "端口无效"
    }
    let trimmed = password.trimAscii()
    var client: ?RedisClient = None
    try {
        // 空密码时不能下发 AUTH：Redis 会回 ERR AUTH called without any password configured
        let builder = RedisClientBuilder.builder().host(host).port(port)
        let redis = if (trimmed.isEmpty()) {
            builder.build()
        } else {
            builder.password(trimmed).build()
        }
        client = Some(redis)
        let pong = redis.ping()
        redis.close()
        return "PONG ${pong}"
    } catch (err: Exception) {
        if (let Some(redis) <- client) {
            try {
                redis.close()
            } catch (closeErr: Exception) {
                ()
            }
        }
        return "失败：${err.message}"
    }
}
