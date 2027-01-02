package reddy_engine.test

import reddy_engine.*
import reddy_engine.core.*
import reddy_engine.i18n.{tr, tf}
import std.collection.ArrayList
import std.unittest.*
import std.unittest.testmacro.*

class ConsoleFakeExecutor <: CommandExecutor {
    public var reply: RespValue = RespSimple("OK")
    public let sent = ArrayList<String>()

    public func execute(command: Array<String>): RespValue {
        this.sent.add(joinCommandText(command))
        return this.reply
    }
}

func joinCommandText(command: Array<String>): String {
    var out = ""
    var i: Int64 = 0
    while (i < command.size) {
        if (i > 0) {
            out += " "
        }
        out += command[i]
        i += 1
    }
    return out
}

@Test
func testConsoleRunSuccessEchoesCommandAndReply(): Unit {
    let executor = ConsoleFakeExecutor()
    let result = consoleRun("SET k v", { args: Array<String> => executor.execute(args) }, false)
    @Expect(result.ok, true)
    @Expect(result.errorCode, "")
    @Expect(executor.sent[0], "SET k v")
    @Expect(result.lines[0].kind, "cmd")
    @Expect(result.lines[0].text, "SET k v")
    @Expect(result.lines[1].text, "OK")
    @Expect(result.elapsedMs >= 0, true)
}

@Test
func testConsoleRunSelectAddsSwitchNote(): Unit {
    let executor = ConsoleFakeExecutor()
    executor.reply = RespSimple("OK")
    let result = consoleRun("SELECT 3", { args: Array<String> => executor.execute(args) }, false)
    @Expect(result.ok, true)
    @Expect(result.lines[result.lines.size - 1].kind, "note")
    @Expect(result.lines[result.lines.size - 1].text, tf("console.switchedDb", ["3"]))
}

@Test
func testConsoleRunPageCommandExpandsLines(): Unit {
    let executor = ConsoleFakeExecutor()
    executor.reply = RespBulk(utf8Encode("used_memory:1024\nrole:master"))
    let result = consoleRun("INFO", { args: Array<String> => executor.execute(args) }, false)
    @Expect(result.ok, true)
    @Expect(result.lines[0].kind, "cmd")
    var valueLines: Int64 = 0
    for (line in result.lines) {
        if (line.kind == "value") {
            valueLines += 1
        }
    }
    @Expect(valueLines, 2)
}

@Test
func testConsoleRunServerErrorKeepsOriginalText(): Unit {
    let executor = ConsoleFakeExecutor()
    executor.reply = RespError("WRONGTYPE Operation against a key holding the wrong kind of value")
    let result = consoleRun("GET h", { args: Array<String> => executor.execute(args) }, false)
    @Expect(result.ok, false)
    @Expect(result.errorCode, "wrong_type")
    @Expect(result.errorMessage.contains("WRONGTYPE"), true)
    @Expect(result.lines[0].kind, "err")
}

@Test
func testConsoleRunRejectsReadOnlyWithoutSending(): Unit {
    let executor = ConsoleFakeExecutor()
    let result = consoleRun("SET k v", { args: Array<String> => executor.execute(args) }, true)
    @Expect(result.ok, false)
    @Expect(result.errorCode, "read_only")
    @Expect(result.lines[0].text.contains("只读"), true)
    @Expect(executor.sent.size, 0)
}

@Test
func testConsoleRunRejectsUnclosedQuote(): Unit {
    let executor = ConsoleFakeExecutor()
    let result = consoleRun("SET k \"oops", { args: Array<String> => executor.execute(args) }, false)
    @Expect(result.ok, false)
    @Expect(result.errorCode, "invalid_argument")
    @Expect(executor.sent.size, 0)
    let empty = consoleRun("   ", { args: Array<String> => executor.execute(args) }, false)
    @Expect(empty.ok, false)
    @Expect(empty.lines[0].kind, "note")
}
