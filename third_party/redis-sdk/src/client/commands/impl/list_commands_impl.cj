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

public class ListCommandsImpl <: BaseCommand & ListCommands {
    public init(commandExecutor: CommandExecutor) {
        super(commandExecutor)
    }

    public func blmove(
        source: String,
        destination: String,
        fromDir: ListDirection,
        toDir: ListDirection,
        timeout: Float64
    ): ?String {
        let command = RedisCommandBuilder.blmove(source, destination, fromDir, toDir, timeout)
        return executeCommand<String>(command)
    }

    public func blmpop(timeout: Float64, direction: ListDirection, keys: Array<String>): ?(String, ArrayList<String>) {
        let command = RedisCommandBuilder.blmpop(timeout, direction, keys)
        return executeCommand<(String, ArrayList<String>)>(command)
    }

    public func blmpop(timeout: Float64, direction: ListDirection, count: Int64, keys: Array<String>): ?(String, 
        ArrayList<String>) {
        let command = RedisCommandBuilder.blmpop(timeout, direction, count, keys)
        return executeCommand<(String, ArrayList<String>)>(command)
    }

    public func blpop(timeout: Int64, keys: Array<String>): ?(String, String) {
        let command = RedisCommandBuilder.blpop(timeout, keys)
        return executeCommand<(String, String)>(command)
    }

    public func blpop(timeout: Float64, keys: Array<String>): ?(String, String) {
        let command = RedisCommandBuilder.blpop(timeout, keys)
        return executeCommand<(String, String)>(command)
    }

    public func brpop(timeout: Int64, keys: Array<String>): ?(String, String) {
        let command = RedisCommandBuilder.brpop(timeout, keys)
        return executeCommand<(String, String)>(command)
    }

    public func brpop(timeout: Float64, keys: Array<String>): ?(String, String) {
        let command = RedisCommandBuilder.brpop(timeout, keys)
        return executeCommand<(String, String)>(command)
    }

    public func brpoplpush(source: String, destination: String, timeout: Int64): ?String {
        let command = RedisCommandBuilder.brpoplpush(source, destination, timeout)
        return executeCommand<String>(command)
    }

    public func lindex(key: String, index: Int64): ?String {
        let command = RedisCommandBuilder.lindex(key, index)
        return executeCommand<String>(command)
    }

    public func linsert(key: String, wherePos: ListPosition, pivot: String, value: String): Int64 {
        let command = RedisCommandBuilder.linsert(key, wherePos, pivot, value)
        return executeCommand<Int64>(command)
    }

    public func llen(key: String): Int64 {
        let command = RedisCommandBuilder.llen(key)
        return executeCommand<Int64>(command)
    }

    public func lmove(source: String, destination: String, fromDir: ListDirection, toDir: ListDirection): ?String {
        let command = RedisCommandBuilder.lmove(source, destination, fromDir, toDir)
        return executeCommand<String>(command)
    }

    public func lmpop(direction: ListDirection, keys: Array<String>): ?(String, ArrayList<String>) {
        let command = RedisCommandBuilder.lmpop(direction, keys)
        return executeCommand<(String, ArrayList<String>)>(command)
    }

    public func lmpop(direction: ListDirection, count: Int64, keys: Array<String>): ?(String, ArrayList<String>) {
        let command = RedisCommandBuilder.lmpop(direction, count, keys)
        return executeCommand<(String, ArrayList<String>)>(command)
    }

    public func lpop(key: String): ?String {
        let command = RedisCommandBuilder.lpop(key)
        return executeCommand<String>(command)
    }

    public func lpop(key: String, count: Int64): ?ArrayList<String> {
        let command = RedisCommandBuilder.lpop(key, count)
        return executeCommand<ArrayList<String>>(command)
    }

    public func lpos(key: String, value: String): ?Int64 {
        let command = RedisCommandBuilder.lpos(key, value)
        return executeCommand<Int64>(command)
    }

    public func lpos(key: String, value: String, args: LPosParams): ?Int64 {
        let command = RedisCommandBuilder.lpos(key, value, args)
        return executeCommand<Int64>(command)
    }

    public func lpos(key: String, value: String, args: LPosParams, count: Int64): ?ArrayList<Int64> {
        let command = RedisCommandBuilder.lpos(key, value, args, count)
        return executeCommand<ArrayList<Int64>>(command)
    }

    public func lpush(key: String, values: Array<String>): Int64 {
        let command = RedisCommandBuilder.lpush(key, values)
        return executeCommand<Int64>(command)
    }

    public func lpushx(key: String, values: Array<String>): Int64 {
        let command = RedisCommandBuilder.lpushx(key, values)
        return executeCommand<Int64>(command)
    }

    public func lrange(key: String, start: Int64, stop: Int64): ArrayList<String> {
        let command = RedisCommandBuilder.lrange(key, start, stop)
        return executeCommand<ArrayList<String>>(command)
    }

    public func lrem(key: String, count: Int64, value: String): Int64 {
        let command = RedisCommandBuilder.lrem(key, count, value)
        return executeCommand<Int64>(command)
    }

    public func lset(key: String, index: Int64, value: String): String {
        let command = RedisCommandBuilder.lset(key, index, value)
        return executeCommand<String>(command)
    }

    public func ltrim(key: String, start: Int64, stop: Int64): String {
        let command = RedisCommandBuilder.ltrim(key, start, stop)
        return executeCommand<String>(command)
    }

    public func rpop(key: String): ?String {
        let command = RedisCommandBuilder.rpop(key)
        return executeCommand<String>(command)
    }

    public func rpop(key: String, count: Int64): ?ArrayList<String> {
        let command = RedisCommandBuilder.rpop(key, count)
        return executeCommand<ArrayList<String>>(command)
    }

    public func rpoplpush(source: String, destination: String): ?String {
        let command = RedisCommandBuilder.rpoplpush(source, destination)
        return executeCommand<String>(command)
    }

    public func rpush(key: String, values: Array<String>): Int64 {
        let command = RedisCommandBuilder.rpush(key, values)
        return executeCommand<Int64>(command)
    }

    public func rpushx(key: String, values: Array<String>): Int64 {
        let command = RedisCommandBuilder.rpushx(key, values)
        return executeCommand<Int64>(command)
    }
}
