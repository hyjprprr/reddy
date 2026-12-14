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

public class PubSubCommandsBuilderImpl <: PubSubCommandsBuilder {
    public func publish(channel: String, message: String): ParameterizedRedisCommand<Int64> {
        let commandArgs = CommandArgs().add(channel).add(message)
        let command = ParameterizedRedisCommand<Int64>(
            CommandType.PUBLISH,
            commandArgs,
            ResponseBuilderFactory.integerBuilder
        )
        return command
    }

    public func pubsubChannels(): ParameterizedRedisCommand<ArrayList<String>> {
        let commandArgs = CommandArgs().add(CommandKeyword.CHANNELS)
        let command = ParameterizedRedisCommand<ArrayList<String>>(
            CommandType.PUBSUB,
            commandArgs,
            ResponseBuilderFactory.listOfStringBuilder
        )
        return command
    }

    public func pubsubChannels(pattern: String): ParameterizedRedisCommand<ArrayList<String>> {
        let commandArgs = CommandArgs().add(CommandKeyword.CHANNELS).add(pattern)
        let command = ParameterizedRedisCommand<ArrayList<String>>(
            CommandType.PUBSUB,
            commandArgs,
            ResponseBuilderFactory.listOfStringBuilder
        )
        return command
    }

    public func pubsubNumPat(): ParameterizedRedisCommand<Int64> {
        let commandArgs = CommandArgs().add(CommandKeyword.NUMPAT)
        let command = ParameterizedRedisCommand<Int64>(
            CommandType.PUBSUB,
            commandArgs,
            ResponseBuilderFactory.integerBuilder
        )
        return command
    }

    public func pubsubNumSub(channels: Array<String>): ParameterizedRedisCommand<HashMap<String, Int64>> {
        let commandArgs = CommandArgs().add(CommandKeyword.NUMSUB)
        for (channel in channels) {
            commandArgs.add(channel)
        }

        let command = ParameterizedRedisCommand<HashMap<String, Int64>>(
            CommandType.PUBSUB,
            commandArgs,
            ResponseBuilderFactory.stringToIntegerMapBuilder
        )
        return command
    }
}
