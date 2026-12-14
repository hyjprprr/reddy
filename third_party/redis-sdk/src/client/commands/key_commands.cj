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

public interface KeyCommands {
    func exists(key: String): Bool

    func exists(keys: Array<String>): Int64

    func persist(key: String): Int64

    func Type(key: String): String

    func dump(key: String): ?Array<Byte>

    func restore(key: String, ttl: Int64, serializedValue: Array<Byte>): String

    func restore(key: String, ttl: Int64, serializedValue: Array<Byte>, params: RestoreParams): String

    func expire(key: String, seconds: Int64): Int64

    func expire(key: String, seconds: Int64, expiryOption: ExpiryOption): Int64

    func pexpire(key: String, milliseconds: Int64): Int64

    func pexpire(key: String, milliseconds: Int64, expiryOption: ExpiryOption): Int64

    func expireTime(key: String): Int64

    func pexpireTime(key: String): Int64

    func expireAt(key: String, unixTime: Int64): Int64

    func expireAt(key: String, unixTime: Int64, expiryOption: ExpiryOption): Int64

    func pexpireAt(key: String, millisecondsTimestamp: Int64): Int64

    func pexpireAt(key: String, millisecondsTimestamp: Int64, expiryOption: ExpiryOption): Int64

    func ttl(key: String): Int64

    func pttl(key: String): Int64

    func touch(key: String): Int64

    func touch(keys: Array<String>): Int64

    func sort(key: String): ArrayList<String>

    func sort(key: String, dstkey: String): Int64

    func sort(key: String, sortingParameters: SortingParams): ArrayList<?String>

    func sort(key: String, sortingParameters: SortingParams, dstkey: String): Int64

    func sortReadonly(key: String, sortingParams: SortingParams): ArrayList<?String>

    func del(key: String): Int64

    func del(keys: Array<String>): Int64

    func unlink(key: String): Int64

    func unlink(keys: Array<String>): Int64

    func copy(srcKey: String, dstkey: String, replace: Bool): Bool

    func rename(oldkey: String, newkey: String): String

    func renamenx(oldkey: String, newkey: String): Int64

    func migrate(host: String, port: Int64, key: String, timeout: Int64): String

    func migrate(host: String, port: Int64, timeout: Int64, params: MigrateParams, keys: Array<String>): String

    func keys(pattern: String): HashSet<String>

    func scan(cursor: String): (String, ArrayList<String>)

    func scan(cursor: String, params: ScanParams): (String, ArrayList<String>)

    func randomKey(): ?String

    func memoryUsage(key: String): ?Int64

    func memoryUsage(key: String, samples: Int64): ?Int64

    func objectRefcount(key: String): ?Int64

    func objectEncoding(key: String): ?String

    func objectIdletime(key: String): ?Int64

    func objectFreq(key: String): ?Int64
}

public interface KeyCommandsBuilder {
    func exists(key: String): ParameterizedRedisCommand<Bool>

    func exists(keys: Array<String>): ParameterizedRedisCommand<Int64>

    func persist(key: String): ParameterizedRedisCommand<Int64>

    func Type(key: String): ParameterizedRedisCommand<String>

    func dump(key: String): ParameterizedRedisCommand<?Array<Byte>>

    func restore(key: String, ttl: Int64, serializedValue: Array<Byte>): ParameterizedRedisCommand<String>

    func restore(key: String, ttl: Int64, serializedValue: Array<Byte>, params: RestoreParams): ParameterizedRedisCommand<String>

    func expire(key: String, seconds: Int64): ParameterizedRedisCommand<Int64>

    func expire(key: String, seconds: Int64, expiryOption: ExpiryOption): ParameterizedRedisCommand<Int64>

    func pexpire(key: String, milliseconds: Int64): ParameterizedRedisCommand<Int64>

    func pexpire(key: String, milliseconds: Int64, expiryOption: ExpiryOption): ParameterizedRedisCommand<Int64>

    func expireTime(key: String): ParameterizedRedisCommand<Int64>

    func pexpireTime(key: String): ParameterizedRedisCommand<Int64>

    func expireAt(key: String, unixTime: Int64): ParameterizedRedisCommand<Int64>

    func expireAt(key: String, unixTime: Int64, expiryOption: ExpiryOption): ParameterizedRedisCommand<Int64>

    func pexpireAt(key: String, millisecondsTimestamp: Int64): ParameterizedRedisCommand<Int64>

    func pexpireAt(key: String, millisecondsTimestamp: Int64, expiryOption: ExpiryOption): ParameterizedRedisCommand<Int64>

    func ttl(key: String): ParameterizedRedisCommand<Int64>

    func pttl(key: String): ParameterizedRedisCommand<Int64>

    func touch(key: String): ParameterizedRedisCommand<Int64>

    func touch(keys: Array<String>): ParameterizedRedisCommand<Int64>

    func sort(key: String): ParameterizedRedisCommand<ArrayList<String>>

    func sort(key: String, dstkey: String): ParameterizedRedisCommand<Int64>

    func sort(key: String, sortingParameters: SortingParams): ParameterizedRedisCommand<ArrayList<?String>>

    func sort(key: String, sortingParameters: SortingParams, dstkey: String): ParameterizedRedisCommand<Int64>

    func sortReadonly(key: String, sortingParams: SortingParams): ParameterizedRedisCommand<ArrayList<?String>>

    func del(key: String): ParameterizedRedisCommand<Int64>

    func del(keys: Array<String>): ParameterizedRedisCommand<Int64>

    func unlink(key: String): ParameterizedRedisCommand<Int64>

    func unlink(keys: Array<String>): ParameterizedRedisCommand<Int64>

    func copy(srcKey: String, dstkey: String, replace: Bool): ParameterizedRedisCommand<Bool>

    func rename(oldkey: String, newkey: String): ParameterizedRedisCommand<String>

    func renamenx(oldkey: String, newkey: String): ParameterizedRedisCommand<Int64>

    func migrate(host: String, port: Int64, key: String, timeout: Int64): ParameterizedRedisCommand<String>

    func migrate(host: String, port: Int64, timeout: Int64, params: MigrateParams, keys: Array<String>): ParameterizedRedisCommand<String>

    func keys(pattern: String): ParameterizedRedisCommand<HashSet<String>>

    func scan(cursor: String): ParameterizedRedisCommand<(String, ArrayList<String>)>

    func scan(cursor: String, params: ScanParams): ParameterizedRedisCommand<(String, ArrayList<String>)>

    func randomKey(): ParameterizedRedisCommand<?String>

    func memoryUsage(key: String): ParameterizedRedisCommand<?Int64>

    func memoryUsage(key: String, samples: Int64): ParameterizedRedisCommand<?Int64>

    func objectRefcount(key: String): ParameterizedRedisCommand<?Int64>

    func objectEncoding(key: String): ParameterizedRedisCommand<?String>

    func objectIdletime(key: String): ParameterizedRedisCommand<?Int64>

    func objectFreq(key: String): ParameterizedRedisCommand<?Int64>
}
