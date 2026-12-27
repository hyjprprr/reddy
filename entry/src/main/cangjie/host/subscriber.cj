package ohos_app_cangjie_entry.host

import std.collection.ArrayList
import std.collection.HashMap
import std.sync.Mutex
import std.time.DateTime
import redis_sdk.client.*
import redis_sdk.client.api.*
import reddy_logic.host_core.*

public class SubEvent {
    public let kind: String
    public let channel: String
    public let message: String

    public init(kind: String, channel: String, message: String) {
        this.kind = kind
        this.channel = channel
        this.message = message
    }
}

class CangjieSubSlot {
    var subscriber: ?RedisSubscriber = None
    var sink: ?SubSink = None
    var host: String = ""
    var port: UInt16 = 0
    var mode: String = "standalone"
    var masterName: String = ""
    var credential: String = ""
    var useTls: Bool = false
    var verifyName: String = ""
    var caPem: String = ""
    let channels = ArrayList<String>()
    let patterns = ArrayList<String>()
    let stateMutex = Mutex()
    private let events = ArrayList<SubEvent>()
    private let mutex = Mutex()

    public func push(kind: String, channel: String, message: String): Unit {
        synchronized(mutex) {
            events.add(SubEvent(kind, channel, message))
        }
        var sinkCopy: ?SubSink = None
        synchronized(stateMutex) {
            sinkCopy = sink
        }
        if (let Some(target) <- sinkCopy) {
            try {
                target.onEvent(kind, channel, message)
            } catch (err: Exception) {
                ()
            }
        }
    }

    func setSink(target: SubSink): Unit {
        synchronized(stateMutex) {
            sink = Some(target)
        }
    }

    public func drain(): Array<SubEvent> {
        synchronized(mutex) {
            let copy = events.toArray()
            events.clear()
            return copy
        }
    }
}

/** 订阅回调外挂在宿主层注入的 SubSink 上；本类只做 SDK 监听器适配。 */
class CangjieSubListener <: SubscriberListener {
    private let slot: CangjieSubSlot

    public init(slot: CangjieSubSlot) {
        this.slot = slot
    }

    public func onMessage(channel: String, message: String): Unit {
        slot.push("message", channel, message)
    }

    public func onPMessage(_: String, channel: String, message: String): Unit {
        slot.push("pmessage", channel, message)
    }

    public func onSubscribe(_: String, _: Int64): Unit {
        ()
    }

    public func onUnsubscribe(_: String, _: Int64): Unit {
        ()
    }

    public func onPSubscribe(_: String, _: Int64): Unit {
        ()
    }

    public func onPUnsubscribe(_: String, _: Int64): Unit {
        ()
    }

    public func onPong(_: String): Unit {
        ()
    }

    public func onExceptionCaught(_: Exception): Unit {
        ()
    }
}

let subRegistryMutex = Mutex()
let cangjieSubscribers = HashMap<String, CangjieSubSlot>()
let subscriberIds = ArrayList<String>()
var subscriberWatchdogStarted = false

func listContains(items: ArrayList<String>, value: String): Bool {
    for (item in items) {
        if (item == value) {
            return true
        }
    }
    return false
}

func buildSlotSubscriber(slot: CangjieSubSlot): RedisSubscriber {
    let subscriber = if (slot.useTls) {
        let config = RedisClientConfig()
        config.host = Some(slot.host)
        config.port = Some(slot.port)
        if (slot.credential.size > 0) {
            config.password = Some(slot.credential.toArray())
        }
        config.tlsEnabled = true
        config.tlsClientConfig = Some(buildTlsConfig(slot.verifyName, slot.caPem))
        RecoverableRedisSubscriberBuilder.builder(config).build()
    } else if (slot.credential.size > 0) {
        RecoverableRedisSubscriberBuilder.buildRecoverableRedisSubscriber(slot.host, slot.port, slot.credential)
    } else {
        RecoverableRedisSubscriberBuilder.buildRecoverableRedisSubscriber(slot.host, slot.port)
    }
    subscriber.setSubscriberListener(CangjieSubListener(slot))
    return subscriber
}

/** 哨兵/集群订阅：复用 SDK 的 master/集群订阅构建器。 */
func buildModeSubscriber(slot: CangjieSubSlot): RedisSubscriber {
    if (slot.mode == "sentinel") {
        let config = SentinelRedisClientConfig(slot.masterName)
        config.addSentinelHostAndPort(slot.host, slot.port)
        if (slot.credential.size > 0) {
            config.password = slot.credential.toArray()
        }
        if (slot.useTls) {
            config.tlsEnabled = true
            config.tlsClientConfig = Some(buildTlsConfig(slot.verifyName, slot.caPem))
        }
        let subscriber = SentinelManager.openManager(config).buildMasterSubscriber()
        subscriber.setSubscriberListener(CangjieSubListener(slot))
        return subscriber
    }
    let config = ClusterRedisClientConfig()
    config.addClusterHostAndPort(slot.host, slot.port)
    if (slot.credential.size > 0) {
        config.password = slot.credential.toArray()
    }
    if (slot.useTls) {
        config.tlsEnabled = true
        config.tlsClientConfig = Some(buildTlsConfig(slot.verifyName, slot.caPem))
    }
    let subscriber = ClusterRedisSubscriberBuilder.builder(config).build()
    subscriber.setSubscriberListener(CangjieSubListener(slot))
    return subscriber
}

func buildSubscriberForSlot(slot: CangjieSubSlot): RedisSubscriber {
    if (slot.mode == "sentinel" || slot.mode == "cluster") {
        return buildModeSubscriber(slot)
    }
    return buildSlotSubscriber(slot)
}

func resubscribeAll(subscriber: RedisSubscriber, slot: CangjieSubSlot): Unit {
    for (channel in slot.channels) {
        subscriber.subscribe([channel])
    }
    for (pattern in slot.patterns) {
        subscriber.psubscribe([pattern])
    }
}

func subscriberClosed(slot: CangjieSubSlot): Bool {
    synchronized(slot.stateMutex) {
        match (slot.subscriber) {
            case Some(subscriber) => return subscriber.isClosed()
            case None => return true
        }
    }
    return true
}

func recoverSlotIfNeeded(_: String, slot: CangjieSubSlot): Unit {
    synchronized(slot.stateMutex) {
        let expected = slot.channels.size + slot.patterns.size
        if (expected == 0) {
            return
        }
        let previous = slot.subscriber
        let subscriber = buildSubscriberForSlot(slot)
        slot.subscriber = Some(subscriber)
        try {
            resubscribeAll(subscriber, slot)
        } catch (err: Exception) {
            ()
        }
        if (let Some(old) <- previous) {
            try {
                old.close()
            } catch (err: Exception) {
                ()
            }
        }
    }
}

func ensureSubscriberWatchdog(): Unit {
    var start = false
    synchronized(subRegistryMutex) {
        if (!subscriberWatchdogStarted) {
            subscriberWatchdogStarted = true
            start = true
        }
    }
    if (!start) {
        return
    }
    spawn {
        var tick = 0
        while (true) {
            sleep(Duration.millisecond * watchdogDelayMs())
            tick = tick + 1
            let periodic = watchdogTickIsPeriodic(tick)
            let ids = synchronized(subRegistryMutex) {
                subscriberIds.toArray()
            }
            for (id in ids) {
                let slot = synchronized(subRegistryMutex) {
                    cangjieSubscribers.get(id)
                }
                match (slot) {
                    case Some(found) => try {
                        if (periodic || subscriberClosed(found)) {
                            recoverSlotIfNeeded(id, found)
                        }
                    } catch (err: Exception) {
                        ()
                    }
                    case None => ()
                }
            }
        }
    }
}

func slotOf(id: String): CangjieSubSlot {
    let slot = synchronized(subRegistryMutex) {
        cangjieSubscribers.get(id)
    }
    return match (slot) {
        case Some(found) => found
        case None => throw RedisException("subscriber ${id} not found")
    }
}

public func closeSubscriber(id: String): Unit {
    let slot = synchronized(subRegistryMutex) {
        let found = cangjieSubscribers.get(id)
        cangjieSubscribers.remove(id)
        var index = 0
        while (index < subscriberIds.size) {
            if (subscriberIds[index] == id) {
                subscriberIds.remove(at: index)
            } else {
                index = index + 1
            }
        }
        found
    }
    match (slot) {
        case Some(found) =>
            var subscriber: ?RedisSubscriber = None
            synchronized(found.stateMutex) {
                subscriber = found.subscriber
                found.subscriber = None
            }
            if (let Some(target) <- subscriber) {
                try {
                    target.unsubscribe()
                } catch (err: Exception) {
                    ()
                }
                try {
                    target.close()
                } catch (err: Exception) {
                    ()
                }
            }
        case None => ()
    }
}

public func createSubscriber(id: String, host: String, port: UInt16, credential: String): Unit {
    closeSubscriber(id)
    let slot = CangjieSubSlot()
    slot.host = host
    slot.port = port
    slot.credential = credential
    slot.useTls = false
    slot.subscriber = Some(buildSlotSubscriber(slot))
    synchronized(subRegistryMutex) {
        cangjieSubscribers[id] = slot
        subscriberIds.add(id)
    }
    ensureSubscriberWatchdog()
}

public func createSubscriberTls(id: String, host: String, port: UInt16, verifyName: String, caPem: String, credential: String): Unit {
    closeSubscriber(id)
    let slot = CangjieSubSlot()
    slot.host = host
    slot.port = port
    slot.credential = credential
    slot.useTls = true
    slot.verifyName = verifyName
    slot.caPem = caPem
    slot.subscriber = Some(buildSlotSubscriber(slot))
    synchronized(subRegistryMutex) {
        cangjieSubscribers[id] = slot
        subscriberIds.add(id)
    }
    ensureSubscriberWatchdog()
}

func registerSubscriberSlot(id: String, slot: CangjieSubSlot): Unit {
    slot.subscriber = Some(buildSubscriberForSlot(slot))
    synchronized(subRegistryMutex) {
        cangjieSubscribers[id] = slot
        subscriberIds.add(id)
    }
    ensureSubscriberWatchdog()
}

public func createSubscriberMode(id: String, mode: String, host: String, port: UInt16, masterName: String, credential: String): Unit {
    closeSubscriber(id)
    let slot = CangjieSubSlot()
    slot.host = host
    slot.port = port
    slot.mode = mode
    slot.masterName = masterName
    slot.credential = credential
    slot.useTls = false
    registerSubscriberSlot(id, slot)
}

public func createSubscriberModeTls(id: String, mode: String, host: String, port: UInt16, masterName: String,
    verifyName: String, caPem: String, credential: String): Unit {
    closeSubscriber(id)
    let slot = CangjieSubSlot()
    slot.host = host
    slot.port = port
    slot.mode = mode
    slot.masterName = masterName
    slot.credential = credential
    slot.useTls = true
    slot.verifyName = verifyName
    slot.caPem = caPem
    registerSubscriberSlot(id, slot)
}

public func subscribeOnSubscriber(id: String, kind: String, name: String): Unit {
    let slot = slotOf(id)
    synchronized(slot.stateMutex) {
        let subscriber = match (slot.subscriber) {
            case Some(found) => found
            case None => throw RedisException("subscriber ${id} not connected")
        }
        if (kind == "pattern") {
            if (!listContains(slot.patterns, name)) {
                slot.patterns.add(name)
            }
            subscriber.psubscribe([name])
        } else {
            if (!listContains(slot.channels, name)) {
                slot.channels.add(name)
            }
            subscriber.subscribe([name])
        }
    }
}

public func unsubscribeOnSubscriber(id: String, kind: String, name: String): Unit {
    let slot = match (synchronized(subRegistryMutex) {
        cangjieSubscribers.get(id)
    }) {
        case Some(found) => found
        case None => return
    }
    synchronized(slot.stateMutex) {
        let items = if (kind == "pattern") {
            slot.patterns
        } else {
            slot.channels
        }
        var index = 0
        while (index < items.size) {
            if (items[index] == name) {
                items.remove(at: index)
            } else {
                index = index + 1
            }
        }
        if (let Some(subscriber) <- slot.subscriber) {
            if (kind == "pattern") {
                subscriber.punsubscribe([name])
            } else {
                subscriber.unsubscribe([name])
            }
        }
    }
}

public func openSubscriber(id: String, host: String, port: UInt16, credential: String, channel: String): Unit {
    createSubscriber(id, host, port, credential)
    subscribeOnSubscriber(id, "exact", channel)
    sleep(Duration.millisecond * 300)
}

/** 前端在订阅建立前后挂好事件出口；slot 不存在则直接忽略（订阅通常先创建）。 */
public func setSubSink(id: String, sink: SubSink): Unit {
    let found = synchronized(subRegistryMutex) {
        cangjieSubscribers.get(id)
    }
    match (found) {
        case Some(slot) => slot.setSink(sink)
        case None => ()
    }
}

public func openPatternSubscriber(id: String, host: String, port: UInt16, credential: String, pattern: String): Unit {
    createSubscriber(id, host, port, credential)
    subscribeOnSubscriber(id, "pattern", pattern)
    sleep(Duration.millisecond * 300)
}

public func awaitSubscriber(id: String, timeoutMs: Int64): ?SubEvent {
    let slot = slotOf(id)
    let deadline = DateTime.now().toUnixTimeStamp().toMilliseconds() + timeoutMs
    while (true) {
        let drained = slot.drain()
        if (drained.size > 0) {
            return Some(drained[0])
        }
        if (DateTime.now().toUnixTimeStamp().toMilliseconds() >= deadline) {
            return None
        }
        sleep(Duration.millisecond * 20)
    }
    return None
}
