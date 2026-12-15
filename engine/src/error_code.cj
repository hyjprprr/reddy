package reddy_engine

/**
 * 服务端错误回复的细分代码。
 *
 * redis-sdk 把 `-WRONGTYPE ...` 一类回复原样带回，ArkTS 侧只能看到一段文本。
 * 这里按回复前缀归类，让界面能区分「类型不对」「没权限」「只读副本」，
 * 而不是一律 command_failed；认不出的回复仍归 server_error。
 */
public func classifyServerError(reply: String): String {
    if (reply.startsWith("WRONGTYPE")) {
        return "wrong_type"
    }
    if (reply.startsWith("NOAUTH") || reply.contains("WRONGPASS") || reply.contains("invalid password") ||
        reply.contains("without any password") || reply.contains("no password is set")) {
        return "auth_failed"
    }
    if (reply.startsWith("READONLY")) {
        return "read_only"
    }
    if (reply.startsWith("ERR DB index is out of range")) {
        return "invalid_argument"
    }
    return "server_error"
}
