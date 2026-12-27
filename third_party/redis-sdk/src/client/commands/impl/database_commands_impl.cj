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

public class DataBaseCommandsImpl <: BaseCommand & DataBaseCommands {
    public init(commandExecutor: CommandExecutor) {
        super(commandExecutor)
    }

    public func select(index: Int64): String {
        let redisCommand = RedisCommandBuilder.select(index)
        return executeCommand<String>(redisCommand)
    }

    public func dbSize(): Int64 {
        let redisCommand = RedisCommandBuilder.dbSize()
        return executeCommand<Int64>(redisCommand)
    }

    public func flushDB(): String {
        let redisCommand = RedisCommandBuilder.flushDB()
        return broadcastCommand<String>(redisCommand)
    }

    public func flushDB(flushMode: FlushMode): String {
        let redisCommand = RedisCommandBuilder.flushDB(flushMode)
        return broadcastCommand<String>(redisCommand)
    }

    public func flushAll(): String {
        let redisCommand = RedisCommandBuilder.flushAll()
        return broadcastCommand<String>(redisCommand)
    }

    public func flushAll(flushMode: FlushMode): String {
        let redisCommand = RedisCommandBuilder.flushAll(flushMode)
        return broadcastCommand<String>(redisCommand)
    }

    public func swapDB(index1: Int64, index2: Int64): String {
        let redisCommand = RedisCommandBuilder.swapDB(index1, index2)
        return executeCommand<String>(redisCommand)
    }

    public func copy(srcKey: String, dstKey: String, db: Int64, replace: Bool): Bool {
        let redisCommand = RedisCommandBuilder.copy(srcKey, dstKey, db, replace)
        return executeCommand<Bool>(redisCommand)
    }

    public func move(key: String, dbIndex: Int64): Int64 {
        let redisCommand = RedisCommandBuilder.move(key, dbIndex)
        return executeCommand<Int64>(redisCommand)
    }

    public func migrate(host: String, port: Int64, key: String, destinationDB: Int64, timeout: Int64): String {
        let redisCommand = RedisCommandBuilder.migrate(host, port, key, destinationDB, timeout)
        return executeCommand<String>(redisCommand)
    }

    public func migrate(
        host: String,
        port: Int64,
        timeout: Int64,
        destinationDB: Int64,
        params: MigrateParams,
        keys: Array<String>
    ): String {
        let redisCommand = RedisCommandBuilder.migrate(host, port, timeout, destinationDB, params, keys)
        return executeCommand<String>(redisCommand)
    }
}
