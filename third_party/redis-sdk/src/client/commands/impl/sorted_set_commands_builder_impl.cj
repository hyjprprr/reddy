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

public class SortedSetCommandsBuilderImpl <: SortedSetCommandsBuilder {
    public func bzmpop(timeout: Int64, args: SortedSetOption, keys: Array<String>): ParameterizedRedisCommand<?(String, 
        (String, Float64))> {
        let commandArgs = CommandArgs().add(timeout).add(keys.size).key(keys)

        return ParameterizedRedisCommand<?(String, (String, Float64))>(
            CommandType.BZMPOP,
            commandArgs,
            args,
            NillableTupleOfStringAndStringDoubleBuilder()
        )
    }

    public func bzmpop(timeout: Int64, args: SortedSetOption, count: Int64, keys: Array<String>): ParameterizedRedisCommand<?(String, 
        ArrayList<(String, Float64)>)> {
        let commandArgs = CommandArgs().add(timeout).add(keys.size).key(keys)
        args.buildArgs(commandArgs)
        commandArgs.add(CommandKeyword.COUNT).add(IntegerArg(count))

        return ParameterizedRedisCommand<?(String, ArrayList<(String, Float64)>)>(
            CommandType.BZMPOP,
            commandArgs,
            ResponseBuilderFactory.nillableTupleOfStringAndStringDoubleListBuilder
        )
    }

    public func zadd(key: String, score: Float64, member: String): ParameterizedRedisCommand<?Int64> {
        let commandArgs = CommandArgs().key(key).add(score).add(member)

        return ParameterizedRedisCommand<?Int64>(
            CommandType.ZADD,
            commandArgs,
            ResponseBuilderFactory.nillableIntegerBuilder
        )
    }

    public func zadd(key: String, score: Float64, member: String, params: ZAddParams): ParameterizedRedisCommand<?Int64> {
        let commandArgs = CommandArgs().key(key)
        params.buildArgs(commandArgs)
        commandArgs.add(DoubleArg(score)).add(StringArg(member))

        return ParameterizedRedisCommand<?Int64>(
            CommandType.ZADD,
            commandArgs,
            ResponseBuilderFactory.nillableIntegerBuilder
        )
    }

    public func zadd(key: String, scoreMembers: Map<String, Float64>): ParameterizedRedisCommand<?Int64> {
        let commandArgs = CommandArgs().key(key)

        for ((member, score) in scoreMembers) {
            commandArgs.add(DoubleArg(score)).add(StringArg(member))
        }

        return ParameterizedRedisCommand<?Int64>(
            CommandType.ZADD,
            commandArgs,
            ResponseBuilderFactory.nillableIntegerBuilder
        )
    }

    public func zadd(key: String, scoreMembers: Map<String, Float64>, params: ZAddParams): ParameterizedRedisCommand<?Int64> {
        let commandArgs = CommandArgs().key(key)
        params.buildArgs(commandArgs)

        for ((member, score) in scoreMembers) {
            commandArgs.add(DoubleArg(score)).add(StringArg(member))
        }

        return ParameterizedRedisCommand<?Int64>(
            CommandType.ZADD,
            commandArgs,
            ResponseBuilderFactory.nillableIntegerBuilder
        )
    }

    public func zaddIncr(key: String, score: Float64, member: String, params: ZAddParams): ParameterizedRedisCommand<?Float64> {
        let commandArgs = CommandArgs().key(key).add(CommandKeyword.INCR)
        params.buildArgs(commandArgs)
        commandArgs.add(DoubleArg(score)).add(StringArg(member))

        return ParameterizedRedisCommand<?Float64>(
            CommandType.ZADD,
            commandArgs,
            ResponseBuilderFactory.nillableDoubleBuilder
        )
    }

    public func zscore(key: String, member: String): ParameterizedRedisCommand<?Float64> {
        let commandArgs = CommandArgs().key(key).add(StringArg(member))

        return ParameterizedRedisCommand<?Float64>(
            CommandType.ZSCORE,
            commandArgs,
            ResponseBuilderFactory.nillableDoubleBuilder
        )
    }

    public func bzpopmax(timeout: Int64, keys: Array<String>): ParameterizedRedisCommand<?(String, (String, Float64))> {
        let commandArgs = CommandArgs().key(keys).add(timeout)

        return ParameterizedRedisCommand<?(String, (String, Float64))>(
            CommandType.BZPOPMAX,
            commandArgs,
            ResponseBuilderFactory.nillableTupleOfStringAndStringDoubleBuilder
        )
    }

    public func bzpopmin(timeout: Int64, keys: Array<String>): ParameterizedRedisCommand<?(String, (String, Float64))> {
        let commandArgs = CommandArgs().key(keys).add(timeout)

        return ParameterizedRedisCommand<?(String, (String, Float64))>(
            CommandType.BZPOPMIN,
            commandArgs,
            ResponseBuilderFactory.nillableTupleOfStringAndStringDoubleBuilder
        )
    }

    public func zcard(key: String): ParameterizedRedisCommand<Int64> {
        let commandArgs = CommandArgs().key(key)

        return ParameterizedRedisCommand<Int64>(
            CommandType.ZCARD,
            commandArgs,
            ResponseBuilderFactory.integerBuilder
        )
    }

    public func zcount(key: String, min: Float64, max: Float64): ParameterizedRedisCommand<Int64> {
        let commandArgs = CommandArgs().key(key).add(min).add(max)

        return ParameterizedRedisCommand<Int64>(
            CommandType.ZCOUNT,
            commandArgs,
            ResponseBuilderFactory.integerBuilder
        )
    }

    public func zcount(key: String, min: String, max: String): ParameterizedRedisCommand<Int64> {
        let commandArgs = CommandArgs().key(key).add(min).add(max)

        return ParameterizedRedisCommand<Int64>(
            CommandType.ZCOUNT,
            commandArgs,
            ResponseBuilderFactory.integerBuilder
        )
    }

    public func zdiff(keys: Array<String>): ParameterizedRedisCommand<ArrayList<String>> {
        let commandArgs = CommandArgs().add(keys.size).key(keys)

        return ParameterizedRedisCommand<ArrayList<String>>(
            CommandType.ZDIFF,
            commandArgs,
            ResponseBuilderFactory.listOfStringBuilder
        )
    }

    public func zdiffWithScores(keys: Array<String>): ParameterizedRedisCommand<ArrayList<(String, Float64)>> {
        let commandArgs = CommandArgs().add(keys.size).key(keys).add(CommandKeyword.WITHSCORES)

        return ParameterizedRedisCommand<ArrayList<(String, Float64)>>(
            CommandType.ZDIFF,
            commandArgs,
            ResponseBuilderFactory.listOfStringDoubleTupleBuilder
        )
    }

    public func zdiffstore(dstKey: String, keys: Array<String>): ParameterizedRedisCommand<Int64> {
        let commandArgs = CommandArgs().key(dstKey).add(keys.size).key(keys)

        return ParameterizedRedisCommand<Int64>(
            CommandType.ZDIFFSTORE,
            commandArgs,
            ResponseBuilderFactory.integerBuilder
        )
    }

    public func zrange(key: String, start: Int64, stop: Int64): ParameterizedRedisCommand<ArrayList<String>> {
        let commandArgs = CommandArgs().key(key).add(start).add(stop)

        return ParameterizedRedisCommand<ArrayList<String>>(
            CommandType.ZRANGE,
            commandArgs,
            ResponseBuilderFactory.listOfStringBuilder
        )
    }

    public func zrange(key: String, params: ZRangeParams): ParameterizedRedisCommand<ArrayList<String>> {
        let commandArgs = CommandArgs().key(key)
        params.buildArgs(commandArgs)

        return ParameterizedRedisCommand<ArrayList<String>>(
            CommandType.ZRANGE,
            commandArgs,
            ResponseBuilderFactory.listOfStringBuilder
        )
    }

    public func zrangeWithScores(key: String, params: ZRangeParams): ParameterizedRedisCommand<ArrayList<(String, 
        Float64)>> {
        let commandArgs = CommandArgs().key(key)
        params.buildArgs(commandArgs)
        commandArgs.add(CommandKeyword.WITHSCORES)

        return ParameterizedRedisCommand<ArrayList<(String, Float64)>>(
            CommandType.ZRANGE,
            commandArgs,
            ResponseBuilderFactory.listOfStringDoubleTupleBuilder
        )
    }

    public func zrangeWithScores(key: String, start: Int64, stop: Int64): ParameterizedRedisCommand<ArrayList<(String, 
        Float64)>> {
        let commandArgs = CommandArgs().key(key).add(start).add(stop)
        commandArgs.add(CommandKeyword.WITHSCORES)

        return ParameterizedRedisCommand<ArrayList<(String, Float64)>>(
            CommandType.ZRANGE,
            commandArgs,
            ResponseBuilderFactory.listOfStringDoubleTupleBuilder
        )
    }

    public func zincrby(key: String, increment: Float64, member: String): ParameterizedRedisCommand<Float64> {
        let commandArgs = CommandArgs().key(key).add(increment).add(member)

        return ParameterizedRedisCommand<Float64>(
            CommandType.ZINCRBY,
            commandArgs,
            ResponseBuilderFactory.doubleBuilder
        )
    }

    public func zincrby(key: String, increment: Float64, member: String, params: ZIncrByParams): ParameterizedRedisCommand<?Float64> {
        let commandArgs = CommandArgs().key(key)
        params.buildArgs(commandArgs)
        commandArgs.add(increment).add(member)

        return ParameterizedRedisCommand<?Float64>(
            CommandType.ZADD,
            commandArgs,
            ResponseBuilderFactory.nillableDoubleBuilder
        )
    }

    public func zinter(params: ZParams, keys: Array<String>): ParameterizedRedisCommand<ArrayList<String>> {
        let commandArgs = CommandArgs().add(keys.size).key(keys)
        params.buildArgs(commandArgs)

        return ParameterizedRedisCommand<ArrayList<String>>(
            CommandType.ZINTER,
            commandArgs,
            ResponseBuilderFactory.listOfStringBuilder
        )
    }

    public func zinterWithScores(params: ZParams, keys: Array<String>): ParameterizedRedisCommand<ArrayList<(String, 
        Float64)>> {
        let commandArgs = CommandArgs().add(keys.size).key(keys)
        params.buildArgs(commandArgs)
        commandArgs.add(CommandKeyword.WITHSCORES)

        return ParameterizedRedisCommand<ArrayList<(String, Float64)>>(
            CommandType.ZINTER,
            commandArgs,
            ResponseBuilderFactory.listOfStringDoubleTupleBuilder
        )
    }

    public func zintercard(limit: Int64, keys: Array<String>): ParameterizedRedisCommand<Int64> {
        let commandArgs = CommandArgs().add(keys.size).key(keys).add(CommandKeyword.LIMIT).add(limit)

        return ParameterizedRedisCommand<Int64>(
            CommandType.ZINTERCARD,
            commandArgs,
            ResponseBuilderFactory.integerBuilder
        )
    }

    public func zintercard(keys: Array<String>): ParameterizedRedisCommand<Int64> {
        let commandArgs = CommandArgs().add(keys.size).key(keys)

        return ParameterizedRedisCommand<Int64>(
            CommandType.ZINTERCARD,
            commandArgs,
            ResponseBuilderFactory.integerBuilder
        )
    }

    public func zinterstore(dstKey: String, params: ZParams, sets: Array<String>): ParameterizedRedisCommand<Int64> {
        let commandArgs = CommandArgs().key(dstKey).add(sets.size).key(sets)
        params.buildArgs(commandArgs)

        return ParameterizedRedisCommand<Int64>(
            CommandType.ZINTERSTORE,
            commandArgs,
            ResponseBuilderFactory.integerBuilder
        )
    }

    public func zinterstore(dstKey: String, sets: Array<String>): ParameterizedRedisCommand<Int64> {
        let commandArgs = CommandArgs().key(dstKey).add(sets.size).key(sets)

        return ParameterizedRedisCommand<Int64>(
            CommandType.ZINTERSTORE,
            commandArgs,
            ResponseBuilderFactory.integerBuilder
        )
    }

    public func zlexcount(key: String, min: String, max: String): ParameterizedRedisCommand<Int64> {
        let commandArgs = CommandArgs().key(key).add(min).add(max)

        return ParameterizedRedisCommand<Int64>(
            CommandType.ZLEXCOUNT,
            commandArgs,
            ResponseBuilderFactory.integerBuilder
        )
    }

    public func zmpop(args: SortedSetOption, keys: Array<String>): ParameterizedRedisCommand<?(String, (String, Float64))> {
        let commandArgs = CommandArgs().add(keys.size).key(keys)

        return ParameterizedRedisCommand<?(String, (String, Float64))>(
            CommandType.ZMPOP,
            commandArgs,
            args,
            NillableTupleOfStringAndStringDoubleBuilder()
        )
    }

    public func zmpop(args: SortedSetOption, count: Int64, keys: Array<String>): ParameterizedRedisCommand<?(String, 
        ArrayList<(String, Float64)>)> {
        let commandArgs = CommandArgs().add(keys.size).key(keys)
        args.buildArgs(commandArgs)
        commandArgs.add(CommandKeyword.COUNT).add(IntegerArg(count))

        return ParameterizedRedisCommand<?(String, ArrayList<(String, Float64)>)>(
            CommandType.ZMPOP,
            commandArgs,
            ResponseBuilderFactory.nillableTupleOfStringAndStringDoubleListBuilder
        )
    }

    public func zmscore(key: String, members: Array<String>): ParameterizedRedisCommand<ArrayList<?Float64>> {
        let commandArgs = CommandArgs().key(key)
        for (member in members) {
            commandArgs.add(StringArg(member))
        }

        return ParameterizedRedisCommand<ArrayList<?Float64>>(
            CommandType.ZMSCORE,
            commandArgs,
            ResponseBuilderFactory.listOfNillableDoubleBuilder
        )
    }

    public func zpopmax(key: String): ParameterizedRedisCommand<?(String, Float64)> {
        let commandArgs = CommandArgs().key(key)

        return ParameterizedRedisCommand<?(String, Float64)>(
            CommandType.ZPOPMAX,
            commandArgs,
            ResponseBuilderFactory.nillableStringDoubleTupleBuilder
        )
    }

    public func zpopmax(key: String, count: Int64): ParameterizedRedisCommand<ArrayList<(String, Float64)>> {
        let commandArgs = CommandArgs().key(key).add(IntegerArg(count))

        return ParameterizedRedisCommand<ArrayList<(String, Float64)>>(
            CommandType.ZPOPMAX,
            commandArgs,
            ResponseBuilderFactory.listOfStringDoubleTupleBuilder
        )
    }

    public func zpopmin(key: String): ParameterizedRedisCommand<?(String, Float64)> {
        let commandArgs = CommandArgs().key(key)

        return ParameterizedRedisCommand<?(String, Float64)>(
            CommandType.ZPOPMIN,
            commandArgs,
            ResponseBuilderFactory.nillableStringDoubleTupleBuilder
        )
    }

    public func zpopmin(key: String, count: Int64): ParameterizedRedisCommand<ArrayList<(String, Float64)>> {
        let commandArgs = CommandArgs().key(key).add(count)

        return ParameterizedRedisCommand<ArrayList<(String, Float64)>>(
            CommandType.ZPOPMIN,
            commandArgs,
            ResponseBuilderFactory.listOfStringDoubleTupleBuilder
        )
    }

    public func zrandmember(key: String): ParameterizedRedisCommand<?String> {
        let commandArgs = CommandArgs().key(key)

        return ParameterizedRedisCommand<?String>(
            CommandType.ZRANDMEMBER,
            commandArgs,
            ResponseBuilderFactory.nillableStringBuilder
        )
    }

    public func zrandmember(key: String, count: Int64): ParameterizedRedisCommand<ArrayList<String>> {
        let commandArgs = CommandArgs().key(key).add(count)

        return ParameterizedRedisCommand<ArrayList<String>>(
            CommandType.ZRANDMEMBER,
            commandArgs,
            ResponseBuilderFactory.listOfStringBuilder
        )
    }

    public func zrandmemberWithScores(key: String, count: Int64): ParameterizedRedisCommand<ArrayList<(String, Float64)>> {
        let commandArgs = CommandArgs().key(key).add(count).add(CommandKeyword.WITHSCORES)

        return ParameterizedRedisCommand<ArrayList<(String, Float64)>>(
            CommandType.ZRANDMEMBER,
            commandArgs,
            ResponseBuilderFactory.listOfStringDoubleTupleBuilder
        )
    }

    public func zrangeByLex(key: String, min: String, max: String): ParameterizedRedisCommand<ArrayList<String>> {
        let commandArgs = CommandArgs().key(key).add(min).add(max)

        return ParameterizedRedisCommand<ArrayList<String>>(
            CommandType.ZRANGEBYLEX,
            commandArgs,
            ResponseBuilderFactory.listOfStringBuilder
        )
    }

    public func zrangeByLex(key: String, min: String, max: String, offset: Int64, count: Int64): ParameterizedRedisCommand<ArrayList<String>> {
        let commandArgs = CommandArgs().key(key).add(min).add(max).add(CommandKeyword.LIMIT).add(offset).add(count)

        return ParameterizedRedisCommand<ArrayList<String>>(
            CommandType.ZRANGEBYLEX,
            commandArgs,
            ResponseBuilderFactory.listOfStringBuilder
        )
    }

    public func zrangeByScore(key: String, min: String, max: String): ParameterizedRedisCommand<ArrayList<String>> {
        let commandArgs = CommandArgs().key(key).add(min).add(max)

        return ParameterizedRedisCommand<ArrayList<String>>(
            CommandType.ZRANGEBYSCORE,
            commandArgs,
            ResponseBuilderFactory.listOfStringBuilder
        )
    }

    public func zrangeByScore(key: String, min: String, max: String, offset: Int64, count: Int64): ParameterizedRedisCommand<ArrayList<String>> {
        let commandArgs = CommandArgs().key(key).add(min).add(max).add(CommandKeyword.LIMIT).add(offset).add(count)

        return ParameterizedRedisCommand<ArrayList<String>>(
            CommandType.ZRANGEBYSCORE,
            commandArgs,
            ResponseBuilderFactory.listOfStringBuilder
        )
    }

    public func zrangeByScore(key: String, min: Float64, max: Float64): ParameterizedRedisCommand<ArrayList<String>> {
        let commandArgs = CommandArgs().key(key).add(min).add(max)

        return ParameterizedRedisCommand<ArrayList<String>>(
            CommandType.ZRANGEBYSCORE,
            commandArgs,
            ResponseBuilderFactory.listOfStringBuilder
        )
    }

    public func zrangeByScore(key: String, min: Float64, max: Float64, offset: Int64, count: Int64): ParameterizedRedisCommand<ArrayList<String>> {
        let commandArgs = CommandArgs().key(key).add(min).add(max).add(CommandKeyword.LIMIT).add(offset).add(count)

        return ParameterizedRedisCommand<ArrayList<String>>(
            CommandType.ZRANGEBYSCORE,
            commandArgs,
            ResponseBuilderFactory.listOfStringBuilder
        )
    }

    public func zrangeByScoreWithScores(key: String, min: String, max: String): ParameterizedRedisCommand<ArrayList<(String, 
        Float64)>> {
        let commandArgs = CommandArgs().key(key).add(min).add(max).add(CommandKeyword.WITHSCORES)

        return ParameterizedRedisCommand<ArrayList<(String, Float64)>>(
            CommandType.ZRANGEBYSCORE,
            commandArgs,
            ResponseBuilderFactory.listOfStringDoubleTupleBuilder
        )
    }

    public func zrangeByScoreWithScores(key: String, min: String, max: String, offset: Int64, count: Int64): ParameterizedRedisCommand<ArrayList<(String, 
        Float64)>> {
        let commandArgs = CommandArgs()
            .key(key)
            .add(min)
            .add(max)
            .add(CommandKeyword.WITHSCORES)
            .add(CommandKeyword.LIMIT)
            .add(offset)
            .add(count)

        return ParameterizedRedisCommand<ArrayList<(String, Float64)>>(
            CommandType.ZRANGEBYSCORE,
            commandArgs,
            ResponseBuilderFactory.listOfStringDoubleTupleBuilder
        )
    }

    public func zrangeByScoreWithScores(key: String, min: Float64, max: Float64): ParameterizedRedisCommand<ArrayList<(String, 
        Float64)>> {
        let commandArgs = CommandArgs().key(key).add(min).add(max).add(CommandKeyword.WITHSCORES)

        return ParameterizedRedisCommand<ArrayList<(String, Float64)>>(
            CommandType.ZRANGEBYSCORE,
            commandArgs,
            ResponseBuilderFactory.listOfStringDoubleTupleBuilder
        )
    }

    public func zrangeByScoreWithScores(key: String, min: Float64, max: Float64, offset: Int64, count: Int64): ParameterizedRedisCommand<ArrayList<(String, 
        Float64)>> {
        let commandArgs = CommandArgs()
            .key(key)
            .add(min)
            .add(max)
            .add(CommandKeyword.WITHSCORES)
            .add(CommandKeyword.LIMIT)
            .add(offset)
            .add(count)

        return ParameterizedRedisCommand<ArrayList<(String, Float64)>>(
            CommandType.ZRANGEBYSCORE,
            commandArgs,
            ResponseBuilderFactory.listOfStringDoubleTupleBuilder
        )
    }

    public func zrangestore(dest: String, src: String, params: ZRangeParams): ParameterizedRedisCommand<Int64> {
        let commandArgs = CommandArgs().key(dest).key(src)

        return ParameterizedRedisCommand<Int64>(
            CommandType.ZRANGESTORE,
            commandArgs,
            params,
            ResponseBuilderFactory.integerBuilder
        )
    }

    public func zrank(key: String, member: String): ParameterizedRedisCommand<?Int64> {
        let commandArgs = CommandArgs().key(key).add(member)

        return ParameterizedRedisCommand<?Int64>(
            CommandType.ZRANK,
            commandArgs,
            ResponseBuilderFactory.nillableIntegerBuilder
        )
    }

    public func zrankWithScore(key: String, member: String): ParameterizedRedisCommand<?(Int64, Float64)> {
        let commandArgs = CommandArgs().key(key).add(member).add(CommandKeyword.WITHSCORE)

        return ParameterizedRedisCommand<?(Int64, Float64)>(
            CommandType.ZRANK,
            commandArgs,
            ResponseBuilderFactory.nillableIntegerDoubleTupleBuilder
        )
    }

    public func zrem(key: String, members: Array<String>): ParameterizedRedisCommand<Int64> {
        let commandArgs = CommandArgs().key(key)
        for (member in members) {
            commandArgs.add(member)
        }

        return ParameterizedRedisCommand<Int64>(
            CommandType.ZREM,
            commandArgs,
            ResponseBuilderFactory.integerBuilder
        )
    }

    public func zremrangeByLex(key: String, min: String, max: String): ParameterizedRedisCommand<Int64> {
        let commandArgs = CommandArgs().key(key).add(min).add(max)

        return ParameterizedRedisCommand<Int64>(
            CommandType.ZREMRANGEBYLEX,
            commandArgs,
            ResponseBuilderFactory.integerBuilder
        )
    }

    public func zremrangeByRank(key: String, start: Int64, stop: Int64): ParameterizedRedisCommand<Int64> {
        let commandArgs = CommandArgs().key(key).add(start).add(stop)

        return ParameterizedRedisCommand<Int64>(
            CommandType.ZREMRANGEBYRANK,
            commandArgs,
            ResponseBuilderFactory.integerBuilder
        )
    }

    public func zremrangeByScore(key: String, min: Float64, max: Float64): ParameterizedRedisCommand<Int64> {
        let commandArgs = CommandArgs().key(key).add(min).add(max)

        return ParameterizedRedisCommand<Int64>(
            CommandType.ZREMRANGEBYSCORE,
            commandArgs,
            ResponseBuilderFactory.integerBuilder
        )
    }

    public func zremrangeByScore(key: String, min: String, max: String): ParameterizedRedisCommand<Int64> {
        let commandArgs = CommandArgs().key(key).add(min).add(max)

        return ParameterizedRedisCommand<Int64>(
            CommandType.ZREMRANGEBYSCORE,
            commandArgs,
            ResponseBuilderFactory.integerBuilder
        )
    }

    public func zrevrange(key: String, start: Int64, stop: Int64): ParameterizedRedisCommand<ArrayList<String>> {
        let commandArgs = CommandArgs().key(key).add(start).add(stop)

        return ParameterizedRedisCommand<ArrayList<String>>(
            CommandType.ZREVRANGE,
            commandArgs,
            ResponseBuilderFactory.listOfStringBuilder
        )
    }

    public func zrevrangeWithScores(key: String, start: Int64, stop: Int64): ParameterizedRedisCommand<ArrayList<(String, 
        Float64)>> {
        let commandArgs = CommandArgs().key(key).add(start).add(stop).add(CommandKeyword.WITHSCORES)

        return ParameterizedRedisCommand<ArrayList<(String, Float64)>>(
            CommandType.ZREVRANGE,
            commandArgs,
            ResponseBuilderFactory.listOfStringDoubleTupleBuilder
        )
    }

    public func zrevrangeByLex(key: String, min: String, max: String): ParameterizedRedisCommand<ArrayList<String>> {
        let commandArgs = CommandArgs().key(key).add(min).add(max)

        return ParameterizedRedisCommand<ArrayList<String>>(
            CommandType.ZREVRANGEBYLEX,
            commandArgs,
            ResponseBuilderFactory.listOfStringBuilder
        )
    }

    public func zrevrangeByLex(key: String, min: String, max: String, offset: Int64, count: Int64): ParameterizedRedisCommand<ArrayList<String>> {
        let commandArgs = CommandArgs().key(key).add(min).add(max).add(CommandKeyword.LIMIT).add(offset).add(count)

        return ParameterizedRedisCommand<ArrayList<String>>(
            CommandType.ZREVRANGEBYLEX,
            commandArgs,
            ResponseBuilderFactory.listOfStringBuilder
        )
    }

    public func zrevrangeByScore(key: String, min: String, max: String): ParameterizedRedisCommand<ArrayList<String>> {
        let commandArgs = CommandArgs().key(key).add(min).add(max)

        return ParameterizedRedisCommand<ArrayList<String>>(
            CommandType.ZREVRANGEBYSCORE,
            commandArgs,
            ResponseBuilderFactory.listOfStringBuilder
        )
    }

    public func zrevrangeByScore(key: String, min: String, max: String, offset: Int64, count: Int64): ParameterizedRedisCommand<ArrayList<String>> {
        let commandArgs = CommandArgs().key(key).add(min).add(max).add(CommandKeyword.LIMIT).add(offset).add(count)

        return ParameterizedRedisCommand<ArrayList<String>>(
            CommandType.ZREVRANGEBYSCORE,
            commandArgs,
            ResponseBuilderFactory.listOfStringBuilder
        )
    }

    public func zrevrangeByScore(key: String, min: Float64, max: Float64): ParameterizedRedisCommand<ArrayList<String>> {
        let commandArgs = CommandArgs().key(key).add(min).add(max)

        return ParameterizedRedisCommand<ArrayList<String>>(
            CommandType.ZREVRANGEBYSCORE,
            commandArgs,
            ResponseBuilderFactory.listOfStringBuilder
        )
    }

    public func zrevrangeByScore(key: String, min: Float64, max: Float64, offset: Int64, count: Int64): ParameterizedRedisCommand<ArrayList<String>> {
        let commandArgs = CommandArgs().key(key).add(min).add(max).add(CommandKeyword.LIMIT).add(offset).add(count)

        return ParameterizedRedisCommand<ArrayList<String>>(
            CommandType.ZREVRANGEBYSCORE,
            commandArgs,
            ResponseBuilderFactory.listOfStringBuilder
        )
    }

    public func zrevrangeByScoreWithScores(key: String, min: String, max: String): ParameterizedRedisCommand<ArrayList<(String, 
        Float64)>> {
        let commandArgs = CommandArgs().key(key).add(min).add(max).add(CommandKeyword.WITHSCORES)

        return ParameterizedRedisCommand<ArrayList<(String, Float64)>>(
            CommandType.ZREVRANGEBYSCORE,
            commandArgs,
            ResponseBuilderFactory.listOfStringDoubleTupleBuilder
        )
    }

    public func zrevrangeByScoreWithScores(key: String, min: String, max: String, offset: Int64, count: Int64): ParameterizedRedisCommand<ArrayList<(String, 
        Float64)>> {
        let commandArgs = CommandArgs()
            .key(key)
            .add(min)
            .add(max)
            .add(CommandKeyword.LIMIT)
            .add(offset)
            .add(count)
            .add(CommandKeyword.WITHSCORES)

        return ParameterizedRedisCommand<ArrayList<(String, Float64)>>(
            CommandType.ZREVRANGEBYSCORE,
            commandArgs,
            ResponseBuilderFactory.listOfStringDoubleTupleBuilder
        )
    }

    public func zrevrangeByScoreWithScores(key: String, min: Float64, max: Float64): ParameterizedRedisCommand<ArrayList<(String, 
        Float64)>> {
        let commandArgs = CommandArgs().key(key).add(min).add(max).add(CommandKeyword.WITHSCORES)

        return ParameterizedRedisCommand<ArrayList<(String, Float64)>>(
            CommandType.ZREVRANGEBYSCORE,
            commandArgs,
            ResponseBuilderFactory.listOfStringDoubleTupleBuilder
        )
    }

    public func zrevrangeByScoreWithScores(key: String, min: Float64, max: Float64, offset: Int64, count: Int64): ParameterizedRedisCommand<ArrayList<(String, 
        Float64)>> {
        let commandArgs = CommandArgs()
            .key(key)
            .add(min)
            .add(max)
            .add(CommandKeyword.LIMIT)
            .add(offset)
            .add(count)
            .add(CommandKeyword.WITHSCORES)

        return ParameterizedRedisCommand<ArrayList<(String, Float64)>>(
            CommandType.ZREVRANGEBYSCORE,
            commandArgs,
            ResponseBuilderFactory.listOfStringDoubleTupleBuilder
        )
    }

    public func zrevrank(key: String, member: String): ParameterizedRedisCommand<?Int64> {
        let commandArgs = CommandArgs().key(key).add(member)

        return ParameterizedRedisCommand<?Int64>(
            CommandType.ZREVRANK,
            commandArgs,
            ResponseBuilderFactory.nillableIntegerBuilder
        )
    }

    public func zrevrankWithScore(key: String, member: String): ParameterizedRedisCommand<?(Int64, Float64)> {
        let commandArgs = CommandArgs().key(key).add(member).add(CommandKeyword.WITHSCORE)

        return ParameterizedRedisCommand<?(Int64, Float64)>(
            CommandType.ZREVRANK,
            commandArgs,
            ResponseBuilderFactory.nillableIntegerDoubleTupleBuilder
        )
    }

    public func zscan(key: String, cursor: String, params: ScanParams): ParameterizedRedisCommand<(String, ArrayList<(String, 
        Float64)>)> {
        let commandArgs = CommandArgs().key(key).add(cursor)
        params.buildArgs(commandArgs)

        return ParameterizedRedisCommand<(String, ArrayList<(String, Float64)>)>(
            CommandType.ZSCAN,
            commandArgs,
            ResponseBuilderFactory.tupleOfStringAndTupleListResponseBuilder
        )
    }

    public func zscan(key: String, cursor: String): ParameterizedRedisCommand<(String, ArrayList<(String, Float64)>)> {
        let commandArgs = CommandArgs().key(key).add(cursor)

        return ParameterizedRedisCommand<(String, ArrayList<(String, Float64)>)>(
            CommandType.ZSCAN,
            commandArgs,
            ResponseBuilderFactory.tupleOfStringAndTupleListResponseBuilder
        )
    }

    public func zunion(params: ZParams, keys: Array<String>): ParameterizedRedisCommand<ArrayList<String>> {
        let commandArgs = CommandArgs().add(keys.size).key(keys)
        params.buildArgs(commandArgs)

        return ParameterizedRedisCommand<ArrayList<String>>(
            CommandType.ZUNION,
            commandArgs,
            ResponseBuilderFactory.listOfStringBuilder
        )
    }

    public func zunionWithScores(params: ZParams, keys: Array<String>): ParameterizedRedisCommand<ArrayList<(String, 
        Float64)>> {
        let commandArgs = CommandArgs().add(keys.size).key(keys).add(CommandKeyword.WITHSCORES)
        params.buildArgs(commandArgs)

        return ParameterizedRedisCommand<ArrayList<(String, Float64)>>(
            CommandType.ZUNION,
            commandArgs,
            ResponseBuilderFactory.listOfStringDoubleTupleBuilder
        )
    }

    public func zunionstore(dstKey: String, params: ZParams, keys: Array<String>): ParameterizedRedisCommand<Int64> {
        let commandArgs = CommandArgs().key(dstKey).add(keys.size).key(keys)
        params.buildArgs(commandArgs)

        return ParameterizedRedisCommand<Int64>(
            CommandType.ZUNIONSTORE,
            commandArgs,
            ResponseBuilderFactory.integerBuilder
        )
    }

    public func zunionstore(dstKey: String, keys: Array<String>): ParameterizedRedisCommand<Int64> {
        let commandArgs = CommandArgs().key(dstKey).add(keys.size).key(keys)

        return ParameterizedRedisCommand<Int64>(
            CommandType.ZUNIONSTORE,
            commandArgs,
            ResponseBuilderFactory.integerBuilder
        )
    }
}

public class NillableTupleOfStringAndStringDoubleBuilder <: ResponseBuilder<?(String, (String, Float64))> {
    public func build(message: RedisMessage): ?(String, (String, Float64)) {
        let res = ResponseBuilderFactory.nillableTupleOfStringAndStringDoubleListBuilder.build(message)
        if (let Some((key, values)) <- res) {
            return (key, values.get(0).getOrThrow())
        } else {
            return None
        }
    }
}
