package ohos_app_cangjie_entry

import std.collection.ArrayList

/**
 * 连接档案：一条记录就是「一个可重连的 Redis 端点」。
 *
 * 密码只留在内存里参与本次会话，不落盘；
 * 加密凭据存储放到平台能力里程碑（OH_Asset_* FFI）再补。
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

func defaultProfiles(): ArrayList<ConnProfile> {
    let list = ArrayList<ConnProfile>()
    list.add(ConnProfile("本机反向端口", "127.0.0.1", 16379, 0, ""))
    return list
}
