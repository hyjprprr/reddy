package reddy_engine

import std.collection.ArrayList
import reddy_engine.i18n.{tr, tf}
import std.time.DateTime
import reddy_engine.core.*

/**
 * 控制台执行的统一出口（D11）。
 *
 * 原始命令、SELECT、INFO/DBSIZE 这类页面级命令都在这里收口：
 * 输入一行文本，输出可直接渲染的行模型（文本、类型、缩进、耗时、错误分类）。
 * ArkTS 不再解析 RESP 树，也不再自己拼「命令回显 + 结果 + 错误」三套分支。
 */
public class ConsoleExecution {
    public var ok: Bool = false
    public var lines: Array<ConsoleLine> = Array<ConsoleLine>()
    public var errorCode: String = ""
    public var errorMessage: String = ""
    public var elapsedMs: Int64 = 0

    public init() {}
}

public func consoleRun(line: String, executor: (Array<String>) -> RespValue, readOnly: Bool): ConsoleExecution {
    let execution = ConsoleExecution()
    let start = nowMillis()
    let split = splitCommand(line)
    if (split.error.size > 0) {
        execution.lines = [ConsoleLine(split.error, "err", 0)]
        execution.errorCode = "invalid_argument"
        execution.errorMessage = split.error
        execution.elapsedMs = nowMillis() - start
        return execution
    }
    if (split.args.size == 0) {
        execution.lines = [ConsoleLine(tr("console.enterCommand"), "note", 0)]
        execution.elapsedMs = nowMillis() - start
        return execution
    }
    if (readOnly && isWriteCommandArgs(split.args)) {
        let message = tr("console.readOnly")
        execution.lines = [ConsoleLine(message, "err", 0)]
        execution.errorCode = "read_only"
        execution.errorMessage = message
        execution.elapsedMs = nowMillis() - start
        return execution
    }
    let reply = executor(split.args)
    if (respIsError(reply)) {
        let message = respErrorText(reply)
        execution.lines = [ConsoleLine(message, "err", 0)]
        execution.errorCode = classifyServerError(message)
        execution.errorMessage = message
        execution.elapsedMs = nowMillis() - start
        return execution
    }
    let lines = ArrayList<ConsoleLine>()
    // 命令回显：先把用户输入原样放一行，再展开结果，便于对照
    lines.add(ConsoleLine(line, "cmd", 0))
    for (item in replyLines(reply, 0)) {
        lines.add(item)
    }
    let name = commandName(split.args)
    if (name == "SELECT" && split.args.size == 2) {
        lines.add(ConsoleLine(tf("console.switchedDb", [split.args[1]]), "note", 0))
    }
    execution.lines = lines.toArray()
    execution.ok = true
    execution.elapsedMs = nowMillis() - start
    return execution
}

func nowMillis(): Int64 {
    return DateTime.now().toUnixTimeStamp().toNanoseconds() / 1000000
}
