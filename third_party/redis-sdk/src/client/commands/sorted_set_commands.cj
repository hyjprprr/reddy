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

public interface SortedSetCommands {
    func bzmpop(timeout: Int64, args: SortedSetOption, keys: Array<String>): ?(String, (String, Float64))

    func bzmpop(timeout: Int64, args: SortedSetOption, count: Int64, keys: Array<String>): ?(String, ArrayList<(String, 
        Float64)>)

    func bzpopmax(timeout: Int64, keys: Array<String>): ?(String, (String, Float64))

    func zadd(key: String, score: Float64, member: String): ?Int64

    func zadd(key: String, score: Float64, member: String, params: ZAddParams): ?Int64

    func zadd(key: String, scoreMembers: Map<String, Float64>): ?Int64

    func zadd(key: String, scoreMembers: Map<String, Float64>, params: ZAddParams): ?Int64

    func zaddIncr(key: String, score: Float64, member: String, params: ZAddParams): ?Float64

    func zscore(key: String, member: String): ?Float64

    func bzpopmin(timeout: Int64, keys: Array<String>): ?(String, (String, Float64))

    func zcard(key: String): Int64

    func zcount(key: String, min: Float64, max: Float64): Int64

    func zcount(key: String, min: String, max: String): Int64

    func zdiff(keys: Array<String>): ArrayList<String>

    func zdiffWithScores(keys: Array<String>): ArrayList<(String, Float64)>

    func zdiffstore(dstKey: String, keys: Array<String>): Int64

    func zrange(key: String, start: Int64, stop: Int64): ArrayList<String>

    func zrange(key: String, params: ZRangeParams): ArrayList<String>

    func zrangeWithScores(key: String, params: ZRangeParams): ArrayList<(String, Float64)>

    func zrangeWithScores(key: String, start: Int64, stop: Int64): ArrayList<(String, Float64)>

    func zincrby(key: String, increment: Float64, member: String): Float64

    func zincrby(key: String, increment: Float64, member: String, params: ZIncrByParams): ?Float64

    func zinter(params: ZParams, keys: Array<String>): ArrayList<String>

    func zinterWithScores(params: ZParams, keys: Array<String>): ArrayList<(String, Float64)>

    func zintercard(keys: Array<String>): Int64

    func zintercard(limit: Int64, keys: Array<String>): Int64

    func zinterstore(dstKey: String, sets: Array<String>): Int64

    func zinterstore(dstKey: String, params: ZParams, sets: Array<String>): Int64

    func zlexcount(key: String, min: String, max: String): Int64

    func zmpop(args: SortedSetOption, keys: Array<String>): ?(String, (String, Float64))

    func zmpop(args: SortedSetOption, count: Int64, keys: Array<String>): ?(String, ArrayList<(String, Float64)>)

    func zmscore(key: String, members: Array<String>): ArrayList<?Float64>

    func zpopmax(key: String): ?(String, Float64)

    func zpopmax(key: String, count: Int64): ArrayList<(String, Float64)>

    func zpopmin(key: String): ?(String, Float64)

    func zpopmin(key: String, count: Int64): ArrayList<(String, Float64)>

    func zrandmember(key: String): ?String

    func zrandmember(key: String, count: Int64): ArrayList<String>

    func zrandmemberWithScores(key: String, count: Int64): ArrayList<(String, Float64)>

    func zrangeByLex(key: String, min: String, max: String): ArrayList<String>

    func zrangeByLex(key: String, min: String, max: String, offset: Int64, count: Int64): ArrayList<String>

    func zrangeByScore(key: String, min: String, max: String): ArrayList<String>

    func zrangeByScore(key: String, min: String, max: String, offset: Int64, count: Int64): ArrayList<String>

    func zrangeByScoreWithScores(key: String, min: String, max: String): ArrayList<(String, Float64)>

    func zrangeByScoreWithScores(key: String, min: String, max: String, offset: Int64, count: Int64): ArrayList<(String, 
        Float64)>

    func zrangeByScore(key: String, min: Float64, max: Float64): ArrayList<String>

    func zrangeByScore(key: String, min: Float64, max: Float64, offset: Int64, count: Int64): ArrayList<String>

    func zrangeByScoreWithScores(key: String, min: Float64, max: Float64): ArrayList<(String, Float64)>

    func zrangeByScoreWithScores(key: String, min: Float64, max: Float64, offset: Int64, count: Int64): ArrayList<(String, 
        Float64)>

    func zrangestore(dest: String, src: String, params: ZRangeParams): Int64

    func zrank(key: String, member: String): ?Int64

    func zrankWithScore(key: String, member: String): ?(Int64, Float64)

    func zrem(key: String, members: Array<String>): Int64

    func zremrangeByLex(key: String, min: String, max: String): Int64

    func zremrangeByRank(key: String, start: Int64, stop: Int64): Int64

    func zremrangeByScore(key: String, min: Float64, max: Float64): Int64

    func zremrangeByScore(key: String, min: String, max: String): Int64

    func zrevrange(key: String, start: Int64, stop: Int64): ArrayList<String>

    func zrevrangeWithScores(key: String, start: Int64, stop: Int64): ArrayList<(String, Float64)>

    func zrevrangeByLex(key: String, min: String, max: String): ArrayList<String>

    func zrevrangeByLex(key: String, min: String, max: String, offset: Int64, count: Int64): ArrayList<String>

    func zrevrangeByScore(key: String, min: String, max: String): ArrayList<String>

    func zrevrangeByScore(key: String, min: String, max: String, offset: Int64, count: Int64): ArrayList<String>

    func zrevrangeByScoreWithScores(key: String, min: String, max: String): ArrayList<(String, Float64)>

    func zrevrangeByScoreWithScores(key: String, min: String, max: String, offset: Int64, count: Int64): ArrayList<(String, 
        Float64)>

    func zrevrangeByScore(key: String, min: Float64, max: Float64): ArrayList<String>

    func zrevrangeByScore(key: String, min: Float64, max: Float64, offset: Int64, count: Int64): ArrayList<String>

    func zrevrangeByScoreWithScores(key: String, min: Float64, max: Float64): ArrayList<(String, Float64)>

    func zrevrangeByScoreWithScores(key: String, min: Float64, max: Float64, offset: Int64, count: Int64): ArrayList<(String, 
        Float64)>

    func zrevrank(key: String, member: String): ?Int64

    func zrevrankWithScore(key: String, member: String): ?(Int64, Float64)

    func zscan(key: String, cursor: String): (String, ArrayList<(String, Float64)>)

    func zscan(key: String, cursor: String, params: ScanParams): (String, ArrayList<(String, Float64)>)

    func zunion(params: ZParams, keys: Array<String>): ArrayList<String>

    func zunionWithScores(params: ZParams, keys: Array<String>): ArrayList<(String, Float64)>

    func zunionstore(dstKey: String, keys: Array<String>): Int64

    func zunionstore(dstKey: String, params: ZParams, keys: Array<String>): Int64
}

public interface SortedSetCommandsBuilder {
    func bzmpop(timeout: Int64, args: SortedSetOption, keys: Array<String>): ParameterizedRedisCommand<?(String, (String, 
        Float64))>

    func bzmpop(timeout: Int64, args: SortedSetOption, count: Int64, keys: Array<String>): ParameterizedRedisCommand<?(String, 
        ArrayList<(String, Float64)>)>

    func zadd(key: String, score: Float64, member: String): ParameterizedRedisCommand<?Int64>

    func zadd(key: String, score: Float64, member: String, params: ZAddParams): ParameterizedRedisCommand<?Int64>

    func zadd(key: String, scoreMembers: Map<String, Float64>): ParameterizedRedisCommand<?Int64>

    func zadd(key: String, scoreMembers: Map<String, Float64>, params: ZAddParams): ParameterizedRedisCommand<?Int64>

    func zaddIncr(key: String, score: Float64, member: String, params: ZAddParams): ParameterizedRedisCommand<?Float64>

    func zscore(key: String, member: String): ParameterizedRedisCommand<?Float64>

    func bzpopmax(timeout: Int64, keys: Array<String>): ParameterizedRedisCommand<?(String, (String, Float64))>

    func bzpopmin(timeout: Int64, keys: Array<String>): ParameterizedRedisCommand<?(String, (String, Float64))>

    func zcard(key: String): ParameterizedRedisCommand<Int64>

    func zcount(key: String, min: Float64, max: Float64): ParameterizedRedisCommand<Int64>

    func zcount(key: String, min: String, max: String): ParameterizedRedisCommand<Int64>

    func zdiff(keys: Array<String>): ParameterizedRedisCommand<ArrayList<String>>

    func zdiffWithScores(keys: Array<String>): ParameterizedRedisCommand<ArrayList<(String, Float64)>>

    func zdiffstore(dstKey: String, keys: Array<String>): ParameterizedRedisCommand<Int64>

    func zrange(key: String, start: Int64, stop: Int64): ParameterizedRedisCommand<ArrayList<String>>

    func zrange(key: String, params: ZRangeParams): ParameterizedRedisCommand<ArrayList<String>>

    func zrangeWithScores(key: String, start: Int64, stop: Int64): ParameterizedRedisCommand<ArrayList<(String, Float64)>>

    func zrangeWithScores(key: String, params: ZRangeParams): ParameterizedRedisCommand<ArrayList<(String, Float64)>>

    func zincrby(key: String, increment: Float64, member: String): ParameterizedRedisCommand<Float64>

    func zincrby(key: String, increment: Float64, member: String, params: ZIncrByParams): ParameterizedRedisCommand<?Float64>

    func zinter(params: ZParams, keys: Array<String>): ParameterizedRedisCommand<ArrayList<String>>

    func zinterWithScores(params: ZParams, keys: Array<String>): ParameterizedRedisCommand<ArrayList<(String, Float64)>>

    func zintercard(keys: Array<String>): ParameterizedRedisCommand<Int64>

    func zintercard(limit: Int64, keys: Array<String>): ParameterizedRedisCommand<Int64>

    func zinterstore(dstKey: String, sets: Array<String>): ParameterizedRedisCommand<Int64>

    func zinterstore(dstKey: String, params: ZParams, sets: Array<String>): ParameterizedRedisCommand<Int64>

    func zlexcount(key: String, min: String, max: String): ParameterizedRedisCommand<Int64>

    func zmpop(args: SortedSetOption, keys: Array<String>): ParameterizedRedisCommand<?(String, (String, Float64))>

    func zmpop(args: SortedSetOption, count: Int64, keys: Array<String>): ParameterizedRedisCommand<?(String, ArrayList<(String, 
        Float64)>)>

    func zmscore(key: String, members: Array<String>): ParameterizedRedisCommand<ArrayList<?Float64>>

    func zpopmax(key: String): ParameterizedRedisCommand<?(String, Float64)>

    func zpopmax(key: String, count: Int64): ParameterizedRedisCommand<ArrayList<(String, Float64)>>

    func zpopmin(key: String): ParameterizedRedisCommand<?(String, Float64)>

    func zpopmin(key: String, count: Int64): ParameterizedRedisCommand<ArrayList<(String, Float64)>>

    func zrandmember(key: String): ParameterizedRedisCommand<?String>

    func zrandmember(key: String, count: Int64): ParameterizedRedisCommand<ArrayList<String>>

    func zrandmemberWithScores(key: String, count: Int64): ParameterizedRedisCommand<ArrayList<(String, Float64)>>

    func zrangeByLex(key: String, min: String, max: String): ParameterizedRedisCommand<ArrayList<String>>

    func zrangeByLex(key: String, min: String, max: String, offset: Int64, count: Int64): ParameterizedRedisCommand<ArrayList<String>>

    func zrangeByScore(key: String, min: String, max: String): ParameterizedRedisCommand<ArrayList<String>>

    func zrangeByScore(key: String, min: String, max: String, offset: Int64, count: Int64): ParameterizedRedisCommand<ArrayList<String>>

    func zrangeByScore(key: String, min: Float64, max: Float64): ParameterizedRedisCommand<ArrayList<String>>

    func zrangeByScore(key: String, min: Float64, max: Float64, offset: Int64, count: Int64): ParameterizedRedisCommand<ArrayList<String>>

    func zrangeByScoreWithScores(key: String, min: String, max: String): ParameterizedRedisCommand<ArrayList<(String, 
        Float64)>>

    func zrangeByScoreWithScores(key: String, min: String, max: String, offset: Int64, count: Int64): ParameterizedRedisCommand<ArrayList<(String, 
        Float64)>>

    func zrangeByScoreWithScores(key: String, min: Float64, max: Float64): ParameterizedRedisCommand<ArrayList<(String, 
        Float64)>>

    func zrangeByScoreWithScores(key: String, min: Float64, max: Float64, offset: Int64, count: Int64): ParameterizedRedisCommand<ArrayList<(String, 
        Float64)>>

    func zrangestore(dest: String, src: String, params: ZRangeParams): ParameterizedRedisCommand<Int64>

    func zrank(key: String, member: String): ParameterizedRedisCommand<?Int64>

    func zrankWithScore(key: String, member: String): ParameterizedRedisCommand<?(Int64, Float64)>

    func zrem(key: String, members: Array<String>): ParameterizedRedisCommand<Int64>

    func zremrangeByLex(key: String, min: String, max: String): ParameterizedRedisCommand<Int64>

    func zremrangeByRank(key: String, start: Int64, stop: Int64): ParameterizedRedisCommand<Int64>

    func zremrangeByScore(key: String, min: Float64, max: Float64): ParameterizedRedisCommand<Int64>

    func zremrangeByScore(key: String, min: String, max: String): ParameterizedRedisCommand<Int64>

    func zrevrange(key: String, start: Int64, stop: Int64): ParameterizedRedisCommand<ArrayList<String>>

    func zrevrangeWithScores(key: String, start: Int64, stop: Int64): ParameterizedRedisCommand<ArrayList<(String, 
        Float64)>>

    func zrevrangeByLex(key: String, min: String, max: String): ParameterizedRedisCommand<ArrayList<String>>

    func zrevrangeByLex(key: String, min: String, max: String, offset: Int64, count: Int64): ParameterizedRedisCommand<ArrayList<String>>

    func zrevrangeByScore(key: String, min: String, max: String): ParameterizedRedisCommand<ArrayList<String>>

    func zrevrangeByScore(key: String, min: String, max: String, offset: Int64, count: Int64): ParameterizedRedisCommand<ArrayList<String>>

    func zrevrangeByScore(key: String, min: Float64, max: Float64): ParameterizedRedisCommand<ArrayList<String>>

    func zrevrangeByScore(key: String, min: Float64, max: Float64, offset: Int64, count: Int64): ParameterizedRedisCommand<ArrayList<String>>

    func zrevrangeByScoreWithScores(key: String, min: String, max: String): ParameterizedRedisCommand<ArrayList<(String, 
        Float64)>>

    func zrevrangeByScoreWithScores(key: String, min: String, max: String, offset: Int64, count: Int64): ParameterizedRedisCommand<ArrayList<(String, 
        Float64)>>

    func zrevrangeByScoreWithScores(key: String, min: Float64, max: Float64): ParameterizedRedisCommand<ArrayList<(String, 
        Float64)>>

    func zrevrangeByScoreWithScores(key: String, min: Float64, max: Float64, offset: Int64, count: Int64): ParameterizedRedisCommand<ArrayList<(String, 
        Float64)>>

    func zrevrank(key: String, member: String): ParameterizedRedisCommand<?Int64>

    func zrevrankWithScore(key: String, member: String): ParameterizedRedisCommand<?(Int64, Float64)>

    func zscan(key: String, cursor: String): ParameterizedRedisCommand<(String, ArrayList<(String, Float64)>)>

    func zscan(key: String, cursor: String, params: ScanParams): ParameterizedRedisCommand<(String, ArrayList<(String, 
        Float64)>)>

    func zunion(params: ZParams, keys: Array<String>): ParameterizedRedisCommand<ArrayList<String>>

    func zunionWithScores(params: ZParams, keys: Array<String>): ParameterizedRedisCommand<ArrayList<(String, Float64)>>

    func zunionstore(dstKey: String, keys: Array<String>): ParameterizedRedisCommand<Int64>

    func zunionstore(dstKey: String, params: ZParams, keys: Array<String>): ParameterizedRedisCommand<Int64>
}

public class ZIncrByParams <: CompositeArg {
    private var existance: ?CommandKeyword = None

    public init() {
    }

    public func nx(): ZIncrByParams {
        existance = CommandKeyword.NX
        return this
    }

    public func xx(): ZIncrByParams {
        existance = CommandKeyword.XX
        return this
    }

    public func buildArgs(commandArgs: CommandArgs): Unit {
        if (let Some(existance) <- existance) {
            commandArgs.add(existance)
        }
        commandArgs.add(CommandKeyword.INCR)
    }
}

public class ZRangeParams <: CompositeArg {
    private var by: ?CommandKeyword = None
    private let min: CommandArg
    private let max: CommandArg
    private var revVal = false
    private var limitVal = false
    private var offset = 0
    private var count = 0

    public init(min: Int64, max: Int64) {
        this.by = CommandKeyword.BYSCORE
        this.min = IntegerArg(min)
        this.max = IntegerArg(max)
    }

    public static func zrangeParams(min: Int64, max: Int64): ZRangeParams {
        return ZRangeParams(min, max)
    }

    public init(min: Float64, max: Float64) {
        this.by = CommandKeyword.BYSCORE
        this.min = DoubleArg(min)
        this.max = DoubleArg(max)
    }

    public static func zrangeParams(min: Float64, max: Float64): ZRangeParams {
        return ZRangeParams(min, max)
    }

    public static func zrangeByScoreParams(min: Float64, max: Float64): ZRangeParams {
        return ZRangeParams(min, max)
    }

    public init(by: ?CommandKeyword, min: CommandArg, max: CommandArg) {
        if (let Some(by) <- by) {
            if (by != CommandKeyword.BYSCORE && by != CommandKeyword.BYLEX) {
                throw RedisException("by is not a valid ZRANGE type argument.")
            }
        }
        this.by = by
        this.min = min
        this.max = max
    }

    public init(by: ?CommandKeyword, min: String, max: String) {
        this(by, StringArg(min), StringArg(max))
    }

    public static func zrangeByLexParams(min: String, max: String): ZRangeParams {
        return ZRangeParams(CommandKeyword.BYLEX, min, max)
    }

    public func rev(): ZRangeParams {
        this.revVal = true
        return this
    }

    public func limit(offset: Int64, count: Int64): ZRangeParams {
        this.limitVal = true
        this.offset = offset
        this.count = count
        return this
    }

    public func buildArgs(commandArgs: CommandArgs): Unit {
        commandArgs.add(min).add(max)
        if (let Some(byVal) <- by) {
            commandArgs.add(byVal)
        }

        if (revVal) {
            commandArgs.add(CommandKeyword.REV)
        }

        if (limitVal) {
            commandArgs.add(CommandKeyword.LIMIT).add(IntegerArg(offset)).add(IntegerArg(count))
        }
    }
}

public class ZParams <: CompositeArg {
    private let params = ArrayList<CommandArg>()

    public init() {
    }

    public func weights(weights: Array<Float64>): ZParams {
        params.add(BytesArg(CommandKeyword.WEIGHTS))
        for (weight in weights) {
            params.add(DoubleArg(weight))
        }
        return this
    }

    public func aggregate(aggregate: Aggregate): ZParams {
        params.add(BytesArg(CommandKeyword.AGGREGATE))
        params.add(BytesArg(aggregate.getBytes()))
        return this
    }

    public func buildArgs(commandArgs: CommandArgs): Unit {
        commandArgs.addAll(params)
    }
}

public class ZAddParams <: CompositeArg {
    private var existence: ?CommandKeyword = None
    private var comparison: ?CommandKeyword = None
    private var change: Bool = false

    public init() {
    }

    public func nx(): ZAddParams {
        existence = CommandKeyword.NX
        return this
    }

    public func xx(): ZAddParams {
        existence = CommandKeyword.XX
        return this
    }

    public func gt(): ZAddParams {
        comparison = CommandKeyword.GT
        return this
    }

    public func lt(): ZAddParams {
        comparison = CommandKeyword.LT
        return this
    }

    public func ch(): ZAddParams {
        change = true
        return this
    }

    public func buildArgs(commandArgs: CommandArgs): Unit {
        if (let Some(existence) <- existence) {
            commandArgs.add(existence)
        }

        if (let Some(comparison) <- comparison) {
            commandArgs.add(comparison)
        }

        if (change) {
            commandArgs.add(CommandKeyword.CH)
        }
    }
}

public enum SortedSetOption <: CompositeArg {
    MAX | MIN

    public func buildArgs(commandArgs: CommandArgs): Unit {
        match (this) {
            case MAX => commandArgs.add(StringArg("MAX"))
            case MIN => commandArgs.add(StringArg("MIN"))
        }
    }
}

public enum Aggregate <: ProtocolKeyword {
    SUM | MIN | MAX

    public func getBytes(): Array<Byte> {
        return name().toArray()
    }

    /**
     *  获取命令的名称
     *
     * @return name of the command.
     */
    public func name(): String {
        match (this) {
            case SUM => "SUM"
            case MIN => "MIN"
            case MAX => "MAX"
        }
    }
}
