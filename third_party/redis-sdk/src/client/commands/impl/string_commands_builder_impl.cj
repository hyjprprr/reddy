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

public class StringCommandsBuilderImpl <: StringCommandsBuilder {
    public func set(key: String, value: String): ParameterizedRedisCommand<String> {
        let commandArgs = CommandArgs().key(key).add(value)
        let command = ParameterizedRedisCommand<String>(
            CommandType.SET,
            commandArgs,
            ResponseBuilderFactory.stringBuilder
        )
        return command
    }

    public func set(key: String, value: String, params: SetParams): ParameterizedRedisCommand<?String> {
        let commandArgs = CommandArgs().key(key).add(value)
        let command = ParameterizedRedisCommand<?String>(
            CommandType.SET,
            commandArgs,
            params,
            ResponseBuilderFactory.nillableStringBuilder
        )
        return command
    }

    public func get(key: String): ParameterizedRedisCommand<?String> {
        let commandArgs = CommandArgs().key(key)
        let command = ParameterizedRedisCommand<?String>(
            CommandType.GET,
            commandArgs,
            ResponseBuilderFactory.nillableStringBuilder
        )
        return command
    }

    public func setGet(key: String, value: String): ParameterizedRedisCommand<?String> {
        let commandArgs = CommandArgs().key(key).add(value).add(CommandKeyword.GET)
        let command = ParameterizedRedisCommand<?String>(
            CommandType.SET,
            commandArgs,
            ResponseBuilderFactory.nillableStringBuilder
        )
        return command
    }

    public func setGet(key: String, value: String, params: SetParams): ParameterizedRedisCommand<?String> {
        let commandArgs = CommandArgs().key(key).add(value).add(CommandKeyword.GET)
        let command = ParameterizedRedisCommand<?String>(
            CommandType.SET,
            commandArgs,
            params,
            ResponseBuilderFactory.nillableStringBuilder
        )
        return command
    }

    public func getDel(key: String): ParameterizedRedisCommand<?String> {
        let commandArgs = CommandArgs().key(key)
        let command = ParameterizedRedisCommand<?String>(
            CommandType.GETDEL,
            commandArgs,
            ResponseBuilderFactory.nillableStringBuilder
        )
        return command
    }

    public func getEx(key: String, params: GetExParams): ParameterizedRedisCommand<?String> {
        let commandArgs = CommandArgs().key(key)
        let command = ParameterizedRedisCommand<?String>(
            CommandType.GETEX,
            commandArgs,
            params,
            ResponseBuilderFactory.nillableStringBuilder
        )
        return command
    }

    public func setrange(key: String, offset: Int64, value: String): ParameterizedRedisCommand<Int64> {
        let command = ParameterizedRedisCommand<Int64>(
            CommandType.SETRANGE,
            CommandArgs().key(key).add(offset).add(value),
            ResponseBuilderFactory.integerBuilder
        )
        return command
    }

    public func getrange(key: String, startOffset: Int64, endOffset: Int64): ParameterizedRedisCommand<?String> {
        let command = ParameterizedRedisCommand<?String>(
            CommandType.GETRANGE,
            CommandArgs().key(key).add(startOffset).add(endOffset),
            ResponseBuilderFactory.nillableStringBuilder
        )
        return command
    }

    public func getSet(key: String, value: String): ParameterizedRedisCommand<?String> {
        let command = ParameterizedRedisCommand<?String>(
            CommandType.GETSET,
            CommandArgs().key(key).add(value),
            ResponseBuilderFactory.nillableStringBuilder
        )
        return command
    }

    public func setnx(key: String, value: String): ParameterizedRedisCommand<Int64> {
        let command = ParameterizedRedisCommand<Int64>(
            CommandType.SETNX,
            CommandArgs().key(key).add(value),
            ResponseBuilderFactory.integerBuilder
        )
        return command
    }

    public func setex(key: String, seconds: Int64, value: String): ParameterizedRedisCommand<String> {
        let command = ParameterizedRedisCommand<String>(
            CommandType.SETEX,
            CommandArgs().key(key).add(seconds).add(value),
            ResponseBuilderFactory.stringBuilder
        )
        return command
    }

    public func psetex(key: String, milliseconds: Int64, value: String): ParameterizedRedisCommand<String> {
        let command = ParameterizedRedisCommand<String>(
            CommandType.PSETEX,
            CommandArgs().key(key).add(milliseconds).add(value),
            ResponseBuilderFactory.stringBuilder
        )
        return command
    }

    public func mget(keys: Array<String>): ParameterizedRedisCommand<Array<?String>> {
        let commandArgs = CommandArgs().key(keys)

        let command = ParameterizedRedisCommand<Array<?String>>(
            CommandType.MGET,
            commandArgs,
            ResponseBuilderFactory.arrayOfNillableStringBuilder
        )
        return command
    }

    public func mset(keysvalues: Array<String>): ParameterizedRedisCommand<String> {
        let commandArgs = CommandArgs()
        var index = 0
        while (index + 1 < keysvalues.size) {
            commandArgs.key(keysvalues[index]).add(keysvalues[index + 1])
            index += 2
        }

        let command = ParameterizedRedisCommand<String>(
            CommandType.MSET,
            commandArgs,
            ResponseBuilderFactory.stringBuilder
        )
        return command
    }

    public func msetnx(keysvalues: Array<String>): ParameterizedRedisCommand<Int64> {
        let commandArgs = CommandArgs()
        var index = 0
        while (index + 1 < keysvalues.size) {
            commandArgs.key(keysvalues[index]).add(keysvalues[index + 1])
            index += 2
        }
        let command = ParameterizedRedisCommand<Int64>(
            CommandType.MSETNX,
            commandArgs,
            ResponseBuilderFactory.integerBuilder
        )
        return command
    }

    public func incr(key: String): ParameterizedRedisCommand<Int64> {
        let command = ParameterizedRedisCommand<Int64>(
            CommandType.INCR,
            CommandArgs().key(key),
            ResponseBuilderFactory.integerBuilder
        )
        return command
    }

    public func incrBy(key: String, increment: Int64): ParameterizedRedisCommand<Int64> {
        let command = ParameterizedRedisCommand<Int64>(
            CommandType.INCRBY,
            CommandArgs().key(key).add(increment),
            ResponseBuilderFactory.integerBuilder
        )
        return command
    }

    public func incrByFloat(key: String, increment: Float64): ParameterizedRedisCommand<Float64> {
        let command = ParameterizedRedisCommand<Float64>(
            CommandType.INCRBYFLOAT,
            CommandArgs().key(key).add(increment),
            ResponseBuilderFactory.doubleBuilder
        )
        return command
    }

    public func decr(key: String): ParameterizedRedisCommand<Int64> {
        let command = ParameterizedRedisCommand<Int64>(
            CommandType.DECR,
            CommandArgs().key(key),
            ResponseBuilderFactory.integerBuilder
        )
        return command
    }

    public func decrBy(key: String, decrement: Int64): ParameterizedRedisCommand<Int64> {
        let command = ParameterizedRedisCommand<Int64>(
            CommandType.DECRBY,
            CommandArgs().key(key).add(decrement),
            ResponseBuilderFactory.integerBuilder
        )
        return command
    }

    public func append(key: String, value: String): ParameterizedRedisCommand<Int64> {
        let command = ParameterizedRedisCommand<Int64>(
            CommandType.APPEND,
            CommandArgs().key(key).add(value),
            ResponseBuilderFactory.integerBuilder
        )
        return command
    }

    public func substr(key: String, start: Int64, end: Int64): ParameterizedRedisCommand<?String> {
        let command = ParameterizedRedisCommand<?String>(
            CommandType.SUBSTR,
            CommandArgs().key(key).add(start).add(end),
            ResponseBuilderFactory.nillableStringBuilder
        )
        return command
    }

    public func strlen(key: String): ParameterizedRedisCommand<Int64> {
        let command = ParameterizedRedisCommand<Int64>(
            CommandType.STRLEN,
            CommandArgs().key(key),
            ResponseBuilderFactory.integerBuilder
        )
        return command
    }
}
