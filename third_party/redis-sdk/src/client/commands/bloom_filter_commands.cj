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

package redis_sdk.client.commands

public interface BloomFilterCommands {
    func bfadd(key: String, item: String): Bool

    func bfcard(key: String): Int64

    func bfexists(key: String, item: String): Bool

    func bfinfo(key: String): BloomFilterInfo

    func bfinfo(key: String, section: BloomFilterInfoSection): Int64

    func bfinsert(key: String, items: Array<String>): ArrayList<Bool>

    func bfinsert(key: String, items: Array<String>, params: BloomFilterInsertParams): ArrayList<Bool>

    func bfloadchunk(key: String, iterator: Int64, data: Array<Byte>): String

    func bfmadd(key: String, items: Array<String>): ArrayList<Bool>

    func bfmexists(key: String, items: Array<String>): ArrayList<Bool>

    func bfreserve(key: String, errorRate: Float64, capacity: Int64): String

    func bfreserve(key: String, errorRate: Float64, capacity: Int64, params: BloomFilterReserveParams): String

    func bfscandump(key: String, iterator: Int64): (Int64, ?Array<Byte>)
}

public interface BloomFilterCommandsBuilder {
    func bfadd(key: String, item: String): ParameterizedRedisCommand<Bool>

    func bfcard(key: String): ParameterizedRedisCommand<Int64>

    func bfexists(key: String, item: String): ParameterizedRedisCommand<Bool>

    func bfinfo(key: String): ParameterizedRedisCommand<BloomFilterInfo>

    func bfinfo(key: String, section: BloomFilterInfoSection): ParameterizedRedisCommand<Int64>

    func bfinsert(key: String, items: Array<String>): ParameterizedRedisCommand<ArrayList<Bool>>

    func bfinsert(
        key: String,
        items: Array<String>,
        params: BloomFilterInsertParams
    ): ParameterizedRedisCommand<ArrayList<Bool>>

    func bfloadchunk(key: String, iterator: Int64, data: Array<Byte>): ParameterizedRedisCommand<String>

    func bfmadd(key: String, items: Array<String>): ParameterizedRedisCommand<ArrayList<Bool>>

    func bfmexists(key: String, items: Array<String>): ParameterizedRedisCommand<ArrayList<Bool>>

    func bfreserve(key: String, errorRate: Float64, capacity: Int64): ParameterizedRedisCommand<String>

    func bfreserve(
        key: String,
        errorRate: Float64,
        capacity: Int64,
        params: BloomFilterReserveParams
    ): ParameterizedRedisCommand<String>

    func bfscandump(key: String, iterator: Int64): ParameterizedRedisCommand<(Int64, ?Array<Byte>)>
}

/**
 * 可选参数，用于 BF.RESERVE 命令
 */
public class BloomFilterReserveParams <: CompositeArg {
    private var expansionVal: ?Int64 = None
    private var nonscalingVal: ?Bool = None

    public func expansion(expansion: Int64): BloomFilterReserveParams {
        this.expansionVal = expansion
        return this
    }

    public func nonscaling(): BloomFilterReserveParams {
        this.nonscalingVal = true
        return this
    }

    public func buildArgs(commandArgs: CommandArgs): Unit {
        if (let Some(expansion) <- expansionVal) {
            commandArgs.add(CommandKeyword.EXPANSION).add(expansion)
        }

        if (let Some(_) <- nonscalingVal) {
            commandArgs.add(CommandKeyword.NONSCALING)
        }
    }
}

/**
 * 可选参数，用于 BF.INSERT 命令
 */
public class BloomFilterInsertParams <: CompositeArg {
    private var capacityVal: ?Int64 = None
    private var errorVal: ?Float64 = None
    private var expansionVal: ?Int64 = None
    private var nocreateVal: ?Bool = None
    private var nonscalingVal: ?Bool = None

    public func capacity(capacity: Int64): BloomFilterInsertParams {
        this.capacityVal = capacity
        return this
    }

    public func error(error: Float64): BloomFilterInsertParams {
        this.errorVal = error
        return this
    }

    public func expansion(expansion: Int64): BloomFilterInsertParams {
        this.expansionVal = expansion
        return this
    }

    public func nocreate(): BloomFilterInsertParams {
        this.nocreateVal = true
        return this
    }

    public func nonscaling(): BloomFilterInsertParams {
        this.nonscalingVal = true
        return this
    }

    public func buildArgs(commandArgs: CommandArgs): Unit {
        if (let Some(capacity) <- capacityVal) {
            commandArgs.add(CommandKeyword.CAPACITY).add(capacity)
        }

        if (let Some(error) <- errorVal) {
            commandArgs.add(CommandKeyword.ERROR).add(error)
        }

        if (let Some(expansion) <- expansionVal) {
            commandArgs.add(CommandKeyword.EXPANSION).add(expansion)
        }

        if (let Some(_) <- nocreateVal) {
            commandArgs.add(CommandKeyword.NOCREATE)
        }

        if (let Some(_) <- nonscalingVal) {
            commandArgs.add(CommandKeyword.NONSCALING)
        }
    }
}

/**
 * BF.INFO 命令的 section 选项
 */
public enum BloomFilterInfoSection <: ProtocolKeyword {
    | CAPACITY
    | SIZE
    | FILTERS
    | ITEMS
    | EXPANSION

    public func getBytes(): Array<Byte> {
        return name().toArray()
    }

    public func name(): String {
        match (this) {
            case CAPACITY => "CAPACITY"
            case SIZE => "SIZE"
            case FILTERS => "FILTERS"
            case ITEMS => "ITEMS"
            case EXPANSION => "EXPANSION"
        }
    }
}

/**
 * 表示 BF.INFO 命令的响应
 */
public class BloomFilterInfo <: ToString & Equatable<BloomFilterInfo> {
    public var capacity: Int64 = 0
    public var size: Int64 = 0
    public var numberFilters: Int64 = 0
    public var numberItemsInserted: Int64 = 0
    public var expansionRate: Int64 = 0

    public init() {
    }

    public init(
        capacity: Int64,
        size: Int64,
        numberFilters: Int64,
        numberItemsInserted: Int64,
        expansionRate: Int64
    ) {
        this.capacity = capacity
        this.size = size
        this.numberFilters = numberFilters
        this.numberItemsInserted = numberItemsInserted
        this.expansionRate = expansionRate
    }

    public func getCapacity(): Int64 {
        return capacity
    }

    public func getSize(): Int64 {
        return size
    }

    public func getNumberFilters(): Int64 {
        return numberFilters
    }

    public func getNumberItemsInserted(): Int64 {
        return numberItemsInserted
    }

    public func getExpansionRate(): Int64 {
        return expansionRate
    }

    public operator override func ==(other: BloomFilterInfo): Bool {
        if (capacity != other.capacity) {
            return false
        }
        if (size != other.size) {
            return false
        }
        if (numberFilters != other.numberFilters) {
            return false
        }
        if (numberItemsInserted != other.numberItemsInserted) {
            return false
        }
        if (expansionRate != other.expansionRate) {
            return false
        }
        return true
    }

    public operator override func !=(other: BloomFilterInfo): Bool {
        return !(this == other)
    }

    public func toString(): String {
        return "BloomFilterInfo{capacity=${capacity}, size=${size}, numberFilters=${numberFilters}, numberItemsInserted=${numberItemsInserted}, expansionRate=${expansionRate}}"
    }
}
