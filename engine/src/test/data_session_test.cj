package reddy_engine.test

import reddy_engine.*
import reddy_engine.i18n.tf
import reddy_engine.core.*
import std.collection.ArrayList
import std.collection.HashMap
import std.unittest.*
import std.unittest.testmacro.*

class FakeSession <: RouterExecutor & HandshakeExecutor & RedisSessionPort {
    public var helloReply: RespValue = RespMap([
        RespMapEntry(RespBulk(utf8Encode("version")), RespBulk(utf8Encode("7.2.0")))
    ])
    public var helloRetryReply: RespValue = RespMap([
        RespMapEntry(RespBulk(utf8Encode("version")), RespBulk(utf8Encode("7.2.0")))
    ])
    public var authReply: RespValue = RespSimple("OK")
    public var pingReply: RespValue = RespSimple("PONG")
    public var selectReply: RespValue = RespSimple("OK")
    public var helloCount: Int64 = 0
    public var authCount: Int64 = 0
    public var pingCount: Int64 = 0
    public var selectCount: Int64 = 0
    public let commands = ArrayList<Array<String>>()

    public func executeBatch(commands: Array<Array<String>>): Array<RespValue> {
        let out = ArrayList<RespValue>()
        for (command in commands) {
            out.add(this.execute(command))
        }
        return out.toArray()
    }

    public func execute(command: Array<String>): RespValue {
        this.commands.add(command)
        if (command.size == 0) {
            return RespError("ERR empty")
        }
        let name = command[0].toAsciiUpper()
        if (name == "HELLO") {
            this.helloCount += 1
            return if (this.helloCount == 1) { this.helloReply } else { this.helloRetryReply }
        }
        if (name == "AUTH") {
            this.authCount += 1
            return this.authReply
        }
        if (name == "PING") {
            this.pingCount += 1
            return this.pingReply
        }
        if (name == "SELECT") {
            this.selectCount += 1
            return this.selectReply
        }
        return RespSimple("OK")
    }
}

func sCmdText(command: Array<String>): String {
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
func testConnectionOptionsAuthAndHello(): Unit {
    let options = ConnectionOptions("127.0.0.1", 6379)
    options.password = "secret"
    @Expect(hJoin(options.authArgs()), "AUTH secret")
    options.username = "app"
    @Expect(hJoin(options.authArgs()), "AUTH app secret")
    @Expect(hJoin(options.helloArgs()), "HELLO 3 AUTH app secret SETNAME reddy")
    @Expect(options.describe(), "redis://app@127.0.0.1:6379/0")
    options.tls = true
    options.db = 3
    @Expect(options.describe(), "rediss://app@127.0.0.1:6379/3")
    @Expect(options.hasPassword(), true)
    @Expect(options.isSentinel(), false)
}

func hJoin(command: Array<String>): String {
    return sCmdText(command)
}

@Test
func testCloneOptionsIsIndependent(): Unit {
    let source = ConnectionOptions("a", 1)
    source.password = "p"
    source.db = 2
    let copy = cloneOptions(source)
    copy.host = "b"
    copy.db = 4
    @Expect(source.host, "a")
    @Expect(source.db, 2)
    @Expect(copy.password, "p")
}

@Test
func testNormalizePemWrapsSingleLine(): Unit {
    var body = ""
    var rep: Int64 = 0
    while (rep < 130) {
        body += "A"
        rep += 1
    }
    let raw = "-----BEGIN CERTIFICATE-----" + body + "-----END CERTIFICATE-----"
    let normalized = normalizePem(raw)
    let lines = normalized.split("\n")
    @Expect(lines.size, 5)
    @Expect(lines[0], "-----BEGIN CERTIFICATE-----")
    @Expect(lines[1].size, 64)
    @Expect(lines[2].size, 64)
    @Expect(lines[3].size, 2)
    @Expect(lines[4], "-----END CERTIFICATE-----")
    @Expect(normalizePem("not a pem"), "not a pem")
    let multi = "-----BEGIN CERTIFICATE-----\nAAA\n-----END CERTIFICATE-----"
    @Expect(normalizePem(multi), multi)
}

@Test
func testHandshakeResp3HappyPath(): Unit {
    let options = ConnectionOptions("h", 6379)
    options.password = "p"
    let session = FakeSession()
    let result = performHandshake(options, session)
    @Expect(result.ok(), true)
    @Expect(result.protocol, RESP3)
    @Expect(result.serverVersion, "7.2.0")
    @Expect(result.authenticated, true)
    @Expect(result.notes.size, 0)
    @Expect(session.authCount, 0)
    @Expect(session.commands.size, 1)
}

@Test
func testHandshakeFallsBackWhenHelloUnknown(): Unit {
    let options = ConnectionOptions("h", 6379)
    let session = FakeSession()
    session.helloReply = RespError("ERR unknown command 'HELLO'")
    session.pingReply = RespSimple("PONG")
    let result = performHandshake(options, session)
    @Expect(result.ok(), true)
    @Expect(result.protocol, RESP2)
    @Expect(result.notes.size, 1)
    @Expect(session.pingCount, 1)
    @Expect(result.describe().contains("RESP2"), true)
}

@Test
func testHandshakeAuthenticatesThenRetriesHello(): Unit {
    let options = ConnectionOptions("h", 6379)
    options.password = "p"
    let session = FakeSession()
    session.helloReply = RespError("NOAUTH HELLO must be called with the client already authenticated")
    let result = performHandshake(options, session)
    @Expect(result.ok(), true)
    @Expect(result.protocol, RESP3)
    @Expect(session.authCount, 1)
    @Expect(session.helloCount, 2)
    @Expect(session.commands[1][0], "AUTH")
}

@Test
func testHandshakeAuthFailures(): Unit {
    let options = ConnectionOptions("h", 6379)
    options.password = "bad"
    let session = FakeSession()
    session.helloReply = RespError("NOAUTH HELLO denied")
    session.authReply = RespError("WRONGPASS invalid username-password pair")
    let result = performHandshake(options, session)
    @Expect(result.ok(), false)
    @Expect(result.errorCode, ERR_AUTH_FAILED)
    @Expect(result.errorMessage, tf("err.auth.failed", ["WRONGPASS invalid username-password pair"]))

    let noPassword = ConnectionOptions("h", 6379)
    noPassword.password = "x"
    let session2 = FakeSession()
    session2.helloReply = RespError("ERR Client sent AUTH, but no password is set")
    let result2 = performHandshake(noPassword, session2)
    @Expect(result2.errorCode, ERR_AUTH_FAILED)
}

@Test
func testHandshakeRequiresPasswordAndProtocolMismatch(): Unit {
    let options = ConnectionOptions("h", 6379)
    let session = FakeSession()
    session.helloReply = RespError("ERR unknown command 'HELLO'")
    session.pingReply = RespError("NOAUTH Authentication required")
    let result = performHandshake(options, session)
    @Expect(result.errorCode, ERR_AUTH_REQUIRED)

    let strict = ConnectionOptions("h", 6379)
    strict.respMode = RESP3
    let session2 = FakeSession()
    session2.helloReply = RespError("NOPROTO unsupported protocol version")
    let result2 = performHandshake(strict, session2)
    @Expect(result2.errorCode, ERR_PROTOCOL)
}

@Test
func testHandshakeSelectFailure(): Unit {
    let options = ConnectionOptions("h", 6379)
    options.password = "p"
    options.db = 5
    let session = FakeSession()
    session.selectReply = RespError("ERR DB index is out of range")
    let result = performHandshake(options, session)
    @Expect(result.errorCode, ERR_SELECT_FAILED)
    @Expect(session.selectCount, 1)
}

@Test
func testRouterTracksSelectOnlyOnSuccess(): Unit {
    let session = FakeSession()
    let router = StandaloneRouter(session, 1)
    @Expect(respKind(router.execute(["SELECT", "3"])), KIND_SIMPLE)
    @Expect(router.currentDb(), 3)
    session.selectReply = RespError("ERR no such db")
    router.execute(["SELECT", "9"])
    @Expect(router.currentDb(), 3)
    router.execute(["SELECT", "-1"])
    @Expect(router.currentDb(), 3)
    @Expect(parseDbIndex("12"), 12)
    @Expect(parseDbIndex("0x10"), -1)
    @Expect(parseDbIndex(""), -1)
    router.setCurrentDb(7)
    @Expect(router.currentDb(), 7)
    @Expect(router.topology(), TOPO_STANDALONE)
}

@Test
func testDbSwitchAliasesAndEntries(): Unit {
    let raw = HashMap<String, String>()
    raw["db2"] = " 会话缓存 "
    raw["db7"] = "订单缓存"
    raw["db01"] = "坏"
    raw["0"] = "坏"
    let aliases = normalizeDbAliases(raw)
    @Expect(aliases.size, 2)
    match (aliases.get(2)) {
        case Some(alias) => @Expect(alias, "会话缓存")
        case None => @Expect("missing", "会话缓存")
    }
    let record = aliasesToRecord(aliases)
    match (record.get("db7")) {
        case Some(alias) => @Expect(alias, "订单缓存")
        case None => @Expect("missing", "订单缓存")
    }

    let counts = HashMap<Int64, Int64>()
    counts[2] = 17
    counts[9] = 3
    let entries = buildDbEntries(aliases, counts, 2, 9)
    @Expect(entries.size, 10)
    @Expect(entries[0].db, 2)
    @Expect(entries[0].active, true)
    @Expect(entries[0].label(), "会话缓存（db2）")
    @Expect(entries[0].keys, 17)
    @Expect(entries[1].keys, -1)
    var db7Alias = ""
    var db3Short = ""
    for (entry in entries) {
        if (entry.db == 7) {
            db7Alias = entry.alias
        }
        if (entry.db == 3) {
            db3Short = entry.shortLabel()
        }
    }
    @Expect(db7Alias, "订单缓存")
    @Expect(db3Short, "db3")
}

@Test
func testDbSwitchKeyspaceLineAndSelect(): Unit {
    match (parseKeyspaceLine("db2:keys=17,expires=0,avg_ttl=0")) {
        case Some(entry) =>
            @Expect(entry.db, 2)
            @Expect(entry.keys, 17)
        case None => @Expect("missing", "db2")
    }
    match (parseKeyspaceLine("used_memory:1048576")) {
        case Some(_) => @Expect("parsed", "null")
        case None => @Expect(true, true)
    }
    @Expect(selectSucceeded("OK", false), true)
    @Expect(selectSucceeded(" ok ", false), true)
    @Expect(selectSucceeded("OK", true), false)
    @Expect(selectSucceeded("NOAUTH", false), false)
}

@Test
func testSessionAdaptersDelegate(): Unit {
    let session = FakeSession()
    let executor = SessionCommandExecutor(session)
    @Expect(respTextOf(executor.execute(["PING"])), "PONG")
    @Expect(session.pingCount, 1)
}
