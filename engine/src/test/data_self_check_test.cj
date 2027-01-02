package reddy_engine.test

import reddy_engine.*
import reddy_engine.i18n.tr
import reddy_engine.i18n.tf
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

/** 首页合法返回 0 个键（cursor 未归零）时，应继续翻页取样本，而不是判成空库。 */
class EmptyFirstPageScan <: SelfCheckExecutor {
    public var scanCalls: Int64 = 0

    public func execute(command: Array<String>): RespValue {
        let name = if (command.size > 0) { command[0].toAsciiUpper() } else { "" }
        if (name == "PING") {
            return RespSimple("PONG")
        }
        if (name == "DBSIZE") {
            return RespInteger(100000, "100000")
        }
        if (name == "SCAN") {
            this.scanCalls += 1
            if (this.scanCalls == 1) {
                return RespArray([RespBulk(utf8Encode("977")), RespArray(Array<RespValue>())])
            }
            return RespArray([RespBulk(utf8Encode("0")), RespArray([RespBulk(utf8Encode("big:key"))])])
        }
        if (name == "TYPE") {
            return RespSimple("string")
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

@Test
func testDataSelfCheckScansPastEmptyFirstPage(): Unit {    let fake = EmptyFirstPageScan()
    let report = DataSelfCheck(fake, true).run("t:self")
    @Expect(fake.scanCalls, 2)
    match (findItem(report, tr("check.data.item.scan"))) {
        case Some(item) =>
            @Expect(item.ok, true)
            @Expect(item.detail.contains("big:key"), true)
        case None => @Expect("missing", tr("check.data.item.scan"))
    }
    match (findItem(report, tr("check.data.item.type"))) {
        case Some(item) => @Expect(item.ok, true)
        case None => @Expect("missing", "类型判定")
    }
    @Expect(report.skipped(), 0)
    @Expect(report.failed(), 0)
}

@Test
func testDataSelfCheckReachableSession(): Unit {
    let report = DataSelfCheck(FakeSelfCheck(), true).run("t:self")
    @Expect(report.items.size, 7)
    @Expect(report.failed(), 0)
    @Expect(report.passed(), 7)
    @Expect(report.summary() == tf("check.data.summary", ["7", "0"]), true)
    match (findItem(report, tr("check.data.item.ping"))) {
        case Some(item) => @Expect(item.ok, true)
        case None => @Expect("missing", tr("check.data.item.ping"))
    }
    match (findItem(report, tr("check.data.item.readShort"))) {
        case Some(item) => @Expect(item.ok, true)
        case None => @Expect("missing", tr("check.data.item.readShort"))
    }
    match (findItem(report, tr("check.data.item.readonlyShort"))) {
        case Some(item) => @Expect(item.ok, true)
        case None => @Expect("missing", tr("check.data.item.readonlyShort"))
    }
}

@Test
func testDataSelfCheckUnreachableSessionStillReturns(): Unit {
    let fake = FakeSelfCheck()
    fake.connected = false
    let report = DataSelfCheck(fake, true).run("t:self")
    @Expect(report.items.size, 6)
    @Expect(report.passed(), 2)
    @Expect(report.failed(), 1)
    @Expect(report.skipped(), 3)
    @Expect(report.summary().contains(tf("check.data.summary.skipped", ["3"])), true)
    match (findItem(report, tr("check.data.item.ping"))) {
        case Some(item) =>
            @Expect(item.ok, false)
            @Expect(item.category, "timeout")
        case None => @Expect("missing", tr("check.data.item.ping"))
    }
    match (findItem(report, tr("check.data.item.readShort"))) {
        case Some(item) =>
            @Expect(item.category, "skipped")
        case None => @Expect("missing", tr("check.data.item.readShort"))
    }
    match (findItem(report, tr("check.data.item.readonlyShort"))) {
        case Some(item) => @Expect(item.ok, true)
        case None => @Expect("missing", tr("check.data.item.readonlyShort"))
    }
}

@Test
func testDataSelfCheckSingleFailureDoesNotStop(): Unit {
    let fake = FakeSelfCheck()
    fake.typeFails = true
    let report = DataSelfCheck(fake, true).run("t:self")
    @Expect(report.items.size, 7)
    match (findItem(report, tr("check.data.item.type"))) {
        case Some(item) =>
            @Expect(item.ok, false)
            @Expect(item.category, "server_error")
        case None => @Expect("missing", "类型判定")
    }
    match (findItem(report, tr("check.data.item.readonlyShort"))) {
        case Some(item) => @Expect(item.ok, true)
        case None => @Expect("missing", tr("check.data.item.readonlyShort"))
    }
    @Expect(classifyCheckFailure("i/o timeout"), "timeout")
    @Expect(classifyCheckFailure("connection refused"), "connect_failed")
    @Expect(classifyCheckFailure("WRONGTYPE bad"), "wrong_type")
}

/** 大值只加载前一段属于正常分页读，不能判成读取失败。 */
class TruncatingValueSelfCheck <: SelfCheckExecutor {
    public func execute(command: Array<String>): RespValue {
        let name = if (command.size > 0) { command[0].toAsciiUpper() } else { "" }
        if (name == "PING") {
            return RespSimple("PONG")
        }
        if (name == "DBSIZE") {
            return RespInteger(1, "1")
        }
        if (name == "SCAN") {
            return RespArray([RespBulk(utf8Encode("0")), RespArray([RespBulk(utf8Encode("big:blob"))])])
        }
        if (name == "TYPE") {
            return RespSimple("string")
        }
        return RespSimple("OK")
    }

    public func executeBatch(commands: Array<Array<String>>): Array<RespValue> {
        let out = ArrayList<RespValue>()
        var filler = ""
        var i: Int64 = 0
        while (i < 200) {
            filler = filler + "a"
            i += 1
        }
        for (command in commands) {
            let name = if (command.size > 0) { command[0].toAsciiUpper() } else { "" }
            if (name == "STRLEN") {
                out.add(RespInteger(200, "200"))
            } else if (name == "GETRANGE") {
                out.add(RespBulk(utf8Encode(filler)))
            } else {
                out.add(RespSimple("OK"))
            }
        }
        return out.toArray()
    }
}

@Test
func testDataSelfCheckTruncatedValueIsNotFailure(): Unit {
    let report = DataSelfCheck(TruncatingValueSelfCheck(), true).run("t:self")
    @Expect(report.failed(), 0)
    match (findItem(report, tr("check.data.item.readShort"))) {
        case Some(item) =>
            @Expect(item.ok, true)
            @Expect(item.detail.contains(tr("fmt.truncated")), true)
        case None => @Expect("missing", tr("check.data.item.readShort"))
    }
}
