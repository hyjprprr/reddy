package reddy_engine.test

import reddy_engine.*
import reddy_engine.core.*
import std.collection.ArrayList
import std.unittest.*
import std.unittest.testmacro.*

class FakeSelfCheck <: SelfCheckExecutor {
    public var connected: Bool = true
    public var typeFails: Bool = false

    public func execute(command: Array<String>): RespValue {
        let name = if (command.size > 0) { command[0].toAsciiUpper() } else { "" }
        if (name == "PING") {
            return if (this.connected) { RespSimple("PONG") } else { RespError("connect timeout") }
        }
        if (name == "DBSIZE") {
            return RespInteger(3, "3")
        }
        if (name == "SCAN") {
            return RespArray([RespBulk(utf8Encode("0")), RespArray([RespBulk(utf8Encode("k1"))])])
        }
        if (name == "TYPE") {
            return if (this.typeFails) { RespError("ERR TYPE failed") } else { RespSimple("string") }
        }
        return RespSimple("OK")
    }

    public func executeBatch(commands: Array<Array<String>>): Array<RespValue> {
        let out = ArrayList<RespValue>()
        for (command in commands) {
            let name = if (command.size > 0) { command[0].toAsciiUpper() } else { "" }
            if (name == "STRLEN") {
                out.add(RespInteger(5, "5"))
            } else if (name == "GETRANGE") {
                out.add(RespBulk(utf8Encode("hello")))
            } else {
                out.add(RespSimple("OK"))
            }
        }
        return out.toArray()
    }
}

func findItem(report: DataCheckReport, name: String): ?DataCheckItem {
    for (item in report.items) {
        if (item.name == name) {
            return Some(item)
        }
    }
    return None
}

@Test
func testDataSelfCheckReachableSession(): Unit {
    let report = DataSelfCheck(FakeSelfCheck(), true).run("t:self")
    @Expect(report.items.size, 7)
    @Expect(report.failed(), 0)
    @Expect(report.passed(), 7)
    @Expect(report.summary().contains("7 通过"), true)
    match (findItem(report, "连接 PING")) {
        case Some(item) => @Expect(item.ok, true)
        case None => @Expect("missing", "连接 PING")
    }
    match (findItem(report, "值读取")) {
        case Some(item) => @Expect(item.ok, true)
        case None => @Expect("missing", "值读取")
    }
    match (findItem(report, "只读拦截")) {
        case Some(item) => @Expect(item.ok, true)
        case None => @Expect("missing", "只读拦截")
    }
}

@Test
func testDataSelfCheckUnreachableSessionStillReturns(): Unit {
    let fake = FakeSelfCheck()
    fake.connected = false
    let report = DataSelfCheck(fake, true).run("t:self")
    @Expect(report.items.size, 6)
    @Expect(report.passed(), 2)
    @Expect(report.failed(), 4)
    match (findItem(report, "连接 PING")) {
        case Some(item) =>
            @Expect(item.ok, false)
            @Expect(item.category, "timeout")
        case None => @Expect("missing", "连接 PING")
    }
    match (findItem(report, "值读取")) {
        case Some(item) =>
            @Expect(item.category, "skipped")
        case None => @Expect("missing", "值读取")
    }
    match (findItem(report, "只读拦截")) {
        case Some(item) => @Expect(item.ok, true)
        case None => @Expect("missing", "只读拦截")
    }
}

@Test
func testDataSelfCheckSingleFailureDoesNotStop(): Unit {
    let fake = FakeSelfCheck()
    fake.typeFails = true
    let report = DataSelfCheck(fake, true).run("t:self")
    @Expect(report.items.size, 7)
    match (findItem(report, "类型判定 TYPE")) {
        case Some(item) =>
            @Expect(item.ok, false)
            @Expect(item.category, "server_error")
        case None => @Expect("missing", "类型判定")
    }
    match (findItem(report, "只读拦截")) {
        case Some(item) => @Expect(item.ok, true)
        case None => @Expect("missing", "只读拦截")
    }
    @Expect(classifyCheckFailure("i/o timeout"), "timeout")
    @Expect(classifyCheckFailure("connection refused"), "connect_failed")
    @Expect(classifyCheckFailure("WRONGTYPE bad"), "wrong_type")
}
