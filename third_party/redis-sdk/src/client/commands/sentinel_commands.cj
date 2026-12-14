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

public interface SentinelCommands {
    func sentinelFailover(masterName: String): String

    func sentinelGetMasterAddrByName(masterName: String): ?(String, String)

    func sentinelMaster(masterName: String): HashMap<String, String>

    func sentinelMasters(): ArrayList<HashMap<String, String>>

    func sentinelMonitor(masterName: String, ip: String, port: Int64, quorum: Int64): String

    func sentinelMyId(): String

    func sentinelRemove(masterName: String): String

    func sentinelReplicas(masterName: String): ArrayList<HashMap<String, String>>

    func sentinelReset(pattern: String): Float64

    func sentinelSentinels(masterName: String): ArrayList<HashMap<String, String>>

    func sentinelSet(masterName: String, parameterMap: Map<String, String>): String
}

public interface SentinelCommandsBuilder {
    func sentinelFailover(masterName: String): ParameterizedRedisCommand<String>

    func sentinelGetMasterAddrByName(masterName: String): ParameterizedRedisCommand<?(String, String)>

    func sentinelMaster(masterName: String): ParameterizedRedisCommand<HashMap<String, String>>

    func sentinelMasters(): ParameterizedRedisCommand<ArrayList<HashMap<String, String>>>

    func sentinelMonitor(masterName: String, ip: String, port: Int64, quorum: Int64): ParameterizedRedisCommand<String>

    func sentinelMyId(): ParameterizedRedisCommand<String>

    func sentinelRemove(masterName: String): ParameterizedRedisCommand<String>

    func sentinelReplicas(masterName: String): ParameterizedRedisCommand<ArrayList<HashMap<String, String>>>

    func sentinelReset(pattern: String): ParameterizedRedisCommand<Float64>

    func sentinelSentinels(masterName: String): ParameterizedRedisCommand<ArrayList<HashMap<String, String>>>

    func sentinelSet(masterName: String, parameterMap: Map<String, String>): ParameterizedRedisCommand<String>
}
