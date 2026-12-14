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

public class BitMapCommandsImpl <: BaseCommand & BitMapCommands {
    public init(commandExecutor: CommandExecutor) {
        super(commandExecutor)
    }

    public func bitcount(key: String): Int64 {
        let command = RedisCommandBuilder.bitcount(key)
        return executeCommand<Int64>(command)
    }

    public func bitcount(key: String, start: Int64, end: Int64): Int64 {
        let command = RedisCommandBuilder.bitcount(key, start, end)
        return executeCommand<Int64>(command)
    }

    public func bitcount(key: String, start: Int64, end: Int64, option: BitCountOption): Int64 {
        let command = RedisCommandBuilder.bitcount(key, start, end, option)
        return executeCommand<Int64>(command)
    }

    public func bitfield(key: String, arguments: Array<String>): ?ArrayList<Int64> {
        let command = RedisCommandBuilder.bitfield(key, arguments)
        return executeCommand<ArrayList<Int64>>(command)
    }

    public func bitfieldReadonly(key: String, arguments: Array<String>): ArrayList<Int64> {
        let command = RedisCommandBuilder.bitfieldReadonly(key, arguments)
        return executeCommand<ArrayList<Int64>>(command)
    }

    public func bitop(op: BitOP, destKey: String, srcKeys: Array<String>): Int64 {
        let command = RedisCommandBuilder.bitop(op, destKey, srcKeys)
        return executeCommand<Int64>(command)
    }

    public func bitpos(key: String, value: Bool): Int64 {
        let command = RedisCommandBuilder.bitpos(key, value)
        return executeCommand<Int64>(command)
    }

    public func bitpos(key: String, value: Bool, params: BitPosParams): Int64 {
        let command = RedisCommandBuilder.bitpos(key, value, params)
        return executeCommand<Int64>(command)
    }

    public func getbit(key: String, offset: Int64): Bool {
        let command = RedisCommandBuilder.getbit(key, offset)
        return executeCommand<Bool>(command)
    }

    public func setbit(key: String, offset: Int64, value: Bool): Bool {
        let command = RedisCommandBuilder.setbit(key, offset, value)
        return executeCommand<Bool>(command)
    }
}
