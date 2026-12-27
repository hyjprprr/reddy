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

package redis_sdk.client

/**
 * Shard订阅实现
 */
public class ShardRedisSubscriber <: ShardSubscriber & Resource {
    static let logger: Logger = LoggerFactory.getLogger("redis-sdk")

    private let provider: ClusterConnectionProvider

    private let subscriberHandler: RedisSubscriberHandler

    private var subscribedChannelsSize: Int64 = 0

    private let ssubscribedChannels = HashSet<String>()

    private let ssubscribedChannelsMutex = Mutex()

    private let switchModeMutex = Mutex()

    private var inSubscribedMode: Bool = false

    private var ssubscriberListener: ?ShardSubscriberListener = None

    private var eventLoop: ?ShardSubscriberEventLoop = None

    private var endPoint: ?ClientTcpEndpoint = None

    private var session: ?Session = None

    private var checkSubscribeMessageInterval: Duration = Duration.second * 30

    private let closed = AtomicBool(false)

    public init(provider: ClusterConnectionProvider, subscriberHandler: RedisSubscriberHandler) {
        this.provider = provider
        this.subscriberHandler = subscriberHandler
    }

    public func isClosed(): Bool {
        return closed.load()
    }

    public func close() {
        if (closed.compareAndSwap(false, true)) {
            if (let Some(localSession) <- session) {
                localSession.close()
                this.session = None
            }
        }
    }

    /**
     * 检查客户端是否已经关闭
     */
    protected func checkOpen(): Unit {
        if (closed.load()) {
            throw RedisException("Client is already closed")
        }
    }

    public func setCheckSubscribeMessageInterval(checkSubscribeMessageInterval: Duration) {
        this.checkSubscribeMessageInterval = checkSubscribeMessageInterval
    }

    public func getCheckSubscribeResponseInterval(): Duration {
        return this.checkSubscribeMessageInterval
    }

    public func setShardSubscriberListener(listener: ShardSubscriberListener): Unit {
        this.ssubscriberListener = listener
    }

    public func hasSubscribedChannels(): Bool {
        return subscribedChannelsSize > 0
    }

    public func getSubscribedChannelsSize(): Int64 {
        return subscribedChannelsSize
    }

    public func getSubscribedChannels() {
        let result = ArrayList<String>()
        synchronized(ssubscribedChannelsMutex) {
            result.add(all: ssubscribedChannels)
        }
        return result
    }

    /**
     * 检查是否已经切换到订阅模式
     */
    private func checkSubscribeMode() {
        synchronized(switchModeMutex) {
            if (!inSubscribedMode) {
                throw RedisException("Not in subscribe mode")
            }
        }
    }

    public func switchToSubscribeMode(slot: Int64) {
        checkOpen()

        synchronized(switchModeMutex) {
            if (inSubscribedMode) {
                checkSameInstance(slot)
                return
            }

            if (logger.isDebugEnabled()) {
                logger.debug("ShardRedisSubscriber::switchToSubscribeMode")
            }

            try {
                // 初始化连接
                let localEndPoint = provider.getConnectionFromSlot(slot)
                let newSession = localEndPoint.createSession()
                this.endPoint = localEndPoint
                this.session = newSession

                subscriberHandler.switchToSubscriberMode(newSession)
                let subscriberEventLoop = ShardSubscriberEventLoop(this, subscriberHandler, newSession)
                eventLoop = subscriberEventLoop
                spawn {
                    // 启动监听订阅消息的线程
                    Thread.currentThread.name = "ShardRedisSubscriber-EventLoop"
                    subscriberEventLoop.doEventLoop()
                }
            } catch (ex: Exception) {
                exitSubscribeMode()

                if (let Some(redisEx) <- (ex as RedisException)) {
                    throw redisEx
                }
                let redisEx = RedisException(ex.message, ex)
                throw redisEx
            }

            inSubscribedMode = true
        }
    }

    /**
     * 检查是否订阅的Channel属于同一个实例
     */
    private func checkSameInstance(slot: Int64) {
        let channelEndPoint = provider.getConnectionFromSlot(slot)
        if (let Some(endPoint) <- endPoint) {
            if (endPoint.getRemoteAddress() != channelEndPoint.getRemoteAddress()) {
                throw RedisException("Shard subscriber channels should connect to the same cluster instance")
            }
        } else {
            throw RedisException("Not in subscribe mode")
        }
    }

    public func exitSubscribeMode() {
        synchronized(switchModeMutex) {
            if (!inSubscribedMode) {
                return
            }

            if (logger.isDebugEnabled()) {
                logger.debug("ShardRedisSubscriber::exitSubscribeMode")
            }

            try {
                if (let Some(eventLoop) <- eventLoop) {
                    eventLoop.terminate()
                }

                if (let Some(realConnection) <- this.session) {
                    subscriberHandler.removeCommandsQueue(realConnection.connection)
                }

                // 移除SubscriberEventLoop
                eventLoop = None
            } finally {
                if (let Some(realSession) <- this.session) {
                    // 移除接收订阅的响应队列
                    subscriberHandler.removeResponseQueue(realSession.connection)
                    // 归还连接
                    realSession.close()
                }

                this.session = None
                this.endPoint = None
            }

            inSubscribedMode = false
        }
    }

    /**
     * 只发送命令，不返回响应
     */
    private func sendShardSubscriberCommand(command: RedisCommand): Unit {
        checkOpen()
        if (logger.isDebugEnabled()) {
            logger.debug(
                "ShardRedisSubscriber::sendShardSubscriberCommand, command: ${command.getCommandType().name()}")
        }

        synchronized(switchModeMutex) {
            // 发送订阅命令期间，不能退出订阅模式
            if (!inSubscribedMode) {
                throw RedisException("Not in subscribe mode")
            }

            if (let Some(realSession) <- session) {
                try {
                    realSession.writeAndFlushMessage(command)
                    return
                } catch (ex: TransportException) {
                    if (realSession.connection.isInvalid() || realSession.connection.isClosed()) {
                        // 出错, 退出订阅模式
                        exitSubscribeMode()
                    }
                    throw RedisException(ex.message, ex)
                }
            }

            throw RedisException("Connection is destroyed or not initialized")
        }
    }

    public func ssubscribe(channels: Array<String>): Unit {
        if (channels.size == 0) {
            return
        }

        checkOpen()

        let commandArgs = CommandArgs()
        var commandHashSlot = -1
        for (channel in channels) {
            var hashSlot = ClusterUtils.getSlot(channel)
            if (commandHashSlot != -1) {
                // 确保多个channels位于相同的槽位
                if (commandHashSlot != hashSlot) {
                    throw RedisClusterOperationException("Shard subscriber channels should hash to the same slot")
                }
            } else {
                commandHashSlot = hashSlot
            }

            commandArgs.add(channel)
        }

        switchToSubscribeMode(commandHashSlot)

        let subScribeCommand = RedisCommand(CommandType.SSUBSCRIBE, commandArgs, supportResponse: false)
        sendShardSubscriberCommand(subScribeCommand)

        synchronized(ssubscribedChannelsMutex) {
            for (channel in channels) {
                if (!ssubscribedChannels.contains(channel)) {
                    ssubscribedChannels.add(channel)
                }
            }
        }
    }

    public func sunsubscribe(): Unit {
        checkSubscribeMode()

        let unsubScribeCommand = RedisCommand(CommandType.SUNSUBSCRIBE, supportResponse: false)
        sendShardSubscriberCommand(unsubScribeCommand)

        synchronized(ssubscribedChannelsMutex) {
            ssubscribedChannels.clear()
        }
    }

    public func sunsubscribe(channels: Array<String>): Unit {
        if (channels.size == 0) {
            return
        }

        checkSubscribeMode()

        let commandArgs = CommandArgs()
        var commandHashSlot = -1
        for (channel in channels) {
            var hashSlot = ClusterUtils.getSlot(channel)
            if (commandHashSlot != -1) {
                // 确保多个channels位于相同的槽位
                if (commandHashSlot != hashSlot) {
                    throw RedisClusterOperationException("Shard subscriber channels should hash to the same slot")
                }
            } else {
                commandHashSlot = hashSlot
            }

            commandArgs.add(channel)
        }

        checkSameInstance(commandHashSlot)

        let unsubScribeCommand = RedisCommand(CommandType.SUNSUBSCRIBE, commandArgs, supportResponse: false)
        sendShardSubscriberCommand(unsubScribeCommand)

        synchronized(ssubscribedChannelsMutex) {
            ssubscribedChannels.remove(all: channels)
        }
    }

    public func ping(): Unit {
        checkOpen()

        let command = RedisCommand(CommandType.PING, supportResponse: false)
        sendShardSubscriberCommand(command)
    }

    public func ping(argument: String): Unit {
        checkOpen()

        let commandArgs = CommandArgs().add(argument)
        let command = RedisCommand(CommandType.PING, commandArgs, supportResponse: false)
        sendShardSubscriberCommand(command)
    }

    public func onSMessage(channel: String, message: String): Unit {
        if (let Some(listener) <- ssubscriberListener) {
            listener.onSMessage(channel, message)
        }
    }

    public func onSSubscribe(channel: String, subscribedChannels: Int64): Unit {
        if (let Some(listener) <- ssubscriberListener) {
            listener.onSSubscribe(channel, subscribedChannels)
        }
    }

    public func onSUnsubscribe(channel: String, subscribedChannels: Int64): Unit {
        if (let Some(listener) <- ssubscriberListener) {
            listener.onSUnsubscribe(channel, subscribedChannels)
        }
    }

    public func onPong(message: String): Unit {
        if (let Some(listener) <- ssubscriberListener) {
            listener.onPong(message)
        }
    }

    public func onExceptionCaught(ex: Exception): Unit {
        if (let Some(listener) <- ssubscriberListener) {
            listener.onExceptionCaught(ex)
        }
    }

    protected func processSubscribeMessage(redisMessage: RedisMessage) {
        if (let Some(arraysMessage) <- (redisMessage as ArraysRedisMessage)) {
            if (let Some(children) <- arraysMessage.getValue()) {
                processChildren(children)
                return
            }

            throw RedisException("Incompatible type, nil arrays is not the expect type")
        } else if (let Some(pushesMessage) <- (redisMessage as PushesRedisMessage)) {
            processChildren(pushesMessage.getValue())
        } else if (let Some(stringMessage) <- (redisMessage as StringRedisMessage)) {
            this.onPong(stringMessage.getValue())
        } else if (let Some(stringMessage) <- (redisMessage as BulkStringRedisMessage)) {
            if (let Some(message) <- stringMessage.getStringValue()) {
                this.onPong(message)
            } else {
                this.onPong("")
            }
        } else {
            throw RedisException("Incompatible type, ${redisMessage.getType()} is not the expect type")
        }
    }

    protected func processChildren(children: ArrayList<RedisMessage>) {
        if (children.size < 2) {
            throw RedisException(
                "Incompatible type, wrong size of ArraysRedisMessage, expected greater than 2 but ${children.size}")
        }

        let messageType = ResponseBuilderFactory.stringBuilder.build(children[0])
        match (messageType) {
            case "ssubscribe" =>
                if (children.size != 3) {
                    throw RedisException(
                        "Incompatible type, wrong size of ArraysRedisMessage, expected 3 but ${children.size}")
                }
                let channel = ResponseBuilderFactory.stringBuilder.build(children[1])
                let decodeSubscribedChannels = ResponseBuilderFactory.integerBuilder.build(children[2])
                this.subscribedChannelsSize = decodeSubscribedChannels
                this.onSSubscribe(channel, decodeSubscribedChannels)
            case "sunsubscribe" =>
                if (children.size != 3) {
                    throw RedisException(
                        "Incompatible type, wrong size of ArraysRedisMessage, expected 3 but ${children.size}")
                }
                let channel = ResponseBuilderFactory.nillableStringBuilder.build(children[1])
                let decodeSubscribedChannels = ResponseBuilderFactory.integerBuilder.build(children[2])
                this.subscribedChannelsSize = decodeSubscribedChannels
                if (let Some(channel) <- channel) {
                    this.onSUnsubscribe(channel, decodeSubscribedChannels)
                } else {
                    this.onSUnsubscribe("(nil)", decodeSubscribedChannels)
                }
            case "smessage" =>
                if (children.size != 3) {
                    throw RedisException(
                        "Incompatible type, wrong size of ArraysRedisMessage, expected 3 but ${children.size}")
                }
                let channel = ResponseBuilderFactory.stringBuilder.build(children[1])
                let decodeMessage = ResponseBuilderFactory.stringBuilder.build(children[2])
                this.onSMessage(channel, decodeMessage)
            case "pong" =>
                if (children.size != 2) {
                    throw RedisException(
                        "Incompatible type, wrong size of ArraysRedisMessage, expected 2 but ${children.size}")
                }
                let pingResponse = ResponseBuilderFactory.stringBuilder.build(children[1])
                this.onPong(pingResponse)
            case _ => throw RedisException("Unsupported message type: ${messageType}")
        }
    }
}

/**
 * 监听订阅消息的线程
 *
 */
class ShardSubscriberEventLoop {
    private var running: AtomicBool = AtomicBool(true)

    private let subscriberHandler: RedisSubscriberHandler

    private let shardSubscriber: ShardRedisSubscriber

    private let session: Session

    protected init(shardSubscriber: ShardRedisSubscriber, pubsubHandler: RedisSubscriberHandler, session: Session) {
        this.shardSubscriber = shardSubscriber
        this.subscriberHandler = pubsubHandler
        this.session = session
    }

    public func doEventLoop() {
        try {
            while (running.load()) {
                let interval = shardSubscriber.getCheckSubscribeResponseInterval()
                let subscribeResponse = subscriberHandler.popSubscribeResponse(session, interval)
                if (let Some(subscribeResponse) <- subscribeResponse) {
                    if (let Some(exception) <- subscribeResponse.exception) {
                        break
                    }

                    if (let Some(redisMessage) <- subscribeResponse.redisMessage) {
                        shardSubscriber.processSubscribeMessage(redisMessage)
                    }

                    if (shardSubscriber.getSubscribedChannelsSize() <= 0) {
                        if (RedisSubscriber.logger.isDebugEnabled()) {
                            RedisSubscriber.logger.debug("No subscribed channels , exit subscribed mode")
                        }
                        break
                    }
                }
            }
        } catch (ex: Exception) {
            // 打印日志
            RedisSubscriber.logger.error("Failure to obtain subscribe response", ex)
            shardSubscriber.onExceptionCaught(ex)
        }

        // 退出订阅模式
        shardSubscriber.exitSubscribeMode()
    }

    public func terminate() {
        running.compareAndSwap(true, false)
    }
}
