package reddy_engine

import reddy_engine.core.*


/**
 * 会话到数据层的显式适配器。
 *
 * 数据层只读 execute / executeBatch 两个方法，这里用明确的接口把二者隔开：
 * 既保留数据层的纯逻辑单测能力，也让编译期类型关系显式可见。
 */
public interface RedisSessionPort {
    func execute(command: Array<String>): RespValue
    func executeBatch(commands: Array<Array<String>>): Array<RespValue>
}

/** 批量读命令适配器。 */
public class SessionBatchExecutor {
    private let session: RedisSessionPort

    public init(session: RedisSessionPort) {
        this.session = session
    }

    public func executeBatch(commands: Array<Array<String>>): Array<RespValue> {
        return this.session.executeBatch(commands)
    }
}

/** 写命令适配器，语义与 SessionBatchExecutor 相同。 */
public class SessionCommandExecutor {
    private let session: RedisSessionPort

    public init(session: RedisSessionPort) {
        this.session = session
    }

    public func execute(command: Array<String>): RespValue {
        return this.session.execute(command)
    }
}
