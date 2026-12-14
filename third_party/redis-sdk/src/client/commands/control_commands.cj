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

package redis_sdk.client.commands

public interface ControlCommands <: AclCommands & ClientCommands {

    /**
     * Provide information on the role of a Redis instance in the context of replication,
     * by returning if the instance is currently a master, slave, or sentinel. The command
     * also returns additional information about the state of the replication
     * (if the role is master or slave) or the list of monitored master names (if the role is sentinel).
     *
     * @return The information on the role of a Redis instance
     */
    func role(): ReplicationRole

    /**
     * Reports about different memory-related issues that the Redis server experiences,
     * and advises about possible remedies.
     */
    func memoryDoctor(): String

    /**
     * Attempts to purge dirty pages so these can be reclaimed by the allocator.
     *
     * @return OK
     */
    func memoryPurge(): String

    /**
     * Returns an Array reply about the memory usage of the server.
     *
     * @return nested list of memory usage metrics and their values
     */
    func memoryStats(): MemoryStat
}

public interface ControlCommandsBuilder {
    func role(): ParameterizedRedisCommand<ReplicationRole>

    func memoryDoctor(): ParameterizedRedisCommand<String>

    func memoryPurge(): ParameterizedRedisCommand<String>

    func memoryStats(): ParameterizedRedisCommand<MemoryStat>
}

public abstract class ReplicationRole <: ToString {
    private let roleName: String

    public init(roleName: String) {
        this.roleName = roleName
    }

    public func getRoleName() {
        return roleName
    }
}

public class MasterRole <: ReplicationRole & ToString {
    private let replicaOffset: Int64

    private let replicas: ArrayList<Replica>

    public init(roleName: String, replicaOffset: Int64, replicas: ArrayList<Replica>) {
        super(roleName)
        this.replicaOffset = replicaOffset
        this.replicas = replicas
    }

    public func getRepicaOffset() {
        return replicaOffset
    }

    public func getReplicas() {
        return replicas
    }

    public func toString() {
        let builder = StringBuilder()
        builder.append("role: ")
        builder.append(getRoleName())
        builder.append("\n")

        builder.append("replicaOffset: ")
        builder.append(replicaOffset)
        builder.append("\n")

        builder.append("replicas: \n")
        if (!replicas.isEmpty()) {
            for (replica in replicas) {
                builder.append(replica.toString())
                builder.append("\n")
            }
        }

        return builder.toString()
    }
}

public class Replica <: ToString {
    private let host: String
    private let port: String
    private let ackOffset: String

    public init(host: String, port: String, ackOffset: String) {
        this.host = host
        this.port = port
        this.ackOffset = ackOffset
    }

    public func getHost() {
        return host
    }

    public func getPort() {
        return port
    }

    public func getAckOffset() {
        return ackOffset
    }

    public func toString() {
        let builder = StringBuilder()
        builder.append("host: ")
        builder.append(host)
        builder.append(", ")

        builder.append("port: ")
        builder.append(port)
        builder.append(", ")

        builder.append("ackOffset: ")
        builder.append(ackOffset)

        return builder.toString()
    }
}

public class SlaveRole <: ReplicationRole & ToString {
    private let host: String
    private let port: Int64
    private let state: String
    private let replicaOffset: Int64

    public init(roleName: String, host: String, port: Int64, state: String, replicaOffset: Int64) {
        super(roleName)
        this.host = host
        this.port = port
        this.state = state
        this.replicaOffset = replicaOffset
    }

    public func getHost() {
        return host
    }

    public func getPort() {
        return port
    }

    public func getState() {
        return state
    }

    public func getRepicaOffset() {
        return replicaOffset
    }

    public func toString() {
        let builder = StringBuilder()
        builder.append("role: ")
        builder.append(getRoleName())
        builder.append("\n")

        builder.append("host: ")
        builder.append(host)
        builder.append("\n")

        builder.append("port: ")
        builder.append(port)
        builder.append("\n")

        builder.append("state: ")
        builder.append(state)
        builder.append("\n")

        builder.append("replicaOffset: ")
        builder.append(replicaOffset)
        builder.append("\n")

        return builder.toString()
    }
}

public class SentinelRole <: ReplicationRole & ToString {
    private let monitorInstances: ArrayList<String>

    public init(roleName: String, monitorInstances: ArrayList<String>) {
        super(roleName)
        this.monitorInstances = monitorInstances
    }

    public func getMonitorInstances() {
        return monitorInstances
    }

    public func toString() {
        let builder = StringBuilder()
        builder.append("role: ")
        builder.append(getRoleName())
        builder.append("\n")

        if (!monitorInstances.isEmpty()) {
            builder.append("monitorInstances: \n")
            for (instance in monitorInstances) {
                builder.append(instance)
                builder.append(", ")
            }
        }
        builder.append("\n")

        return builder.toString()
    }
}

public class DBMemoryStat <: ToString {
    public var dbIndex: Int64 = 0
    public var overheadHashtableMain: Int64 = 0
    public var overheadHashtableExpires: Int64 = 0
    public var overheadHashtableSlotToKeys: Int64 = 0
    public let dbMemoryStat: Map<String, Int64> = HashMap<String, Int64>()

    public func toString() {
        let builder = StringBuilder()
        builder.append("db")
        builder.append(".")
        builder.append(dbIndex)
        builder.append("\n")

        builder.append("\toverhead.hashtable.main")
        builder.append(": ")
        builder.append(overheadHashtableMain)
        builder.append("\n")

        builder.append("\toverhead.hashtable.expires")
        builder.append(": ")
        builder.append(overheadHashtableExpires)
        builder.append("\n")

        builder.append("\toverhead.hashtable.slot-to-keys")
        builder.append(": ")
        builder.append(overheadHashtableSlotToKeys)
        builder.append("\n")

        return builder.toString()
    }
}

public class MemoryStat <: ToString {
    public var peakAllocated: Int64 = 0
    public var totalAllocated: Int64 = 0
    public var startupAllocated: Int64 = 0
    public var replicationBacklog: Int64 = 0
    public var clientsSlaves: Int64 = 0
    public var clientsNormal: Int64 = 0
    public var clusterLinks: Int64 = 0
    public var aofBuffer: Int64 = 0
    public var luaCaches: Int64 = 0
    public var functionsCaches: Int64 = 0
    public var overheadTotal: Int64 = 0
    public let dbMemoryStatList = ArrayList<DBMemoryStat>()
    public var keysCount: Int64 = 0
    public var keysBytesPerKey: Int64 = 0
    public var datasetBytes: Int64 = 0
    public var datasetPercentage: Float64 = 0.0
    public var peakPercentage: Float64 = 0.0
    public var allocatorAllocated: Int64 = 0
    public var allocatorActive: Int64 = 0
    public var allocatorResident: Int64 = 0
    public var allocatorFragmentationRatio: Float64 = 0.0
    public var allocatorFragmentationBytes: Int64 = 0
    public var allocatorRssRatio: Float64 = 0.0
    public var allocatorRssBytes: Int64 = 0
    public var rssOverheadRatio: Float64 = 0.0
    public var rssOverheadBytes: Int64 = 0
    public var fragmentation: Float64 = 0.0
    public var fragmentationBytes: Int64 = 0

    public let memorystat: Map<String, Any> = HashMap<String, Any>()

    public func addDbMemoryStat(dbMemoryStat: DBMemoryStat) {
        dbMemoryStatList.add(dbMemoryStat)
    }

    public func toString() {
        let builder = StringBuilder()
        builder.append("peakAllocated")
        builder.append(": ")
        builder.append(peakAllocated)
        builder.append("\n")

        builder.append("totalAllocated")
        builder.append(": ")
        builder.append(totalAllocated)
        builder.append("\n")

        builder.append("startupAllocated")
        builder.append(": ")
        builder.append(startupAllocated)
        builder.append("\n")

        builder.append("replicationBacklog")
        builder.append(": ")
        builder.append(startupAllocated)
        builder.append("\n")

        builder.append("clientsSlaves")
        builder.append(": ")
        builder.append(clientsSlaves)
        builder.append("\n")

        builder.append("clientsNormal")
        builder.append(": ")
        builder.append(clientsNormal)
        builder.append("\n")

        builder.append("clusterLinks")
        builder.append(": ")
        builder.append(clusterLinks)
        builder.append("\n")

        builder.append("aofBuffer")
        builder.append(": ")
        builder.append(aofBuffer)
        builder.append("\n")

        builder.append("luaCaches")
        builder.append(": ")
        builder.append(luaCaches)
        builder.append("\n")

        builder.append("functionsCaches")
        builder.append(": ")
        builder.append(functionsCaches)
        builder.append("\n")

        builder.append("overheadTotal")
        builder.append(": ")
        builder.append(overheadTotal)
        builder.append("\n")

        if (!dbMemoryStatList.isEmpty()) {
            for (dbMemory in dbMemoryStatList) {
                builder.append(dbMemory.toString())
            }
        }

        builder.append("keysCount")
        builder.append(": ")
        builder.append(keysCount)
        builder.append("\n")

        builder.append("keysBytesPerKey")
        builder.append(": ")
        builder.append(keysBytesPerKey)
        builder.append("\n")

        builder.append("datasetBytes")
        builder.append(": ")
        builder.append(datasetBytes)
        builder.append("\n")

        builder.append("datasetPercentage")
        builder.append(": ")
        builder.append(datasetPercentage)
        builder.append("\n")

        builder.append("peakPercentage")
        builder.append(": ")
        builder.append(peakPercentage)
        builder.append("\n")

        builder.append("allocatorAllocated")
        builder.append(": ")
        builder.append(allocatorAllocated)
        builder.append("\n")

        builder.append("allocatorActive")
        builder.append(": ")
        builder.append(allocatorActive)
        builder.append("\n")

        builder.append("allocatorResident")
        builder.append(": ")
        builder.append(allocatorResident)
        builder.append("\n")

        builder.append("allocatorFragmentationRatio")
        builder.append(": ")
        builder.append(allocatorFragmentationRatio)
        builder.append("\n")

        builder.append("allocatorFragmentationBytes")
        builder.append(": ")
        builder.append(allocatorFragmentationBytes)
        builder.append("\n")

        builder.append("allocatorRssRatio")
        builder.append(": ")
        builder.append(allocatorRssRatio)
        builder.append("\n")

        builder.append("allocatorRssBytes")
        builder.append(": ")
        builder.append(allocatorRssBytes)
        builder.append("\n")

        builder.append("rssOverheadRatio")
        builder.append(": ")
        builder.append(rssOverheadRatio)
        builder.append("\n")

        builder.append("rssOverheadBytes")
        builder.append(": ")
        builder.append(rssOverheadBytes)
        builder.append("\n")

        builder.append("fragmentation")
        builder.append(": ")
        builder.append(fragmentation)
        builder.append("\n")

        builder.append("fragmentationBytes")
        builder.append(": ")
        builder.append(fragmentationBytes)
        builder.append("\n")

        return builder.toString()
    }
}
