package ohos_app_cangjie_entry

import std.collection.ArrayList
import kit.PerformanceAnalysisKit.Hilog
import redis_sdk.client.*
import redis_sdk.client.api.*

/*
 * One long lived session: build once, every command reuses the same client.
 * UI talks only through this class, never to RedisClient directly.
 */
class RedisConn {
    private var client: ?RedisClient = None
    var db: Int64 = 0
    var connected: Bool = false

    var lastReplyDebug: String = ""

    func connect(profile: ConnProfile): String {
        this.close()
        try {
            let config = RedisClientConfig()
            config.host = Some(profile.host)
            config.port = Some(profile.port)
            let password = profile.password.trimAscii()
            if (password.size > 0) {
                config.password = Some(password.toArray())
            }
            config.waitResponseTimeout = Duration.second * 5
            let session = RedisClientBuilder.builder(config).build()
            let pong = session.ping()
            if (pong.size == 0) {
                return "PING got no response"
            }
            if (profile.db > 0) {
                selectDb(session, profile.db)
            }
            this.client = Some(session)
            this.db = profile.db
            this.connected = true
            return ""
        } catch (err: Exception) {
            this.client = None
            this.connected = false
            return err.message
        }
    }

    func close(): Unit {
        match (this.client) {
            case Some(session) =>
                try {
                    session.close()
                } catch (err: Exception) {
                    ()
                }
            case None => ()
        }
        this.client = None
        this.connected = false
        this.db = 0
    }

    func run(command: String, args: ArrayList<String>): String {
        match (this.client) {
            case Some(session) =>
                let reply = session.getCommandExecutor().executeCommand(buildRedisCommand(command, args))
                match (reply) {
                    case err: ErrorRedisMessage => return "ERR ${err.getValue()}"
                    case _ => return reply.toString()
                }
            case None => return "ERR not connected"
        }
    }

    func runArray(command: String, args: ArrayList<String>): ArrayList<String> {
        return unwrapArrays(execArray(command, args))
    }

    private func execArray(command: String, args: ArrayList<String>): ArrayList<String> {
        let out = ArrayList<String>()
        match (this.client) {
            case Some(session) =>
                let bytes = command.toArray()
                Hilog.info(1, "ReddyCJ", "exec ${command} args=${args.size} bytes=${bytes} size=${bytes.size}")
                let reply = session.getCommandExecutor().executeCommand(buildRedisCommand(command, args))
                match (reply) {
                    case arr: ArraysRedisMessage =>
                        this.lastReplyDebug = "ARRAYS"
                        if (let Some(children) <- arr.getValue()) {
                            for (child in children) {
                                let text = child.toString()
                                if (text.startsWith("Arrays{")) {
                                    for (inner in flattenArraysText(text)) {
                                        out.add(inner)
                                    }
                                } else {
                                    out.add(text)
                                }
                            }
                        }
                        return out
                    case err: ErrorRedisMessage =>
                        this.lastReplyDebug = "ERROR"
                        out.add(err.getValue())
                        return out
                    case _ =>
                        this.lastReplyDebug = "OTHER"
                        return flattenArraysText(reply.toString())
                }
            case None =>
                out.add("ERR not connected")
                return out
        }
    }

    func dbsize(): Int64 {
        let text = this.run("DBSIZE", ArrayList<String>())
        return parseCount(text)
    }

    func serverSummary(): String {
        let info = this.run("INFO", ArrayList<String>())
        if (info.startsWith("ERR")) {
            return info
        }
        var version = ""
        var mode = ""
        for (line in info.split("\n")) {
            let trimmed = line.trimAscii()
            if (trimmed.startsWith("redis_version:")) {
                version = trimmed["redis_version:".size..]
            }
            if (trimmed.startsWith("redis_mode:")) {
                mode = trimmed["redis_mode:".size..]
            }
        }
        if (version.size == 0) {
            return "unknown"
        }
        if (mode.size == 0) {
            return "Redis ${version}"
        }
        return "Redis ${version} / ${mode}"
    }
}

func unwrapArrays(items: ArrayList<String>): ArrayList<String> {
    if (items.size != 1) {
        return items
    }
    let head = items[0].trimAscii()
    if (!head.startsWith("Arrays{")) {
        return items
    }
    return flattenArraysText(head)
}

/*
 * Fallback: when the runtime type does not match, flatten the text form of
 * ArraysRedisMessage.toString(), which looks like `Arrays{[a, b, c]}`.
 */
func flattenArraysText(text: String): ArrayList<String> {
    let out = ArrayList<String>()
    var body = text.trimAscii()
    if (!body.startsWith("Arrays{")) {
        out.add(body)
        return out
    }
    body = body["Arrays{".size..]
    if (body.endsWith("}")) {
        body = body[..(body.size - 1)]
    }
    if (body.startsWith("[")) {
        body = body[1..]
    }
    if (body.endsWith("]")) {
        body = body[..(body.size - 1)]
    }
    if (body.size == 0) {
        return out
    }
    for (part in body.split(", ")) {
        out.add(part)
    }
    return out
}

func selectDb(client: RedisClient, db: Int64): Unit {
    let args = CommandArgs()
    args.add(db.toString())
    let reply = client.getCommandExecutor().executeCommand(RedisCommand(CommandType.SELECT, args))
    match (reply) {
        case err: ErrorRedisMessage => throw RedisException(err.getValue())
        case _ => ()
    }
}
