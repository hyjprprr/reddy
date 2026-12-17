package reddy_engine

import reddy_engine.core.*

import std.collection.ArrayList

/**
 * 连接参数。
 * 单独抽成一个类，而不是让 `connect()` 接八个位置参数：调用点一旦写成
 * `connect(host, port, 5000, false, 'user', 'pwd')`，就没人能看出第四位是什么，
 * 而密码和超时被写反时又不会报错——只是会连不上或认证失败。
 */

/** 自动协商：先试 RESP3，服务端不支持则回落 RESP2。 */
public const RESP_AUTO: String = "auto"
public const RESP2: String = "2"
public const RESP3: String = "3"

/**
 * 规整 PEM：单行粘贴的证书按 64 字符折行，多行保持原样。
 * 空串和无法识别的文本原样返回，交给 TLS 层报错。
 */
public func normalizePem(pem: String): String {
    let text = trimWhitespace(pem)
    if (text.size == 0 || text.contains("\n")) {
        return text
    }
    let begin = "-----BEGIN CERTIFICATE-----"
    let end = "-----END CERTIFICATE-----"
    if (!text.startsWith(begin) || !text.endsWith(end)) {
        return text
    }
    let body = stripSpaces(text[begin.size..text.size - end.size])
    let parts = ArrayList<String>()
    var i: Int64 = 0
    while (i < body.size) {
        let stop = if (i + 64 < body.size) { i + 64 } else { body.size }
        parts.add(body[i..stop])
        i += 64
    }
    var joined = ""
    var p: Int64 = 0
    while (p < parts.size) {
        if (p > 0) {
            joined += "\n"
        }
        joined += parts[p]
        p += 1
    }
    return begin + "\n" + joined + "\n" + end
}

func stripSpaces(text: String): String {
    let out = ArrayList<Rune>()
    for (r in text.toRuneArray()) {
        if (r != r' ' && r != r'\t' && r != r'\r' && r != r'\n') {
            out.add(r)
        }
    }
    let builder = StringBuilder()
    for (r in out) {
        builder.append(r)
    }
    return builder.toString()
}

public class ConnectionOptions {
    public var host: String
    public var port: Int64
    /** 是否走 TLS（`rediss://`）。 */
    public var tls: Bool = false
    /** 自定义 CA（PEM）；为空时使用系统 CA。仅 TLS 生效。 */
    public var caPem: String = ""
    /** ACL 用户名；留空表示使用旧式 `AUTH <password>`。 */
    public var username: String = ""
    public var password: String = ""
    /** 连接建立后要切换到的库号。 */
    public var db: Int64 = 0
    public var respMode: String = RESP_AUTO
    /** `CLIENT SETNAME` 的名字，便于在服务端 `CLIENT LIST` 里认出本应用。 */
    public var clientName: String = "reddy"
    public var connectTimeoutMs: Int64 = 8000
    public var commandTimeoutMs: Int64 = 5000
    /** `standalone` / `sentinel` / `cluster`。拓扑决定由谁来解释 host:port。 */
    public var topology: String = TOPO_STANDALONE
    /** Sentinel 下被监控的 master 名称；其他拓扑留空。 */
    public var masterName: String = ""
    /** 断线是否自动重连。 */
    public var autoReconnect: Bool = true
    public var reconnectMaxAttempts: Int64 = 10

    public init(host: String, port: Int64) {
        this.host = host
        this.port = port
    }

    public func hasPassword(): Bool {
        return this.password.size > 0
    }

    public func isSentinel(): Bool {
        return this.topology == TOPO_SENTINEL
    }

    /** `AUTH` 参数：有用户名走 ACL 形式，否则走旧式单密码形式。 */
    public func authArgs(): Array<String> {
        if (this.username.size > 0) {
            return ["AUTH", this.username, this.password]
        }
        return ["AUTH", this.password]
    }

    /**
     * `HELLO` 参数，有凭据时内联 `AUTH`。
     * 内联而不是「先 AUTH 再 HELLO」：省一次往返，而且避免出现
     * 「认证成功但 HELLO 失败」这种只完成一半的中间状态。
     */
    public func helloArgs(): Array<String> {
        let args = ArrayList<String>()
        args.add("HELLO")
        args.add(RESP3)
        if (this.hasPassword()) {
            args.add("AUTH")
            args.add(if (this.username.size > 0) { this.username } else { "default" })
            args.add(this.password)
        }
        if (this.clientName.size > 0) {
            args.add("SETNAME")
            args.add(this.clientName)
        }
        return args.toArray()
    }

    /**
     * 用于状态栏、日志与诊断信息的描述文本。
     * 刻意不拼接密码，也不拼接用户名以外的凭据：这个方法会直接显示在界面上
     * 并可能被用户复制进问题反馈，任何一次「顺手把 password 也带上」都是事故。
     */
    public func describe(): String {
        if (this.isSentinel()) {
            let user2 = if (this.username.size > 0) { this.username + "@" } else { "" }
            return "sentinel://" + user2 + this.host + ":" + this.port.toString() +
                "/" + this.masterName + "/" + this.db.toString()
        }
        let scheme = if (this.tls) { "rediss://" } else { "redis://" }
        let user = if (this.username.size > 0) { this.username + "@" } else { "" }
        return scheme + user + this.host + ":" + this.port.toString() + "/" + this.db.toString()
    }
}

/**
 * 复制一份连接参数。
 * 必须复制而不是共享引用：重连、Sentinel 切换主节点、切库都会改 host/port/db；
 * 一旦改在共享对象上，用户「取消重连」后配置就永久变成了那个临时地址。
 */
public func cloneOptions(source: ConnectionOptions): ConnectionOptions {
    let copy = ConnectionOptions(source.host, source.port)
    copy.tls = source.tls
    copy.caPem = source.caPem
    copy.username = source.username
    copy.password = source.password
    copy.db = source.db
    copy.respMode = source.respMode
    copy.clientName = source.clientName
    copy.connectTimeoutMs = source.connectTimeoutMs
    copy.commandTimeoutMs = source.commandTimeoutMs
    copy.topology = source.topology
    copy.masterName = source.masterName
    copy.autoReconnect = source.autoReconnect
    copy.reconnectMaxAttempts = source.reconnectMaxAttempts
    return copy
}
