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

public interface ClientCommands {
    func clientKill(ipPort: String): String

    func clientKill(ip: String, port: Int64): String

    func clientKill(params: ClientKillParams): Int64

    func clientGetname(): ?String

    func clientList(): String

    func clientList(clientType: ClientType): String

    func clientList(clientIds: Array<Int64>): String

    func clientInfo(): String

    func clientSetInfo(attr: ClientAttributeOption, value: String): String

    func clientSetname(name: String): String

    func clientId(): Int64

    func clientUnblock(clientId: Int64): Int64

    func clientUnblock(clientId: Int64, unblockType: UnblockType): Int64

    func clientPause(timeout: Int64): String

    func clientPause(timeout: Int64, mode: ClientPauseMode): String

    func clientUnpause(): String

    func clientNoEvictOn(): String

    func clientNoEvictOff(): String

    func clientNoTouchOn(): String

    func clientNoTouchOff(): String
}

public interface ClientCommandsBuilder {
    func clientKill(ipPort: String): ParameterizedRedisCommand<String>

    func clientKill(ip: String, port: Int64): ParameterizedRedisCommand<String>

    func clientKill(params: ClientKillParams): ParameterizedRedisCommand<Int64>

    func clientGetname(): ParameterizedRedisCommand<?String>

    func clientList(): ParameterizedRedisCommand<String>

    func clientList(clientType: ClientType): ParameterizedRedisCommand<String>

    func clientList(clientIds: Array<Int64>): ParameterizedRedisCommand<String>

    func clientInfo(): ParameterizedRedisCommand<String>

    func clientSetInfo(attr: ClientAttributeOption, value: String): ParameterizedRedisCommand<String>

    func clientSetname(name: String): ParameterizedRedisCommand<String>

    func clientId(): ParameterizedRedisCommand<Int64>

    func clientUnblock(clientId: Int64): ParameterizedRedisCommand<Int64>

    func clientUnblock(clientId: Int64, unblockType: UnblockType): ParameterizedRedisCommand<Int64>

    func clientPause(timeout: Int64): ParameterizedRedisCommand<String>

    func clientPause(timeout: Int64, mode: ClientPauseMode): ParameterizedRedisCommand<String>

    func clientUnpause(): ParameterizedRedisCommand<String>

    func clientNoEvictOn(): ParameterizedRedisCommand<String>

    func clientNoEvictOff(): ParameterizedRedisCommand<String>

    func clientNoTouchOn(): ParameterizedRedisCommand<String>

    func clientNoTouchOff(): ParameterizedRedisCommand<String>
}

public class ClientKillParams <: CompositeArg {
    private var idVal: ?Int64 = None

    private var typeVal: ?ClientType = None

    private var addrVal: ?String = None

    private var laddrVal: ?String = None

    private var userVal: ?String = None

    private var skipMeVal: ?Bool = None

    public func id(clientId: Int64): ClientKillParams {
        this.idVal = clientId
        return this
    }

    public func clientType(clientType: ClientType): ClientKillParams {
        this.typeVal = clientType
        return this
    }

    public func addr(addr: String): ClientKillParams {
        this.addrVal = addr
        return this
    }

    public func addr(ip: String, port: Int64): ClientKillParams {
        this.addrVal = ip + ":" + port.toString()
        return this
    }

    public func laddr(laddr: String): ClientKillParams {
        this.laddrVal = laddr
        return this
    }

    public func laddr(ip: String, port: Int64): ClientKillParams {
        this.laddrVal = ip + ":" + port.toString()
        return this
    }

    public func user(user: String): ClientKillParams {
        this.userVal = user
        return this
    }

    public func skipMe(): ClientKillParams {
        this.skipMeVal = true
        return this
    }

    public func skipMe(skipMe: Bool): ClientKillParams {
        this.skipMeVal = skipMe
        return this
    }

    public func buildArgs(commandArgs: CommandArgs): Unit {
        if (let Some(id) <- idVal) {
            commandArgs.add(CommandKeyword.ID).add(IntegerArg(id))
        }

        if (let Some(typeVal) <- typeVal) {
            commandArgs.add(CommandKeyword.TYPE).add(BytesArg(typeVal.getBytes()))
        }

        if (let Some(user) <- userVal) {
            commandArgs.add(CommandKeyword.USER).add(StringArg(user))
        }

        if (let Some(addr) <- addrVal) {
            commandArgs.add(CommandKeyword.ADDR).add(StringArg(addr));
        }

        if (let Some(laddr) <- laddrVal) {
            commandArgs.add(CommandKeyword.LADDR).add(StringArg(laddr));
        }

        if (let Some(skipme) <- skipMeVal) {
            if (skipme) {
                commandArgs.add(CommandKeyword.SKIPME).add(StringArg("YES"))
            } else {
                commandArgs.add(CommandKeyword.SKIPME).add(StringArg("NO"))
            }
        }
    }
}

public enum ClientType <: ProtocolKeyword {
    NORMAL | MASTER | SLAVE | REPLICA | PUBSUB

    /**
     *
     * @return byte[] encoded representation.
     */
    public func getBytes(): Array<Byte> {
        return name().toArray()
    }

    /**
     *
     * @return name of the command.
     */
    public func name(): String {
        match (this) {
            case NORMAL => "NORMAL"
            case MASTER => "MASTER"
            case SLAVE => "SLAVE"
            case REPLICA => "REPLICA"
            case PUBSUB => "PUBSUB"
        }
    }
}

public enum UnblockType <: ProtocolKeyword {
    TIMEOUT | ERROR

    /**
     *
     * @return byte[] encoded representation.
     */
    public func getBytes(): Array<Byte> {
        return name().toArray()
    }

    /**
     *
     * @return name of the command.
     */
    public func name(): String {
        match (this) {
            case TIMEOUT => "TIMEOUT"
            case ERROR => "ERROR"
        }
    }
}

public enum ClientPauseMode <: ProtocolKeyword {
    ALL | WRITE

    /**
     *
     * @return byte[] encoded representation.
     */
    public func getBytes(): Array<Byte> {
        return name().toArray()
    }

    /**
     *
     * @return name of the command.
     */
    public func name(): String {
        match (this) {
            case ALL => "ALL"
            case WRITE => "WRITE"
        }
    }
}

public enum ClientAttributeOption <: ProtocolKeyword {
    LIB_NAME | LIB_VER

    /**
     *
     * @return byte[] encoded representation.
     */
    public func getBytes(): Array<Byte> {
        return name().toArray()
    }

    /**
     *
     * @return name of the command.
     */
    public func name(): String {
        match (this) {
            case LIB_NAME => "LIB-NAME"
            case LIB_VER => "LIB-VER"
        }
    }
}
