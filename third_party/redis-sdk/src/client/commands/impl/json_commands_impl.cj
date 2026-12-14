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

import redis_sdk.client.api.CommandExecutor
import std.collection.ArrayList

public class JsonCommandsImpl <: BaseCommand & JsonCommands {
    public init(commandExecutor: CommandExecutor) {
        super(commandExecutor)
    }

    public func jsonset(key: String, path: String, value: String): String {
        let command = RedisCommandBuilder.jsonset(key, path, value)
        return executeCommand<String>(command)
    }

    public func jsonset(key: String, path: String, value: String, params: JsonSetParams): ?String {
        let command = RedisCommandBuilder.jsonset(key, path, value, params)
        return executeCommand<?String>(command)
    }

    public func jsonmset(keyspathsvalues: Array<(String, String, String)>): String {
        let command = RedisCommandBuilder.jsonmset(keyspathsvalues)
        return executeCommand<String>(command)
    }

    public func jsonget(key: String): ?String {
        let command = RedisCommandBuilder.jsonget(key)
        return executeCommand<?String>(command)
    }

    public func jsonget(key: String, path: String): ?String {
        let command = RedisCommandBuilder.jsonget(key, path)
        return executeCommand<?String>(command)
    }

    public func jsonget(key: String, path: String, params: JsonGetParams): ?String {
        let command = RedisCommandBuilder.jsonget(key, path, params)
        return executeCommand<?String>(command)
    }

    public func jsonmget(keys: Array<String>, path: String): ArrayList<?String> {
        let command = RedisCommandBuilder.jsonmget(keys, path)
        return executeCommand<ArrayList<?String>>(command)
    }

    public func jsonArrAppend(key: String, path: String, values: Array<String>): ArrayList<?Int64> {
        let command = RedisCommandBuilder.jsonArrAppend(key, path, values)
        return executeCommand<ArrayList<?Int64>>(command)
    }

    public func jsonArrIndex(key: String, path: String, value: String): ArrayList<?Int64> {
        let command = RedisCommandBuilder.jsonArrIndex(key, path, value)
        return executeCommand<ArrayList<?Int64>>(command)
    }

    public func jsonArrIndex(key: String, path: String, value: String, start: Int64): ArrayList<?Int64> {
        let command = RedisCommandBuilder.jsonArrIndex(key, path, value, start)
        return executeCommand<ArrayList<?Int64>>(command)
    }

    public func jsonArrIndex(key: String, path: String, value: String, start: Int64, end: Int64): ArrayList<?Int64> {
        let command = RedisCommandBuilder.jsonArrIndex(key, path, value, start, end)
        return executeCommand<ArrayList<?Int64>>(command)
    }

    public func jsonArrInsert(key: String, path: String, index: Int64, values: Array<String>): ArrayList<?Int64> {
        let command = RedisCommandBuilder.jsonArrInsert(key, path, index, values)
        return executeCommand<ArrayList<?Int64>>(command)
    }

    public func jsonArrLen(key: String, path: String): ArrayList<?Int64> {
        let command = RedisCommandBuilder.jsonArrLen(key, path)
        return executeCommand<ArrayList<?Int64>>(command)
    }

    public func jsonArrPop(key: String, path: String): ArrayList<?String> {
        let command = RedisCommandBuilder.jsonArrPop(key, path)
        return executeCommand<ArrayList<?String>>(command)
    }

    public func jsonArrPop(key: String, path: String, index: Int64): ArrayList<?String> {
        let command = RedisCommandBuilder.jsonArrPop(key, path, index)
        return executeCommand<ArrayList<?String>>(command)
    }

    public func jsonArrTrim(key: String, path: String, start: Int64, stop: Int64): ArrayList<?Int64> {
        let command = RedisCommandBuilder.jsonArrTrim(key, path, start, stop)
        return executeCommand<ArrayList<?Int64>>(command)
    }

    public func jsonClear(key: String, path: String): Int64 {
        let command = RedisCommandBuilder.jsonClear(key, path)
        return executeCommand<Int64>(command)
    }

    public func jsonDebug(key: String, path: String, params: JsonDebugParams): ArrayList<Int64> {
        let command = RedisCommandBuilder.jsonDebug(key, path, params)
        return executeCommand<ArrayList<Int64>>(command)
    }

    public func jsonDel(key: String, path: String): Int64 {
        let command = RedisCommandBuilder.jsonDel(key, path)
        return executeCommand<Int64>(command)
    }

    public func jsonMerge(key: String, path: String, value: String): String {
        let command = RedisCommandBuilder.jsonMerge(key, path, value)
        return executeCommand<String>(command)
    }

    public func jsonNumIncrBy(key: String, path: String, value: Int64): ArrayList<?Int64> {
        let command = RedisCommandBuilder.jsonNumIncrBy(key, path, value)
        return executeCommand<ArrayList<?Int64>>(command)
    }

    public func jsonNumIncrBy(key: String, path: String, value: Float64): ArrayList<?Float64> {
        let command = RedisCommandBuilder.jsonNumIncrBy(key, path, value)
        return executeCommand<ArrayList<?Float64>>(command)
    }

    public func jsonNumMultBy(key: String, path: String, value: Int64): ArrayList<?Int64> {
        let command = RedisCommandBuilder.jsonNumMultBy(key, path, value)
        return executeCommand<ArrayList<?Int64>>(command)
    }

    public func jsonNumMultBy(key: String, path: String, value: Float64): ArrayList<?Float64> {
        let command = RedisCommandBuilder.jsonNumMultBy(key, path, value)
        return executeCommand<ArrayList<?Float64>>(command)
    }

    public func jsonObjKeys(key: String): ArrayList<String> {
        let command = RedisCommandBuilder.jsonObjKeys(key)
        return executeCommand<ArrayList<String>>(command)
    }

    public func jsonObjKeys(key: String, path: String): ArrayList<?ArrayList<String>> {
        let command = RedisCommandBuilder.jsonObjKeys(key, path)
        return executeCommand<ArrayList<?ArrayList<String>>>(command)
    }

    public func jsonObjLen(key: String): ?Int64 {
        let command = RedisCommandBuilder.jsonObjLen(key)
        return executeCommand<?Int64>(command)
    }

    public func jsonObjLen(key: String, path: String): ArrayList<?Int64> {
        let command = RedisCommandBuilder.jsonObjLen(key, path)
        return executeCommand<ArrayList<?Int64>>(command)
    }

    public func jsonStrAppend(key: String, path: String, value: String): ArrayList<?Int64> {
        let command = RedisCommandBuilder.jsonStrAppend(key, path, value)
        return executeCommand<ArrayList<?Int64>>(command)
    }

    public func jsonStrLen(key: String, path: String): ArrayList<?Int64> {
        let command = RedisCommandBuilder.jsonStrLen(key, path)
        return executeCommand<ArrayList<?Int64>>(command)
    }

    public func jsonToggle(key: String, path: String): ArrayList<?Int64> {
        let command = RedisCommandBuilder.jsonToggle(key, path)
        return executeCommand<ArrayList<?Int64>>(command)
    }

    public func jsonType(key: String, path: String): ArrayList<?ArrayList<String>> {
        let command = RedisCommandBuilder.jsonType(key, path)
        return executeCommand<ArrayList<?ArrayList<String>>>(command)
    }

    public func jsonResp(key: String, path: String): String {
        let command = RedisCommandBuilder.jsonResp(key, path)
        return executeCommand<String>(command)
    }

    public func jsonResp(key: String): String {
        let command = RedisCommandBuilder.jsonResp(key)
        return executeCommand<String>(command)
    }
}
