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

/**
 * Redis异常
 *
 */
public open class RedisException <: Exception & CauseEmbedded {
    private var cause: ?Exception = None<Exception>

    public init() {
    }

    public init(message: String) {
        super(message)
    }

    public init(message: String, cause: Exception) {
        super(message)
        this.cause = cause
    }

    public func getCause(): ?Exception {
        return cause
    }
}

public open class RedisTimeoutException <: RedisException {
    public init() {
    }

    public init(message: String) {
        super(message)
    }

    public init(message: String, cause: Exception) {
        super(message, cause)
    }
}

public open class RedisClusterOperationException <: RedisException {
    public init() {
    }

    public init(message: String) {
        super(message)
    }

    public init(message: String, cause: Exception) {
        super(message, cause)
    }
}

public open class RedisRedirectionException <: RedisException {
    private let targetNode: HostAndPort
    private let slot: Int64

    public RedisRedirectionException(message: String, targetNode: HostAndPort, slot: Int64) {
        super(message)
        this.targetNode = targetNode
        this.slot = slot
    }

    public func getTargetNode(): HostAndPort {
        return targetNode
    }

    public func getSlot(): Int64 {
        return slot
    }
}

public open class RedisMovedDataException <: RedisRedirectionException {
    public RedisMovedDataException(message: String, targetNode: HostAndPort, slot: Int64) {
        super(message, targetNode, slot)
    }
}

public open class RedisAskDataException <: RedisRedirectionException {
    public RedisAskDataException(message: String, targetNode: HostAndPort, slot: Int64) {
        super(message, targetNode, slot)
    }
}

public open class RedisBroadcastException <: RedisException {
    let BROADCAST_ERROR_MESSAGE = "A failure occurred while broadcasting the command."

    let replies = HashMap<HostAndPort, String>()

    public init() {
        super(BROADCAST_ERROR_MESSAGE)
    }

    public init(message: String) {
        super(message)
    }

    public func addReply(node: HostAndPort, message: String) {
        replies.add(node, message)
    }

    public func getReplies() {
        return replies
    }
}
