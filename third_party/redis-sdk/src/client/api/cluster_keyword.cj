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

public enum ClusterKeyWord <: ProtocolKeyword {
    | MEET
    | RESET
    | INFO
    | FAILOVER
    | SLOTS
    | NODES
    | REPLICAS
    | SLAVES
    | MYID
    | ADDSLOTS
    | DELSLOTS
    | GETKEYSINSLOT
    | SETSLOT
    | NODE
    | MIGRATING
    | IMPORTING
    | STABLE
    | FORGET
    | FLUSHSLOTS
    | KEYSLOT
    | COUNTKEYSINSLOT
    | SAVECONFIG
    | REPLICATE
    | LINKS
    | ADDSLOTSRANGE
    | DELSLOTSRANGE
    | BUMPEPOCH
    | MYSHARDID
    | SHARDS
    | COUNT_FAILURE_REPORTS
    | SET_CONFIG_EPOCH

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
            case MEET => "MEET"
            case RESET => "RESET"
            case INFO => "INFO"
            case FAILOVER => "FAILOVER"
            case SLOTS => "SLOTS"
            case NODES => "NODES"
            case REPLICAS => "REPLICAS"
            case SLAVES => "SLAVES"
            case MYID => "MYID"
            case ADDSLOTS => "ADDSLOTS"
            case DELSLOTS => "DELSLOTS"
            case GETKEYSINSLOT => "GETKEYSINSLOT"
            case SETSLOT => "SETSLOT"
            case NODE => "NODE"
            case MIGRATING => "MIGRATING"
            case IMPORTING => "IMPORTING"
            case STABLE => "STABLE"
            case FORGET => "FORGET"
            case FLUSHSLOTS => "FLUSHSLOTS"
            case KEYSLOT => "KEYSLOT"
            case COUNTKEYSINSLOT => "COUNTKEYSINSLOT"
            case SAVECONFIG => "SAVECONFIG"
            case REPLICATE => "REPLICATE"
            case LINKS => "LINKS"
            case ADDSLOTSRANGE => "ADDSLOTSRANGE"
            case DELSLOTSRANGE => "DELSLOTSRANGE"
            case BUMPEPOCH => "BUMPEPOCH"
            case MYSHARDID => "MYSHARDID"
            case SHARDS => "SHARDS"
            case COUNT_FAILURE_REPORTS => "COUNT-FAILURE-REPORTS"
            case SET_CONFIG_EPOCH => "SET-CONFIG-EPOCH"
        }
    }
}
