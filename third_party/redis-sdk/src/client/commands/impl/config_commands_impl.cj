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

public class ConfigCommandsImpl <: BaseCommand & ConfigCommands {
    public init(commandExecutor: CommandExecutor) {
        super(commandExecutor)
    }

    public func configGet(patterns: Array<String>): HashMap<String, String> {
        let redisCommand = RedisCommandBuilder.configGet(patterns)
        return executeCommand<HashMap<String, String>>(redisCommand)
    }

    public func configSet(parameter: String, value: String): String {
        let redisCommand = RedisCommandBuilder.configSet(parameter, value)
        return broadcastCommand<String>(redisCommand)
    }

    public func configSet(parameterValues: Array<String>): String {
        let redisCommand = RedisCommandBuilder.configSet(parameterValues)
        return broadcastCommand<String>(redisCommand)
    }

    public func configSet(parameterValues: Map<String, String>): String {
        let redisCommand = RedisCommandBuilder.configSet(parameterValues)
        return broadcastCommand<String>(redisCommand)
    }

    public func configResetStat(): String {
        let redisCommand = RedisCommandBuilder.configResetStat()
        return executeCommand<String>(redisCommand)
    }

    public func configRewrite(): String {
        let redisCommand = RedisCommandBuilder.configRewrite()
        return executeCommand<String>(redisCommand)
    }
}
