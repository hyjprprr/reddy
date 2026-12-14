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

public class AclCommandsBuilderImpl <: AclCommandsBuilder {
    public func aclWhoAmI(): ParameterizedRedisCommand<String> {
        let commandArgs = CommandArgs().add(CommandKeyword.WHOAMI)
        let command = ParameterizedRedisCommand<String>(
            CommandType.ACL,
            commandArgs,
            ResponseBuilderFactory.stringBuilder
        )
        return command
    }

    public func aclGenPass(): ParameterizedRedisCommand<String> {
        let commandArgs = CommandArgs().add(CommandKeyword.GENPASS)
        let command = ParameterizedRedisCommand<String>(
            CommandType.ACL,
            commandArgs,
            ResponseBuilderFactory.stringBuilder
        )
        return command
    }

    public func aclGenPass(bits: Int64): ParameterizedRedisCommand<String> {
        let commandArgs = CommandArgs().add(CommandKeyword.GENPASS).add(bits)
        let command = ParameterizedRedisCommand<String>(
            CommandType.ACL,
            commandArgs,
            ResponseBuilderFactory.stringBuilder
        )
        return command
    }

    public func aclList(): ParameterizedRedisCommand<ArrayList<String>> {
        let commandArgs = CommandArgs().add(CommandKeyword.LIST)
        let command = ParameterizedRedisCommand<ArrayList<String>>(
            CommandType.ACL,
            commandArgs,
            ResponseBuilderFactory.listOfStringBuilder
        )
        return command
    }

    public func aclUsers(): ParameterizedRedisCommand<ArrayList<String>> {
        let commandArgs = CommandArgs().add(CommandKeyword.USERS)
        let command = ParameterizedRedisCommand<ArrayList<String>>(
            CommandType.ACL,
            commandArgs,
            ResponseBuilderFactory.listOfStringBuilder
        )
        return command
    }

    public func aclGetUser(name: String): ParameterizedRedisCommand<?HashMap<String, Any>> {
        let commandArgs = CommandArgs().add(CommandKeyword.GETUSER).add(name)
        let command = ParameterizedRedisCommand<?HashMap<String, Any>>(
            CommandType.ACL,
            commandArgs,
            AclGetUserResponseBuilder()
        )
        return command
    }

    public func aclSetUser(name: String): ParameterizedRedisCommand<String> {
        let commandArgs = CommandArgs().add(CommandKeyword.SETUSER).add(name)
        let command = ParameterizedRedisCommand<String>(
            CommandType.ACL,
            commandArgs,
            ResponseBuilderFactory.stringBuilder
        )
        return command
    }

    public func aclSetUser(name: String, rules: Array<String>): ParameterizedRedisCommand<String> {
        let commandArgs = CommandArgs().add(CommandKeyword.SETUSER).add(name)
        for (rule in rules) {
            commandArgs.add(rule)
        }

        let command = ParameterizedRedisCommand<String>(
            CommandType.ACL,
            commandArgs,
            ResponseBuilderFactory.stringBuilder
        )
        return command
    }

    public func aclDelUser(names: Array<String>): ParameterizedRedisCommand<Int64> {
        let commandArgs = CommandArgs().add(CommandKeyword.DELUSER)
        for (name in names) {
            commandArgs.add(name)
        }

        let command = ParameterizedRedisCommand<Int64>(
            CommandType.ACL,
            commandArgs,
            ResponseBuilderFactory.integerBuilder
        )
        return command
    }

    public func aclCat(): ParameterizedRedisCommand<ArrayList<String>> {
        let commandArgs = CommandArgs().add(CommandKeyword.CAT)
        let command = ParameterizedRedisCommand<ArrayList<String>>(
            CommandType.ACL,
            commandArgs,
            ResponseBuilderFactory.listOfStringBuilder
        )
        return command
    }

    public func aclCat(category: String): ParameterizedRedisCommand<ArrayList<String>> {
        let commandArgs = CommandArgs().add(CommandKeyword.CAT).add(category)
        let command = ParameterizedRedisCommand<ArrayList<String>>(
            CommandType.ACL,
            commandArgs,
            ResponseBuilderFactory.listOfStringBuilder
        )
        return command
    }

    public func aclLog(): ParameterizedRedisCommand<ArrayList<HashMap<String, Any>>> {
        let commandArgs = CommandArgs().add(CommandKeyword.LOG)
        let command = ParameterizedRedisCommand<ArrayList<HashMap<String, Any>>>(
            CommandType.ACL,
            commandArgs,
            AclLogEntriesResponseBuilder()
        )
        return command
    }

    public func aclLog(limit: Int64): ParameterizedRedisCommand<ArrayList<HashMap<String, Any>>> {
        let commandArgs = CommandArgs().add(CommandKeyword.LOG).add(limit)
        let command = ParameterizedRedisCommand<ArrayList<HashMap<String, Any>>>(
            CommandType.ACL,
            commandArgs,
            AclLogEntriesResponseBuilder()
        )
        return command
    }

    public func aclLogReset(): ParameterizedRedisCommand<String> {
        let commandArgs = CommandArgs().add(CommandKeyword.LOG).add(CommandKeyword.RESET)
        let command = ParameterizedRedisCommand<String>(
            CommandType.ACL,
            commandArgs,
            ResponseBuilderFactory.stringBuilder
        )
        return command
    }

    public func aclLoad(): ParameterizedRedisCommand<String> {
        let commandArgs = CommandArgs().add(CommandKeyword.LOAD)
        let command = ParameterizedRedisCommand<String>(
            CommandType.ACL,
            commandArgs,
            ResponseBuilderFactory.stringBuilder
        )
        return command
    }

    public func aclSave(): ParameterizedRedisCommand<String> {
        let commandArgs = CommandArgs().add(CommandKeyword.SAVE)
        let command = ParameterizedRedisCommand<String>(
            CommandType.ACL,
            commandArgs,
            ResponseBuilderFactory.stringBuilder
        )
        return command
    }

    public func aclDryRun(username: String, commandName: String, args: Array<String>): ParameterizedRedisCommand<String> {
        let commandArgs = CommandArgs().add(CommandKeyword.DRYRUN).add(username).add(commandName)
        for (arg in args) {
            commandArgs.add(arg)
        }

        let command = ParameterizedRedisCommand<String>(
            CommandType.ACL,
            commandArgs,
            ResponseBuilderFactory.stringBuilder
        )
        return command
    }

    public func aclDryRun(username: String, redisCommand: RedisCommand): ParameterizedRedisCommand<String> {
        let commandArgs = CommandArgs().add(CommandKeyword.DRYRUN).add(username)
        commandArgs.add(redisCommand.getCommandType())
        commandArgs.addAll(commandArgs)

        let command = ParameterizedRedisCommand<String>(
            CommandType.ACL,
            commandArgs,
            ResponseBuilderFactory.stringBuilder
        )
        return command
    }
}

public class AclGetUserResponseBuilder <: ResponseBuilder<?HashMap<String, Any>> {
    public func build(redisMessage: RedisMessage): ?HashMap<String, Any> {
        if (let Some(stringMessage) <- (redisMessage as BulkStringRedisMessage)) {
            if (stringMessage.isNull()) {
                return None
            } else {
                throw RedisException("Incompatible type, not null/nil BULK_STRINGS is not the expect type")
            }
        } else if (let Some(nullMessage) <- (redisMessage as NullRedisMessage)) {
            return None
        }

        let keyValues = ResponseBuilderFactory.listOfKeyValueBuilder.build(redisMessage)
        let userInfo = HashMap<String, Any>()
        for (keyValue in keyValues) {
            let keyMessage = keyValue.getKey()
            let valueMessage = keyValue.getValue()
            buildAclGetUserResponse(keyMessage, valueMessage, userInfo)
        }

        return userInfo
    }

    /**
     * 解析ACL GETUSER uesrname命令的响应
     */
    private func buildAclGetUserResponse(
        keyMessage: RedisMessage,
        valueMessage: RedisMessage,
        userInfo: HashMap<String, Any>
    ): Unit {
        let key = ResponseBuilderFactory.stringBuilder.build(keyMessage)
        match (key) {
            case "flags" =>
                let value = ResponseBuilderFactory.listOfStringBuilder.build(valueMessage)
                userInfo.add(key, value)
            case "passwords" =>
                let value = ResponseBuilderFactory.listOfStringBuilder.build(valueMessage)
                userInfo.add(key, value)
            case "commands" =>
                let value = ResponseBuilderFactory.stringBuilder.build(valueMessage)
                userInfo.add(key, value)
            case "keys" => if (let Some(arrayMessage) <- (valueMessage as ArraysRedisMessage)) {
                let value = ResponseBuilderFactory.listOfStringBuilder.build(arrayMessage)
                userInfo.add(key, value)
            } else if (let Some(stringMessage) <- (valueMessage as BulkStringRedisMessage)) {
                // Redis 7.0.0 
                let value = ResponseBuilderFactory.stringBuilder.build(stringMessage)
                let array = value.split(" ")
                if (array.size > 0) {
                    userInfo.add(key, ArrayList<String>(array))
                } else {
                    userInfo.add(key, value)
                }
            } else {
                throw RedisException("Incompatible type, ${valueMessage.getType()} is not the expect type")
            }
            case "channels" => if (let Some(arrayMessage) <- (valueMessage as ArraysRedisMessage)) {
                let value = ResponseBuilderFactory.listOfStringBuilder.build(arrayMessage)
                userInfo.add(key, value)
            } else if (let Some(stringMessage) <- (valueMessage as BulkStringRedisMessage)) {
                // Redis 7.0.0 
                let value = ResponseBuilderFactory.stringBuilder.build(stringMessage)
                let array = value.split(" ")
                if (array.size > 0) {
                    userInfo.add(key, ArrayList<String>(array))
                } else {
                    userInfo.add(key, value)
                }
            } else {
                throw RedisException("Incompatible type, ${valueMessage.getType()} is not the expect type")
            }
            case "selectors" => if (let Some(arrayMessage) <- (valueMessage as ArraysRedisMessage)) {
                // List of Map
                let selectors = ArrayList<HashMap<String, String>>()
                if (let Some(children) <- arrayMessage.getValue()) {
                    for (child in children) {
                        let selectorEntry = ResponseBuilderFactory.stringToStringMapBuilder.build(child)
                        selectors.add(selectorEntry)
                    }
                }

                userInfo.add(key, selectors)
            }
            case _ => { => } // 未来版本扩展的Key
        }
    }
}

public class AclLogEntriesResponseBuilder <: ResponseBuilder<ArrayList<HashMap<String, Any>>> {
    public func build(redisMessage: RedisMessage): ArrayList<HashMap<String, Any>> {
        let allLogEntries = ArrayList<HashMap<String, Any>>()
        if (let Some(arrayMessage) <- (redisMessage as ArraysRedisMessage)) {
            if (arrayMessage.isNull() || arrayMessage.getSize() == 0) {
                return allLogEntries
            }

            if (let Some(children) <- arrayMessage.getValue()) {
                for (child in children) {
                    let logEntries = ResponseBuilderFactory.mapOfAnyBuilder.build(child)
                    allLogEntries.add(logEntries)
                }
            }

            return allLogEntries
        } else if (let Some(errorMessage) <- (redisMessage as ErrorRedisMessage)) {
            throw RedisException(errorMessage.getValue())
        }

        throw RedisException("Incompatible type, ${redisMessage.getType()} is not the expect type")
    }
}
