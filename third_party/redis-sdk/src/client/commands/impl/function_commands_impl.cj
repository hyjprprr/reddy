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

public class FunctionCommandsImpl <: BaseCommand & FunctionCommands {
    public init(commandExecutor: CommandExecutor) {
        super(commandExecutor)
    }

    public func fcall(name: String, keys: ArrayList<String>, args: ArrayList<String>): ?Any {
        let redisCommand = RedisCommandBuilder.fcall(name, keys, args)
        return executeCommand<?Any>(redisCommand)
    }

    public func fcallReadonly(name: String, keys: ArrayList<String>, args: ArrayList<String>): ?Any {
        let redisCommand = RedisCommandBuilder.fcallReadonly(name, keys, args)
        return executeCommand<?Any>(redisCommand)
    }

    public func functionDelete(libraryName: String): String {
        let redisCommand = RedisCommandBuilder.functionDelete(libraryName)
        return broadcastCommand<String>(redisCommand)
    }

    public func functionDump(): Array<Byte> {
        let redisCommand = RedisCommandBuilder.functionDump()
        return executeCommand<Array<Byte>>(redisCommand)
    }

    public func functionFlush(): String {
        let redisCommand = RedisCommandBuilder.functionFlush()
        return broadcastCommand<String>(redisCommand)
    }

    public func functionFlush(flushMode: FlushMode): String {
        let redisCommand = RedisCommandBuilder.functionFlush(flushMode)
        return broadcastCommand<String>(redisCommand)
    }

    public func functionKill(): String {
        let redisCommand = RedisCommandBuilder.functionKill()
        return broadcastCommand<String>(redisCommand)
    }

    public func functionList(): ArrayList<LibraryInfo> {
        let redisCommand = RedisCommandBuilder.functionList()
        return executeCommand<ArrayList<LibraryInfo>>(redisCommand)
    }

    public func functionList(libraryNamePattern: String): ArrayList<LibraryInfo> {
        let redisCommand = RedisCommandBuilder.functionList(libraryNamePattern)
        return executeCommand<ArrayList<LibraryInfo>>(redisCommand)
    }

    public func functionListWithCode(): ArrayList<LibraryInfo> {
        let redisCommand = RedisCommandBuilder.functionListWithCode()
        return executeCommand<ArrayList<LibraryInfo>>(redisCommand)
    }

    public func functionListWithCode(libraryNamePattern: String): ArrayList<LibraryInfo> {
        let redisCommand = RedisCommandBuilder.functionListWithCode(libraryNamePattern)
        return executeCommand<ArrayList<LibraryInfo>>(redisCommand)
    }

    public func functionLoad(functionCode: String): String {
        let redisCommand = RedisCommandBuilder.functionLoad(functionCode)
        return broadcastCommand<String>(redisCommand)
    }

    public func functionLoadReplace(functionCode: String): String {
        let redisCommand = RedisCommandBuilder.functionLoadReplace(functionCode)
        return broadcastCommand<String>(redisCommand)
    }

    public func functionRestore(serializedValue: Array<Byte>): String {
        let redisCommand = RedisCommandBuilder.functionRestore(serializedValue)
        return broadcastCommand<String>(redisCommand)
    }

    public func functionRestore(serializedValue: Array<Byte>, policy: FunctionRestorePolicy): String {
        let redisCommand = RedisCommandBuilder.functionRestore(serializedValue, policy)
        return broadcastCommand<String>(redisCommand)
    }

    public func functionStats(): FunctionStats {
        let redisCommand = RedisCommandBuilder.functionStats()
        return executeCommand<FunctionStats>(redisCommand)
    }
}
