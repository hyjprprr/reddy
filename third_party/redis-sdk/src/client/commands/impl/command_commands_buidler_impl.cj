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

public class CommandCommandsBuilderImpl <: CommandCommandsBuilder {
    public func commandCount(): ParameterizedRedisCommand<Int64> {
        let commandArgs = CommandArgs().add(CommandKeyword.COUNT)
        let command = ParameterizedRedisCommand<Int64>(
            CommandType.COMMAND,
            commandArgs,
            ResponseBuilderFactory.integerBuilder
        )
        return command
    }

    public func commandDocs(commands: Array<String>): ParameterizedRedisCommand<HashMap<String, CommandDocument>> {
        let commandArgs = CommandArgs().add(CommandKeyword.DOCS)

        for (command in commands) {
            commandArgs.add(command)
        }

        let redisCommmand = ParameterizedRedisCommand<HashMap<String, CommandDocument>>(
            CommandType.COMMAND,
            commandArgs,
            CommandDocumentMapBuidler()
        )
        return redisCommmand
    }

    public func commandGetKeys(examineCommands: Array<String>): ParameterizedRedisCommand<ArrayList<String>> {
        let commandArgs = CommandArgs().add(CommandKeyword.GETKEYS)

        for (commandArg in examineCommands) {
            commandArgs.add(commandArg)
        }

        let command = ParameterizedRedisCommand<ArrayList<String>>(
            CommandType.COMMAND,
            commandArgs,
            ResponseBuilderFactory.listOfStringBuilder
        )
        return command
    }

    public func commandGetKeysAndFlags(examineCommands: Array<String>): ParameterizedRedisCommand<ArrayList<(String, 
        ArrayList<String>)>> {
        let commandArgs = CommandArgs().add(CommandKeyword.GETKEYSANDFLAGS)

        for (commandArg in examineCommands) {
            commandArgs.add(commandArg)
        }

        let redisCommand = ParameterizedRedisCommand(CommandType.COMMAND, commandArgs, KeyAndFlasgResponseBuidler())
        return redisCommand
    }

    public func commandInfo(commands: Array<String>): ParameterizedRedisCommand<HashMap<String, CommandInfo>> {
        let commandArgs = CommandArgs().add(CommandKeyword.INFO)

        for (command in commands) {
            commandArgs.add(command)
        }

        let command = ParameterizedRedisCommand<HashMap<String, CommandInfo>>(
            CommandType.COMMAND,
            commandArgs,
            CommandInfoMapResponseBuilder()
        )
        return command
    }

    public func commandList(): ParameterizedRedisCommand<ArrayList<String>> {
        let commandArgs = CommandArgs().add(CommandKeyword.LIST)
        let command = ParameterizedRedisCommand<ArrayList<String>>(
            CommandType.COMMAND,
            commandArgs,
            ResponseBuilderFactory.listOfStringBuilder
        )
        return command
    }

    public func commandListFilterBy(filterByParams: CommandListFilterByParams): ParameterizedRedisCommand<ArrayList<String>> {
        let commandArgs = CommandArgs().add(CommandKeyword.LIST)
        filterByParams.buildArgs(commandArgs)
        let command = ParameterizedRedisCommand<ArrayList<String>>(
            CommandType.COMMAND,
            commandArgs,
            ResponseBuilderFactory.listOfStringBuilder
        )
        return command
    }
}

/**
 * COMMAND GETKEYSANDFLAGS 命令的响应解析器
 */
public class CommandDocumentMapBuidler <: ResponseBuilder<HashMap<String, CommandDocument>> {
    public func build(redisMessage: RedisMessage): HashMap<String, CommandDocument> {
        let keyValues = ResponseBuilderFactory.listOfKeyValueBuilder.build(redisMessage)
        let commandDocs = HashMap<String, CommandDocument>()
        for (keyValue in keyValues) {
            let keyMessage = keyValue.getKey()
            let docMessage = keyValue.getValue()
            let key = ResponseBuilderFactory.stringBuilder.build(keyMessage)
            let doc = buildCommandDoc(docMessage)
            commandDocs.add(key, doc)
        }

        return commandDocs
    }

    private func buildCommandDoc(docMessage: RedisMessage): CommandDocument {
        let keyValues = ResponseBuilderFactory.listOfKeyValueBuilder.build(docMessage)
        let attr = HashMap<String, Any>()
        for (keyValue in keyValues) {
            let titleMessage = keyValue.getKey()
            let contentMessage = keyValue.getValue()
            let title = ResponseBuilderFactory.stringBuilder.build(titleMessage)
            buildContents(title, contentMessage, attr)
        }
        let commandDoc = CommandDocument(attr)

        return commandDoc
    }

    private func buildContents(title: String, contentMessage: RedisMessage, commandDocAttr: HashMap<String, Any>): Unit {
        match (title) {
            case "summary" =>
                let summaryContent = ResponseBuilderFactory.stringBuilder.build(contentMessage)
                commandDocAttr.add(title, summaryContent)
            case "since" =>
                let sinceVersion = ResponseBuilderFactory.stringBuilder.build(contentMessage)
                commandDocAttr.add(title, sinceVersion)
            case "group" =>
                let commandGroup = ResponseBuilderFactory.stringBuilder.build(contentMessage)
                commandDocAttr.add(title, commandGroup)
            case "complexity" =>
                let commandComplexity = ResponseBuilderFactory.stringBuilder.build(contentMessage)
                commandDocAttr.add(title, commandComplexity)
            case "history" =>
                let historyList = ArrayList<String>()
                if (let Some(arraysMessage) <- (contentMessage as ArraysRedisMessage)) {
                    if (let Some(children) <- arraysMessage.getValue()) {
                        for (child in children) {
                            let (version, change) = ResponseBuilderFactory.stringTupleBuilder.build(child)
                            historyList.add(version + ":" + change)
                        }
                    }
                } else if (let Some(setMessage) <- (contentMessage as SetRedisMessage)) {
                    for (child in setMessage.getValue()) {
                        let (version, change) = ResponseBuilderFactory.stringTupleBuilder.build(child)
                        historyList.add(version + ":" + change)
                    }
                } else {
                    throw RedisException("Incompatible type, ${contentMessage.getType()} is not the expect type")
                }

                commandDocAttr.add(title, historyList)
            case _ => { => } // ignore
        }
    }
}

/**
 * COMMAND GETKEYSANDFLAGS 命令的响应解析器
 */
public class KeyAndFlasgResponseBuidler <: ResponseBuilder<ArrayList<(String, ArrayList<String>)>> {
    public func build(redisMessage: RedisMessage): ArrayList<(String, ArrayList<String>)> {
        let keyAndFlags = ArrayList<(String, ArrayList<String>)>()
        if (let Some(arraysMessage) <- (redisMessage as ArraysRedisMessage)) {
            if (let Some(children) <- arraysMessage.getValue()) {
                for (child in children) {
                    let keyValues = ResponseBuilderFactory.listOfKeyValueBuilder.build(child)
                    for (keyValue in keyValues) {
                        let key = ResponseBuilderFactory.stringBuilder.build(keyValue.getKey())
                        let flags = ResponseBuilderFactory.listOfStringBuilder.build(keyValue.getValue())
                        keyAndFlags.add((key, flags))
                    }
                }
            }
        } else {
            throw RedisException("Incompatible type, ${redisMessage.getType()} is not the expect type")
        }

        return keyAndFlags
    }
}

/**
 * COMMAND INFO 命令的响应解析器
 */
public class CommandInfoMapResponseBuilder <: ResponseBuilder<HashMap<String, CommandInfo>> {
    public func build(redisMessage: RedisMessage): HashMap<String, CommandInfo> {
        if (let Some(message) <- (redisMessage as ArraysRedisMessage)) {
            let commandInfos = HashMap<String, CommandInfo>()
            if (message.isNull() || message.getSize() == 0) {
                return commandInfos
            }

            let children = message.getValue()
            if (let Some(children) <- children) {
                for (child in children) {
                    if (let Some(commandInfoMessage) <- (child as ArraysRedisMessage)) {
                        if (let Some(infos) <- commandInfoMessage.getValue()) {
                            let commandName = ResponseBuilderFactory.stringBuilder.build(infos[0])
                            let arity = ResponseBuilderFactory.integerBuilder.build(infos[1])
                            let flags = ResponseBuilderFactory.listOfStringBuilder.build(infos[2])
                            let firstKey = ResponseBuilderFactory.integerBuilder.build(infos[3])
                            let lastKey = ResponseBuilderFactory.integerBuilder.build(infos[4])
                            let step = ResponseBuilderFactory.integerBuilder.build(infos[5])
                            let aclCategories = ResponseBuilderFactory.listOfStringBuilder.build(infos[6])

                            let tips = ArrayList<String>()
                            let subcommands = ArrayList<String>()

                            if (let Some(tipsInfo) <- infos.get(7)) {
                                tips.add(all: ResponseBuilderFactory.listOfStringBuilder.build(tipsInfo))
                            }

                            if (let Some(subcommandsInfo) <- infos.get(9)) {
                                subcommands.add(all: ResponseBuilderFactory.listOfStringBuilder.build(subcommandsInfo))
                            }

                            let commandInfo = CommandInfo(
                                arity,
                                flags,
                                firstKey,
                                lastKey,
                                step,
                                aclCategories,
                                tips,
                                subcommands
                            )

                            commandInfos.add(commandName, commandInfo)
                        }
                    }
                }
            }

            return commandInfos
        } else if (let Some(errorMessage) <- (redisMessage as ErrorRedisMessage)) {
            throw RedisException(errorMessage.getValue())
        }

        throw RedisException("Incompatible type, ${redisMessage.getType()} is not the expect type")
    }
}
