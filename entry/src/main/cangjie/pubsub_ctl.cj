package ohos_app_cangjie_entry

import std.collection.ArrayList
import reddy_engine.i18n.tr
import std.sync.Mutex
import ohos_app_cangjie_entry.host.*

/** 订阅事件队列：宿主订阅线程写入，UI 排空后落到消息列表。 */
class SubQueue <: SubSink {
    private let mutex = Mutex()
    private let items = ArrayList<SubEvent>()

    public func onEvent(kind: String, channel: String, message: String): Unit {
        synchronized(mutex) {
            this.items.add(SubEvent(kind, channel, message))
        }
    }

    func drain(): Array<SubEvent> {
        synchronized(mutex) {
            let copy = this.items.toArray()
            this.items.clear()
            return copy
        }
    }
}

/** 订阅连接生命周期；拓扑/TLS 参数与主会话保持一致。 */
class PubSubController {
    private let id: String = "cjapp-sub"
    private let queue = SubQueue()
    private var opened: Bool = false

    func ensure(host: String, port: UInt16, credential: String, mode: String, masterName: String,
        tlsEnabled: Bool, verifyName: String, caPem: String): String {
        try {
            if (tlsEnabled) {
                if (mode == "sentinel" || mode == "cluster") {
                    createSubscriberModeTls(this.id, mode, host, port, masterName, verifyName, caPem, credential)
                } else {
                    createSubscriberTls(this.id, host, port, verifyName, caPem, credential)
                }
            } else {
                if (mode == "sentinel" || mode == "cluster") {
                    createSubscriberMode(this.id, mode, host, port, masterName, credential)
                } else {
                    createSubscriber(this.id, host, port, credential)
                }
            }
            setSubSink(this.id, this.queue)
            this.opened = true
            return ""
        } catch (err: Exception) {
            this.opened = false
            return err.message
        }
    }

    func isOpen(): Bool {
        return this.opened
    }

    func close(): Unit {
        closeSubscriber(this.id)
        this.opened = false
    }

    func subscribe(kind: String, name: String): String {
        if (!this.opened) {
            return tr("pubsub.connNotReady")
        }
        try {
            subscribeOnSubscriber(this.id, kind, name)
            return ""
        } catch (err: Exception) {
            return err.message
        }
    }

    func unsubscribe(kind: String, name: String): Unit {
        try {
            unsubscribeOnSubscriber(this.id, kind, name)
        } catch (err: Exception) {
            ()
        }
    }

    func drain(): Array<SubEvent> {
        return this.queue.drain()
    }
}
