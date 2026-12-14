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

public class ScriptCommandsBuilderImpl <: ScriptCommandsBuilder {
    public func eval(script: String): ParameterizedRedisCommand<?Any> {
        let commandArgs = CommandArgs().add(script).add(0)
        let command = ParameterizedRedisCommand<?Any>(
            CommandType.EVAL,
            commandArgs,
            ResponseBuilderFactory.objectBuilder
        )
        return command
    }

    public func eval(script: String, keyCount: Int64, params: Array<String>): ParameterizedRedisCommand<?Any> {
        let commandArgs = CommandArgs().add(script).add(keyCount)
        if (keyCount > 0) {
            var keys = Array<String>(keyCount, repeat: "")
            for (i in 0..keyCount) {
                keys[i] = params[i]
            }
            commandArgs.key(keys)
            for (i in keyCount..params.size) {
                commandArgs.add(params[i])
            }
        } else {
            for (param in params) {
                commandArgs.add(param)
            }
        }
        let command = ParameterizedRedisCommand<?Any>(
            CommandType.EVAL,
            commandArgs,
            ResponseBuilderFactory.objectBuilder
        )
        return command
    }

    public func eval(script: String, keys: ArrayList<String>, args: ArrayList<String>): ParameterizedRedisCommand<?Any> {
        let commandArgs = CommandArgs().add(script).add(keys.size)
        for (key in keys) {
            commandArgs.key(key)
        }
        for (param in args) {
            commandArgs.add(param)
        }
        let command = ParameterizedRedisCommand<?Any>(
            CommandType.EVAL,
            commandArgs,
            ResponseBuilderFactory.objectBuilder
        )
        return command
    }

    public func evalReadonly(script: String, keys: ArrayList<String>, args: ArrayList<String>): ParameterizedRedisCommand<?Any> {
        let commandArgs = CommandArgs().add(script).add(keys.size)
        for (key in keys) {
            commandArgs.key(key)
        }
        for (param in args) {
            commandArgs.add(param)
        }
        let command = ParameterizedRedisCommand<?Any>(
            CommandType.EVAL_RO,
            commandArgs,
            ResponseBuilderFactory.objectBuilder
        )
        return command
    }

    public func evalsha(sha1: String): ParameterizedRedisCommand<?Any> {
        let commandArgs = CommandArgs().add(sha1).add(0)
        let command = ParameterizedRedisCommand<?Any>(
            CommandType.EVALSHA,
            commandArgs,
            ResponseBuilderFactory.objectBuilder
        )
        return command
    }

    public func evalsha(sha1: String, keyCount: Int64, params: Array<String>): ParameterizedRedisCommand<?Any> {
        let commandArgs = CommandArgs().add(sha1).add(keyCount)

        if (keyCount > 0) {
            var keys = Array<String>(keyCount, repeat: "")
            for (i in 0..keyCount) {
                keys[i] = params[i]
            }
            commandArgs.key(keys)
            for (i in keyCount..params.size) {
                commandArgs.add(params[i])
            }
        } else {
            for (param in params) {
                commandArgs.add(param)
            }
        }
        let command = ParameterizedRedisCommand<?Any>(
            CommandType.EVALSHA,
            commandArgs,
            ResponseBuilderFactory.objectBuilder
        )
        return command
    }

    public func evalsha(sha1: String, keys: ArrayList<String>, args: ArrayList<String>): ParameterizedRedisCommand<?Any> {
        let commandArgs = CommandArgs().add(sha1).add(keys.size)
        for (key in keys) {
            commandArgs.key(key)
        }
        for (param in args) {
            commandArgs.add(param)
        }
        let command = ParameterizedRedisCommand<?Any>(
            CommandType.EVALSHA,
            commandArgs,
            ResponseBuilderFactory.objectBuilder
        )
        return command
    }

    public func evalshaReadonly(sha1: String, keys: ArrayList<String>, args: ArrayList<String>): ParameterizedRedisCommand<?Any> {
        let commandArgs = CommandArgs().add(sha1).add(keys.size)
        for (key in keys) {
            commandArgs.key(key)
        }
        for (param in args) {
            commandArgs.add(param)
        }
        let command = ParameterizedRedisCommand<?Any>(
            CommandType.EVALSHA_RO,
            commandArgs,
            ResponseBuilderFactory.objectBuilder
        )
        return command
    }

    public func scriptExists(sha1: Array<String>): ParameterizedRedisCommand<ArrayList<Bool>> {
        let commandArgs = CommandArgs().add(CommandKeyword.EXISTS)
        for (item in sha1) {
            commandArgs.add(item)
        }
        let command = ParameterizedRedisCommand<ArrayList<Bool>>(
            CommandType.SCRIPT,
            commandArgs,
            ResponseBuilderFactory.listOfBoolBuilder
        )
        return command
    }

    public func scriptFlush(): ParameterizedRedisCommand<String> {
        let commandArgs = CommandArgs().add(CommandKeyword.FLUSH)
        let command = ParameterizedRedisCommand<String>(
            CommandType.SCRIPT,
            commandArgs,
            ResponseBuilderFactory.stringBuilder
        )
        return command
    }

    public func scriptFlush(flushMode: FlushMode): ParameterizedRedisCommand<String> {
        let commandArgs = CommandArgs().add(CommandKeyword.FLUSH).add(flushMode.getBytes())
        let command = ParameterizedRedisCommand<String>(
            CommandType.SCRIPT,
            commandArgs,
            ResponseBuilderFactory.stringBuilder
        )
        return command
    }

    public func scriptKill(): ParameterizedRedisCommand<String> {
        let commandArgs = CommandArgs().add(CommandKeyword.KILL)
        let command = ParameterizedRedisCommand<String>(
            CommandType.SCRIPT,
            commandArgs,
            ResponseBuilderFactory.stringBuilder
        )
        return command
    }

    public func scriptLoad(script: String): ParameterizedRedisCommand<String> {
        let commandArgs = CommandArgs().add(CommandKeyword.LOAD).add(script)
        let command = ParameterizedRedisCommand<String>(
            CommandType.SCRIPT,
            commandArgs,
            ResponseBuilderFactory.stringBuilder
        )
        return command
    }
}
