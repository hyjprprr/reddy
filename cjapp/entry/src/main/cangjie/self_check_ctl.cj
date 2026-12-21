package ohos_app_cangjie_entry

import std.collection.ArrayList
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
            return RespError("空命令")
        }
        let args = ArrayList<String>()
        var i: Int64 = 1
        while (i < command.size) {
            args.add(command[i])
            i += 1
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
    for (item in runFormatSelfCheck()) {
        lines.add((if (item.ok) { "✓ " } else { "✗ " }) + "格式 · " + item.name + " · " + item.detail)
    }
    let report = DataSelfCheck(ConnSelfCheckExecutor(conn), false).run("reddy:diag:")
    lines.add(report.summary())
    for (item in report.items) {
        let mark = if (item.ok) { "✓ " } else { "✗ " }
        let suffix = if (item.category.size > 0) { " [" + item.category + "]" } else { "" }
        lines.add(mark + "数据 · " + item.name + " · " + item.detail + suffix)
    }
    return lines
}
