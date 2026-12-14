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

package redis_sdk.client.commands.impl

public class StreamXreadResponseBuilder <: ResponseBuilder<?ArrayList<(String, ArrayList<StreamEntry>)>> {
    public static let INSTANCE = StreamXreadResponseBuilder()

    public func build(message: RedisMessage): ?ArrayList<(String, ArrayList<StreamEntry>)> {
        if (let Some(message) <- (message as NullRedisMessage)) {
            return None
        } else if (let Some(message) <- (message as ArraysRedisMessage)) {
            if (message.isNull()) {
                return None
            }
            let children = message.getValue()
            let response = ArrayList<(String, ArrayList<StreamEntry>)>()
            if (let Some(children) <- children) {
                for (child in children) {
                    processChildren(response, ResponseBuilderFactory.listOfKeyValueBuilder.build(child))
                }
            }
            return response
        } else if (let Some(message) <- (message as MapRedisMessage)) {
            if (message.getSize() == 0) {
                return None
            }
            let response = ArrayList<(String, ArrayList<StreamEntry>)>()
            let keyValues = message.getValue()
            processChildren(response, keyValues)
            return response
        } else if (let Some(message) <- (message as ErrorRedisMessage)) {
            throw RedisException(message.getValue())
        }

        throw RedisException("Incompatible type, ${message.getType()} is not the expect type")
    }

    private func processChildren(
        response: ArrayList<(String, ArrayList<StreamEntry>)>,
        keyValues: ArrayList<KeyValueMessagePair>
    ) {
        for (keyValue in keyValues) {
            response.add(
                (ResponseBuilderFactory.stringBuilder.build(keyValue.getKey()),
                    StreamEntryListResponseBuilder.INSTANCE.build(keyValue.getValue())))
        }
    }
}

public class StreamPendingEntryListResponseBuilder <: ResponseBuilder<ArrayList<StreamPendingEntry>> {
    public static let INSTANCE = StreamPendingEntryListResponseBuilder()

    public func build(message: RedisMessage): ArrayList<StreamPendingEntry> {
        if (let Some(message) <- (message as ArraysRedisMessage)) {
            let children = message.getValue()
            if (let Some(children) <- children) {
                let response = ArrayList<StreamPendingEntry>()
                for (child in children) {
                    response.add(StreamPendingEntryResponseBuilder.INSTANCE.build(child))
                }
                return response
            }
            throw RedisException("Incompatible type, nil arrays is not the expect type")
        } else if (let Some(message) <- (message as ErrorRedisMessage)) {
            throw RedisException(message.getValue())
        }

        throw RedisException("Incompatible type, ${message.getType()} is not the expect type")
    }
}

public class StreamPendingEntryResponseBuilder <: ResponseBuilder<StreamPendingEntry> {
    public static let INSTANCE = StreamPendingEntryResponseBuilder()

    public func build(message: RedisMessage): StreamPendingEntry {
        if (let Some(message) <- (message as ArraysRedisMessage)) {
            let children = message.getValue()
            if (let Some(children) <- children) {
                if (children.size != 4) {
                    throw RedisException(
                        "Incompatible type, wrong size of ArraysRedisMessage, expected 4 but ${children.size}")
                }

                let idMessage = ResponseBuilderHelper.getRedisMessageOrThrow(
                    children.get(0),
                    RedisMessageType.BULK_STRINGS
                )

                let consumerMessage = ResponseBuilderHelper.getRedisMessageOrThrow(
                    children.get(1),
                    RedisMessageType.BULK_STRINGS
                )

                let idleMessage = ResponseBuilderHelper.getRedisMessageOrThrow(
                    children.get(2),
                    RedisMessageType.INTEGERS
                )

                let delMessage = ResponseBuilderHelper.getRedisMessageOrThrow(
                    children.get(3),
                    RedisMessageType.INTEGERS
                )
                return StreamPendingEntry(
                    StreamEntryIDResponseBuilder.INSTANCE.build(idMessage),
                    ResponseBuilderFactory.stringBuilder.build(consumerMessage),
                    ResponseBuilderFactory.integerBuilder.build(idleMessage),
                    ResponseBuilderFactory.integerBuilder.build(delMessage),
                )
            }
            throw RedisException("Incompatible type, nil arrays is not the expect type")
        } else if (let Some(message) <- (message as ErrorRedisMessage)) {
            throw RedisException(message.getValue())
        }

        throw RedisException("Incompatible type, ${message.getType()} is not the expect type")
    }
}

public class StreamPendingSummaryResponseBuilder <: ResponseBuilder<StreamPendingSummary> {
    public static let INSTANCE = StreamPendingSummaryResponseBuilder()

    public func build(message: RedisMessage): StreamPendingSummary {
        if (let Some(message) <- (message as ArraysRedisMessage)) {
            let children = message.getValue()
            if (let Some(children) <- children) {
                if (children.size != 4) {
                    throw RedisException(
                        "Incompatible type, wrong size of ArraysRedisMessage, expected 4 but ${children.size}")
                }

                let totalMessage = ResponseBuilderHelper.getRedisMessageOrThrow(
                    children.get(0),
                    RedisMessageType.INTEGERS
                )

                let minIdMessage = ResponseBuilderHelper.getRedisMessageOrThrow(
                    children.get(1),
                    RedisMessageType.BULK_STRINGS
                )

                let maxIdMessage = ResponseBuilderHelper.getRedisMessageOrThrow(
                    children.get(2),
                    RedisMessageType.BULK_STRINGS
                )

                let mapMessage = ResponseBuilderHelper.getRedisMessageOrThrow(
                    children.get(2),
                    RedisMessageType.ARRAYS
                )
                return StreamPendingSummary(
                    ResponseBuilderFactory.integerBuilder.build(totalMessage),
                    StreamEntryIDResponseBuilder.INSTANCE.build(minIdMessage),
                    StreamEntryIDResponseBuilder.INSTANCE.build(maxIdMessage),
                    ResponseBuilderFactory.stringToIntegerMapBuilder.build(mapMessage)
                )
            }
            throw RedisException("Incompatible type, nil arrays is not the expect type")
        } else if (let Some(message) <- (message as ErrorRedisMessage)) {
            throw RedisException(message.getValue())
        }

        throw RedisException("Incompatible type, ${message.getType()} is not the expect type")
    }
}

public class StreamXreadGroupResponseBuilder <: ResponseBuilder<?ArrayList<(String, ArrayList<StreamEntry>)>> {
    public static let INSTANCE = StreamXreadGroupResponseBuilder()

    public func build(message: RedisMessage): ?ArrayList<(String, ArrayList<StreamEntry>)> {
        if (let Some(message) <- (message as ArraysRedisMessage)) {
            if (message.isNull()) {
                return None
            }

            let response = ArrayList<(String, ArrayList<StreamEntry>)>()
            let children = message.getValue()
            if (let Some(children) <- children) {
                for (child in children) {
                    processChildren(response, ResponseBuilderFactory.listOfKeyValueBuilder.build(child))
                }
            }
            return response
        } else if (let Some(message) <- (message as MapRedisMessage)) {
            if (message.getSize() == 0) {
                return None
            }
            let keyValues = message.getValue()
            let response = ArrayList<(String, ArrayList<StreamEntry>)>()
            processChildren(response, keyValues)
            return response
        } else if (let Some(message) <- (message as ErrorRedisMessage)) {
            throw RedisException(message.getValue())
        }

        throw RedisException("Incompatible type, ${message.getType()} is not the expect type")
    }

    private func processChildren(
        response: ArrayList<(String, ArrayList<StreamEntry>)>,
        keyValues: ArrayList<KeyValueMessagePair>
    ) {
        for (keyValue in keyValues) {
            response.add(
                (ResponseBuilderFactory.stringBuilder.build(keyValue.getKey()),
                    StreamEntryListResponseBuilder.INSTANCE.build(keyValue.getValue())))
        }
    }
}

public class StreamFullInfoResponseBuilder <: ResponseBuilder<StreamFullInfo> {
    public static let INSTANCE = StreamFullInfoResponseBuilder()

    public func build(message: RedisMessage): StreamFullInfo {
        let keyValues = ResponseBuilderFactory.listOfKeyValueBuilder.build(message)
        let map = HashMap<String, Any>()
        for (keyValue in keyValues) {
            let key = ResponseBuilderFactory.stringBuilder.build(keyValue.getKey())
            if (key == StreamFullInfo.LAST_GENERATED_ID) {
                map.add(key, StreamEntryIDResponseBuilder.INSTANCE.build(keyValue.getValue()))
            } else if (key == StreamFullInfo.ENTRIES) {
                map.add(key, StreamEntryListResponseBuilder.INSTANCE.build(keyValue.getValue()))
            } else if (key == StreamFullInfo.GROUPS) {
                map.add(key, StreamGroupFullInfoListResponseBuilder.INSTANCE.build(keyValue.getValue()))
            } else if (key == StreamFullInfo.LENGTH || key == StreamFullInfo.RADIX_TREE_KEYS || key == StreamFullInfo.
                RADIX_TREE_NODES) {
                map.add(key, ResponseBuilderFactory.integerBuilder.build(keyValue.getValue()))
            }
        }
        return StreamFullInfo(map)
    }
}

public class StreamGroupFullInfoListResponseBuilder <: ResponseBuilder<ArrayList<StreamGroupFullInfo>> {
    public static let INSTANCE = StreamGroupFullInfoListResponseBuilder()

    public func build(message: RedisMessage): ArrayList<StreamGroupFullInfo> {
        if (let Some(message) <- (message as ArraysRedisMessage)) {
            let response = ArrayList<StreamGroupFullInfo>()
            if (message.isNull()) {
                return response
            }

            let children = message.getValue()
            if (let Some(children) <- children) {
                for (child in children) {
                    response.add(StreamGroupFullInfoResponseBuilder.INSTANCE.build(child))
                }
                return response
            }
        } else if (let Some(message) <- (message as ErrorRedisMessage)) {
            throw RedisException(message.getValue())
        }

        throw RedisException("Incompatible type, ${message.getType()} is not the expect type")
    }
}

public class StreamGroupFullInfoResponseBuilder <: ResponseBuilder<StreamGroupFullInfo> {
    public static let INSTANCE = StreamGroupFullInfoResponseBuilder()

    public func build(message: RedisMessage): StreamGroupFullInfo {
        let keyValues = ResponseBuilderFactory.listOfKeyValueBuilder.build(message)
        let map = HashMap<String, Any>()
        for (keyValue in keyValues) {
            let key = ResponseBuilderFactory.stringBuilder.build(keyValue.getKey())
            if (key == StreamGroupFullInfo.NAME) {
                map.add(key, ResponseBuilderFactory.stringBuilder.build(keyValue.getValue()))
            } else if (key == StreamGroupFullInfo.LAST_DELIVERED) {
                map.add(key, StreamEntryIDResponseBuilder.INSTANCE.build(keyValue.getValue()))
            } else if (key == StreamGroupFullInfo.CONSUMERS) {
                map.add(key, StreamConsumerFullInfoListResponseBuilder.INSTANCE.build(keyValue.getValue()))
            } else if (key == StreamGroupFullInfo.PEL_COUNT) {
                map.add(key, ResponseBuilderFactory.integerBuilder.build(keyValue.getValue()))
            } else if (key == StreamConsumerFullInfo.PENDING) {
                let value = keyValue.getValue()

                if (let Some(value) <- (value as ArraysRedisMessage)) {
                    let results = ArrayList<ArrayList<Any>>()
                    if (!value.isNull() && value.getSize() > 0) {
                        let children = value.getValue()

                        if (let Some(children) <- children) {
                            for (child in children) {
                                results.add(ResponseBuilderFactory.listOfAnyBuilder.build(child))
                            }
                        }
                    }
                    map.add(key, results)
                }
            }
        }
        return StreamGroupFullInfo(map)
    }
}

public class StreamConsumerFullInfoListResponseBuilder <: ResponseBuilder<ArrayList<StreamConsumerFullInfo>> {
    public static let INSTANCE = StreamConsumerFullInfoListResponseBuilder()

    public func build(message: RedisMessage): ArrayList<StreamConsumerFullInfo> {
        if (let Some(message) <- (message as ArraysRedisMessage)) {
            let response = ArrayList<StreamConsumerFullInfo>()
            if (message.isNull()) {
                return response
            }

            let children = message.getValue()
            if (let Some(children) <- children) {
                for (child in children) {
                    response.add(StreamConsumerFullInfoResponseBuilder.INSTANCE.build(child))
                }
                return response
            }
        } else if (let Some(message) <- (message as ErrorRedisMessage)) {
            throw RedisException(message.getValue())
        }

        throw RedisException("Incompatible type, ${message.getType()} is not the expect type")
    }
}

public class StreamConsumerFullInfoResponseBuilder <: ResponseBuilder<StreamConsumerFullInfo> {
    public static let INSTANCE = StreamConsumerFullInfoResponseBuilder()

    public func build(message: RedisMessage): StreamConsumerFullInfo {
        let keyValues = ResponseBuilderFactory.listOfKeyValueBuilder.build(message)
        let map = HashMap<String, Any>()
        for (keyValue in keyValues) {
            let key = ResponseBuilderFactory.stringBuilder.build(keyValue.getKey())
            if (key == StreamConsumerFullInfo.NAME) {
                map.add(key, ResponseBuilderFactory.stringBuilder.build(keyValue.getValue()))
            } else if (key == StreamConsumerFullInfo.PEL_COUNT || key == StreamConsumerFullInfo.ACTIVE_TIME || key ==
                StreamConsumerFullInfo.SEEN_TIME) {
                map.add(key, ResponseBuilderFactory.integerBuilder.build(keyValue.getValue()))
            } else if (key == StreamConsumerFullInfo.PENDING) {
                let value = keyValue.getValue()

                if (let Some(value) <- (value as ArraysRedisMessage)) {
                    let results = ArrayList<ArrayList<Any>>()
                    if (!value.isNull() && value.getSize() > 0) {
                        let children = value.getValue()

                        if (let Some(children) <- children) {
                            for (child in children) {
                                results.add(ResponseBuilderFactory.listOfAnyBuilder.build(child))
                            }
                        }
                    }
                    map.add(key, results)
                }
            }
        }
        return StreamConsumerFullInfo(map)
    }
}

public class StreamInfoResponseBuilder <: ResponseBuilder<StreamInfo> {
    public static let INSTANCE = StreamInfoResponseBuilder()

    public func build(message: RedisMessage): StreamInfo {
        let keyValues = ResponseBuilderFactory.listOfKeyValueBuilder.build(message)
        let map = HashMap<String, Any>()
        for (keyValue in keyValues) {
            let key = ResponseBuilderFactory.stringBuilder.build(keyValue.getKey())
            if (key == StreamInfo.LAST_GENERATED_ID) {
                map.add(key, StreamEntryIDResponseBuilder.INSTANCE.build(keyValue.getValue()))
            } else if (key == StreamInfo.FIRST_ENTRY || key == StreamInfo.LAST_ENTRY) {
                map.add(key, StreamEntryResponseBuilder.INSTANCE.build(keyValue.getValue()))
            } else if (key == StreamInfo.LENGTH || key == StreamInfo.RADIX_TREE_KEYS || key == StreamInfo.
                RADIX_TREE_NODES || key == StreamInfo.GROUPS) {
                map.add(key, ResponseBuilderFactory.integerBuilder.build(keyValue.getValue()))
            }
        }
        return StreamInfo(map)
    }
}

public class StreamGroupInfoListResponseBuilder <: ResponseBuilder<ArrayList<StreamGroupInfo>> {
    public static let INSTANCE = StreamGroupInfoListResponseBuilder()

    public func build(message: RedisMessage): ArrayList<StreamGroupInfo> {
        if (let Some(message) <- (message as ArraysRedisMessage)) {
            let children = message.getValue()
            let response = ArrayList<StreamGroupInfo>()
            if (let Some(children) <- children) {
                for (child in children) {
                    response.add(StreamGroupInfoResponseBuilder.INSTANCE.build(child))
                }
                return response
            }
            throw RedisException("Incompatible type, nil arrays is not the expect type")
        } else if (let Some(message) <- (message as ErrorRedisMessage)) {
            throw RedisException(message.getValue())
        }

        throw RedisException("Incompatible type, ${message.getType()} is not the expect type")
    }
}

public class StreamGroupInfoResponseBuilder <: ResponseBuilder<StreamGroupInfo> {
    public static let INSTANCE = StreamGroupInfoResponseBuilder()

    public func build(message: RedisMessage): StreamGroupInfo {
        let keyValues = ResponseBuilderFactory.listOfKeyValueBuilder.build(message)
        let map = HashMap<String, Any>()
        for (keyValue in keyValues) {
            let key = ResponseBuilderFactory.stringBuilder.build(keyValue.getKey())
            if (key == StreamGroupInfo.NAME) {
                map.add(key, ResponseBuilderFactory.stringBuilder.build(keyValue.getValue()))
            } else if (key == StreamGroupInfo.LAST_DELIVERED) {
                map.add(key, StreamEntryIDResponseBuilder.INSTANCE.build(keyValue.getValue()))
            } else if (key == StreamGroupInfo.CONSUMERS || key == StreamGroupInfo.PENDING) {
                map.add(key, ResponseBuilderFactory.integerBuilder.build(keyValue.getValue()))
            }
        }
        return StreamGroupInfo(map)
    }
}

public class StreamConsumerInfoListResponseBuilder <: ResponseBuilder<ArrayList<StreamConsumerInfo>> {
    public static let INSTANCE = StreamConsumerInfoListResponseBuilder()

    public func build(message: RedisMessage): ArrayList<StreamConsumerInfo> {
        if (let Some(message) <- (message as ArraysRedisMessage)) {
            let children = message.getValue()
            let response = ArrayList<StreamConsumerInfo>()
            if (let Some(children) <- children) {
                for (child in children) {
                    response.add(StreamConsumerInfoResponseBuilder.INSTANCE.build(child))
                }
                return response
            }
            throw RedisException("Incompatible type, nil arrays is not the expect type")
        } else if (let Some(message) <- (message as ErrorRedisMessage)) {
            throw RedisException(message.getValue())
        }

        throw RedisException("Incompatible type, ${message.getType()} is not the expect type")
    }
}

public class StreamConsumerInfoResponseBuilder <: ResponseBuilder<StreamConsumerInfo> {
    public static let INSTANCE = StreamConsumerInfoResponseBuilder()

    public func build(message: RedisMessage): StreamConsumerInfo {
        let keyValues = ResponseBuilderFactory.listOfKeyValueBuilder.build(message)
        let map = HashMap<String, Any>()
        for (keyValue in keyValues) {
            let key = ResponseBuilderFactory.stringBuilder.build(keyValue.getKey())
            if (key == StreamConsumerInfo.NAME) {
                map.add(key, ResponseBuilderFactory.stringBuilder.build(keyValue.getValue()))
            } else {
                map.add(key, ResponseBuilderFactory.integerBuilder.build(keyValue.getValue()))
            }
        }
        return StreamConsumerInfo(map)
    }
}

public class StreamXautoClaimJustidResponseBuilder <: ResponseBuilder<(StreamEntryID, ArrayList<StreamEntryID>)> {
    public static let INSTANCE = StreamXautoClaimJustidResponseBuilder()

    public func build(message: RedisMessage): (StreamEntryID, ArrayList<StreamEntryID>) {
        if (let Some(message) <- (message as ArraysRedisMessage)) {
            let children = message.getValue()
            if (let Some(children) <- children) {
                if (children.size < 2) {
                    throw RedisException(
                        "Incompatible type, wrong size of ArraysRedisMessage, expected greater than 2 but ${children.size}"
                    )
                }

                let keyStringMessage = ResponseBuilderHelper.getRedisMessageOrThrow(
                    children.get(0),
                    RedisMessageType.BULK_STRINGS
                )

                let streamEntryIdListMessage = ResponseBuilderHelper.getRedisMessageOrThrow(
                    children.get(1),
                    RedisMessageType.ARRAYS
                )

                return (StreamEntryIDResponseBuilder.INSTANCE.build(keyStringMessage),
                    StreamEntryIDListResponseBuilder.INSTANCE.build(streamEntryIdListMessage))
            }
            throw RedisException("Incompatible type, nil arrays is not the expect type")
        } else if (let Some(message) <- (message as ErrorRedisMessage)) {
            throw RedisException(message.getValue())
        }

        throw RedisException("Incompatible type, ${message.getType()} is not the expect type")
    }
}

public class StreamXautoClaimResponseBuilder <: ResponseBuilder<(StreamEntryID, ArrayList<StreamEntry>)> {
    public static let INSTANCE = StreamXautoClaimResponseBuilder()

    public func build(message: RedisMessage): (StreamEntryID, ArrayList<StreamEntry>) {
        if (let Some(message) <- (message as ArraysRedisMessage)) {
            let children = message.getValue()
            if (let Some(children) <- children) {
                if (children.size < 2) {
                    throw RedisException(
                        "Incompatible type, wrong size of ArraysRedisMessage, expected greater than 2 but ${children.size}"
                    )
                }

                let keyStringMessage = ResponseBuilderHelper.getRedisMessageOrThrow(
                    children.get(0),
                    RedisMessageType.BULK_STRINGS
                )

                let streamEntryListMessage = ResponseBuilderHelper.getRedisMessageOrThrow(
                    children.get(1),
                    RedisMessageType.ARRAYS
                )

                return (StreamEntryIDResponseBuilder.INSTANCE.build(keyStringMessage),
                    StreamEntryListResponseBuilder.INSTANCE.build(streamEntryListMessage))
            }
            throw RedisException("Incompatible type, nil arrays is not the expect type")
        } else if (let Some(message) <- (message as ErrorRedisMessage)) {
            throw RedisException(message.getValue())
        }

        throw RedisException("Incompatible type, ${message.getType()} is not the expect type")
    }
}

public class StreamEntryListResponseBuilder <: ResponseBuilder<ArrayList<StreamEntry>> {
    public static let INSTANCE = StreamEntryListResponseBuilder()

    public func build(message: RedisMessage): ArrayList<StreamEntry> {
        if (let Some(message) <- (message as ArraysRedisMessage)) {
            let response = ArrayList<StreamEntry>()
            if (message.isNull()) {
                return response
            }

            let children = message.getValue()
            if (let Some(children) <- children) {
                for (child in children) {
                    response.add(StreamEntryResponseBuilder.INSTANCE.build(child))
                }
                return response
            }
        } else if (let Some(message) <- (message as ErrorRedisMessage)) {
            throw RedisException(message.getValue())
        }

        throw RedisException("Incompatible type, ${message.getType()} is not the expect type")
    }
}

public class StreamEntryIDListResponseBuilder <: ResponseBuilder<ArrayList<StreamEntryID>> {
    public static let INSTANCE = StreamEntryIDListResponseBuilder()

    public func build(message: RedisMessage): ArrayList<StreamEntryID> {
        if (let Some(message) <- (message as ArraysRedisMessage)) {
            let response = ArrayList<StreamEntryID>()
            if (message.isNull()) {
                return response
            }

            let children = message.getValue()
            if (let Some(children) <- children) {
                for (child in children) {
                    response.add(StreamEntryIDResponseBuilder.INSTANCE.build(child))
                }
                return response
            }
        } else if (let Some(message) <- (message as ErrorRedisMessage)) {
            throw RedisException(message.getValue())
        }

        throw RedisException("Incompatible type, ${message.getType()} is not the expect type")
    }
}

public class StreamEntryResponseBuilder <: ResponseBuilder<StreamEntry> {
    public static let INSTANCE = StreamEntryResponseBuilder()

    public func build(message: RedisMessage): StreamEntry {
        if (let Some(message) <- (message as ArraysRedisMessage)) {
            let children = message.getValue()
            if (let Some(children) <- children) {
                if (children.size != 2) {
                    throw RedisException(
                        "Incompatible type, wrong size of ArraysRedisMessage, expected 2 but ${children.size}")
                }

                let keyStringMessage = ResponseBuilderHelper.getRedisMessageOrThrow(
                    children.get(0),
                    RedisMessageType.BULK_STRINGS
                )

                let fieldsMapMessage = ResponseBuilderHelper.getRedisMessageOrThrow(
                    children.get(1),
                    RedisMessageType.MAPS
                )

                return StreamEntry(
                    StreamEntryIDResponseBuilder.INSTANCE.build(keyStringMessage),
                    ResponseBuilderFactory.stringToStringMapBuilder.build(fieldsMapMessage)
                )
            }
            throw RedisException("Incompatible type, nil arrays is not the expect type")
        } else if (let Some(message) <- (message as ErrorRedisMessage)) {
            throw RedisException(message.getValue())
        }

        throw RedisException("Incompatible type, ${message.getType()} is not the expect type")
    }
}

public class NillableStreamEntryIDResponseBuilder <: ResponseBuilder<?StreamEntryID> {
    public static let INSTANCE = NillableStreamEntryIDResponseBuilder()

    public func build(message: RedisMessage): ?StreamEntryID {
        if (let Some(message) <- (message as NullRedisMessage)) {
            return None
        } else if (let Some(message) <- (message as BulkStringRedisMessage)) {
            if (let Some(value) <- message.getStringValue()) {
                return StreamEntryID(value)
            } else {
                return None
            }
        } else if (let Some(message) <- (message as ErrorRedisMessage)) {
            throw RedisException(message.getValue())
        }

        throw RedisException("Incompatible type, ${message.getType()} is not the expect type")
    }
}

public class StreamEntryIDResponseBuilder <: ResponseBuilder<StreamEntryID> {
    public static let INSTANCE = StreamEntryIDResponseBuilder()

    public func build(message: RedisMessage): StreamEntryID {
        let id = ResponseBuilderFactory.stringBuilder.build(message)
        return StreamEntryID(id)
    }
}
