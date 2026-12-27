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

package redis_sdk.client.commands.impl

import std.collection.ArrayList

public class JsonCommandsBuilderImpl <: JsonCommandsBuilder {
    public func jsonset(key: String, path: String, value: String): ParameterizedRedisCommand<String> {
        let commandArgs = CommandArgs().key(key).add(path).add(value)
        return ParameterizedRedisCommand<String>(
            CommandType.JSONSET,
            commandArgs,
            ResponseBuilderFactory.stringBuilder
        )
    }

    public func jsonset(key: String, path: String, value: String, params: JsonSetParams): ParameterizedRedisCommand<?String> {
        let commandArgs = CommandArgs().key(key).add(path).add(value)
        params.buildArgs(commandArgs)
        return ParameterizedRedisCommand<?String>(
            CommandType.JSONSET,
            commandArgs,
            ResponseBuilderFactory.nillableStringBuilder
        )
    }

    public func jsonmset(keyspathsvalues: Array<(String, String, String)>): ParameterizedRedisCommand<String> {
        let commandArgs = CommandArgs()
        for (tp in keyspathsvalues) {
            commandArgs.key(tp[0]).add(tp[1]).add(tp[2])
        }

        let command = ParameterizedRedisCommand<String>(
            CommandType.JSONMSET,
            commandArgs,
            ResponseBuilderFactory.stringBuilder
        )
        return command
    }

    public func jsonget(key: String): ParameterizedRedisCommand<?String> {
        let commandArgs = CommandArgs().key(key)
        return ParameterizedRedisCommand<?String>(
            CommandType.JSONGET,
            commandArgs,
            ResponseBuilderFactory.nillableStringBuilder
        )
    }

    public func jsonget(key: String, path: String): ParameterizedRedisCommand<?String> {
        let commandArgs = CommandArgs().key(key).add(path)
        return ParameterizedRedisCommand<?String>(
            CommandType.JSONGET,
            commandArgs,
            ResponseBuilderFactory.nillableStringBuilder
        )
    }

    public func jsonget(key: String, path: String, params: JsonGetParams): ParameterizedRedisCommand<?String> {
        let commandArgs = CommandArgs().key(key).add(path)
        params.buildArgs(commandArgs)
        return ParameterizedRedisCommand<?String>(
            CommandType.JSONGET,
            commandArgs,
            ResponseBuilderFactory.nillableStringBuilder
        )
    }

    public func jsonmget(keys: Array<String>, path: String): ParameterizedRedisCommand<ArrayList<?String>> {
        let commandArgs = CommandArgs()
        for (key in keys) {
            commandArgs.key(key)
        }
        commandArgs.add(path)
        return ParameterizedRedisCommand<ArrayList<?String>>(
            CommandType.JSONMGET,
            commandArgs,
            ResponseBuilderFactory.listOfNillableStringBuilder
        )
    }

    public func jsonArrAppend(key: String, path: String, values: Array<String>): ParameterizedRedisCommand<ArrayList<?Int64>> {
        let commandArgs = CommandArgs().key(key).add(path)
        for (value in values) {
            commandArgs.add(value)
        }

        return ParameterizedRedisCommand<ArrayList<?Int64>>(
            CommandType.JSONARRAPPEND,
            commandArgs,
            ResponseBuilderFactory.listOfNillableIntegerBuilder
        )
    }

    public func jsonArrIndex(key: String, path: String, value: String): ParameterizedRedisCommand<ArrayList<?Int64>> {
        let commandArgs = CommandArgs().key(key).add(path).add(value)
        return ParameterizedRedisCommand<ArrayList<?Int64>>(
            CommandType.JSONARRINDEX,
            commandArgs,
            ResponseBuilderFactory.listOfNillableIntegerBuilder
        )
    }

    public func jsonArrIndex(key: String, path: String, value: String, start: Int64): ParameterizedRedisCommand<ArrayList<?Int64>> {
        let commandArgs = CommandArgs().key(key).add(path).add(value).add(start)
        return ParameterizedRedisCommand<ArrayList<?Int64>>(
            CommandType.JSONARRINDEX,
            commandArgs,
            ResponseBuilderFactory.listOfNillableIntegerBuilder
        )
    }

    public func jsonArrIndex(key: String, path: String, value: String, start: Int64, end: Int64): ParameterizedRedisCommand<ArrayList<?Int64>> {
        let commandArgs = CommandArgs().key(key).add(path).add(value).add(start).add(end)
        return ParameterizedRedisCommand<ArrayList<?Int64>>(
            CommandType.JSONARRINDEX,
            commandArgs,
            ResponseBuilderFactory.listOfNillableIntegerBuilder
        )
    }

    public func jsonArrInsert(key: String, path: String, index: Int64, values: Array<String>): ParameterizedRedisCommand<ArrayList<?Int64>> {
        let commandArgs = CommandArgs().key(key).add(path).add(index)
        for (value in values) {
            commandArgs.add(value)
        }
        return ParameterizedRedisCommand<ArrayList<?Int64>>(
            CommandType.JSONARRINSERT,
            commandArgs,
            ResponseBuilderFactory.listOfNillableIntegerBuilder
        )
    }

    public func jsonArrLen(key: String, path: String): ParameterizedRedisCommand<ArrayList<?Int64>> {
        let commandArgs = CommandArgs().key(key).add(path)
        return ParameterizedRedisCommand<ArrayList<?Int64>>(
            CommandType.JSONARRLEN,
            commandArgs,
            ResponseBuilderFactory.listOfNillableIntegerBuilder
        )
    }

    public func jsonArrPop(key: String, path: String): ParameterizedRedisCommand<ArrayList<?String>> {
        let commandArgs = CommandArgs().key(key).add(path)
        return ParameterizedRedisCommand<ArrayList<?String>>(
            CommandType.JSONARRPOP,
            commandArgs,
            ResponseBuilderFactory.listOfNillableStringBuilder
        )
    }

    public func jsonArrPop(key: String, path: String, index: Int64): ParameterizedRedisCommand<ArrayList<?String>> {
        let commandArgs = CommandArgs().key(key).add(path).add(index)
        return ParameterizedRedisCommand<ArrayList<?String>>(
            CommandType.JSONARRPOP,
            commandArgs,
            ResponseBuilderFactory.listOfNillableStringBuilder
        )
    }

    public func jsonArrTrim(key: String, path: String, start: Int64, stop: Int64): ParameterizedRedisCommand<ArrayList<?Int64>> {
        let commandArgs = CommandArgs().key(key).add(path).add(start).add(stop)
        return ParameterizedRedisCommand<ArrayList<?Int64>>(
            CommandType.JSONARRTRIM,
            commandArgs,
            ResponseBuilderFactory.listOfNillableIntegerBuilder
        )
    }

    public func jsonClear(key: String, path: String): ParameterizedRedisCommand<Int64> {
        let CommandArgs = CommandArgs().key(key).add(path)
        return ParameterizedRedisCommand<Int64>(
            CommandType.JSONCLEAR,
            CommandArgs,
            ResponseBuilderFactory.integerBuilder
        )
    }

    public func jsonDebug(key: String, path: String, params: JsonDebugParams): ParameterizedRedisCommand<ArrayList<Int64>> {
        let commandArgs = CommandArgs()
        params.buildArgs(commandArgs)
        commandArgs.key(key).add(path)
        return ParameterizedRedisCommand<ArrayList<Int64>>(
            CommandType.JSONDEBUG,
            commandArgs,
            ResponseBuilderFactory.listOfIntegerBuilder
        )
    }

    public func jsonDel(key: String, path: String): ParameterizedRedisCommand<Int64> {
        let commandArgs = CommandArgs().key(key).add(path)
        return ParameterizedRedisCommand<Int64>(
            CommandType.JSONDEL,
            commandArgs,
            ResponseBuilderFactory.integerBuilder
        )
    }

    public func jsonMerge(key: String, path: String, value: String): ParameterizedRedisCommand<String> {
        let commandArgs = CommandArgs().key(key).add(path).add(value)
        return ParameterizedRedisCommand<String>(
            CommandType.JSONMERGE,
            commandArgs,
            ResponseBuilderFactory.stringBuilder
        )
    }

    public func jsonNumIncrBy(key: String, path: String, value: Int64): ParameterizedRedisCommand<ArrayList<?Int64>> {
        let commandArgs = CommandArgs().key(key).add(path).add(value)
        return ParameterizedRedisCommand<ArrayList<?Int64>>(
            CommandType.JSONNUMINCRBY,
            commandArgs,
            ResponseBuilderFactory.listOfNillableIntegerBuilder
        )
    }

    public func jsonNumIncrBy(key: String, path: String, value: Float64): ParameterizedRedisCommand<ArrayList<?Float64>> {
        let commandArgs = CommandArgs().key(key).add(path).add(value)
        return ParameterizedRedisCommand<ArrayList<?Float64>>(
            CommandType.JSONNUMINCRBY,
            commandArgs,
            ResponseBuilderFactory.listOfNillableDoubleBuilder
        )
    }

    public func jsonNumMultBy(key: String, path: String, value: Int64): ParameterizedRedisCommand<ArrayList<?Int64>> {
        let commandArgs = CommandArgs().key(key).add(path).add(value)
        return ParameterizedRedisCommand<ArrayList<?Int64>>(
            CommandType.JSONNUMMULTBY,
            commandArgs,
            ResponseBuilderFactory.listOfNillableIntegerBuilder
        )
    }

    public func jsonNumMultBy(key: String, path: String, value: Float64): ParameterizedRedisCommand<ArrayList<?Float64>> {
        let commandArgs = CommandArgs().key(key).add(path).add(value)
        return ParameterizedRedisCommand<ArrayList<?Float64>>(
            CommandType.JSONNUMMULTBY,
            commandArgs,
            ResponseBuilderFactory.listOfNillableDoubleBuilder
        )
    }

    public func jsonObjKeys(key: String): ParameterizedRedisCommand<ArrayList<String>> {
        let commandArgs = CommandArgs().key(key)
        return ParameterizedRedisCommand<ArrayList<String>>(
            CommandType.JSONOBJKEYS,
            commandArgs,
            ResponseBuilderFactory.listOfStringBuilder
        )
    }

    public func jsonObjKeys(key: String, path: String): ParameterizedRedisCommand<ArrayList<?ArrayList<String>>> {
        let commandArgs = CommandArgs().key(key).add(path)
        return ParameterizedRedisCommand<ArrayList<?ArrayList<String>>>(
            CommandType.JSONOBJKEYS,
            commandArgs,
            InnerNillable2DMatrixBuilder<String>()
        )
    }

    public func jsonObjLen(key: String): ParameterizedRedisCommand<?Int64> {
        let commandArgs = CommandArgs().key(key)
        return ParameterizedRedisCommand<?Int64>(
            CommandType.JSONOBJLEN,
            commandArgs,
            ResponseBuilderFactory.nillableIntegerBuilder
        )
    }

    public func jsonObjLen(key: String, path: String): ParameterizedRedisCommand<ArrayList<?Int64>> {
        let commandArgs = CommandArgs().key(key).add(path)
        return ParameterizedRedisCommand<ArrayList<?Int64>>(
            CommandType.JSONOBJLEN,
            commandArgs,
            ResponseBuilderFactory.listOfNillableIntegerBuilder
        )
    }

    public func jsonStrAppend(key: String, path: String, value: String): ParameterizedRedisCommand<ArrayList<?Int64>> {
        let commandArgs = CommandArgs().key(key).add(path).add(value)
        return ParameterizedRedisCommand<ArrayList<?Int64>>(
            CommandType.JSONSTRAPPEND,
            commandArgs,
            ResponseBuilderFactory.listOfNillableIntegerBuilder
        )
    }

    public func jsonStrLen(key: String, path: String): ParameterizedRedisCommand<ArrayList<?Int64>> {
        let commandArgs = CommandArgs().key(key).add(path)
        return ParameterizedRedisCommand<ArrayList<?Int64>>(
            CommandType.JSONSTRLEN,
            commandArgs,
            ResponseBuilderFactory.listOfNillableIntegerBuilder
        )
    }

    public func jsonToggle(key: String, path: String): ParameterizedRedisCommand<ArrayList<?Int64>> {
        let commandArgs = CommandArgs().key(key).add(path)
        return ParameterizedRedisCommand<ArrayList<?Int64>>(
            CommandType.JSONTOGGLE,
            commandArgs,
            ResponseBuilderFactory.listOfNillableIntegerBuilder
        )
    }

    public func jsonType(key: String, path: String): ParameterizedRedisCommand<ArrayList<?ArrayList<String>>> {
        let commandArgs = CommandArgs().key(key).add(path)
        return ParameterizedRedisCommand<ArrayList<?ArrayList<String>>>(
            CommandType.JSONTYPE,
            commandArgs,
            InnerNillable2DMatrixBuilder<String>()
        )
    }

    public func jsonResp(key: String, path: String): ParameterizedRedisCommand<String> {
        let commandArgs = CommandArgs().key(key).add(path)
        return ParameterizedRedisCommand<String>(
            CommandType.JSONRESP,
            commandArgs,
            ResponseBuilderFactory.jsonRespBuilder
        )
    }

    public func jsonResp(key: String): ParameterizedRedisCommand<String> {
        let commandArgs = CommandArgs().key(key)
        return ParameterizedRedisCommand<String>(
            CommandType.JSONRESP,
            commandArgs,
            ResponseBuilderFactory.jsonRespBuilder
        )
    }
}
