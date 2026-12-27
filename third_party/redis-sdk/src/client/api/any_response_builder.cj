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

public class ListOfAnyResponseBuilder <: ResponseBuilder<ArrayList<Any>> {
    public func build(message: RedisMessage): ArrayList<Any> {
        if (let Some(message) <- (message as ArraysRedisMessage)) {
            let results = ArrayList<Any>()
            if (message.isNull() || message.getSize() == 0) {
                return results
            }

            let children = message.getValue()
            if (let Some(children) <- children) {
                processChildren(children, results)
            }

            return results
        } else if (let Some(message) <- (message as SetRedisMessage)) {
            let results = ArrayList<Any>()
            if (message.getSize() == 0) {
                return results
            }

            let children = message.getValue()
            processChildren(children, results)
            return results
        } else if (let Some(message) <- (message as ErrorRedisMessage)) {
            throw RedisException(message.getValue())
        }

        throw RedisException("Unsupported message type: ${message.getType()}")
    }

    public func processChildren(children: ArrayList<RedisMessage>, results: ArrayList<Any>) {
        for (child in children) {
            let anyResult = buildToAny(child)
            results.add(anyResult)
        }
    }

    /**
     * 将RedisMessage解析为任意类型
     */
    public static func buildToAny(redisMessage: RedisMessage): Any {
        if (let Some(integerMessage) <- (redisMessage as IntegerRedisMessage)) {
            return integerMessage.getValue()
        } else if (let Some(stringMessage) <- (redisMessage as StringRedisMessage)) {
            return stringMessage.getValue()
        } else if (let Some(bulkStringMesage) <- (redisMessage as BulkStringRedisMessage)) {
            if (let Some(value) <- bulkStringMesage.getStringValue()) {
                return value
            } else {
                throw RedisException("Null value")
            }
        } else if (let Some(verbatimRedisMessage) <- (redisMessage as VerbatimRedisMessage)) {
            return verbatimRedisMessage.getStringContent()
        } else if (let Some(boolMessage) <- (redisMessage as BooleanRedisMessage)) {
            return boolMessage.getValue()
        } else if (let Some(dobuleMessage) <- (redisMessage as DoubleRedisMessage)) {
            return dobuleMessage.getValue()
        } else if (let Some(bigNumberMessage) <- (redisMessage as BigNumberRedisMessage)) {
            return bigNumberMessage.getValue()
        } else if (let Some(arraysMessage) <- (redisMessage as ArraysRedisMessage)) {
            return ResponseBuilderFactory.listOfAnyBuilder.build(arraysMessage)
        } else if (let Some(mapsMessage) <- (redisMessage as MapRedisMessage)) {
            return ResponseBuilderFactory.mapOfAnyBuilder.build(mapsMessage)
        } else if (let Some(setMessage) <- (redisMessage as SetRedisMessage)) {
            // 将SetRedisMessage也转换为List
            return ResponseBuilderFactory.listOfAnyBuilder.build(setMessage)
        } else if (let Some(nullMesage) <- (redisMessage as NullRedisMessage)) {
            throw RedisException("Null value")
        } else if (let Some(errorMesage) <- (redisMessage as BulkErrorRedisMessage)) {
            throw RedisException(errorMesage.getValue())
        } else if (let Some(errorMesage) <- (redisMessage as ErrorRedisMessage)) {
            throw RedisException(errorMesage.getValue())
        }

        throw RedisException("Incompatible type, ${redisMessage.getType()} is not the expect type")
    }
}

public class ListOfNillableAnyResponseBuilder <: ResponseBuilder<ArrayList<?Any>> {
    public func build(message: RedisMessage): ArrayList<?Any> {
        if (let Some(message) <- (message as ArraysRedisMessage)) {
            let results = ArrayList<?Any>()
            if (message.isNull() || message.getSize() == 0) {
                return results
            }

            let children = message.getValue()
            if (let Some(children) <- children) {
                processChildren(children, results)
            }

            return results
        } else if (let Some(message) <- (message as SetRedisMessage)) {
            let results = ArrayList<?Any>()
            if (message.getSize() == 0) {
                return results
            }

            let children = message.getValue()
            processChildren(children, results)
            return results
        } else if (let Some(message) <- (message as ErrorRedisMessage)) {
            throw RedisException(message.getValue())
        }

        throw RedisException("Unsupported message type: ${message.getType()}")
    }

    public func processChildren(children: ArrayList<RedisMessage>, results: ArrayList<?Any>) {
        for (child in children) {
            let anyResult = buildToNillableAny(child)
            results.add(anyResult)
        }
    }

    /**
     * 将RedisMessage解析为Option<任意类型>
     */
    public static func buildToNillableAny(redisMessage: RedisMessage): ?Any {
        if (let Some(integerMessage) <- (redisMessage as IntegerRedisMessage)) {
            return integerMessage.getValue()
        } else if (let Some(stringMessage) <- (redisMessage as StringRedisMessage)) {
            return stringMessage.getValue()
        } else if (let Some(bulkStringMesage) <- (redisMessage as BulkStringRedisMessage)) {
            if (let Some(value) <- bulkStringMesage.getStringValue()) {
                return value
            } else {
                return None
            }
        } else if (let Some(verbatimRedisMessage) <- (redisMessage as VerbatimRedisMessage)) {
            return verbatimRedisMessage.getStringContent()
        } else if (let Some(boolMessage) <- (redisMessage as BooleanRedisMessage)) {
            return boolMessage.getValue()
        } else if (let Some(dobuleMessage) <- (redisMessage as DoubleRedisMessage)) {
            return dobuleMessage.getValue()
        } else if (let Some(bigNumberMessage) <- (redisMessage as BigNumberRedisMessage)) {
            return bigNumberMessage.getValue()
        } else if (let Some(arraysMessage) <- (redisMessage as ArraysRedisMessage)) {
            return ResponseBuilderFactory.listOfAnyBuilder.build(arraysMessage)
        } else if (let Some(mapsMessage) <- (redisMessage as MapRedisMessage)) {
            return ResponseBuilderFactory.mapOfAnyBuilder.build(mapsMessage)
        } else if (let Some(setMessage) <- (redisMessage as SetRedisMessage)) {
            // 将SetRedisMessage也转换为List
            return ResponseBuilderFactory.listOfAnyBuilder.build(setMessage)
        } else if (let Some(nullMesage) <- (redisMessage as NullRedisMessage)) {
            return None
        } else if (let Some(errorMesage) <- (redisMessage as BulkErrorRedisMessage)) {
            throw RedisException(errorMesage.getValue())
        } else if (let Some(errorMesage) <- (redisMessage as ErrorRedisMessage)) {
            throw RedisException(errorMesage.getValue())
        }

        throw RedisException("Incompatible type, ${redisMessage.getType()} is not the expect type")
    }
}

public class MapOfAnyResponseBuilder <: ResponseBuilder<HashMap<String, Any>> {
    public func build(message: RedisMessage): HashMap<String, Any> {
        let keyValues = ResponseBuilderFactory.listOfKeyValueBuilder.build(message)
        let results = HashMap<String, Any>()
        for (keyValue in keyValues) {
            let key = ResponseBuilderFactory.stringBuilder.build(keyValue.getKey())
            let anyResult = ListOfAnyResponseBuilder.buildToAny(keyValue.getValue())
            results.add(key, anyResult)
        }

        return results
    }
}

public class MapOfNillableAnyResponseBuilder <: ResponseBuilder<HashMap<String, ?Any>> {
    public func build(message: RedisMessage): HashMap<String, ?Any> {
        let keyValues = ResponseBuilderFactory.listOfKeyValueBuilder.build(message)
        let results = HashMap<String, ?Any>()
        for (keyValue in keyValues) {
            let key = ResponseBuilderFactory.stringBuilder.build(keyValue.getKey())
            let anyResult = ListOfNillableAnyResponseBuilder.buildToNillableAny(keyValue.getValue())
            results.add(key, anyResult)
        }

        return results
    }
}
