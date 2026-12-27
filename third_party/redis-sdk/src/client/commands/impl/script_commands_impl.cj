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

public class ScriptCommandsImpl <: BaseCommand & ScriptCommands {
    public init(commandExecutor: CommandExecutor) {
        super(commandExecutor)
    }

    public func eval(script: String): ?Any {
        let redisCommand = RedisCommandBuilder.eval(script)
        return executeCommand<Any>(redisCommand)
    }

    public func eval(script: String, keyCount: Int64, params: Array<String>): ?Any {
        let redisCommand = RedisCommandBuilder.eval(script, keyCount, params)
        return executeCommand<Any>(redisCommand)
    }

    public func eval(script: String, keys: ArrayList<String>, args: ArrayList<String>): ?Any {
        let redisCommand = RedisCommandBuilder.eval(script, keys, args)
        return executeCommand<Any>(redisCommand)
    }

    public func evalReadonly(script: String, keys: ArrayList<String>, args: ArrayList<String>): ?Any {
        let redisCommand = RedisCommandBuilder.evalReadonly(script, keys, args)
        return executeCommand<Any>(redisCommand)
    }

    public func evalsha(sha1: String): ?Any {
        let redisCommand = RedisCommandBuilder.evalsha(sha1)
        return executeCommand<Any>(redisCommand)
    }

    public func evalsha(sha1: String, keyCount: Int64, params: Array<String>): ?Any {
        let redisCommand = RedisCommandBuilder.evalsha(sha1, keyCount, params)
        return executeCommand<Any>(redisCommand)
    }

    public func evalsha(sha1: String, keys: ArrayList<String>, args: ArrayList<String>): ?Any {
        let redisCommand = RedisCommandBuilder.evalsha(sha1, keys, args)
        return executeCommand<Any>(redisCommand)
    }

    public func evalshaReadonly(sha1: String, keys: ArrayList<String>, args: ArrayList<String>): ?Any {
        let redisCommand = RedisCommandBuilder.evalshaReadonly(sha1, keys, args)
        return executeCommand<Any>(redisCommand)
    }

    public func scriptExists(sha1: String): Bool {
        let redisCommand = RedisCommandBuilder.scriptExists([sha1])
        let result = broadcastCommand<ArrayList<Bool>>(redisCommand)
        return result[0]
    }

    public func scriptExists(sha1: Array<String>): ArrayList<Bool> {
        let redisCommand = RedisCommandBuilder.scriptExists(sha1)
        return broadcastCommand<ArrayList<Bool>>(redisCommand)
    }

    public func scriptFlush(): String {
        let redisCommand = RedisCommandBuilder.scriptFlush()
        return broadcastCommand<String>(redisCommand)
    }

    public func scriptFlush(flushMode: FlushMode): String {
        let redisCommand = RedisCommandBuilder.scriptFlush(flushMode)
        return broadcastCommand<String>(redisCommand)
    }

    public func scriptKill(): String {
        let redisCommand = RedisCommandBuilder.scriptKill()
        return broadcastCommand<String>(redisCommand)
    }

    public func scriptLoad(script: String): String {
        let redisCommand = RedisCommandBuilder.scriptLoad(script)
        return broadcastCommand<String>(redisCommand)
    }
}
