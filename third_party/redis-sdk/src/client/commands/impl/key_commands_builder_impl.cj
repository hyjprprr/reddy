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

public class KeyCommandsBuilderImpl <: KeyCommandsBuilder {
    public func exists(key: String): ParameterizedRedisCommand<Bool> {
        let commandArgs = CommandArgs().key(key)
        let command = ParameterizedRedisCommand<Bool>(
            CommandType.EXISTS,
            commandArgs,
            ResponseBuilderFactory.boolBuilder
        )
        return command
    }

    public func exists(keys: Array<String>): ParameterizedRedisCommand<Int64> {
        let commandArgs = CommandArgs()
        for (key in keys) {
            commandArgs.key(key)
        }

        let command = ParameterizedRedisCommand<Int64>(
            CommandType.EXISTS,
            commandArgs,
            ResponseBuilderFactory.integerBuilder
        )
        return command
    }

    public func persist(key: String): ParameterizedRedisCommand<Int64> {
        let commandArgs = CommandArgs().key(key)
        let command = ParameterizedRedisCommand<Int64>(
            CommandType.PERSIST,
            commandArgs,
            ResponseBuilderFactory.integerBuilder
        )
        return command
    }

    public func Type(key: String): ParameterizedRedisCommand<String> {
        let commandArgs = CommandArgs().key(key)
        let command = ParameterizedRedisCommand<String>(
            CommandType.TYPE,
            commandArgs,
            ResponseBuilderFactory.stringBuilder
        )
        return command
    }

    public func dump(key: String): ParameterizedRedisCommand<?Array<Byte>> {
        let commandArgs = CommandArgs().key(key)
        let command = ParameterizedRedisCommand<?Array<Byte>>(
            CommandType.DUMP,
            commandArgs,
            ResponseBuilderFactory.nillableByteArrayBuilder
        )
        return command
    }

    public func restore(key: String, ttl: Int64, serializedValue: Array<Byte>): ParameterizedRedisCommand<String> {
        let commandArgs = CommandArgs().key(key).add(ttl).add(serializedValue)
        let command = ParameterizedRedisCommand<String>(
            CommandType.RESTORE,
            commandArgs,
            ResponseBuilderFactory.stringBuilder
        )
        return command
    }

    public func restore(key: String, ttl: Int64, serializedValue: Array<Byte>, params: RestoreParams): ParameterizedRedisCommand<String> {
        let commandArgs = CommandArgs().key(key).add(ttl).add(serializedValue)
        params.buildArgs(commandArgs)

        let command = ParameterizedRedisCommand<String>(
            CommandType.RESTORE,
            commandArgs,
            ResponseBuilderFactory.stringBuilder
        )
        return command
    }

    public func expire(key: String, seconds: Int64): ParameterizedRedisCommand<Int64> {
        let commandArgs = CommandArgs().key(key).add(seconds)

        let command = ParameterizedRedisCommand<Int64>(
            CommandType.EXPIRE,
            commandArgs,
            ResponseBuilderFactory.integerBuilder
        )
        return command
    }

    public func expire(key: String, seconds: Int64, expiryOption: ExpiryOption): ParameterizedRedisCommand<Int64> {
        let commandArgs = CommandArgs().key(key).add(seconds)
        expiryOption.buildArgs(commandArgs)

        let command = ParameterizedRedisCommand<Int64>(
            CommandType.EXPIRE,
            commandArgs,
            ResponseBuilderFactory.integerBuilder
        )
        return command
    }

    public func pexpire(key: String, milliseconds: Int64): ParameterizedRedisCommand<Int64> {
        let commandArgs = CommandArgs().key(key).add(milliseconds)

        let command = ParameterizedRedisCommand<Int64>(
            CommandType.PEXPIRE,
            commandArgs,
            ResponseBuilderFactory.integerBuilder
        )
        return command
    }

    public func pexpire(key: String, milliseconds: Int64, expiryOption: ExpiryOption): ParameterizedRedisCommand<Int64> {
        let commandArgs = CommandArgs().key(key).add(milliseconds)
        expiryOption.buildArgs(commandArgs)

        let command = ParameterizedRedisCommand<Int64>(
            CommandType.PEXPIRE,
            commandArgs,
            ResponseBuilderFactory.integerBuilder
        )
        return command
    }

    public func expireTime(key: String): ParameterizedRedisCommand<Int64> {
        let commandArgs = CommandArgs().key(key)

        let command = ParameterizedRedisCommand<Int64>(
            CommandType.EXPIRETIME,
            commandArgs,
            ResponseBuilderFactory.integerBuilder
        )
        return command
    }

    public func pexpireTime(key: String): ParameterizedRedisCommand<Int64> {
        let commandArgs = CommandArgs().key(key)

        let command = ParameterizedRedisCommand<Int64>(
            CommandType.PEXPIRETIME,
            commandArgs,
            ResponseBuilderFactory.integerBuilder
        )
        return command
    }

    public func expireAt(key: String, unixTime: Int64): ParameterizedRedisCommand<Int64> {
        let commandArgs = CommandArgs().key(key).add(unixTime)

        let command = ParameterizedRedisCommand<Int64>(
            CommandType.EXPIREAT,
            commandArgs,
            ResponseBuilderFactory.integerBuilder
        )
        return command
    }

    public func expireAt(key: String, unixTime: Int64, expiryOption: ExpiryOption): ParameterizedRedisCommand<Int64> {
        let commandArgs = CommandArgs().key(key).add(unixTime)
        expiryOption.buildArgs(commandArgs)

        let command = ParameterizedRedisCommand<Int64>(
            CommandType.EXPIREAT,
            commandArgs,
            ResponseBuilderFactory.integerBuilder
        )
        return command
    }

    public func pexpireAt(key: String, millisecondsTimestamp: Int64): ParameterizedRedisCommand<Int64> {
        let commandArgs = CommandArgs().key(key).add(millisecondsTimestamp)

        let command = ParameterizedRedisCommand<Int64>(
            CommandType.PEXPIREAT,
            commandArgs,
            ResponseBuilderFactory.integerBuilder
        )
        return command
    }

    public func pexpireAt(key: String, millisecondsTimestamp: Int64, expiryOption: ExpiryOption): ParameterizedRedisCommand<Int64> {
        let commandArgs = CommandArgs().key(key).add(millisecondsTimestamp)
        expiryOption.buildArgs(commandArgs)

        let command = ParameterizedRedisCommand<Int64>(
            CommandType.PEXPIREAT,
            commandArgs,
            ResponseBuilderFactory.integerBuilder
        )
        return command
    }

    public func ttl(key: String): ParameterizedRedisCommand<Int64> {
        let commandArgs = CommandArgs().key(key)

        let command = ParameterizedRedisCommand<Int64>(
            CommandType.TTL,
            commandArgs,
            ResponseBuilderFactory.integerBuilder
        )
        return command
    }

    public func pttl(key: String): ParameterizedRedisCommand<Int64> {
        let commandArgs = CommandArgs().key(key)

        let command = ParameterizedRedisCommand<Int64>(
            CommandType.PTTL,
            commandArgs,
            ResponseBuilderFactory.integerBuilder
        )
        return command
    }

    public func touch(key: String): ParameterizedRedisCommand<Int64> {
        let commandArgs = CommandArgs().key(key)

        let command = ParameterizedRedisCommand<Int64>(
            CommandType.TOUCH,
            commandArgs,
            ResponseBuilderFactory.integerBuilder
        )
        return command
    }

    public func touch(keys: Array<String>): ParameterizedRedisCommand<Int64> {
        let commandArgs = CommandArgs()
        for (key in keys) {
            commandArgs.key(key)
        }

        let command = ParameterizedRedisCommand<Int64>(
            CommandType.TOUCH,
            commandArgs,
            ResponseBuilderFactory.integerBuilder
        )
        return command
    }

    public func sort(key: String): ParameterizedRedisCommand<ArrayList<String>> {
        let commandArgs = CommandArgs().key(key)

        let command = ParameterizedRedisCommand<ArrayList<String>>(
            CommandType.SORT,
            commandArgs,
            ResponseBuilderFactory.listOfStringBuilder
        )
        return command
    }

    public func sort(key: String, dstkey: String): ParameterizedRedisCommand<Int64> {
        let commandArgs = CommandArgs().key(key).add(CommandKeyword.STORE).key(dstkey)

        let command = ParameterizedRedisCommand<Int64>(
            CommandType.SORT,
            commandArgs,
            ResponseBuilderFactory.integerBuilder
        )
        return command
    }

    public func sort(key: String, sortingParameters: SortingParams): ParameterizedRedisCommand<ArrayList<?String>> {
        let commandArgs = CommandArgs().key(key)
        sortingParameters.buildArgs(commandArgs)

        let command = ParameterizedRedisCommand<ArrayList<?String>>(
            CommandType.SORT,
            commandArgs,
            ResponseBuilderFactory.listOfNillableStringBuilder
        )
        return command
    }

    public func sort(key: String, sortingParameters: SortingParams, dstkey: String): ParameterizedRedisCommand<Int64> {
        let commandArgs = CommandArgs().key(key)
        sortingParameters.buildArgs(commandArgs)
        commandArgs.add(CommandKeyword.STORE).key(dstkey)

        let command = ParameterizedRedisCommand<Int64>(
            CommandType.SORT,
            commandArgs,
            ResponseBuilderFactory.integerBuilder
        )
        return command
    }

    public func sortReadonly(key: String, sortingParams: SortingParams): ParameterizedRedisCommand<ArrayList<?String>> {
        let commandArgs = CommandArgs().key(key)
        sortingParams.buildArgs(commandArgs)

        let command = ParameterizedRedisCommand<ArrayList<?String>>(
            CommandType.SORT_RO,
            commandArgs,
            ResponseBuilderFactory.listOfNillableStringBuilder
        )
        return command
    }

    public func del(key: String): ParameterizedRedisCommand<Int64> {
        let commandArgs = CommandArgs().key(key)
        let command = ParameterizedRedisCommand<Int64>(
            CommandType.DEL,
            commandArgs,
            ResponseBuilderFactory.integerBuilder
        )
        return command
    }

    public func del(keys: Array<String>): ParameterizedRedisCommand<Int64> {
        let commandArgs = CommandArgs()
        for (key in keys) {
            commandArgs.key(key)
        }

        let command = ParameterizedRedisCommand<Int64>(
            CommandType.DEL,
            commandArgs,
            ResponseBuilderFactory.integerBuilder
        )
        return command
    }

    public func unlink(key: String): ParameterizedRedisCommand<Int64> {
        let commandArgs = CommandArgs().key(key)

        let command = ParameterizedRedisCommand<Int64>(
            CommandType.UNLINK,
            commandArgs,
            ResponseBuilderFactory.integerBuilder
        )
        return command
    }

    public func unlink(keys: Array<String>): ParameterizedRedisCommand<Int64> {
        let commandArgs = CommandArgs()
        for (key in keys) {
            commandArgs.key(key)
        }

        let command = ParameterizedRedisCommand<Int64>(
            CommandType.UNLINK,
            commandArgs,
            ResponseBuilderFactory.integerBuilder
        )
        return command
    }

    public func copy(srcKey: String, dstkey: String, replace: Bool): ParameterizedRedisCommand<Bool> {
        let commandArgs = CommandArgs().key(srcKey).key(dstkey)

        if (replace) {
            commandArgs.add(CommandKeyword.REPLACE)
        }

        let command = ParameterizedRedisCommand<Bool>(CommandType.COPY, commandArgs, ResponseBuilderFactory.boolBuilder)
        return command
    }

    public func rename(oldkey: String, newkey: String): ParameterizedRedisCommand<String> {
        let commandArgs = CommandArgs().key(oldkey).key(newkey)

        let command = ParameterizedRedisCommand<String>(
            CommandType.RENAME,
            commandArgs,
            ResponseBuilderFactory.stringBuilder
        )
        return command
    }

    public func renamenx(oldkey: String, newkey: String): ParameterizedRedisCommand<Int64> {
        let commandArgs = CommandArgs().key(oldkey).key(newkey)

        let command = ParameterizedRedisCommand<Int64>(
            CommandType.RENAMENX,
            commandArgs,
            ResponseBuilderFactory.integerBuilder
        )
        return command
    }

    public func migrate(host: String, port: Int64, key: String, timeout: Int64): ParameterizedRedisCommand<String> {
        let commandArgs = CommandArgs().add(host).add(port).key(key).add(IntegerArg(0)).add(timeout)
        let command = ParameterizedRedisCommand<String>(
            CommandType.MIGRATE,
            commandArgs,
            ResponseBuilderFactory.stringBuilder
        )
        return command
    }

    public func migrate(host: String, port: Int64, timeout: Int64, params: MigrateParams, keys: Array<String>): ParameterizedRedisCommand<String> {
        let commandArgs = CommandArgs().add(host).add(port).add(Array<Byte>()).add(0).add(timeout)
        params.buildArgs(commandArgs)

        commandArgs.add(CommandKeyword.KEYS)
        for (key in keys) {
            commandArgs.key(key)
        }

        let command = ParameterizedRedisCommand<String>(
            CommandType.MIGRATE,
            commandArgs,
            ResponseBuilderFactory.stringBuilder
        )
        return command
    }

    public func keys(pattern: String): ParameterizedRedisCommand<HashSet<String>> {
        let commandArgs = CommandArgs().add(pattern)

        let command = ParameterizedRedisCommand<HashSet<String>>(
            CommandType.KEYS,
            commandArgs,
            ResponseBuilderFactory.setOfStringBuilder
        )
        return command
    }

    public func scan(cursor: String): ParameterizedRedisCommand<(String, ArrayList<String>)> {
        let commandArgs = CommandArgs().add(cursor)
        let command = ParameterizedRedisCommand<(String, ArrayList<String>)>(
            CommandType.SCAN,
            commandArgs,
            ResponseBuilderFactory.tupleOfStringAndListResponseBuilder
        )
        return command
    }

    public func scan(cursor: String, params: ScanParams): ParameterizedRedisCommand<(String, ArrayList<String>)> {
        let commandArgs = CommandArgs().add(cursor)
        params.buildArgs(commandArgs)
        let command = ParameterizedRedisCommand<(String, ArrayList<String>)>(
            CommandType.SCAN,
            commandArgs,
            ResponseBuilderFactory.tupleOfStringAndListResponseBuilder
        )
        return command
    }

    public func randomKey(): ParameterizedRedisCommand<?String> {
        let command = ParameterizedRedisCommand<?String>(
            CommandType.RANDOMKEY,
            ResponseBuilderFactory.nillableStringBuilder
        )
        return command
    }

    public func memoryUsage(key: String): ParameterizedRedisCommand<?Int64> {
        let commandArgs = CommandArgs().add(CommandKeyword.USAGE).key(key)
        let command = ParameterizedRedisCommand<?Int64>(
            CommandType.MEMORY,
            commandArgs,
            ResponseBuilderFactory.nillableIntegerBuilder
        )
        return command
    }

    public func memoryUsage(key: String, samples: Int64): ParameterizedRedisCommand<?Int64> {
        let commandArgs = CommandArgs().add(CommandKeyword.USAGE).key(key).add(CommandKeyword.SAMPLES).add(samples)
        let command = ParameterizedRedisCommand<?Int64>(
            CommandType.MEMORY,
            commandArgs,
            ResponseBuilderFactory.nillableIntegerBuilder
        )
        return command
    }

    public func objectRefcount(key: String): ParameterizedRedisCommand<?Int64> {
        let commandArgs = CommandArgs().add(CommandKeyword.REFCOUNT).key(key)
        let command = ParameterizedRedisCommand<?Int64>(
            CommandType.OBJECT,
            commandArgs,
            ResponseBuilderFactory.nillableIntegerBuilder
        )
        return command
    }

    public func objectEncoding(key: String): ParameterizedRedisCommand<?String> {
        let commandArgs = CommandArgs().add(CommandKeyword.ENCODING).key(key)
        let command = ParameterizedRedisCommand<?String>(
            CommandType.OBJECT,
            commandArgs,
            ResponseBuilderFactory.nillableStringBuilder
        )
        return command
    }

    public func objectIdletime(key: String): ParameterizedRedisCommand<?Int64> {
        let commandArgs = CommandArgs().add(CommandKeyword.IDLETIME).key(key)
        let command = ParameterizedRedisCommand<?Int64>(
            CommandType.OBJECT,
            commandArgs,
            ResponseBuilderFactory.nillableIntegerBuilder
        )
        return command
    }

    public func objectFreq(key: String): ParameterizedRedisCommand<?Int64> {
        let commandArgs = CommandArgs().add(CommandKeyword.FREQ).key(key)
        let command = ParameterizedRedisCommand<?Int64>(
            CommandType.OBJECT,
            commandArgs,
            ResponseBuilderFactory.nillableIntegerBuilder
        )
        return command
    }
}
