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

public class SetCommandsBuilderImpl <: SetCommandsBuilder {
    public func sadd(key: String, member: Array<String>): ParameterizedRedisCommand<Int64> {
        let commandArgs = CommandArgs().key(key)
        for (value in member) {
            commandArgs.add(value)
        }

        return ParameterizedRedisCommand<Int64>(
            CommandType.SADD,
            commandArgs,
            ResponseBuilderFactory.integerBuilder
        )
    }

    public func scard(key: String): ParameterizedRedisCommand<Int64> {
        let commandArgs = CommandArgs().key(key)

        return ParameterizedRedisCommand<Int64>(
            CommandType.SCARD,
            commandArgs,
            ResponseBuilderFactory.integerBuilder
        )
    }

    public func sdiff(keys: Array<String>): ParameterizedRedisCommand<HashSet<String>> {
        let commandArgs = CommandArgs().key(keys)

        return ParameterizedRedisCommand<HashSet<String>>(
            CommandType.SDIFF,
            commandArgs,
            ResponseBuilderFactory.setOfStringBuilder
        )
    }

    public func sdiffstore(destination: String, keys: Array<String>): ParameterizedRedisCommand<Int64> {
        let commandArgs = CommandArgs().key(destination).key(keys)

        return ParameterizedRedisCommand<Int64>(
            CommandType.SDIFFSTORE,
            commandArgs,
            ResponseBuilderFactory.integerBuilder
        )
    }

    public func sinter(keys: Array<String>): ParameterizedRedisCommand<HashSet<String>> {
        let commandArgs = CommandArgs().key(keys)

        return ParameterizedRedisCommand<HashSet<String>>(
            CommandType.SINTER,
            commandArgs,
            ResponseBuilderFactory.setOfStringBuilder
        )
    }

    public func sintercard(keys: Array<String>): ParameterizedRedisCommand<Int64> {
        let commandArgs = CommandArgs().add(keys.size).key(keys)

        return ParameterizedRedisCommand<Int64>(
            CommandType.SINTERCARD,
            commandArgs,
            ResponseBuilderFactory.integerBuilder
        )
    }

    public func sintercard(limit: Int64, keys: Array<String>): ParameterizedRedisCommand<Int64> {
        let commandArgs = CommandArgs().add(keys.size).key(keys).add(CommandKeyword.LIMIT).add(limit)

        return ParameterizedRedisCommand<Int64>(
            CommandType.SINTERCARD,
            commandArgs,
            ResponseBuilderFactory.integerBuilder
        )
    }

    public func sinterstore(destination: String, keys: Array<String>): ParameterizedRedisCommand<Int64> {
        let commandArgs = CommandArgs().key(destination).key(keys)

        return ParameterizedRedisCommand<Int64>(
            CommandType.SINTERSTORE,
            commandArgs,
            ResponseBuilderFactory.integerBuilder
        )
    }

    public func sismember(key: String, member: String): ParameterizedRedisCommand<Bool> {
        let commandArgs = CommandArgs().key(key).add(member)

        return ParameterizedRedisCommand<Bool>(
            CommandType.SISMEMBER,
            commandArgs,
            ResponseBuilderFactory.boolBuilder
        )
    }

    public func smembers(key: String): ParameterizedRedisCommand<HashSet<String>> {
        let commandArgs = CommandArgs().key(key)

        return ParameterizedRedisCommand<HashSet<String>>(
            CommandType.SMEMBERS,
            commandArgs,
            ResponseBuilderFactory.setOfStringBuilder
        )
    }

    public func smismember(key: String, member: Array<String>): ParameterizedRedisCommand<ArrayList<Bool>> {
        let commandArgs = CommandArgs().key(key)

        for (value in member) {
            commandArgs.add(StringArg(value))
        }

        return ParameterizedRedisCommand<ArrayList<Bool>>(
            CommandType.SMISMEMBER,
            commandArgs,
            ListOfBoolBuilder()
        )
    }

    public func smove(source: String, destination: String, member: String): ParameterizedRedisCommand<Bool> {
        let commandArgs = CommandArgs().key(source).key(destination).add(member)

        return ParameterizedRedisCommand<Bool>(
            CommandType.SMOVE,
            commandArgs,
            ResponseBuilderFactory.boolBuilder
        )
    }

    public func spop(key: String): ParameterizedRedisCommand<?String> {
        let commandArgs = CommandArgs().key(key)

        return ParameterizedRedisCommand<?String>(
            CommandType.SPOP,
            commandArgs,
            ResponseBuilderFactory.nillableStringBuilder
        )
    }

    public func spop(key: String, count: Int64): ParameterizedRedisCommand<HashSet<String>> {
        let commandArgs = CommandArgs().key(key).add(count)

        return ParameterizedRedisCommand<HashSet<String>>(
            CommandType.SPOP,
            commandArgs,
            ResponseBuilderFactory.setOfStringBuilder
        )
    }

    public func srandmember(key: String): ParameterizedRedisCommand<?String> {
        let commandArgs = CommandArgs().key(key)

        return ParameterizedRedisCommand<?String>(
            CommandType.SRANDMEMBER,
            commandArgs,
            ResponseBuilderFactory.nillableStringBuilder
        )
    }

    public func srandmember(key: String, count: Int64): ParameterizedRedisCommand<ArrayList<String>> {
        let commandArgs = CommandArgs().key(key).add(count)

        return ParameterizedRedisCommand<ArrayList<String>>(
            CommandType.SRANDMEMBER,
            commandArgs,
            ResponseBuilderFactory.listOfStringBuilder
        )
    }

    public func srem(key: String, member: Array<String>): ParameterizedRedisCommand<Int64> {
        let commandArgs = CommandArgs().key(key)
        for (value in member) {
            commandArgs.add(StringArg(value))
        }

        return ParameterizedRedisCommand<Int64>(
            CommandType.SREM,
            commandArgs,
            ResponseBuilderFactory.integerBuilder
        )
    }

    public func sunion(keys: Array<String>): ParameterizedRedisCommand<HashSet<String>> {
        let commandArgs = CommandArgs().key(keys)

        return ParameterizedRedisCommand<HashSet<String>>(
            CommandType.SUNION,
            commandArgs,
            ResponseBuilderFactory.setOfStringBuilder
        )
    }

    public func sunionstore(destination: String, keys: Array<String>): ParameterizedRedisCommand<Int64> {
        let commandArgs = CommandArgs().key(destination).key(keys)

        return ParameterizedRedisCommand<Int64>(
            CommandType.SUNIONSTORE,
            commandArgs,
            ResponseBuilderFactory.integerBuilder
        )
    }

    public func sscan(key: String, cursor: String): ParameterizedRedisCommand<(String, ArrayList<String>)> {
        let commandArgs = CommandArgs().key(key).add(cursor)

        return ParameterizedRedisCommand<(String, ArrayList<String>)>(
            CommandType.SSCAN,
            commandArgs,
            ResponseBuilderFactory.tupleOfStringAndListResponseBuilder
        )
    }

    public func sscan(key: String, cursor: String, params: ScanParams): ParameterizedRedisCommand<(String, ArrayList<String>)> {
        let commandArgs = CommandArgs().key(key).add(cursor)
        params.buildArgs(commandArgs)

        return ParameterizedRedisCommand<(String, ArrayList<String>)>(
            CommandType.SSCAN,
            commandArgs,
            ResponseBuilderFactory.tupleOfStringAndListResponseBuilder
        )
    }
}

public class ListOfBoolBuilder <: ResponseBuilder<ArrayList<Bool>> {
    public func build(message: RedisMessage): ArrayList<Bool> {
        let result = ArrayList<Bool>()
        if (let Some(message) <- (message as ArraysRedisMessage)) {
            if (message.isNull() || message.getSize() == 0) {
                return result
            }

            let children = message.getValue()
            if (let Some(children) <- children) {
                for (child in children) {
                    result.add(toBool(child))
                }
            }
            return result
        } else if (let Some(message) <- (message as ErrorRedisMessage)) {
            throw RedisException(message.getValue())
        }

        throw RedisException("Unsupported message type: ${message.getType()}")
    }

    private static func toBool(redisMessage: RedisMessage): Bool {
        if (let Some(integerMessage) <- (redisMessage as IntegerRedisMessage)) {
            match (integerMessage.getValue()) {
                case 0 => return false
                case 1 => return true
                case _ => throw RedisException("Invalid integer ${integerMessage.getValue()} for bool response")
            }
        } else if (let Some(boolMessage) <- (redisMessage as BooleanRedisMessage)) {
            return boolMessage.getValue()
        } else if (let Some(errorMesage) <- (redisMessage as ErrorRedisMessage)) {
            throw RedisException(errorMesage.getValue())
        }

        throw RedisException("Incompatible type, ${redisMessage.getType()} is not the expect type")
    }
}
