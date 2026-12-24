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

    init(name: String, host: String, port: UInt16, db: Int64, password: String, group!: String = "") {
        this.name = name
        this.host = host
        this.port = port
        this.db = db
        this.password = password
        this.group = group
    }

    func label(): String {
        if (this.db > 0) {
            return "${this.host}:${this.port} / db${this.db}"
        }
        return "${this.host}:${this.port}"
    }
}

/** 首次启动不预置连接，与 ArkTS 参考版空态一致。 */
func defaultProfiles(): ArrayList<ConnProfile> {
    return ArrayList<ConnProfile>()
}
