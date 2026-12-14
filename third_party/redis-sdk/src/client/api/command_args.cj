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

public abstract class CommandArg {
    public func getBytes(): Array<Byte>

    public func getEncodeSize(): Int64

    public func encode(buffer: ByteBuffer): Unit
}

public class NoOpArg <: CommandArg {
    public func getBytes(): Array<Byte> {
        return Array<Byte>()
    }

    public func getEncodeSize(): Int64 {
        return 0
    }

    public func encode(buffer: ByteBuffer): Unit {
    }
}

public class CommandArgs {
    private let args = LinkedList<CommandArg>()

    private var keyArgs = LinkedList<String>()

    private var encodeSize = 0

    private var blockVal = false

    public init() {
    }

    public init(appendArg: CommandArg) {
        args.addLast(appendArg)
        encodeSize += appendArg.getEncodeSize()
    }

    public func getArgsSize() {
        return this.args.size
    }

    public func getEncodeSize(): Int64 {
        return encodeSize
    }

    public func key(key: String) {
        let stringArg = StringArg(key)
        keyArgs.addLast(key)
        args.addLast(stringArg)
        encodeSize += stringArg.getEncodeSize()
        return this
    }

    public func key(keys: Array<String>) {
        for (key in keys) {
            let stringArg = StringArg(key)
            keyArgs.addLast(key)
            args.addLast(stringArg)
            encodeSize += stringArg.getEncodeSize()
        }
        return this
    }

    public func getKeySlot(): Int64 {
        var commandHashSlot = -1
        for (key in keyArgs) {
            var hashSlot = ClusterUtils.getSlot(key)
            if (commandHashSlot != -1) {
                // 确保多个key位于相同的槽位
                if (commandHashSlot != hashSlot) {
                    throw RedisClusterOperationException("Keys must belong to same hashslot.")
                }
            } else {
                commandHashSlot = hashSlot
            }
        }
        return commandHashSlot
    }

    public func add(value: String): CommandArgs {
        let stringArg = StringArg(value)
        args.addLast(stringArg)
        encodeSize += stringArg.getEncodeSize()
        return this
    }

    public func add(value: Float64): CommandArgs {
        let doubleArg = DoubleArg(value)
        args.addLast(doubleArg)
        encodeSize += doubleArg.getEncodeSize()
        return this
    }

    public func add(value: Int64): CommandArgs {
        let integerArg = IntegerArg(value)
        args.addLast(integerArg)
        encodeSize += integerArg.getEncodeSize()
        return this
    }

    public func add(value: Array<Byte>): CommandArgs {
        let bytesArg = BytesArg(value)
        args.addLast(bytesArg)
        encodeSize += bytesArg.getEncodeSize()
        return this
    }

    public func add(keyWord: ProtocolKeyword): CommandArgs {
        let bytesArg = BytesArg(keyWord.getBytes())
        args.addLast(bytesArg)
        encodeSize += bytesArg.getEncodeSize()
        return this
    }

    public func add(appendArg: CommandArg): CommandArgs {
        args.addLast(appendArg)
        encodeSize += appendArg.getEncodeSize()
        return this
    }

    public func addAll(appendArgs: Array<CommandArg>): CommandArgs {
        for (commmandArg in appendArgs) {
            args.addLast(commmandArg)
            encodeSize += commmandArg.getEncodeSize()
        }
        return this
    }

    public func addAll(appendArgs: ArrayList<CommandArg>): CommandArgs {
        for (commmandArg in appendArgs) {
            args.addLast(commmandArg)
            encodeSize += commmandArg.getEncodeSize()
        }
        return this
    }

    public func addAll(appendArgs: CommandArgs): CommandArgs {
        for (commmandArg in appendArgs.args) {
            args.addLast(commmandArg)
            encodeSize += commmandArg.getEncodeSize()
        }
        return this
    }

    public func encode(buffer: ByteBuffer): Unit {
        for (arg in args) {
            arg.encode(buffer)
        }
    }

    public func isBlocking(): Bool {
        return blockVal
    }

    public func blocking(): CommandArgs {
        this.blockVal = true
        return this
    }
}

public class BytesArg <: CommandArg {
    private let bytes: Array<Byte>
    private let lenBytes: Array<Byte>

    public init(bytes: Array<Byte>) {
        this.bytes = bytes
        this.lenBytes = bytes.size.toString().toArray()
    }

    public init(keywords: CommandKeyword) {
        this.bytes = keywords.getBytes()
        this.lenBytes = bytes.size.toString().toArray()
    }

    public func getBytes(): Array<Byte> {
        return bytes
    }

    public func getEncodeSize(): Int64 {
        return StringArg.getBulkStringEncodeSize(lenBytes, bytes)
    }

    public func encode(buffer: ByteBuffer): Unit {
        StringArg.writeBulkString(buffer, lenBytes, bytes)
    }
}

public class IntegerArg <: CommandArg {
    private let bytes: Array<Byte>
    private let lenBytes: Array<Byte>

    public init(value: Int64) {
        this.bytes = value.toString().toArray()
        this.lenBytes = bytes.size.toString().toArray()
    }

    public func getBytes(): Array<Byte> {
        return bytes
    }

    public func getEncodeSize(): Int64 {
        return StringArg.getBulkStringEncodeSize(lenBytes, bytes)
    }

    public func encode(buffer: ByteBuffer): Unit {
        StringArg.writeBulkString(buffer, lenBytes, bytes)
    }
}

public class StringArg <: CommandArg {
    private let bytes: Array<Byte>
    private let lenBytes: Array<Byte>

    public init(value: String) {
        this.bytes = value.toArray()
        this.lenBytes = bytes.size.toString().toArray()
    }

    public func getBytes(): Array<Byte> {
        return bytes.toArray()
    }

    public func getEncodeSize(): Int64 {
        return 1 + lenBytes.size + 2 + bytes.size + 2
    }

    public func encode(buffer: ByteBuffer): Unit {
        writeBulkString(buffer, lenBytes, bytes)
    }

    public static func getBulkStringEncodeSize(lenBytes: Array<Byte>, bytes: Array<Byte>) {
        return 1 + lenBytes.size + RedisConstants.CRLF.size + bytes.size + RedisConstants.CRLF.size
    }

    public static func writeBulkString(buffer: ByteBuffer, lenBytes: Array<Byte>, bytes: Array<Byte>) {
        buffer.expandAndPut(b'$');
        buffer.expandAndPut(lenBytes)
        buffer.expandAndPut(RedisConstants.CRLF);
        buffer.expandAndPut(bytes)
        buffer.expandAndPut(RedisConstants.CRLF);
    }
}

public class DoubleArg <: CommandArg {
    private let bytes: Array<Byte>
    private let lenBytes: Array<Byte>

    public init(value: Float64) {
        this.bytes = value.toString().toArray()
        this.lenBytes = bytes.size.toString().toArray()
    }

    public func getBytes(): Array<Byte> {
        return this.bytes
    }

    public func getEncodeSize(): Int64 {
        return StringArg.getBulkStringEncodeSize(lenBytes, bytes)
    }

    public func encode(buffer: ByteBuffer): Unit {
        StringArg.writeBulkString(buffer, lenBytes, bytes)
    }
}
