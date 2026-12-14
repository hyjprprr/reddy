/**
 * Copyright 2024 Beijing Baolande Software Corporation
 *
 * Licensed under the Apache License, Version 2.0 (the "License");
 * you may not use this file except in compliance with the License.
 * You may obtain a copy of the License at
 *
 *    http://www.apache.org/licenses/LICENSE-2.0
 *
 * Unless required by applicable law or agreed to in writing, software
 * distributed under the License is distributed on an "AS IS" BASIS,
 * WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
 * See the License for the specific language governing permissions and
 * limitations under the License.
 *
 * Runtime Library Exception to the Apache 2.0 License:
 *
 * As an exception, if you use this Software to compile your source code and
 * portions of this Software are embedded into the binary product as a result,
 * you may redistribute such product without providing attribution as would
 * otherwise be required by Sections 4(a), 4(b) and 4(d) of the License.
 */

package redis_sdk.client.api

public interface Subscriber {
    func setSubscriberListener(listener: SubscriberListener): Unit

    func hasSubscribedChannels(): Bool

    func getSubscribedChannelsSize(): Int64

    func subscribe(channels: Array<String>): Unit

    func blockSubscribe(channels: Array<String>): Unit

    func psubscribe(patterns: Array<String>): Unit

    func blockPsubscribe(patterns: Array<String>): Unit

    func unsubscribe(): Unit

    func unsubscribe(channels: Array<String>): Unit

    func punsubscribe(): Unit

    func punsubscribe(patterns: Array<String>): Unit

    func ping(): Unit

    func ping(argument: String): Unit

    /**
     * 是否支持恢复
     */
    func supportRecover(): Bool

    /**
     * 恢复订阅
     */
    func recover(): Unit
}

/**
 * 处理订阅消息的Listener
 */
public interface SubscriberListener {
    func onMessage(channel: String, message: String): Unit

    func onPMessage(pattern: String, channel: String, message: String): Unit

    func onSubscribe(channel: String, subscribedChannels: Int64): Unit

    func onUnsubscribe(channel: String, subscribedChannels: Int64): Unit

    func onPSubscribe(pattern: String, subscribedChannels: Int64): Unit

    func onPUnsubscribe(pattern: String, subscribedChannels: Int64): Unit

    func onPong(message: String): Unit

    func onExceptionCaught(ex: Exception): Unit
}

/**
 * 包含Subscriber的SubscriberListener
 */
public abstract class SubscriberAwareListener <: SubscriberListener {
    private let subscriber: Subscriber

    public init(subscriber: Subscriber) {
        this.subscriber = subscriber
    }

    public func getSubscriber() {
        return this.subscriber
    }

    public func subscribe(channels: Array<String>): Unit {
        subscriber.subscribe(channels)
    }

    public func psubscribe(patterns: Array<String>): Unit {
        subscriber.psubscribe(patterns)
    }

    public func unsubscribe(): Unit {
        subscriber.unsubscribe()
    }

    public func unsubscribe(channels: Array<String>): Unit {
        subscriber.unsubscribe(channels)
    }

    public func punsubscribe(): Unit {
        subscriber.punsubscribe()
    }

    public func punsubscribe(patterns: Array<String>): Unit {
        subscriber.punsubscribe(patterns)
    }
}
