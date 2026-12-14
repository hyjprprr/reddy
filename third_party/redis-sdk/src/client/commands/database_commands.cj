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

package redis_sdk.client.commands

import redis_sdk.client.api.FlushMode
import redis_sdk.client.api.ParameterizedRedisCommand

public interface DataBaseCommands {
    func select(index: Int64): String

    func dbSize(): Int64

    func flushDB(): String

    func flushDB(flushMode: FlushMode): String

    func flushAll(): String

    func flushAll(flushMode: FlushMode): String

    func swapDB(index1: Int64, index2: Int64): String

    func copy(srcKey: String, dstKey: String, db: Int64, replace: Bool): Bool

    func move(key: String, dbIndex: Int64): Int64

    func migrate(host: String, port: Int64, key: String, destinationDB: Int64, timeout: Int64): String

    func migrate(
        host: String,
        port: Int64,
        destinationDB: Int64,
        timeout: Int64,
        params: MigrateParams,
        keys: Array<String>
    ): String
}

public interface DataBaseCommandsBuilder {
    func select(index: Int64): ParameterizedRedisCommand<String>

    func dbSize(): ParameterizedRedisCommand<Int64>

    func flushDB(): ParameterizedRedisCommand<String>

    func flushDB(flushMode: FlushMode): ParameterizedRedisCommand<String>

    func flushAll(): ParameterizedRedisCommand<String>

    func flushAll(flushMode: FlushMode): ParameterizedRedisCommand<String>

    func swapDB(index1: Int64, index2: Int64): ParameterizedRedisCommand<String>

    func copy(srcKey: String, dstKey: String, db: Int64, replace: Bool): ParameterizedRedisCommand<Bool>

    func move(key: String, dbIndex: Int64): ParameterizedRedisCommand<Int64>

    func migrate(host: String, port: Int64, key: String, destinationDB: Int64, timeout: Int64): ParameterizedRedisCommand<String>

    func migrate(
        host: String,
        port: Int64,
        destinationDB: Int64,
        timeout: Int64,
        params: MigrateParams,
        keys: Array<String>
    ): ParameterizedRedisCommand<String>
}
