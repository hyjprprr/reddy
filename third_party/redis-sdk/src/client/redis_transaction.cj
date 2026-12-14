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

public class RedisTransaction <: Transaction {
    private var broken: Bool = false
    private var inWatch: Bool = false
    private var inMulti: Bool = false

    private var redisClient: RedisClient

    public init(redisClient: RedisClient, commandExecutor: CommandExecutor) {
        super(commandExecutor)
        this.redisClient = redisClient
        multi()
    }

    public func multi(): Unit {
        let command = RedisCommandBuilder.multi()
        sendCommand(command)
        inMulti = true
    }

    public func exec(): ArrayList<TransactionResponse> {
        synchronized(transactionLock) {
            if (!inMulti) {
                throw RedisException("EXEC without MULTI")
            }
            let formatted: ArrayList<TransactionResponse> = ArrayList<TransactionResponse>(multiResponses.size);
            try {
                let command = RedisCommandBuilder.exec()
                let execResponses: ArrayList<RedisMessage> = executeCommand<ArrayList<RedisMessage>>(command)
                if (!execResponses.isEmpty()) {
                    for (i in 0..execResponses.size) {
                        let transactionResponse = multiResponses[i]
                        try {
                            //为TransactionResponse和RedisCommand设置exec执行之后返回的结果
                            let redisMessage = execResponses[i]
                            transactionResponse.build(redisMessage)
                            formatted.add(transactionResponse)
                            multiCommands[i].setResponse(redisMessage)
                        } catch (e: RedisException) {
                            transactionResponse.setException(e)
                            formatted.add(transactionResponse)
                            multiCommands[i].setException(e)
                        }
                    }
                }
                return formatted
            } catch (e: Exception) {
                broken = true
                throw e
            } finally {
                inMulti = false
                inWatch = false
                multiResponses.clear()
                multiCommands.clear()
                redisClient.resetState()
            }
        }
    }

    public func discard(): String {
        if (!inMulti) {
            throw RedisException("DISCARD without MULTI");
        }
        try {
            let response = executeCommand<String>(RedisCommandBuilder.discard())
            return response
        } catch (e: Exception) {
            broken = true
            throw e
        } finally {
            inMulti = false
            inWatch = false
            multiResponses.clear()
            multiCommands.clear()
            redisClient.resetState()
        }
    }

    public func watch(keys: Array<String>): String {
        let command = RedisCommandBuilder.watch(keys)
        let status = executeCommand<String>(command)
        inWatch = true
        return status
    }

    public func unwatch(): String {
        let command = RedisCommandBuilder.unwatch()
        let status = executeCommand<String>(command)
        inWatch = false
        return status
    }

    public func close(): Unit {
        if (broken) {
            return
        }
        if (inMulti) {
            discard()
        } else if (inWatch) {
            unwatch()
        }
    }
}
