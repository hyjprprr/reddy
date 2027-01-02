package ohos_app_cangjie_entry

import std.collection.ArrayList
import reddy_engine.i18n.tr
import stdx.net.tls.TlsClientConfig
import ohos_app_cangjie_entry.host.*
import reddy_engine.StreamEntry
import reddy_engine.respItemsOf
import reddy_engine.core.RespValue

/*
 * 宿主层会话（reddy_host）的薄封装。
 *
 * 连接、拓扑、DB 切换、命令执行全部由 reddy_host 承担；本类只保留 UI 需要的
 * 连接状态与「字符串 / 多行数组」两套结果形态，不再自建 RedisClient。
 */
class RedisConn {
    private let sessionId: String = "cjapp-main"
    private let timeoutMs: Int64 = 5000
    var connected: Bool = false
    var lostConnection: Bool = false
    /** 本次建连/测试在未填 CA 时自动抓取到的服务端证书 PEM（TOFU）。 */
    var lastFetchedCaPem: String = ""
    /** 最近一次 SCAN 的失败原因；空串表示成功。供 UI 展示可重试的错误态。 */
    var lastScanError: String = ""

    func connect(profile: ConnProfile, mode: String, masterName: String, tlsEnabled: Bool, verifyName: String,
        caPem: String): String {
        this.connected = false
        this.lastFetchedCaPem = ""
        var tls: ?TlsClientConfig = None
        if (tlsEnabled) {
            var effectiveCa = caPem
            if (caPem.trimAscii().size == 0) {
                let fetched = fetchServerCertPem(profile.host, profile.port, this.timeoutMs)
                if (fetched.size > 0) {
                    effectiveCa = fetched
                    this.lastFetchedCaPem = fetched
                }
            }
            tls = Some(buildTlsConfig(verifyName, effectiveCa))
        }
        try {
            if (mode == "sentinel" || mode == "cluster") {
                openSessionMode(this.sessionId, mode, profile.host, profile.port, masterName, profile.password,
                    profile.db, this.timeoutMs, tls)
            } else {
                openSession(this.sessionId, profile.host, profile.port, profile.password, profile.db,
                    this.timeoutMs, tls)
            }
            this.connected = true
            return ""
        } catch (err: Exception) {
            this.connected = false
            return err.message
        }
    }

    /** 测试连接：使用独立会话 id，不关闭/干扰当前活动会话；成功返回空串，失败返回错误原因。 */
    func testConnection(profile: ConnProfile, mode: String, masterName: String, tlsEnabled: Bool, verifyName: String,
        caPem: String): String {
        let testId = "cjapp-test"
        closeSessionById(testId)
        this.lastFetchedCaPem = ""
        var tls: ?TlsClientConfig = None
        if (tlsEnabled) {
            var effectiveCa = caPem
            if (caPem.trimAscii().size == 0) {
                let fetched = fetchServerCertPem(profile.host, profile.port, this.timeoutMs)
                if (fetched.size > 0) {
                    effectiveCa = fetched
                    this.lastFetchedCaPem = fetched
                }
            }
            tls = Some(buildTlsConfig(verifyName, effectiveCa))
        }
        try {
            if (mode == "sentinel" || mode == "cluster") {
                openSessionMode(testId, mode, profile.host, profile.port, masterName, profile.password, profile.db,
                    this.timeoutMs, tls)
            } else {
                openSession(testId, profile.host, profile.port, profile.password, profile.db, this.timeoutMs, tls)
            }
            closeSessionById(testId)
            return ""
        } catch (err: Exception) {
            closeSessionById(testId)
            return err.message
        }
    }

    func close(): Unit {
        closeSessionById(this.sessionId)
        this.connected = false
    }

    func run(command: String, args: ArrayList<String>): String {
        if (!this.connected) {
            return "ERR not connected"
        }
        try {
            let (_, value) = executeOnSession(this.sessionId, command, args.toArray(), this.timeoutMs)
            return value
        } catch (err: RedisServerReplyException) {
            return "ERR ${err.reply}"
        } catch (err: Exception) {
            if (this.connected) {
                this.lostConnection = true
            }
            return "ERR ${err.message}"
        }
    }

    func runArray(command: String, args: ArrayList<String>): ArrayList<String> {
        let out = ArrayList<String>()
        if (!this.connected) {
            out.add("ERR not connected")
            return out
        }
        try {
            for (item in executeArrayOnSession(this.sessionId, command, args.toArray(), this.timeoutMs)) {
                out.add(item)
            }
            return out
        } catch (err: RedisServerReplyException) {
            out.add(err.reply)
            return out
        } catch (err: Exception) {
            if (this.connected) {
                this.lostConnection = true
            }
            out.add("ERR ${err.message}")
            return out
        }
    }

    /** 扫描页的类型着色数据：只取 TYPE，失败时该键留空。 */
    func keyTypes(keys: Array<String>): ArrayList<String> {
        let out = ArrayList<String>()
        if (!this.connected) {
            return out
        }
        try {
            for (item in keyTypesOnSession(this.sessionId, keys, this.timeoutMs)) {
                out.add(item)
            }
        } catch (err: Exception) {
            if (this.connected) {
                this.lostConnection = true
            }
        }
        return out
    }

    func dbsize(): Int64 {
        let text = this.run("DBSIZE", ArrayList<String>())
        return parseCount(text)
    }

    /** SCAN 单页：返回 (下一个 cursor, 本页键)。失败时 cursor 为空串。 */
    func scan(cursor: String, count: Int64, pattern: String): (String, ArrayList<String>) {
        let keys = ArrayList<String>()
        this.lastScanError = ""
        if (!this.connected) {
            this.lastScanError = tr("conn.state.disconnected")
            return ("", keys)
        }
        try {
            let (next, found) = scanOnSession(this.sessionId, cursor, count, pattern, this.timeoutMs)
            for (key in found) {
                keys.add(key)
            }
            return (next, keys)
        } catch (err: Exception) {
            if (this.connected) {
                this.lostConnection = true
            }
            this.lastScanError = err.message
            return ("", keys)
        }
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

    /** 切换宿主层只读标志；写命令会在 hostkit 内被拦截。 */
    func setReadOnly(flag: Bool): String {
        try {
            return setSessionReadOnly(this.sessionId, flag)
        } catch (err: Exception) {
            return "ERR ${err.message}"
        }
    }

    func streamKeyStats(count: Int64): Array<StreamKeyStat> {
        try {
            return streamKeyStatsOnSession(this.sessionId, count, this.timeoutMs)
        } catch (err: Exception) {
            if (this.connected) {
                this.lostConnection = true
            }
            return Array<StreamKeyStat>()
        }
    }

    func streamEntries(key: String, start: String, end: String, count: Int64): Array<StreamEntry> {
        try {
            return streamEntriesOnSession(this.sessionId, key, start, end, count, this.timeoutMs)
        } catch (err: Exception) {
            if (this.connected) {
                this.lostConnection = true
            }
            return Array<StreamEntry>()
        }
    }

    func streamGroupCount(key: String): Int64 {
        if (!this.connected || key.size == 0) {
            return 0
        }
        let args = ArrayList<String>()
        args.add("XINFO")
        args.add("GROUPS")
        args.add(key)
        let reply = this.runCommandResp(args.toArray())
        return respItemsOf(reply).size
    }

    func executeArrayCommand(command: Array<String>): String {        if (command.size == 0) {
            return "ERR " + tr("ui.err.emptyCommand")
        }
        let args = ArrayList<String>()
        var i: Int64 = 1
        while (i < command.size) {
            args.add(command[i])
            i += 1
        }
        return this.run(command[0], args)
    }

    /** 单条命令的结构化回包：保留数组/映射结构，命令行按行逐项展开。 */
    func runCommandResp(args: Array<String>): RespValue {
        if (!this.connected) {
            return RespValue.RespError("not connected")
        }
        if (args.size == 0) {
            return RespValue.RespError("empty command")
        }
        let replies = this.runBatch([args])
        if (replies.size > 0) {
            return replies[0]
        }
        return RespValue.RespError("no reply")
    }

    /** 批量执行并返回结构化 RESP 回包；值页按类型解码时使用。 */
    func runBatch(commands: Array<Array<String>>): Array<RespValue> {
        if (!this.connected) {
            return Array<RespValue>()
        }
        try {
            return executeRespBatchOnSession(this.sessionId, commands, this.timeoutMs)
        } catch (err: Exception) {
            if (this.connected) {
                this.lostConnection = true
            }
            return Array<RespValue>()
        }
    }

    /** STRLEN；-1 表示键不存在或读取失败。 */
    func valueLength(key: String): Int64 {
        if (!this.connected) {
            return -1
        }
        try {
            let length = strlenOnSession(this.sessionId, key, this.timeoutMs)
            if (length < 0) {
                if (this.connected) {
                this.lostConnection = true
            }
            }
            return length
        } catch (err: Exception) {
            if (this.connected) {
                this.lostConnection = true
            }
            return -1
        }
    }

    /** GETRANGE 原始字节（左闭右闭）。 */
    func readRange(key: String, start: Int64, end: Int64): (Array<UInt8>, String) {
        if (!this.connected) {
            return (Array<UInt8>(), tr("conn.state.disconnected"))
        }
        try {
            let read = readRangeOnSession(this.sessionId, key, start, end, this.timeoutMs)
            if (read.error.size > 0) {
                return (Array<UInt8>(), read.error)
            }
            return (read.bytes, "")
        } catch (err: Exception) {
            if (this.connected) {
                this.lostConnection = true
            }
            return (Array<UInt8>(), err.message)
        }
    }
}
