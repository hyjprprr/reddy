package reddy_logic.host_core

import reddy_engine.*

/*
 * 宿主层（reddy_host）的纯规则。
 *
 * 这里只放不依赖 redis_sdk / stdx / ohos 的判定逻辑，保证能在开发机直接
 * `cjpm test`；真正的连接、TLS 解码与订阅看门狗在 `reddy_host` 里调用这些规则。
 * 这样拓扑选择、重连退避、错误分类与 TLS 装配决策都能被单测覆盖。
 */

/** 把外部传入的 mode 归一到三种拓扑之一，非法/空值一律回落 standalone。 */
public func normalizeTopology(mode: String): String {
    if (mode == "sentinel") {
        return "sentinel"
    }
    if (mode == "cluster") {
        return "cluster"
    }
    return "standalone"
}

/** 订阅重连看门狗的基础轮询间隔（毫秒）。 */
public func watchdogDelayMs(): Int64 {
    return 2000
}

/**
 * 每 5 个 tick（约 10 秒）做一次周期性强制重连；其余 tick 只在检测到断开时恢复，
 * 避免空闲期间反复重建连接。
 */
public func watchdogTickIsPeriodic(tick: Int64): Bool {
    return tick % 5 == 0
}

/** TLS 装配计划：把「服务器名 / 是否自定义 CA」与 stdx 解码解耦，便于纯逻辑测试。 */
public class TlsPlan {
    public let serverName: String
    public let useCustomCa: Bool

    public init(serverName: String, useCustomCa: Bool) {
        this.serverName = serverName
        this.useCustomCa = useCustomCa
    }
}

/** 由 verifyName 与 CA PEM 文本生成 TLS 装配计划：CA 非空才走自定义 CA。 */
public func planTls(verifyName: String, caPem: String): TlsPlan {
    return TlsPlan(verifyName, caPem.trimAscii().size > 0)
}

/** 服务端错误回复分类，委托引擎的统一规则，供宿主层复用与测试。 */
public func classifyFailure(reply: String): String {
    return classifyServerError(reply)
}
