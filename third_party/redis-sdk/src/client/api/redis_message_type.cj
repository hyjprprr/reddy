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

public enum RedisMessageType <: ToString {
    | SIMPLE_STRINGS
    | SIMPLE_ERRORS
    | INTEGERS
    | BULK_STRINGS
    | ARRAYS
    | NULLS
    | BOOLEANS
    | DOUBLES
    | BIG_NUMBERS
    | BULK_ERRORS
    | VERBATIM_STRINGS
    | MAPS
    | SETS
    | PUSHES

    public func getFirstByte(): Byte {
        match (this) {
            case SIMPLE_STRINGS => b'+'
            case SIMPLE_ERRORS => b'-'
            case INTEGERS => b':'
            case BULK_STRINGS => b'$'
            case ARRAYS => b'*'
            case NULLS => b'_'
            case BOOLEANS => b'#'
            case DOUBLES => b','
            case BIG_NUMBERS => b'('
            case BULK_ERRORS => b'!'
            case VERBATIM_STRINGS => b'='
            case MAPS => b'%'
            case SETS => b'~'
            case PUSHES => b'>'
        }
    }

    public func toString(): String {
        match (this) {
            case SIMPLE_STRINGS => "SIMPLE_STRINGS"
            case SIMPLE_ERRORS => "SIMPLE_ERRORS"
            case INTEGERS => "INTEGERS"
            case BULK_STRINGS => "BULK_STRINGS"
            case ARRAYS => "ARRAYS"
            case NULLS => "NULLS"
            case BOOLEANS => "BOOLEANS"
            case DOUBLES => "DOUBLES"
            case BIG_NUMBERS => "BIG_NUMBERS"
            case BULK_ERRORS => "BULK_ERRORS"
            case VERBATIM_STRINGS => "VERBATIM_STRINGS"
            case MAPS => "MAPS"
            case SETS => "SETS"
            case PUSHES => "PUSHES"
        }
    }

    public static func fromTypeByte(firstByte: Byte): RedisMessageType {
        if (firstByte == b'+') {
            return SIMPLE_STRINGS
        } else if (firstByte == b'-') {
            return SIMPLE_ERRORS
        } else if (firstByte == b':') {
            return INTEGERS
        } else if (firstByte == b'$') {
            return BULK_STRINGS
        } else if (firstByte == b'*') {
            return ARRAYS
        } else if (firstByte == b'_') {
            return NULLS
        } else if (firstByte == b'#') {
            return BOOLEANS
        } else if (firstByte == b',') {
            return DOUBLES
        } else if (firstByte == b'(') {
            return BIG_NUMBERS
        } else if (firstByte == b'!') {
            return BULK_ERRORS
        } else if (firstByte == b'=') {
            return VERBATIM_STRINGS
        } else if (firstByte == b'%') {
            return MAPS
        } else if (firstByte == b'~') {
            return SETS
        } else if (firstByte == b'>') {
            return PUSHES
        }

        throw IllegalArgumentException("Illegal RESP Type: ${firstByte}")
    }
}
