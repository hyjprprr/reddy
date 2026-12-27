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

// Two-Dimensional Matrix, allow inner Dimensional to be nillable
type InnerNillable2DMatrix<T> = ArrayList<?ArrayList<T>>

public class InnerNillable2DMatrixBuilder<T> <: ResponseBuilder<InnerNillable2DMatrix<T>> {
    public func build(message: RedisMessage): InnerNillable2DMatrix<T> {
        if (let Some(message) <- (message as ArraysRedisMessage)) {
            let results = InnerNillable2DMatrix<T>()
            if (message.isNull()) {
                return results
            }

            let children = message.getValue()
            if (let Some(children) <- children) {
                MatrixBuilderHelper.process2DMatrixChildren<T>(children, results)
            }

            return results
        } else if (let Some(message) <- (message as ErrorRedisMessage)) {
            throw RedisException(message.getValue())
        }

        throw RedisException("Unsupported message type: ${message.getType()}")
    }
}

public class MatrixBuilderHelper {
    public static func process2DMatrixChildren<T>(children: ArrayList<RedisMessage>, results: InnerNillable2DMatrix<T>) {
        for (child in children) {
            let nillableList: ?ArrayList<T> = MatrixBuilderHelper.unwrapToNillableList<T>(child)
            results.add(nillableList)
        }
    }

    /**
     * 解析为: ?ArrayList<Int64>、?ArrayList<String>、?ArrayList<Float64>
     */
    public static func unwrapToNillableList<T>(redisMessage: RedisMessage): ?ArrayList<T> {
        if (let Some(arrayMessage) <- (redisMessage as ArraysRedisMessage)) {
            if (let Some(v) <- (ArrayList<String>(0) as ArrayList<T>)) {
                return ResponseBuilderFactory.listOfStringBuilder.build(arrayMessage) as ArrayList<T>
            }
            if (let Some(v) <- (ArrayList<Float64>(0) as ArrayList<T>)) {
                return ResponseBuilderFactory.listOfDoubleBuilder.build(arrayMessage) as ArrayList<T>
            }
            if (let Some(v) <- (ArrayList<Int64>(0) as ArrayList<T>)) {
                return ResponseBuilderFactory.listOfIntegerBuilder.build(arrayMessage) as ArrayList<T>
            }
        } else if (let Some(bulkStringMesage) <- (redisMessage as BulkStringRedisMessage)) {
            if (!bulkStringMesage.isNull()) {
                throw RedisException("Incompatible type, expect nil/null BulkString")
            }

            if (let Some(test) <- (ArrayList<String>(0) as ArrayList<T>)) {
                return None<ArrayList<T>>
            } else if (let Some(test) <- (ArrayList<Float64>(0) as ArrayList<T>)) {
                return None<ArrayList<T>>
            } else if (let Some(test) <- (ArrayList<Int64>(0) as ArrayList<T>)) {
                return None<ArrayList<T>>
            }

            throw RedisException("Could not convert a nil/null BulkString to the expected type")
        } else if (let Some(nullMessage) <- (redisMessage as NullRedisMessage)) {
            return None<ArrayList<T>>
        } else if (let Some(errorMesage) <- (redisMessage as ErrorRedisMessage)) {
            throw RedisException(errorMesage.getValue())
        }

        throw RedisException("Incompatible type, ${redisMessage.getType()} is not the expect type")
    }
}
