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

public enum SentinelKeyWord <: ProtocolKeyword {
    | MYID
    | MASTERS
    | MASTER
    | SENTINELS
    | SLAVES
    | REPLICAS
    | RESET
    | FAILOVER
    | REMOVE
    | SET
    | MONITOR
    | GET_MASTER_ADDR_BY_NAME

    /**
     *
     * @return byte[] encoded representation.
     */
    public func getBytes(): Array<Byte> {
        return name().toArray()
    }

    /**
     *
     * @return name of the command.
     */
    public func name(): String {
        match (this) {
            case MYID => "MYID"
            case MASTERS => "MASTERS"
            case MASTER => "MASTER"
            case SENTINELS => "SENTINELS"
            case SLAVES => "SLAVES"
            case REPLICAS => "REPLICAS"
            case RESET => "RESET"
            case FAILOVER => "FAILOVER"
            case REMOVE => "REMOVE"
            case SET => "SET"
            case MONITOR => "MONITOR"
            // 中划线
            case GET_MASTER_ADDR_BY_NAME => "GET-MASTER-ADDR-BY-NAME"
        }
    }
}
