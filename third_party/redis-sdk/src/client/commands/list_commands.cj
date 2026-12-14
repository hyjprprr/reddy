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

public interface ListCommands {
    func blmove(source: String, destination: String, fromDir: ListDirection, toDir: ListDirection, timeout: Float64): ?String

    func blmpop(timeout: Float64, direction: ListDirection, keys: Array<String>): ?(String, ArrayList<String>)

    func blmpop(timeout: Float64, direction: ListDirection, count: Int64, keys: Array<String>): ?(String, ArrayList<String>)

    func blpop(timeout: Float64, keys: Array<String>): ?(String, String)

    func blpop(timeout: Int64, keys: Array<String>): ?(String, String)

    func brpop(timeout: Int64, keys: Array<String>): ?(String, String)

    func brpop(timeout: Float64, keys: Array<String>): ?(String, String)

    func brpoplpush(source: String, destination: String, timeout: Int64): ?String

    func lindex(key: String, index: Int64): ?String

    func linsert(key: String, wherePos: ListPosition, pivot: String, value: String): Int64

    func llen(key: String): Int64

    func lmove(source: String, destination: String, fromDir: ListDirection, toDir: ListDirection): ?String

    func lmpop(direction: ListDirection, keys: Array<String>): ?(String, ArrayList<String>)

    func lmpop(direction: ListDirection, count: Int64, keys: Array<String>): ?(String, ArrayList<String>)

    func lpop(key: String): ?String

    func lpop(key: String, count: Int64): ?ArrayList<String>

    func lpos(key: String, value: String): ?Int64

    func lpos(key: String, value: String, args: LPosParams): ?Int64

    func lpos(key: String, value: String, args: LPosParams, count: Int64): ?ArrayList<Int64>

    func lpush(key: String, values: Array<String>): Int64

    func lpushx(key: String, values: Array<String>): Int64

    func lrange(key: String, start: Int64, stop: Int64): ArrayList<String>

    func lrem(key: String, count: Int64, value: String): Int64

    func lset(key: String, index: Int64, value: String): String

    func ltrim(key: String, start: Int64, stop: Int64): String

    func rpop(key: String): ?String

    func rpop(key: String, count: Int64): ?ArrayList<String>

    func rpoplpush(source: String, destination: String): ?String

    func rpush(key: String, values: Array<String>): Int64

    func rpushx(key: String, values: Array<String>): Int64
}

public interface ListCommandsBuilder {
    func blmove(source: String, destination: String, fromDir: ListDirection, toDir: ListDirection, timeout: Float64): ParameterizedRedisCommand<?String>

    func blmpop(timeout: Float64, direction: ListDirection, keys: Array<String>): ParameterizedRedisCommand<?(String, 
        ArrayList<String>)>

    func blmpop(timeout: Float64, direction: ListDirection, count: Int64, keys: Array<String>): ParameterizedRedisCommand<?(String, 
        ArrayList<String>)>

    func blpop(timeout: Float64, keys: Array<String>): ParameterizedRedisCommand<?(String, String)>

    func blpop(timeout: Int64, keys: Array<String>): ParameterizedRedisCommand<?(String, String)>

    func brpop(timeout: Int64, keys: Array<String>): ParameterizedRedisCommand<?(String, String)>

    func brpop(timeout: Float64, keys: Array<String>): ParameterizedRedisCommand<?(String, String)>

    func brpoplpush(source: String, destination: String, timeout: Int64): ParameterizedRedisCommand<?String>

    func lindex(key: String, index: Int64): ParameterizedRedisCommand<?String>

    func linsert(key: String, wherePos: ListPosition, pivot: String, value: String): ParameterizedRedisCommand<Int64>

    func llen(key: String): ParameterizedRedisCommand<Int64>

    func lmove(source: String, destination: String, fromDir: ListDirection, toDir: ListDirection): ParameterizedRedisCommand<?String>

    func lmpop(direction: ListDirection, keys: Array<String>): ParameterizedRedisCommand<?(String, ArrayList<String>)>

    func lmpop(direction: ListDirection, count: Int64, keys: Array<String>): ParameterizedRedisCommand<?(String, 
        ArrayList<String>)>

    func lpop(key: String): ParameterizedRedisCommand<?String>

    func lpop(key: String, count: Int64): ParameterizedRedisCommand<?ArrayList<String>>

    func lpos(key: String, value: String): ParameterizedRedisCommand<?Int64>

    func lpos(key: String, value: String, args: LPosParams): ParameterizedRedisCommand<?Int64>

    func lpos(key: String, value: String, args: LPosParams, count: Int64): ParameterizedRedisCommand<?ArrayList<Int64>>

    func lpush(key: String, values: Array<String>): ParameterizedRedisCommand<Int64>

    func lpushx(key: String, values: Array<String>): ParameterizedRedisCommand<Int64>

    func lrange(key: String, start: Int64, stop: Int64): ParameterizedRedisCommand<ArrayList<String>>

    func lrem(key: String, count: Int64, value: String): ParameterizedRedisCommand<Int64>

    func lset(key: String, index: Int64, value: String): ParameterizedRedisCommand<String>

    func ltrim(key: String, start: Int64, stop: Int64): ParameterizedRedisCommand<String>

    func rpop(key: String): ParameterizedRedisCommand<?String>

    func rpop(key: String, count: Int64): ParameterizedRedisCommand<?ArrayList<String>>

    func rpoplpush(source: String, destination: String): ParameterizedRedisCommand<?String>

    func rpush(key: String, values: Array<String>): ParameterizedRedisCommand<Int64>

    func rpushx(key: String, values: Array<String>): ParameterizedRedisCommand<Int64>
}

public class LPosParams <: CompositeArg {
    private var rankVal: ?Int64 = None
    private var maxlenVal: ?Int64 = None

    public func rank(rank: Int64): LPosParams {
        this.rankVal = rank
        return this
    }

    public func maxlen(maxlen: UInt32): LPosParams {
        this.maxlenVal = Int64(maxlen)
        return this
    }

    public func buildArgs(commandArgs: CommandArgs): Unit {
        if (let Some(maxlen) <- maxlenVal) {
            commandArgs.add(CommandKeyword.MAXLEN)
            commandArgs.add(IntegerArg(maxlen))
        }

        if (let Some(rank) <- rankVal) {
            commandArgs.add(CommandKeyword.RANK)
            commandArgs.add(IntegerArg(rank))
        }
    }
}

public enum ListPosition <: CompositeArg {
    BEFORE | AFTER

    public func buildArgs(commandArgs: CommandArgs): Unit {
        match (this) {
            case BEFORE => commandArgs.add(CommandKeyword.BEFORE)
            case AFTER => commandArgs.add(CommandKeyword.AFTER)
        }
    }
}

public enum ListDirection <: CompositeArg {
    LEFT | RIGHT

    public func buildArgs(commandArgs: CommandArgs): Unit {
        match (this) {
            case LEFT => commandArgs.add(CommandKeyword.LEFT)
            case RIGHT => commandArgs.add(CommandKeyword.RIGHT)
        }
    }
}
