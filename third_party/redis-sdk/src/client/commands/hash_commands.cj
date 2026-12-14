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

public interface HashCommands {
    func hset(key: String, field: String, value: String): Int64

    func hset(key: String, hash: Map<String, String>): Int64

    func hget(key: String, field: String): ?String

    func hsetnx(key: String, field: String, value: String): Int64

    func hmset(key: String, hash: Map<String, String>): String

    func hmget(key: String, fields: Array<String>): ArrayList<?String>

    func hincrBy(key: String, field: String, value: Int64): Int64

    func hincrByFloat(key: String, field: String, value: Float64): Float64

    func hexists(key: String, field: String): Bool

    func hdel(key: String, field: Array<String>): Int64

    func hlen(key: String): Int64

    func hkeys(key: String): HashSet<String>

    func hvals(key: String): ArrayList<String>

    func hgetAll(key: String): HashMap<String, String>

    func hrandfield(key: String): ?String

    func hrandfield(key: String, count: Int64): ArrayList<String>

    func hrandfieldWithValues(key: String, count: Int64): ArrayList<(String, String)>

    func hscan(key: String, cursor: String): (String, ArrayList<(String, String)>)

    func hscan(key: String, cursor: String, params: ScanParams): (String, ArrayList<(String, String)>)

    func hstrlen(key: String, field: String): Int64
}

public interface HashCommandsBuilder {
    func hset(key: String, field: String, value: String): ParameterizedRedisCommand<Int64>

    func hset(key: String, hash: Map<String, String>): ParameterizedRedisCommand<Int64>

    func hget(key: String, field: String): ParameterizedRedisCommand<?String>

    func hsetnx(key: String, field: String, value: String): ParameterizedRedisCommand<Int64>

    func hmset(key: String, hash: Map<String, String>): ParameterizedRedisCommand<String>

    func hmget(key: String, fields: Array<String>): ParameterizedRedisCommand<ArrayList<?String>>

    func hincrBy(key: String, field: String, value: Int64): ParameterizedRedisCommand<Int64>

    func hincrByFloat(key: String, field: String, value: Float64): ParameterizedRedisCommand<Float64>

    func hexists(key: String, field: String): ParameterizedRedisCommand<Bool>

    func hdel(key: String, field: Array<String>): ParameterizedRedisCommand<Int64>

    func hlen(key: String): ParameterizedRedisCommand<Int64>

    func hkeys(key: String): ParameterizedRedisCommand<HashSet<String>>

    func hvals(key: String): ParameterizedRedisCommand<ArrayList<String>>

    func hgetAll(key: String): ParameterizedRedisCommand<HashMap<String, String>>

    func hrandfield(key: String): ParameterizedRedisCommand<?String>

    func hrandfield(key: String, count: Int64): ParameterizedRedisCommand<ArrayList<String>>

    func hrandfieldWithValues(key: String, count: Int64): ParameterizedRedisCommand<ArrayList<(String, String)>>

    func hscan(key: String, cursor: String): ParameterizedRedisCommand<(String, ArrayList<(String, String)>)>

    func hscan(key: String, cursor: String, params: ScanParams): ParameterizedRedisCommand<(String, ArrayList<(String, 
        String)>)>

    func hstrlen(key: String, field: String): ParameterizedRedisCommand<Int64>
}
