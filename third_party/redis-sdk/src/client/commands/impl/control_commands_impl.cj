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

public class ControlCommandsImpl <: BaseCommand & ControlCommands {
    public init(commandExecutor: CommandExecutor) {
        super(commandExecutor)
    }

    public func aclWhoAmI(): String {
        let redisCommand = RedisCommandBuilder.aclWhoAmI()
        return executeCommand<String>(redisCommand)
    }

    public func aclGenPass(): String {
        let redisCommand = RedisCommandBuilder.aclGenPass()
        return executeCommand<String>(redisCommand)
    }

    public func aclGenPass(bits: Int64): String {
        let redisCommand = RedisCommandBuilder.aclGenPass(bits)
        return executeCommand<String>(redisCommand)
    }

    public func aclList(): ArrayList<String> {
        let redisCommand = RedisCommandBuilder.aclList()
        return executeCommand<ArrayList<String>>(redisCommand)
    }

    public func aclUsers(): ArrayList<String> {
        let redisCommand = RedisCommandBuilder.aclUsers()
        return executeCommand<ArrayList<String>>(redisCommand)
    }

    public func aclGetUser(name: String): ?HashMap<String, Any> {
        let redisCommand = RedisCommandBuilder.aclGetUser(name)
        return executeCommand<HashMap<String, Any>>(redisCommand)
    }

    public func aclSetUser(name: String): String {
        let redisCommand = RedisCommandBuilder.aclSetUser(name)
        return executeCommand<String>(redisCommand)
    }

    public func aclSetUser(name: String, rules: Array<String>): String {
        let redisCommand = RedisCommandBuilder.aclSetUser(name, rules)
        return executeCommand<String>(redisCommand)
    }

    public func aclDelUser(names: Array<String>): Int64 {
        let redisCommand = RedisCommandBuilder.aclDelUser(names)
        return executeCommand<Int64>(redisCommand)
    }

    public func aclCat(): ArrayList<String> {
        let redisCommand = RedisCommandBuilder.aclCat()
        return executeCommand<ArrayList<String>>(redisCommand)
    }

    public func aclCat(category: String): ArrayList<String> {
        let redisCommand = RedisCommandBuilder.aclCat(category)
        return executeCommand<ArrayList<String>>(redisCommand)
    }

    public func aclLog(): ArrayList<HashMap<String, Any>> {
        let redisCommand = RedisCommandBuilder.aclLog()
        return executeCommand<ArrayList<HashMap<String, Any>>>(redisCommand)
    }

    public func aclLog(limit: Int64): ArrayList<HashMap<String, Any>> {
        let redisCommand = RedisCommandBuilder.aclLog(limit)
        return executeCommand<ArrayList<HashMap<String, Any>>>(redisCommand)
    }

    public func aclLogReset(): String {
        let redisCommand = RedisCommandBuilder.aclLogReset()
        return executeCommand<String>(redisCommand)
    }

    public func aclLoad(): String {
        let redisCommand = RedisCommandBuilder.aclLoad()
        return executeCommand<String>(redisCommand)
    }

    public func aclSave(): String {
        let redisCommand = RedisCommandBuilder.aclSave()
        return executeCommand<String>(redisCommand)
    }

    public func aclDryRun(username: String, commandName: String, args: Array<String>): String {
        let redisCommand = RedisCommandBuilder.aclDryRun(username, commandName, args)
        return executeCommand<String>(redisCommand)
    }

    public func aclDryRun(username: String, redisCommand: RedisCommand): String {
        let commandArgs = CommandArgs().add(CommandKeyword.DRYRUN).add(username)
        commandArgs.add(redisCommand.getCommandType())
        commandArgs.addAll(redisCommand.getCommandArgs())

        let parameterizedCommand = ParameterizedRedisCommand<String>(
            CommandType.ACL,
            commandArgs,
            ResponseBuilderFactory.stringBuilder
        )
        return executeCommand<String>(parameterizedCommand)
    }

    public func clientKill(ipPort: String): String {
        let redisCommand = RedisCommandBuilder.clientKill(ipPort)
        return executeCommand<String>(redisCommand)
    }

    public func clientKill(ip: String, port: Int64): String {
        let redisCommand = RedisCommandBuilder.clientKill(ip, port)
        return executeCommand<String>(redisCommand)
    }

    public func clientKill(params: ClientKillParams): Int64 {
        let redisCommand = RedisCommandBuilder.clientKill(params)
        return executeCommand<Int64>(redisCommand)
    }

    public func clientGetname(): ?String {
        let redisCommand = RedisCommandBuilder.clientGetname()
        return executeCommand<String>(redisCommand)
    }

    public func clientList(): String {
        let redisCommand = RedisCommandBuilder.clientList()
        return executeCommand<String>(redisCommand)
    }

    public func clientList(clientType: ClientType): String {
        let redisCommand = RedisCommandBuilder.clientList(clientType)
        return executeCommand<String>(redisCommand)
    }

    public func clientList(clientIds: Array<Int64>): String {
        let redisCommand = RedisCommandBuilder.clientList(clientIds)
        return executeCommand<String>(redisCommand)
    }

    public func clientInfo(): String {
        let redisCommand = RedisCommandBuilder.clientInfo()
        return executeCommand<String>(redisCommand)
    }

    public func clientSetInfo(attr: ClientAttributeOption, value: String): String {
        let redisCommand = RedisCommandBuilder.clientSetInfo(attr, value)
        return executeCommand<String>(redisCommand)
    }

    public func clientSetname(name: String): String {
        let redisCommand = RedisCommandBuilder.clientSetname(name)
        return executeCommand<String>(redisCommand)
    }

    public func clientId(): Int64 {
        let redisCommand = RedisCommandBuilder.clientId()
        return executeCommand<Int64>(redisCommand)
    }

    public func clientUnblock(clientId: Int64): Int64 {
        let redisCommand = RedisCommandBuilder.clientUnblock(clientId)
        return executeCommand<Int64>(redisCommand)
    }

    public func clientUnblock(clientId: Int64, unblockType: UnblockType): Int64 {
        let redisCommand = RedisCommandBuilder.clientUnblock(clientId, unblockType)
        return executeCommand<Int64>(redisCommand)
    }

    public func clientPause(timeout: Int64): String {
        let redisCommand = RedisCommandBuilder.clientPause(timeout)
        return executeCommand<String>(redisCommand)
    }

    public func clientPause(timeout: Int64, mode: ClientPauseMode): String {
        let redisCommand = RedisCommandBuilder.clientPause(timeout, mode)
        return executeCommand<String>(redisCommand)
    }

    public func clientUnpause(): String {
        let redisCommand = RedisCommandBuilder.clientUnpause()
        return executeCommand<String>(redisCommand)
    }

    public func clientNoEvictOn(): String {
        let redisCommand = RedisCommandBuilder.clientNoEvictOn()
        return executeCommand<String>(redisCommand)
    }

    public func clientNoEvictOff(): String {
        let redisCommand = RedisCommandBuilder.clientNoEvictOff()
        return executeCommand<String>(redisCommand)
    }

    public func clientNoTouchOn(): String {
        let redisCommand = RedisCommandBuilder.clientNoTouchOn()
        return executeCommand<String>(redisCommand)
    }

    public func clientNoTouchOff(): String {
        let redisCommand = RedisCommandBuilder.clientNoTouchOff()
        return executeCommand<String>(redisCommand)
    }

    public func role(): ReplicationRole {
        let redisCommand = RedisCommandBuilder.role()
        return executeCommand<ReplicationRole>(redisCommand)
    }

    public func memoryDoctor(): String {
        let redisCommand = RedisCommandBuilder.memoryDoctor()
        return executeCommand<String>(redisCommand)
    }

    public func memoryPurge(): String {
        let redisCommand = RedisCommandBuilder.memoryPurge()
        return executeCommand<String>(redisCommand)
    }

    public func memoryStats(): MemoryStat {
        let redisCommand = RedisCommandBuilder.memoryStats()
        return executeCommand<MemoryStat>(redisCommand)
    }
}
