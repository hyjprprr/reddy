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

public interface SetCommands {
    func sadd(key: String, member: Array<String>): Int64

    func scard(key: String): Int64

    func sdiff(keys: Array<String>): HashSet<String>

    func sdiffstore(destination: String, keys: Array<String>): Int64

    func sinter(keys: Array<String>): HashSet<String>

    func sintercard(keys: Array<String>): Int64

    func sintercard(limit: Int64, keys: Array<String>): Int64

    func sinterstore(destination: String, keys: Array<String>): Int64

    func sismember(key: String, member: String): Bool

    func smembers(key: String): HashSet<String>

    func smismember(key: String, member: Array<String>): ArrayList<Bool>

    func smove(source: String, destination: String, member: String): Bool

    func spop(key: String): ?String

    func spop(key: String, count: Int64): HashSet<String>

    func srandmember(key: String): ?String

    func srandmember(key: String, count: Int64): ArrayList<String>

    func srem(key: String, member: Array<String>): Int64

    func sunion(keys: Array<String>): HashSet<String>

    func sunionstore(destination: String, keys: Array<String>): Int64

    func sscan(key: String, cursor: String): (String, ArrayList<String>)

    func sscan(key: String, cursor: String, params: ScanParams): (String, ArrayList<String>)
}

public interface SetCommandsBuilder {
    func sadd(key: String, member: Array<String>): ParameterizedRedisCommand<Int64>

    func scard(key: String): ParameterizedRedisCommand<Int64>

    func sdiff(keys: Array<String>): ParameterizedRedisCommand<HashSet<String>>

    func sdiffstore(destination: String, keys: Array<String>): ParameterizedRedisCommand<Int64>

    func sinter(keys: Array<String>): ParameterizedRedisCommand<HashSet<String>>

    func sintercard(keys: Array<String>): ParameterizedRedisCommand<Int64>

    func sintercard(limit: Int64, keys: Array<String>): ParameterizedRedisCommand<Int64>

    func sinterstore(destination: String, keys: Array<String>): ParameterizedRedisCommand<Int64>

    func sismember(key: String, member: String): ParameterizedRedisCommand<Bool>

    func smembers(key: String): ParameterizedRedisCommand<HashSet<String>>

    func smismember(key: String, member: Array<String>): ParameterizedRedisCommand<ArrayList<Bool>>

    func smove(source: String, destination: String, member: String): ParameterizedRedisCommand<Bool>

    func spop(key: String): ParameterizedRedisCommand<?String>

    func spop(key: String, count: Int64): ParameterizedRedisCommand<HashSet<String>>

    func srandmember(key: String): ParameterizedRedisCommand<?String>

    func srandmember(key: String, count: Int64): ParameterizedRedisCommand<ArrayList<String>>

    func srem(key: String, member: Array<String>): ParameterizedRedisCommand<Int64>

    func sunion(keys: Array<String>): ParameterizedRedisCommand<HashSet<String>>

    func sunionstore(destination: String, keys: Array<String>): ParameterizedRedisCommand<Int64>

    func sscan(key: String, cursor: String): ParameterizedRedisCommand<(String, ArrayList<String>)>

    func sscan(key: String, cursor: String, params: ScanParams): ParameterizedRedisCommand<(String, ArrayList<String>)>
}
