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

public interface BitMapCommands {
    func bitcount(key: String): Int64

    func bitcount(key: String, start: Int64, end: Int64): Int64

    func bitcount(key: String, start: Int64, end: Int64, option: BitCountOption): Int64

    func bitfield(key: String, arguments: Array<String>): ?ArrayList<Int64>

    func bitfieldReadonly(key: String, arguments: Array<String>): ArrayList<Int64>

    func bitop(op: BitOP, destKey: String, srcKeys: Array<String>): Int64

    func bitpos(key: String, value: Bool): Int64

    func bitpos(key: String, value: Bool, params: BitPosParams): Int64

    func getbit(key: String, offset: Int64): Bool

    func setbit(key: String, offset: Int64, value: Bool): Bool
}

public interface BitMapCommandsBuilder {
    func bitcount(key: String): ParameterizedRedisCommand<Int64>

    func bitcount(key: String, start: Int64, end: Int64): ParameterizedRedisCommand<Int64>

    func bitcount(key: String, start: Int64, end: Int64, option: BitCountOption): ParameterizedRedisCommand<Int64>

    func bitfield(key: String, arguments: Array<String>): ParameterizedRedisCommand<?ArrayList<Int64>>

    func bitfieldReadonly(key: String, arguments: Array<String>): ParameterizedRedisCommand<ArrayList<Int64>>

    func bitop(op: BitOP, destKey: String, srcKeys: Array<String>): ParameterizedRedisCommand<Int64>

    func bitpos(key: String, value: Bool): ParameterizedRedisCommand<Int64>

    func bitpos(key: String, value: Bool, params: BitPosParams): ParameterizedRedisCommand<Int64>

    func getbit(key: String, offset: Int64): ParameterizedRedisCommand<Bool>

    func setbit(key: String, offset: Int64, value: Bool): ParameterizedRedisCommand<Bool>
}

public class BitCountParams <: CompositeArg {
    private var modifier: ?String = None

    public BitCountParams(let start: Int64, let end: Int64) {
    }

    public func bit(): BitCountParams {
        this.modifier = "BIT"
        return this
    }

    public func byte(): BitCountParams {
        this.modifier = "BYTE"
        return this
    }

    public func buildArgs(commandArgs: CommandArgs): Unit {
        commandArgs.add(IntegerArg(start)).add(IntegerArg(end))
        if (let Some(modifier) <- modifier) {
            commandArgs.add(StringArg(modifier))
        }
    }
}

public enum BitCountOption <: CompositeArg {
    BYTE | BIT

    public func buildArgs(commandArgs: CommandArgs): Unit {
        match (this) {
            case BYTE => commandArgs.add("BYTE")
            case BIT => commandArgs.add("BIT")
        }
    }
}

public class BitPosParams <: CompositeArg {
    private var modifier: ?String = None

    private var endVal: ?Int64 = None

    public BitPosParams(let start: Int64) {
    }

    public func end(endVal: Int64): BitPosParams {
        this.endVal = endVal
        return this
    }

    public func bit(): BitPosParams {
        this.modifier = "BIT"
        return this
    }

    public func byte(): BitPosParams {
        this.modifier = "BYTE"
        return this
    }

    public func buildArgs(commandArgs: CommandArgs): Unit {
        commandArgs.add(IntegerArg(start))
        if (let Some(endVal) <- endVal) {
            commandArgs.add(IntegerArg(endVal))
            if (let Some(modifier) <- modifier) {
                commandArgs.add(StringArg(modifier))
            }
        }
    }
}

public enum BitOP <: CompositeArg {
    AND | OR | XOR | NOT

    public func buildArgs(commandArgs: CommandArgs): Unit {
        match (this) {
            case AND => commandArgs.add(StringArg("AND"))
            case OR => commandArgs.add(StringArg("OR"))
            case XOR => commandArgs.add(StringArg("XOR"))
            case NOT => commandArgs.add(StringArg("NOT"))
        }
    }
}
