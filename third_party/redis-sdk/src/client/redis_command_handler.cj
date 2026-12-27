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

public class RedisCommandHandler <: SingularMessageIoFilter {
    private static let instance = RedisCommandHandler()

    public static func getInstance(): RedisCommandHandler {
        return instance
    }

    // 每个连接一个命令队列
    private let commandsQueueMap = ConcurrentHashMap<Connection, LinkedBlockingQueue<RedisCommand>>()

    public init() {
        // 出现异常时不能跳过此IoFilter
        super(skipOnException: false)
    }

    /**
     * 处理入栈消息
     *
     * @throws TransportException
     */
    public func processInboundMessage(context: IoFilterContext, session: Session, inMessage: Any): Unit {
        try {
            let command = getDequeuedCommand(context)
            if (let Some(exception) <- context.getException()) {
                command.setException(exception)
                return
            }

            if (let Some(redisMessage) <- (inMessage as RedisMessage)) {
                if (let Some(redisMessage) <- (redisMessage as ErrorRedisMessage)) {
                    if (processClusterException(command, redisMessage.getValue())) {
                        return
                    }
                } else if (let Some(redisMessage) <- (redisMessage as PushesRedisMessage)) {
                    // 跳过Pushes
                    return
                }

                command.setResponse(redisMessage)
                return
            }

            let exception = TransportException("Unsupported message, only accept RedisMessage")
            command.setException(exception)
        } catch (ex: Exception) {
            context.exceptionCaught(ex)
        }
    }

    /**
     * 获取执行DequeueCommandTask后，出队的RedisCommand
     */
    private func getDequeuedCommand(context: IoFilterContext): RedisCommand {
        let exception = {=> return TransportException("Could not dequeue RedisCommand")}
        let readCompletion = context.getReadCompletion().getOrThrow(exception)
        let command = readCompletion.getAttribute(DequeueCommandTask.DEQUEUE_COMMAND_KEY).getOrThrow(exception)
        let redisCommand = (command as RedisCommand).getOrThrow(exception)
        return redisCommand
    }

    private func parseTargetHostAndSlot(clusterRedirectResponse: String): Array<String> {
        let messageInfo = clusterRedirectResponse.split(" ")
        let response = Array<String>(2, repeat: "")
        response[0] = messageInfo[1]
        response[1] = messageInfo[2]
        return response
    }

    /**
     * 处理入栈异常
     *
     */
    public open func processInboundException(context: IoFilterContext, session: Session, ex: Exception): Unit {
        let commandsQueue = getCommandsQueue(session.connection)
        while (let Some(command) <- commandsQueue.tryRemove()) {
            // 主动关闭连接导致读数据异常的场景，命令队列中不一定存在RedisCommand
            command.setException(ex)
        }
    }

    /**
     *  处理出栈消息
     *
     * @throws TransportException
     */
    public func processOutboundMessage(context: IoFilterContext, session: Session, outMessage: Any): Unit {
        if (context.isExceptionCaughted()) {
            return
        }

        if (let Some(redisCommand) <- (outMessage as RedisCommand)) {
            context.offerMessage(redisCommand)
            let commandsQueue = getCommandsQueue(session.connection)

            // 在持有写锁后再将命令入队，避免命令入队顺序和写命令的顺序不一致
            let actionListener = EnqueueCommandTask(commandsQueue, redisCommand)
            if (let Some(promise) <- context.getWritePromise()) {
                promise.addWriteActionListener(actionListener)
            } else {
                let promise = WriteBeforePromise()
                promise.addWriteActionListener(actionListener)
                context.setWritePromise(promise)
            }

            return
        }

        let exception = TransportException("Unsupported message, only accept RedisCommand")
        context.exceptionCaught(exception)
    }

    /**
     * 处理出栈异常
     *
     */
    public func processOutboundException(context: IoFilterContext, session: Session, ex: Exception): Unit {
        context.exceptionCaught(ex)
    }

    /**
     * 获取连接对应的命令队列
     */
    private func getCommandsQueue(conn: Connection): LinkedBlockingQueue<RedisCommand> {
        var commandsQueue = commandsQueueMap.get(conn)
        if (let Some(commandsQueue) <- commandsQueue) {
            return commandsQueue
        }

        let createdCommandsQueue = LinkedBlockingQueue<RedisCommand>()
        commandsQueue = commandsQueueMap.addIfAbsent(conn, createdCommandsQueue)
        if (let Some(commandsQueue) <- commandsQueue) {
            return commandsQueue
        } else {
            if (!conn.isClosed()) {
                let removeListener = RomoveCommandQueueLister(conn, this)
                conn.addListener(removeListener)
                // 给连接添加ReadCompletionListener
                let dequeueTask = DequeueCommandTask(createdCommandsQueue)
                conn.addReadCompletionListener(dequeueTask)
            }

            return createdCommandsQueue
        }
    }

    private func processClusterException(command: RedisCommand, message: String): Bool {
        var processed = false
        if (message.startsWith(RedisConstants.MOVED_PREFIX)) {
            let movedInfo: Array<String> = parseTargetHostAndSlot(message)
            command.setException(
                RedisMovedDataException(
                    message,
                    HostAndPort.toHostAndPort(movedInfo[1]),
                    Int64.parse(movedInfo[0])
                )
            )
            processed = true
        } else if (message.startsWith(RedisConstants.ASK_PREFIX)) {
            let askInfo: Array<String> = parseTargetHostAndSlot(message)
            command.setException(
                RedisAskDataException(
                    message,
                    HostAndPort.toHostAndPort(askInfo[1]),
                    Int64.parse(askInfo[0])
                )
            )
            processed = true
        } else if (message.startsWith(RedisConstants.CLUSTERDOWN_PREFIX)) {
            command.setException(RedisClusterOperationException(message))
            processed = true
        }

        return processed
    }

    public func removeCommandsQueue(conn: Connection) {
        commandsQueueMap.remove(conn)
    }

    public func toString(): String {
        return "RedisCommandHandler"
    }
}

/**
 * 用于保证命令入队的顺序，跟请求报文写出的顺序一致
 */
class EnqueueCommandTask <: WriteActionListener {
    private let commandQueue: LinkedBlockingQueue<RedisCommand>
    private let command: RedisCommand

    public init(commandQueue: LinkedBlockingQueue<RedisCommand>, redisCommand: RedisCommand) {
        this.commandQueue = commandQueue
        this.command = redisCommand
    }

    public func beforeWrite() {
        // 将命令入队
        if (commandQueue.tryAdd(command)) {
            return
        }

        commandQueue.add(command)
    }
}

/**
 * 用于保证命令出队的顺序，跟响应报文到达的顺序一致
 */
class DequeueCommandTask <: ReadCompletionListener {
    static let DEQUEUE_COMMAND_KEY = "__dq_cmd"
    private let commandQueue: LinkedBlockingQueue<RedisCommand>

    public init(commandQueue: LinkedBlockingQueue<RedisCommand>) {
        this.commandQueue = commandQueue
    }

    public func afterRead(completion: ReadCompletion): Unit {
        // 将RedisCommand出队
        if (let Some(command) <- commandQueue.tryRemove()) {
            completion.setAttribute(DEQUEUE_COMMAND_KEY, command)
            return
        }

        let command = commandQueue.remove()
        completion.setAttribute(DEQUEUE_COMMAND_KEY, command)
    }
}

class RomoveCommandQueueLister <: ConnectionLister {
    private let conn: Connection

    private let redisCommandHandler: RedisCommandHandler

    public init(conn: Connection, redisCommandHandler: RedisCommandHandler) {
        this.conn = conn
        this.redisCommandHandler = redisCommandHandler
    }

    public func onClose(): Unit {
        spawn {
            =>
            // 延迟一会儿再清理
            sleep(Duration.millisecond * 500)
            redisCommandHandler.removeCommandsQueue(conn)
        }
    }
}
