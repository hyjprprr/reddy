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

public interface ScriptCommands {
    func eval(script: String): ?Any

    func eval(script: String, keyCount: Int64, params: Array<String>): ?Any

    func eval(script: String, keys: ArrayList<String>, args: ArrayList<String>): ?Any

    func evalReadonly(script: String, keys: ArrayList<String>, args: ArrayList<String>): ?Any

    func evalsha(sha1: String): ?Any

    func evalsha(sha1: String, keyCount: Int64, params: Array<String>): ?Any

    func evalsha(sha1: String, keys: ArrayList<String>, args: ArrayList<String>): ?Any

    func evalshaReadonly(sha1: String, keys: ArrayList<String>, args: ArrayList<String>): ?Any

    func scriptExists(sha1: String): Bool

    func scriptExists(sha1: Array<String>): ArrayList<Bool>

    func scriptFlush(): String

    func scriptFlush(flushMode: FlushMode): String

    func scriptKill(): String

    func scriptLoad(script: String): String
}

public interface ScriptCommandsBuilder {
    func eval(script: String): ParameterizedRedisCommand<?Any>

    func eval(script: String, keyCount: Int64, params: Array<String>): ParameterizedRedisCommand<?Any>

    func eval(script: String, keys: ArrayList<String>, args: ArrayList<String>): ParameterizedRedisCommand<?Any>

    func evalReadonly(script: String, keys: ArrayList<String>, args: ArrayList<String>): ParameterizedRedisCommand<?Any>

    func evalsha(sha1: String): ParameterizedRedisCommand<?Any>

    func evalsha(sha1: String, keyCount: Int64, params: Array<String>): ParameterizedRedisCommand<?Any>

    func evalsha(sha1: String, keys: ArrayList<String>, args: ArrayList<String>): ParameterizedRedisCommand<?Any>

    func evalshaReadonly(sha1: String, keys: ArrayList<String>, args: ArrayList<String>): ParameterizedRedisCommand<?Any>

    func scriptExists(sha1: Array<String>): ParameterizedRedisCommand<ArrayList<Bool>>

    func scriptFlush(): ParameterizedRedisCommand<String>

    func scriptFlush(flushMode: FlushMode): ParameterizedRedisCommand<String>

    func scriptKill(): ParameterizedRedisCommand<String>

    func scriptLoad(script: String): ParameterizedRedisCommand<String>
}
