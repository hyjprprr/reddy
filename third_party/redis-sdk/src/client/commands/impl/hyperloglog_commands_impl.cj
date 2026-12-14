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

import redis_sdk.client.api.CommandExecutor

public class HyperLogLogCommandsImpl <: BaseCommand & HyperLogLogCommands {
    public init(commandExecutor: CommandExecutor) {
        super(commandExecutor)
    }

    public func pfadd(key: String, elements: Array<String>): Bool {
        let command = RedisCommandBuilder.pfadd(key, elements)
        return executeCommand<Bool>(command)
    }

    public func pfcount(keys: Array<String>): Int64 {
        let command = RedisCommandBuilder.pfcount(keys)
        return executeCommand<Int64>(command)
    }

    public func pfmerge(destkey: String, sourcekeys: Array<String>): String {
        let command = RedisCommandBuilder.pfmerge(destkey, sourcekeys)
        return executeCommand<String>(command)
    }
}
