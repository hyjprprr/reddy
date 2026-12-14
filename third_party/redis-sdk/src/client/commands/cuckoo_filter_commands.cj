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

public interface CuckooFilterCommands {
    func cfadd(key: String, item: String): Bool

    func cfaddnx(key: String, item: String): Bool

    func cfcount(key: String, item: String): Int64

    func cfdel(key: String, item: String): Bool

    func cfexists(key: String, item: String): Bool

    func cfinfo(key: String): CuckooFilterInfo

    func cfinsert(key: String, items: Array<String>): ArrayList<Int64>

    func cfinsert(key: String, items: Array<String>, params: CuckooFilterInsertParams): ArrayList<Int64>

    func cfinsertnx(key: String, items: Array<String>): ArrayList<Int64>

    func cfinsertnx(key: String, items: Array<String>, params: CuckooFilterInsertParams): ArrayList<Int64>

    func cfloadchunk(key: String, iterator: Int64, data: Array<Byte>): String

    func cfmexists(key: String, items: Array<String>): ArrayList<Bool>

    func cfreserve(key: String, capacity: Int64): String

    func cfreserve(key: String, capacity: Int64, params: CuckooFilterReserveParams): String

    func cfscandump(key: String, iterator: Int64): (Int64, ?Array<Byte>)
}

public interface CuckooFilterCommandsBuilder {
    func cfadd(key: String, item: String): ParameterizedRedisCommand<Bool>

    func cfaddnx(key: String, item: String): ParameterizedRedisCommand<Bool>

    func cfcount(key: String, item: String): ParameterizedRedisCommand<Int64>

    func cfdel(key: String, item: String): ParameterizedRedisCommand<Bool>

    func cfexists(key: String, item: String): ParameterizedRedisCommand<Bool>

    func cfinfo(key: String): ParameterizedRedisCommand<CuckooFilterInfo>

    func cfinsert(key: String, items: Array<String>): ParameterizedRedisCommand<ArrayList<Int64>>

    func cfinsert(
        key: String,
        items: Array<String>,
        params: CuckooFilterInsertParams
    ): ParameterizedRedisCommand<ArrayList<Int64>>

    func cfinsertnx(key: String, items: Array<String>): ParameterizedRedisCommand<ArrayList<Int64>>

    func cfinsertnx(
        key: String,
        items: Array<String>,
        params: CuckooFilterInsertParams
    ): ParameterizedRedisCommand<ArrayList<Int64>>

    func cfloadchunk(key: String, iterator: Int64, data: Array<Byte>): ParameterizedRedisCommand<String>

    func cfmexists(key: String, items: Array<String>): ParameterizedRedisCommand<ArrayList<Bool>>

    func cfreserve(key: String, capacity: Int64): ParameterizedRedisCommand<String>

    func cfreserve(
        key: String,
        capacity: Int64,
        params: CuckooFilterReserveParams
    ): ParameterizedRedisCommand<String>

    func cfscandump(key: String, iterator: Int64): ParameterizedRedisCommand<(Int64, ?Array<Byte>)>
}

/**
 * 可选参数，用于 CF.RESERVE 命令
 */
public class CuckooFilterReserveParams <: CompositeArg {
    private var bucketsizeVal: ?Int64 = None
    private var maxiterationsVal: ?Int64 = None
    private var expansionVal: ?Int64 = None

    public func bucketsize(bucketsize: Int64): CuckooFilterReserveParams {
        this.bucketsizeVal = bucketsize
        return this
    }

    public func maxiterations(maxiterations: Int64): CuckooFilterReserveParams {
        this.maxiterationsVal = maxiterations
        return this
    }

    public func expansion(expansion: Int64): CuckooFilterReserveParams {
        this.expansionVal = expansion
        return this
    }

    public func buildArgs(commandArgs: CommandArgs): Unit {
        if (let Some(bucketsize) <- bucketsizeVal) {
            commandArgs.add(CommandKeyword.BUCKETSIZE).add(bucketsize)
        }

        if (let Some(maxiterations) <- maxiterationsVal) {
            commandArgs.add(CommandKeyword.MAXITERATIONS).add(maxiterations)
        }

        if (let Some(expansion) <- expansionVal) {
            commandArgs.add(CommandKeyword.EXPANSION).add(expansion)
        }
    }
}

/**
 * 可选参数，用于 CF.INSERT / CF.INSERTNX 命令
 */
public class CuckooFilterInsertParams <: CompositeArg {
    private var capacityVal: ?Int64 = None
    private var nocreateVal: ?Bool = None

    public func capacity(capacity: Int64): CuckooFilterInsertParams {
        this.capacityVal = capacity
        return this
    }

    public func nocreate(): CuckooFilterInsertParams {
        this.nocreateVal = true
        return this
    }

    public func buildArgs(commandArgs: CommandArgs): Unit {
        if (let Some(capacity) <- capacityVal) {
            commandArgs.add(CommandKeyword.CAPACITY).add(capacity)
        }

        if (let Some(_) <- nocreateVal) {
            commandArgs.add(CommandKeyword.NOCREATE)
        }
    }
}

/**
 * 表示 CF.INFO 命令的响应
 */
public class CuckooFilterInfo <: ToString & Equatable<CuckooFilterInfo> {
    public var size: Int64 = 0
    public var numberBuckets: Int64 = 0
    public var numberFilters: Int64 = 0
    public var numberItemsInserted: Int64 = 0
    public var numberItemsDeleted: Int64 = 0
    public var bucketSize: Int64 = 0
    public var expansionRate: Int64 = 0
    public var maxIterations: Int64 = 0

    public init() {
    }

    public init(
        size: Int64,
        numberBuckets: Int64,
        numberFilters: Int64,
        numberItemsInserted: Int64,
        numberItemsDeleted: Int64,
        bucketSize: Int64,
        expansionRate: Int64,
        maxIterations: Int64
    ) {
        this.size = size
        this.numberBuckets = numberBuckets
        this.numberFilters = numberFilters
        this.numberItemsInserted = numberItemsInserted
        this.numberItemsDeleted = numberItemsDeleted
        this.bucketSize = bucketSize
        this.expansionRate = expansionRate
        this.maxIterations = maxIterations
    }

    public func getSize(): Int64 {
        return size
    }

    public func getNumberBuckets(): Int64 {
        return numberBuckets
    }

    public func getNumberFilters(): Int64 {
        return numberFilters
    }

    public func getNumberItemsInserted(): Int64 {
        return numberItemsInserted
    }

    public func getNumberItemsDeleted(): Int64 {
        return numberItemsDeleted
    }

    public func getBucketSize(): Int64 {
        return bucketSize
    }

    public func getExpansionRate(): Int64 {
        return expansionRate
    }

    public func getMaxIterations(): Int64 {
        return maxIterations
    }

    public operator override func ==(other: CuckooFilterInfo): Bool {
        if (size != other.size) {
            return false
        }
        if (numberBuckets != other.numberBuckets) {
            return false
        }
        if (numberFilters != other.numberFilters) {
            return false
        }
        if (numberItemsInserted != other.numberItemsInserted) {
            return false
        }
        if (numberItemsDeleted != other.numberItemsDeleted) {
            return false
        }
        if (bucketSize != other.bucketSize) {
            return false
        }
        if (expansionRate != other.expansionRate) {
            return false
        }
        if (maxIterations != other.maxIterations) {
            return false
        }
        return true
    }

    public operator override func !=(other: CuckooFilterInfo): Bool {
        return !(this == other)
    }

    public func toString(): String {
        return "CuckooFilterInfo{size=${size}, numberBuckets=${numberBuckets}, numberFilters=${numberFilters}, numberItemsInserted=${numberItemsInserted}, numberItemsDeleted=${numberItemsDeleted}, bucketSize=${bucketSize}, expansionRate=${expansionRate}, maxIterations=${maxIterations}}"
    }
}
