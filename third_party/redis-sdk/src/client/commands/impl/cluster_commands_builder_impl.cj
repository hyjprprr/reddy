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

public class ClusterCommandsBuilderImpl <: ClusterCommandsBuilder {
    public func asking(): ParameterizedRedisCommand<String> {
        let command = ParameterizedRedisCommand(CommandType.ASKING, ResponseBuilderFactory.stringBuilder)
        return command
    }

    public func clusterAddSlots(slots: Array<Int64>): ParameterizedRedisCommand<String> {
        let commandArgs = CommandArgs().add(ClusterKeyWord.ADDSLOTS)
        for (slot in slots) {
            commandArgs.add(slot)
        }
        return ParameterizedRedisCommand<String>(CommandType.CLUSTER, commandArgs, ResponseBuilderFactory.stringBuilder)
    }

    public func clusterAddSlotsRange(ranges: Array<Int64>): ParameterizedRedisCommand<String> {
        let commandArgs = CommandArgs().add(ClusterKeyWord.ADDSLOTSRANGE)
        for (range in ranges) {
            commandArgs.add(range)
        }
        return ParameterizedRedisCommand<String>(CommandType.CLUSTER, commandArgs, ResponseBuilderFactory.stringBuilder)
    }

    public func clusterBumpEpoch(): ParameterizedRedisCommand<String> {
        let commandArgs = CommandArgs().add(ClusterKeyWord.BUMPEPOCH)
        return ParameterizedRedisCommand<String>(CommandType.CLUSTER, commandArgs, ResponseBuilderFactory.stringBuilder)
    }

    public func clusterCountFailureReports(nodeId: String): ParameterizedRedisCommand<Int64> {
        let commandArgs = CommandArgs().add(ClusterKeyWord.COUNT_FAILURE_REPORTS).add(nodeId)
        return ParameterizedRedisCommand<Int64>(
            CommandType.CLUSTER,
            commandArgs,
            ResponseBuilderFactory.integerBuilder
        )
    }

    public func clusterCountKeysInSlot(slot: Int64): ParameterizedRedisCommand<Int64> {
        let commandArgs = CommandArgs().add(ClusterKeyWord.COUNTKEYSINSLOT).add(slot)
        return ParameterizedRedisCommand<Int64>(CommandType.CLUSTER, commandArgs, ResponseBuilderFactory.integerBuilder)
    }

    public func clusterDelSlots(slots: Array<Int64>): ParameterizedRedisCommand<String> {
        let commandArgs = CommandArgs().add(ClusterKeyWord.DELSLOTS)
        for (slot in slots) {
            commandArgs.add(slot)
        }
        return ParameterizedRedisCommand<String>(CommandType.CLUSTER, commandArgs, ResponseBuilderFactory.stringBuilder)
    }

    public func clusterDelSlotsRange(ranges: Array<Int64>): ParameterizedRedisCommand<String> {
        let commandArgs = CommandArgs().add(ClusterKeyWord.DELSLOTSRANGE)
        for (range in ranges) {
            commandArgs.add(range)
        }
        return ParameterizedRedisCommand<String>(CommandType.CLUSTER, commandArgs, ResponseBuilderFactory.stringBuilder)
    }

    public func clusterFailover(): ParameterizedRedisCommand<String> {
        let commandArgs = CommandArgs().add(ClusterKeyWord.FAILOVER)
        return ParameterizedRedisCommand<String>(CommandType.CLUSTER, commandArgs, ResponseBuilderFactory.stringBuilder)
    }

    public func clusterFailover(failoverOption: ClusterFailoverOption): ParameterizedRedisCommand<String> {
        let commandArgs = CommandArgs().add(ClusterKeyWord.FAILOVER)
        return ParameterizedRedisCommand<String>(
            CommandType.CLUSTER,
            commandArgs,
            failoverOption,
            ResponseBuilderFactory.stringBuilder
        )
    }

    public func clusterFlushSlots(): ParameterizedRedisCommand<String> {
        let commandArgs = CommandArgs().add(ClusterKeyWord.FLUSHSLOTS)
        return ParameterizedRedisCommand<String>(CommandType.CLUSTER, commandArgs, ResponseBuilderFactory.stringBuilder)
    }

    public func clusterForget(nodeId: String): ParameterizedRedisCommand<String> {
        let commandArgs = CommandArgs().add(ClusterKeyWord.FORGET).add(nodeId)
        return ParameterizedRedisCommand<String>(CommandType.CLUSTER, commandArgs, ResponseBuilderFactory.stringBuilder)
    }

    public func clusterGetKeysInSlot(slot: Int64, count: Int64): ParameterizedRedisCommand<ArrayList<String>> {
        let commandArgs = CommandArgs().add(ClusterKeyWord.GETKEYSINSLOT).add(slot).add(count)
        return ParameterizedRedisCommand<ArrayList<String>>(
            CommandType.CLUSTER,
            commandArgs,
            ResponseBuilderFactory.listOfStringBuilder
        )
    }

    public func clusterInfo(): ParameterizedRedisCommand<String> {
        let commandArgs = CommandArgs().add(ClusterKeyWord.INFO)
        return ParameterizedRedisCommand<String>(CommandType.CLUSTER, commandArgs, ResponseBuilderFactory.stringBuilder)
    }

    public func clusterKeySlot(key: String): ParameterizedRedisCommand<Int64> {
        let commandArgs = CommandArgs().add(ClusterKeyWord.KEYSLOT).add(key)
        return ParameterizedRedisCommand<Int64>(CommandType.CLUSTER, commandArgs, ResponseBuilderFactory.integerBuilder)
    }

    public func clusterLinks(): ParameterizedRedisCommand<ArrayList<HashMap<String, ?Any>>> {
        let commandArgs = CommandArgs().add(ClusterKeyWord.LINKS)
        return ParameterizedRedisCommand<ArrayList<HashMap<String, ?Any>>>(
            CommandType.CLUSTER,
            commandArgs,
            ClusterLinksResponseBuilder.INSTANCE
        )
    }

    public func clusterMeet(ip: String, port: Int64): ParameterizedRedisCommand<String> {
        let commandArgs = CommandArgs().add(ClusterKeyWord.MEET).add(ip).add(port)
        let command = ParameterizedRedisCommand<String>(
            CommandType.CLUSTER,
            commandArgs,
            ResponseBuilderFactory.stringBuilder
        )
        return command
    }

    public func clusterMyId(): ParameterizedRedisCommand<?String> {
        let commandArgs = CommandArgs().add(ClusterKeyWord.MYID)
        return ParameterizedRedisCommand<?String>(
            CommandType.CLUSTER,
            commandArgs,
            ResponseBuilderFactory.nillableStringBuilder
        )
    }

    public func clusterMyShardId(): ParameterizedRedisCommand<String> {
        let commandArgs = CommandArgs().add(ClusterKeyWord.MYSHARDID)
        return ParameterizedRedisCommand<String>(CommandType.CLUSTER, commandArgs, ResponseBuilderFactory.stringBuilder)
    }

    public func clusterNodes(): ParameterizedRedisCommand<String> {
        let commandArgs = CommandArgs().add(ClusterKeyWord.NODES)
        let command = ParameterizedRedisCommand<String>(
            CommandType.CLUSTER,
            commandArgs,
            ResponseBuilderFactory.stringBuilder
        )
        return command
    }

    public func clusterReplicas(nodeId: String): ParameterizedRedisCommand<ArrayList<String>> {
        let commandArgs = CommandArgs().add(ClusterKeyWord.REPLICAS).add(nodeId)
        return ParameterizedRedisCommand<ArrayList<String>>(
            CommandType.CLUSTER,
            commandArgs,
            ResponseBuilderFactory.listOfStringBuilder
        )
    }

    public func clusterReplicate(nodeId: String): ParameterizedRedisCommand<String> {
        let commandArgs = CommandArgs().add(ClusterKeyWord.REPLICATE).add(nodeId)
        return ParameterizedRedisCommand<String>(CommandType.CLUSTER, commandArgs, ResponseBuilderFactory.stringBuilder)
    }

    public func clusterReset(): ParameterizedRedisCommand<String> {
        let commandArgs = CommandArgs().add(ClusterKeyWord.RESET)
        return ParameterizedRedisCommand<String>(CommandType.CLUSTER, commandArgs, ResponseBuilderFactory.stringBuilder)
    }

    public func clusterReset(resetType: ClusterResetType): ParameterizedRedisCommand<String> {
        let commandArgs = CommandArgs().add(ClusterKeyWord.RESET)
        return ParameterizedRedisCommand<String>(
            CommandType.CLUSTER,
            commandArgs,
            resetType,
            ResponseBuilderFactory.stringBuilder
        )
    }

    public func clusterSaveConfig(): ParameterizedRedisCommand<String> {
        let commandArgs = CommandArgs().add(ClusterKeyWord.SAVECONFIG)
        return ParameterizedRedisCommand<String>(CommandType.CLUSTER, commandArgs, ResponseBuilderFactory.stringBuilder)
    }

    public func clusterSetConfigEpoch(configEpoch: Int64): ParameterizedRedisCommand<String> {
        let commandArgs = CommandArgs().add(ClusterKeyWord.SET_CONFIG_EPOCH).add(configEpoch)
        return ParameterizedRedisCommand<String>(CommandType.CLUSTER, commandArgs, ResponseBuilderFactory.stringBuilder)
    }

    public func clusterSetSlotImporting(slot: Int64, nodeId: String): ParameterizedRedisCommand<String> {
        let commandArgs = CommandArgs().add(ClusterKeyWord.SETSLOT).add(slot).add(ClusterKeyWord.IMPORTING).add(nodeId)
        return ParameterizedRedisCommand<String>(CommandType.CLUSTER, commandArgs, ResponseBuilderFactory.stringBuilder)
    }

    public func clusterSetSlotMigrating(slot: Int64, nodeId: String): ParameterizedRedisCommand<String> {
        let commandArgs = CommandArgs().add(ClusterKeyWord.SETSLOT).add(slot).add(ClusterKeyWord.MIGRATING).add(nodeId)
        return ParameterizedRedisCommand<String>(CommandType.CLUSTER, commandArgs, ResponseBuilderFactory.stringBuilder)
    }

    public func clusterSetSlotNode(slot: Int64, nodeId: String): ParameterizedRedisCommand<String> {
        let commandArgs = CommandArgs().add(ClusterKeyWord.SETSLOT).add(slot).add(ClusterKeyWord.NODE).add(nodeId)
        return ParameterizedRedisCommand<String>(CommandType.CLUSTER, commandArgs, ResponseBuilderFactory.stringBuilder)
    }

    public func clusterSetSlotStable(slot: Int64): ParameterizedRedisCommand<String> {
        let commandArgs = CommandArgs().add(ClusterKeyWord.SETSLOT).add(slot).add(ClusterKeyWord.STABLE)
        return ParameterizedRedisCommand<String>(CommandType.CLUSTER, commandArgs, ResponseBuilderFactory.stringBuilder)
    }

    public func clusterShards(): ParameterizedRedisCommand<ArrayList<ClusterShardInfo>> {
        let commandArgs = CommandArgs().add(ClusterKeyWord.SHARDS)
        return ParameterizedRedisCommand<ArrayList<ClusterShardInfo>>(
            CommandType.CLUSTER,
            commandArgs,
            ListOfClusterShardInfoResponseBuilder.INSTANCE
        )
    }

    public func readonly(): ParameterizedRedisCommand<String> {
        let command = ParameterizedRedisCommand(CommandType.READONLY, ResponseBuilderFactory.stringBuilder)
        return command
    }

    public func readwrite(): ParameterizedRedisCommand<String> {
        let command = ParameterizedRedisCommand(CommandType.READWRITE, ResponseBuilderFactory.stringBuilder)
        return command
    }

    public func clusterSlots(): ParameterizedRedisCommand<ArrayList<Any>> {
        let commandArgs = CommandArgs().add(ClusterKeyWord.SLOTS)
        let command = ParameterizedRedisCommand<ArrayList<Any>>(
            CommandType.CLUSTER,
            commandArgs,
            ResponseBuilderFactory.listOfAnyBuilder
        )
        return command
    }
}

public class ListOfClusterShardInfoResponseBuilder <: ResponseBuilder<ArrayList<ClusterShardInfo>> {
    public static let INSTANCE = ListOfClusterShardInfoResponseBuilder()

    public func build(message: RedisMessage): ArrayList<ClusterShardInfo> {
        if (let Some(message) <- (message as ArraysRedisMessage)) {
            let res = ArrayList<ClusterShardInfo>()
            if (message.isNull()) {
                return res
            }

            let children = message.getValue()
            if (let Some(children) <- children) {
                for (child in children) {
                    res.add(ClusterShardInfoResponseBuilder.INSTANCE.build(child))
                }
            }
            return res
        } else if (let Some(message) <- (message as ErrorRedisMessage)) {
            throw RedisException(message.getValue())
        }
        throw RedisException("Unsupported message type: ${message.getType()}")
    }
}

public class ClusterShardInfoResponseBuilder <: ResponseBuilder<ClusterShardInfo> {
    public static let INSTANCE = ClusterShardInfoResponseBuilder()

    public func build(message: RedisMessage): ClusterShardInfo {
        let keyValueMessages = ResponseBuilderFactory.listOfKeyValueBuilder.build(message)

        let map = HashMap<String, Any>()
        for (keyValue in keyValueMessages) {
            let key = ResponseBuilderFactory.stringBuilder.build(keyValue.getKey())
            if (key == ClusterShardInfo.SLOTS) {
                let slots = buildSlots(keyValue.getValue())
                map.add(key, slots)
            } else if (key == ClusterShardInfo.NODES) {
                let nodes = buildNodes(keyValue.getValue())
                map.add(key, nodes)
            }
        }
        return ClusterShardInfo(map)
    }

    private func buildNodes(message: RedisMessage): ArrayList<ClusterShardNodeInfo> {
        if (let Some(message) <- (message as ArraysRedisMessage)) {
            let nodes = ArrayList<ClusterShardNodeInfo>()
            let children = message.getValue()
            if (let Some(children) <- children) {
                for (child in children) {
                    let map = HashMap<String, Any>()
                    let keyValueMessages = ResponseBuilderFactory.listOfKeyValueBuilder.build(child)
                    for (keyValue in keyValueMessages) {
                        let key = ResponseBuilderFactory.stringBuilder.build(keyValue.getKey())
                        if (key == ClusterShardNodeInfo.ID || key == ClusterShardNodeInfo.ENDPOINT || key ==
                            ClusterShardNodeInfo.IP || key == ClusterShardNodeInfo.HOSTNAME || key ==
                            ClusterShardNodeInfo.ROLE || key == ClusterShardNodeInfo.HEALTH) {
                            map.add(key, ResponseBuilderFactory.stringBuilder.build(keyValue.getValue()))
                        } else if (key == ClusterShardNodeInfo.PORT || key == ClusterShardNodeInfo.TLS_PORT || key ==
                            ClusterShardNodeInfo.REPLICATION_OFFSET) {
                            map.add(key, ResponseBuilderFactory.integerBuilder.build(keyValue.getValue()))
                        }
                    }
                    nodes.add(ClusterShardNodeInfo(map))
                }
            }
            return nodes
        }
        throw RedisException("Unsupported message type: ${message.getType()}")
    }

    private func buildSlots(message: RedisMessage): ArrayList<ArrayList<Int64>> {
        if (let Some(message) <- (message as ArraysRedisMessage)) {
            let slots = ArrayList<ArrayList<Int64>>()
            let children = message.getValue()
            if (let Some(children) <- children) {
                let iterator = children.iterator()
                while (let Some(start) <- iterator.next()) {
                    if (let Some(end) <- iterator.next()) {
                        let slot = ArrayList<Int64>(
                            [
                                IntegerResponseBuilder.INSTANCE.build(start),
                                IntegerResponseBuilder.INSTANCE.build(end)
                            ]
                        )
                        slots.add(slot)
                    }
                }
            }

            return slots
        }
        throw RedisException("Unsupported message type: ${message.getType()}")
    }
}

public class ClusterLinksResponseBuilder <: ResponseBuilder<ArrayList<HashMap<String, ?Any>>> {
    public static let INSTANCE = ClusterLinksResponseBuilder()

    public func build(message: RedisMessage): ArrayList<HashMap<String, ?Any>> {
        if (let Some(message) <- (message as ArraysRedisMessage)) {
            let res = ArrayList<HashMap<String, ?Any>>()
            if (message.isNull()) {
                return res
            }

            let children = message.getValue()
            if (let Some(children) <- children) {
                for (child in children) {
                    res.add(processChildren(child))
                }
            }
            return res
        } else if (let Some(message) <- (message as ErrorRedisMessage)) {
            throw RedisException(message.getValue())
        }
        throw RedisException("Unsupported message type: ${message.getType()}")
    }

    private func processChildren(message: RedisMessage): HashMap<String, ?Any> {
        let res = HashMap<String, ?Any>()
        let keyValueMessages = ResponseBuilderFactory.listOfKeyValueBuilder.build(message)
        for (keyValue in keyValueMessages) {
            res.add(
                ResponseBuilderFactory.stringBuilder.build(keyValue.getKey()),
                ResponseBuilderHelper.unwrapToNillableAnySimpleType(keyValue.getValue())
            )
        }
        return res
    }
}

public class IntegerResponseBuilder <: ResponseBuilder<Int64> {
    public static let INSTANCE = IntegerResponseBuilder()

    public func build(message: RedisMessage): Int64 {
        if (let Some(message) <- (message as IntegerRedisMessage)) {
            return message.getValue()
        } else if (let Some(message) <- (message as BulkStringRedisMessage)) {
            if (let Some(value) <- message.getStringValue()) {
                return Int64.parse(value)
            }
        } else if (let Some(message) <- (message as ErrorRedisMessage)) {
            throw RedisException(message.getValue())
        }
        throw RedisException("Unsupported message type: ${message.getType()}")
    }
}
