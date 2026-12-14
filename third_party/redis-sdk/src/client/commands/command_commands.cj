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

public interface CommandCommands {
    func commandCount(): Int64

    func commandDocs(commands: Array<String>): HashMap<String, CommandDocument>

    func commandGetKeys(command: Array<String>): ArrayList<String>

    func commandGetKeysAndFlags(command: Array<String>): ArrayList<(String, ArrayList<String>)>

    func commandInfo(commands: Array<String>): HashMap<String, CommandInfo>

    func commandList(): ArrayList<String>

    func commandListFilterBy(filterByParams: CommandListFilterByParams): ArrayList<String>
}

public interface CommandCommandsBuilder {
    func commandCount(): ParameterizedRedisCommand<Int64>

    func commandDocs(commands: Array<String>): ParameterizedRedisCommand<HashMap<String, CommandDocument>>

    func commandGetKeys(command: Array<String>): ParameterizedRedisCommand<ArrayList<String>>

    func commandGetKeysAndFlags(command: Array<String>): ParameterizedRedisCommand<ArrayList<(String, ArrayList<String>)>>

    func commandInfo(commands: Array<String>): ParameterizedRedisCommand<HashMap<String, CommandInfo>>

    func commandList(): ParameterizedRedisCommand<ArrayList<String>>

    func commandListFilterBy(filterByParams: CommandListFilterByParams): ParameterizedRedisCommand<ArrayList<String>>
}

public class CommandListFilterByParams <: CompositeArg {
    private var filterType: ?CommandKeyword = None

    private var filterValue: ?String = None

    public func filterByModule(moduleName: String): CommandListFilterByParams {
        filterType = CommandKeyword.MODULE
        this.filterValue = moduleName
        return this
    }

    public func filterByAclCat(category: String): CommandListFilterByParams {
        filterType = CommandKeyword.ACLCAT
        this.filterValue = category
        return this
    }

    public func filterByPattern(pattern: String): CommandListFilterByParams {
        filterType = CommandKeyword.PATTERN
        this.filterValue = pattern
        return this
    }

    public func buildArgs(commandArgs: CommandArgs): Unit {
        if (let Some(filterType) <- filterType) {
            if (let Some(filterValue) <- filterValue) {
                commandArgs.add(CommandKeyword.FILTERBY)
                commandArgs.add(filterType)
                commandArgs.add(StringArg(filterValue))
            }
        }
    }
}

public class CommandInfo <: ToString {
    private let arity: Int64
    private let flags: ArrayList<String>
    private let firstKey: Int64
    private let lastKey: Int64
    private let step: Int64
    private let aclCategories: ArrayList<String>
    private let tips: ArrayList<String>
    private let subcommands: ArrayList<String>

    public CommandInfo(
        arity: Int64,
        flags: ArrayList<String>,
        firstKey: Int64,
        lastKey: Int64,
        step: Int64,
        aclCategories: ArrayList<String>,
        tips: ArrayList<String>,
        subcommands: ArrayList<String>
    ) {
        this.arity = arity
        this.flags = flags
        this.firstKey = firstKey
        this.lastKey = lastKey
        this.step = step
        this.aclCategories = aclCategories
        this.tips = tips
        this.subcommands = subcommands
    }

    /**
     * Arity is the number of arguments a command expects. It follows a simple pattern:
     * A positive integer means a fixed number of arguments.
     * A negative integer means a minimal number of arguments.
     *
     * Examples:
     *
     * GET's arity is 2 since the command only accepts one argument and always has the format GET _key_.
     * MGET's arity is -2 since the command accepts at least one argument, but possibly multiple ones: MGET _key1_ [key2] [key3] ....
     */
    public func getArity(): Int64 {
        return arity
    }

    /**
     * Command flags
     */
    public func getFlags(): ArrayList<String> {
        return flags
    }

    /**
     * The position of the command's first key name argument
     */
    public func getFirstKey(): Int64 {
        return firstKey
    }

    /**
     * The position of the command's last key name argument
     * Commands that accept a single key have both first key and last key set to 1
     */
    public func getLastKey(): Int64 {
        return lastKey
    }

    /**
     * This value is the step, or increment, between the first key and last key values where the keys are
     */
    public func getStep(): Int64 {
        return step
    }

    /**
     * An array of simple strings that are the ACL categories to which the command belongs
     */
    public func getAclCategories(): ArrayList<String> {
        return aclCategories
    }

    /**
     * Helpful information about the command
     */
    public func getTips(): ArrayList<String> {
        return tips
    }

    /**
     * All the command's subcommands, if any
     */
    public func getSubcommands(): ArrayList<String> {
        return subcommands
    }

    public func toString() {
        let builder = StringBuilder()
        builder.append("arity")
        builder.append(": ")
        builder.append(arity)
        builder.append("\n")

        builder.append("flags")
        builder.append(": ")
        for (index in 0..flags.size) {
            builder.append(flags[index])
            if (index < flags.size - 1) {
                builder.append(", ")
            }
        }
        builder.append("\n")

        builder.append("firstKey")
        builder.append(": ")
        builder.append(firstKey)
        builder.append("\n")

        builder.append("lastKey")
        builder.append(": ")
        builder.append(lastKey)
        builder.append("\n")

        builder.append("step")
        builder.append(": ")
        builder.append(step)
        builder.append("\n")

        builder.append("aclCategories")
        builder.append(": ")
        for (index in 0..aclCategories.size) {
            builder.append(aclCategories[index])
            if (index < aclCategories.size - 1) {
                builder.append(", ")
            }
        }
        builder.append("\n")

        builder.append("tips")
        builder.append(": ")
        for (index in 0..tips.size) {
            builder.append(tips[index])
            if (index < tips.size - 1) {
                builder.append(", ")
            }
        }
        builder.append("\n")

        builder.append("subcommands")
        builder.append(": ")
        for (index in 0..subcommands.size) {
            builder.append(subcommands[index])
            if (index < subcommands.size - 1) {
                builder.append(", ")
            }
        }
        builder.append("\n")

        return builder.toString()
    }
}

public class CommandDocument <: ToString {
    private static let SUMMARY_STR = "summary"
    private static let SINCE_STR = "since"
    private static let GROUP_STR = "group"
    private static let COMPLEXITY_STR = "complexity"
    private static let HISTORY_STR = "history"

    private var summary: String
    private var since: String
    private var group: String
    private var complexity: String
    private var histories: ArrayList<String>

    public init(summary: String, since: String, group: String, complexity: String, histories: ArrayList<String>) {
        this.summary = summary
        this.since = since
        this.group = group
        this.complexity = complexity
        this.histories = histories
    }

    public init(map: HashMap<String, Any>) {
        this.summary = ResponseBuilderHelper.getValueFromMap<String>(map, SUMMARY_STR)
        this.since = ResponseBuilderHelper.getValueFromMap<String>(map, SINCE_STR)
        this.group = ResponseBuilderHelper.getValueFromMap<String>(map, GROUP_STR)
        this.complexity = ResponseBuilderHelper.getValueFromMap<String>(map, COMPLEXITY_STR)
        if (let Some(histories) <- map.get(HISTORY_STR)) {
            this.histories = ResponseBuilderHelper.getValueFromMap<ArrayList<String>>(map, HISTORY_STR)
        } else {
            this.histories = ArrayList<String>()
        }
    }

    public func getSummary(): String {
        return summary
    }

    public func getSince(): String {
        return since
    }

    public func getGroup(): String {
        return group
    }

    public func getComplexity(): String {
        return complexity
    }

    public func getHistory(): ArrayList<String> {
        return this.histories
    }

    public func toString() {
        let builder = StringBuilder()
        builder.append(SUMMARY_STR)
        builder.append(": ")
        builder.append(summary)
        builder.append("\n")

        builder.append(SINCE_STR)
        builder.append(": ")
        builder.append(since)
        builder.append("\n")

        builder.append(GROUP_STR)
        builder.append(": ")
        builder.append(group)
        builder.append("\n")

        builder.append(COMPLEXITY_STR)
        builder.append(": ")
        builder.append(complexity)
        builder.append("\n")

        if (histories.size > 0) {
            builder.append(HISTORY_STR)
            builder.append(": ")
            for (history in histories) {
                builder.append(history)
                builder.append("\n")
            }
        }

        builder.append("\n")
        return builder.toString()
    }
}
