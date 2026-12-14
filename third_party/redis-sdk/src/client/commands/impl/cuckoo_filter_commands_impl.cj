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

public class CuckooFilterCommandsImpl <: BaseCommand & CuckooFilterCommands {
    public init(commandExecutor: CommandExecutor) {
        super(commandExecutor)
    }

    public func cfadd(key: String, item: String): Bool {
        let command = RedisCommandBuilder.cfadd(key, item)
        return executeCommand<Bool>(command)
    }

    public func cfaddnx(key: String, item: String): Bool {
        let command = RedisCommandBuilder.cfaddnx(key, item)
        return executeCommand<Bool>(command)
    }

    public func cfcount(key: String, item: String): Int64 {
        let command = RedisCommandBuilder.cfcount(key, item)
        return executeCommand<Int64>(command)
    }

    public func cfdel(key: String, item: String): Bool {
        let command = RedisCommandBuilder.cfdel(key, item)
        return executeCommand<Bool>(command)
    }

    public func cfexists(key: String, item: String): Bool {
        let command = RedisCommandBuilder.cfexists(key, item)
        return executeCommand<Bool>(command)
    }

    public func cfinfo(key: String): CuckooFilterInfo {
        let command = RedisCommandBuilder.cfinfo(key)
        return executeCommand<CuckooFilterInfo>(command)
    }

    public func cfinsert(key: String, items: Array<String>): ArrayList<Int64> {
        let command = RedisCommandBuilder.cfinsert(key, items)
        return executeCommand<ArrayList<Int64>>(command)
    }

    public func cfinsert(key: String, items: Array<String>, params: CuckooFilterInsertParams): ArrayList<Int64> {
        let command = RedisCommandBuilder.cfinsert(key, items, params)
        return executeCommand<ArrayList<Int64>>(command)
    }

    public func cfinsertnx(key: String, items: Array<String>): ArrayList<Int64> {
        let command = RedisCommandBuilder.cfinsertnx(key, items)
        return executeCommand<ArrayList<Int64>>(command)
    }

    public func cfinsertnx(key: String, items: Array<String>, params: CuckooFilterInsertParams): ArrayList<Int64> {
        let command = RedisCommandBuilder.cfinsertnx(key, items, params)
        return executeCommand<ArrayList<Int64>>(command)
    }

    public func cfloadchunk(key: String, iterator: Int64, data: Array<Byte>): String {
        let command = RedisCommandBuilder.cfloadchunk(key, iterator, data)
        return executeCommand<String>(command)
    }

    public func cfmexists(key: String, items: Array<String>): ArrayList<Bool> {
        let command = RedisCommandBuilder.cfmexists(key, items)
        return executeCommand<ArrayList<Bool>>(command)
    }

    public func cfreserve(key: String, capacity: Int64): String {
        let command = RedisCommandBuilder.cfreserve(key, capacity)
        return executeCommand<String>(command)
    }

    public func cfreserve(key: String, capacity: Int64, params: CuckooFilterReserveParams): String {
        let command = RedisCommandBuilder.cfreserve(key, capacity, params)
        return executeCommand<String>(command)
    }

    public func cfscandump(key: String, iterator: Int64): (Int64, ?Array<Byte>) {
        let command = RedisCommandBuilder.cfscandump(key, iterator)
        return executeCommand<(Int64, ?Array<Byte>)>(command)
    }
}
