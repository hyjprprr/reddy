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

public interface AclCommands {
    func aclWhoAmI(): String

    func aclGenPass(): String

    func aclGenPass(bits: Int64): String

    func aclList(): ArrayList<String>

    func aclUsers(): ArrayList<String>

    func aclGetUser(name: String): ?HashMap<String, Any>

    func aclSetUser(name: String): String

    func aclSetUser(name: String, rules: Array<String>): String

    func aclDelUser(names: Array<String>): Int64

    func aclCat(): ArrayList<String>

    func aclCat(category: String): ArrayList<String>

    func aclLog(): ArrayList<HashMap<String, Any>>

    func aclLog(limit: Int64): ArrayList<HashMap<String, Any>>

    func aclLogReset(): String

    func aclLoad(): String

    func aclSave(): String

    func aclDryRun(username: String, commandName: String, args: Array<String>): String

    func aclDryRun(username: String, redisCommand: RedisCommand): String
}

public interface AclCommandsBuilder {
    func aclWhoAmI(): ParameterizedRedisCommand<String>

    func aclGenPass(): ParameterizedRedisCommand<String>

    func aclGenPass(bits: Int64): ParameterizedRedisCommand<String>

    func aclList(): ParameterizedRedisCommand<ArrayList<String>>

    func aclUsers(): ParameterizedRedisCommand<ArrayList<String>>

    func aclGetUser(name: String): ParameterizedRedisCommand<?HashMap<String, Any>>

    func aclSetUser(name: String): ParameterizedRedisCommand<String>

    func aclSetUser(name: String, rules: Array<String>): ParameterizedRedisCommand<String>

    func aclDelUser(names: Array<String>): ParameterizedRedisCommand<Int64>

    func aclCat(): ParameterizedRedisCommand<ArrayList<String>>

    func aclCat(category: String): ParameterizedRedisCommand<ArrayList<String>>

    func aclLog(): ParameterizedRedisCommand<ArrayList<HashMap<String, Any>>>

    func aclLog(limit: Int64): ParameterizedRedisCommand<ArrayList<HashMap<String, Any>>>

    func aclLogReset(): ParameterizedRedisCommand<String>

    func aclLoad(): ParameterizedRedisCommand<String>

    func aclSave(): ParameterizedRedisCommand<String>

    func aclDryRun(username: String, commandName: String, args: Array<String>): ParameterizedRedisCommand<String>

    func aclDryRun(username: String, redisCommand: RedisCommand): ParameterizedRedisCommand<String>
}
