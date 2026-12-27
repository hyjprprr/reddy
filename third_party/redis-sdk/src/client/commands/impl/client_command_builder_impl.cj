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

public class ClientCommandsBuilderImpl <: ClientCommandsBuilder {
    public func clientKill(ipPort: String): ParameterizedRedisCommand<String> {
        let commandArgs = CommandArgs().add(CommandKeyword.KILL).add(ipPort)
        let command = ParameterizedRedisCommand<String>(
            CommandType.CLIENT,
            commandArgs,
            ResponseBuilderFactory.stringBuilder
        )
        return command
    }

    public func clientKill(ip: String, port: Int64): ParameterizedRedisCommand<String> {
        return clientKill(ip + ":" + port.toString())
    }

    public func clientKill(params: ClientKillParams): ParameterizedRedisCommand<Int64> {
        let commandArgs = CommandArgs().add(CommandKeyword.KILL)
        params.buildArgs(commandArgs)
        let command = ParameterizedRedisCommand<Int64>(
            CommandType.CLIENT,
            commandArgs,
            ResponseBuilderFactory.integerBuilder
        )
        return command
    }

    public func clientKill(paramsList: Array<ClientKillParams>): ParameterizedRedisCommand<Int64> {
        let commandArgs = CommandArgs().add(CommandKeyword.KILL)
        for (params in paramsList) {
            params.buildArgs(commandArgs)
        }

        let command = ParameterizedRedisCommand<Int64>(
            CommandType.CLIENT,
            commandArgs,
            ResponseBuilderFactory.integerBuilder
        )
        return command
    }

    public func clientGetname(): ParameterizedRedisCommand<?String> {
        let commandArgs = CommandArgs().add(CommandKeyword.GETNAME)
        let command = ParameterizedRedisCommand<?String>(
            CommandType.CLIENT,
            commandArgs,
            ResponseBuilderFactory.nillableStringBuilder
        )
        return command
    }

    public func clientList(): ParameterizedRedisCommand<String> {
        let commandArgs = CommandArgs().add(CommandKeyword.LIST)
        let command = ParameterizedRedisCommand<String>(
            CommandType.CLIENT,
            commandArgs,
            ResponseBuilderFactory.stringBuilder
        )
        return command
    }

    public func clientList(clientType: ClientType): ParameterizedRedisCommand<String> {
        let commandArgs = CommandArgs().add(CommandKeyword.LIST).add(CommandKeyword.TYPE).add(clientType.getBytes())
        let command = ParameterizedRedisCommand<String>(
            CommandType.CLIENT,
            commandArgs,
            ResponseBuilderFactory.stringBuilder
        )
        return command
    }

    public func clientList(clientIds: Array<Int64>): ParameterizedRedisCommand<String> {
        let commandArgs = CommandArgs().add(CommandKeyword.LIST).add(CommandKeyword.ID)
        for (clientId in clientIds) {
            commandArgs.add(clientId)
        }
        let command = ParameterizedRedisCommand<String>(
            CommandType.CLIENT,
            commandArgs,
            ResponseBuilderFactory.stringBuilder
        )
        return command
    }

    public func clientInfo(): ParameterizedRedisCommand<String> {
        let commandArgs = CommandArgs().add(CommandKeyword.INFO)
        let command = ParameterizedRedisCommand<String>(
            CommandType.CLIENT,
            commandArgs,
            ResponseBuilderFactory.stringBuilder
        )
        return command
    }

    public func clientSetInfo(attr: ClientAttributeOption, value: String): ParameterizedRedisCommand<String> {
        let commandArgs = CommandArgs().add(CommandKeyword.SETINFO).add(attr.getBytes()).add(value)
        let command = ParameterizedRedisCommand<String>(
            CommandType.CLIENT,
            commandArgs,
            ResponseBuilderFactory.stringBuilder
        )
        return command
    }

    public func clientSetname(name: String): ParameterizedRedisCommand<String> {
        let commandArgs = CommandArgs().add(CommandKeyword.SETNAME).add(name)
        let command = ParameterizedRedisCommand<String>(
            CommandType.CLIENT,
            commandArgs,
            ResponseBuilderFactory.stringBuilder
        )
        return command
    }

    public func clientId(): ParameterizedRedisCommand<Int64> {
        let commandArgs = CommandArgs().add(CommandKeyword.ID)
        let command = ParameterizedRedisCommand<Int64>(
            CommandType.CLIENT,
            commandArgs,
            ResponseBuilderFactory.integerBuilder
        )
        return command
    }

    public func clientUnblock(clientId: Int64): ParameterizedRedisCommand<Int64> {
        let commandArgs = CommandArgs().add(CommandKeyword.UNBLOCK).add(clientId)
        let command = ParameterizedRedisCommand<Int64>(
            CommandType.CLIENT,
            commandArgs,
            ResponseBuilderFactory.integerBuilder
        )
        return command
    }

    public func clientUnblock(clientId: Int64, unblockType: UnblockType): ParameterizedRedisCommand<Int64> {
        let commandArgs = CommandArgs().add(CommandKeyword.UNBLOCK).add(clientId).add(unblockType.getBytes())
        let command = ParameterizedRedisCommand<Int64>(
            CommandType.CLIENT,
            commandArgs,
            ResponseBuilderFactory.integerBuilder
        )
        return command
    }

    public func clientPause(timeout: Int64): ParameterizedRedisCommand<String> {
        let commandArgs = CommandArgs().add(CommandKeyword.PAUSE).add(timeout)
        let command = ParameterizedRedisCommand<String>(
            CommandType.CLIENT,
            commandArgs,
            ResponseBuilderFactory.stringBuilder
        )
        return command
    }

    public func clientPause(timeout: Int64, mode: ClientPauseMode): ParameterizedRedisCommand<String> {
        let commandArgs = CommandArgs().add(CommandKeyword.PAUSE).add(timeout).add(mode.getBytes())
        let command = ParameterizedRedisCommand<String>(
            CommandType.CLIENT,
            commandArgs,
            ResponseBuilderFactory.stringBuilder
        )
        return command
    }

    public func clientUnpause(): ParameterizedRedisCommand<String> {
        let commandArgs = CommandArgs().add(CommandKeyword.UNPAUSE)
        let command = ParameterizedRedisCommand<String>(
            CommandType.CLIENT,
            commandArgs,
            ResponseBuilderFactory.stringBuilder
        )
        return command
    }

    public func clientNoEvictOn(): ParameterizedRedisCommand<String> {
        let commandArgs = CommandArgs().add(CommandKeyword.NO_EVICT).add(CommandKeyword.ON)
        let command = ParameterizedRedisCommand<String>(
            CommandType.CLIENT,
            commandArgs,
            ResponseBuilderFactory.stringBuilder
        )
        return command
    }

    public func clientNoEvictOff(): ParameterizedRedisCommand<String> {
        let commandArgs = CommandArgs().add(CommandKeyword.NO_EVICT).add(CommandKeyword.OFF)
        let command = ParameterizedRedisCommand<String>(
            CommandType.CLIENT,
            commandArgs,
            ResponseBuilderFactory.stringBuilder
        )
        return command
    }

    public func clientNoTouchOn(): ParameterizedRedisCommand<String> {
        let commandArgs = CommandArgs().add(CommandKeyword.NO_TOUCH).add(CommandKeyword.ON)
        let command = ParameterizedRedisCommand<String>(
            CommandType.CLIENT,
            commandArgs,
            ResponseBuilderFactory.stringBuilder
        )
        return command
    }

    public func clientNoTouchOff(): ParameterizedRedisCommand<String> {
        let commandArgs = CommandArgs().add(CommandKeyword.NO_TOUCH).add(CommandKeyword.OFF)
        let command = ParameterizedRedisCommand<String>(
            CommandType.CLIENT,
            commandArgs,
            ResponseBuilderFactory.stringBuilder
        )
        return command
    }
}
