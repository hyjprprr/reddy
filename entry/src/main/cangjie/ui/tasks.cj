package ohos_app_cangjie_entry.ui

import std.collection.ArrayList
import std.sync.Mutex
import reddy_logic.uicore.*

/**
 * 后台任务结果：携带提交时的请求令牌，回到 UI 线程后据此判断是否过期。
 */
public class UiTaskResult {
    let token: TaskToken
    let value: String

    init(token: TaskToken, value: String) {
        this.token = token
        this.value = value
    }
}

/**
 * 后台执行 + 主线程排空。
 *
 * submit(): 在 UI 线程登记请求号（scope + seq）后 spawn 到后台执行；结果写入队列。
 * drain():   在 UI 线程调用（由组件的 vsync/poll 驱动），按请求号丢弃过期结果再回调。
 *
 * 这样网络/SCAN/取值等信息不阻塞 UI，且「旧请求晚到」不会覆盖新结果。
 */
public class UiTaskRunner {
    private let sequencer = TaskSequencer()
    private let queueMutex = Mutex()
    private let pending = ArrayList<UiTaskResult>()
    private var inFlight: Int64 = 0

    public func submit(scope: String, work: () -> String): Unit {
        let token = this.sequencer.issue(scope)
        let queue = this.pending
        let lock = this.queueMutex
        synchronized(lock) {
            this.inFlight = this.inFlight + 1
        }
        spawn {
            var value = ""
            try {
                value = work()
            } catch (err: Exception) {
                value = "ERR ${err.message}"
            }
            synchronized(lock) {
                queue.add(UiTaskResult(token, value))
                this.inFlight = this.inFlight - 1
            }
        }
    }

    /** 排空结果队列；仅对仍是最新一次请求的结果调用 apply（UI 线程）。 */
    public func drain(apply: (TaskToken, String) -> Unit): Unit {
        let batch = ArrayList<UiTaskResult>()
        let queue = this.pending
        let lock = this.queueMutex
        synchronized(lock) {
            for (item in queue) {
                batch.add(item)
            }
            queue.clear()
        }
        for (item in batch) {
            if (this.sequencer.isCurrent(item.token)) {
                apply(item.token, item.value)
            }
        }
    }

    /** 是否仍有在途任务或未排空结果（供前端决定何时停掉 vsync 滴答）。 */
    public func isBusy(): Bool {
        let queue = this.pending
        let lock = this.queueMutex
        synchronized(lock) {
            return this.inFlight > 0 || queue.size > 0
        }
    }
}
