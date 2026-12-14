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

public class ListCommandsBuilderImpl <: ListCommandsBuilder {
    public func blmove(
        source: String,
        destination: String,
        fromDir: ListDirection,
        toDir: ListDirection,
        timeout: Float64
    ): ParameterizedRedisCommand<?String> {
        let commandArgs = CommandArgs().key(source).key(destination)
        fromDir.buildArgs(commandArgs)
        toDir.buildArgs(commandArgs)
        commandArgs.add(timeout)
        return ParameterizedRedisCommand<?String>(
            CommandType.BLMOVE,
            commandArgs,
            ResponseBuilderFactory.nillableStringBuilder
        )
    }

    public func blmpop(timeout: Float64, direction: ListDirection, keys: Array<String>): ParameterizedRedisCommand<?(String, 
        ArrayList<String>)> {
        let commandArgs = CommandArgs().add(timeout).add(keys.size).key(keys)
        return ParameterizedRedisCommand<?(String, ArrayList<String>)>(
            CommandType.BLMPOP,
            commandArgs,
            direction,
            ResponseBuilderFactory.nillableTupleOfStringAndListResponseBuilder
        )
    }

    public func blmpop(timeout: Float64, direction: ListDirection, count: Int64, keys: Array<String>): ParameterizedRedisCommand<?(String, 
        ArrayList<String>)> {
        let commandArgs = CommandArgs().add(timeout).add(keys.size).key(keys)
        direction.buildArgs(commandArgs)
        commandArgs.add(CommandKeyword.COUNT).add(count)
        return ParameterizedRedisCommand<?(String, ArrayList<String>)>(
            CommandType.BLMPOP,
            commandArgs,
            ResponseBuilderFactory.nillableTupleOfStringAndListResponseBuilder
        )
    }

    public func blpop(timeout: Int64, keys: Array<String>): ParameterizedRedisCommand<?(String, String)> {
        let commandArgs = CommandArgs().key(keys)
        commandArgs.add(timeout)

        return ParameterizedRedisCommand<?(String, String)>(
            CommandType.BLPOP,
            commandArgs,
            ResponseBuilderFactory.nillableStringTupleBuilder
        )
    }

    public func blpop(timeout: Float64, keys: Array<String>): ParameterizedRedisCommand<?(String, String)> {
        let commandArgs = CommandArgs().key(keys)
        commandArgs.add(timeout)

        return ParameterizedRedisCommand<?(String, String)>(
            CommandType.BLPOP,
            commandArgs,
            ResponseBuilderFactory.nillableStringTupleBuilder
        )
    }

    public func brpop(timeout: Int64, keys: Array<String>): ParameterizedRedisCommand<?(String, String)> {
        let commandArgs = CommandArgs().key(keys)
        commandArgs.add(timeout)

        return ParameterizedRedisCommand<?(String, String)>(
            CommandType.BRPOP,
            commandArgs,
            ResponseBuilderFactory.nillableStringTupleBuilder
        )
    }

    public func brpop(timeout: Float64, keys: Array<String>): ParameterizedRedisCommand<?(String, String)> {
        let commandArgs = CommandArgs().key(keys)
        commandArgs.add(timeout)

        return ParameterizedRedisCommand<?(String, String)>(
            CommandType.BRPOP,
            commandArgs,
            ResponseBuilderFactory.nillableStringTupleBuilder
        )
    }

    public func brpoplpush(source: String, destination: String, timeout: Int64): ParameterizedRedisCommand<?String> {
        let commandArgs = CommandArgs().key(source).key(destination).add(IntegerArg(timeout))

        return ParameterizedRedisCommand<?String>(
            CommandType.BRPOPLPUSH,
            commandArgs,
            ResponseBuilderFactory.nillableStringBuilder
        )
    }

    public func lindex(key: String, index: Int64): ParameterizedRedisCommand<?String> {
        let commandArgs = CommandArgs().key(key).add(index)

        return ParameterizedRedisCommand<?String>(
            CommandType.LINDEX,
            commandArgs,
            ResponseBuilderFactory.nillableStringBuilder
        )
    }

    public func linsert(key: String, wherePos: ListPosition, pivot: String, value: String): ParameterizedRedisCommand<Int64> {
        let commandArgs = CommandArgs().key(key)
        wherePos.buildArgs(commandArgs)
        commandArgs.add(StringArg(pivot))
        commandArgs.add(StringArg(value))

        return ParameterizedRedisCommand<Int64>(
            CommandType.LINSERT,
            commandArgs,
            ResponseBuilderFactory.integerBuilder
        )
    }

    public func llen(key: String): ParameterizedRedisCommand<Int64> {
        let commandArgs = CommandArgs().key(key)
        return ParameterizedRedisCommand<Int64>(
            CommandType.LLEN,
            commandArgs,
            ResponseBuilderFactory.integerBuilder
        )
    }

    public func lmove(source: String, destination: String, fromDir: ListDirection, toDir: ListDirection): ParameterizedRedisCommand<?String> {
        let commandArgs = CommandArgs().key(source).key(destination)
        fromDir.buildArgs(commandArgs)
        toDir.buildArgs(commandArgs)
        return ParameterizedRedisCommand<?String>(
            CommandType.LMOVE,
            commandArgs,
            ResponseBuilderFactory.nillableStringBuilder
        )
    }

    public func lmpop(direction: ListDirection, keys: Array<String>): ParameterizedRedisCommand<?(String, ArrayList<String>)> {
        let commandArgs = CommandArgs().add(keys.size).key(keys)
        return ParameterizedRedisCommand<?(String, ArrayList<String>)>(
            CommandType.LMPOP,
            commandArgs,
            direction,
            ResponseBuilderFactory.nillableTupleOfStringAndListResponseBuilder
        )
    }

    public func lmpop(direction: ListDirection, count: Int64, keys: Array<String>): ParameterizedRedisCommand<?(String, 
        ArrayList<String>)> {
        let commandArgs = CommandArgs().add(keys.size).key(keys)
        direction.buildArgs(commandArgs)
        commandArgs.add(CommandKeyword.COUNT).add(count)
        return ParameterizedRedisCommand<?(String, ArrayList<String>)>(
            CommandType.LMPOP,
            commandArgs,
            ResponseBuilderFactory.nillableTupleOfStringAndListResponseBuilder
        )
    }

    public func lpop(key: String): ParameterizedRedisCommand<?String> {
        let commandArgs = CommandArgs().key(key)
        return ParameterizedRedisCommand<?String>(
            CommandType.LPOP,
            commandArgs,
            ResponseBuilderFactory.nillableStringBuilder
        )
    }

    public func lpop(key: String, count: Int64): ParameterizedRedisCommand<?ArrayList<String>> {
        let commandArgs = CommandArgs().key(key).add(IntegerArg(count))

        return ParameterizedRedisCommand<?ArrayList<String>>(
            CommandType.LPOP,
            commandArgs,
            ResponseBuilderFactory.nillableListOfStringBuilder
        )
    }

    public func lpos(key: String, value: String): ParameterizedRedisCommand<?Int64> {
        let commandArgs = CommandArgs().key(key).add(value)

        return ParameterizedRedisCommand<?Int64>(
            CommandType.LPOS,
            commandArgs,
            ResponseBuilderFactory.nillableIntegerBuilder
        )
    }

    public func lpos(key: String, value: String, args: LPosParams): ParameterizedRedisCommand<?Int64> {
        let commandArgs = CommandArgs().key(key).add(value)
        args.buildArgs(commandArgs)

        return ParameterizedRedisCommand<?Int64>(
            CommandType.LPOS,
            commandArgs,
            ResponseBuilderFactory.nillableIntegerBuilder
        )
    }

    public func lpos(key: String, value: String, args: LPosParams, count: Int64): ParameterizedRedisCommand<?ArrayList<Int64>> {
        let commandArgs = CommandArgs().key(key).add(value).add(CommandKeyword.COUNT).add(count)
        args.buildArgs(commandArgs)

        return ParameterizedRedisCommand<?ArrayList<Int64>>(
            CommandType.LPOS,
            commandArgs,
            ResponseBuilderFactory.nillableListOfIntegerBuilder
        )
    }

    public func lpush(key: String, values: Array<String>): ParameterizedRedisCommand<Int64> {
        let commandArgs = CommandArgs().key(key)
        for (value in values) {
            commandArgs.add(StringArg(value))
        }

        return ParameterizedRedisCommand<Int64>(
            CommandType.LPUSH,
            commandArgs,
            ResponseBuilderFactory.integerBuilder
        )
    }

    public func lpushx(key: String, values: Array<String>): ParameterizedRedisCommand<Int64> {
        let commandArgs = CommandArgs().key(key)
        for (value in values) {
            commandArgs.add(StringArg(value))
        }

        return ParameterizedRedisCommand<Int64>(
            CommandType.LPUSHX,
            commandArgs,
            ResponseBuilderFactory.integerBuilder
        )
    }

    public func lrange(key: String, start: Int64, stop: Int64): ParameterizedRedisCommand<ArrayList<String>> {
        let commandArgs = CommandArgs().key(key).add(start).add(stop)

        return ParameterizedRedisCommand<ArrayList<String>>(
            CommandType.LRANGE,
            commandArgs,
            ResponseBuilderFactory.listOfStringBuilder
        )
    }

    public func lrem(key: String, count: Int64, value: String): ParameterizedRedisCommand<Int64> {
        let commandArgs = CommandArgs().key(key).add(count).add(value)

        return ParameterizedRedisCommand<Int64>(
            CommandType.LREM,
            commandArgs,
            ResponseBuilderFactory.integerBuilder
        )
    }

    public func lset(key: String, index: Int64, value: String): ParameterizedRedisCommand<String> {
        let commandArgs = CommandArgs().key(key).add(index).add(value)
        return ParameterizedRedisCommand<String>(
            CommandType.LSET,
            commandArgs,
            ResponseBuilderFactory.stringBuilder
        )
    }

    public func ltrim(key: String, start: Int64, stop: Int64): ParameterizedRedisCommand<String> {
        let commandArgs = CommandArgs().key(key).add(start).add(stop)
        return ParameterizedRedisCommand<String>(
            CommandType.LTRIM,
            commandArgs,
            ResponseBuilderFactory.stringBuilder
        )
    }

    public func rpop(key: String): ParameterizedRedisCommand<?String> {
        let commandArgs = CommandArgs().key(key)
        return ParameterizedRedisCommand<?String>(
            CommandType.RPOP,
            commandArgs,
            ResponseBuilderFactory.nillableStringBuilder
        )
    }

    public func rpop(key: String, count: Int64): ParameterizedRedisCommand<?ArrayList<String>> {
        let commandArgs = CommandArgs().key(key).add(count)
        return ParameterizedRedisCommand<?ArrayList<String>>(
            CommandType.RPOP,
            commandArgs,
            ResponseBuilderFactory.nillableListOfStringBuilder
        )
    }

    public func rpoplpush(source: String, destination: String): ParameterizedRedisCommand<?String> {
        let commandArgs = CommandArgs().key(source).key(destination)
        return ParameterizedRedisCommand<?String>(
            CommandType.RPOPLPUSH,
            commandArgs,
            ResponseBuilderFactory.nillableStringBuilder
        )
    }

    public func rpush(key: String, values: Array<String>): ParameterizedRedisCommand<Int64> {
        let commandArgs = CommandArgs().key(key)
        for (value in values) {
            commandArgs.add(value)
        }

        return ParameterizedRedisCommand<Int64>(
            CommandType.RPUSH,
            commandArgs,
            ResponseBuilderFactory.integerBuilder
        )
    }

    public func rpushx(key: String, values: Array<String>): ParameterizedRedisCommand<Int64> {
        let commandArgs = CommandArgs().key(key)
        for (value in values) {
            commandArgs.add(value)
        }
        return ParameterizedRedisCommand<Int64>(
            CommandType.RPUSHX,
            commandArgs,
            ResponseBuilderFactory.integerBuilder
        )
    }
}
