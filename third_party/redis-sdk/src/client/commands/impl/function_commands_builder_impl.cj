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

public class FunctionCommandsBuilderImpl <: FunctionCommandsBuilder {
    public func fcall(name: String, keys: ArrayList<String>, args: ArrayList<String>): ParameterizedRedisCommand<?Any> {
        let commandArgs = CommandArgs().add(name).add(keys.size)
        for (key in keys) {
            commandArgs.key(key)
        }
        for (param in args) {
            commandArgs.add(param)
        }
        let command = ParameterizedRedisCommand<?Any>(
            CommandType.FCALL,
            commandArgs,
            ResponseBuilderFactory.objectBuilder
        )
        return command
    }

    public func fcallReadonly(name: String, keys: ArrayList<String>, args: ArrayList<String>): ParameterizedRedisCommand<?Any> {
        let commandArgs = CommandArgs().add(name).add(keys.size)
        for (key in keys) {
            commandArgs.key(key)
        }
        for (param in args) {
            commandArgs.add(param)
        }
        let command = ParameterizedRedisCommand<?Any>(
            CommandType.FCALL_RO,
            commandArgs,
            ResponseBuilderFactory.objectBuilder
        )
        return command
    }

    public func functionDelete(libraryName: String): ParameterizedRedisCommand<String> {
        let commandArgs = CommandArgs().add(CommandKeyword.DELETE).add(libraryName)
        let command = ParameterizedRedisCommand<String>(
            CommandType.FUNCTION,
            commandArgs,
            ResponseBuilderFactory.stringBuilder
        )
        return command
    }

    public func functionDump(): ParameterizedRedisCommand<Array<Byte>> {
        let commandArgs = CommandArgs().add(CommandKeyword.DUMP)
        let command = ParameterizedRedisCommand<Array<Byte>>(
            CommandType.FUNCTION,
            commandArgs,
            ResponseBuilderFactory.byteArrayBuilder
        )
        return command
    }

    public func functionFlush(): ParameterizedRedisCommand<String> {
        let commandArgs = CommandArgs().add(CommandKeyword.FLUSH)
        let command = ParameterizedRedisCommand<String>(
            CommandType.FUNCTION,
            commandArgs,
            ResponseBuilderFactory.stringBuilder
        )
        return command
    }

    public func functionFlush(flushMode: FlushMode): ParameterizedRedisCommand<String> {
        let commandArgs = CommandArgs().add(CommandKeyword.FLUSH).add(flushMode.getBytes())
        let command = ParameterizedRedisCommand<String>(
            CommandType.FUNCTION,
            commandArgs,
            ResponseBuilderFactory.stringBuilder
        )
        return command
    }

    public func functionKill(): ParameterizedRedisCommand<String> {
        let commandArgs = CommandArgs().add(CommandKeyword.KILL)
        let command = ParameterizedRedisCommand<String>(
            CommandType.FUNCTION,
            commandArgs,
            ResponseBuilderFactory.stringBuilder
        )
        return command
    }

    public func functionList(): ParameterizedRedisCommand<ArrayList<LibraryInfo>> {
        let commandArgs = CommandArgs().add(CommandKeyword.LIST)
        let command = ParameterizedRedisCommand<ArrayList<LibraryInfo>>(
            CommandType.FUNCTION,
            commandArgs,
            LibraryInfoEntryListResponseBuilder.INSTANCE
        )
        return command
    }

    public func functionList(libraryNamePattern: String): ParameterizedRedisCommand<ArrayList<LibraryInfo>> {
        let commandArgs = CommandArgs()
            .add(CommandKeyword.LIST)
            .add(CommandKeyword.LIBRARYNAME)
            .add(libraryNamePattern)
        let command = ParameterizedRedisCommand<ArrayList<LibraryInfo>>(
            CommandType.FUNCTION,
            commandArgs,
            LibraryInfoEntryListResponseBuilder.INSTANCE
        )
        return command
    }

    public func functionListWithCode(): ParameterizedRedisCommand<ArrayList<LibraryInfo>> {
        let commandArgs = CommandArgs().add(CommandKeyword.LIST).add(CommandKeyword.WITHCODE)
        let command = ParameterizedRedisCommand<ArrayList<LibraryInfo>>(
            CommandType.FUNCTION,
            commandArgs,
            LibraryInfoEntryListResponseBuilder.INSTANCE
        )
        return command
    }

    public func functionListWithCode(libraryNamePattern: String): ParameterizedRedisCommand<ArrayList<LibraryInfo>> {
        let commandArgs = CommandArgs()
            .add(CommandKeyword.LIST)
            .add(CommandKeyword.LIBRARYNAME)
            .add(libraryNamePattern)
            .add(CommandKeyword.WITHCODE)
        let command = ParameterizedRedisCommand<ArrayList<LibraryInfo>>(
            CommandType.FUNCTION,
            commandArgs,
            LibraryInfoEntryListResponseBuilder.INSTANCE
        )
        return command
    }

    public func functionLoad(functionCode: String): ParameterizedRedisCommand<String> {
        let commandArgs = CommandArgs().add(CommandKeyword.LOAD).add(functionCode)
        let command = ParameterizedRedisCommand<String>(
            CommandType.FUNCTION,
            commandArgs,
            ResponseBuilderFactory.stringBuilder
        )
        return command
    }

    public func functionLoadReplace(functionCode: String): ParameterizedRedisCommand<String> {
        let commandArgs = CommandArgs().add(CommandKeyword.LOAD).add(CommandKeyword.REPLACE).add(functionCode)
        let command = ParameterizedRedisCommand<String>(
            CommandType.FUNCTION,
            commandArgs,
            ResponseBuilderFactory.stringBuilder
        )
        return command
    }

    public func functionRestore(serializedValue: Array<Byte>): ParameterizedRedisCommand<String> {
        let commandArgs = CommandArgs().add(CommandType.RESTORE).add(serializedValue)
        let command = ParameterizedRedisCommand<String>(
            CommandType.FUNCTION,
            commandArgs,
            ResponseBuilderFactory.stringBuilder
        )
        return command
    }

    public func functionRestore(serializedValue: Array<Byte>, policy: FunctionRestorePolicy): ParameterizedRedisCommand<String> {
        let commandArgs = CommandArgs().add(CommandType.RESTORE).add(serializedValue).add(policy.getBytes())
        let command = ParameterizedRedisCommand<String>(
            CommandType.FUNCTION,
            commandArgs,
            ResponseBuilderFactory.stringBuilder
        )
        return command
    }

    public func functionStats(): ParameterizedRedisCommand<FunctionStats> {
        let commandArgs = CommandArgs().add(CommandKeyword.STATS)
        let command = ParameterizedRedisCommand<FunctionStats>(
            CommandType.FUNCTION,
            commandArgs,
            FunctionStatsEntryResponseBuilder.INSTANCE
        )
        return command
    }
}

public class LibraryInfoEntryListResponseBuilder <: ResponseBuilder<ArrayList<LibraryInfo>> {
    public static let INSTANCE = LibraryInfoEntryListResponseBuilder()

    public func build(message: RedisMessage): ArrayList<LibraryInfo> {
        if (let Some(message) <- (message as ArraysRedisMessage)) {
            let children = message.getValue()
            let response = ArrayList<LibraryInfo>()
            if (let Some(children) <- children) {
                for (child in children) {
                    response.add(LibraryInfoEntryResponseBuilder.INSTANCE.build(child))
                }
                return response
            }
            throw RedisException("Incompatible type, nil arrays is not the expect type")
        } else if (let Some(message) <- (message as ErrorRedisMessage)) {
            throw RedisException(message.getValue())
        }

        throw RedisException("Incompatible type, ${message.getType()} is not the expect type")
    }
}

public class LibraryInfoEntryResponseBuilder <: ResponseBuilder<LibraryInfo> {
    public static let INSTANCE = LibraryInfoEntryResponseBuilder()

    public func build(message: RedisMessage): LibraryInfo {
        let keyValues = ResponseBuilderFactory.listOfKeyValueBuilder.build(message)
        var libName: ?String = None
        var engineName: ?String = None
        var libraryCode: ?String = None
        var functions: ArrayList<HashMap<String, ?Any>> = ArrayList<HashMap<String, ?Any>>()
        for (kv in keyValues) {
            let key = ResponseBuilderFactory.stringBuilder.build(kv.getKey())
            match (key) {
                case "library_name" => libName = ResponseBuilderFactory.stringBuilder.build(kv.getValue())
                case "engine" => engineName = ResponseBuilderFactory.stringBuilder.build(kv.getValue())
                case "functions" =>
                    if (let Some(v) <- (kv.getValue() as ArraysRedisMessage)) {
                        if (let Some(v) <- v.getValue()) {
                            for (vv in v) {
                                functions.add(ResponseBuilderFactory.mapOfNillableAnyBuilder.build(vv))
                            }
                        }
                    }
                case "library_code" => libraryCode = ResponseBuilderFactory.stringBuilder.build(kv.getValue())
                case _ => {=>}
            }
        }
        return LibraryInfo(libName, engineName, functions, libraryCode)
    }
}

public class FunctionStatsEntryResponseBuilder <: ResponseBuilder<FunctionStats> {
    public static let INSTANCE = FunctionStatsEntryResponseBuilder()

    public func build(message: RedisMessage): FunctionStats {
        let keyValues = ResponseBuilderFactory.listOfKeyValueBuilder.build(message)
        var runningScriptMap: HashMap<String, Any> = HashMap<String, Any>()
        var enginesMap = HashMap<String, HashMap<String, Any>>()
        for (kv in keyValues) {
            let key = ResponseBuilderFactory.stringBuilder.build(kv.getKey())
            match (key) {
                case "running_script" => runningScriptMap = MapResponseBuilder.INSTANCE.build(kv.getValue())
                case "engines" =>
                    let keyValues = ResponseBuilderFactory.listOfKeyValueBuilder.build(kv.getValue())
                    for (kv in keyValues) {
                        let key = ResponseBuilderFactory.stringBuilder.build(kv.getKey())
                        let value = MapResponseBuilder.INSTANCE.build(kv.getValue())
                        enginesMap.add(key, value)
                    }
                case _ => {=>}
            }
        }
        return FunctionStats(runningScriptMap, enginesMap)
    }
}

public class MapResponseBuilder <: ResponseBuilder<HashMap<String, Any>> {
    public static let INSTANCE = MapResponseBuilder()
    public func build(message: RedisMessage): HashMap<String, Any> {
        if (let Some(message) <- (message as NullRedisMessage)) {
            return HashMap<String, Any>()
        } else if (let Some(message) <- (message as BulkStringRedisMessage)) {
            if (let None <- message.getStringValue()) {
                return HashMap<String, Any>()
            }
        }
        let keyValues = ResponseBuilderFactory.listOfKeyValueBuilder.build(message)
        let results = HashMap<String, Any>()
        for (keyValue in keyValues) {
            let key = ResponseBuilderFactory.stringBuilder.build(keyValue.getKey())
            let anyResult = ListOfAnyResponseBuilder.buildToAny(keyValue.getValue())
            results.add(key, anyResult)
        }
        return results
    }
}
