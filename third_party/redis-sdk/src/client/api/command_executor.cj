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

public abstract class CommandExecutor <: Resource {
    private let closed = AtomicBool(false)

    /**
     * 发送Redis命令后，等待响应到达的超时时间
     */
    private var waitResponseTimeout = Duration.minute * 5

    public func setWaitResponseTimeout(waitResponseTimeout: Duration) {
        if (waitResponseTimeout > Duration.Zero) {
            this.waitResponseTimeout = waitResponseTimeout
        }
    }

    public open func getEndpoint(): ClientTcpEndpoint

    public open func getEndpoint(command: RedisCommand): ClientTcpEndpoint

    public open func getRespVersion(): ?ProtocolVersion

    /**
     * 检查客户端是否已经关闭
     */
    private func checkOpen(): Unit {
        if (isClosed()) {
            throw RedisException("Client is already closed")
        }
    }

    /**
     * 只发送命令，不返回响应。相关的RedisMessage响应会通过RedisCommandHandler设置到RedisCommand中，由调用方解析。
     */
    public open func sendCommand(command: RedisCommand): Unit {
        checkOpen()

        var needCloseSession: ?Session = None<Session>
        try {
            let session = getEndpoint(command).createSession()
            needCloseSession = Some(session)
            session.writeAndFlushMessage(command)
        } catch (ex: TransportException) {
            throw RedisException(ex.message, ex)
        } finally {
            if (let Some(session) <- needCloseSession) {
                session.close()
            }
        }
    }

    public open func executeCommand(command: RedisCommand): RedisMessage {
        checkOpen()

        var needCloseSession: ?Session = None<Session>
        try {
            let session = getEndpoint(command).createSession()
            needCloseSession = Some(session)
            session.writeAndFlushMessage(command)
        } catch (ex: TransportException) {
            throw RedisException(ex.message, ex)
        } finally {
            if (let Some(session) <- needCloseSession) {
                session.close()
            }
        }

        return command.waitForResponse(waitResponseTimeout)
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

    public open func broadcastCommand(command: RedisCommand): RedisMessage {
        return executeCommand(command)
    }

    public func broadcastCommand<T>(command: RedisCommand, responseBuilder: ResponseBuilder<T>): T {
        let response = broadcastCommand(command)
        return responseBuilder.build(response)
    }

    public func broadcastCommand<T>(command: RedisCommand, responseBuilder: ResponseBuilder<?T>): ?T {
        let response = broadcastCommand(command)
        return responseBuilder.build(response)
    }

    public func broadcastCommand<T>(command: ParameterizedRedisCommand<T>): T {
        return broadcastCommand(command, command.getBuilder())
    }

    public func broadcastCommand<T>(command: ParameterizedRedisCommand<?T>): ?T {
        return broadcastCommand(command, command.getBuilder())
    }

    public open func onewayCommand(command: RedisCommand): Unit {
        checkOpen()

        var needCloseSession: ?Session = None<Session>
        try {
            let session = getEndpoint(command).createSession()
            needCloseSession = Some(session)
            session.writeAndFlushMessage(command)
        } catch (ex: TransportException) {
            throw RedisException(ex.message, ex)
        } finally {
            if (let Some(session) <- needCloseSession) {
                session.close()
            }
        }
    }

    public open func isClosed(): Bool {
        return closed.load()
    }

    public open func close() {
        if (closed.compareAndSwap(false, true)) {
            internalClose()
        }
    }

    protected open func internalClose(): Unit
}
