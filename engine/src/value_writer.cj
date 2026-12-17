package reddy_engine

import reddy_engine.core.RespValue

/** 只暴露写命令需要的执行能力。 */
public interface CommandExecutor {
    func execute(command: Array<String>): RespValue
}

/**
 * 写入执行器。
 *
 * 三条失败路径必须彼此可区分，因为它们对应的用户动作完全不同：
 * - 只读模式：入口本就该禁用，若仍被触发也绝不发命令（`blocked`）；
 * - 该类型不支持此操作：不发命令，提示改用正确的类型视图（`unsupported`）；
 * - 服务端拒绝（`WRONGTYPE` / `OOM` / `NOAUTH`）：把原文带回界面（`message`）。
 *
 * 尤其不能做的事：写失败后把界面改成「看起来已保存」。用户会以为数据已经落库，
 * 下次刷新却发现没变，这时已经无法判断是哪一步丢的。
 */
public class ValueWriter {
    private let readOnly: Bool

    public init(readOnly: Bool) {
        this.readOnly = readOnly
    }

    public func isReadOnly(): Bool {
        return this.readOnly
    }

    public func apply(handler: ValueHandler, op: WriteOp, executor: CommandExecutor): WriteOutcome {
        if (this.readOnly) {
            let blocked = WriteOutcome.fail("只读模式：写操作未发送")
            blocked.blocked = true
            return blocked
        }
        let commands = handler.writePlan(op)
        if (commands.size == 0) {
            let unsupported = WriteOutcome.fail("当前视图不支持该操作：" +
                op.kind + "（类型 " + handler.id() + "）")
            unsupported.unsupported = true
            return unsupported
        }
        for (command in commands) {
            let reply = executor.execute(command)
            if (respIsError(reply)) {
                // 服务端原文优先：`WRONGTYPE Operation against a key holding the wrong kind of value`
                // 比本地编的「保存失败」有用得多，用户据此才能判断是不是打开了错的键
                return WriteOutcome.fail(respErrorText(reply))
            }
        }
        return WriteOutcome.done(effectOf(op))
    }
}

/** 成功后给界面的提示。只描述发生了什么，不描述「已保存」这类需要落库凭据的说法。 */
public func effectOf(op: WriteOp): String {
    if (op.kind == W_SET) {
        return "已写入 " + op.key
    }
    if (op.kind == W_ADD) {
        return "已新增"
    }
    if (op.kind == W_UPDATE) {
        return "已更新"
    }
    if (op.kind == W_REMOVE) {
        return "已删除"
    }
    if (op.kind == W_INCR) {
        return "已按增量更新分值，行需按新分值重排"
    }
    if (op.kind == W_TRIM) {
        return "已裁剪区间"
    }
    if (op.kind == W_TTL) {
        return if (op.ttlSeconds > 0) { "已设置过期时间 " + op.ttlSeconds.toString() + " 秒" } else { "已移除过期时间" }
    }
    return "已执行"
}

/**
 * 读取结果的错误归一：模板里到处写 `if (isError(reply))` 容易漏。
 * 返回空串表示没有错误。
 */
public func replyProblem(reply: RespValue): String {
    return if (respIsError(reply)) { respErrorText(reply) } else { "" }
}

/**
 * 值读写的只读约束：类型不匹配时本地拒绝，不发送命令。
 * 返回空串表示可以继续；非空为拒绝原因。
 */
public func guardWrite(readOnly: Bool, handlerId: String, op: WriteOp): String {
    if (readOnly) {
        return "只读模式：写操作未发送"
    }
    if (handlerId == T_UNKNOWN && op.kind != W_TTL) {
        return "未知类型仅支持修改过期时间"
    }
    return ""
}
