/**
 * Copyright 2026 Beijing Baolande Software Corporation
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

public class BloomFilterCommandsBuilderImpl <: BloomFilterCommandsBuilder {
    public func bfadd(key: String, item: String): ParameterizedRedisCommand<Bool> {
        let commandArgs = CommandArgs().key(key).add(item)
        return ParameterizedRedisCommand<Bool>(
            CommandType.BFADD,
            commandArgs,
            ResponseBuilderFactory.boolBuilder
        )
    }

    public func bfcard(key: String): ParameterizedRedisCommand<Int64> {
        let commandArgs = CommandArgs().key(key)
        return ParameterizedRedisCommand<Int64>(
            CommandType.BFCARD,
            commandArgs,
            ResponseBuilderFactory.integerBuilder
        )
    }

    public func bfexists(key: String, item: String): ParameterizedRedisCommand<Bool> {
        let commandArgs = CommandArgs().key(key).add(item)
        return ParameterizedRedisCommand<Bool>(
            CommandType.BFEXISTS,
            commandArgs,
            ResponseBuilderFactory.boolBuilder
        )
    }

    public func bfinfo(key: String): ParameterizedRedisCommand<BloomFilterInfo> {
        let commandArgs = CommandArgs().key(key)
        return ParameterizedRedisCommand<BloomFilterInfo>(
            CommandType.BFINFO,
            commandArgs,
            BloomFilterInfoResponseBuilder()
        )
    }

    public func bfinfo(key: String, section: BloomFilterInfoSection): ParameterizedRedisCommand<Int64> {
        let commandArgs = CommandArgs().key(key).add(section)
        return ParameterizedRedisCommand<Int64>(
            CommandType.BFINFO,
            commandArgs,
            BloomFilterInfoSingleValueResponseBuilder()
        )
    }

    public func bfinsert(key: String, items: Array<String>): ParameterizedRedisCommand<ArrayList<Bool>> {
        checkItemsNotEmpty(items, "BF.INSERT")
        let commandArgs = CommandArgs().key(key)
        commandArgs.add(CommandKeyword.ITEMS)
        for (item in items) {
            commandArgs.add(item)
        }
        return ParameterizedRedisCommand<ArrayList<Bool>>(
            CommandType.BFINSERT,
            commandArgs,
            ResponseBuilderFactory.listOfBoolBuilder
        )
    }

    public func bfinsert(
        key: String,
        items: Array<String>,
        params: BloomFilterInsertParams
    ): ParameterizedRedisCommand<ArrayList<Bool>> {
        checkItemsNotEmpty(items, "BF.INSERT")
        let commandArgs = CommandArgs().key(key)
        params.buildArgs(commandArgs)
        commandArgs.add(CommandKeyword.ITEMS)
        for (item in items) {
            commandArgs.add(item)
        }
        return ParameterizedRedisCommand<ArrayList<Bool>>(
            CommandType.BFINSERT,
            commandArgs,
            ResponseBuilderFactory.listOfBoolBuilder
        )
    }

    public func bfloadchunk(key: String, iterator: Int64, data: Array<Byte>): ParameterizedRedisCommand<String> {
        let commandArgs = CommandArgs().key(key).add(iterator).add(data)
        return ParameterizedRedisCommand<String>(
            CommandType.BFLOADCHUNK,
            commandArgs,
            ResponseBuilderFactory.stringBuilder
        )
    }

    public func bfmadd(key: String, items: Array<String>): ParameterizedRedisCommand<ArrayList<Bool>> {
        checkItemsNotEmpty(items, "BF.MADD")
        let commandArgs = CommandArgs().key(key)
        for (item in items) {
            commandArgs.add(item)
        }
        return ParameterizedRedisCommand<ArrayList<Bool>>(
            CommandType.BFMADD,
            commandArgs,
            ResponseBuilderFactory.listOfBoolBuilder
        )
    }

    public func bfmexists(key: String, items: Array<String>): ParameterizedRedisCommand<ArrayList<Bool>> {
        checkItemsNotEmpty(items, "BF.MEXISTS")
        let commandArgs = CommandArgs().key(key)
        for (item in items) {
            commandArgs.add(item)
        }
        return ParameterizedRedisCommand<ArrayList<Bool>>(
            CommandType.BFMEXISTS,
            commandArgs,
            ResponseBuilderFactory.listOfBoolBuilder
        )
    }

    public func bfreserve(key: String, errorRate: Float64, capacity: Int64): ParameterizedRedisCommand<String> {
        let commandArgs = CommandArgs().key(key).add(errorRate).add(capacity)
        return ParameterizedRedisCommand<String>(
            CommandType.BFRESERVE,
            commandArgs,
            ResponseBuilderFactory.stringBuilder
        )
    }

    public func bfreserve(
        key: String,
        errorRate: Float64,
        capacity: Int64,
        params: BloomFilterReserveParams
    ): ParameterizedRedisCommand<String> {
        let commandArgs = CommandArgs().key(key).add(errorRate).add(capacity)
        params.buildArgs(commandArgs)
        return ParameterizedRedisCommand<String>(
            CommandType.BFRESERVE,
            commandArgs,
            ResponseBuilderFactory.stringBuilder
        )
    }

    public func bfscandump(key: String, iterator: Int64): ParameterizedRedisCommand<(Int64, ?Array<Byte>)> {
        let commandArgs = CommandArgs().key(key).add(iterator)
        return ParameterizedRedisCommand<(Int64, ?Array<Byte>)>(
            CommandType.BFSCANDUMP,
            commandArgs,
            BloomFilterScanDumpResponseBuilder()
        )
    }

    private static func checkItemsNotEmpty(items: Array<String>, commandName: String): Unit {
        if (items.isEmpty()) {
            throw RedisException("The items of ${commandName} must not be empty")
        }
    }
}

/**
 * 解析 BF.INFO 命令的响应
 *
 * 在 RESP2/RESP3 中，BF.INFO 返回交替的键值对，例如：
 * 1) "Capacity"
 * 2) (integer) 100
 * 3) "Size"
 * 4) (integer) 240
 * ...
 */
public class BloomFilterInfoResponseBuilder <: ResponseBuilder<BloomFilterInfo> {
    private static let logger: Logger = LoggerFactory.getLogger("redis-sdk")

    public func build(message: RedisMessage): BloomFilterInfo {
        let keyValues = ResponseBuilderFactory.listOfKeyValueBuilder.build(message)
        let bloomFilterInfo = BloomFilterInfo()
        for (keyValue in keyValues) {
            let titleMessage = keyValue.getKey()
            let contentMessage = keyValue.getValue()
            let title = ResponseBuilderFactory.stringBuilder.build(titleMessage)
            buildContent(title, contentMessage, bloomFilterInfo)
        }

        return bloomFilterInfo
    }

    private func buildContent(title: String, contentMessage: RedisMessage, bloomFilterInfo: BloomFilterInfo): Unit {
        match (title) {
            case "Capacity" =>
                bloomFilterInfo.capacity = ResponseBuilderFactory.integerBuilder.build(contentMessage)
            case "Size" =>
                bloomFilterInfo.size = ResponseBuilderFactory.integerBuilder.build(contentMessage)
            case "Number of filters" =>
                bloomFilterInfo.numberFilters = ResponseBuilderFactory.integerBuilder.build(contentMessage)
            case "Number of items inserted" =>
                bloomFilterInfo.numberItemsInserted = ResponseBuilderFactory.integerBuilder.build(contentMessage)
            case "Expansion rate" =>
                bloomFilterInfo.expansionRate = ResponseBuilderFactory.integerBuilder.build(contentMessage)
            case _ =>
                logger.warn("Unknown field '${title}' in BF.INFO response, ignored")
        }
    }
}

/**
 * 解析 BF.SCANDUMP 命令的响应
 *
 * 返回一个包含两个元素的数组：[iterator, data]
 * 当 iterator 为 0 时，表示迭代完成
 */
public class BloomFilterScanDumpResponseBuilder <: ResponseBuilder<(Int64, ?Array<Byte>)> {
    public func build(message: RedisMessage): (Int64, ?Array<Byte>) {
        if (let Some(message) <- (message as ArraysRedisMessage)) {
            let children = message.getValue()
            if (let Some(children) <- children) {
                if (children.size != 2) {
                    throw RedisException(
                        "Incompatible type, wrong size of ArraysRedisMessage, expect 2 but ${children.size}")
                }

                let iterator = ResponseBuilderFactory.integerBuilder.build(children[0])

                if (iterator == 0) {
                    return (0, None<Array<Byte>>)
                }

                let data = ResponseBuilderFactory.nillableByteArrayBuilder.build(children[1])
                return (iterator, data)
            }

            throw RedisException("Incompatible type, null arrays is not the expect type")
        } else if (let Some(message) <- (message as ErrorRedisMessage)) {
            throw RedisException(message.getValue())
        }

        throw RedisException("Incompatible type, ${message.getType()} is not the expect type")
    }
}

/**
 * 解析 BF.INFO key [SECTION] 命令中指定 SECTION 时的响应
 *
 * - RESP2: 返回一个单元素数组，包含一个整数
 * - RESP3: 返回一个单条目 Map，key 为属性名，value 为整数
 */
public class BloomFilterInfoSingleValueResponseBuilder <: ResponseBuilder<Int64> {
    public func build(message: RedisMessage): Int64 {
        if (let Some(mapMessage) <- (message as MapRedisMessage)) {
            let entries = mapMessage.getValue()
            if (entries.size == 0) {
                throw RedisException("Incompatible type, empty map for BF.INFO section")
            }
            if (let Some(firstEntry) <- entries.get(0)) {
                let valueMessage = firstEntry.getValue()
                return ResponseBuilderFactory.integerBuilder.build(valueMessage)
            }
            throw RedisException("Incompatible type, empty entry for BF.INFO section")
        }

        if (let Some(arraysMessage) <- (message as ArraysRedisMessage)) {
            let children = arraysMessage.getValue()
            if (let Some(children) <- children) {
                if (children.size == 0) {
                    throw RedisException("Incompatible type, empty array for BF.INFO section")
                }
                return ResponseBuilderFactory.integerBuilder.build(children[0])
            }
            throw RedisException("Incompatible type, null arrays for BF.INFO section")
        }

        // 直接是整数
        return ResponseBuilderFactory.integerBuilder.build(message)
    }
}
