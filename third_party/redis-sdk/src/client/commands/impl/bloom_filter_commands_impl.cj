/**
 * Copyright 2026 Beijing Baolande Software Corporation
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

public class BloomFilterCommandsImpl <: BaseCommand & BloomFilterCommands {
    public init(commandExecutor: CommandExecutor) {
        super(commandExecutor)
    }

    public func bfadd(key: String, item: String): Bool {
        let command = RedisCommandBuilder.bfadd(key, item)
        return executeCommand<Bool>(command)
    }

    public func bfcard(key: String): Int64 {
        let command = RedisCommandBuilder.bfcard(key)
        return executeCommand<Int64>(command)
    }

    public func bfexists(key: String, item: String): Bool {
        let command = RedisCommandBuilder.bfexists(key, item)
        return executeCommand<Bool>(command)
    }

    public func bfinfo(key: String): BloomFilterInfo {
        let command = RedisCommandBuilder.bfinfo(key)
        return executeCommand<BloomFilterInfo>(command)
    }

    public func bfinfo(key: String, section: BloomFilterInfoSection): Int64 {
        let command = RedisCommandBuilder.bfinfo(key, section)
        return executeCommand<Int64>(command)
    }

    public func bfinsert(key: String, items: Array<String>): ArrayList<Bool> {
        let command = RedisCommandBuilder.bfinsert(key, items)
        return executeCommand<ArrayList<Bool>>(command)
    }

    public func bfinsert(key: String, items: Array<String>, params: BloomFilterInsertParams): ArrayList<Bool> {
        let command = RedisCommandBuilder.bfinsert(key, items, params)
        return executeCommand<ArrayList<Bool>>(command)
    }

    public func bfloadchunk(key: String, iterator: Int64, data: Array<Byte>): String {
        let command = RedisCommandBuilder.bfloadchunk(key, iterator, data)
        return executeCommand<String>(command)
    }

    public func bfmadd(key: String, items: Array<String>): ArrayList<Bool> {
        let command = RedisCommandBuilder.bfmadd(key, items)
        return executeCommand<ArrayList<Bool>>(command)
    }

    public func bfmexists(key: String, items: Array<String>): ArrayList<Bool> {
        let command = RedisCommandBuilder.bfmexists(key, items)
        return executeCommand<ArrayList<Bool>>(command)
    }

    public func bfreserve(key: String, errorRate: Float64, capacity: Int64): String {
        let command = RedisCommandBuilder.bfreserve(key, errorRate, capacity)
        return executeCommand<String>(command)
    }

    public func bfreserve(key: String, errorRate: Float64, capacity: Int64, params: BloomFilterReserveParams): String {
        let command = RedisCommandBuilder.bfreserve(key, errorRate, capacity, params)
        return executeCommand<String>(command)
    }

    public func bfscandump(key: String, iterator: Int64): (Int64, ?Array<Byte>) {
        let command = RedisCommandBuilder.bfscandump(key, iterator)
        return executeCommand<(Int64, ?Array<Byte>)>(command)
    }
}
