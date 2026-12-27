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

public class CommandCommandsImpl <: BaseCommand & CommandCommands {
    public init(commandExecutor: CommandExecutor) {
        super(commandExecutor)
    }

    public func commandCount(): Int64 {
        let redisCommand = RedisCommandBuilder.commandCount()
        return executeCommand<Int64>(redisCommand)
    }

    public func commandDocs(commands: Array<String>): HashMap<String, CommandDocument> {
        let redisCommand = RedisCommandBuilder.commandDocs(commands)
        return executeCommand<HashMap<String, CommandDocument>>(redisCommand)
    }

    public func commandGetKeys(examineCommands: Array<String>): ArrayList<String> {
        let redisCommand = RedisCommandBuilder.commandGetKeys(examineCommands)
        return executeCommand<ArrayList<String>>(redisCommand)
    }

    public func commandGetKeysAndFlags(examineCommands: Array<String>): ArrayList<(String, ArrayList<String>)> {
        let redisCommand = RedisCommandBuilder.commandGetKeysAndFlags(examineCommands)
        return executeCommand<ArrayList<(String, ArrayList<String>)>>(redisCommand)
    }

    public func commandInfo(commands: Array<String>): HashMap<String, CommandInfo> {
        let redisCommand = RedisCommandBuilder.commandInfo(commands)
        return executeCommand<HashMap<String, CommandInfo>>(redisCommand)
    }

    public func commandList(): ArrayList<String> {
        let redisCommand = RedisCommandBuilder.commandList()
        return executeCommand<ArrayList<String>>(redisCommand)
    }

    public func commandListFilterBy(filterByParams: CommandListFilterByParams): ArrayList<String> {
        let redisCommand = RedisCommandBuilder.commandListFilterBy(filterByParams)
        return executeCommand<ArrayList<String>>(redisCommand)
    }
}
