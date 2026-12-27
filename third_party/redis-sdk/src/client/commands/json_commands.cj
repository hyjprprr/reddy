/**
 * Copyright 2024 flipped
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

import std.collection.ArrayList

public interface JsonCommands {
    func jsonset(key: String, path: String, value: String): String
    func jsonset(key: String, path: String, value: String, params: JsonSetParams): ?String
    func jsonmset(keyspathsvalues: Array<(String, String, String)>): String
    func jsonget(key: String): ?String
    func jsonget(key: String, path: String): ?String
    func jsonget(key: String, path: String, params: JsonGetParams): ?String
    func jsonmget(keys: Array<String>, path: String): ArrayList<?String>
    func jsonArrAppend(key: String, path: String, values: Array<String>): ArrayList<?Int64>
    func jsonArrIndex(key: String, path: String, value: String): ArrayList<?Int64>
    func jsonArrIndex(key: String, path: String, value: String, start: Int64): ArrayList<?Int64>
    func jsonArrIndex(key: String, path: String, value: String, start: Int64, end: Int64): ArrayList<?Int64>
    func jsonArrInsert(key: String, path: String, index: Int64, values: Array<String>): ArrayList<?Int64>
    func jsonArrLen(key: String, path: String): ArrayList<?Int64>
    func jsonArrPop(key: String, path: String): ArrayList<?String>
    func jsonArrPop(key: String, path: String, index: Int64): ArrayList<?String>
    func jsonArrTrim(key: String, path: String, start: Int64, stop: Int64): ArrayList<?Int64>
    func jsonClear(key: String, path: String): Int64
    func jsonDebug(key: String, path: String, params: JsonDebugParams): ArrayList<Int64>
    func jsonDel(key: String, path: String): Int64
    func jsonMerge(key: String, path: String, value: String): String
    func jsonNumIncrBy(key: String, path: String, value: Int64): ArrayList<?Int64>
    func jsonNumIncrBy(key: String, path: String, value: Float64): ArrayList<?Float64>
    func jsonNumMultBy(key: String, path: String, value: Int64): ArrayList<?Int64>
    func jsonNumMultBy(key: String, path: String, value: Float64): ArrayList<?Float64>
    func jsonObjKeys(key: String): ArrayList<String>
    func jsonObjKeys(key: String, path: String): ArrayList<?ArrayList<String>>
    func jsonObjLen(key: String): ?Int64
    func jsonObjLen(key: String, path: String): ArrayList<?Int64>
    func jsonStrAppend(key: String, path: String, value: String): ArrayList<?Int64>
    func jsonStrLen(key: String, path: String): ArrayList<?Int64>
    func jsonToggle(key: String, path: String): ArrayList<?Int64>
    func jsonType(key: String, path: String): ArrayList<?ArrayList<String>>
    func jsonResp(key: String, path: String): String
    func jsonResp(key: String): String
}

public interface JsonCommandsBuilder {
    func jsonset(key: String, path: String, value: String): ParameterizedRedisCommand<String>
    func jsonset(key: String, path: String, value: String, params: JsonSetParams): ParameterizedRedisCommand<?String>
    func jsonget(key: String): ParameterizedRedisCommand<?String>
    func jsonget(key: String, path: String): ParameterizedRedisCommand<?String>
    func jsonget(key: String, path: String, params: JsonGetParams): ParameterizedRedisCommand<?String>
    func jsonmget(keys: Array<String>, path: String): ParameterizedRedisCommand<ArrayList<?String>>
    func jsonmset(keyspathsvalues: Array<(String, String, String)>): ParameterizedRedisCommand<String>
    func jsonArrAppend(key: String, path: String, values: Array<String>): ParameterizedRedisCommand<ArrayList<?Int64>>
    func jsonArrIndex(key: String, path: String, value: String): ParameterizedRedisCommand<ArrayList<?Int64>>
    func jsonArrIndex(key: String, path: String, value: String, start: Int64): ParameterizedRedisCommand<ArrayList<?Int64>>
    func jsonArrIndex(key: String, path: String, value: String, start: Int64, end: Int64): ParameterizedRedisCommand<ArrayList<?Int64>>
    func jsonArrInsert(key: String, path: String, index: Int64, values: Array<String>): ParameterizedRedisCommand<ArrayList<?Int64>>
    func jsonArrLen(key: String, path: String): ParameterizedRedisCommand<ArrayList<?Int64>>
    func jsonArrPop(key: String, path: String): ParameterizedRedisCommand<ArrayList<?String>>
    func jsonArrPop(key: String, path: String, index: Int64): ParameterizedRedisCommand<ArrayList<?String>>
    func jsonArrTrim(key: String, path: String, start: Int64, stop: Int64): ParameterizedRedisCommand<ArrayList<?Int64>>
    func jsonClear(key: String, path: String): ParameterizedRedisCommand<Int64>
    func jsonDebug(key: String, path: String, params: JsonDebugParams): ParameterizedRedisCommand<ArrayList<Int64>>
    func jsonDel(key: String, path: String): ParameterizedRedisCommand<Int64>
    func jsonMerge(key: String, path: String, value: String): ParameterizedRedisCommand<String>
    func jsonNumIncrBy(key: String, path: String, value: Int64): ParameterizedRedisCommand<ArrayList<?Int64>>
    func jsonNumIncrBy(key: String, path: String, value: Float64): ParameterizedRedisCommand<ArrayList<?Float64>>
    func jsonNumMultBy(key: String, path: String, value: Int64): ParameterizedRedisCommand<ArrayList<?Int64>>
    func jsonNumMultBy(key: String, path: String, value: Float64): ParameterizedRedisCommand<ArrayList<?Float64>>
    func jsonObjKeys(key: String): ParameterizedRedisCommand<ArrayList<String>>
    func jsonObjKeys(key: String, path: String): ParameterizedRedisCommand<ArrayList<?ArrayList<String>>>
    func jsonObjLen(key: String): ParameterizedRedisCommand<?Int64>
    func jsonObjLen(key: String, path: String): ParameterizedRedisCommand<ArrayList<?Int64>>
    func jsonStrAppend(key: String, path: String, value: String): ParameterizedRedisCommand<ArrayList<?Int64>>
    func jsonStrLen(key: String, path: String): ParameterizedRedisCommand<ArrayList<?Int64>>
    func jsonToggle(key: String, path: String): ParameterizedRedisCommand<ArrayList<?Int64>>
    func jsonType(key: String, path: String): ParameterizedRedisCommand<ArrayList<?ArrayList<String>>>
    func jsonResp(key: String, path: String): ParameterizedRedisCommand<String>
    func jsonResp(key: String): ParameterizedRedisCommand<String>
}

public class JsonSetParams <: CompositeArg {
    private var existance: ?CommandKeyword = None

    public func nx(): JsonSetParams {
        this.existance = CommandKeyword.NX
        return this;
    }

    public func xx(): JsonSetParams {
        this.existance = CommandKeyword.XX
        return this;
    }

    public func buildArgs(commandArgs: CommandArgs): Unit {
        if (let Some(existance) <- existance) {
            commandArgs.add(existance)
        }
    }
}

public class JsonGetParams <: CompositeArg {
    private var identVal: ?CommandArg = None
    private var newlineVal: ?CommandArg = None
    private var spaceVal: ?CommandArg = None

    public func ident(ident: String): JsonGetParams {
        this.identVal = StringArg(ident)
        return this
    }

    public func newline(newline: String): JsonGetParams {
        this.newlineVal = StringArg(newline)
        return this
    }

    public func space(space: String): JsonGetParams {
        this.spaceVal = StringArg(space)
        return this
    }

    public func buildArgs(commandArgs: CommandArgs): Unit {
        if (let Some(ident) <- identVal) {
            commandArgs.add(CommandKeyword.INDENT)
            commandArgs.add(ident)
        }

        if (let Some(newline) <- newlineVal) {
            commandArgs.add(CommandKeyword.NEWLINE)
            commandArgs.add(newline)
        }

        if (let Some(space) <- spaceVal) {
            commandArgs.add(CommandKeyword.SPACE)
            commandArgs.add(space)
        }
    }
}

public class JsonDebugParams <: CompositeArg {
    private var memoryVal: ?CommandKeyword = None

    public func MEMORY(): JsonDebugParams {
        this.memoryVal = CommandKeyword.MEMORY
        return this;
    }

    public func buildArgs(commandArgs: CommandArgs): Unit {
        if (let Some(memoryVal) <- memoryVal) {
            commandArgs.add(memoryVal)
        }
    }
}
