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

public interface StringCommands {
    func set(key: String, value: String): String

    func set(key: String, value: String, params: SetParams): ?String

    func get(key: String): ?String

    func setGet(key: String, value: String): ?String

    func setGet(key: String, value: String, params: SetParams): ?String

    func getDel(key: String): ?String

    func getEx(key: String, params: GetExParams): ?String

    func setrange(key: String, offset: Int64, value: String): Int64

    func getrange(key: String, startOffset: Int64, endOffset: Int64): ?String

    func getSet(key: String, value: String): ?String

    func setnx(key: String, value: String): Int64

    func setex(key: String, seconds: Int64, value: String): String

    func psetex(key: String, milliseconds: Int64, value: String): String

    func mget(keys: Array<String>): Array<?String>

    func mset(keysvalues: Array<String>): String

    func msetnx(keysvalues: Array<String>): Int64

    func incr(key: String): Int64

    func incrBy(key: String, increment: Int64): Int64

    func incrByFloat(key: String, increment: Float64): Float64

    func decr(key: String): Int64

    func decrBy(key: String, decrement: Int64): Int64

    func append(key: String, value: String): Int64

    func substr(key: String, start: Int64, end: Int64): ?String

    func strlen(key: String): Int64
}

public interface StringCommandsBuilder {
    func set(key: String, value: String): ParameterizedRedisCommand<String>

    func set(key: String, value: String, params: SetParams): ParameterizedRedisCommand<?String>

    func get(key: String): ParameterizedRedisCommand<?String>

    func setGet(key: String, value: String): ParameterizedRedisCommand<?String>

    func setGet(key: String, value: String, params: SetParams): ParameterizedRedisCommand<?String>

    func getDel(key: String): ParameterizedRedisCommand<?String>

    func getEx(key: String, params: GetExParams): ParameterizedRedisCommand<?String>

    func setrange(key: String, offset: Int64, value: String): ParameterizedRedisCommand<Int64>

    func getrange(key: String, startOffset: Int64, endOffset: Int64): ParameterizedRedisCommand<?String>

    func getSet(key: String, value: String): ParameterizedRedisCommand<?String>

    func setnx(key: String, value: String): ParameterizedRedisCommand<Int64>

    func setex(key: String, seconds: Int64, value: String): ParameterizedRedisCommand<String>

    func psetex(key: String, milliseconds: Int64, value: String): ParameterizedRedisCommand<String>

    func mget(keys: Array<String>): ParameterizedRedisCommand<Array<?String>>

    func mset(keysvalues: Array<String>): ParameterizedRedisCommand<String>

    func msetnx(keysvalues: Array<String>): ParameterizedRedisCommand<Int64>

    func incr(key: String): ParameterizedRedisCommand<Int64>

    func incrBy(key: String, increment: Int64): ParameterizedRedisCommand<Int64>

    func incrByFloat(key: String, increment: Float64): ParameterizedRedisCommand<Float64>

    func decr(key: String): ParameterizedRedisCommand<Int64>

    func decrBy(key: String, decrement: Int64): ParameterizedRedisCommand<Int64>

    func append(key: String, value: String): ParameterizedRedisCommand<Int64>

    func substr(key: String, start: Int64, end: Int64): ParameterizedRedisCommand<?String>

    func strlen(key: String): ParameterizedRedisCommand<Int64>
}
