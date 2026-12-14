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

public class StreamPendingEntry <: ToString {
    private let id: StreamEntryID
    private let consumerName: String
    private let idleTime: Int64
    private let deliveredTimes: Int64

    public init(id: StreamEntryID, consumerName: String, idleTime: Int64, deliveredTimes: Int64) {
        this.id = id
        this.consumerName = consumerName
        this.idleTime = idleTime
        this.deliveredTimes = deliveredTimes
    }

    public func getId(): StreamEntryID {
        return id
    }

    public func getConsumerName(): String {
        return consumerName
    }

    public func getIdleTime(): Int64 {
        return idleTime
    }

    public func getDeliveredTimes(): Int64 {
        return deliveredTimes
    }

    public func toString(): String {
        let builder = StringBuilder()
        builder.append("{")
        builder.append("id")
        builder.append(": ")
        builder.append(id)
        builder.append("\t")

        builder.append("consumerName")
        builder.append(": ")
        builder.append(consumerName)
        builder.append("\t")

        builder.append("idleTime")
        builder.append(": ")
        builder.append(idleTime)
        builder.append("\t")

        builder.append("deliveredTimes")
        builder.append(": ")
        builder.append(deliveredTimes)
        builder.append("\t")

        builder.append("}")
        return builder.toString()
    }
}

public class StreamPendingSummary <: ToString {
    private let total: Int64
    private let minId: StreamEntryID
    private let maxId: StreamEntryID
    private let consumerMessageCount: Map<String, Int64>

    public init(total: Int64, minId: StreamEntryID, maxId: StreamEntryID, consumerMessageCount: Map<String, Int64>) {
        this.total = total
        this.minId = minId
        this.maxId = maxId
        this.consumerMessageCount = consumerMessageCount
    }

    public func getTotal(): Int64 {
        return total
    }

    public func getMinId(): StreamEntryID {
        return minId
    }

    public func getMaxId(): StreamEntryID {
        return maxId
    }

    public func getConsumerMessageCount(): Map<String, Int64> {
        return consumerMessageCount
    }

    public func toString(): String {
        let builder = StringBuilder()
        builder.append("{")
        builder.append("total")
        builder.append(": ")
        builder.append(total)
        builder.append("\t")

        builder.append("minId")
        builder.append(": ")
        builder.append(minId)
        builder.append("\t")

        builder.append("maxId")
        builder.append(": ")
        builder.append(maxId)
        builder.append("\t")

        builder.append("consumerMessageCount")
        builder.append(": ")
        let iterator = consumerMessageCount.iterator()
        builder.append("{")
        while (let Some((consumer, count)) <- iterator.next()) {
            builder.append(consumer)
            builder.append(": ")
            builder.append(count)
            builder.append("\t")
        }
        builder.append("}")
        builder.append("\t")

        builder.append("}")
        return builder.toString()
    }
}

public class StreamFullInfo <: ToString {
    public static let LENGTH = "length"
    public static let RADIX_TREE_KEYS = "radix-tree-keys"
    public static let RADIX_TREE_NODES = "radix-tree-nodes"
    public static let GROUPS = "groups"
    public static let LAST_GENERATED_ID = "last-generated-id"
    public static let ENTRIES = "entries"

    private let length: Int64
    private let radixTreeKeys: Int64
    private let radixTreeNodes: Int64
    private let groups: ArrayList<StreamGroupFullInfo>
    private let lastGeneratedId: StreamEntryID
    private let entries: ArrayList<StreamEntry>
    private let streamFullInfo: HashMap<String, Any>

    public StreamFullInfo(map: HashMap<String, Any>) {
        streamFullInfo = map

        this.length = ResponseBuilderHelper.getValueFromMap<Int64>(map, LENGTH)

        this.radixTreeKeys = ResponseBuilderHelper.getValueFromMap<Int64>(map, RADIX_TREE_KEYS)

        this.radixTreeNodes = ResponseBuilderHelper.getValueFromMap<Int64>(map, RADIX_TREE_NODES)

        this.groups = ResponseBuilderHelper.getValueFromMap<ArrayList<StreamGroupFullInfo>>(map, GROUPS)

        this.lastGeneratedId = ResponseBuilderHelper.getValueFromMap<StreamEntryID>(map, LAST_GENERATED_ID)

        this.entries = ResponseBuilderHelper.getValueFromMap<ArrayList<StreamEntry>>(map, ENTRIES)
    }

    public func getLength(): Int64 {
        return length
    }

    public func getRadixTreeKeys(): Int64 {
        return radixTreeKeys
    }

    public func getRadixTreeNodes(): Int64 {
        return radixTreeNodes
    }

    public func getGroups(): ArrayList<StreamGroupFullInfo> {
        return groups
    }

    public func getLastGeneratedId(): StreamEntryID {
        return lastGeneratedId
    }

    public func getEntries(): ArrayList<StreamEntry> {
        return entries
    }

    public func getStreamFullInfo(): Map<String, Any> {
        return streamFullInfo
    }

    public func toString(): String {
        let builder = StringBuilder()
        builder.append("{")
        builder.append(LENGTH)
        builder.append(": ")
        builder.append(length)
        builder.append("\t")

        builder.append(RADIX_TREE_KEYS)
        builder.append(": ")
        builder.append(radixTreeKeys)
        builder.append("\t")

        builder.append(RADIX_TREE_NODES)
        builder.append(": ")
        builder.append(radixTreeNodes)
        builder.append("\t")

        builder.append(GROUPS)
        builder.append(": ")
        builder.append(groups)
        builder.append("\t")

        builder.append(LAST_GENERATED_ID)
        builder.append(": ")
        builder.append(lastGeneratedId)
        builder.append("\t")

        builder.append(ENTRIES)
        builder.append(": ")
        builder.append(entries)
        builder.append("\t")
        builder.append("}")
        return builder.toString()
    }
}

public class StreamGroupFullInfo <: ToString {
    public static let NAME = "name"
    public static let CONSUMERS = "consumers"
    public static let PENDING = "pending"
    public static let LAST_DELIVERED = "last-delivered-id"
    public static let PEL_COUNT = "pel-count"

    private let name: String
    private let consumers: ArrayList<StreamConsumerFullInfo>
    private let pending: ArrayList<ArrayList<Any>>
    private let pelCount: Int64
    private let lastDeliveredId: StreamEntryID
    private let groupFullInfo: HashMap<String, Any>

    public StreamGroupFullInfo(map: HashMap<String, Any>) {
        groupFullInfo = map

        this.name = ResponseBuilderHelper.getValueFromMap<String>(map, NAME)
        this.consumers = ResponseBuilderHelper.getValueFromMap<ArrayList<StreamConsumerFullInfo>>(map, CONSUMERS)
        this.pelCount = ResponseBuilderHelper.getValueFromMap<Int64>(map, PEL_COUNT)
        this.lastDeliveredId = ResponseBuilderHelper.getValueFromMap<StreamEntryID>(map, LAST_DELIVERED)
        this.pending = ResponseBuilderHelper.getValueFromMap<ArrayList<ArrayList<Any>>>(map, PENDING)
    }

    public func getPending(): ArrayList<ArrayList<Any>> {
        return pending
    }

    public func getName(): String {
        return name
    }

    public func getConsumers(): ArrayList<StreamConsumerFullInfo> {
        return consumers
    }

    public func getPelCount(): Int64 {
        return pelCount
    }

    public func getLastDeliveredId(): StreamEntryID {
        return lastDeliveredId
    }

    public func getGroupFullInfo(): Map<String, Any> {
        return groupFullInfo
    }

    public func toString(): String {
        let builder = StringBuilder()
        builder.append("{")
        builder.append(NAME)
        builder.append(": ")
        builder.append(name)
        builder.append("\t")

        builder.append(CONSUMERS)
        builder.append(": ")
        builder.append(consumers)
        builder.append("\t")

        builder.append(LAST_DELIVERED)
        builder.append(": ")
        builder.append(lastDeliveredId)
        builder.append("\t")

        builder.append(PEL_COUNT)
        builder.append(": ")
        builder.append(pelCount)
        builder.append("\t")

        builder.append(PENDING)
        builder.append(": ")
        builder.append("[")
        for (list in pending) {
            builder.append("[")
            for (v in list) {
                if (let Some(v) <- (v as ToString)) {
                    builder.append(v)
                    builder.append("\t")
                }
            }
            builder.append("]")
        }
        builder.append("]")
        builder.append("\t")
        builder.append("}")
        return builder.toString()
    }
}

public class StreamConsumerFullInfo <: ToString {
    public static let NAME = "name"
    public static let SEEN_TIME = "seen-time"
    public static let ACTIVE_TIME = "active-time"
    public static let PEL_COUNT = "pel-count"
    public static let PENDING = "pending"

    private let name: String
    private let seenTime: Int64
    private let activeTime: ?Int64 // since Redis 7.2
    private let pelCount: Int64
    private let pending: ArrayList<ArrayList<Any>>
    private let consumerInfo: HashMap<String, Any>

    public StreamConsumerFullInfo(map: HashMap<String, Any>) {
        consumerInfo = map

        this.name = ResponseBuilderHelper.getValueFromMap<String>(map, NAME)

        this.seenTime = ResponseBuilderHelper.getValueFromMap<Int64>(map, SEEN_TIME)

        this.activeTime = ResponseBuilderHelper.getNillableValueFromMap<Int64>(map, ACTIVE_TIME)

        this.pelCount = ResponseBuilderHelper.getValueFromMap<Int64>(map, PEL_COUNT)

        this.pending = ResponseBuilderHelper.getValueFromMap<ArrayList<ArrayList<Any>>>(map, PENDING)
    }

    public func getPending(): ArrayList<ArrayList<Any>> {
        return pending
    }

    public func getName(): String {
        return name
    }

    public func getActiveTime(): ?Int64 {
        return activeTime
    }

    public func getSeenTime(): Int64 {
        return seenTime
    }

    public func getPelCount(): Int64 {
        return pelCount
    }

    public func getConsumerInfo(): Map<String, Any> {
        return consumerInfo
    }

    public func toString(): String {
        let builder = StringBuilder()
        builder.append("{")
        builder.append(NAME)
        builder.append(": ")
        builder.append(name)
        builder.append("\t")

        builder.append(SEEN_TIME)
        builder.append(": ")
        builder.append(seenTime)
        builder.append("\t")

        builder.append(ACTIVE_TIME)
        builder.append(": ")
        builder.append(activeTime)
        builder.append("\t")

        builder.append(PEL_COUNT)
        builder.append(": ")
        builder.append(pelCount)
        builder.append("\t")

        builder.append(PENDING)
        builder.append(": ")
        builder.append("[")
        for (list in pending) {
            builder.append("[")
            for (v in list) {
                if (let Some(v) <- (v as ToString)) {
                    builder.append(v)
                    builder.append("\t")
                }
            }
            builder.append("]")
        }
        builder.append("]")
        builder.append("\t")
        builder.append("}")
        return builder.toString()
    }
}

public class StreamEntry <: ToString {
    public StreamEntry(let id: StreamEntryID, let fields: Map<String, String>) {}

    public func getId(): StreamEntryID {
        return id
    }

    public func getFields(): Map<String, String> {
        return fields
    }

    public func toString(): String {
        var mapString = "{"
        let iterator = fields.iterator()
        while (let Some((key, value)) <- iterator.next()) {
            mapString += "${key}:${value},"
        }
        mapString += "}"
        return "${id} ${mapString}"
    }
}

public open class StreamEntryID <: ToString & Equatable<StreamEntryID> & Comparable<StreamEntryID> {
    private let time: Int64
    private let sequence: Int64

    public init(time: Int64, sequence: Int64) {
        this.time = time
        this.sequence = sequence
    }

    public init() {
        this(0, 0)
    }

    public init(id: String) {
        let split = id.split("-")
        time = Int64.parse(split[0])
        sequence = Int64.parse(split[1])
    }

    public func getTime(): Int64 {
        return time
    }

    public func getSequence(): Int64 {
        return sequence
    }

    public open func toString(): String {
        return "${time}-${sequence}"
    }

    public operator func ==(that: StreamEntryID): Bool {
        return this.compare(that) == Ordering.EQ
    }

    public operator func !=(that: StreamEntryID): Bool {
        return this.compare(that) != Ordering.EQ
    }

    public operator func >(that: StreamEntryID): Bool {
        return this.compare(that) == Ordering.GT
    }

    public operator func >=(that: StreamEntryID): Bool {
        return this.compare(that) != Ordering.LT
    }

    public operator func <(that: StreamEntryID): Bool {
        return this.compare(that) == Ordering.LT
    }

    public operator func <=(that: StreamEntryID): Bool {
        return this.compare(that) != Ordering.GT
    }

    public func compare(that: StreamEntryID): Ordering {
        let thisCompare = this.time.compare(that.time)
        return match (thisCompare) {
            case Ordering.EQ => this.sequence.compare(that.sequence)
            case _ => thisCompare
        }
    }

    public static let NEW_ENTRY = NewStreamEntryID()

    public static let LAST_ENTRY = LastStreamEntryID()

    public static let UNRECEIVED_ENTRY = UnreceivedStreamEntryID()

    public static let MINIMUM_ID = MinStreamEntryID()

    public static let MAXIMUM_ID = MaxStreamEntryID()
}

public class NewStreamEntryID <: StreamEntryID {
    public func toString(): String {
        return "*"
    }
}

public class LastStreamEntryID <: StreamEntryID {
    public func toString(): String {
        return "$"
    }
}

public class UnreceivedStreamEntryID <: StreamEntryID {
    public func toString(): String {
        return ">"
    }
}

public class MinStreamEntryID <: StreamEntryID {
    public func toString(): String {
        return "-"
    }
}

public class MaxStreamEntryID <: StreamEntryID {
    public func toString(): String {
        return "+"
    }
}

public class StreamInfo <: ToString {
    public static let LENGTH = "length"
    public static let RADIX_TREE_KEYS = "radix-tree-keys"
    public static let RADIX_TREE_NODES = "radix-tree-nodes"
    public static let GROUPS = "groups"
    public static let LAST_GENERATED_ID = "last-generated-id"
    public static let FIRST_ENTRY = "first-entry"
    public static let LAST_ENTRY = "last-entry"

    private let length: Int64
    private let radixTreeKeys: Int64
    private let radixTreeNodes: Int64
    private let groups: Int64
    private let lastGeneratedId: StreamEntryID
    private let firstEntry: StreamEntry
    private let lastEntry: StreamEntry
    private let streamInfo: HashMap<String, Any>

    public StreamInfo(map: HashMap<String, Any>) {
        streamInfo = map

        length = ResponseBuilderHelper.getValueFromMap<Int64>(map, LENGTH)

        radixTreeKeys = ResponseBuilderHelper.getValueFromMap<Int64>(map, RADIX_TREE_KEYS)

        radixTreeNodes = ResponseBuilderHelper.getValueFromMap<Int64>(map, RADIX_TREE_NODES)

        groups = ResponseBuilderHelper.getValueFromMap<Int64>(map, GROUPS)

        lastGeneratedId = ResponseBuilderHelper.getValueFromMap<StreamEntryID>(map, LAST_GENERATED_ID)

        firstEntry = ResponseBuilderHelper.getValueFromMap<StreamEntry>(map, FIRST_ENTRY)

        lastEntry = ResponseBuilderHelper.getValueFromMap<StreamEntry>(map, LAST_ENTRY)
    }

    public func getLength(): Int64 {
        return length
    }

    public func getRadixTreeKeys(): Int64 {
        return radixTreeKeys
    }

    public func getRadixTreeNodes(): Int64 {
        return radixTreeNodes
    }

    public func getGroups(): Int64 {
        return groups
    }

    public func getLastGeneratedId(): StreamEntryID {
        return lastGeneratedId
    }

    public func getFirstEntry(): StreamEntry {
        return firstEntry
    }

    public func getLastEntry(): StreamEntry {
        return lastEntry
    }

    public func getStreamInfo(): Map<String, Any> {
        return streamInfo
    }

    public func toString(): String {
        let builder = StringBuilder()
        builder.append("{")
        builder.append(LENGTH)
        builder.append(": ")
        builder.append(length)
        builder.append("\t")

        builder.append(RADIX_TREE_KEYS)
        builder.append(": ")
        builder.append(radixTreeKeys)
        builder.append("\t")

        builder.append(RADIX_TREE_NODES)
        builder.append(": ")
        builder.append(radixTreeNodes)
        builder.append("\t")

        builder.append(GROUPS)
        builder.append(": ")
        builder.append(groups)
        builder.append("\t")

        builder.append(LAST_GENERATED_ID)
        builder.append(": ")
        builder.append(lastGeneratedId)
        builder.append("\t")

        builder.append(FIRST_ENTRY)
        builder.append(": ")
        builder.append(firstEntry)
        builder.append("\t")

        builder.append(LAST_ENTRY)
        builder.append(": ")
        builder.append(lastEntry)
        builder.append("\t")
        builder.append("}")
        return builder.toString()
    }
}

public class StreamGroupInfo <: ToString {
    public static let NAME = "name"
    public static let CONSUMERS = "consumers"
    public static let PENDING = "pending"
    public static let LAST_DELIVERED = "last-delivered-id"

    private let name: String
    private let consumers: Int64
    private let pending: Int64
    private let lastDeliveredId: StreamEntryID
    private let consumerInfo: HashMap<String, Any>

    public StreamGroupInfo(map: HashMap<String, Any>) {
        consumerInfo = map

        name = ResponseBuilderHelper.getValueFromMap<String>(map, NAME)

        consumers = ResponseBuilderHelper.getValueFromMap<Int64>(map, CONSUMERS)

        pending = ResponseBuilderHelper.getValueFromMap<Int64>(map, PENDING)

        lastDeliveredId = ResponseBuilderHelper.getValueFromMap<StreamEntryID>(map, LAST_DELIVERED)
    }

    public func getName(): String {
        return name
    }

    public func getPending(): Int64 {
        return pending
    }

    public func getConsumers(): Int64 {
        return consumers
    }

    public func getLastDeliveredId(): StreamEntryID {
        return lastDeliveredId
    }

    public func getConsumerInfo(): Map<String, Any> {
        return consumerInfo
    }

    public func toString(): String {
        let builder = StringBuilder()
        builder.append("{")
        builder.append(NAME)
        builder.append(": ")
        builder.append(name)
        builder.append("\t")

        builder.append(CONSUMERS)
        builder.append(": ")
        builder.append(consumers)
        builder.append("\t")

        builder.append(PENDING)
        builder.append(": ")
        builder.append(pending)
        builder.append("\t")

        builder.append(LAST_DELIVERED)
        builder.append(": ")
        builder.append(lastDeliveredId)
        builder.append("\t")
        builder.append("}")
        return builder.toString()
    }
}

public class StreamConsumerInfo <: ToString {
    public static let NAME = "name"
    public static let IDLE = "idle"
    public static let PENDING = "pending"
    public static let INACTIVE = "inactive"

    private let name: String
    private let idle: Int64
    private let pending: Int64
    private let inactive: ?Int64
    private let consumerInfo: HashMap<String, Any>

    public StreamConsumerInfo(map: HashMap<String, Any>) {
        consumerInfo = map

        name = ResponseBuilderHelper.getValueFromMap<String>(map, NAME)

        idle = ResponseBuilderHelper.getValueFromMap<Int64>(map, IDLE)

        pending = ResponseBuilderHelper.getValueFromMap<Int64>(map, PENDING)

        inactive = ResponseBuilderHelper.getNillableValueFromMap<Int64>(map, INACTIVE)
    }

    public func getName(): String {
        return name
    }

    public func getIdle(): Int64 {
        return idle
    }

    public func getPending(): Int64 {
        return pending
    }

    public func getInactive(): ?Int64 {
        return inactive
    }

    public func getConsumerInfo(): Map<String, Any> {
        return consumerInfo
    }

    public func toString(): String {
        let builder = StringBuilder()
        builder.append("{")

        builder.append(NAME)
        builder.append(": ")
        builder.append(name)
        builder.append("\t")

        builder.append(IDLE)
        builder.append(": ")
        builder.append(idle)
        builder.append("\t")

        builder.append(PENDING)
        builder.append(": ")
        builder.append(pending)
        builder.append("\t")

        builder.append(INACTIVE)
        builder.append(": ")
        builder.append(inactive)
        builder.append("\t")
        builder.append("}")
        return builder.toString()
    }
}
