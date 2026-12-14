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

public class HashCommandsBuilderImpl <: HashCommandsBuilder {
    public func hset(key: String, field: String, value: String): ParameterizedRedisCommand<Int64> {
        let commandArgs = CommandArgs().key(key).add(field).add(value)
        let command = ParameterizedRedisCommand<Int64>(
            CommandType.HSET,
            commandArgs,
            ResponseBuilderFactory.integerBuilder
        )
        return command
    }

    public func hset(key: String, hash: Map<String, String>): ParameterizedRedisCommand<Int64> {
        let commandArgs = CommandArgs()
        commandArgs.key(key)

        for ((field, value) in hash) {
            commandArgs.add(field).add(value)
        }

        let command = ParameterizedRedisCommand<Int64>(
            CommandType.HSET,
            commandArgs,
            ResponseBuilderFactory.integerBuilder
        )
        return command
    }

    public func hget(key: String, field: String): ParameterizedRedisCommand<?String> {
        let commandArgs = CommandArgs().key(key).add(field)
        let command = ParameterizedRedisCommand<?String>(
            CommandType.HGET,
            commandArgs,
            ResponseBuilderFactory.nillableStringBuilder
        )
        return command
    }

    public func hsetnx(key: String, field: String, value: String): ParameterizedRedisCommand<Int64> {
        let commandArgs = CommandArgs().key(key).add(field).add(value)
        let command = ParameterizedRedisCommand<Int64>(
            CommandType.HSETNX,
            commandArgs,
            ResponseBuilderFactory.integerBuilder
        )
        return command
    }

    public func hmset(key: String, hash: Map<String, String>): ParameterizedRedisCommand<String> {
        let commandArgs = CommandArgs()
        commandArgs.key(key)

        for ((field, value) in hash) {
            commandArgs.add(field).add(value)
        }

        let command = ParameterizedRedisCommand<String>(
            CommandType.HMSET,
            commandArgs,
            ResponseBuilderFactory.stringBuilder
        )
        return command
    }

    public func hmget(key: String, fields: Array<String>): ParameterizedRedisCommand<ArrayList<?String>> {
        let commandArgs = CommandArgs()
        commandArgs.key(key)

        for (feild in fields) {
            commandArgs.add(feild)
        }

        let command = ParameterizedRedisCommand<ArrayList<?String>>(
            CommandType.HMGET,
            commandArgs,
            ResponseBuilderFactory.listOfNillableStringBuilder
        )
        return command
    }

    public func hincrBy(key: String, field: String, value: Int64): ParameterizedRedisCommand<Int64> {
        let commandArgs = CommandArgs().key(key).add(field).add(value)
        let command = ParameterizedRedisCommand<Int64>(
            CommandType.HINCRBY,
            commandArgs,
            ResponseBuilderFactory.integerBuilder
        )
        return command
    }

    public func hincrByFloat(key: String, field: String, value: Float64): ParameterizedRedisCommand<Float64> {
        let commandArgs = CommandArgs().key(key).add(field).add(value)
        let command = ParameterizedRedisCommand<Float64>(
            CommandType.HINCRBYFLOAT,
            commandArgs,
            ResponseBuilderFactory.doubleBuilder
        )
        return command
    }

    public func hexists(key: String, field: String): ParameterizedRedisCommand<Bool> {
        let commandArgs = CommandArgs().key(key).add(field)
        let command = ParameterizedRedisCommand<Bool>(
            CommandType.HEXISTS,
            commandArgs,
            ResponseBuilderFactory.boolBuilder
        )
        return command
    }

    public func hdel(key: String, fields: Array<String>): ParameterizedRedisCommand<Int64> {
        let commandArgs = CommandArgs()
        commandArgs.key(key)

        for (field in fields) {
            commandArgs.add(field)
        }

        let command = ParameterizedRedisCommand<Int64>(
            CommandType.HDEL,
            commandArgs,
            ResponseBuilderFactory.integerBuilder
        )
        return command
    }

    public func hlen(key: String): ParameterizedRedisCommand<Int64> {
        let commandArgs = CommandArgs().key(key)

        let command = ParameterizedRedisCommand<Int64>(
            CommandType.HLEN,
            commandArgs,
            ResponseBuilderFactory.integerBuilder
        )
        return command
    }

    public func hkeys(key: String): ParameterizedRedisCommand<HashSet<String>> {
        let commandArgs = CommandArgs().key(key)

        let command = ParameterizedRedisCommand<HashSet<String>>(
            CommandType.HKEYS,
            commandArgs,
            ResponseBuilderFactory.setOfStringBuilder
        )
        return command
    }

    public func hvals(key: String): ParameterizedRedisCommand<ArrayList<String>> {
        let commandArgs = CommandArgs().key(key)

        let command = ParameterizedRedisCommand<ArrayList<String>>(
            CommandType.HVALS,
            commandArgs,
            ResponseBuilderFactory.listOfStringBuilder
        )
        return command
    }

    public func hgetAll(key: String): ParameterizedRedisCommand<HashMap<String, String>> {
        let commandArgs = CommandArgs().key(key)

        let command = ParameterizedRedisCommand<HashMap<String, String>>(
            CommandType.HGETALL,
            commandArgs,
            ResponseBuilderFactory.stringToStringMapBuilder
        )
        return command
    }

    public func hrandfield(key: String): ParameterizedRedisCommand<?String> {
        let commandArgs = CommandArgs().key(key)

        let command = ParameterizedRedisCommand<?String>(
            CommandType.HRANDFIELD,
            commandArgs,
            ResponseBuilderFactory.nillableStringBuilder
        )
        return command
    }

    public func hrandfield(key: String, count: Int64): ParameterizedRedisCommand<ArrayList<String>> {
        let commandArgs = CommandArgs().key(key).add(count)

        let command = ParameterizedRedisCommand<ArrayList<String>>(
            CommandType.HRANDFIELD,
            commandArgs,
            ResponseBuilderFactory.listOfStringBuilder
        )
        return command
    }

    public func hrandfieldWithValues(key: String, count: Int64): ParameterizedRedisCommand<ArrayList<(String, String)>> {
        let commandArgs = CommandArgs().key(key).add(count).add(CommandKeyword.WITHVALUES)

        let command = ParameterizedRedisCommand<ArrayList<(String, String)>>(
            CommandType.HRANDFIELD,
            commandArgs,
            ResponseBuilderFactory.listOfStringTupleBuilder
        )
        return command
    }

    public func hscan(key: String, cursor: String): ParameterizedRedisCommand<(String, ArrayList<(String, String)>)> {
        let commandArgs = CommandArgs().key(key).add(cursor)
        let command = ParameterizedRedisCommand<(String, ArrayList<(String, String)>)>(
            CommandType.HSCAN,
            commandArgs,
            ResponseBuilderFactory.tupleOfStringAndStringPairListBuilder
        )
        return command
    }

    public func hscan(key: String, cursor: String, params: ScanParams): ParameterizedRedisCommand<(String, ArrayList<(String, 
        String)>)> {
        let commandArgs = CommandArgs().key(key).add(cursor)
        params.buildArgs(commandArgs)

        let command = ParameterizedRedisCommand<(String, ArrayList<(String, String)>)>(
            CommandType.HSCAN,
            commandArgs,
            ResponseBuilderFactory.tupleOfStringAndStringPairListBuilder
        )
        return command
    }

    public func hstrlen(key: String, field: String): ParameterizedRedisCommand<Int64> {
        let commandArgs = CommandArgs().key(key).add(field)

        let command = ParameterizedRedisCommand<Int64>(
            CommandType.HSTRLEN,
            commandArgs,
            ResponseBuilderFactory.integerBuilder
        )
        return command
    }
}
