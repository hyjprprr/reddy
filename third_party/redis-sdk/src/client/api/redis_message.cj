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

package redis_sdk.client.api

public abstract class RedisMessage <: ToString {
    private let messageType: RedisMessageType

    public init(messageType: RedisMessageType) {
        this.messageType = messageType
    }

    public func getType() {
        return messageType
    }

    public func isCollection(): Bool
}

public class IntegerRedisMessage <: RedisMessage {
    private let value: Int64

    public init(value: Int64) {
        super(RedisMessageType.INTEGERS)
        this.value = value
    }

    public func getValue() {
        return value
    }

    public func isCollection(): Bool {
        return false
    }

    public func toString(): String {
        return value.toString()
    }
}

public class StringRedisMessage <: RedisMessage {
    private let value: String

    public init(value: String) {
        super(RedisMessageType.SIMPLE_STRINGS)
        this.value = value
    }

    public func getValue(): String {
        return value
    }

    public func isCollection(): Bool {
        return false
    }

    public func toString(): String {
        return value
    }
}

public class BulkStringRedisMessage <: RedisMessage {
    private let size: Int64

    private let nullInstance: Bool

    private let value: ?Array<Byte>

    public init(size: Int64, value: ?Array<Byte>) {
        super(RedisMessageType.BULK_STRINGS)
        this.size = size
        if (let Some(value) <- value) {
            this.value = value.clone()
        } else {
            this.value = None
        }
        nullInstance = (size == -1)
    }

    public open func isNull() {
        return nullInstance
    }

    public func getByteArray(): ?Array<Byte> {
        return value
    }

    public func getStringValue(): ?String {
        if (let Some(value) <- value) {
            try {
                return String.fromUtf8(value)
            } catch (ex: Exception) {
                throw RedisException("Failure to decode BulkString ${value}", ex)
            }
        }

        return None
    }

    public func isCollection(): Bool {
        return false
    }

    public func toString(): String {
        if (let Some(value) <- getStringValue()) {
            return value
        }

        return "(nil)"
    }
}

public class ErrorRedisMessage <: RedisMessage {
    private let err: String

    public init(err: String) {
        super(RedisMessageType.SIMPLE_ERRORS)
        this.err = err
    }

    public func getValue() {
        return err
    }

    public func isCollection(): Bool {
        return false
    }

    public func toString(): String {
        return err
    }
}

public open class ArraysRedisMessage <: RedisMessage {
    private let size: Int64

    private let nullInstance: Bool

    private let children = ArrayList<RedisMessage>()

    public init(size: Int64) {
        super(RedisMessageType.ARRAYS)
        this.size = size
        nullInstance = (size == -1)
    }

    public open func isNull() {
        return nullInstance
    }

    public func getSize(): Int64 {
        return size
    }

    public open func getValue(): ?ArrayList<RedisMessage> {
        if (isNull()) {
            return None<ArrayList<RedisMessage>>
        }

        return children
    }

    public open func addChild(child: RedisMessage) {
        if (isNull()) {
            throw RedisException("NullArrays")
        }

        if (children.size < size) {
            children.add(child)
        } else {
            throw RedisException(
                "Entries size exceeded, only ${size} entries is accepted, message type is: ${getType()}")
        }
    }

    public func isCollection(): Bool {
        return true
    }

    public func toString(): String {
        if (isNull()) {
            return "NullArrays"
        }

        return "Arrays{${children.toString()}}"
    }
}

public class NullArraysRedisMessage <: RedisMessage {
    public init() {
        super(RedisMessageType.ARRAYS)
    }

    public open func isNull() {
        return true
    }

    public func getValue() {
        return None<ArrayList<?RedisMessage>>
    }

    public func addChild(child: ?RedisMessage) {
        throw UnsupportedException("Null arrays has none children")
    }

    public func isCollection(): Bool {
        return false
    }

    public func toString(): String {
        return "NullArrays"
    }
}

public class NullRedisMessage <: RedisMessage {
    public init() {
        super(RedisMessageType.NULLS)
    }

    public func isNull() {
        return true
    }

    public func isCollection(): Bool {
        return false
    }

    public func toString(): String {
        return "Nulls"
    }
}

public class BooleanRedisMessage <: RedisMessage {
    private let value: Bool

    public init(value: Bool) {
        super(RedisMessageType.BOOLEANS)
        this.value = value
    }

    public func getValue(): Bool {
        return value
    }

    public func isCollection(): Bool {
        return false
    }

    public func toString(): String {
        return value.toString()
    }
}

public class DoubleRedisMessage <: RedisMessage {
    private let value: Float64

    public init(value: Float64) {
        super(RedisMessageType.DOUBLES)
        this.value = value
    }

    public func isNan() {
        return value == Float64.NaN
    }

    public func isPositiveInf() {
        return value == Float64.Inf
    }

    public func isNegativeInf() {
        return value == Float64.Inf
    }

    public func getValue(): Float64 {
        return value
    }

    public func isCollection(): Bool {
        return false
    }

    public func toString(): String {
        return value.toString()
    }
}

public class BigNumberRedisMessage <: RedisMessage {
    private let value: String

    public init(value: String) {
        super(RedisMessageType.BIG_NUMBERS)
        this.value = value
    }

    public func isPositive() {
        return !isNegative()
    }

    public func isNegative() {
        return value.startsWith("-")
    }

    public func getValue(): String {
        return value
    }

    public func isCollection(): Bool {
        return false
    }

    public func toString(): String {
        return value.toString()
    }
}

public class BulkErrorRedisMessage <: RedisMessage {
    private let value: String

    public init(value: String) {
        super(RedisMessageType.BULK_ERRORS)
        this.value = value
    }

    public func getValue(): String {
        return value
    }

    public func isCollection(): Bool {
        return false
    }

    public func toString(): String {
        return value
    }
}

public class VerbatimRedisMessage <: RedisMessage {
    private let encoding: String

    private let data: Array<Byte>

    public init(encoding: String, data: Array<Byte>) {
        super(RedisMessageType.VERBATIM_STRINGS)
        this.encoding = encoding
        this.data = data.clone()
    }

    public func getEncoding(): String {
        return encoding
    }

    public func getData(): Array<Byte> {
        return data
    }

    public func getStringContent(): String {
        return String.fromUtf8(data)
    }

    public func isCollection(): Bool {
        return false
    }

    public func toString(): String {
        return encoding + ":" + getStringContent()
    }
}

public class KeyValueMessagePair <: ToString {
    private let key: RedisMessage

    private let value: RedisMessage

    public init(key: RedisMessage, value: RedisMessage) {
        this.key = key
        this.value = value
    }

    public func getKey(): RedisMessage {
        return key
    }

    public func getValue(): RedisMessage {
        return value
    }

    public func toString(): String {
        return key.toString() + ":" + value.toString()
    }
}

public class MapRedisMessage <: RedisMessage {
    private let size: Int64

    private let entries = ArrayList<KeyValueMessagePair>()

    public init(size: Int64) {
        super(RedisMessageType.MAPS)
        this.size = size
    }

    public func getSize() {
        return size
    }

    public func getValue(): ArrayList<KeyValueMessagePair> {
        return entries
    }

    public func addChild(key: RedisMessage, value: RedisMessage) {
        if (entries.size < size) {
            let keyValue = KeyValueMessagePair(key, value)
            entries.add(keyValue)
        } else {
            throw RedisException(
                "Entries size exceeded, only ${size} entries is accepted, message type is: ${getType()}")
        }
    }

    public func isCollection(): Bool {
        return true
    }

    public func isEmpty(): Bool {
        return size <= 0
    }

    public func toString(): String {
        return "Map{${entries.toString()}}"
    }
}

public class SetRedisMessage <: RedisMessage {
    private let size: Int64

    private let entries = ArrayList<RedisMessage>()

    public init(size: Int64) {
        super(RedisMessageType.SETS)
        this.size = size
    }

    public func getSize() {
        return size
    }

    public func getValue(): ArrayList<RedisMessage> {
        return entries
    }

    public func addChild(child: RedisMessage) {
        if (entries.size < size) {
            entries.add(child)
        } else {
            throw RedisException(
                "Entries size exceeded, only ${size} entries is accepted, message type is: ${getType()}")
        }
    }

    public func isCollection(): Bool {
        return true
    }

    public func toString(): String {
        return "Set{${entries.toString()}}"
    }
}

public class PushesRedisMessage <: RedisMessage {
    private let size: Int64

    private let entries = ArrayList<RedisMessage>()

    public init(size: Int64) {
        super(RedisMessageType.PUSHES)
        this.size = size
    }

    public func getSize() {
        return size
    }

    public func getValue(): ArrayList<RedisMessage> {
        return entries
    }

    public func addChild(child: RedisMessage) {
        if (entries.size < size) {
            entries.add(child)
        } else {
            throw RedisException(
                "Entries size exceeded, only ${size} entries is accepted, message type is: ${getType()}")
        }
    }

    public func isCollection(): Bool {
        return true
    }

    public func toString(): String {
        return "Pushes{${entries.toString()}}"
    }
}
