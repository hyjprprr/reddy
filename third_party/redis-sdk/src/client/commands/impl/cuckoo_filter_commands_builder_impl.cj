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

public class CuckooFilterCommandsBuilderImpl <: CuckooFilterCommandsBuilder {
    public func cfadd(key: String, item: String): ParameterizedRedisCommand<Bool> {
        let commandArgs = CommandArgs().key(key).add(item)
        return ParameterizedRedisCommand<Bool>(
            CommandType.CFADD,
            commandArgs,
            ResponseBuilderFactory.boolBuilder
        )
    }

    public func cfaddnx(key: String, item: String): ParameterizedRedisCommand<Bool> {
        let commandArgs = CommandArgs().key(key).add(item)
        return ParameterizedRedisCommand<Bool>(
            CommandType.CFADDNX,
            commandArgs,
            ResponseBuilderFactory.boolBuilder
        )
    }

    public func cfcount(key: String, item: String): ParameterizedRedisCommand<Int64> {
        let commandArgs = CommandArgs().key(key).add(item)
        return ParameterizedRedisCommand<Int64>(
            CommandType.CFCOUNT,
            commandArgs,
            ResponseBuilderFactory.integerBuilder
        )
    }

    public func cfdel(key: String, item: String): ParameterizedRedisCommand<Bool> {
        let commandArgs = CommandArgs().key(key).add(item)
        return ParameterizedRedisCommand<Bool>(
            CommandType.CFDEL,
            commandArgs,
            ResponseBuilderFactory.boolBuilder
        )
    }

    public func cfexists(key: String, item: String): ParameterizedRedisCommand<Bool> {
        let commandArgs = CommandArgs().key(key).add(item)
        return ParameterizedRedisCommand<Bool>(
            CommandType.CFEXISTS,
            commandArgs,
            ResponseBuilderFactory.boolBuilder
        )
    }

    public func cfinfo(key: String): ParameterizedRedisCommand<CuckooFilterInfo> {
        let commandArgs = CommandArgs().key(key)
        return ParameterizedRedisCommand<CuckooFilterInfo>(
            CommandType.CFINFO,
            commandArgs,
            CuckooFilterInfoResponseBuilder()
        )
    }

    public func cfinsert(key: String, items: Array<String>): ParameterizedRedisCommand<ArrayList<Int64>> {
        checkItemsNotEmpty(items, "CF.INSERT")
        let commandArgs = CommandArgs().key(key)
        commandArgs.add(CommandKeyword.ITEMS)
        for (item in items) {
            commandArgs.add(item)
        }
        return ParameterizedRedisCommand<ArrayList<Int64>>(
            CommandType.CFINSERT,
            commandArgs,
            CuckooFilterInsertResponseBuilder()
        )
    }

    public func cfinsert(
        key: String,
        items: Array<String>,
        params: CuckooFilterInsertParams
    ): ParameterizedRedisCommand<ArrayList<Int64>> {
        checkItemsNotEmpty(items, "CF.INSERT")
        let commandArgs = CommandArgs().key(key)
        params.buildArgs(commandArgs)
        commandArgs.add(CommandKeyword.ITEMS)
        for (item in items) {
            commandArgs.add(item)
        }
        return ParameterizedRedisCommand<ArrayList<Int64>>(
            CommandType.CFINSERT,
            commandArgs,
            CuckooFilterInsertResponseBuilder()
        )
    }

    public func cfinsertnx(key: String, items: Array<String>): ParameterizedRedisCommand<ArrayList<Int64>> {
        checkItemsNotEmpty(items, "CF.INSERTNX")
        let commandArgs = CommandArgs().key(key)
        commandArgs.add(CommandKeyword.ITEMS)
        for (item in items) {
            commandArgs.add(item)
        }
        return ParameterizedRedisCommand<ArrayList<Int64>>(
            CommandType.CFINSERTNX,
            commandArgs,
            CuckooFilterInsertResponseBuilder()
        )
    }

    public func cfinsertnx(
        key: String,
        items: Array<String>,
        params: CuckooFilterInsertParams
    ): ParameterizedRedisCommand<ArrayList<Int64>> {
        checkItemsNotEmpty(items, "CF.INSERTNX")
        let commandArgs = CommandArgs().key(key)
        params.buildArgs(commandArgs)
        commandArgs.add(CommandKeyword.ITEMS)
        for (item in items) {
            commandArgs.add(item)
        }
        return ParameterizedRedisCommand<ArrayList<Int64>>(
            CommandType.CFINSERTNX,
            commandArgs,
            CuckooFilterInsertResponseBuilder()
        )
    }

    public func cfloadchunk(key: String, iterator: Int64, data: Array<Byte>): ParameterizedRedisCommand<String> {
        let commandArgs = CommandArgs().key(key).add(iterator).add(data)
        return ParameterizedRedisCommand<String>(
            CommandType.CFLOADCHUNK,
            commandArgs,
            ResponseBuilderFactory.stringBuilder
        )
    }

    public func cfmexists(key: String, items: Array<String>): ParameterizedRedisCommand<ArrayList<Bool>> {
        checkItemsNotEmpty(items, "CF.MEXISTS")
        let commandArgs = CommandArgs().key(key)
        for (item in items) {
            commandArgs.add(item)
        }
        return ParameterizedRedisCommand<ArrayList<Bool>>(
            CommandType.CFMEXISTS,
            commandArgs,
            ResponseBuilderFactory.listOfBoolBuilder
        )
    }

    public func cfreserve(key: String, capacity: Int64): ParameterizedRedisCommand<String> {
        let commandArgs = CommandArgs().key(key).add(capacity)
        return ParameterizedRedisCommand<String>(
            CommandType.CFRESERVE,
            commandArgs,
            ResponseBuilderFactory.stringBuilder
        )
    }

    public func cfreserve(
        key: String,
        capacity: Int64,
        params: CuckooFilterReserveParams
    ): ParameterizedRedisCommand<String> {
        let commandArgs = CommandArgs().key(key).add(capacity)
        params.buildArgs(commandArgs)
        return ParameterizedRedisCommand<String>(
            CommandType.CFRESERVE,
            commandArgs,
            ResponseBuilderFactory.stringBuilder
        )
    }

    public func cfscandump(key: String, iterator: Int64): ParameterizedRedisCommand<(Int64, ?Array<Byte>)> {
        let commandArgs = CommandArgs().key(key).add(iterator)
        return ParameterizedRedisCommand<(Int64, ?Array<Byte>)>(
            CommandType.CFSCANDUMP,
            commandArgs,
            CuckooFilterScanDumpResponseBuilder()
        )
    }

    private static func checkItemsNotEmpty(items: Array<String>, commandName: String): Unit {
        if (items.isEmpty()) {
            throw RedisException("The items of ${commandName} must not be empty")
        }
    }
}

/**
 * 解析 CF.INFO 命令的响应
 *
 * 在 RESP2/RESP3 中，CF.INFO 返回交替的键值对，例如：
 * 1) "Size"
 * 2) (integer) 1080
 * 3) "Number of buckets"
 * 4) (integer) 512
 * ...
 */
public class CuckooFilterInfoResponseBuilder <: ResponseBuilder<CuckooFilterInfo> {
    private static let logger: Logger = LoggerFactory.getLogger("redis-sdk")

    public func build(message: RedisMessage): CuckooFilterInfo {
        let keyValues = ResponseBuilderFactory.listOfKeyValueBuilder.build(message)
        let cuckooFilterInfo = CuckooFilterInfo()
        for (keyValue in keyValues) {
            let titleMessage = keyValue.getKey()
            let contentMessage = keyValue.getValue()
            let title = ResponseBuilderFactory.stringBuilder.build(titleMessage)
            buildContent(title, contentMessage, cuckooFilterInfo)
        }

        return cuckooFilterInfo
    }

    private func buildContent(title: String, contentMessage: RedisMessage, cuckooFilterInfo: CuckooFilterInfo): Unit {
        match (title) {
            case "Size" =>
                cuckooFilterInfo.size = ResponseBuilderFactory.integerBuilder.build(contentMessage)
            case "Number of buckets" =>
                cuckooFilterInfo.numberBuckets = ResponseBuilderFactory.integerBuilder.build(contentMessage)
            case "Number of filters" =>
                cuckooFilterInfo.numberFilters = ResponseBuilderFactory.integerBuilder.build(contentMessage)
            case "Number of items inserted" =>
                cuckooFilterInfo.numberItemsInserted = ResponseBuilderFactory.integerBuilder.build(contentMessage)
            case "Number of items deleted" =>
                cuckooFilterInfo.numberItemsDeleted = ResponseBuilderFactory.integerBuilder.build(contentMessage)
            case "Bucket size" =>
                cuckooFilterInfo.bucketSize = ResponseBuilderFactory.integerBuilder.build(contentMessage)
            case "Expansion rate" =>
                cuckooFilterInfo.expansionRate = ResponseBuilderFactory.integerBuilder.build(contentMessage)
            case "Max iterations" =>
                cuckooFilterInfo.maxIterations = ResponseBuilderFactory.integerBuilder.build(contentMessage)
            case _ =>
                logger.warn("Unknown field '${title}' in CF.INFO response, ignored")
        }
    }
}

/**
 * 解析 CF.INSERT / CF.INSERTNX 命令的响应
 *
 * 返回整数数组，每个元素的含义：
 * - 1: 元素添加成功
 * - 0: 元素已存在（仅 INSERTNX）
 * - -1: 过滤器已满，无法添加
 *
 * RESP2 中元素均为整数；RESP3 中添加成功的元素为布尔值 true。
 */
public class CuckooFilterInsertResponseBuilder <: ResponseBuilder<ArrayList<Int64>> {
    public func build(message: RedisMessage): ArrayList<Int64> {
        let result = ArrayList<Int64>()
        if (let Some(message) <- (message as ArraysRedisMessage)) {
            if (message.isNull() || message.getSize() == 0) {
                return result
            }

            let children = message.getValue()
            if (let Some(children) <- children) {
                for (child in children) {
                    result.add(toInteger(child))
                }
            }
            return result
        } else if (let Some(message) <- (message as ErrorRedisMessage)) {
            throw RedisException(message.getValue())
        }

        throw RedisException("Unsupported message type: ${message.getType()}")
    }

    private static func toInteger(redisMessage: RedisMessage): Int64 {
        if (let Some(integerMessage) <- (redisMessage as IntegerRedisMessage)) {
            return integerMessage.getValue()
        } else if (let Some(boolMessage) <- (redisMessage as BooleanRedisMessage)) {
            if (boolMessage.getValue()) {
                return 1
            }
            return 0
        } else if (let Some(errorMesage) <- (redisMessage as ErrorRedisMessage)) {
            throw RedisException(errorMesage.getValue())
        }

        throw RedisException("Incompatible type, ${redisMessage.getType()} is not the expect type")
    }
}

/**
 * 解析 CF.SCANDUMP 命令的响应
 *
 * 返回一个包含两个元素的数组：[iterator, data]
 * 当 iterator 为 0 时，表示迭代完成
 */
public class CuckooFilterScanDumpResponseBuilder <: ResponseBuilder<(Int64, ?Array<Byte>)> {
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
