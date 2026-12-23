package reddy_logic.uicore

import std.collection.HashMap

/*
 * UI 任务时序：给每个异步请求发一个「请求号 + 作用域」令牌，结果回到主线程时
 * 用 `isCurrent` 判断是否仍是最新一次请求，旧请求晚到直接丢弃，避免覆盖新结果。
 *
 * 纯逻辑，不依赖 ArkUI / 线程 API，便于单测。真正的工作线程与主线程投递在
 * cjapp 的 `ui/tasks.cj` 里。
 */

public class TaskToken {
    public let seq: Int64
    public let scope: String

    public init(seq: Int64, scope: String) {
        this.seq = seq
        this.scope = scope
    }
}

public class TaskSequencer {
    private let latest = HashMap<String, Int64>()
    private var counter: Int64 = 0

    public init() {}

    /** 在提交时（UI 线程）登记一次请求，返回本次令牌。 */
    public func issue(scope: String): TaskToken {
        counter = counter + 1
        latest[scope] = counter
        return TaskToken(counter, scope)
    }

    /** 结果回到主线程时判断是否仍是最新一次请求；同作用域更旧的请求返回 false。 */
    public func isCurrent(token: TaskToken): Bool {
        match (latest.get(token.scope)) {
            case Some(current) => token.seq == current
            case None => false
        }
    }
}
