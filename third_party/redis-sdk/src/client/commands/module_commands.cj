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

public interface ModuleCommands {

    /**
     * Load and initialize the Redis module from the dynamic library specified by the path argument.
     *
     * @param path should be the absolute path of the library, including the full filename
     * @return OK
     */
    func moduleLoad(path: String): String

    /**
     * Load and initialize the Redis module from the dynamic library specified by the path argument.
     *
     * @param path should be the absolute path of the library, including the full filename
     * @param args additional arguments are passed unmodified to the module
     * @return OK
     */
    func moduleLoad(path: String, args: Array<String>): String

    /**
     * Loads a module from a dynamic library at runtime with configuration directives.
     * <p>
     * This is an extended version of the MODULE LOAD command.
     * <p>
     * It loads and initializes the Redis module from the dynamic library specified by the path
     * argument. The path should be the absolute path of the library, including the full filename.
     * <p>
     * You can use the optional CONFIG argument to provide the module with configuration directives.
     * Any additional arguments that follow the ARGS keyword are passed unmodified to the module.
     *
     * @param path should be the absolute path of the library, including the full filename
     * @param params as in description
     * @return OK
     */
    func moduleLoadEx(path: String, params: ModuleLoadExParams): String

    /**
     * Unload the module specified by name. Note that the module's name is reported by the
     * {@link ModuleCommands#moduleList() MODULE LIST} command, and may differ from the dynamic
     * library's filename.
     *
     * @param name
     * @return OK
     */
    func moduleUnload(name: String): String

    /**
     * Return information about the modules loaded to the server.
     *
     * @return list of {@link Module}
     */
    func moduleList(): ArrayList<Module>
}

public interface ModuleCommandsBuilder {
    func moduleLoad(path: String): ParameterizedRedisCommand<String>

    func moduleLoad(path: String, args: Array<String>): ParameterizedRedisCommand<String>

    func moduleLoadEx(path: String, params: ModuleLoadExParams): ParameterizedRedisCommand<String>

    func moduleUnload(name: String): ParameterizedRedisCommand<String>

    func moduleList(): ParameterizedRedisCommand<ArrayList<Module>>
}

public class ModuleLoadExParams <: CompositeArg {
    private let configs = ArrayList<(String, String)>()
    private let args = ArrayList<String>()

    public func config(name: String, value: String): ModuleLoadExParams {
        this.configs.add((name, value));
        return this
    }

    public func arg(arg: String): ModuleLoadExParams {
        this.args.add(arg);
        return this;
    }

    public func buildArgs(commandArgs: CommandArgs): Unit {
        if (!configs.isEmpty()) {
            for ((name, value) in configs) {
                commandArgs.add(CommandKeyword.CONFIG).add(StringArg(name)).add(StringArg(value))
            }
        }

        if (!args.isEmpty()) {
            commandArgs.add(CommandKeyword.ARGS)
            for (arg in args) {
                commandArgs.add(StringArg(arg))
            }
        }
    }
}

public class Module <: Equatable<Module> & Hashable {
    private static let NAME_STR = "name"
    private static let VERSION_STR = "ver"
    private static let PATH_STR = "path"
    private static let ARRG_STR = "args"

    private let name: String
    private let version: Int64
    private let path: String
    private let args: ArrayList<String>

    public init(name: String, version: Int64, path: String, args: ArrayList<String>) {
        this.name = name
        this.version = version
        this.path = path
        this.args = args
    }

    public init(map: HashMap<String, Any>) {
        this.name = ResponseBuilderHelper.getValueFromMap<String>(map, NAME_STR)
        this.version = ResponseBuilderHelper.getValueFromMap<Int64>(map, VERSION_STR)
        this.path = ResponseBuilderHelper.getValueFromMap<String>(map, PATH_STR)
        if (let Some(args) <- map.get(ARRG_STR)) {
            this.args = ResponseBuilderHelper.getValueFromMap<ArrayList<String>>(map, ARRG_STR)
        } else {
            this.args = ArrayList<String>()
        }
    }

    public func getName(): String {
        return name
    }

    public func getVersion(): Int64 {
        return version
    }

    public operator override func ==(other: Module): Bool {
        return name == other.name && version == other.version
    }

    public operator override func !=(other: Module): Bool {
        return name != other.name || version == other.version
    }

    @OverflowWrapping
    public override func hashCode(): Int64 {
        var result = 31 * name.hashCode() + version
        return result;
    }
}
