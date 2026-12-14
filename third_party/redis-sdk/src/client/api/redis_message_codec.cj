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

public class ByteToRedisMessageDecoder <: TypedUnmarsahllerDecoder<ByteBuffer> & MessageCompletedHandler {
    public func doDecode(context: IoFilterContext, session: Session, inMessage: ByteBuffer): Unit {
        if (logger.isTraceEnabled()) {
            logger.log(LogLevel.TRACE, "Decoding message: ${inMessage}")
        }

        if (inMessage.remaining() > 1) {
            let redisMessage = decodeRedisMessage(inMessage)
            context.offerMessage(redisMessage)

            if (logger.isTraceEnabled()) {
                logger.log(LogLevel.TRACE, "Decoding result: ${redisMessage}")
            }
        } else {
            throw ProtocolCodecException("Failure to decode RedisMessage, not enough data available")
        }
    }

    private func decodeRedisMessage(inMessage: ByteBuffer): RedisMessage {
        let firstByte = inMessage.getByte()
        let messageType = RedisMessageType.fromTypeByte(firstByte)
        match (messageType) {
            case SIMPLE_STRINGS =>
                let result = decodeSimpleStringMessage(messageType, inMessage)
                return result
            case SIMPLE_ERRORS =>
                let result = decodeErrorRedisMessage(messageType, inMessage)
                return result
            case INTEGERS =>
                let result = decodeIntegerRedisMessage(messageType, inMessage)
                return result
            case BULK_STRINGS =>
                let result = decodeBulkStringRedisMessage(messageType, inMessage)
                return result
            case ARRAYS =>
                let result = decodeArraysRedisMessage(messageType, inMessage)
                return result
            case NULLS =>
                let result = decodeNullRedisMessage(messageType, inMessage)
                return result
            case BOOLEANS =>
                let result = decodeBooleanRedisMessage(messageType, inMessage)
                return result
            case DOUBLES =>
                let result = decodeDoubleRedisMessage(messageType, inMessage)
                return result
            case BIG_NUMBERS =>
                let result = decodeBigNumberRedisMessage(messageType, inMessage)
                return result
            case BULK_ERRORS =>
                let result = decodeBulkErrorRedisMessage(messageType, inMessage)
                return result
            case VERBATIM_STRINGS =>
                let result = decodeVerbatimStringRedisMessage(messageType, inMessage)
                return result
            case MAPS =>
                let result = decodeMapsRedisMessage(messageType, inMessage)
                return result
            case SETS =>
                let result = decodeSetsRedisMessage(messageType, inMessage)
                return result
            case PUSHES =>
                let result = decodePushsRedisMessage(messageType, inMessage)
                return result
        }
    }

    /**
     * 解析RESP2 Simple strings类型消息
     */
    private func decodeSimpleStringMessage(messageType: RedisMessageType, inMessage: ByteBuffer): StringRedisMessage {
        let crlfIndex = inMessage.indexOf(RedisConstants.CRLF)
        if (crlfIndex > 0) {
            if (logger.isTraceEnabled()) {
                logger.log(LogLevel.TRACE, "Decoding ${messageType}, length: ${crlfIndex - inMessage.position()}")
            }

            let array = inMessage.toArray(inMessage.position()..crlfIndex)
            let value = String.fromUtf8(array)
            let result = StringRedisMessage(value)

            inMessage.position(crlfIndex + RedisConstants.CRLF.size)
            return result
        } else {
            throw ProtocolCodecException("Failure to parse ${messageType}, could not find ending CRLF")
        }
    }

    /**
     * 解析RESP2 Simple Errors类型消息
     */
    private func decodeErrorRedisMessage(messageType: RedisMessageType, inMessage: ByteBuffer) {
        let crlfIndex = inMessage.indexOf(RedisConstants.CRLF)
        if (crlfIndex > 0) {
            if (logger.isTraceEnabled()) {
                logger.log(LogLevel.TRACE, "Decoding ${messageType}, length: ${crlfIndex - inMessage.position()}")
            }

            let array = inMessage.toArray(inMessage.position()..crlfIndex)
            let value = String.fromUtf8(array)
            let result = ErrorRedisMessage(value)

            inMessage.position(crlfIndex + RedisConstants.CRLF.size)
            return result
        } else {
            throw ProtocolCodecException("Failure to parse ${messageType}, could not find ending CRLF")
        }
    }

    /**
     * 解析RESP2 Integers类型消息
     */
    private func decodeIntegerRedisMessage(messageType: RedisMessageType, inMessage: ByteBuffer) {
        let crlfIndex = inMessage.indexOf(RedisConstants.CRLF)
        if (crlfIndex > 0) {
            if (logger.isTraceEnabled()) {
                logger.log(LogLevel.TRACE, "Decoding ${messageType}, length: ${crlfIndex - inMessage.position()}")
            }

            let array = inMessage.toArray(inMessage.position()..crlfIndex)
            let value = String.fromUtf8(array)
            let result = IntegerRedisMessage(Int64.parse(value))
            inMessage.position(crlfIndex + RedisConstants.CRLF.size)
            return result
        } else {
            throw ProtocolCodecException("Failure to parse ${messageType}, could not find ending CRLF")
        }
    }

    /**
     * 解析RESP2 Bulk strings类型消息
     */
    private func decodeBulkStringRedisMessage(messageType: RedisMessageType, inMessage: ByteBuffer): BulkStringRedisMessage {
        let crlfIndex = inMessage.indexOf(RedisConstants.CRLF)
        if (crlfIndex > 0) {
            let array = inMessage.toArray(inMessage.position()..crlfIndex)
            let value = String.fromUtf8(array)
            let len = Int64.parse(value)
            inMessage.position(crlfIndex + RedisConstants.CRLF.size)

            if (logger.isTraceEnabled()) {
                logger.log(LogLevel.TRACE, "Decoding ${messageType}, length: ${len}")
            }

            if (len == -1) {
                let result = BulkStringRedisMessage(-1, None)
                return result
            } else if (len == 0) {
                if (inMessage.remaining() < 2 || inMessage.getUInt16() != RedisConstants.CRLF_UINT16_VALUE) {
                    throw ProtocolCodecException("Failure to parse ${messageType}, could not find ending CRLF")
                }

                let result = BulkStringRedisMessage(0, "".toArray())
                return result
            } else if (len > 0) {
                if (inMessage.remaining() < len + 2 || inMessage.getUInt16(inMessage.position() + len) != RedisConstants
                    .CRLF_UINT16_VALUE) {
                    throw ProtocolCodecException("Failure to parse ${messageType}, could not find ending CRLF")
                }

                let endPos = inMessage.position() + len
                let array = inMessage.toArray(inMessage.position()..endPos)
                if (logger.isTraceEnabled()) {
                    logger.log(LogLevel.TRACE, "Decoding bulk string contents: ${array}, length: ${array.size}")
                }

                let result = BulkStringRedisMessage(len, array)
                // skip CRLF
                inMessage.position(endPos + RedisConstants.CRLF.size)
                return result
            }

            throw ProtocolCodecException("Failure to parse ${messageType}, invalid length ${len}")
        } else {
            throw ProtocolCodecException("Failure to parse ${messageType}, could not find ending CRLF")
        }
    }

    /**
     * 解析RESP2 Arrays类型消息
     */
    private func decodeArraysRedisMessage(messageType: RedisMessageType, inMessage: ByteBuffer): ArraysRedisMessage {
        let crlfIndex = inMessage.indexOf(RedisConstants.CRLF)
        if (crlfIndex > 0) {
            let array = inMessage.toArray(inMessage.position()..crlfIndex)
            let value = String.fromUtf8(array)
            let len = Int64.parse(value)
            inMessage.position(crlfIndex + RedisConstants.CRLF.size)
            if (logger.isTraceEnabled()) {
                logger.log(LogLevel.TRACE, "Decoding ${messageType}, size: ${len}")
            }

            if (len == -1) {
                let result = ArraysRedisMessage(-1)
                return result
            } else if (len == 0) {
                let result = ArraysRedisMessage(0)
                return result
            } else if (len > 0) {
                let result = ArraysRedisMessage(len)
                for (i in 0..len) {
                    let redisMessage = decodeRedisMessage(inMessage)
                    result.addChild(redisMessage)
                }
                return result
            }

            throw ProtocolCodecException("Failure to parse ${messageType}, invalid length ${len}")
        } else {
            throw ProtocolCodecException("Failure to parse ${messageType}, could not find ending CRLF for length field")
        }
    }

    /**
     * 解析RESP3 Nulls类型消息
     */
    private func decodeNullRedisMessage(messageType: RedisMessageType, inMessage: ByteBuffer): NullRedisMessage {
        let crlfIndex = inMessage.indexOf(RedisConstants.CRLF)
        if (crlfIndex > 0) {
            if (logger.isTraceEnabled()) {
                logger.log(LogLevel.TRACE, "Decoding ${messageType}")
            }

            inMessage.position(crlfIndex + RedisConstants.CRLF.size)
            let result = NullRedisMessage()
            return result
        } else {
            throw ProtocolCodecException("Failure to parse ${messageType}, could not find ending CRLF")
        }
    }

    /**
     * 解析RESP3 Booleans类型消息
     */
    private func decodeBooleanRedisMessage(messageType: RedisMessageType, inMessage: ByteBuffer): BooleanRedisMessage {
        let crlfIndex = inMessage.indexOf(RedisConstants.CRLF)
        if (crlfIndex > 0) {
            if (logger.isTraceEnabled()) {
                logger.log(LogLevel.TRACE, "Decoding ${messageType}")
            }

            if (crlfIndex != inMessage.position() + 1) {
                throw ProtocolCodecException(
                    "Failure to parse ${messageType}, expect 1 bytes before ending CRLF, but find ${crlfIndex - inMessage.position()}"
                )
            }

            let value = inMessage.getByte()

            let boolValue: Bool
            if (value == b't') {
                boolValue = true
            } else if (value == b'f') {
                boolValue = false
            } else {
                throw ProtocolCodecException("Failure to parse ${messageType}, expect b't'/b'f', but ${value}")
            }

            inMessage.position(crlfIndex + RedisConstants.CRLF.size)
            let result = BooleanRedisMessage(boolValue)
            return result
        } else {
            throw ProtocolCodecException("Failure to parse ${messageType}, could not find ending CRLF")
        }
    }

    /**
     * 解析RESP3 Doubles类型消息
     */
    private func decodeDoubleRedisMessage(messageType: RedisMessageType, inMessage: ByteBuffer): DoubleRedisMessage {
        let crlfIndex = inMessage.indexOf(RedisConstants.CRLF)
        if (crlfIndex > 0) {
            if (logger.isTraceEnabled()) {
                logger.log(LogLevel.TRACE, "Decoding ${messageType}, length: ${crlfIndex - inMessage.position()}")
            }

            let array = inMessage.toArray(inMessage.position()..crlfIndex)
            let value = String.fromUtf8(array)
            let result = DoubleRedisMessage(Float64.parse(value))
            inMessage.position(crlfIndex + RedisConstants.CRLF.size)
            return result
        } else {
            throw ProtocolCodecException("Failure to parse ${messageType}, could not find ending CRLF")
        }
    }

    /**
     * 解析RESP3 BigNumbers类型消息
     */
    private func decodeBigNumberRedisMessage(messageType: RedisMessageType, inMessage: ByteBuffer): BigNumberRedisMessage {
        let crlfIndex = inMessage.indexOf(RedisConstants.CRLF)
        if (crlfIndex > 0) {
            if (logger.isTraceEnabled()) {
                logger.log(LogLevel.TRACE, "Decoding ${messageType}, length: ${crlfIndex - inMessage.position()}")
            }

            let array = inMessage.toArray(inMessage.position()..crlfIndex)
            let value = String.fromUtf8(array)
            let result = BigNumberRedisMessage(value)
            inMessage.position(crlfIndex + RedisConstants.CRLF.size)
            return result
        } else {
            throw ProtocolCodecException("Failure to parse ${messageType}, could not find ending CRLF")
        }
    }

    /**
     * 解析RESP3 Bulk errors类型消息
     */
    private func decodeBulkErrorRedisMessage(messageType: RedisMessageType, inMessage: ByteBuffer): BulkErrorRedisMessage {
        let crlfIndex = inMessage.indexOf(RedisConstants.CRLF)
        if (crlfIndex > 0) {
            let array = inMessage.toArray(inMessage.position()..crlfIndex)
            let value = String.fromUtf8(array)
            let len = Int64.parse(value)
            inMessage.position(crlfIndex + RedisConstants.CRLF.size)

            if (logger.isTraceEnabled()) {
                logger.log(LogLevel.TRACE, "Decoding ${messageType}, len: ${len}")
            }

            if (len > 0) {
                if (inMessage.remaining() < len + 2 || inMessage.getUInt16(inMessage.position() + len) != RedisConstants
                    .CRLF_UINT16_VALUE) {
                    throw ProtocolCodecException("Failure to parse ${messageType}, could not find ending CRLF")
                }

                let endPos = inMessage.position() + len
                let array = inMessage.toArray(inMessage.position()..endPos)
                let value = String.fromUtf8(array)
                let result = BulkErrorRedisMessage(value)
                // skip CRLF
                inMessage.position(endPos + RedisConstants.CRLF.size)
                return result
            }

            throw ProtocolCodecException("Failure to parse ${messageType}, invalid length ${len}")
        } else {
            throw ProtocolCodecException("Failure to parse ${messageType}, could not find ending CRLF")
        }
    }

    /**
     * 解析RESP3 Verbatim strings类型消息
     */
    private func decodeVerbatimStringRedisMessage(messageType: RedisMessageType, inMessage: ByteBuffer): VerbatimRedisMessage {
        let crlfIndex = inMessage.indexOf(RedisConstants.CRLF)
        if (crlfIndex > 0) {
            let array = inMessage.toArray(inMessage.position()..crlfIndex)
            let lengthField = String.fromUtf8(array)
            let len = Int64.parse(lengthField)
            inMessage.position(crlfIndex + RedisConstants.CRLF.size)
            if (logger.isTraceEnabled()) {
                logger.log(LogLevel.TRACE, "Decoding ${messageType}, len: ${len}")
            }

            if (len > 0) {
                if (inMessage.remaining() < len + 2 || inMessage.getUInt16(inMessage.position() + len) != RedisConstants
                    .CRLF_UINT16_VALUE) {
                    throw ProtocolCodecException("Failure to parse ${messageType}, could not find ending CRLF")
                }

                let endPos = inMessage.position() + len
                let array = inMessage.toArray(inMessage.position()..endPos)

                if (array.size < 4 || array[3] != b':') {
                    throw ProtocolCodecException("Failure to parse ${messageType}, not a verbatim string")
                }
                let encoding = String.fromUtf8(array[0..3])
                let data = array[4..array.size]

                let result = VerbatimRedisMessage(encoding, data)
                // skip CRLF
                inMessage.position(endPos + RedisConstants.CRLF.size)
                return result
            }

            throw ProtocolCodecException("Failure to parse ${messageType}, invalid length ${len}")
        } else {
            throw ProtocolCodecException("Failure to parse ${messageType}, could not find ending CRLF")
        }
    }

    /**
     * 解析RESP3 Maps类型消息
     */
    private func decodeMapsRedisMessage(messageType: RedisMessageType, inMessage: ByteBuffer): MapRedisMessage {
        let crlfIndex = inMessage.indexOf(RedisConstants.CRLF)
        if (crlfIndex > 0) {
            let array = inMessage.toArray(inMessage.position()..crlfIndex)
            let value = String.fromUtf8(array)
            let len = Int64.parse(value)
            inMessage.position(crlfIndex + RedisConstants.CRLF.size)

            if (logger.isTraceEnabled()) {
                logger.log(LogLevel.TRACE, "Decoding ${messageType}, size: ${len}")
            }

            if (len == 0) {
                let result = MapRedisMessage(0)
                return result
            } else if (len > 0) {
                let result = MapRedisMessage(len)
                for (i in 0..len) {
                    let keyMesage = decodeRedisMessage(inMessage)
                    let valueMesage = decodeRedisMessage(inMessage)
                    result.addChild(keyMesage, valueMesage)
                }
                return result
            }

            throw ProtocolCodecException("Failure to parse ${messageType}, invalid length ${len}")
        } else {
            throw ProtocolCodecException("Failure to parse ${messageType}, could not find ending CRLF for length field")
        }
    }

    /**
     * 解析RESP3 Sets类型消息
     */
    private func decodeSetsRedisMessage(messageType: RedisMessageType, inMessage: ByteBuffer): SetRedisMessage {
        let crlfIndex = inMessage.indexOf(RedisConstants.CRLF)
        if (crlfIndex > 0) {
            let array = inMessage.toArray(inMessage.position()..crlfIndex)
            let value = String.fromUtf8(array)
            let len = Int64.parse(value)
            inMessage.position(crlfIndex + RedisConstants.CRLF.size)

            if (logger.isTraceEnabled()) {
                logger.log(LogLevel.TRACE, "Decoding ${messageType}, size: ${len}")
            }

            if (len == 0) {
                let result = SetRedisMessage(0)
                return result
            } else if (len > 0) {
                let result = SetRedisMessage(len)
                for (i in 0..len) {
                    let redisMessage = decodeRedisMessage(inMessage)
                    result.addChild(redisMessage)
                }
                return result
            }

            throw ProtocolCodecException("Failure to parse ${messageType}, invalid length ${len}")
        } else {
            throw ProtocolCodecException("Failure to parse ${messageType}, could not find ending CRLF for length field")
        }
    }

    /**
     * 解析RESP3 Pushs类型消息
     */
    private func decodePushsRedisMessage(messageType: RedisMessageType, inMessage: ByteBuffer): PushesRedisMessage {
        let crlfIndex = inMessage.indexOf(RedisConstants.CRLF)
        if (crlfIndex > 0) {
            let array = inMessage.toArray(inMessage.position()..crlfIndex)
            let value = String.fromUtf8(array)
            let len = Int64.parse(value)
            inMessage.position(crlfIndex + RedisConstants.CRLF.size)
            if (logger.isTraceEnabled()) {
                logger.log(LogLevel.TRACE, "Decoding ${messageType}, size: ${len}")
            }

            if (len == 0) {
                let result = PushesRedisMessage(0)
                return result
            } else if (len > 0) {
                let result = PushesRedisMessage(len)
                for (i in 0..len) {
                    let redisMessage = decodeRedisMessage(inMessage)
                    result.addChild(redisMessage)
                }
                return result
            }

            throw ProtocolCodecException("Failure to parse ${messageType}, invalid length ${len}")
        } else {
            throw ProtocolCodecException("Failure to parse ${messageType}, could not find ending CRLF for length field")
        }
    }

    /**
     * 是否包含完整的消息报文
     *
     * @param buffer
     * @param status
     */
    public func messageCompleted(buffer: ByteBuffer, status: MessageCompletedStatus): Unit {
        let orginalPos = buffer.position()
        let orginalLim = buffer.limit()
        try {
            buffer.flip()

            let (completed, size) = isRedisMessageCompleted(buffer)
            if (completed) {
                status.completed = true
            }

            if (size != -1) {
                status.messageSize = size
            }
        } finally {
            buffer.position(orginalPos)
            buffer.limit(orginalLim)
        }
    }

    /**
     * 是否包含完整的Redis消息报文
     *
     * @param buffer
     */
    public func isRedisMessageCompleted(buffer: ByteBuffer): (Bool, Int64) {
        if (!buffer.hasRemaining()) {
            return (false, -1)
        }

        let firstByte = buffer.getByte()
        let messageType = RedisMessageType.fromTypeByte(firstByte)
        match (messageType) {
            case SIMPLE_STRINGS | SIMPLE_ERRORS | INTEGERS | NULLS | BOOLEANS | DOUBLES | BIG_NUMBERS => return isInlineMessageCompleted(
                buffer)
            case BULK_STRINGS => return isBulkStringCompleted(buffer)
            case ARRAYS => return isArraysCompleted(buffer)
            case BULK_ERRORS => isBulkBasedMessageCompleted(buffer, RedisMessageType.BULK_ERRORS)
            case VERBATIM_STRINGS => isBulkBasedMessageCompleted(buffer, RedisMessageType.VERBATIM_STRINGS)
            case MAPS => isMapsCompleted(buffer)
            case SETS => isArraysBasedMessageCompleted(buffer, RedisMessageType.SETS)
            case PUSHES => isArraysBasedMessageCompleted(buffer, RedisMessageType.PUSHES)
        }
    }

    /**
     * 判断是否包含单行消息的完整报文
     *
     */
    private func isInlineMessageCompleted(buffer: ByteBuffer): (Bool, Int64) {
        let crlfIndex = buffer.indexOf(RedisConstants.CRLF)
        if (crlfIndex > 0) {
            let endPos = crlfIndex + RedisConstants.CRLF.size
            buffer.position(endPos)
            return (true, endPos)
        }
        return (false, -1)
    }

    /**
     * 判断是否包含BulkStrings消息的完整报文
     *
     */
    private func isBulkStringCompleted(buffer: ByteBuffer): (Bool, Int64) {
        let crlfIndex = buffer.indexOf(RedisConstants.CRLF)
        if (crlfIndex > 0) {
            let array = buffer.toArray(buffer.position()..crlfIndex)
            let value = String.fromUtf8(array)
            let len = Int64.parse(value)

            buffer.position(crlfIndex + RedisConstants.CRLF.size)
            if (len == -1) {
                return (true, buffer.position())
            } else if (len == 0) {
                if (buffer.remaining() < 2) {
                    return (false, -1)
                }

                if (buffer.getUInt16() != RedisConstants.CRLF_UINT16_VALUE) {
                    throw ProtocolCodecException(
                        "Failure to parse ${RedisMessageType.BULK_STRINGS}, could not find ending CRLF")
                }

                return (true, buffer.position())
            } else if (len > 0) {
                if (buffer.remaining() < len + 2) {
                    return (false, -1)
                }

                if (buffer.getUInt16(buffer.position() + len) != RedisConstants.CRLF_UINT16_VALUE) {
                    throw ProtocolCodecException(
                        "Failure to parse ${RedisMessageType.BULK_STRINGS}, could not find ending CRLF")
                }

                let endPos = buffer.position() + len + RedisConstants.CRLF.size
                buffer.position(endPos)
                return (true, endPos)
            }
        }

        return (false, -1)
    }

    /**
     * 判断是否包含Arrays消息的完整报文
     *
     */
    private func isArraysCompleted(buffer: ByteBuffer): (Bool, Int64) {
        let crlfIndex = buffer.indexOf(RedisConstants.CRLF)
        if (crlfIndex > 0) {
            let array = buffer.toArray(buffer.position()..crlfIndex)
            let value = String.fromUtf8(array)
            let len = Int64.parse(value)
            buffer.position(crlfIndex + RedisConstants.CRLF.size)

            if (len == -1) {
                return (true, buffer.position())
            } else if (len == 0) {
                return (true, buffer.position())
            } else if (len > 0) {
                for (i in 0..len) {
                    let (completed, size) = isRedisMessageCompleted(buffer)
                    if (!completed) {
                        return (false, -1)
                    }
                }

                return (true, buffer.position())
            }

            throw ProtocolCodecException("Failure to parse ${RedisMessageType.ARRAYS}, invalid length ${len}")
        }

        return (false, -1)
    }

    /**
     * 判断是否包含基于BulkString的消息的完整报文
     *
     */
    private func isBulkBasedMessageCompleted(buffer: ByteBuffer, messageType: RedisMessageType): (Bool, Int64) {
        let crlfIndex = buffer.indexOf(RedisConstants.CRLF)
        if (crlfIndex > 0) {
            let array = buffer.toArray(buffer.position()..crlfIndex)
            let value = String.fromUtf8(array)
            let len = Int64.parse(value)

            buffer.position(crlfIndex + RedisConstants.CRLF.size)
            if (len > 0) {
                if (buffer.remaining() < len + 2) {
                    return (false, -1)
                }

                if (buffer.getUInt16(buffer.position() + len) != RedisConstants.CRLF_UINT16_VALUE) {
                    throw ProtocolCodecException(
                        "Failure to parse ${RedisMessageType.BULK_STRINGS}, could not find ending CRLF")
                }

                let endPos = buffer.position() + len + RedisConstants.CRLF.size
                buffer.position(endPos)
                return (true, endPos)
            } else {
                throw ProtocolCodecException("Failure to parse ${messageType}, invalid length ${len}")
            }
        }

        return (false, -1)
    }

    /**
     * 判断是否包含基于Arrays的消息的完整报文
     *
     */
    private func isArraysBasedMessageCompleted(buffer: ByteBuffer, messageType: RedisMessageType): (Bool, Int64) {
        let crlfIndex = buffer.indexOf(RedisConstants.CRLF)
        if (crlfIndex > 0) {
            let array = buffer.toArray(buffer.position()..crlfIndex)
            let value = String.fromUtf8(array)
            let len = Int64.parse(value)
            buffer.position(crlfIndex + RedisConstants.CRLF.size)

            if (len == 0) {
                return (true, buffer.position())
            } else if (len > 0) {
                for (i in 0..len) {
                    let (completed, size) = isRedisMessageCompleted(buffer)
                    if (!completed) {
                        return (false, -1)
                    }
                }

                return (true, buffer.position())
            }

            throw ProtocolCodecException("Failure to parse ${messageType}, invalid length ${len}")
        }

        return (false, -1)
    }

    /**
     * 判断是否包含Maps消息的完整报文
     *
     */
    private func isMapsCompleted(buffer: ByteBuffer): (Bool, Int64) {
        let crlfIndex = buffer.indexOf(RedisConstants.CRLF)
        if (crlfIndex > 0) {
            let array = buffer.toArray(buffer.position()..crlfIndex)
            let value = String.fromUtf8(array)
            let len = Int64.parse(value)
            buffer.position(crlfIndex + RedisConstants.CRLF.size)

            if (len == 0) {
                return (true, buffer.position())
            } else if (len > 0) {
                for (i in 0..len) {
                    let (keyCompleted, keySize) = isRedisMessageCompleted(buffer)
                    if (!keyCompleted) {
                        return (false, -1)
                    }

                    let (valueCompleted, valueSize) = isRedisMessageCompleted(buffer)
                    if (!valueCompleted) {
                        return (false, -1)
                    }
                }

                return (true, buffer.position())
            }

            throw ProtocolCodecException("Failure to parse ${RedisMessageType.MAPS}, invalid length ${len}")
        }

        return (false, -1)
    }

    public override func toString() {
        return "ByteToRedisMessageDecoder"
    }
}

public class RedisCommandToByteEncoder <: TypedMarshallerEncoder<RedisCommand> {
    public func doEncode(context: IoFilterContext, session: Session, outMessage: RedisCommand): Unit {
        let encodeSize = outMessage.getEncodeSize()
        let buffer = ByteBuffer.allocate(encodeSize, expandSupport: false)
        outMessage.encode(buffer)

        buffer.flip()
        context.offerMessage(buffer)
    }

    public override func toString() {
        return "RedisCommandToByteEncoder"
    }
}

public class RedisCodec <: ProtocolCodecFilter {
    private let completedHandler: MessageCompletedHandler

    public init(encoder: RedisCommandToByteEncoder, decoder: ByteToRedisMessageDecoder) {
        super(encoder, decoder)
        this.completedHandler = decoder
    }

    public func getMessageCompletedHandler(): MessageCompletedHandler {
        return this.completedHandler
    }
}
