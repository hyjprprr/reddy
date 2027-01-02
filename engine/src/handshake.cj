package reddy_engine

import std.collection.ArrayList
import reddy_engine.i18n.{tr, tf}
import reddy_engine.core.*

/**
 * 连接握手：协议协商 + 认证 + 选库。
 *
 * 这段逻辑之所以独立于会话实现，是因为它的正确性完全取决于
 * 「服务端返回了哪一条错误」，而错误分类是纯判断。把它做成 exec 注入的纯函数，
 * 就能用假服务端覆盖十几种真实世界的错误组合（Redis 5、requirepass、
 * ACL、无密码却给了密码……），不必为每种情况启动一个实例。
 *
 * 顺序很关键：先 HELLO 再 AUTH。反过来做的话，如果服务端根本没设密码，
 * `AUTH` 会返回「no password is set」，把「连接成功」误判成「认证失败」。
 */

public const ERR_AUTH_REQUIRED: String = "auth_required"
public const ERR_AUTH_FAILED: String = "auth_failed"
public const ERR_SELECT_FAILED: String = "select_failed"
public const ERR_PROTOCOL: String = "protocol"

public interface HandshakeExecutor {
    func execute(command: Array<String>): RespValue
}

/** 带分类码的握手错误：界面据此决定是弹密码框、提示版本过低，还是显示服务端原文。 */
public class HandshakeFailure {
    public let code: String
    public let message: String

    public init(code: String, message: String) {
        this.code = code
        this.message = message
    }
}

public class HandshakeResult {
    /** `'3'` 或 `'2'`，即实际生效的 RESP 版本。 */
    public let protocol: String
    public let serverVersion: String
    public let authenticated: Bool
    public let db: Int64
    /** 协商过程中值得告知用户的事实（回落原因等），非错误。 */
    public let notes: Array<String>
    /** 空串表示成功；否则取 ERR_* 分类。 */
    public let errorCode: String
    public let errorMessage: String

    public init(protocol: String, serverVersion: String, authenticated: Bool, db: Int64,
        notes: Array<String>, errorCode: String, errorMessage: String) {
        this.protocol = protocol
        this.serverVersion = serverVersion
        this.authenticated = authenticated
        this.db = db
        this.notes = notes
        this.errorCode = errorCode
        this.errorMessage = errorMessage
    }

    public func ok(): Bool {
        return this.errorCode.size == 0
    }

    public func describe(): String {
        let parts = ArrayList<String>()
        parts.add("RESP" + this.protocol)
        if (this.serverVersion.size > 0) {
            parts.add("Redis " + this.serverVersion)
        }
        if (this.authenticated) {
            parts.add(tr("err.handshake.authenticated"))
        }
        parts.add("db" + this.db.toString())
        var text = handshakeJoin(parts.toArray(), " · ")
        if (this.notes.size > 0) {
            text = text + "（" + handshakeJoin(this.notes, "；") + "）"
        }
        return text
    }
}

public func performHandshake(options: ConnectionOptions, exec: HandshakeExecutor): HandshakeResult {
    let notes = ArrayList<String>()
    var protocol = RESP2
    var authenticated = false
    var serverVersion = ""

    if (options.respMode == RESP2) {
        notes.add(tr("err.handshake.resp2Fixed"))
    } else {
        let hello = exec.execute(options.helloArgs())
        if (isErrorReply(hello)) {
            let message = errorMessageOf(hello)
            if (isNoPasswordSet(message)) {
                return failResult(ERR_AUTH_FAILED, tr("err.auth.noPasswordSet"))
            }
            if (isWrongPass(message)) {
                return failResult(ERR_AUTH_FAILED, tf("err.auth.failed", [message]))
            }
            if (isNoAuth(message)) {
                // 服务端要求先登录才能协商协议：先认证，再重试一次 HELLO
                let authFailure = authenticate(options, exec)
                match (authFailure) {
                    case Some(failure) => return failResult(failure.code, failure.message)
                    case None => ()
                }
                authenticated = true
                let retry = exec.execute(helloArgsWithoutAuth(options))
                if (!isErrorReply(retry)) {
                    protocol = RESP3
                    serverVersion = readField(retry, "version")
                } else {
                    let retryMessage = errorMessageOf(retry)
                    if (isNoProto(retryMessage) || isUnknownCommand(retryMessage)) {
                        protocol = RESP2
                        notes.add(tr("err.handshake.authenticatedNoResp3"))
                    } else {
                        return failResult(ERR_PROTOCOL, tf("err.handshake.helloRetryFailed", [retryMessage]))
                    }
                }
            } else if (isUnknownCommand(message)) {
                protocol = RESP2
                notes.add(tr("err.handshake.noHelloFallback"))
            } else if (isNoProto(message)) {
                protocol = RESP2
                notes.add(tr("err.handshake.noResp3Fallback"))
            } else {
                return failResult(ERR_PROTOCOL, tf("err.handshake.helloFailed", [message]))
            }
        } else {
            protocol = RESP3
            serverVersion = readField(hello, "version")
            // 凭据是内联在 HELLO 里的，成功即等于已认证；不置位会再发一次 AUTH，
            // 而「服务端无密码却给了密码」的实例会因此报错——连接明明已经可用。
            authenticated = options.hasPassword()
        }

        if (options.respMode == RESP3 && protocol != RESP3) {
            return failResult(ERR_PROTOCOL, tr("err.handshake.resp3Required"))
        }
    }

    if (!authenticated) {
        if (options.hasPassword()) {
            let authFailure = authenticate(options, exec)
            match (authFailure) {
                case Some(failure) => return failResult(failure.code, failure.message)
                case None => ()
            }
            authenticated = true
        } else if (protocol == RESP2) {
            // 仅在回落 RESP2 时探测：HELLO 3 成功本身已经证明服务端接受了这条未认证的连接，
            // 再发 PING 只会白白多一次往返。而 RESP2 路径没有等价证据（Redis 5 的 HELLO
            // 不可用），必须探一次——否则用户会以为连上了，直到点开第一个键才看到 NOAUTH。
            let probe = exec.execute(["PING"])
            if (isErrorReply(probe)) {
                let message = errorMessageOf(probe)
                if (isNoAuth(message)) {
                    return failResult(ERR_AUTH_REQUIRED, tr("err.auth.required"))
                }
                return failResult(ERR_PROTOCOL, tf("err.handshake.probeFailed", [message]))
            }
        }
    }

    if (options.db != 0) {
        let selected = exec.execute(["SELECT", options.db.toString()])
        if (isErrorReply(selected)) {
            return failResult(ERR_SELECT_FAILED,
                tf("err.handshake.selectFailed", [options.db.toString(), errorMessageOf(selected)]))
        }
    }

    return HandshakeResult(protocol, serverVersion, authenticated, options.db, notes.toArray(), "", "")
}

func failResult(code: String, message: String): HandshakeResult {
    return HandshakeResult(RESP2, "", false, 0, Array<String>(), code, message)
}

/** 建立连接后的第一条命令，单独导出便于测试断言「认证信息内联在 HELLO 里」。 */
public func helloArgsWithoutAuth(options: ConnectionOptions): Array<String> {
    let args = ArrayList<String>()
    args.add("HELLO")
    args.add(RESP3)
    if (options.clientName.size > 0) {
        args.add("SETNAME")
        args.add(options.clientName)
    }
    return args.toArray()
}

func authenticate(options: ConnectionOptions, exec: HandshakeExecutor): ?HandshakeFailure {
    if (!options.hasPassword()) {
        return Some(HandshakeFailure(ERR_AUTH_REQUIRED, tr("err.auth.required")))
    }
    let reply = exec.execute(options.authArgs())
    if (!isErrorReply(reply)) {
        return None
    }
    let message = errorMessageOf(reply)
    if (isNoPasswordSet(message)) {
        return Some(HandshakeFailure(ERR_AUTH_FAILED, tr("err.auth.noPasswordSet")))
    }
    return Some(HandshakeFailure(ERR_AUTH_FAILED, tf("err.auth.failed", [message])))
}

/** 从 `HELLO` 回复里取字段。RESP3 是映射，RESP2 是扁平的键值数组，两种都要认。 */
func readField(reply: RespValue, name: String): String {
    match (reply) {
        case RespMap(entries) =>
            for (entry in entries) {
                if (handshakeText(entry.key) == name) {
                    return handshakeText(entry.value)
                }
            }
            return ""
        case RespArray(items) =>
            var i: Int64 = 0
            while (i + 1 < items.size) {
                if (handshakeText(items[i]) == name) {
                    return handshakeText(items[i + 1])
                }
                i += 2
            }
            return ""
        case _ => return ""
    }
}

func isErrorReply(reply: RespValue): Bool {
    match (reply) {
        case RespError(_) => return true
        case _ => return false
    }
}

func errorMessageOf(reply: RespValue): String {
    match (reply) {
        case RespError(message) => return message
        case _ => return ""
    }
}

// ---- 错误分类：只认服务端原文里的特征串，不猜状态码 ----

func upperText(text: String): String {
    return text.toAsciiUpper()
}

func isNoAuth(message: String): Bool {
    return upperText(message).contains("NOAUTH")
}

func isWrongPass(message: String): Bool {
    let text = upperText(message)
    return text.contains("WRONGPASS") || text.contains("INVALID USERNAME-PASSWORD")
}

/** 服务端根本没设密码，客户端却发了 AUTH / HELLO AUTH。 */
func isNoPasswordSet(message: String): Bool {
    let text = upperText(message)
    return text.contains("NO PASSWORD IS SET") || text.contains("WITHOUT ANY PASSWORD") ||
        text.contains("DID YOU MEAN AUTH")
}

func isUnknownCommand(message: String): Bool {
    return upperText(message).contains("UNKNOWN COMMAND")
}

func isNoProto(message: String): Bool {
    return upperText(message).contains("NOPROTO")
}

func handshakeJoin(parts: Array<String>, separator: String): String {
    var out = ""
    var i: Int64 = 0
    while (i < parts.size) {
        if (i > 0) {
            out += separator
        }
        out += parts[i]
        i += 1
    }
    return out
}

func handshakeText(value: RespValue): String {
    match (value) {
        case RespBulk(bytes) => return utf8Decode(bytes)
        case RespSimple(text) => return text
        case RespInteger(_, raw) => return raw
        case RespDouble(_, raw) => return raw
        case RespBigNumber(digits) => return digits
        case RespVerbatim(_, text) => return text
        case RespBool(flag) => return if (flag) { "true" } else { "false" }
        case _ => return ""
    }
}
