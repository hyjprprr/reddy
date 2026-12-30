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

public open class RedisSubscriber <: Subscriber & Resource {
    static let logger: Logger = LoggerFactory.getLogger("redis-sdk")

    private let commandExecutor: CommandExecutor

    private let subscriberHandler: RedisSubscriberHandler

    private var subscribedChannelsSize: Int64 = 0

    private var inSubscribedMode: Bool = false

    private var subscriberListener: ?SubscriberListener = None

    private var eventLoop: ?SubscriberEventLoop = None

    private var session: ?Session = None

    private var checkSubscribeMessageInterval: Duration = Duration.second * 30

    private let switchModeMutex = Mutex()

    private let blockSubscribeMutex = Mutex()

    private let blockSubscribeMonitor = synchronized(blockSubscribeMutex) {
        blockSubscribeMutex.condition()
    }

    private let subscribedChannels = HashSet<String>()

    private let psubscribedChannels = HashSet<String>()

    private let subscribedChannelsMutex = Mutex()

    private let closed = AtomicBool(false)

    public init(commandExecutor: CommandExecutor, subscriberHandler: RedisSubscriberHandler) {
        this.commandExecutor = commandExecutor
        this.subscriberHandler = subscriberHandler
    }

    public func isClosed(): Bool {
        return closed.load()
    }

    public func close() {
        if (closed.compareAndSwap(false, true)) {
            exitSubscribeMode()
            commandExecutor.close()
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

    public func getSubscribedChannels() {
        let result = ArrayList<String>()
        synchronized(subscribedChannelsMutex) {
            result.add(all: subscribedChannels)
        }
        return result
    }

    public func getPsubscribedChannels() {
        let result = ArrayList<String>()
        synchronized(subscribedChannelsMutex) {
            result.add(all: psubscribedChannels)
        }
        return result
    }

    /**
     * 只发送命令，不返回响应
     */
    private func sendSubscriberCommand(command: RedisCommand): Unit {
        checkOpen()
        if (logger.isDebugEnabled()) {
            logger.debug("RedisSubscriber::sendSubscriberCommand, command: ${command.getCommandType().name()}")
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

    public open func executeCommand(command: RedisCommand): RedisMessage {
        checkOpen()
        if (logger.isDebugEnabled()) {
            logger.debug("RedisSubscriber::executeCommand, command: ${command.getCommandType().name()}")
        }

        // 执行普通命令期间，不能切换到订阅模式
        synchronized(switchModeMutex) {
            if (inSubscribedMode) {
                throw RedisException("Already in subscribe mode, could not execute redis command")
            }

            return commandExecutor.executeCommand(command)
        }
    }

    public func executeCommand<T>(command: RedisCommand, responseBuilder: ResponseBuilder<T>): T {
        let response = executeCommand(command)
        return responseBuilder.build(response)
    }

    public func executeCommand<T>(command: RedisCommand, responseBuilder: ResponseBuilder<?T>): ?T {
        let response = executeCommand(command)
        return responseBuilder.build(response)
    }

    public func executeCommand<T>(command: ParameterizedRedisCommand<T>): T {
        return executeCommand(command, command.getBuilder())
    }

    public func executeCommand<T>(command: ParameterizedRedisCommand<?T>): ?T {
        return executeCommand(command, command.getBuilder())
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

    /**
     * 切换到订阅模式
     */
    protected func switchToSubscribeMode() {
        checkOpen()
        if (!inSubscribedMode) {
            synchronized(switchModeMutex) {
                if (inSubscribedMode) {
                    return
                }

                if (logger.isDebugEnabled()) {
                    logger.debug("RedisSubscriber::switchToSubscribeMode")
                }

                try {
                    // 初始化连接
                    let newSession = commandExecutor.getEndpoint().createSession()
                    this.session = newSession

                    subscriberHandler.switchToSubscriberMode(newSession)

                    let subscriberEventLoop = SubscriberEventLoop(this, subscriberHandler, newSession)
                    eventLoop = subscriberEventLoop
                    spawn {
                        // 启动监听订阅消息的线程
                        Thread.currentThread.name = "RedisSubscriber-EventLoop"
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
    }

    public func setSubscriberListener(subscriberListener: SubscriberListener): Unit {
        this.subscriberListener = subscriberListener
    }

    /**
     * 订阅命令全部发送完成后，把内联 TLS 连接切换为后台阻塞读推送模式。
     * 非内联连接此调用为空操作。
     */
    public func startInlinePushRead(): Unit {
        synchronized(switchModeMutex) {
            if (!inSubscribedMode) {
                return
            }
            if (let Some(realSession) <- session) {
                realSession.connection.startInlineBackgroundRead()
            }
        }
    }

    public open func hasSubscribedChannels(): Bool {
        return subscribedChannelsSize > 0
    }

    public func getSubscribedChannelsSize(): Int64 {
        return subscribedChannelsSize
    }

    /**
     * 退出订阅模式
     */
    protected func exitSubscribeMode() {
        synchronized(switchModeMutex) {
            if (!inSubscribedMode) {
                return
            }

            if (logger.isDebugEnabled()) {
                logger.debug("RedisSubscriber::exitSubscribeMode")
            }

            try {
                if (let Some(eventLoop) <- eventLoop) {
                    eventLoop.terminate()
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
            }

            inSubscribedMode = false
        }
    }

    public open func supportRecover(): Bool {
        return false
    }

    public open func recover(): Unit {
        throw RedisException("Recover operation is not supported")
    }

    /*
       非阻塞订阅,开启线程监听消息
     */
    public open func subscribe(channels: Array<String>): Unit {
        if (channels.size == 0) {
            return
        }

        // 切换到订阅模式
        switchToSubscribeMode()

        let commandArgs = CommandArgs()
        for (channel in channels) {
            commandArgs.add(channel)
        }
        let subScribeCommand = RedisCommand(CommandType.SUBSCRIBE, commandArgs, supportResponse: false)
        sendSubscriberCommand(subScribeCommand)

        synchronized(subscribedChannelsMutex) {
            for (channel in channels) {
                if (!subscribedChannels.contains(channel)) {
                    subscribedChannels.add(channel)
                }
            }
        }
    }

    /*
       阻塞订阅
     */
    public open func blockSubscribe(channels: Array<String>): Unit {
        if (channels.size == 0) {
            return
        }

        // 切换到订阅模式
        this.subscribe(channels)

        var keepSubscribe = true
        while (keepSubscribe) {
            synchronized(blockSubscribeMutex) {
                try {
                    blockSubscribeMonitor.wait()
                    if (supportRecover()) {
                        // 支持恢复的，订阅的频道数为0时退出
                        if (subscribedChannelsSize == 0) {
                            keepSubscribe = false
                        }
                    } else {
                        keepSubscribe = false
                    }
                } catch (ex: Exception) {
                    logger.error("Exception occured during block subscribe", ex)
                    throw RedisException("Exception occured during block subscribe", ex)
                }
            }
        }
    }

    public open func exitBlockSubscribe() {
        synchronized(blockSubscribeMutex) {
            try {
                blockSubscribeMonitor.notifyAll()
            } catch (ex: IllegalSynchronizationStateException) {
                logger.error("Failure to exit block subscribe", ex)
                throw RedisException("Failure to exit block subscribe", ex)
            }
        }
    }

    public open func psubscribe(patterns: Array<String>): Unit {
        if (patterns.size == 0) {
            return
        }

        // 切换到订阅模式
        switchToSubscribeMode()

        let commandArgs = CommandArgs()
        for (pattern in patterns) {
            commandArgs.add(pattern)
        }
        let psubScribeCommand = RedisCommand(CommandType.PSUBSCRIBE, commandArgs, supportResponse: false)
        sendSubscriberCommand(psubScribeCommand)

        synchronized(subscribedChannelsMutex) {
            for (pattern in patterns) {
                if (!psubscribedChannels.contains(pattern)) {
                    psubscribedChannels.add(pattern)
                }
            }
        }
    }

    public open func blockPsubscribe(patterns: Array<String>): Unit {
        if (patterns.size == 0) {
            return
        }

        psubscribe(patterns)

        var keepSubscribe = true
        while (keepSubscribe) {
            synchronized(blockSubscribeMutex) {
                try {
                    blockSubscribeMonitor.wait()
                    if (supportRecover()) {
                        // 支持恢复的，订阅的频道数为0时退出
                        if (subscribedChannelsSize == 0) {
                            keepSubscribe = false
                        }
                    } else {
                        keepSubscribe = false
                    }
                } catch (ex: Exception) {
                    logger.error("Exception occured during block subscribe", ex)
                    throw RedisException("Exception occured during block subscribe", ex)
                }
            }
        }
    }

    public open func unsubscribe(): Unit {
        checkSubscribeMode()

        let unsubScribeCommand = RedisCommand(CommandType.UNSUBSCRIBE, supportResponse: false)
        sendSubscriberCommand(unsubScribeCommand)

        synchronized(subscribedChannelsMutex) {
            subscribedChannels.clear()
        }
    }

    public open func unsubscribe(channels: Array<String>): Unit {
        if (channels.size == 0) {
            return
        }

        checkSubscribeMode()

        let commandArgs = CommandArgs()
        for (channel in channels) {
            commandArgs.add(channel)
        }
        let unsubScribeCommand = RedisCommand(CommandType.UNSUBSCRIBE, commandArgs, supportResponse: false)
        sendSubscriberCommand(unsubScribeCommand)

        synchronized(subscribedChannelsMutex) {
            subscribedChannels.remove(all: channels)
        }
    }

    public open func punsubscribe(): Unit {
        checkSubscribeMode()

        let punsubScribeCommand = RedisCommand(CommandType.PUNSUBSCRIBE, supportResponse: false)
        sendSubscriberCommand(punsubScribeCommand)

        synchronized(subscribedChannelsMutex) {
            psubscribedChannels.clear()
        }
    }

    public open func punsubscribe(patterns: Array<String>): Unit {
        if (patterns.size == 0) {
            return
        }

        checkSubscribeMode()

        let commandArgs = CommandArgs()
        for (pattern in patterns) {
            commandArgs.add(pattern)
        }
        let unsubScribeCommand = RedisCommand(CommandType.PUNSUBSCRIBE, commandArgs, supportResponse: false)
        sendSubscriberCommand(unsubScribeCommand)

        synchronized(subscribedChannelsMutex) {
            psubscribedChannels.remove(all: patterns)
        }
    }

    public open func ping(): Unit {
        checkSubscribeMode()

        let command = RedisCommand(CommandType.PING, supportResponse: false)
        sendSubscriberCommand(command)
    }

    public open func ping(argument: String): Unit {
        checkSubscribeMode()

        let commandArgs = CommandArgs().add(argument)
        let command = RedisCommand(CommandType.PING, commandArgs, supportResponse: false)
        sendSubscriberCommand(command)
    }

    public open func onMessage(channel: String, message: String): Unit {
        if (let Some(listener) <- subscriberListener) {
            listener.onMessage(channel, message)
        }
    }

    public open func onPMessage(pattern: String, channel: String, message: String): Unit {
        if (let Some(listener) <- subscriberListener) {
            listener.onPMessage(pattern, channel, message)
        }
    }

    public open func onSubscribe(channel: String, subscribedChannels: Int64): Unit {
        if (let Some(listener) <- subscriberListener) {
            listener.onSubscribe(channel, subscribedChannels)
        }
    }

    public open func onUnsubscribe(channel: String, subscribedChannels: Int64): Unit {
        if (let Some(listener) <- subscriberListener) {
            listener.onUnsubscribe(channel, subscribedChannels)
        }
    }

    public open func onPSubscribe(pattern: String, subscribedChannels: Int64): Unit {
        if (let Some(listener) <- subscriberListener) {
            listener.onPSubscribe(pattern, subscribedChannels)
        }
    }

    public open func onPUnsubscribe(pattern: String, subscribedChannels: Int64): Unit {
        if (let Some(listener) <- subscriberListener) {
            listener.onPUnsubscribe(pattern, subscribedChannels)
        }
    }

    public open func onPong(message: String): Unit {
        if (let Some(listener) <- subscriberListener) {
            listener.onPong(message)
        }
    }

    public open func onExceptionCaught(ex: Exception): Unit {
        if (let Some(listener) <- subscriberListener) {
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
            case "subscribe" =>
                if (children.size != 3) {
                    throw RedisException(
                        "Incompatible type, wrong size of ArraysRedisMessage, expected 3 but ${children.size}")
                }
                let channel = ResponseBuilderFactory.stringBuilder.build(children[1])
                let decodeSubscribedChannels = ResponseBuilderFactory.integerBuilder.build(children[2])
                this.subscribedChannelsSize = decodeSubscribedChannels
                this.onSubscribe(channel, decodeSubscribedChannels)
            case "unsubscribe" =>
                if (children.size != 3) {
                    throw RedisException(
                        "Incompatible type, wrong size of ArraysRedisMessage, expected 3 but ${children.size}")
                }
                let channel = ResponseBuilderFactory.nillableStringBuilder.build(children[1])
                let decodeSubscribedChannels = ResponseBuilderFactory.integerBuilder.build(children[2])
                this.subscribedChannelsSize = decodeSubscribedChannels
                if (let Some(channel) <- channel) {
                    this.onUnsubscribe(channel, decodeSubscribedChannels)
                } else {
                    this.onUnsubscribe("(nil)", decodeSubscribedChannels)
                }

                if (subscribedChannelsSize == 0) {
                    this.exitBlockSubscribe()
                }
            case "message" =>
                if (children.size != 3) {
                    throw RedisException(
                        "Incompatible type, wrong size of ArraysRedisMessage, expected 3 but ${children.size}")
                }
                let channel = ResponseBuilderFactory.stringBuilder.build(children[1])
                let decodeMessage = ResponseBuilderFactory.stringBuilder.build(children[2])
                this.onMessage(channel, decodeMessage)
            case "pmessage" =>
                if (children.size != 4) {
                    throw RedisException(
                        "Incompatible type, wrong size of ArraysRedisMessage, expected 4 but ${children.size}")
                }
                let pattern = ResponseBuilderFactory.stringBuilder.build(children[1])
                let channel = ResponseBuilderFactory.stringBuilder.build(children[2])
                let decodeMessage = ResponseBuilderFactory.stringBuilder.build(children[3])
                this.onPMessage(pattern, channel, decodeMessage)
            case "psubscribe" =>
                if (children.size != 3) {
                    throw RedisException(
                        "Incompatible type, wrong size of ArraysRedisMessage, expected 3 but ${children.size}")
                }
                let channel = ResponseBuilderFactory.stringBuilder.build(children[1])
                let decodeSubscribedChannels = ResponseBuilderFactory.integerBuilder.build(children[2])
                this.subscribedChannelsSize = decodeSubscribedChannels
                this.onPSubscribe(channel, decodeSubscribedChannels)
            case "punsubscribe" =>
                if (children.size != 3) {
                    throw RedisException(
                        "Incompatible type, wrong size of ArraysRedisMessage, expected 3 but ${children.size}")
                }
                let channel = ResponseBuilderFactory.nillableStringBuilder.build(children[1])
                let decodeSubscribedChannels = ResponseBuilderFactory.integerBuilder.build(children[2])
                this.subscribedChannelsSize = decodeSubscribedChannels

                if (let Some(channel) <- channel) {
                    this.onPUnsubscribe(channel, decodeSubscribedChannels)
                } else {
                    this.onPUnsubscribe("(nil)", decodeSubscribedChannels)
                }

                if (subscribedChannelsSize == 0) {
                    this.exitBlockSubscribe()
                }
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
class SubscriberEventLoop {
    private var running: AtomicBool = AtomicBool(true)

    private let subscriberHandler: RedisSubscriberHandler

    private let subscriber: RedisSubscriber

    private let session: Session

    protected init(subscriber: RedisSubscriber, pubsubHandler: RedisSubscriberHandler, session: Session) {
        this.subscriber = subscriber
        this.subscriberHandler = pubsubHandler
        this.session = session
    }

    public func doEventLoop() {
        var exceptionOccured = false
        try {
            while (running.load()) {
                let interval = subscriber.getCheckSubscribeResponseInterval()
                let subscribeResponse = subscriberHandler.popSubscribeResponse(session, interval)
                if (let Some(subscribeResponse) <- subscribeResponse) {
                    if (let Some(exception) <- subscribeResponse.exception) {
                        break
                    }

                    if (let Some(redisMessage) <- subscribeResponse.redisMessage) {
                        subscriber.processSubscribeMessage(redisMessage)
                    }
                }

                if (subscriber.getSubscribedChannelsSize() <= 0) {
                    if (RedisSubscriber.logger.isDebugEnabled()) {
                        RedisSubscriber.logger.debug("No subscribed channels , exit subscribed mode")
                    }

                    break
                }
            }
        } catch (ex: Exception) {
            exceptionOccured = true
            // 打印日志
            RedisSubscriber.logger.error("Failure to obtain subscribe response", ex)
            subscriber.onExceptionCaught(ex)
        }

        running.compareAndSwap(true, false)
        // 退出订阅模式
        subscriber.exitSubscribeMode()

        if (exceptionOccured && subscriber.supportRecover()) {
            spawn {
                // 新启动一个线程，处理重新订阅
                Thread.currentThread.name = "RedisSubscriber-Recover"
                subscriber.recover()
            }
        } else {
            // 退出阻塞订阅模式
            subscriber.exitBlockSubscribe()
        }
    }

    public func terminate() {
        running.compareAndSwap(true, false)
    }
}
