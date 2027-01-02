package reddy_engine.test

import reddy_engine.*
import reddy_engine.i18n.tr
import reddy_engine.core.*
import std.collection.ArrayList
import std.unittest.*
import std.unittest.testmacro.*

class RecordingExecutor <: CommandExecutor {
    public let commands = ArrayList<Array<String>>()
    public var failOn: String = ""

    public func execute(command: Array<String>): RespValue {
        this.commands.add(command)
        let text = hCmd(command)
        if (this.failOn.size > 0 && text.contains(this.failOn)) {
            return RespError("WRONGTYPE Operation against a key holding the wrong kind of value")
        }
        return RespSimple("OK")
    }
}

@Test
func testReadOnlyWriterBlocksWithoutSending(): Unit {
    let executor = RecordingExecutor()
    let writer = ValueWriter(true)
    let op = hWrite(W_ADD, "k")
    op.field = "f"
    op.value = "v"
    let outcome = writer.apply(HashValueHandler(), op, executor)
    @Expect(outcome.ok, false)
    @Expect(outcome.blocked, true)
    @Expect(outcome.message.contains("未发送"), true)
    @Expect(executor.commands.size, 0)
    @Expect(writer.isReadOnly(), true)
}

@Test
func testUnsupportedWriteSendsNothing(): Unit {
    let executor = RecordingExecutor()
    let writer = ValueWriter(false)
    let op = hWrite(W_INCR, "k")
    op.field = "f"
    op.value = "1"
    let outcome = writer.apply(HashValueHandler(), op, executor)
    @Expect(outcome.ok, false)
    @Expect(outcome.unsupported, true)
    @Expect(outcome.message.contains("不支持"), true)
    @Expect(executor.commands.size, 0)
}

@Test
func testServerTypeMismatchKeepsOriginalText(): Unit {
    let executor = RecordingExecutor()
    executor.failOn = "HSET"
    let writer = ValueWriter(false)
    let op = hWrite(W_ADD, "k")
    op.field = "f"
    op.value = "v"
    let outcome = writer.apply(HashValueHandler(), op, executor)
    @Expect(outcome.ok, false)
    @Expect(outcome.blocked, false)
    @Expect(outcome.message.contains("WRONGTYPE"), true)
    @Expect(executor.commands.size, 1)
}

@Test
func testSuccessfulWriteReturnsEffect(): Unit {
    let executor = RecordingExecutor()
    let writer = ValueWriter(false)
    let op = hWrite(W_ADD, "k")
    op.field = "f"
    op.value = "v"
    let outcome = writer.apply(HashValueHandler(), op, executor)
    @Expect(outcome.ok, true)
    @Expect(outcome.effect, tr("err.write.effect.add"))
    @Expect(executor.commands.size, 1)
    @Expect(hCmd(executor.commands[0]), "HSET k f v")
    @Expect(replyProblem(RespSimple("OK")), "")
    @Expect(replyProblem(RespError("ERR bad")).contains("ERR bad"), true)
}

@Test
func testWriteGuards(): Unit {
    @Expect(guardWrite(true, T_STRING, hWrite(W_SET, "k")).contains("只读"), true)
    @Expect(guardWrite(false, T_STRING, hWrite(W_SET, "k")), "")
    @Expect(guardWrite(false, T_UNKNOWN, hWrite(W_ADD, "k")), tr("err.write.unknownType"))
    @Expect(guardWrite(false, T_UNKNOWN, hWrite(W_TTL, "k")), "")
    let ttl = hWrite(W_TTL, "k")
    ttl.ttlSeconds = 60
    @Expect(effectOf(ttl).contains("60"), true)
    @Expect(effectOf(hWrite(W_TTL, "k")), "已移除过期时间")
}
