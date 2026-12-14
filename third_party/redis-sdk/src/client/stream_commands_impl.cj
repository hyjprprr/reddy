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

package redis_sdk.client

public class StreamCommandsImpl <: BaseCommand & StreamCommands {
    public init(commandExecutor: CommandExecutor) {
        super(commandExecutor)
    }

    public func xack(key: String, group: String, ids: Array<StreamEntryID>): Int64 {
        let command = RedisCommandBuilder.xack(key, group, ids)
        return executeCommand<Int64>(command)
    }

    public func xadd(key: String, hash: Map<String, String>): ?StreamEntryID {
        let command = RedisCommandBuilder.xadd(key, hash)
        return executeCommand<StreamEntryID>(command)
    }

    public func xadd(key: String, id: StreamEntryID, hash: Map<String, String>): ?StreamEntryID {
        let command = RedisCommandBuilder.xadd(key, id, hash)
        return executeCommand<StreamEntryID>(command)
    }

    public func xadd(key: String, params: XAddParams, hash: Map<String, String>): ?StreamEntryID {
        let command = RedisCommandBuilder.xadd(key, params, hash)
        return executeCommand<StreamEntryID>(command)
    }

    public func xautoclaim(
        key: String,
        group: String,
        consumerName: String,
        minIdleTime: Int64,
        start: StreamEntryID,
        params: XAutoClaimParams
    ): (StreamEntryID, ArrayList<StreamEntry>) {
        let command = RedisCommandBuilder.xautoclaim(key, group, consumerName, minIdleTime, start, params)
        return executeCommand<(StreamEntryID, ArrayList<StreamEntry>)>(command)
    }

    public func xautoclaimJustId(
        key: String,
        group: String,
        consumerName: String,
        minIdleTime: Int64,
        start: StreamEntryID,
        params: XAutoClaimParams
    ): (StreamEntryID, ArrayList<StreamEntryID>) {
        let command = RedisCommandBuilder.xautoclaimJustId(key, group, consumerName, minIdleTime, start, params)
        return executeCommand<(StreamEntryID, ArrayList<StreamEntryID>)>(command)
    }

    public func xclaim(
        key: String,
        group: String,
        consumerName: String,
        minIdleTime: Int64,
        params: XClaimParams,
        ids: Array<StreamEntryID>
    ): ArrayList<StreamEntry> {
        let command = RedisCommandBuilder.xclaim(key, group, consumerName, minIdleTime, params, ids)
        return executeCommand<ArrayList<StreamEntry>>(command)
    }

    public func xclaimJustId(
        key: String,
        group: String,
        consumerName: String,
        minIdleTime: Int64,
        params: XClaimParams,
        ids: Array<StreamEntryID>
    ): ArrayList<StreamEntryID> {
        let command = RedisCommandBuilder.xclaimJustId(key, group, consumerName, minIdleTime, params, ids)
        return executeCommand<ArrayList<StreamEntryID>>(command)
    }

    public func xdel(key: String, ids: Array<StreamEntryID>): Int64 {
        let command = RedisCommandBuilder.xdel(key, ids)
        return executeCommand<Int64>(command)
    }

    public func xgroupCreate(key: String, groupName: String, makeStream: Bool): String {
        let command = RedisCommandBuilder.xgroupCreate(key, groupName, makeStream)
        return executeCommand<String>(command)
    }

    public func xgroupCreate(key: String, groupName: String, id: StreamEntryID, makeStream: Bool): String {
        let command = RedisCommandBuilder.xgroupCreate(key, groupName, id, makeStream)
        return executeCommand<String>(command)
    }

    public func xgroupCreateConsumer(key: String, groupName: String, consumerName: String): Bool {
        let command = RedisCommandBuilder.xgroupCreateConsumer(key, groupName, consumerName)
        return executeCommand<Bool>(command)
    }

    public func xgroupDelConsumer(key: String, groupName: String, consumerName: String): Int64 {
        let command = RedisCommandBuilder.xgroupDelConsumer(key, groupName, consumerName)
        return executeCommand<Int64>(command)
    }

    public func xgroupDestroy(key: String, groupName: String): Int64 {
        let command = RedisCommandBuilder.xgroupDestroy(key, groupName)
        return executeCommand<Int64>(command)
    }

    public func xgroupSetID(key: String, groupName: String, id: StreamEntryID): String {
        let command = RedisCommandBuilder.xgroupSetID(key, groupName, id)
        return executeCommand<String>(command)
    }

    public func xinfoConsumers(key: String, group: String): ArrayList<StreamConsumerInfo> {
        let command = RedisCommandBuilder.xinfoConsumers(key, group)
        return executeCommand<ArrayList<StreamConsumerInfo>>(command)
    }

    public func xinfoGroups(key: String): ArrayList<StreamGroupInfo> {
        let command = RedisCommandBuilder.xinfoGroups(key)
        return executeCommand<ArrayList<StreamGroupInfo>>(command)
    }

    public func xinfoStream(key: String): StreamInfo {
        let command = RedisCommandBuilder.xinfoStream(key)
        return executeCommand<StreamInfo>(command)
    }

    public func xinfoStreamFull(key: String): StreamFullInfo {
        let command = RedisCommandBuilder.xinfoStreamFull(key)
        return executeCommand<StreamFullInfo>(command)
    }

    public func xinfoStreamFull(key: String, count: Int64): StreamFullInfo {
        let command = RedisCommandBuilder.xinfoStreamFull(key, count)
        return executeCommand<StreamFullInfo>(command)
    }

    public func xlen(key: String): Int64 {
        let command = RedisCommandBuilder.xlen(key)
        return executeCommand<Int64>(command)
    }

    public func xpending(key: String, groupName: String): StreamPendingSummary {
        let command = RedisCommandBuilder.xpending(key, groupName)
        return executeCommand<StreamPendingSummary>(command)
    }

    public func xpending(key: String, groupName: String, params: XPendingParams): ArrayList<StreamPendingEntry> {
        let command = RedisCommandBuilder.xpending(key, groupName, params)
        return executeCommand<ArrayList<StreamPendingEntry>>(command)
    }

    public func xrange(key: String, start: ?StreamEntryID, end: ?StreamEntryID): ArrayList<StreamEntry> {
        let command = RedisCommandBuilder.xrange(key, start, end)
        return executeCommand<ArrayList<StreamEntry>>(command)
    }

    public func xrange(key: String, start: ?StreamEntryID, end: ?StreamEntryID, count: Int64): ArrayList<StreamEntry> {
        let command = RedisCommandBuilder.xrange(key, start, end, count)
        return executeCommand<ArrayList<StreamEntry>>(command)
    }

    public func xrange(key: String, start: String, end: String): ArrayList<StreamEntry> {
        let command = RedisCommandBuilder.xrange(key, start, end)
        return executeCommand<ArrayList<StreamEntry>>(command)
    }

    public func xrange(key: String, start: String, end: String, count: Int64): ArrayList<StreamEntry> {
        let command = RedisCommandBuilder.xrange(key, start, end, count)
        return executeCommand<ArrayList<StreamEntry>>(command)
    }

    public func xread(xreadParams: XReadParams, streams: Map<String, StreamEntryID>): ?ArrayList<(String, ArrayList<StreamEntry>)> {
        let command = RedisCommandBuilder.xread(xreadParams, streams)
        return executeCommand<ArrayList<(String, ArrayList<StreamEntry>)>>(command)
    }

    public func xreadGroup(
        groupName: String,
        consumer: String,
        params: XReadGroupParams,
        streams: Map<String, StreamEntryID>
    ): ?ArrayList<(String, ArrayList<StreamEntry>)> {
        let command = RedisCommandBuilder.xreadGroup(groupName, consumer, params, streams)
        return executeCommand<ArrayList<(String, ArrayList<StreamEntry>)>>(command)
    }

    public func xrevrange(key: String, end: ?StreamEntryID, start: ?StreamEntryID): ArrayList<StreamEntry> {
        let command = RedisCommandBuilder.xrevrange(key, end, start)
        return executeCommand<ArrayList<StreamEntry>>(command)
    }

    public func xrevrange(key: String, end: ?StreamEntryID, start: ?StreamEntryID, count: Int64): ArrayList<StreamEntry> {
        let command = RedisCommandBuilder.xrevrange(key, end, start, count)
        return executeCommand<ArrayList<StreamEntry>>(command)
    }

    public func xrevrange(key: String, end: String, start: String): ArrayList<StreamEntry> {
        let command = RedisCommandBuilder.xrevrange(key, end, start)
        return executeCommand<ArrayList<StreamEntry>>(command)
    }

    public func xrevrange(key: String, end: String, start: String, count: Int64): ArrayList<StreamEntry> {
        let command = RedisCommandBuilder.xrevrange(key, end, start, count)
        return executeCommand<ArrayList<StreamEntry>>(command)
    }

    public func xtrim(key: String, maxLen: Int64, approximate: Bool): Int64 {
        let command = RedisCommandBuilder.xtrim(key, maxLen, approximate)
        return executeCommand<Int64>(command)
    }

    public func xtrim(key: String, params: XTrimParams): Int64 {
        let command = RedisCommandBuilder.xtrim(key, params)
        return executeCommand<Int64>(command)
    }
}
