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

public interface StreamCommands {
    func xack(key: String, group: String, ids: Array<StreamEntryID>): Int64

    func xadd(key: String, hash: Map<String, String>): ?StreamEntryID

    func xadd(key: String, id: StreamEntryID, hash: Map<String, String>): ?StreamEntryID

    func xadd(key: String, params: XAddParams, hash: Map<String, String>): ?StreamEntryID

    func xautoclaim(
        key: String,
        group: String,
        consumerName: String,
        minIdleTime: Int64,
        start: StreamEntryID,
        params: XAutoClaimParams
    ): (StreamEntryID, ArrayList<StreamEntry>)

    func xautoclaimJustId(
        key: String,
        group: String,
        consumerName: String,
        minIdleTime: Int64,
        start: StreamEntryID,
        params: XAutoClaimParams
    ): (StreamEntryID, ArrayList<StreamEntryID>)

    func xclaim(
        key: String,
        group: String,
        consumerName: String,
        minIdleTime: Int64,
        params: XClaimParams,
        ids: Array<StreamEntryID>
    ): ArrayList<StreamEntry>

    func xclaimJustId(
        key: String,
        group: String,
        consumerName: String,
        minIdleTime: Int64,
        params: XClaimParams,
        ids: Array<StreamEntryID>
    ): ArrayList<StreamEntryID>

    func xdel(key: String, ids: Array<StreamEntryID>): Int64

    func xgroupCreate(key: String, groupName: String, makeStream: Bool): String

    func xgroupCreate(key: String, groupName: String, id: StreamEntryID, makeStream: Bool): String

    func xgroupCreateConsumer(key: String, groupName: String, consumerName: String): Bool

    func xgroupDelConsumer(key: String, groupName: String, consumerName: String): Int64

    func xgroupDestroy(key: String, groupName: String): Int64

    func xgroupSetID(key: String, groupName: String, id: StreamEntryID): String

    func xinfoConsumers(key: String, group: String): ArrayList<StreamConsumerInfo>

    func xinfoGroups(key: String): ArrayList<StreamGroupInfo>

    func xinfoStream(key: String): StreamInfo

    func xinfoStreamFull(key: String): StreamFullInfo

    func xinfoStreamFull(key: String, count: Int64): StreamFullInfo

    func xlen(key: String): Int64

    func xpending(key: String, groupName: String): StreamPendingSummary

    func xpending(key: String, groupName: String, params: XPendingParams): ArrayList<StreamPendingEntry>

    func xrange(key: String, start: ?StreamEntryID, end: ?StreamEntryID): ArrayList<StreamEntry>

    func xrange(key: String, start: ?StreamEntryID, end: ?StreamEntryID, count: Int64): ArrayList<StreamEntry>

    func xrange(key: String, start: String, end: String): ArrayList<StreamEntry>

    func xrange(key: String, start: String, end: String, count: Int64): ArrayList<StreamEntry>

    func xread(xreadParams: XReadParams, streams: Map<String, StreamEntryID>): ?ArrayList<(String, ArrayList<StreamEntry>)>

    func xreadGroup(groupName: String, consumer: String, params: XReadGroupParams, streams: Map<String, StreamEntryID>): ?ArrayList<(String, 
        ArrayList<StreamEntry>)>

    func xrevrange(key: String, end: ?StreamEntryID, start: ?StreamEntryID): ArrayList<StreamEntry>

    func xrevrange(key: String, end: ?StreamEntryID, start: ?StreamEntryID, count: Int64): ArrayList<StreamEntry>

    func xrevrange(key: String, end: String, start: String): ArrayList<StreamEntry>

    func xrevrange(key: String, end: String, start: String, count: Int64): ArrayList<StreamEntry>

    func xtrim(key: String, maxLen: Int64, approximate: Bool): Int64

    func xtrim(key: String, params: XTrimParams): Int64
}

public interface StreamCommandsBuilder {
    func xack(key: String, group: String, ids: Array<StreamEntryID>): ParameterizedRedisCommand<Int64>

    func xadd(key: String, hash: Map<String, String>): ParameterizedRedisCommand<?StreamEntryID>

    func xadd(key: String, id: StreamEntryID, hash: Map<String, String>): ParameterizedRedisCommand<?StreamEntryID>

    func xadd(key: String, params: XAddParams, hash: Map<String, String>): ParameterizedRedisCommand<?StreamEntryID>

    func xautoclaim(
        key: String,
        group: String,
        consumerName: String,
        minIdleTime: Int64,
        start: StreamEntryID,
        params: XAutoClaimParams
    ): ParameterizedRedisCommand<(StreamEntryID, ArrayList<StreamEntry>)>

    func xautoclaimJustId(
        key: String,
        group: String,
        consumerName: String,
        minIdleTime: Int64,
        start: StreamEntryID,
        params: XAutoClaimParams
    ): ParameterizedRedisCommand<(StreamEntryID, ArrayList<StreamEntryID>)>

    func xclaim(
        key: String,
        group: String,
        consumerName: String,
        minIdleTime: Int64,
        params: XClaimParams,
        ids: Array<StreamEntryID>
    ): ParameterizedRedisCommand<ArrayList<StreamEntry>>

    func xclaimJustId(
        key: String,
        group: String,
        consumerName: String,
        minIdleTime: Int64,
        params: XClaimParams,
        ids: Array<StreamEntryID>
    ): ParameterizedRedisCommand<ArrayList<StreamEntryID>>

    func xdel(key: String, ids: Array<StreamEntryID>): ParameterizedRedisCommand<Int64>

    func xgroupCreate(key: String, groupName: String, makeStream: Bool): ParameterizedRedisCommand<String>

    func xgroupCreate(key: String, groupName: String, id: StreamEntryID, makeStream: Bool): ParameterizedRedisCommand<String>

    func xgroupCreateConsumer(key: String, groupName: String, consumerName: String): ParameterizedRedisCommand<Bool>

    func xgroupDelConsumer(key: String, groupName: String, consumerName: String): ParameterizedRedisCommand<Int64>

    func xgroupDestroy(key: String, groupName: String): ParameterizedRedisCommand<Int64>

    func xgroupSetID(key: String, groupName: String, id: StreamEntryID): ParameterizedRedisCommand<String>

    func xinfoConsumers(key: String, group: String): ParameterizedRedisCommand<ArrayList<StreamConsumerInfo>>

    func xinfoGroups(key: String): ParameterizedRedisCommand<ArrayList<StreamGroupInfo>>

    func xinfoStream(key: String): ParameterizedRedisCommand<StreamInfo>

    func xinfoStreamFull(key: String): ParameterizedRedisCommand<StreamFullInfo>

    func xinfoStreamFull(key: String, count: Int64): ParameterizedRedisCommand<StreamFullInfo>

    func xlen(key: String): ParameterizedRedisCommand<Int64>

    func xpending(key: String, groupName: String): ParameterizedRedisCommand<StreamPendingSummary>

    func xpending(key: String, groupName: String, params: XPendingParams): ParameterizedRedisCommand<ArrayList<StreamPendingEntry>>

    func xrange(key: String, start: ?StreamEntryID, end: ?StreamEntryID): ParameterizedRedisCommand<ArrayList<StreamEntry>>

    func xrange(key: String, start: ?StreamEntryID, end: ?StreamEntryID, count: Int64): ParameterizedRedisCommand<ArrayList<StreamEntry>>

    func xrange(key: String, start: String, end: String): ParameterizedRedisCommand<ArrayList<StreamEntry>>

    func xrange(key: String, start: String, end: String, count: Int64): ParameterizedRedisCommand<ArrayList<StreamEntry>>

    func xread(xreadParams: XReadParams, streams: Map<String, StreamEntryID>): ParameterizedRedisCommand<?ArrayList<(String, 
        ArrayList<StreamEntry>)>>

    func xreadGroup(groupName: String, consumer: String, params: XReadGroupParams, streams: Map<String, StreamEntryID>): ParameterizedRedisCommand<?ArrayList<(String, 
        ArrayList<StreamEntry>)>>

    func xrevrange(key: String, end: ?StreamEntryID, start: ?StreamEntryID): ParameterizedRedisCommand<ArrayList<StreamEntry>>

    func xrevrange(key: String, end: ?StreamEntryID, start: ?StreamEntryID, count: Int64): ParameterizedRedisCommand<ArrayList<StreamEntry>>

    func xrevrange(key: String, end: String, start: String): ParameterizedRedisCommand<ArrayList<StreamEntry>>

    func xrevrange(key: String, end: String, start: String, count: Int64): ParameterizedRedisCommand<ArrayList<StreamEntry>>

    func xtrim(key: String, maxLen: Int64, approximate: Bool): ParameterizedRedisCommand<Int64>

    func xtrim(key: String, params: XTrimParams): ParameterizedRedisCommand<Int64>
}

public class XReadParams <: CompositeArg {
    private var countVal: ?Int64 = None
    private var blockVal: ?Int64 = None

    public init() {
    }

    public func count(count: Int64): XReadParams {
        countVal = count
        return this
    }

    public func block(block: Int64): XReadParams {
        blockVal = block
        return this
    }

    public func buildArgs(commandArgs: CommandArgs): Unit {
        if (let Some(count) <- countVal) {
            commandArgs.add(CommandKeyword.COUNT).add(count)
        }

        if (let Some(block) <- blockVal) {
            commandArgs.add(CommandKeyword.BLOCK).add(block).blocking()
        }
    }
}

public class XPendingParams <: CompositeArg {
    private var idleVal: ?Int64 = None
    private var startVal: ?String
    private var endVal: ?String
    private var countVal: ?Int64
    private var consumerVal: ?String = None

    public init() {
        startVal = None
        endVal = None
        countVal = None
    }

    public init(start: StreamEntryID, end: StreamEntryID, count: Int64) {
        this(start.toString(), end.toString(), count)
    }

    public init(start: String, end: String, count: Int64) {
        this.startVal = start
        this.endVal = end
        this.countVal = count
    }

    public func idle(idle: Int64): XPendingParams {
        this.idleVal = idle
        return this
    }

    public func start(start: StreamEntryID): XPendingParams {
        this.startVal = start.toString()
        return this
    }

    public func end(end: StreamEntryID): XPendingParams {
        this.endVal = end.toString()
        return this
    }

    public func count(count: Int64): XPendingParams {
        this.countVal = count
        return this
    }

    public func consumer(consumer: String): XPendingParams {
        this.consumerVal = consumer
        return this
    }

    public func buildArgs(commandArgs: CommandArgs): Unit {
        let count = match (countVal) {
            case Some(count) => count
            case None => throw RedisException("start, end and count must be set.")
        }

        let start = match (startVal) {
            case Some(start) => start
            case None => "-"
        }

        let end = match (endVal) {
            case Some(end) => end
            case None => "+"
        }

        if (let Some(idle) <- idleVal) {
            commandArgs.add(CommandKeyword.IDLE).add(idle)
        }

        commandArgs.add(start).add(end).add(count)
        if (let Some(consumer) <- consumerVal) {
            commandArgs.add(consumer)
        }
    }
}

public class XReadGroupParams <: CompositeArg {
    private var countVal: ?Int64 = None
    private var blockVal: ?Int64 = None
    private var noackVal = false

    public init() {
    }

    public func count(count: Int64): XReadGroupParams {
        this.countVal = count
        return this
    }

    public func block(block: Int64): XReadGroupParams {
        this.blockVal = block
        return this
    }

    public func noack(): XReadGroupParams {
        this.noackVal = true
        return this
    }

    public func buildArgs(commandArgs: CommandArgs): Unit {
        if (let Some(count) <- countVal) {
            commandArgs.add(CommandKeyword.COUNT).add(count)
        }

        if (let Some(block) <- blockVal) {
            commandArgs.add(CommandKeyword.BLOCK).add(block).blocking()
        }

        if (noackVal) {
            commandArgs.add(CommandKeyword.NOACK)
        }
    }
}

public class XTrimParams <: CompositeArg {
    private var maxLenVal: ?Int64 = None
    private var approximateTrimmingVal = false
    private var exactTrimmingVal = false
    private var minIdVal: ?String = None
    private var limitVal: ?Int64 = None

    public init() {
    }

    public func maxLen(maxLen: Int64): XTrimParams {
        this.maxLenVal = maxLen
        return this
    }

    public func minId(minId: String): XTrimParams {
        this.minIdVal = minId
        return this
    }

    public func approximateTrimming(): XTrimParams {
        this.approximateTrimmingVal = true
        return this
    }

    public func exactTrimming(): XTrimParams {
        this.exactTrimmingVal = true
        return this
    }

    public func limit(limit: Int64): XTrimParams {
        this.limitVal = limit
        return this
    }

    public func buildArgs(commandArgs: CommandArgs): Unit {
        if (let Some(maxLen) <- maxLenVal) {
            commandArgs.add(CommandKeyword.MAXLEN)

            if (approximateTrimmingVal) {
                commandArgs.add("~")
            } else if (exactTrimmingVal) {
                commandArgs.add("=")
            }
            commandArgs.add(maxLen)
        } else if (let Some(minId) <- minIdVal) {
            commandArgs.add(CommandKeyword.MINID)
            if (approximateTrimmingVal) {
                commandArgs.add("~")
            } else if (exactTrimmingVal) {
                commandArgs.add("=")
            }
            commandArgs.add(minId)
        }

        if (let Some(limit) <- limitVal) {
            commandArgs.add(CommandKeyword.LIMIT).add(limit)
        }
    }
}

public class XClaimParams <: CompositeArg {
    private var idleTime: ?Int64 = None
    private var idleUnixTime: ?Int64 = None
    private var retryCountVal: ?Int64 = None
    private var forceVal = false

    public init() {
    }

    public func idle(idleTime: Int64): XClaimParams {
        this.idleTime = idleTime
        return this
    }

    public func time(idleUnixTime: Int64): XClaimParams {
        this.idleUnixTime = idleUnixTime
        return this
    }

    public func retryCount(retryCount: Int64): XClaimParams {
        this.retryCountVal = retryCount
        return this
    }

    public func force(): XClaimParams {
        this.forceVal = true
        return this
    }

    public func buildArgs(commandArgs: CommandArgs): Unit {
        if (let Some(idleTime) <- idleTime) {
            commandArgs.add(CommandKeyword.IDLE).add(idleTime)
        }
        if (let Some(idleUnixTime) <- idleUnixTime) {
            commandArgs.add(CommandKeyword.TIME).add(idleUnixTime)
        }
        if (let Some(retryCount) <- retryCountVal) {
            commandArgs.add(CommandKeyword.RETRYCOUNT).add(retryCount)
        }
        if (forceVal) {
            commandArgs.add(CommandKeyword.FORCE)
        }
    }
}

public class XAutoClaimParams <: CompositeArg {
    public init() {
    }

    private var countVal: ?Int64 = None

    public func count(count: Int64): XAutoClaimParams {
        this.countVal = count
        return this
    }

    public func buildArgs(commandArgs: CommandArgs): Unit {
        if (let Some(count) <- countVal) {
            commandArgs.add(CommandKeyword.COUNT).add(count)
        }
    }
}

public class XAddParams <: CompositeArg {
    private var idVal: ?String = None
    private var maxLenVal: ?Int64 = None
    private var approximateTrimmingVal = false
    private var exactTrimmingVal = false
    private var nomkstream = false
    private var minIdVal: ?String = None
    private var limitVal: ?Int64 = None

    public func noMkStream(): XAddParams {
        this.nomkstream = true
        return this
    }

    public func id(id: String): XAddParams {
        this.idVal = id
        return this
    }

    public func id(id: StreamEntryID): XAddParams {
        return this.id(id.toString())
    }

    public func id(time: Int64, sequence: Int64): XAddParams {
        return this.id("${time}-${sequence}")
    }

    public func id(time: Int64): XAddParams {
        return this.id("${time}-*")
    }

    public func maxLen(maxLen: Int64): XAddParams {
        this.maxLenVal = maxLen
        return this
    }

    public func minId(minId: String): XAddParams {
        this.minIdVal = minId
        return this
    }

    public func approximateTrimming(): XAddParams {
        this.approximateTrimmingVal = true
        return this
    }

    public func exactTrimming(): XAddParams {
        this.exactTrimmingVal = true
        return this
    }

    public func limit(limit: Int64): XAddParams {
        this.limitVal = limit
        return this
    }

    public func buildArgs(commandArgs: CommandArgs): Unit {
        if (nomkstream) {
            commandArgs.add(CommandKeyword.NOMKSTREAM)
        }

        if (let Some(maxLen) <- maxLenVal) {
            commandArgs.add(CommandKeyword.MAXLEN)

            if (approximateTrimmingVal) {
                commandArgs.add("~")
            } else if (exactTrimmingVal) {
                commandArgs.add("=")
            }

            commandArgs.add(maxLen)
        } else if (let Some(minId) <- minIdVal) {
            commandArgs.add(CommandKeyword.MINID)

            if (approximateTrimmingVal) {
                commandArgs.add("~")
            } else if (exactTrimmingVal) {
                commandArgs.add("=")
            }

            commandArgs.add(minId)
        }

        if (let Some(limit) <- limitVal) {
            commandArgs.add(CommandKeyword.LIMIT).add(limit)
        }

        if (let Some(id) <- idVal) {
            commandArgs.add(id)
        } else {
            commandArgs.add(NewStreamEntryID.NEW_ENTRY.toString())
        }
    }
}
