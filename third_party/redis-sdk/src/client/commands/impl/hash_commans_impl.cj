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

/**
 * Hash类型相关操作
 */
public class HashCommandsImpl <: BaseCommand & HashCommands {
    public init(commandExecutor: CommandExecutor) {
        super(commandExecutor)
    }

    public func hset(key: String, field: String, value: String): Int64 {
        let redisCommand = RedisCommandBuilder.hset(key, field, value)
        return executeCommand<Int64>(redisCommand)
    }

    public func hset(key: String, hash: Map<String, String>): Int64 {
        let redisCommand = RedisCommandBuilder.hset(key, hash)
        return executeCommand<Int64>(redisCommand)
    }

    public func hget(key: String, field: String): ?String {
        let redisCommand = RedisCommandBuilder.hget(key, field)
        return executeCommand<?String>(redisCommand)
    }

    public func hsetnx(key: String, field: String, value: String): Int64 {
        let redisCommand = RedisCommandBuilder.hsetnx(key, field, value)
        return executeCommand<Int64>(redisCommand)
    }

    public func hmset(key: String, hash: Map<String, String>): String {
        let redisCommand = RedisCommandBuilder.hmset(key, hash)
        return executeCommand<String>(redisCommand)
    }

    public func hmget(key: String, fields: Array<String>): ArrayList<?String> {
        let redisCommand = RedisCommandBuilder.hmget(key, fields)
        return executeCommand<ArrayList<?String>>(redisCommand)
    }

    public func hincrBy(key: String, field: String, value: Int64): Int64 {
        let redisCommand = RedisCommandBuilder.hincrBy(key, field, value)
        return executeCommand<Int64>(redisCommand)
    }

    public func hincrByFloat(key: String, field: String, value: Float64): Float64 {
        let redisCommand = RedisCommandBuilder.hincrByFloat(key, field, value)
        return executeCommand<Float64>(redisCommand)
    }

    public func hexists(key: String, field: String): Bool {
        let redisCommand = RedisCommandBuilder.hexists(key, field)
        return executeCommand<Bool>(redisCommand)
    }

    public func hdel(key: String, fields: Array<String>): Int64 {
        let redisCommand = RedisCommandBuilder.hdel(key, fields)
        return executeCommand<Int64>(redisCommand)
    }

    public func hlen(key: String): Int64 {
        let redisCommand = RedisCommandBuilder.hlen(key)
        return executeCommand<Int64>(redisCommand)
    }

    public func hkeys(key: String): HashSet<String> {
        let redisCommand = RedisCommandBuilder.hkeys(key)
        return executeCommand<HashSet<String>>(redisCommand)
    }

    public func hvals(key: String): ArrayList<String> {
        let redisCommand = RedisCommandBuilder.hvals(key)
        return executeCommand<ArrayList<String>>(redisCommand)
    }

    public func hgetAll(key: String): HashMap<String, String> {
        let redisCommand = RedisCommandBuilder.hgetAll(key)
        return executeCommand<HashMap<String, String>>(redisCommand)
    }

    public func hrandfield(key: String): ?String {
        let redisCommand = RedisCommandBuilder.hrandfield(key)
        return executeCommand<?String>(redisCommand)
    }

    public func hrandfield(key: String, count: Int64): ArrayList<String> {
        let redisCommand = RedisCommandBuilder.hrandfield(key, count)
        return executeCommand<ArrayList<String>>(redisCommand)
    }

    public func hrandfieldWithValues(key: String, count: Int64): ArrayList<(String, String)> {
        let redisCommand = RedisCommandBuilder.hrandfieldWithValues(key, count)
        return executeCommand<ArrayList<(String, String)>>(redisCommand)
    }

    public func hscan(key: String, cursor: String): (String, ArrayList<(String, String)>) {
        let redisCommand = RedisCommandBuilder.hscan(key, cursor)
        return executeCommand<(String, ArrayList<(String, String)>)>(redisCommand)
    }

    public func hscan(key: String, cursor: String, params: ScanParams): (String, ArrayList<(String, String)>) {
        let redisCommand = RedisCommandBuilder.hscan(key, cursor, params)
        return executeCommand<(String, ArrayList<(String, String)>)>(redisCommand)
    }

    public func hstrlen(key: String, field: String): Int64 {
        let redisCommand = RedisCommandBuilder.hstrlen(key, field)
        return executeCommand<Int64>(redisCommand)
    }
}
