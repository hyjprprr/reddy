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

public class SentinelCommandsImpl <: BaseCommand & SentinelCommands {
    public init(commandExecutor: CommandExecutor) {
        super(commandExecutor)
    }

    public func sentinelFailover(masterName: String): String {
        let command = RedisCommandBuilder.sentinelFailover(masterName)
        return executeCommand<String>(command)
    }

    public func sentinelGetMasterAddrByName(masterName: String): ?(String, String) {
        let command = RedisCommandBuilder.sentinelGetMasterAddrByName(masterName)
        return executeCommand<(String, String)>(command)
    }

    public func sentinelMaster(masterName: String): HashMap<String, String> {
        let command = RedisCommandBuilder.sentinelMaster(masterName)
        return executeCommand<HashMap<String, String>>(command)
    }

    public func sentinelMasters(): ArrayList<HashMap<String, String>> {
        let command = RedisCommandBuilder.sentinelMasters()
        return executeCommand<ArrayList<HashMap<String, String>>>(command)
    }

    public func sentinelMonitor(masterName: String, ip: String, port: Int64, quorum: Int64): String {
        let command = RedisCommandBuilder.sentinelMonitor(masterName, ip, port, quorum)
        return executeCommand<String>(command)
    }

    public func sentinelMyId(): String {
        let command = RedisCommandBuilder.sentinelMyId()
        return executeCommand<String>(command)
    }

    public func sentinelRemove(masterName: String): String {
        let command = RedisCommandBuilder.sentinelRemove(masterName)
        return executeCommand<String>(command)
    }

    public func sentinelReplicas(masterName: String): ArrayList<HashMap<String, String>> {
        let command = RedisCommandBuilder.sentinelReplicas(masterName)
        return executeCommand<ArrayList<HashMap<String, String>>>(command)
    }

    public func sentinelReset(pattern: String): Float64 {
        let command = RedisCommandBuilder.sentinelReset(pattern)
        return executeCommand<Float64>(command)
    }

    public func sentinelSentinels(masterName: String): ArrayList<HashMap<String, String>> {
        let command = RedisCommandBuilder.sentinelSentinels(masterName)
        return executeCommand<ArrayList<HashMap<String, String>>>(command)
    }

    public func sentinelSet(masterName: String, parameterMap: Map<String, String>): String {
        let command = RedisCommandBuilder.sentinelSet(masterName, parameterMap)
        return executeCommand<String>(command)
    }
}
