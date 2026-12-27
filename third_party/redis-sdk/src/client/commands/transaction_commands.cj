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

package redis_sdk.client.commands

public interface TransactionCommands {
    func watch(keys: Array<String>): String

    func unwatch(): String
}

public abstract class Transaction <: BaseCommand & TransactionCommands {
    protected let multiCommands: ArrayList<RedisCommand>

    protected let multiResponses: ArrayList<TransactionResponse>

    protected let transactionLock = Mutex()

    public init(commandExecutor: CommandExecutor) {
        super(commandExecutor)
        this.multiCommands = ArrayList<RedisCommand>()
        this.multiResponses = ArrayList<TransactionResponse>()
    }

    public func multi(): Unit

    public func exec(): ArrayList<TransactionResponse>

    public func discard(): String

    public func close(): Unit

    public func appendCommand<T>(command: ParameterizedRedisCommand<T>): Unit {
        synchronized(transactionLock) {
            let redisCommand = ParameterizedRedisCommand(command.getCommandType(), command.getCommandArgs(),
                ResponseBuilderFactory.stringBuilder)
            sendCommand(redisCommand)
            let response = ParameterizedTransactionResponse<T>(command.getBuilder())
            multiCommands.add(command)
            multiResponses.add(response)
        }
    }
}

public interface TransactionCommandsBuilder {
    func multi(): ParameterizedRedisCommand<String>

    func exec(): ParameterizedRedisCommand<ArrayList<RedisMessage>>

    func discard(): ParameterizedRedisCommand<String>

    func watch(keys: Array<String>): ParameterizedRedisCommand<String>

    func unwatch(): ParameterizedRedisCommand<String>
}

public interface TransactionResponse {
    func build(redisMessage: RedisMessage): Unit

    /**
     * 此方法返回值是Any，取值要先转换为Option<T>
     */
    func get(): Any

    func setException(e: Exception): Unit
}

public class ParameterizedTransactionResponse<T> <: TransactionResponse {
    private var reponseVal: ?T = None

    private var exception: ?Exception = None

    private let responseBuilder: ResponseBuilder<T>

    public init(responseBuilder: ResponseBuilder<T>) {
        this.responseBuilder = responseBuilder
    }

    private var set: AtomicBool = AtomicBool(false)

    public func setException(e: Exception) {
        if (set.load()) {
            throw RedisException("The result is already setup")
        }
        if (set.compareAndSwap(false, true)) {
            this.exception = e
        }
    }

    public func build(redisMessage: RedisMessage) {
        if (set.load()) {
            throw RedisException("The result is already setup")
        }
        if (set.compareAndSwap(false, true)) {
            try {
                this.reponseVal = responseBuilder.build(redisMessage)
            } catch (e: Exception) {
                //build执行异常后把set置为false,否则无法setException
                set.compareAndSwap(true, false)
                throw e
            }
        }
    }

    public func get(): Any {
        return this.getResponse()
    }

    public func getResponse(): T {
        if (!set.load()) {
            throw RedisException("Please close multi block before calling this method.")
        }
        if (let Some(exception) <- exception) {
            throw exception
        }
        if (let Some(value) <- this.reponseVal) {
            return value
        }
        throw RedisException("Get response of transaction occured unexpected error!")
    }
}
