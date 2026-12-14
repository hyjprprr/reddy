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

package redis_sdk.client.commands.impl

public class ServerCommandsImpl <: BaseCommand & ServerCommands {
    private let shutdownTimeout: Duration

    public init(commandExecutor: CommandExecutor, shutdownTimeout: Duration) {
        super(commandExecutor)
        this.shutdownTimeout = shutdownTimeout
    }

    public func ping(): String {
        let redisCommand = RedisCommandBuilder.ping()
        return broadcastCommand<String>(redisCommand)
    }

    public func ping(message: String): String {
        let redisCommand = RedisCommandBuilder.ping(message)
        return broadcastCommand<String>(redisCommand)
    }

    public func echo(message: String): String {
        let redisCommand = RedisCommandBuilder.echo(message)
        return executeCommand<String>(redisCommand)
    }

    public func auth(password: String): String {
        let redisCommand = RedisCommandBuilder.auth(password)
        return executeCommand<String>(redisCommand)
    }

    public func auth(user: String, password: String): String {
        let redisCommand = RedisCommandBuilder.auth(user, password)
        return executeCommand<String>(redisCommand)
    }

    public func save(): String {
        let redisCommand = RedisCommandBuilder.save()
        return executeCommand<String>(redisCommand)
    }

    public func bgsave(): String {
        let redisCommand = RedisCommandBuilder.bgsave()
        return executeCommand<String>(redisCommand)
    }

    public func bgsaveSchedule(): String {
        let redisCommand = RedisCommandBuilder.bgsaveSchedule()
        return executeCommand<String>(redisCommand)
    }

    public func bgrewriteaof(): String {
        let redisCommand = RedisCommandBuilder.bgrewriteaof()
        return executeCommand<String>(redisCommand)
    }

    public func lastsave(): Int64 {
        let redisCommand = RedisCommandBuilder.lastsave()
        return executeCommand<Int64>(redisCommand)
    }

    public func shutdown(): Unit {
        let command = RedisCommand(CommandType.SHUTDOWN)
        let endpoint = getCommandExecutor().getEndpoint()
        try {
            onewayCommand(endpoint, command)
            let redisMessage = command.waitForResponse(shutdownTimeout)
            if (let Some(errMessage) <- (redisMessage as ErrorRedisMessage)) {
                throw RedisException(errMessage.getValue())
            }
        } catch (ex: RedisTimeoutException) {
            endpoint.invalidateConnectionPool()
        }
    }

    public func shutdown(saveMode: SaveMode): Unit {
        let shutdownParams = ShutdownParams().saveMode(saveMode)
        shutdown(shutdownParams)
    }

    public func shutdown(shutdownParams: ShutdownParams): Unit {
        let commandArgs = CommandArgs()
        shutdownParams.buildArgs(commandArgs)
        let command = RedisCommand(CommandType.SHUTDOWN, commandArgs)
        let endpoint = getCommandExecutor().getEndpoint()
        try {
            onewayCommand(endpoint, command)
            let redisMessage = command.waitForResponse(shutdownTimeout)
            if (let Some(errMessage) <- (redisMessage as ErrorRedisMessage)) {
                throw RedisException(errMessage.getValue())
            }
        } catch (ex: RedisTimeoutException) {
            endpoint.invalidateConnectionPool()
        }
    }

    public func shutdownAbort(): String {
        let redisCommand = RedisCommandBuilder.shutdownAbort()
        return executeCommand<String>(redisCommand)
    }

    public func info(): String {
        let redisCommand = RedisCommandBuilder.info()
        return executeCommand<String>(redisCommand)
    }

    public func info(section: String): String {
        let redisCommand = RedisCommandBuilder.info(section)
        return executeCommand<String>(redisCommand)
    }

    public func info(sections: Array<String>): String {
        let redisCommand = RedisCommandBuilder.info(sections)
        return executeCommand<String>(redisCommand)
    }

    public func slaveof(host: String, port: Int64): String {
        let redisCommand = RedisCommandBuilder.slaveof(host, port)
        return executeCommand<String>(redisCommand)
    }

    public func slaveofNoOne(): String {
        let redisCommand = RedisCommandBuilder.slaveofNoOne()
        return executeCommand<String>(redisCommand)
    }

    public func replicaof(host: String, port: Int64): String {
        let redisCommand = RedisCommandBuilder.replicaof(host, port)
        return executeCommand<String>(redisCommand)
    }

    public func replicaofNoOne(): String {
        let redisCommand = RedisCommandBuilder.replicaofNoOne()
        return executeCommand<String>(redisCommand)
    }

    public func wait(replicas: Int64, timeout: Int64): Int64 {
        let redisCommand = RedisCommandBuilder.wait(replicas, timeout)
        return executeCommand<Int64>(redisCommand)
    }

    public func waitReplicas(replicas: Int64, timeout: Int64): Int64 {
        let redisCommand = RedisCommandBuilder.waitReplicas(replicas, timeout)
        return executeCommand<Int64>(redisCommand)
    }

    public func waitAOF(numLocal: Int64, numReplicas: Int64, timeout: Int64): (Int64, Int64) {
        let redisCommand = RedisCommandBuilder.waitAOF(numLocal, numReplicas, timeout)
        return executeCommand<(Int64, Int64)>(redisCommand)
    }

    public func lolwut(): String {
        let redisCommand = RedisCommandBuilder.lolwut()
        return executeCommand<String>(redisCommand)
    }

    public func lolwut(lolwutParams: LolwutParams): String {
        let redisCommand = RedisCommandBuilder.lolwut(lolwutParams)
        return executeCommand<String>(redisCommand)
    }

    public func reset(): String {
        let redisCommand = RedisCommandBuilder.reset()
        return executeCommand<String>(redisCommand)
    }

    public func latencyDoctor(): String {
        let redisCommand = RedisCommandBuilder.latencyDoctor()
        return executeCommand<String>(redisCommand)
    }
}
