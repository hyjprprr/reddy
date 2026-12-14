/**
 * Copyright 2024 flipped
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

import stdx.encoding.json.*
import std.ast.*
import std.convert.Formattable

public class JsonRespBuilder <: ResponseBuilder<String> {
    public func build(message: RedisMessage): String {
        var sb = StringBuilder()
        doProcess(message, sb, "")
        var res = sb.toString()
        return res
    }

    // (1) JSON null maps to the bulk string reply.
    // (2) JSON false and true values map to the simple string reply.
    // (3) JSON number maps to the integer reply or bulk string reply, depending on type.
    // (4) JSON string maps to the bulk string reply.
    // (5) JSON array is represented as an array reply in which the first element is the simple string reply [, followed by the array's elements.
    // (6) JSON object is represented as an array reply in which the first element is the simple string reply {.
    //   Each successive entry represents a key-value pair as a two-entry array reply of the bulk string reply.

    public func doProcess(message: RedisMessage, sb: StringBuilder, prefix: String): Unit {
        match (message.getType()) {
            case RedisMessageType.NULLS => sb.append("(nil)\n")
            case RedisMessageType.BOOLEANS =>
                var msgOption = message as BooleanRedisMessage
                if (let Some(msg) <- msgOption) {
                    sb.append("${msg.getValue()}\n")
                }
            case RedisMessageType.INTEGERS =>
                var msgOption = message as IntegerRedisMessage
                if (let Some(msg) <- msgOption) {
                    sb.append("(integer) ${msg.getValue()}\n")
                }
            case RedisMessageType.DOUBLES =>
                var msgOption = message as DoubleRedisMessage
                if (let Some(msg) <- msgOption) {
                    sb.append("\"${msg}\"\n")
                }
            case RedisMessageType.BIG_NUMBERS =>
                var msgOption = message as BigNumberRedisMessage
                if (let Some(msg) <- msgOption) {
                    sb.append("${msg.getValue()}\n")
                }
            case RedisMessageType.SIMPLE_STRINGS =>
                var msgOption = message as StringRedisMessage
                if (let Some(msg) <- msgOption) {
                    sb.append("${msg.getValue()}\n")
                }
            case RedisMessageType.BULK_STRINGS =>
                var msgOption = message as BulkStringRedisMessage
                if (let Some(msg) <- msgOption) {
                    if (let Some(s) <- msg.getStringValue()) {
                        sb.append("\"${s}\"\n")
                    }
                }
            case RedisMessageType.ARRAYS =>
                var msgOption = message as ArraysRedisMessage
                if (let Some(msg) <- msgOption) {
                    if (msg.getSize() <= 0) {
                        sb.append("(empty array)\n")
                    } else {
                        var idexlen = 0
                        var i = msg.getSize()
                        do {
                            idexlen = idexlen + 1
                            i = i / 10
                        } while (i > 0)
                        var t1: Array<Rune> = Array<Rune>(idexlen + 2, repeat: r' ')
                        var _prefixlen = String(t1)
                        var _prefix = "${prefix}${_prefixlen}"
                        var numsep = r')'
                        for (j in 0..msg.getSize()) {
                            var humanIdx = j + 1
                            if (j == 0) {
                                sb.append("${humanIdx.format("${idexlen}")}${numsep} ")
                            } else {
                                sb.append("${prefix}${humanIdx.format("${idexlen}")}${numsep} ")
                            }
                            if (let Some(m) <- msg.getValue()) {
                                doProcess(m[j], sb, _prefix)
                            }
                        }
                    }
                }

            case _ => sb.append("")
        }
    }
}
