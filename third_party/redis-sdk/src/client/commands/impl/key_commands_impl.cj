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

public class KeyCommandsImpl <: BaseCommand & KeyCommands {
    public init(commandExecutor: CommandExecutor) {
        super(commandExecutor)
    }

    public func exists(key: String): Bool {
        let redisCommand = RedisCommandBuilder.exists(key)
        return executeCommand<Bool>(redisCommand)
    }

    public func exists(keys: Array<String>): Int64 {
        let redisCommand = RedisCommandBuilder.exists(keys)
        return executeCommand<Int64>(redisCommand)
    }

    public func persist(key: String): Int64 {
        let redisCommand = RedisCommandBuilder.persist(key)
        return executeCommand<Int64>(redisCommand)
    }

    public func Type(key: String): String {
        let redisCommand = RedisCommandBuilder.Type(key)
        return executeCommand<String>(redisCommand)
    }

    public func dump(key: String): ?Array<Byte> {
        let redisCommand = RedisCommandBuilder.dump(key)
        return executeCommand<Array<Byte>>(redisCommand)
    }

    public func restore(key: String, ttl: Int64, serializedValue: Array<Byte>): String {
        let redisCommand = RedisCommandBuilder.restore(key, ttl, serializedValue)
        return executeCommand<String>(redisCommand)
    }

    public func restore(key: String, ttl: Int64, serializedValue: Array<Byte>, params: RestoreParams): String {
        let redisCommand = RedisCommandBuilder.restore(key, ttl, serializedValue, params)
        return executeCommand<String>(redisCommand)
    }

    public func expire(key: String, seconds: Int64): Int64 {
        let redisCommand = RedisCommandBuilder.expire(key, seconds)
        return executeCommand<Int64>(redisCommand)
    }

    public func expire(key: String, seconds: Int64, expiryOption: ExpiryOption): Int64 {
        let redisCommand = RedisCommandBuilder.expire(key, seconds, expiryOption)
        return executeCommand<Int64>(redisCommand)
    }

    public func pexpire(key: String, milliseconds: Int64): Int64 {
        let redisCommand = RedisCommandBuilder.pexpire(key, milliseconds)
        return executeCommand<Int64>(redisCommand)
    }

    public func pexpire(key: String, milliseconds: Int64, expiryOption: ExpiryOption): Int64 {
        let redisCommand = RedisCommandBuilder.pexpire(key, milliseconds, expiryOption)
        return executeCommand<Int64>(redisCommand)
    }

    public func expireTime(key: String): Int64 {
        let redisCommand = RedisCommandBuilder.expireTime(key)
        return executeCommand<Int64>(redisCommand)
    }

    public func pexpireTime(key: String): Int64 {
        let redisCommand = RedisCommandBuilder.pexpireTime(key)
        return executeCommand<Int64>(redisCommand)
    }

    public func expireAt(key: String, unixTime: Int64): Int64 {
        let redisCommand = RedisCommandBuilder.expireAt(key, unixTime)
        return executeCommand<Int64>(redisCommand)
    }

    public func expireAt(key: String, unixTime: Int64, expiryOption: ExpiryOption): Int64 {
        let redisCommand = RedisCommandBuilder.expireAt(key, unixTime, expiryOption)
        return executeCommand<Int64>(redisCommand)
    }

    public func pexpireAt(key: String, millisecondsTimestamp: Int64): Int64 {
        let redisCommand = RedisCommandBuilder.pexpireAt(key, millisecondsTimestamp)
        return executeCommand<Int64>(redisCommand)
    }

    public func pexpireAt(key: String, millisecondsTimestamp: Int64, expiryOption: ExpiryOption): Int64 {
        let redisCommand = RedisCommandBuilder.pexpireAt(key, millisecondsTimestamp, expiryOption)
        return executeCommand<Int64>(redisCommand)
    }

    public func ttl(key: String): Int64 {
        let redisCommand = RedisCommandBuilder.ttl(key)
        return executeCommand<Int64>(redisCommand)
    }

    public func pttl(key: String): Int64 {
        let redisCommand = RedisCommandBuilder.pttl(key)
        return executeCommand<Int64>(redisCommand)
    }

    public func touch(key: String): Int64 {
        let redisCommand = RedisCommandBuilder.touch(key)
        return executeCommand<Int64>(redisCommand)
    }

    public func touch(keys: Array<String>): Int64 {
        let redisCommand = RedisCommandBuilder.touch(keys)
        return executeCommand<Int64>(redisCommand)
    }

    public func sort(key: String): ArrayList<String> {
        let redisCommand = RedisCommandBuilder.sort(key)
        return executeCommand<ArrayList<String>>(redisCommand)
    }

    public func sort(key: String, dstkey: String): Int64 {
        let redisCommand = RedisCommandBuilder.sort(key, dstkey)
        return executeCommand<Int64>(redisCommand)
    }

    public func sort(key: String, sortingParameters: SortingParams): ArrayList<?String> {
        let redisCommand = RedisCommandBuilder.sort(key, sortingParameters)
        return executeCommand<ArrayList<?String>>(redisCommand)
    }

    public func sort(key: String, sortingParameters: SortingParams, dstkey: String): Int64 {
        let redisCommand = RedisCommandBuilder.sort(key, sortingParameters, dstkey)
        return executeCommand<Int64>(redisCommand)
    }

    public func sortReadonly(key: String, sortingParams: SortingParams): ArrayList<?String> {
        let redisCommand = RedisCommandBuilder.sort(key, sortingParams)
        return executeCommand<ArrayList<?String>>(redisCommand)
    }

    public func del(key: String): Int64 {
        let redisCommand = RedisCommandBuilder.del(key)
        return executeCommand<Int64>(redisCommand)
    }

    public func del(keys: Array<String>): Int64 {
        let redisCommand = RedisCommandBuilder.del(keys)
        return executeCommand<Int64>(redisCommand)
    }

    public func unlink(key: String): Int64 {
        let redisCommand = RedisCommandBuilder.unlink(key)
        return executeCommand<Int64>(redisCommand)
    }

    public func unlink(keys: Array<String>): Int64 {
        let redisCommand = RedisCommandBuilder.unlink(keys)
        return executeCommand<Int64>(redisCommand)
    }

    public func copy(srcKey: String, dstkey: String, replace: Bool): Bool {
        let redisCommand = RedisCommandBuilder.copy(srcKey, dstkey, replace)
        return executeCommand<Bool>(redisCommand)
    }

    public func rename(oldkey: String, newkey: String): String {
        let redisCommand = RedisCommandBuilder.rename(oldkey, newkey)
        return executeCommand<String>(redisCommand)
    }

    public func renamenx(oldkey: String, newkey: String): Int64 {
        let redisCommand = RedisCommandBuilder.renamenx(oldkey, newkey)
        return executeCommand<Int64>(redisCommand)
    }

    public func migrate(host: String, port: Int64, key: String, timeout: Int64): String {
        let redisCommand = RedisCommandBuilder.migrate(host, port, key, timeout)
        return executeCommand<String>(redisCommand)
    }

    public func migrate(host: String, port: Int64, timeout: Int64, params: MigrateParams, keys: Array<String>): String {
        let redisCommand = RedisCommandBuilder.migrate(host, port, timeout, params, keys)
        return executeCommand<String>(redisCommand)
    }

    public func keys(pattern: String): HashSet<String> {
        let redisCommand = RedisCommandBuilder.keys(pattern)
        return executeCommand<HashSet<String>>(redisCommand)
    }

    public func scan(cursor: String): (String, ArrayList<String>) {
        let redisCommand = RedisCommandBuilder.scan(cursor)
        return executeCommand<(String, ArrayList<String>)>(redisCommand)
    }

    public func scan(cursor: String, params: ScanParams): (String, ArrayList<String>) {
        let redisCommand = RedisCommandBuilder.scan(cursor, params)
        return executeCommand<(String, ArrayList<String>)>(redisCommand)
    }

    public func randomKey(): ?String {
        let redisCommand = RedisCommandBuilder.randomKey()
        return executeCommand<String>(redisCommand)
    }

    public func memoryUsage(key: String): ?Int64 {
        let redisCommand = RedisCommandBuilder.memoryUsage(key)
        return executeCommand<Int64>(redisCommand)
    }

    public func memoryUsage(key: String, samples: Int64): ?Int64 {
        let redisCommand = RedisCommandBuilder.memoryUsage(key, samples)
        return executeCommand<Int64>(redisCommand)
    }

    public func objectRefcount(key: String): ?Int64 {
        let redisCommand = RedisCommandBuilder.objectRefcount(key)
        return executeCommand<Int64>(redisCommand)
    }

    public func objectEncoding(key: String): ?String {
        let redisCommand = RedisCommandBuilder.objectEncoding(key)
        return executeCommand<String>(redisCommand)
    }

    public func objectIdletime(key: String): ?Int64 {
        let redisCommand = RedisCommandBuilder.objectIdletime(key)
        return executeCommand<Int64>(redisCommand)
    }

    public func objectFreq(key: String): ?Int64 {
        let redisCommand = RedisCommandBuilder.objectFreq(key)
        return executeCommand<Int64>(redisCommand)
    }

    public func memoryDoctor(): String {
        let redisCommand = RedisCommandBuilder.memoryDoctor()
        return executeCommand<String>(redisCommand)
    }
}
