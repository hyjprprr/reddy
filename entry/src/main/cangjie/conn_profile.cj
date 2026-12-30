package ohos_app_cangjie_entry

import std.collection.ArrayList

/**
 * 连接档案：一条记录就是「一个可重连的 Redis 端点」。
 *
 * 密码不落明文：内存里参与本次会话，持久化走 `cred_store.cj` 的 HUKS 密文。
 */
class ConnProfile {
    var name: String
    var host: String
    var port: UInt16
    var db: Int64
    var password: String
    var group: String
    var topology: String
    var tlsEnabled: Bool
    var masterName: String
    /** TLS 自定义 CA PEM（空表示使用系统默认信任链）。 */
    var caPem: String
    /** 导入/清除凭据后密码缺失：补全前不发起握手。 */
    var credentialPending: Bool

    init(name: String, host: String, port: UInt16, db: Int64, password: String, group!: String = "",
        topology!: String = "standalone", tlsEnabled!: Bool = false, masterName!: String = "",
        caPem!: String = "", credentialPending!: Bool = false) {
        this.name = name
        this.host = host
        this.port = port
        this.db = db
        this.password = password
        this.group = group
        this.topology = topology
        this.tlsEnabled = tlsEnabled
        this.masterName = masterName
        this.caPem = caPem
        this.credentialPending = credentialPending
    }

    func label(): String {
        if (this.db > 0) {
            return "${this.host}:${this.port} / db${this.db}"
        }
        return "${this.host}:${this.port}"
    }

    /** 列表主标题：有别名用别名，否则退回 host:port（库号放描述行，参考 nameOf）。 */
    func displayName(): String {
        if (this.name.size > 0) {
            return this.name
        }
        return "${this.host}:${this.port}"
    }

    /** 列表副标题：redis://host:port/db；TLS 时用 rediss://。 */
    func describe(): String {
        let scheme = if (this.tlsEnabled) { "rediss" } else { "redis" }
        return "${scheme}://${this.host}:${this.port}/${this.db}"
    }
}

/** 首次启动不预置连接，与 ArkTS 参考版空态一致。 */
func defaultProfiles(): ArrayList<ConnProfile> {
    return ArrayList<ConnProfile>()
}
