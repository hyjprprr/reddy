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

public class HostAndPort <: Equatable<HostAndPort> & Hashable & Comparable<HostAndPort> & ToString {
    private let hostVal: String

    private let portVal: UInt16

    public HostAndPort(host: String, port: UInt16) {
        this.hostVal = host
        this.portVal = port
    }

    public prop host: String {
        get() {
            return hostVal
        }
    }

    public prop port: UInt16 {
        get() {
            return portVal
        }
    }

    public func toString(): String {
        return host + ":" + port.toString()
    }

    @OverflowWrapping
    public override func hashCode(): Int64 {
        var hashCode = 53 * hostVal.hashCode()
        hashCode = hashCode + portVal.hashCode()
        return hashCode
    }

    public operator override func ==(other: HostAndPort): Bool {
        if (hostVal != other.hostVal) {
            return false
        }

        if (portVal != other.portVal) {
            return false
        }

        return true
    }

    public operator override func !=(other: HostAndPort): Bool {
        if (hostVal != other.hostVal) {
            return true
        }

        if (portVal != other.portVal) {
            return true
        }

        return false
    }

    public operator override func >(other: HostAndPort): Bool {
        let ordering = compare(other)
        match (ordering) {
            case Ordering.GT => return true
            case _ => return false
        }
    }

    public operator override func >=(other: HostAndPort): Bool {
        let ordering = compare(other)
        match (ordering) {
            case Ordering.GT => return true
            case Ordering.EQ => return true
            case _ => return false
        }
    }

    public operator override func <(other: HostAndPort): Bool {
        let ordering = compare(other)
        match (ordering) {
            case Ordering.LT => return true
            case _ => return false
        }
    }

    public operator override func <=(other: HostAndPort): Bool {
        let ordering = compare(other)
        match (ordering) {
            case Ordering.LT => return true
            case Ordering.EQ => return true
            case _ => return false
        }
    }

    public func compare(that: HostAndPort): Ordering {
        if (portVal > that.portVal) {
            return Ordering.GT
        } else if (portVal == that.portVal) {
            return hostVal.compare(that.hostVal)
        } else {
            return Ordering.LT
        }
    }

    public static func toHostAndPort(host: String, port: String) {
        return HostAndPort(host, UInt16.parse(port))
    }

    public static func toHostAndPort(hostAndPortString: String): HostAndPort {
        var colonIndexVal = hostAndPortString.indexOf(":")
        var length = hostAndPortString.size
        if (let Some(colonIndex) <- colonIndexVal) {
            var host = hostAndPortString[0..colonIndex]
            var port = hostAndPortString[colonIndex + 1..length]
            return HostAndPort(host, UInt16.parse(port))
        }
        throw RedisException("Failure to convert ${hostAndPortString} HostAndPort")
    }
}
