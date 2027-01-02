package ohos_app_cangjie_entry

import std.collection.ArrayList
import reddy_engine.i18n.tr
import std.time.DateTime
import reddy_engine.*
import reddy_engine.core.*
import reddy_engine.format.{runFormatSelfCheck, SelfCheckItem}

/** 把 RedisConn 适配成数据自检执行器；只发只读命令（PING/SCAN/TYPE 等）。 */
class ConnSelfCheckExecutor <: SelfCheckExecutor {
    private let conn: RedisConn

    init(conn: RedisConn) {
        this.conn = conn
    }

    public func execute(command: Array<String>): RespValue {
        if (command.size == 0) {
            return RespError(tr("diag.cmd.empty"))
        }
        let args = ArrayList<String>()
        var i: Int64 = 1
        while (i < command.size) {
            args.add(command[i])
            i += 1
        }
        // SCAN 的回包是 [cursor, [keys...]]，必须保留结构，否则自检只看到一坨文本、
        // 无法判断「首页为空但 cursor 未归零」这种正常情况。这里按真实分页取一页。
        if (command[0].toAsciiUpper() == "SCAN") {
            let cursor = if (args.size > 0) { args[0] } else { "0" }
            var count: Int64 = 100
            var pattern = ""
            var idx: Int64 = 1
            while (idx + 1 < args.size) {
                let flag = args[idx].toAsciiUpper()
                if (flag == "COUNT") {
                    let parsed = parseCount(args[idx + 1])
                    if (parsed > 0) {
                        count = parsed
                    }
                } else if (flag == "MATCH") {
                    pattern = args[idx + 1]
                }
                idx += 2
            }
            let (next, keys) = this.conn.scan(cursor, count, pattern)
            if (next.size == 0 && keys.size == 0 && !this.conn.connected) {
                return RespError("ERR not connected")
            }
            let items = ArrayList<RespValue>()
            for (key in keys) {
                items.add(RespBulk(utf8Encode(key)))
            }
            return RespArray([RespBulk(utf8Encode(next)), RespArray(items.toArray())])
        }
        let text = this.conn.run(command[0], args)
        if (text.startsWith("ERR")) {
            return RespError(text)
        }
        return RespSimple(text)
    }

    public func executeBatch(commands: Array<Array<String>>): Array<RespValue> {
        let replies = ArrayList<RespValue>()
        for (command in commands) {
            replies.add(this.execute(command))
        }
        return replies.toArray()
    }
}

/** 运行格式自检 + 数据自检，返回可直接展示的文本行。 */
func runSelfChecks(conn: RedisConn): ArrayList<String> {
    let lines = ArrayList<String>()
    for (line in runFormatChecks()) {
        lines.add(line)
    }
    for (line in runDataChecks(conn)) {
        lines.add(line)
    }
    return lines
}

/** 仅格式自检。 */
func runFormatChecks(): ArrayList<String> {
    let lines = ArrayList<String>()
    for (item in runFormatSelfCheck()) {
        lines.add((if (item.ok) { "✓ " } else { "✗ " }) + tr("diag.cmd.format") + item.name + " · " + item.detail)
    }
    return lines
}

/** 仅数据自检（只读命令）。 */
func runDataChecks(conn: RedisConn): ArrayList<String> {
    let lines = ArrayList<String>()
    let report = DataSelfCheck(ConnSelfCheckExecutor(conn), false).run("reddy:diag:")
    lines.add(report.summary())
    for (item in report.items) {
        let mark = if (item.ok) { "✓ " } else { "✗ " }
        let suffix = if (item.category.size > 0) { " [" + item.category + "]" } else { "" }
        lines.add(mark + tr("diag.cmd.data") + item.name + " · " + item.detail + suffix)
    }
    return lines
}

func probeArgs(parts: Array<String>): ArrayList<String> {
    let args = ArrayList<String>()
    for (part in parts) {
        args.add(part)
    }
    return args
}

/** 自检命令：PING / SET / GET / DEL / DBSIZE + 100×ECHO 顺序校验。 */
func runProbeChecks(conn: RedisConn): ArrayList<String> {
    let lines = ArrayList<String>()
    if (!conn.connected) {
        lines.add(tr("diag.cmd.notConnected"))
        return lines
    }
    let ping = conn.run("PING", ArrayList<String>())
    lines.add((if (ping.toAsciiUpper().contains("PONG")) { "✓ " } else { "✗ " }) + "PING → " + ping)
    let stamp = DateTime.now().toUnixTimeStamp().toNanoseconds().toString()
    let key = "reddy:selfcheck:" + stamp
    let setReply = conn.run("SET", probeArgs([key, "hello"]))
    lines.add((if (setReply.startsWith("ERR")) { "✗ " } else { "✓ " }) + "SET → " + setReply)
    let getReply = conn.run("GET", probeArgs([key]))
    lines.add((if (getReply == "hello") { "✓ " } else { "✗ " }) + "GET → " + getReply)
    let delReply = conn.run("DEL", probeArgs([key]))
    lines.add((if (delReply.startsWith("ERR")) { "✗ " } else { "✓ " }) + "DEL → " + delReply + tr("diag.cmd.probeCleaned"))
    let dbsize = conn.run("DBSIZE", ArrayList<String>())
    lines.add("· DBSIZE → " + dbsize)
    let startedAt = DateTime.now().toUnixTimeStamp().toNanoseconds() / 1000000
    var ordered: Int64 = 0
    var i: Int64 = 0
    while (i < 100) {
        let expected = i.toString()
        let reply = conn.run("ECHO", probeArgs([expected])).trimAscii()
        if (reply == expected) {
            ordered += 1
        }
        i += 1
    }
    let elapsed = DateTime.now().toUnixTimeStamp().toNanoseconds() / 1000000 - startedAt
    let ok = ordered == 100
    lines.add((if (ok) { "✓ " } else { "✗ " }) + "100×ECHO → " + ordered.toString() + tr("diag.cmd.echoOrdered") +
        elapsed.toString() + " ms")
    return lines
}
