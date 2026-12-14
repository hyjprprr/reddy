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

public class RedisCommandBuilder {
    private static let aclCommandsBuilder = AclCommandsBuilderImpl()

    private static let bitMapCommandsBuilder = BitMapCommandsBuilderImpl()

    private static let commandCommandsBuilder = CommandCommandsBuilderImpl()

    private static let clientCommandsBuilder = ClientCommandsBuilderImpl()

    private static let clusterCommandsBuilder = ClusterCommandsBuilderImpl()

    private static let configCommandsBuilder = ConfigCommandsBuilderImpl()

    private static let controlCommandsBuilder = ControlCommandsBuilderImpl()

    private static let dataBaseCommandsBuilder = DataBaseCommandsBuilderImpl()

    private static let functionCommandsBuilder = FunctionCommandsBuilderImpl()

    private static let geospatialCommandsBuilder = GeospatialCommandsBuilderImpl()

    private static let hashCommandsBuilder = HashCommandsBuilderImpl()

    private static let moduleCommandsBuilder = ModuleCommandsBuilderImpl()

    private static let hyperLogLogCommandsBuilderImpl = HyperLogLogCommandsBuilderImpl()

    private static let keyCommandsBuilder = KeyCommandsBuilderImpl()

    private static let listCommandsBuilderImpl = ListCommandsBuilderImpl()

    private static let pubsubCommandsBuilder = PubSubCommandsBuilderImpl()

    private static let scriptCommandsBuilder = ScriptCommandsBuilderImpl()

    private static let sentinelCommandsBuilder = SentinelCommandsBuilderImpl()

    private static let serverCommandsBuilder = ServerCommandsBuilderImpl()

    private static let setCommandsBuilderImpl = SetCommandsBuilderImpl()

    private static let shardPubSubCommandBuilder = ShardPubSubCommandBuilderImpl()

    private static let sortedSetCommandsBuilderImpl = SortedSetCommandsBuilderImpl()

    private static let streamCommandsBuilderImpl = StreamCommandsBuilderImpl()

    private static let stringCommandsBuilder = StringCommandsBuilderImpl()

    private static let transactionCommandsBuilder = TransactionCommandsBuilderImpl()

    private static let jsonCommandsBuilderImpl = JsonCommandsBuilderImpl()

    private static let bloomFilterCommandsBuilderImpl = BloomFilterCommandsBuilderImpl()

    private static let cuckooFilterCommandsBuilderImpl = CuckooFilterCommandsBuilderImpl()

    private static let searchCommandsBuilderImpl = SearchCommandsBuilderImpl()

    private init() {
    }

    public static func aclWhoAmI(): ParameterizedRedisCommand<String> {
        return aclCommandsBuilder.aclWhoAmI()
    }

    public static func aclGenPass(): ParameterizedRedisCommand<String> {
        return aclCommandsBuilder.aclGenPass()
    }

    public static func aclGenPass(bits: Int64): ParameterizedRedisCommand<String> {
        return aclCommandsBuilder.aclGenPass(bits)
    }

    public static func aclList(): ParameterizedRedisCommand<ArrayList<String>> {
        return aclCommandsBuilder.aclList()
    }

    public static func aclUsers(): ParameterizedRedisCommand<ArrayList<String>> {
        return aclCommandsBuilder.aclUsers()
    }

    public static func aclGetUser(name: String): ParameterizedRedisCommand<?HashMap<String, Any>> {
        return aclCommandsBuilder.aclGetUser(name)
    }

    public static func aclSetUser(name: String): ParameterizedRedisCommand<String> {
        return aclCommandsBuilder.aclSetUser(name)
    }

    public static func aclSetUser(name: String, rules: Array<String>): ParameterizedRedisCommand<String> {
        return aclCommandsBuilder.aclSetUser(name, rules)
    }

    public static func aclDelUser(names: Array<String>): ParameterizedRedisCommand<Int64> {
        return aclCommandsBuilder.aclDelUser(names)
    }

    public static func aclCat(): ParameterizedRedisCommand<ArrayList<String>> {
        return aclCommandsBuilder.aclCat()
    }

    public static func aclCat(category: String): ParameterizedRedisCommand<ArrayList<String>> {
        return aclCommandsBuilder.aclCat(category)
    }

    public static func aclLog(): ParameterizedRedisCommand<ArrayList<HashMap<String, Any>>> {
        return aclCommandsBuilder.aclLog()
    }

    public static func aclLog(limit: Int64): ParameterizedRedisCommand<ArrayList<HashMap<String, Any>>> {
        return aclCommandsBuilder.aclLog(limit)
    }

    public static func aclLogReset(): ParameterizedRedisCommand<String> {
        return aclCommandsBuilder.aclLogReset()
    }

    public static func aclLoad(): ParameterizedRedisCommand<String> {
        return aclCommandsBuilder.aclLoad()
    }

    public static func aclSave(): ParameterizedRedisCommand<String> {
        return aclCommandsBuilder.aclSave()
    }

    public static func aclDryRun(username: String, commandName: String, args: Array<String>): ParameterizedRedisCommand<String> {
        return aclCommandsBuilder.aclDryRun(username, commandName, args)
    }

    public static func bitcount(key: String): ParameterizedRedisCommand<Int64> {
        return bitMapCommandsBuilder.bitcount(key)
    }

    public static func bitcount(key: String, start: Int64, end: Int64): ParameterizedRedisCommand<Int64> {
        return bitMapCommandsBuilder.bitcount(key, start, end)
    }

    public static func bitcount(key: String, start: Int64, end: Int64, option: BitCountOption): ParameterizedRedisCommand<Int64> {
        return bitMapCommandsBuilder.bitcount(key, start, end, option)
    }

    public static func bitfield(key: String, arguments: Array<String>): ParameterizedRedisCommand<?ArrayList<Int64>> {
        return bitMapCommandsBuilder.bitfield(key, arguments)
    }

    public static func bitfieldReadonly(key: String, arguments: Array<String>): ParameterizedRedisCommand<ArrayList<Int64>> {
        return bitMapCommandsBuilder.bitfieldReadonly(key, arguments)
    }

    public static func bitop(op: BitOP, destKey: String, srcKeys: Array<String>): ParameterizedRedisCommand<Int64> {
        return bitMapCommandsBuilder.bitop(op, destKey, srcKeys)
    }

    public static func bitpos(key: String, value: Bool): ParameterizedRedisCommand<Int64> {
        return bitMapCommandsBuilder.bitpos(key, value)
    }

    public static func bitpos(key: String, value: Bool, params: BitPosParams): ParameterizedRedisCommand<Int64> {
        return bitMapCommandsBuilder.bitpos(key, value, params)
    }

    public static func getbit(key: String, offset: Int64): ParameterizedRedisCommand<Bool> {
        return bitMapCommandsBuilder.getbit(key, offset)
    }

    public static func setbit(key: String, offset: Int64, value: Bool): ParameterizedRedisCommand<Bool> {
        return bitMapCommandsBuilder.setbit(key, offset, value)
    }

    public static func commandCount(): ParameterizedRedisCommand<Int64> {
        return commandCommandsBuilder.commandCount()
    }

    public static func commandDocs(commands: Array<String>): ParameterizedRedisCommand<HashMap<String, CommandDocument>> {
        return commandCommandsBuilder.commandDocs(commands)
    }

    public static func commandGetKeys(command: Array<String>): ParameterizedRedisCommand<ArrayList<String>> {
        return commandCommandsBuilder.commandGetKeys(command)
    }

    public static func commandGetKeysAndFlags(command: Array<String>): ParameterizedRedisCommand<ArrayList<(String, 
        ArrayList<String>)>> {
        return commandCommandsBuilder.commandGetKeysAndFlags(command)
    }

    public static func commandInfo(commands: Array<String>): ParameterizedRedisCommand<HashMap<String, CommandInfo>> {
        return commandCommandsBuilder.commandInfo(commands)
    }

    public static func commandList(): ParameterizedRedisCommand<ArrayList<String>> {
        return commandCommandsBuilder.commandList()
    }

    public static func commandListFilterBy(filterByParams: CommandListFilterByParams): ParameterizedRedisCommand<ArrayList<String>> {
        return commandCommandsBuilder.commandListFilterBy(filterByParams)
    }

    public static func clientKill(ipPort: String): ParameterizedRedisCommand<String> {
        return clientCommandsBuilder.clientKill(ipPort)
    }

    public static func clientKill(ip: String, port: Int64): ParameterizedRedisCommand<String> {
        return clientCommandsBuilder.clientKill(ip, port)
    }

    public static func clientKill(params: ClientKillParams): ParameterizedRedisCommand<Int64> {
        return clientCommandsBuilder.clientKill(params)
    }

    public static func clientGetname(): ParameterizedRedisCommand<?String> {
        return clientCommandsBuilder.clientGetname()
    }

    public static func clientList(): ParameterizedRedisCommand<String> {
        return clientCommandsBuilder.clientList()
    }

    public static func clientList(clientType: ClientType): ParameterizedRedisCommand<String> {
        return clientCommandsBuilder.clientList(clientType)
    }

    public static func clientList(clientIds: Array<Int64>): ParameterizedRedisCommand<String> {
        return clientCommandsBuilder.clientList(clientIds)
    }

    public static func clientInfo(): ParameterizedRedisCommand<String> {
        return clientCommandsBuilder.clientInfo()
    }

    public static func clientSetInfo(attr: ClientAttributeOption, value: String): ParameterizedRedisCommand<String> {
        return clientCommandsBuilder.clientSetInfo(attr, value)
    }

    public static func clientSetname(name: String): ParameterizedRedisCommand<String> {
        return clientCommandsBuilder.clientSetname(name)
    }

    public static func clientId(): ParameterizedRedisCommand<Int64> {
        return clientCommandsBuilder.clientId()
    }

    public static func clientUnblock(clientId: Int64): ParameterizedRedisCommand<Int64> {
        return clientCommandsBuilder.clientUnblock(clientId)
    }

    public static func clientUnblock(clientId: Int64, unblockType: UnblockType): ParameterizedRedisCommand<Int64> {
        return clientCommandsBuilder.clientUnblock(clientId, unblockType)
    }

    public static func clientPause(timeout: Int64): ParameterizedRedisCommand<String> {
        return clientCommandsBuilder.clientPause(timeout)
    }

    public static func clientPause(timeout: Int64, mode: ClientPauseMode): ParameterizedRedisCommand<String> {
        return clientCommandsBuilder.clientPause(timeout, mode)
    }

    public static func clientUnpause(): ParameterizedRedisCommand<String> {
        return clientCommandsBuilder.clientUnpause()
    }

    public static func clientNoEvictOn(): ParameterizedRedisCommand<String> {
        return clientCommandsBuilder.clientNoEvictOn()
    }

    public static func clientNoEvictOff(): ParameterizedRedisCommand<String> {
        return clientCommandsBuilder.clientNoEvictOff()
    }

    public static func clientNoTouchOn(): ParameterizedRedisCommand<String> {
        return clientCommandsBuilder.clientNoTouchOn()
    }

    public static func clientNoTouchOff(): ParameterizedRedisCommand<String> {
        return clientCommandsBuilder.clientNoTouchOff()
    }

    public static func asking(): ParameterizedRedisCommand<String> {
        return clusterCommandsBuilder.asking()
    }

    public static func clusterAddSlots(slots: Array<Int64>): ParameterizedRedisCommand<String> {
        return clusterCommandsBuilder.clusterAddSlots(slots)
    }

    public static func clusterAddSlotsRange(ranges: Array<Int64>): ParameterizedRedisCommand<String> {
        return clusterCommandsBuilder.clusterAddSlotsRange(ranges)
    }

    public static func clusterBumpEpoch(): ParameterizedRedisCommand<String> {
        return clusterCommandsBuilder.clusterBumpEpoch()
    }

    public static func clusterCountFailureReports(nodeId: String): ParameterizedRedisCommand<Int64> {
        return clusterCommandsBuilder.clusterCountFailureReports(nodeId)
    }

    public static func clusterCountKeysInSlot(slot: Int64): ParameterizedRedisCommand<Int64> {
        return clusterCommandsBuilder.clusterCountKeysInSlot(slot)
    }

    public static func clusterDelSlots(slots: Array<Int64>): ParameterizedRedisCommand<String> {
        return clusterCommandsBuilder.clusterDelSlots(slots)
    }

    public static func clusterDelSlotsRange(ranges: Array<Int64>): ParameterizedRedisCommand<String> {
        return clusterCommandsBuilder.clusterDelSlotsRange(ranges)
    }

    public static func clusterFailover(): ParameterizedRedisCommand<String> {
        return clusterCommandsBuilder.clusterFailover()
    }

    public static func clusterFailover(failoverOption: ClusterFailoverOption): ParameterizedRedisCommand<String> {
        return clusterCommandsBuilder.clusterFailover(failoverOption)
    }

    public static func clusterFlushSlots(): ParameterizedRedisCommand<String> {
        return clusterCommandsBuilder.clusterFlushSlots()
    }

    public static func clusterForget(nodeId: String): ParameterizedRedisCommand<String> {
        return clusterCommandsBuilder.clusterForget(nodeId)
    }

    public static func clusterGetKeysInSlot(slot: Int64, count: Int64): ParameterizedRedisCommand<ArrayList<String>> {
        return clusterCommandsBuilder.clusterGetKeysInSlot(slot, count)
    }

    public static func clusterInfo(): ParameterizedRedisCommand<String> {
        return clusterCommandsBuilder.clusterInfo()
    }

    public static func clusterKeySlot(key: String): ParameterizedRedisCommand<Int64> {
        return clusterCommandsBuilder.clusterKeySlot(key)
    }

    public static func clusterLinks(): ParameterizedRedisCommand<ArrayList<HashMap<String, ?Any>>> {
        return clusterCommandsBuilder.clusterLinks()
    }

    public static func clusterMeet(ip: String, port: Int64): ParameterizedRedisCommand<String> {
        return clusterCommandsBuilder.clusterMeet(ip, port)
    }

    public static func clusterMyId(): ParameterizedRedisCommand<?String> {
        return clusterCommandsBuilder.clusterMyId()
    }

    public static func clusterMyShardId(): ParameterizedRedisCommand<String> {
        return clusterCommandsBuilder.clusterMyShardId()
    }

    public static func clusterNodes(): ParameterizedRedisCommand<String> {
        return clusterCommandsBuilder.clusterNodes()
    }

    public static func clusterReplicas(nodeId: String): ParameterizedRedisCommand<ArrayList<String>> {
        return clusterCommandsBuilder.clusterReplicas(nodeId)
    }

    public static func clusterReplicate(nodeId: String): ParameterizedRedisCommand<String> {
        return clusterCommandsBuilder.clusterReplicate(nodeId)
    }

    public static func clusterReset(): ParameterizedRedisCommand<String> {
        return clusterCommandsBuilder.clusterReset()
    }

    public static func clusterReset(resetType: ClusterResetType): ParameterizedRedisCommand<String> {
        return clusterCommandsBuilder.clusterReset(resetType)
    }

    public static func clusterSaveConfig(): ParameterizedRedisCommand<String> {
        return clusterCommandsBuilder.clusterSaveConfig()
    }

    public static func clusterSetConfigEpoch(configEpoch: Int64): ParameterizedRedisCommand<String> {
        return clusterCommandsBuilder.clusterSetConfigEpoch(configEpoch)
    }

    public static func clusterSetSlotImporting(slot: Int64, nodeId: String): ParameterizedRedisCommand<String> {
        return clusterCommandsBuilder.clusterSetSlotImporting(slot, nodeId)
    }

    public static func clusterSetSlotMigrating(slot: Int64, nodeId: String): ParameterizedRedisCommand<String> {
        return clusterCommandsBuilder.clusterSetSlotMigrating(slot, nodeId)
    }

    public static func clusterSetSlotNode(slot: Int64, nodeId: String): ParameterizedRedisCommand<String> {
        return clusterCommandsBuilder.clusterSetSlotNode(slot, nodeId)
    }

    public static func clusterSetSlotStable(slot: Int64): ParameterizedRedisCommand<String> {
        return clusterCommandsBuilder.clusterSetSlotStable(slot)
    }

    public static func clusterShards(): ParameterizedRedisCommand<ArrayList<ClusterShardInfo>> {
        return clusterCommandsBuilder.clusterShards()
    }

    public static func readonly(): ParameterizedRedisCommand<String> {
        return clusterCommandsBuilder.readonly()
    }

    public static func readwrite(): ParameterizedRedisCommand<String> {
        return clusterCommandsBuilder.readwrite()
    }

    public static func clusterSlots(): ParameterizedRedisCommand<ArrayList<Any>> {
        return clusterCommandsBuilder.clusterSlots()
    }

    public static func configGet(patterns: Array<String>): ParameterizedRedisCommand<HashMap<String, String>> {
        return configCommandsBuilder.configGet(patterns)
    }

    public static func configSet(parameter: String, value: String): ParameterizedRedisCommand<String> {
        return configCommandsBuilder.configSet(parameter, value)
    }

    public static func configSet(parameterValues: Array<String>): ParameterizedRedisCommand<String> {
        return configCommandsBuilder.configSet(parameterValues)
    }

    public static func configSet(parameterValues: Map<String, String>): ParameterizedRedisCommand<String> {
        return configCommandsBuilder.configSet(parameterValues)
    }

    public static func configResetStat(): ParameterizedRedisCommand<String> {
        return configCommandsBuilder.configResetStat()
    }

    public static func configRewrite(): ParameterizedRedisCommand<String> {
        return configCommandsBuilder.configRewrite()
    }

    public static func role(): ParameterizedRedisCommand<ReplicationRole> {
        return controlCommandsBuilder.role()
    }

    public static func objectRefcount(key: String): ParameterizedRedisCommand<?Int64> {
        return keyCommandsBuilder.objectRefcount(key)
    }

    public static func objectEncoding(key: String): ParameterizedRedisCommand<?String> {
        return keyCommandsBuilder.objectEncoding(key)
    }

    public static func objectIdletime(key: String): ParameterizedRedisCommand<?Int64> {
        return keyCommandsBuilder.objectIdletime(key)
    }

    public static func objectFreq(key: String): ParameterizedRedisCommand<?Int64> {
        return keyCommandsBuilder.objectFreq(key)
    }

    public static func memoryDoctor(): ParameterizedRedisCommand<String> {
        return controlCommandsBuilder.memoryDoctor()
    }

    public static func memoryUsage(key: String): ParameterizedRedisCommand<?Int64> {
        return keyCommandsBuilder.memoryUsage(key)
    }

    public static func memoryUsage(key: String, samples: Int64): ParameterizedRedisCommand<?Int64> {
        return keyCommandsBuilder.memoryUsage(key, samples)
    }

    public static func memoryPurge(): ParameterizedRedisCommand<String> {
        return controlCommandsBuilder.memoryPurge()
    }

    public static func memoryStats(): ParameterizedRedisCommand<MemoryStat> {
        return controlCommandsBuilder.memoryStats()
    }

    public static func select(index: Int64): ParameterizedRedisCommand<String> {
        return dataBaseCommandsBuilder.select(index)
    }

    public static func dbSize(): ParameterizedRedisCommand<Int64> {
        return dataBaseCommandsBuilder.dbSize()
    }

    public static func flushDB(): ParameterizedRedisCommand<String> {
        return dataBaseCommandsBuilder.flushDB()
    }

    public static func flushDB(flushMode: FlushMode): ParameterizedRedisCommand<String> {
        return dataBaseCommandsBuilder.flushDB(flushMode)
    }

    public static func flushAll(): ParameterizedRedisCommand<String> {
        return dataBaseCommandsBuilder.flushAll()
    }

    public static func flushAll(flushMode: FlushMode): ParameterizedRedisCommand<String> {
        return dataBaseCommandsBuilder.flushAll(flushMode)
    }

    public static func swapDB(index1: Int64, index2: Int64): ParameterizedRedisCommand<String> {
        return dataBaseCommandsBuilder.swapDB(index1, index2)
    }

    public static func fcall(name: String, keys: ArrayList<String>, args: ArrayList<String>): ParameterizedRedisCommand<?Any> {
        return functionCommandsBuilder.fcall(name, keys, args)
    }

    public static func fcallReadonly(name: String, keys: ArrayList<String>, args: ArrayList<String>): ParameterizedRedisCommand<?Any> {
        return functionCommandsBuilder.fcallReadonly(name, keys, args)
    }

    public static func functionDelete(libraryName: String): ParameterizedRedisCommand<String> {
        return functionCommandsBuilder.functionDelete(libraryName)
    }

    public static func functionDump(): ParameterizedRedisCommand<Array<Byte>> {
        return functionCommandsBuilder.functionDump()
    }

    public static func functionFlush(): ParameterizedRedisCommand<String> {
        return functionCommandsBuilder.functionFlush()
    }

    public static func functionFlush(flushMode: FlushMode): ParameterizedRedisCommand<String> {
        return functionCommandsBuilder.functionFlush(flushMode)
    }

    public static func functionKill(): ParameterizedRedisCommand<String> {
        return functionCommandsBuilder.functionKill()
    }

    public static func functionList(): ParameterizedRedisCommand<ArrayList<LibraryInfo>> {
        return functionCommandsBuilder.functionList()
    }

    public static func functionList(libraryNamePattern: String): ParameterizedRedisCommand<ArrayList<LibraryInfo>> {
        return functionCommandsBuilder.functionList(libraryNamePattern)
    }

    public static func functionListWithCode(): ParameterizedRedisCommand<ArrayList<LibraryInfo>> {
        return functionCommandsBuilder.functionListWithCode()
    }

    public static func functionListWithCode(libraryNamePattern: String): ParameterizedRedisCommand<ArrayList<LibraryInfo>> {
        return functionCommandsBuilder.functionListWithCode(libraryNamePattern)
    }

    public static func functionLoad(functionCode: String): ParameterizedRedisCommand<String> {
        return functionCommandsBuilder.functionLoad(functionCode)
    }

    public static func functionLoadReplace(functionCode: String): ParameterizedRedisCommand<String> {
        return functionCommandsBuilder.functionLoadReplace(functionCode)
    }

    public static func functionRestore(serializedValue: Array<Byte>): ParameterizedRedisCommand<String> {
        return functionCommandsBuilder.functionRestore(serializedValue)
    }

    public static func functionRestore(serializedValue: Array<Byte>, policy: FunctionRestorePolicy): ParameterizedRedisCommand<String> {
        return functionCommandsBuilder.functionRestore(serializedValue, policy)
    }

    public static func functionStats(): ParameterizedRedisCommand<FunctionStats> {
        return functionCommandsBuilder.functionStats()
    }

    public static func moduleLoad(path: String): ParameterizedRedisCommand<String> {
        return moduleCommandsBuilder.moduleLoad(path)
    }

    public static func moduleLoad(path: String, args: Array<String>): ParameterizedRedisCommand<String> {
        return moduleCommandsBuilder.moduleLoad(path, args)
    }

    public static func moduleLoadEx(path: String, params: ModuleLoadExParams): ParameterizedRedisCommand<String> {
        return moduleCommandsBuilder.moduleLoadEx(path, params)
    }

    public static func moduleUnload(name: String): ParameterizedRedisCommand<String> {
        return moduleCommandsBuilder.moduleLoad(name)
    }

    public static func moduleList(): ParameterizedRedisCommand<ArrayList<Module>> {
        return moduleCommandsBuilder.moduleList()
    }

    public static func geoadd(key: String, memberCoordinateMap: Map<String, GeoCoordinate>, params: GeoAddParams): ParameterizedRedisCommand<Int64> {
        return geospatialCommandsBuilder.geoadd(key, memberCoordinateMap, params)
    }

    public static func geoadd(key: String, longitude: Float64, latitude: Float64, member: String): ParameterizedRedisCommand<Int64> {
        return geospatialCommandsBuilder.geoadd(key, longitude, latitude, member)
    }

    public static func geoadd(key: String, memberCoordinateMap: Map<String, GeoCoordinate>): ParameterizedRedisCommand<Int64> {
        return geospatialCommandsBuilder.geoadd(key, memberCoordinateMap)
    }

    public static func geodist(key: String, member1: String, member2: String, unit: GeoUnit): ParameterizedRedisCommand<?Float64> {
        return geospatialCommandsBuilder.geodist(key, member1, member2, unit)
    }

    public static func geodist(key: String, member1: String, member2: String): ParameterizedRedisCommand<?Float64> {
        return geospatialCommandsBuilder.geodist(key, member1, member2)
    }

    public static func geohash(key: String, members: Array<String>): ParameterizedRedisCommand<ArrayList<?String>> {
        return geospatialCommandsBuilder.geohash(key, members)
    }

    public static func geopos(key: String, members: Array<String>): ParameterizedRedisCommand<ArrayList<?GeoCoordinate>> {
        return geospatialCommandsBuilder.geopos(key, members)
    }

    public static func georadius(
        key: String,
        longitude: Float64,
        latitude: Float64,
        radius: Float64,
        unit: GeoUnit,
        params: GeoRadiusParam
    ): ParameterizedRedisCommand<ArrayList<GeoRadiusResponse>> {
        return geospatialCommandsBuilder.georadius(key, longitude, latitude, radius, unit, params)
    }

    public static func georadius(
        key: String,
        longitude: Float64,
        latitude: Float64,
        radius: Float64,
        unit: GeoUnit
    ): ParameterizedRedisCommand<ArrayList<GeoRadiusResponse>> {
        return geospatialCommandsBuilder.georadius(key, longitude, latitude, radius, unit)
    }

    public static func georadiusStore(
        key: String,
        longitude: Float64,
        latitude: Float64,
        radius: Float64,
        unit: GeoUnit,
        store: GeoRadiusStoreParam,
        params: GeoRadiusParam
    ): ParameterizedRedisCommand<Int64> {
        return geospatialCommandsBuilder.georadiusStore(
            key,
            longitude,
            latitude,
            radius,
            unit,
            store,
            params
        )
    }

    public static func georadiusStore(
        key: String,
        longitude: Float64,
        latitude: Float64,
        radius: Float64,
        unit: GeoUnit,
        store: GeoRadiusStoreParam
    ): ParameterizedRedisCommand<Int64> {
        return geospatialCommandsBuilder.georadiusStore(
            key,
            longitude,
            latitude,
            radius,
            unit,
            store
        )
    }

    public static func georadiusReadonly(
        key: String,
        longitude: Float64,
        latitude: Float64,
        radius: Float64,
        unit: GeoUnit,
        params: GeoRadiusParam
    ): ParameterizedRedisCommand<ArrayList<GeoRadiusResponse>> {
        return geospatialCommandsBuilder.georadiusReadonly(key, longitude, latitude, radius, unit, params)
    }

    public static func georadiusReadonly(
        key: String,
        longitude: Float64,
        latitude: Float64,
        radius: Float64,
        unit: GeoUnit
    ): ParameterizedRedisCommand<ArrayList<GeoRadiusResponse>> {
        return geospatialCommandsBuilder.georadiusReadonly(key, longitude, latitude, radius, unit)
    }

    public static func georadiusByMember(
        key: String,
        member: String,
        radius: Float64,
        unit: GeoUnit,
        params: GeoRadiusParam
    ): ParameterizedRedisCommand<ArrayList<GeoRadiusResponse>> {
        return geospatialCommandsBuilder.georadiusByMember(key, member, radius, unit, params)
    }

    public static func georadiusByMember(
        key: String,
        member: String,
        radius: Float64,
        unit: GeoUnit
    ): ParameterizedRedisCommand<ArrayList<GeoRadiusResponse>> {
        return geospatialCommandsBuilder.georadiusByMember(key, member, radius, unit)
    }

    public static func georadiusByMemberStore(
        key: String,
        member: String,
        radius: Float64,
        unit: GeoUnit,
        store: GeoRadiusStoreParam,
        params: GeoRadiusParam
    ): ParameterizedRedisCommand<Int64> {
        return geospatialCommandsBuilder.georadiusByMemberStore(key, member, radius, unit, store, params)
    }

    public static func georadiusByMemberStore(
        key: String,
        member: String,
        radius: Float64,
        unit: GeoUnit,
        store: GeoRadiusStoreParam
    ): ParameterizedRedisCommand<Int64> {
        return geospatialCommandsBuilder.georadiusByMemberStore(key, member, radius, unit, store)
    }

    public static func georadiusByMemberReadonly(
        key: String,
        member: String,
        radius: Float64,
        unit: GeoUnit,
        params: GeoRadiusParam
    ): ParameterizedRedisCommand<ArrayList<GeoRadiusResponse>> {
        return geospatialCommandsBuilder.georadiusByMemberReadonly(key, member, radius, unit, params)
    }

    public static func georadiusByMemberReadonly(
        key: String,
        member: String,
        radius: Float64,
        unit: GeoUnit
    ): ParameterizedRedisCommand<ArrayList<GeoRadiusResponse>> {
        return geospatialCommandsBuilder.georadiusByMemberReadonly(key, member, radius, unit)
    }

    public static func geosearch(key: String, member: String, radius: Float64, unit: GeoUnit): ParameterizedRedisCommand<ArrayList<GeoRadiusResponse>> {
        return geospatialCommandsBuilder.geosearch(key, member, radius, unit)
    }

    public static func geosearch(key: String, coord: GeoCoordinate, radius: Float64, unit: GeoUnit): ParameterizedRedisCommand<ArrayList<GeoRadiusResponse>> {
        return geospatialCommandsBuilder.geosearch(key, coord, radius, unit)
    }

    public static func geosearch(key: String, member: String, width: Float64, height: Float64, unit: GeoUnit): ParameterizedRedisCommand<ArrayList<GeoRadiusResponse>> {
        return geospatialCommandsBuilder.geosearch(key, member, width, height, unit)
    }

    public static func geosearch(key: String, coord: GeoCoordinate, width: Float64, height: Float64, unit: GeoUnit): ParameterizedRedisCommand<ArrayList<GeoRadiusResponse>> {
        return geospatialCommandsBuilder.geosearch(key, coord, width, height, unit)
    }

    public static func geosearch(key: String, params: GeoSearchParam): ParameterizedRedisCommand<ArrayList<GeoRadiusResponse>> {
        return geospatialCommandsBuilder.geosearch(key, params)
    }

    public static func geosearchStore(dest: String, src: String, member: String, radius: Float64, unit: GeoUnit): ParameterizedRedisCommand<Int64> {
        return geospatialCommandsBuilder.geosearchStore(dest, src, member, radius, unit)
    }

    public static func geosearchStore(
        dest: String,
        src: String,
        coord: GeoCoordinate,
        radius: Float64,
        unit: GeoUnit
    ): ParameterizedRedisCommand<Int64> {
        return geospatialCommandsBuilder.geosearchStore(dest, src, coord, radius, unit)
    }

    public static func geosearchStore(
        dest: String,
        src: String,
        member: String,
        width: Float64,
        height: Float64,
        unit: GeoUnit
    ): ParameterizedRedisCommand<Int64> {
        return geospatialCommandsBuilder.geosearchStore(dest, src, member, width, height, unit)
    }

    public static func geosearchStore(
        dest: String,
        src: String,
        coord: GeoCoordinate,
        width: Float64,
        height: Float64,
        unit: GeoUnit
    ): ParameterizedRedisCommand<Int64> {
        return geospatialCommandsBuilder.geosearchStore(dest, src, coord, width, height, unit)
    }

    public static func geosearchStore(dest: String, src: String, params: GeoSearchParam): ParameterizedRedisCommand<Int64> {
        return geospatialCommandsBuilder.geosearchStore(dest, src, params)
    }

    public static func geosearchStoreStoreDist(dest: String, src: String, params: GeoSearchParam): ParameterizedRedisCommand<Int64> {
        return geospatialCommandsBuilder.geosearchStoreStoreDist(dest, src, params)
    }

    public static func hset(key: String, field: String, value: String): ParameterizedRedisCommand<Int64> {
        return hashCommandsBuilder.hset(key, field, value)
    }

    public static func hset(key: String, hash: Map<String, String>): ParameterizedRedisCommand<Int64> {
        return hashCommandsBuilder.hset(key, hash)
    }

    public static func hget(key: String, field: String): ParameterizedRedisCommand<?String> {
        return hashCommandsBuilder.hget(key, field)
    }

    public static func hsetnx(key: String, field: String, value: String): ParameterizedRedisCommand<Int64> {
        return hashCommandsBuilder.hsetnx(key, field, value)
    }

    public static func hmset(key: String, hash: Map<String, String>): ParameterizedRedisCommand<String> {
        return hashCommandsBuilder.hmset(key, hash)
    }

    public static func hmget(key: String, fields: Array<String>): ParameterizedRedisCommand<ArrayList<?String>> {
        return hashCommandsBuilder.hmget(key, fields)
    }

    public static func hincrBy(key: String, field: String, value: Int64): ParameterizedRedisCommand<Int64> {
        return hashCommandsBuilder.hincrBy(key, field, value)
    }

    public static func hincrByFloat(key: String, field: String, value: Float64): ParameterizedRedisCommand<Float64> {
        return hashCommandsBuilder.hincrByFloat(key, field, value)
    }

    public static func hexists(key: String, field: String): ParameterizedRedisCommand<Bool> {
        return hashCommandsBuilder.hexists(key, field)
    }

    public static func hdel(key: String, field: Array<String>): ParameterizedRedisCommand<Int64> {
        return hashCommandsBuilder.hdel(key, field)
    }

    public static func hlen(key: String): ParameterizedRedisCommand<Int64> {
        return hashCommandsBuilder.hlen(key)
    }

    public static func hkeys(key: String): ParameterizedRedisCommand<HashSet<String>> {
        return hashCommandsBuilder.hkeys(key)
    }

    public static func hvals(key: String): ParameterizedRedisCommand<ArrayList<String>> {
        return hashCommandsBuilder.hvals(key)
    }

    public static func hgetAll(key: String): ParameterizedRedisCommand<HashMap<String, String>> {
        return hashCommandsBuilder.hgetAll(key)
    }

    public static func hrandfield(key: String): ParameterizedRedisCommand<?String> {
        return hashCommandsBuilder.hrandfield(key)
    }

    public static func hrandfield(key: String, count: Int64): ParameterizedRedisCommand<ArrayList<String>> {
        return hashCommandsBuilder.hrandfield(key, count)
    }

    public static func hrandfieldWithValues(key: String, count: Int64): ParameterizedRedisCommand<ArrayList<(String, 
        String)>> {
        return hashCommandsBuilder.hrandfieldWithValues(key, count)
    }

    public static func hscan(key: String, cursor: String): ParameterizedRedisCommand<(String, ArrayList<(String, String)>)> {
        return hashCommandsBuilder.hscan(key, cursor)
    }

    public static func hscan(key: String, cursor: String, params: ScanParams): ParameterizedRedisCommand<(String, 
        ArrayList<(String, String)>)> {
        return hashCommandsBuilder.hscan(key, cursor, params)
    }

    public static func hstrlen(key: String, field: String): ParameterizedRedisCommand<Int64> {
        return hashCommandsBuilder.hstrlen(key, field)
    }

    public static func pfadd(key: String, elements: Array<String>): ParameterizedRedisCommand<Bool> {
        return hyperLogLogCommandsBuilderImpl.pfadd(key, elements)
    }

    public static func pfcount(keys: Array<String>): ParameterizedRedisCommand<Int64> {
        return hyperLogLogCommandsBuilderImpl.pfcount(keys)
    }

    public static func pfmerge(destkey: String, sourcekeys: Array<String>): ParameterizedRedisCommand<String> {
        return hyperLogLogCommandsBuilderImpl.pfmerge(destkey, sourcekeys)
    }

    public static func jsonset(key: String, path: String, value: String): ParameterizedRedisCommand<String> {
        return jsonCommandsBuilderImpl.jsonset(key, path, value)
    }

    public static func jsonset(key: String, path: String, value: String, params: JsonSetParams): ParameterizedRedisCommand<?String> {
        return jsonCommandsBuilderImpl.jsonset(key, path, value, params)
    }

    public static func jsonmset(keyspathsvalues: Array<(String, String, String)>): ParameterizedRedisCommand<String> {
        return jsonCommandsBuilderImpl.jsonmset(keyspathsvalues)
    }

    public static func jsonget(key: String): ParameterizedRedisCommand<?String> {
        return jsonCommandsBuilderImpl.jsonget(key)
    }

    public static func jsonget(key: String, path: String): ParameterizedRedisCommand<?String> {
        return jsonCommandsBuilderImpl.jsonget(key, path)
    }

    public static func jsonget(key: String, path: String, params: JsonGetParams): ParameterizedRedisCommand<?String> {
        return jsonCommandsBuilderImpl.jsonget(key, path, params)
    }

    public static func jsonmget(keys: Array<String>, path: String): ParameterizedRedisCommand<ArrayList<?String>> {
        return jsonCommandsBuilderImpl.jsonmget(keys, path)
    }

    public static func jsonArrAppend(key: String, path: String, values: Array<String>): ParameterizedRedisCommand<ArrayList<?Int64>> {
        return jsonCommandsBuilderImpl.jsonArrAppend(key, path, values)
    }

    public static func jsonArrIndex(key: String, path: String, value: String): ParameterizedRedisCommand<ArrayList<?Int64>> {
        return jsonCommandsBuilderImpl.jsonArrIndex(key, path, value)
    }

    public static func jsonArrIndex(key: String, path: String, value: String, start: Int64): ParameterizedRedisCommand<ArrayList<?Int64>> {
        return jsonCommandsBuilderImpl.jsonArrIndex(key, path, value, start)
    }

    public static func jsonArrIndex(key: String, path: String, value: String, start: Int64, end: Int64): ParameterizedRedisCommand<ArrayList<?Int64>> {
        return jsonCommandsBuilderImpl.jsonArrIndex(key, path, value, start, end)
    }

    public static func jsonArrInsert(key: String, path: String, index: Int64, values: Array<String>): ParameterizedRedisCommand<ArrayList<?Int64>> {
        return jsonCommandsBuilderImpl.jsonArrInsert(key, path, index, values)
    }

    public static func jsonArrLen(key: String, path: String): ParameterizedRedisCommand<ArrayList<?Int64>> {
        return jsonCommandsBuilderImpl.jsonArrLen(key, path)
    }

    public static func jsonArrPop(key: String, path: String): ParameterizedRedisCommand<ArrayList<?String>> {
        return jsonCommandsBuilderImpl.jsonArrPop(key, path)
    }

    public static func jsonArrPop(key: String, path: String, index: Int64): ParameterizedRedisCommand<ArrayList<?String>> {
        return jsonCommandsBuilderImpl.jsonArrPop(key, path, index)
    }

    public static func jsonArrTrim(key: String, path: String, start: Int64, stop: Int64): ParameterizedRedisCommand<ArrayList<?Int64>> {
        return jsonCommandsBuilderImpl.jsonArrTrim(key, path, start, stop)
    }

    public static func jsonClear(key: String, path: String): ParameterizedRedisCommand<Int64> {
        return jsonCommandsBuilderImpl.jsonClear(key, path)
    }

    public static func jsonDebug(key: String, path: String, params: JsonDebugParams): ParameterizedRedisCommand<ArrayList<Int64>> {
        return jsonCommandsBuilderImpl.jsonDebug(key, path, params)
    }

    public static func jsonDel(key: String, path: String): ParameterizedRedisCommand<Int64> {
        return jsonCommandsBuilderImpl.jsonDel(key, path)
    }

    public static func jsonMerge(key: String, path: String, value: String): ParameterizedRedisCommand<String> {
        return jsonCommandsBuilderImpl.jsonMerge(key, path, value)
    }

    public static func jsonNumIncrBy(key: String, path: String, value: Int64): ParameterizedRedisCommand<ArrayList<?Int64>> {
        return jsonCommandsBuilderImpl.jsonNumIncrBy(key, path, value)
    }

    public static func jsonNumIncrBy(key: String, path: String, value: Float64): ParameterizedRedisCommand<ArrayList<?Float64>> {
        return jsonCommandsBuilderImpl.jsonNumIncrBy(key, path, value)
    }

    public static func jsonNumMultBy(key: String, path: String, value: Int64): ParameterizedRedisCommand<ArrayList<?Int64>> {
        return jsonCommandsBuilderImpl.jsonNumMultBy(key, path, value)
    }

    public static func jsonNumMultBy(key: String, path: String, value: Float64): ParameterizedRedisCommand<ArrayList<?Float64>> {
        return jsonCommandsBuilderImpl.jsonNumMultBy(key, path, value)
    }

    public static func jsonObjKeys(key: String): ParameterizedRedisCommand<ArrayList<String>> {
        return jsonCommandsBuilderImpl.jsonObjKeys(key)
    }

    public static func jsonObjKeys(key: String, path: String): ParameterizedRedisCommand<ArrayList<?ArrayList<String>>> {
        return jsonCommandsBuilderImpl.jsonObjKeys(key, path)
    }

    public static func jsonObjLen(key: String): ParameterizedRedisCommand<?Int64> {
        return jsonCommandsBuilderImpl.jsonObjLen(key)
    }

    public static func jsonObjLen(key: String, path: String): ParameterizedRedisCommand<ArrayList<?Int64>> {
        return jsonCommandsBuilderImpl.jsonObjLen(key, path)
    }

    public static func jsonStrAppend(key: String, path: String, value: String): ParameterizedRedisCommand<ArrayList<?Int64>> {
        return jsonCommandsBuilderImpl.jsonStrAppend(key, path, value)
    }

    public static func jsonStrLen(key: String, path: String): ParameterizedRedisCommand<ArrayList<?Int64>> {
        return jsonCommandsBuilderImpl.jsonStrLen(key, path)
    }

    public static func jsonToggle(key: String, path: String): ParameterizedRedisCommand<ArrayList<?Int64>> {
        return jsonCommandsBuilderImpl.jsonToggle(key, path)
    }

    public static func jsonType(key: String, path: String): ParameterizedRedisCommand<ArrayList<?ArrayList<String>>> {
        return jsonCommandsBuilderImpl.jsonType(key, path)
    }

    public static func jsonResp(key: String, path: String): ParameterizedRedisCommand<String> {
        return jsonCommandsBuilderImpl.jsonResp(key, path)
    }

    public static func jsonResp(key: String): ParameterizedRedisCommand<String> {
        return jsonCommandsBuilderImpl.jsonResp(key)
    }

    public static func bfadd(key: String, item: String): ParameterizedRedisCommand<Bool> {
        return bloomFilterCommandsBuilderImpl.bfadd(key, item)
    }

    public static func bfcard(key: String): ParameterizedRedisCommand<Int64> {
        return bloomFilterCommandsBuilderImpl.bfcard(key)
    }

    public static func bfexists(key: String, item: String): ParameterizedRedisCommand<Bool> {
        return bloomFilterCommandsBuilderImpl.bfexists(key, item)
    }

    public static func bfinfo(key: String): ParameterizedRedisCommand<BloomFilterInfo> {
        return bloomFilterCommandsBuilderImpl.bfinfo(key)
    }

    public static func bfinfo(key: String, section: BloomFilterInfoSection): ParameterizedRedisCommand<Int64> {
        return bloomFilterCommandsBuilderImpl.bfinfo(key, section)
    }

    public static func bfinsert(key: String, items: Array<String>): ParameterizedRedisCommand<ArrayList<Bool>> {
        return bloomFilterCommandsBuilderImpl.bfinsert(key, items)
    }

    public static func bfinsert(
        key: String,
        items: Array<String>,
        params: BloomFilterInsertParams
    ): ParameterizedRedisCommand<ArrayList<Bool>> {
        return bloomFilterCommandsBuilderImpl.bfinsert(key, items, params)
    }

    public static func bfloadchunk(
        key: String,
        iterator: Int64,
        data: Array<Byte>
    ): ParameterizedRedisCommand<String> {
        return bloomFilterCommandsBuilderImpl.bfloadchunk(key, iterator, data)
    }

    public static func bfmadd(key: String, items: Array<String>): ParameterizedRedisCommand<ArrayList<Bool>> {
        return bloomFilterCommandsBuilderImpl.bfmadd(key, items)
    }

    public static func bfmexists(key: String, items: Array<String>): ParameterizedRedisCommand<ArrayList<Bool>> {
        return bloomFilterCommandsBuilderImpl.bfmexists(key, items)
    }

    public static func bfreserve(
        key: String,
        errorRate: Float64,
        capacity: Int64
    ): ParameterizedRedisCommand<String> {
        return bloomFilterCommandsBuilderImpl.bfreserve(key, errorRate, capacity)
    }

    public static func bfreserve(
        key: String,
        errorRate: Float64,
        capacity: Int64,
        params: BloomFilterReserveParams
    ): ParameterizedRedisCommand<String> {
        return bloomFilterCommandsBuilderImpl.bfreserve(key, errorRate, capacity, params)
    }

    public static func bfscandump(key: String, iterator: Int64): ParameterizedRedisCommand<(Int64, ?Array<Byte>)> {
        return bloomFilterCommandsBuilderImpl.bfscandump(key, iterator)
    }

    public static func cfadd(key: String, item: String): ParameterizedRedisCommand<Bool> {
        return cuckooFilterCommandsBuilderImpl.cfadd(key, item)
    }

    public static func cfaddnx(key: String, item: String): ParameterizedRedisCommand<Bool> {
        return cuckooFilterCommandsBuilderImpl.cfaddnx(key, item)
    }

    public static func cfcount(key: String, item: String): ParameterizedRedisCommand<Int64> {
        return cuckooFilterCommandsBuilderImpl.cfcount(key, item)
    }

    public static func cfdel(key: String, item: String): ParameterizedRedisCommand<Bool> {
        return cuckooFilterCommandsBuilderImpl.cfdel(key, item)
    }

    public static func cfexists(key: String, item: String): ParameterizedRedisCommand<Bool> {
        return cuckooFilterCommandsBuilderImpl.cfexists(key, item)
    }

    public static func cfinfo(key: String): ParameterizedRedisCommand<CuckooFilterInfo> {
        return cuckooFilterCommandsBuilderImpl.cfinfo(key)
    }

    public static func cfinsert(key: String, items: Array<String>): ParameterizedRedisCommand<ArrayList<Int64>> {
        return cuckooFilterCommandsBuilderImpl.cfinsert(key, items)
    }

    public static func cfinsert(
        key: String,
        items: Array<String>,
        params: CuckooFilterInsertParams
    ): ParameterizedRedisCommand<ArrayList<Int64>> {
        return cuckooFilterCommandsBuilderImpl.cfinsert(key, items, params)
    }

    public static func cfinsertnx(key: String, items: Array<String>): ParameterizedRedisCommand<ArrayList<Int64>> {
        return cuckooFilterCommandsBuilderImpl.cfinsertnx(key, items)
    }

    public static func cfinsertnx(
        key: String,
        items: Array<String>,
        params: CuckooFilterInsertParams
    ): ParameterizedRedisCommand<ArrayList<Int64>> {
        return cuckooFilterCommandsBuilderImpl.cfinsertnx(key, items, params)
    }

    public static func cfloadchunk(
        key: String,
        iterator: Int64,
        data: Array<Byte>
    ): ParameterizedRedisCommand<String> {
        return cuckooFilterCommandsBuilderImpl.cfloadchunk(key, iterator, data)
    }

    public static func cfmexists(key: String, items: Array<String>): ParameterizedRedisCommand<ArrayList<Bool>> {
        return cuckooFilterCommandsBuilderImpl.cfmexists(key, items)
    }

    public static func cfreserve(key: String, capacity: Int64): ParameterizedRedisCommand<String> {
        return cuckooFilterCommandsBuilderImpl.cfreserve(key, capacity)
    }

    public static func cfreserve(
        key: String,
        capacity: Int64,
        params: CuckooFilterReserveParams
    ): ParameterizedRedisCommand<String> {
        return cuckooFilterCommandsBuilderImpl.cfreserve(key, capacity, params)
    }

    public static func cfscandump(key: String, iterator: Int64): ParameterizedRedisCommand<(Int64, ?Array<Byte>)> {
        return cuckooFilterCommandsBuilderImpl.cfscandump(key, iterator)
    }

    public static func ftList(): ParameterizedRedisCommand<HashSet<String>> {
        return searchCommandsBuilderImpl.ftList()
    }

    public static func ftAggregate(index: String, query: String): ParameterizedRedisCommand<AggregateResult> {
        return searchCommandsBuilderImpl.ftAggregate(index, query)
    }

    public static func ftAggregate(
        index: String,
        query: String,
        params: AggregateParams
    ): ParameterizedRedisCommand<AggregateResult> {
        return searchCommandsBuilderImpl.ftAggregate(index, query, params)
    }

    public static func ftAliasAdd(alias: String, index: String): ParameterizedRedisCommand<String> {
        return searchCommandsBuilderImpl.ftAliasAdd(alias, index)
    }

    public static func ftAliasDel(alias: String): ParameterizedRedisCommand<String> {
        return searchCommandsBuilderImpl.ftAliasDel(alias)
    }

    public static func ftAliasUpdate(alias: String, index: String): ParameterizedRedisCommand<String> {
        return searchCommandsBuilderImpl.ftAliasUpdate(alias, index)
    }

    public static func ftAlter(index: String, fields: Array<SearchSchemaField>): ParameterizedRedisCommand<String> {
        return searchCommandsBuilderImpl.ftAlter(index, fields)
    }

    public static func ftAlter(
        index: String,
        fields: Array<SearchSchemaField>,
        skipInitialScan: Bool
    ): ParameterizedRedisCommand<String> {
        return searchCommandsBuilderImpl.ftAlter(index, fields, skipInitialScan)
    }

    public static func ftConfigGet(option: String): ParameterizedRedisCommand<HashMap<String, ?String>> {
        return searchCommandsBuilderImpl.ftConfigGet(option)
    }

    public static func ftConfigSet(option: String, value: String): ParameterizedRedisCommand<String> {
        return searchCommandsBuilderImpl.ftConfigSet(option, value)
    }

    public static func ftCreate(index: String, schema: Array<SearchSchemaField>): ParameterizedRedisCommand<String> {
        return searchCommandsBuilderImpl.ftCreate(index, schema)
    }

    public static func ftCreate(
        index: String,
        params: SearchCreateParams,
        schema: Array<SearchSchemaField>
    ): ParameterizedRedisCommand<String> {
        return searchCommandsBuilderImpl.ftCreate(index, params, schema)
    }

    public static func ftCursorDel(index: String, cursorId: Int64): ParameterizedRedisCommand<String> {
        return searchCommandsBuilderImpl.ftCursorDel(index, cursorId)
    }

    public static func ftCursorRead(index: String, cursorId: Int64): ParameterizedRedisCommand<AggregateResult> {
        return searchCommandsBuilderImpl.ftCursorRead(index, cursorId)
    }

    public static func ftCursorRead(
        index: String,
        cursorId: Int64,
        count: Int64
    ): ParameterizedRedisCommand<AggregateResult> {
        return searchCommandsBuilderImpl.ftCursorRead(index, cursorId, count)
    }

    public static func ftDictAdd(dict: String, terms: Array<String>): ParameterizedRedisCommand<Int64> {
        return searchCommandsBuilderImpl.ftDictAdd(dict, terms)
    }

    public static func ftDictDel(dict: String, terms: Array<String>): ParameterizedRedisCommand<Int64> {
        return searchCommandsBuilderImpl.ftDictDel(dict, terms)
    }

    public static func ftDictDump(dict: String): ParameterizedRedisCommand<ArrayList<String>> {
        return searchCommandsBuilderImpl.ftDictDump(dict)
    }

    public static func ftDropIndex(index: String): ParameterizedRedisCommand<String> {
        return searchCommandsBuilderImpl.ftDropIndex(index)
    }

    public static func ftDropIndex(index: String, deleteDocs: Bool): ParameterizedRedisCommand<String> {
        return searchCommandsBuilderImpl.ftDropIndex(index, deleteDocs)
    }

    public static func ftExplain(index: String, query: String): ParameterizedRedisCommand<String> {
        return searchCommandsBuilderImpl.ftExplain(index, query)
    }

    public static func ftExplain(index: String, query: String, dialect: Int64): ParameterizedRedisCommand<String> {
        return searchCommandsBuilderImpl.ftExplain(index, query, dialect)
    }

    public static func ftExplainCli(index: String, query: String): ParameterizedRedisCommand<ArrayList<String>> {
        return searchCommandsBuilderImpl.ftExplainCli(index, query)
    }

    public static func ftExplainCli(
        index: String,
        query: String,
        dialect: Int64
    ): ParameterizedRedisCommand<ArrayList<String>> {
        return searchCommandsBuilderImpl.ftExplainCli(index, query, dialect)
    }

    public static func ftInfo(index: String): ParameterizedRedisCommand<HashMap<String, Any>> {
        return searchCommandsBuilderImpl.ftInfo(index)
    }

    public static func ftProfile(
        index: String,
        queryType: SearchProfileType,
        query: String
    ): ParameterizedRedisCommand<SearchProfileResult> {
        return searchCommandsBuilderImpl.ftProfile(index, queryType, query)
    }

    public static func ftProfile(
        index: String,
        queryType: SearchProfileType,
        query: String,
        limited: Bool
    ): ParameterizedRedisCommand<SearchProfileResult> {
        return searchCommandsBuilderImpl.ftProfile(index, queryType, query, limited)
    }

    public static func ftSearch(index: String, query: String): ParameterizedRedisCommand<SearchResult> {
        return searchCommandsBuilderImpl.ftSearch(index, query)
    }

    public static func ftSearch(
        index: String,
        query: String,
        params: SearchParams
    ): ParameterizedRedisCommand<SearchResult> {
        return searchCommandsBuilderImpl.ftSearch(index, query, params)
    }

    public static func ftSpellCheck(index: String, query: String): ParameterizedRedisCommand<ArrayList<SpellCheckResult>> {
        return searchCommandsBuilderImpl.ftSpellCheck(index, query)
    }

    public static func ftSpellCheck(
        index: String,
        query: String,
        params: SpellCheckParams
    ): ParameterizedRedisCommand<ArrayList<SpellCheckResult>> {
        return searchCommandsBuilderImpl.ftSpellCheck(index, query, params)
    }

    public static func ftSynDump(index: String): ParameterizedRedisCommand<HashMap<String, ArrayList<String>>> {
        return searchCommandsBuilderImpl.ftSynDump(index)
    }

    public static func ftSynUpdate(
        index: String,
        synonymGroupId: String,
        terms: Array<String>
    ): ParameterizedRedisCommand<String> {
        return searchCommandsBuilderImpl.ftSynUpdate(index, synonymGroupId, terms)
    }

    public static func ftSynUpdate(
        index: String,
        synonymGroupId: String,
        terms: Array<String>,
        skipInitialScan: Bool
    ): ParameterizedRedisCommand<String> {
        return searchCommandsBuilderImpl.ftSynUpdate(index, synonymGroupId, terms, skipInitialScan)
    }

    public static func ftTagVals(index: String, fieldName: String): ParameterizedRedisCommand<HashSet<String>> {
        return searchCommandsBuilderImpl.ftTagVals(index, fieldName)
    }

    public static func exists(key: String): ParameterizedRedisCommand<Bool> {
        return keyCommandsBuilder.exists(key)
    }

    public static func exists(keys: Array<String>): ParameterizedRedisCommand<Int64> {
        return keyCommandsBuilder.exists(keys)
    }

    public static func persist(key: String): ParameterizedRedisCommand<Int64> {
        return keyCommandsBuilder.persist(key)
    }

    public static func Type(key: String): ParameterizedRedisCommand<String> {
        return keyCommandsBuilder.Type(key)
    }

    public static func dump(key: String): ParameterizedRedisCommand<?Array<Byte>> {
        return keyCommandsBuilder.dump(key)
    }

    public static func restore(key: String, ttl: Int64, serializedValue: Array<Byte>): ParameterizedRedisCommand<String> {
        return keyCommandsBuilder.restore(key, ttl, serializedValue)
    }

    public static func restore(key: String, ttl: Int64, serializedValue: Array<Byte>, params: RestoreParams): ParameterizedRedisCommand<String> {
        return keyCommandsBuilder.restore(key, ttl, serializedValue, params)
    }

    public static func expire(key: String, seconds: Int64): ParameterizedRedisCommand<Int64> {
        return keyCommandsBuilder.expire(key, seconds)
    }

    public static func expire(key: String, seconds: Int64, expiryOption: ExpiryOption): ParameterizedRedisCommand<Int64> {
        return keyCommandsBuilder.expire(key, seconds, expiryOption)
    }

    public static func pexpire(key: String, milliseconds: Int64): ParameterizedRedisCommand<Int64> {
        return keyCommandsBuilder.pexpire(key, milliseconds)
    }

    public static func pexpire(key: String, milliseconds: Int64, expiryOption: ExpiryOption): ParameterizedRedisCommand<Int64> {
        return keyCommandsBuilder.pexpire(key, milliseconds, expiryOption)
    }

    public static func expireTime(key: String): ParameterizedRedisCommand<Int64> {
        return keyCommandsBuilder.expireTime(key)
    }

    public static func pexpireTime(key: String): ParameterizedRedisCommand<Int64> {
        return keyCommandsBuilder.pexpireTime(key)
    }

    public static func expireAt(key: String, unixTime: Int64): ParameterizedRedisCommand<Int64> {
        return keyCommandsBuilder.expireAt(key, unixTime)
    }

    public static func expireAt(key: String, unixTime: Int64, expiryOption: ExpiryOption): ParameterizedRedisCommand<Int64> {
        return keyCommandsBuilder.expireAt(key, unixTime, expiryOption)
    }

    public static func pexpireAt(key: String, millisecondsTimestamp: Int64): ParameterizedRedisCommand<Int64> {
        return keyCommandsBuilder.pexpireAt(key, millisecondsTimestamp)
    }

    public static func pexpireAt(key: String, millisecondsTimestamp: Int64, expiryOption: ExpiryOption): ParameterizedRedisCommand<Int64> {
        return keyCommandsBuilder.pexpireAt(key, millisecondsTimestamp, expiryOption)
    }

    public static func ttl(key: String): ParameterizedRedisCommand<Int64> {
        return keyCommandsBuilder.ttl(key)
    }

    public static func pttl(key: String): ParameterizedRedisCommand<Int64> {
        return keyCommandsBuilder.pttl(key)
    }

    public static func touch(key: String): ParameterizedRedisCommand<Int64> {
        return keyCommandsBuilder.touch(key)
    }

    public static func touch(keys: Array<String>): ParameterizedRedisCommand<Int64> {
        return keyCommandsBuilder.touch(keys)
    }

    public static func sort(key: String): ParameterizedRedisCommand<ArrayList<String>> {
        return keyCommandsBuilder.sort(key)
    }

    public static func sort(key: String, dstkey: String): ParameterizedRedisCommand<Int64> {
        return keyCommandsBuilder.sort(key, dstkey)
    }

    public static func sort(key: String, sortingParameters: SortingParams): ParameterizedRedisCommand<ArrayList<?String>> {
        return keyCommandsBuilder.sort(key, sortingParameters)
    }

    public static func sort(key: String, sortingParameters: SortingParams, dstkey: String): ParameterizedRedisCommand<Int64> {
        return keyCommandsBuilder.sort(key, sortingParameters, dstkey)
    }

    public static func sortReadonly(key: String, sortingParams: SortingParams): ParameterizedRedisCommand<ArrayList<?String>> {
        return keyCommandsBuilder.sort(key, sortingParams)
    }

    public static func del(key: String): ParameterizedRedisCommand<Int64> {
        return keyCommandsBuilder.del(key)
    }

    public static func del(keys: Array<String>): ParameterizedRedisCommand<Int64> {
        return keyCommandsBuilder.del(keys)
    }

    public static func unlink(key: String): ParameterizedRedisCommand<Int64> {
        return keyCommandsBuilder.unlink(key)
    }

    public static func unlink(keys: Array<String>): ParameterizedRedisCommand<Int64> {
        return keyCommandsBuilder.unlink(keys)
    }

    public static func copy(srcKey: String, dstKey: String, replace: Bool): ParameterizedRedisCommand<Bool> {
        return keyCommandsBuilder.copy(srcKey, dstKey, replace)
    }

    public static func copy(srcKey: String, dstKey: String, db: Int64, replace: Bool): ParameterizedRedisCommand<Bool> {
        return dataBaseCommandsBuilder.copy(srcKey, dstKey, db, replace)
    }

    public static func move(key: String, dbIndex: Int64): ParameterizedRedisCommand<Int64> {
        return dataBaseCommandsBuilder.move(key, dbIndex)
    }

    public static func rename(oldkey: String, newkey: String): ParameterizedRedisCommand<String> {
        return keyCommandsBuilder.rename(oldkey, newkey)
    }

    public static func renamenx(oldkey: String, newkey: String): ParameterizedRedisCommand<Int64> {
        return keyCommandsBuilder.renamenx(oldkey, newkey)
    }

    public static func migrate(host: String, port: Int64, key: String, timeout: Int64): ParameterizedRedisCommand<String> {
        return keyCommandsBuilder.migrate(host, port, key, timeout)
    }

    public static func migrate(host: String, port: Int64, key: String, destinationDB: Int64, timeout: Int64): ParameterizedRedisCommand<String> {
        return dataBaseCommandsBuilder.migrate(host, port, key, destinationDB, timeout)
    }

    public static func migrate(host: String, port: Int64, timeout: Int64, params: MigrateParams, keys: Array<String>): ParameterizedRedisCommand<String> {
        return keyCommandsBuilder.migrate(host, port, timeout, params, keys)
    }

    public static func migrate(
        host: String,
        port: Int64,
        destinationDB: Int64,
        timeout: Int64,
        params: MigrateParams,
        keys: Array<String>
    ): ParameterizedRedisCommand<String> {
        return dataBaseCommandsBuilder.migrate(host, port, destinationDB, timeout, params, keys)
    }

    public static func keys(pattern: String): ParameterizedRedisCommand<HashSet<String>> {
        return keyCommandsBuilder.keys(pattern)
    }

    public static func scan(cursor: String): ParameterizedRedisCommand<(String, ArrayList<String>)> {
        return keyCommandsBuilder.scan(cursor)
    }

    public static func scan(cursor: String, params: ScanParams): ParameterizedRedisCommand<(String, ArrayList<String>)> {
        return keyCommandsBuilder.scan(cursor, params)
    }

    public static func randomKey(): ParameterizedRedisCommand<?String> {
        return keyCommandsBuilder.randomKey()
    }

    public static func blmove(
        source: String,
        destination: String,
        fromDir: ListDirection,
        toDir: ListDirection,
        timeout: Float64
    ): ParameterizedRedisCommand<?String> {
        return listCommandsBuilderImpl.blmove(source, destination, fromDir, toDir, timeout)
    }

    public static func blmpop(timeout: Float64, direction: ListDirection, keys: Array<String>): ParameterizedRedisCommand<?(String, 
        ArrayList<String>)> {
        return listCommandsBuilderImpl.blmpop(timeout, direction, keys)
    }

    public static func blmpop(timeout: Float64, direction: ListDirection, count: Int64, keys: Array<String>): ParameterizedRedisCommand<?(String, 
        ArrayList<String>)> {
        return listCommandsBuilderImpl.blmpop(timeout, direction, count, keys)
    }

    public static func blpop(timeout: Float64, keys: Array<String>): ParameterizedRedisCommand<?(String, String)> {
        return listCommandsBuilderImpl.blpop(timeout, keys)
    }

    public static func blpop(timeout: Int64, keys: Array<String>): ParameterizedRedisCommand<?(String, String)> {
        return listCommandsBuilderImpl.blpop(timeout, keys)
    }

    public static func brpop(timeout: Int64, keys: Array<String>): ParameterizedRedisCommand<?(String, String)> {
        return listCommandsBuilderImpl.brpop(timeout, keys)
    }

    public static func brpop(timeout: Float64, keys: Array<String>): ParameterizedRedisCommand<?(String, String)> {
        return listCommandsBuilderImpl.brpop(timeout, keys)
    }

    public static func brpoplpush(source: String, destination: String, timeout: Int64): ParameterizedRedisCommand<?String> {
        return listCommandsBuilderImpl.brpoplpush(source, destination, timeout)
    }

    public static func lindex(key: String, index: Int64): ParameterizedRedisCommand<?String> {
        return listCommandsBuilderImpl.lindex(key, index)
    }

    public static func linsert(key: String, wherePos: ListPosition, pivot: String, value: String): ParameterizedRedisCommand<Int64> {
        return listCommandsBuilderImpl.linsert(key, wherePos, pivot, value)
    }

    public static func llen(key: String): ParameterizedRedisCommand<Int64> {
        return listCommandsBuilderImpl.llen(key)
    }

    public static func lmove(source: String, destination: String, fromDir: ListDirection, toDir: ListDirection): ParameterizedRedisCommand<?String> {
        return listCommandsBuilderImpl.lmove(source, destination, fromDir, toDir)
    }

    public static func lmpop(direction: ListDirection, keys: Array<String>): ParameterizedRedisCommand<?(String, 
        ArrayList<String>)> {
        return listCommandsBuilderImpl.lmpop(direction, keys)
    }

    public static func lmpop(direction: ListDirection, count: Int64, keys: Array<String>): ParameterizedRedisCommand<?(String, 
        ArrayList<String>)> {
        return listCommandsBuilderImpl.lmpop(direction, count, keys)
    }

    public static func lpop(key: String): ParameterizedRedisCommand<?String> {
        return listCommandsBuilderImpl.lpop(key)
    }

    public static func lpop(key: String, count: Int64): ParameterizedRedisCommand<?ArrayList<String>> {
        return listCommandsBuilderImpl.lpop(key, count)
    }

    public static func lpos(key: String, value: String): ParameterizedRedisCommand<?Int64> {
        return listCommandsBuilderImpl.lpos(key, value)
    }

    public static func lpos(key: String, value: String, args: LPosParams): ParameterizedRedisCommand<?Int64> {
        return listCommandsBuilderImpl.lpos(key, value, args)
    }

    public static func lpos(key: String, value: String, args: LPosParams, count: Int64): ParameterizedRedisCommand<?ArrayList<Int64>> {
        return listCommandsBuilderImpl.lpos(key, value, args, count)
    }

    public static func lpush(key: String, values: Array<String>): ParameterizedRedisCommand<Int64> {
        return listCommandsBuilderImpl.lpush(key, values)
    }

    public static func lpushx(key: String, values: Array<String>): ParameterizedRedisCommand<Int64> {
        return listCommandsBuilderImpl.lpushx(key, values)
    }

    public static func lrange(key: String, start: Int64, stop: Int64): ParameterizedRedisCommand<ArrayList<String>> {
        return listCommandsBuilderImpl.lrange(key, start, stop)
    }

    public static func lrem(key: String, count: Int64, value: String): ParameterizedRedisCommand<Int64> {
        return listCommandsBuilderImpl.lrem(key, count, value)
    }

    public static func lset(key: String, index: Int64, value: String): ParameterizedRedisCommand<String> {
        return listCommandsBuilderImpl.lset(key, index, value)
    }

    public static func ltrim(key: String, start: Int64, stop: Int64): ParameterizedRedisCommand<String> {
        return listCommandsBuilderImpl.ltrim(key, start, stop)
    }

    public static func rpop(key: String): ParameterizedRedisCommand<?String> {
        return listCommandsBuilderImpl.rpop(key)
    }

    public static func rpop(key: String, count: Int64): ParameterizedRedisCommand<?ArrayList<String>> {
        return listCommandsBuilderImpl.rpop(key, count)
    }

    public static func rpoplpush(source: String, destination: String): ParameterizedRedisCommand<?String> {
        return listCommandsBuilderImpl.rpoplpush(source, destination)
    }

    public static func rpush(key: String, values: Array<String>): ParameterizedRedisCommand<Int64> {
        return listCommandsBuilderImpl.rpush(key, values)
    }

    public static func rpushx(key: String, values: Array<String>): ParameterizedRedisCommand<Int64> {
        return listCommandsBuilderImpl.rpushx(key, values)
    }

    public static func publish(channel: String, message: String): ParameterizedRedisCommand<Int64> {
        return pubsubCommandsBuilder.publish(channel, message)
    }

    public static func pubsubChannels(): ParameterizedRedisCommand<ArrayList<String>> {
        return pubsubCommandsBuilder.pubsubChannels()
    }

    public static func pubsubChannels(pattern: String): ParameterizedRedisCommand<ArrayList<String>> {
        return pubsubCommandsBuilder.pubsubChannels(pattern)
    }

    public static func pubsubNumPat(): ParameterizedRedisCommand<Int64> {
        return pubsubCommandsBuilder.pubsubNumPat()
    }

    public static func pubsubNumSub(channels: Array<String>): ParameterizedRedisCommand<HashMap<String, Int64>> {
        return pubsubCommandsBuilder.pubsubNumSub(channels)
    }

    public static func eval(script: String): ParameterizedRedisCommand<?Any> {
        return scriptCommandsBuilder.eval(script)
    }

    public static func eval(script: String, keyCount: Int64, params: Array<String>): ParameterizedRedisCommand<?Any> {
        return scriptCommandsBuilder.eval(script, keyCount, params)
    }

    public static func eval(script: String, keys: ArrayList<String>, args: ArrayList<String>): ParameterizedRedisCommand<?Any> {
        return scriptCommandsBuilder.eval(script, keys, args)
    }

    public static func evalReadonly(script: String, keys: ArrayList<String>, args: ArrayList<String>): ParameterizedRedisCommand<?Any> {
        return scriptCommandsBuilder.evalReadonly(script, keys, args)
    }

    public static func evalsha(sha1: String): ParameterizedRedisCommand<?Any> {
        return scriptCommandsBuilder.evalsha(sha1)
    }

    public static func evalsha(sha1: String, keyCount: Int64, params: Array<String>): ParameterizedRedisCommand<?Any> {
        return scriptCommandsBuilder.evalsha(sha1, keyCount, params)
    }

    public static func evalsha(sha1: String, keys: ArrayList<String>, args: ArrayList<String>): ParameterizedRedisCommand<?Any> {
        return scriptCommandsBuilder.evalsha(sha1, keys, args)
    }

    public static func evalshaReadonly(sha1: String, keys: ArrayList<String>, args: ArrayList<String>): ParameterizedRedisCommand<?Any> {
        return scriptCommandsBuilder.evalshaReadonly(sha1, keys, args)
    }

    public static func scriptExists(sha1: Array<String>): ParameterizedRedisCommand<ArrayList<Bool>> {
        return scriptCommandsBuilder.scriptExists(sha1)
    }

    public static func scriptFlush(): ParameterizedRedisCommand<String> {
        return scriptCommandsBuilder.scriptFlush()
    }

    public static func scriptFlush(flushMode: FlushMode): ParameterizedRedisCommand<String> {
        return scriptCommandsBuilder.scriptFlush(flushMode)
    }

    public static func scriptKill(): ParameterizedRedisCommand<String> {
        return scriptCommandsBuilder.scriptKill()
    }

    public static func scriptLoad(script: String): ParameterizedRedisCommand<String> {
        return scriptCommandsBuilder.scriptLoad(script)
    }

    public static func sentinelFailover(masterName: String): ParameterizedRedisCommand<String> {
        return sentinelCommandsBuilder.sentinelFailover(masterName)
    }

    public static func sentinelGetMasterAddrByName(masterName: String): ParameterizedRedisCommand<?(String, String)> {
        return sentinelCommandsBuilder.sentinelGetMasterAddrByName(masterName)
    }

    public static func sentinelMaster(masterName: String): ParameterizedRedisCommand<HashMap<String, String>> {
        return sentinelCommandsBuilder.sentinelMaster(masterName)
    }

    public static func sentinelMasters(): ParameterizedRedisCommand<ArrayList<HashMap<String, String>>> {
        return sentinelCommandsBuilder.sentinelMasters()
    }

    public static func sentinelMonitor(masterName: String, ip: String, port: Int64, quorum: Int64): ParameterizedRedisCommand<String> {
        return sentinelCommandsBuilder.sentinelMonitor(masterName, ip, port, quorum)
    }

    public static func sentinelMyId(): ParameterizedRedisCommand<String> {
        return sentinelCommandsBuilder.sentinelMyId()
    }

    public static func sentinelRemove(masterName: String): ParameterizedRedisCommand<String> {
        return sentinelCommandsBuilder.sentinelRemove(masterName)
    }

    public static func sentinelReplicas(masterName: String): ParameterizedRedisCommand<ArrayList<HashMap<String, String>>> {
        return sentinelCommandsBuilder.sentinelReplicas(masterName)
    }

    public static func sentinelReset(pattern: String): ParameterizedRedisCommand<Float64> {
        return sentinelCommandsBuilder.sentinelReset(pattern)
    }

    public static func sentinelSentinels(masterName: String): ParameterizedRedisCommand<ArrayList<HashMap<String, String>>> {
        return sentinelCommandsBuilder.sentinelSentinels(masterName)
    }

    public static func sentinelSet(masterName: String, parameterMap: Map<String, String>): ParameterizedRedisCommand<String> {
        return sentinelCommandsBuilder.sentinelSet(masterName, parameterMap)
    }

    public static func ping(): ParameterizedRedisCommand<String> {
        return serverCommandsBuilder.ping()
    }

    public static func ping(message: String): ParameterizedRedisCommand<String> {
        return serverCommandsBuilder.ping(message)
    }

    public static func echo(message: String): ParameterizedRedisCommand<String> {
        return serverCommandsBuilder.echo(message)
    }

    public static func auth(password: String): ParameterizedRedisCommand<String> {
        return serverCommandsBuilder.auth(password)
    }

    public static func auth(user: String, password: String): ParameterizedRedisCommand<String> {
        return serverCommandsBuilder.auth(user, password)
    }

    public static func save(): ParameterizedRedisCommand<String> {
        return serverCommandsBuilder.save()
    }

    public static func bgsave(): ParameterizedRedisCommand<String> {
        return serverCommandsBuilder.bgsave()
    }

    public static func bgsaveSchedule(): ParameterizedRedisCommand<String> {
        return serverCommandsBuilder.bgsaveSchedule()
    }

    public static func bgrewriteaof(): ParameterizedRedisCommand<String> {
        return serverCommandsBuilder.bgrewriteaof()
    }

    public static func lastsave(): ParameterizedRedisCommand<Int64> {
        return serverCommandsBuilder.lastsave()
    }

    public static func shutdownAbort(): ParameterizedRedisCommand<String> {
        return serverCommandsBuilder.shutdownAbort()
    }

    public static func info(): ParameterizedRedisCommand<String> {
        return serverCommandsBuilder.info()
    }

    public static func info(section: String): ParameterizedRedisCommand<String> {
        return serverCommandsBuilder.info(section)
    }

    public static func info(sections: Array<String>): ParameterizedRedisCommand<String> {
        return serverCommandsBuilder.info(sections)
    }

    public static func slaveof(host: String, port: Int64): ParameterizedRedisCommand<String> {
        return serverCommandsBuilder.slaveof(host, port)
    }

    public static func slaveofNoOne(): ParameterizedRedisCommand<String> {
        return serverCommandsBuilder.slaveofNoOne()
    }

    public static func replicaof(host: String, port: Int64): ParameterizedRedisCommand<String> {
        return serverCommandsBuilder.replicaof(host, port)
    }

    public static func replicaofNoOne(): ParameterizedRedisCommand<String> {
        return serverCommandsBuilder.replicaofNoOne()
    }

    public static func wait(replicas: Int64, timeout: Int64): ParameterizedRedisCommand<Int64> {
        return serverCommandsBuilder.wait(replicas, timeout)
    }

    public static func waitReplicas(replicas: Int64, timeout: Int64): ParameterizedRedisCommand<Int64> {
        return serverCommandsBuilder.waitReplicas(replicas, timeout)
    }

    public static func waitAOF(numLocal: Int64, numReplicas: Int64, timeout: Int64): ParameterizedRedisCommand<(Int64, 
        Int64)> {
        return serverCommandsBuilder.waitAOF(numLocal, numReplicas, timeout)
    }

    public static func lolwut(): ParameterizedRedisCommand<String> {
        return serverCommandsBuilder.lolwut()
    }

    public static func lolwut(lolwutParams: LolwutParams): ParameterizedRedisCommand<String> {
        return serverCommandsBuilder.lolwut(lolwutParams)
    }

    public static func reset(): ParameterizedRedisCommand<String> {
        return serverCommandsBuilder.reset()
    }

    public static func latencyDoctor(): ParameterizedRedisCommand<String> {
        return serverCommandsBuilder.latencyDoctor()
    }

    public static func sadd(key: String, member: Array<String>): ParameterizedRedisCommand<Int64> {
        return setCommandsBuilderImpl.sadd(key, member)
    }

    public static func scard(key: String): ParameterizedRedisCommand<Int64> {
        return setCommandsBuilderImpl.scard(key)
    }

    public static func sdiff(keys: Array<String>): ParameterizedRedisCommand<HashSet<String>> {
        return setCommandsBuilderImpl.sdiff(keys)
    }

    public static func sdiffstore(destination: String, keys: Array<String>): ParameterizedRedisCommand<Int64> {
        return setCommandsBuilderImpl.sdiffstore(destination, keys)
    }

    public static func sinter(keys: Array<String>): ParameterizedRedisCommand<HashSet<String>> {
        return setCommandsBuilderImpl.sinter(keys)
    }

    public static func sintercard(keys: Array<String>): ParameterizedRedisCommand<Int64> {
        return setCommandsBuilderImpl.sintercard(keys)
    }

    public static func sintercard(limit: Int64, keys: Array<String>): ParameterizedRedisCommand<Int64> {
        return setCommandsBuilderImpl.sintercard(limit, keys)
    }

    public static func sinterstore(destination: String, keys: Array<String>): ParameterizedRedisCommand<Int64> {
        return setCommandsBuilderImpl.sinterstore(destination, keys)
    }

    public static func sismember(key: String, member: String): ParameterizedRedisCommand<Bool> {
        return setCommandsBuilderImpl.sismember(key, member)
    }

    public static func smembers(key: String): ParameterizedRedisCommand<HashSet<String>> {
        return setCommandsBuilderImpl.smembers(key)
    }

    public static func smismember(key: String, member: Array<String>): ParameterizedRedisCommand<ArrayList<Bool>> {
        return setCommandsBuilderImpl.smismember(key, member)
    }

    public static func smove(source: String, destination: String, member: String): ParameterizedRedisCommand<Bool> {
        return setCommandsBuilderImpl.smove(source, destination, member)
    }

    public static func spop(key: String): ParameterizedRedisCommand<?String> {
        return setCommandsBuilderImpl.spop(key)
    }

    public static func spop(key: String, count: Int64): ParameterizedRedisCommand<HashSet<String>> {
        return setCommandsBuilderImpl.spop(key, count)
    }

    public static func srandmember(key: String): ParameterizedRedisCommand<?String> {
        return setCommandsBuilderImpl.srandmember(key)
    }

    public static func srandmember(key: String, count: Int64): ParameterizedRedisCommand<ArrayList<String>> {
        return setCommandsBuilderImpl.srandmember(key, count)
    }

    public static func srem(key: String, member: Array<String>): ParameterizedRedisCommand<Int64> {
        return setCommandsBuilderImpl.srem(key, member)
    }

    public static func sunion(keys: Array<String>): ParameterizedRedisCommand<HashSet<String>> {
        return setCommandsBuilderImpl.sunion(keys)
    }

    public static func sunionstore(destination: String, keys: Array<String>): ParameterizedRedisCommand<Int64> {
        return setCommandsBuilderImpl.sunionstore(destination, keys)
    }

    public static func sscan(key: String, cursor: String): ParameterizedRedisCommand<(String, ArrayList<String>)> {
        return setCommandsBuilderImpl.sscan(key, cursor)
    }

    public static func sscan(key: String, cursor: String, params: ScanParams): ParameterizedRedisCommand<(String, 
        ArrayList<String>)> {
        return setCommandsBuilderImpl.sscan(key, cursor, params)
    }

    public static func pubsubShardChannels(): ParameterizedRedisCommand<ArrayList<String>> {
        return shardPubSubCommandBuilder.pubsubShardChannels()
    }

    public static func pubsubShardChannels(pattern: String): ParameterizedRedisCommand<ArrayList<String>> {
        return shardPubSubCommandBuilder.pubsubShardChannels(pattern)
    }

    public static func pubsubShardNumSub(channels: Array<String>): ParameterizedRedisCommand<HashMap<String, Int64>> {
        return shardPubSubCommandBuilder.pubsubShardNumSub(channels)
    }

    public static func bzmpop(timeout: Int64, args: SortedSetOption, keys: Array<String>): ParameterizedRedisCommand<?(String, 
        (String, Float64))> {
        return sortedSetCommandsBuilderImpl.bzmpop(timeout, args, keys)
    }

    public static func bzmpop(timeout: Int64, args: SortedSetOption, count: Int64, keys: Array<String>): ParameterizedRedisCommand<?(String, 
        ArrayList<(String, Float64)>)> {
        return sortedSetCommandsBuilderImpl.bzmpop(timeout, args, count, keys)
    }

    public static func zadd(key: String, score: Float64, member: String): ParameterizedRedisCommand<?Int64> {
        return sortedSetCommandsBuilderImpl.zadd(key, score, member)
    }

    public static func zadd(key: String, score: Float64, member: String, params: ZAddParams): ParameterizedRedisCommand<?Int64> {
        return sortedSetCommandsBuilderImpl.zadd(key, score, member, params)
    }

    public static func zadd(key: String, scoreMembers: Map<String, Float64>): ParameterizedRedisCommand<?Int64> {
        return sortedSetCommandsBuilderImpl.zadd(key, scoreMembers)
    }

    public static func zadd(key: String, scoreMembers: Map<String, Float64>, params: ZAddParams): ParameterizedRedisCommand<?Int64> {
        return sortedSetCommandsBuilderImpl.zadd(key, scoreMembers, params)
    }

    public static func zaddIncr(key: String, score: Float64, member: String, params: ZAddParams): ParameterizedRedisCommand<?Float64> {
        return sortedSetCommandsBuilderImpl.zaddIncr(key, score, member, params)
    }

    public static func zscore(key: String, member: String): ParameterizedRedisCommand<?Float64> {
        return sortedSetCommandsBuilderImpl.zscore(key, member)
    }

    public static func bzpopmax(timeout: Int64, keys: Array<String>): ParameterizedRedisCommand<?(String, (String, 
        Float64))> {
        return sortedSetCommandsBuilderImpl.bzpopmax(timeout, keys)
    }

    public static func bzpopmin(timeout: Int64, keys: Array<String>): ParameterizedRedisCommand<?(String, (String, 
        Float64))> {
        return sortedSetCommandsBuilderImpl.bzpopmin(timeout, keys)
    }

    public static func zcard(key: String): ParameterizedRedisCommand<Int64> {
        return sortedSetCommandsBuilderImpl.zcard(key)
    }

    public static func zcount(key: String, min: Float64, max: Float64): ParameterizedRedisCommand<Int64> {
        return sortedSetCommandsBuilderImpl.zcount(key, min, max)
    }

    public static func zcount(key: String, min: String, max: String): ParameterizedRedisCommand<Int64> {
        return sortedSetCommandsBuilderImpl.zcount(key, min, max)
    }

    public static func zdiff(keys: Array<String>): ParameterizedRedisCommand<ArrayList<String>> {
        return sortedSetCommandsBuilderImpl.zdiff(keys)
    }

    public static func zdiffWithScores(keys: Array<String>): ParameterizedRedisCommand<ArrayList<(String, Float64)>> {
        return sortedSetCommandsBuilderImpl.zdiffWithScores(keys)
    }

    public static func zdiffstore(dstKey: String, keys: Array<String>): ParameterizedRedisCommand<Int64> {
        return sortedSetCommandsBuilderImpl.zdiffstore(dstKey, keys)
    }

    public static func zrange(key: String, start: Int64, stop: Int64): ParameterizedRedisCommand<ArrayList<String>> {
        return sortedSetCommandsBuilderImpl.zrange(key, start, stop)
    }

    public static func zrange(key: String, params: ZRangeParams): ParameterizedRedisCommand<ArrayList<String>> {
        return sortedSetCommandsBuilderImpl.zrange(key, params)
    }

    public static func zrangeWithScores(key: String, params: ZRangeParams): ParameterizedRedisCommand<ArrayList<(String, 
        Float64)>> {
        return sortedSetCommandsBuilderImpl.zrangeWithScores(key, params)
    }

    public static func zrangeWithScores(key: String, start: Int64, stop: Int64): ParameterizedRedisCommand<ArrayList<(String, 
        Float64)>> {
        return sortedSetCommandsBuilderImpl.zrangeWithScores(key, start, stop)
    }

    public static func zincrby(key: String, increment: Float64, member: String): ParameterizedRedisCommand<Float64> {
        return sortedSetCommandsBuilderImpl.zincrby(key, increment, member)
    }

    public static func zincrby(key: String, increment: Float64, member: String, params: ZIncrByParams): ParameterizedRedisCommand<?Float64> {
        return sortedSetCommandsBuilderImpl.zincrby(key, increment, member, params)
    }

    public static func zinter(params: ZParams, keys: Array<String>): ParameterizedRedisCommand<ArrayList<String>> {
        return sortedSetCommandsBuilderImpl.zinter(params, keys)
    }

    public static func zinterWithScores(params: ZParams, keys: Array<String>): ParameterizedRedisCommand<ArrayList<(String, 
        Float64)>> {
        return sortedSetCommandsBuilderImpl.zinterWithScores(params, keys)
    }

    public static func zintercard(keys: Array<String>): ParameterizedRedisCommand<Int64> {
        return sortedSetCommandsBuilderImpl.zintercard(keys)
    }

    public static func zintercard(limit: Int64, keys: Array<String>): ParameterizedRedisCommand<Int64> {
        return sortedSetCommandsBuilderImpl.zintercard(limit, keys)
    }

    public static func zinterstore(dstKey: String, sets: Array<String>): ParameterizedRedisCommand<Int64> {
        return sortedSetCommandsBuilderImpl.zinterstore(dstKey, sets)
    }

    public static func zinterstore(dstKey: String, params: ZParams, sets: Array<String>): ParameterizedRedisCommand<Int64> {
        return sortedSetCommandsBuilderImpl.zinterstore(dstKey, params, sets)
    }

    public static func zlexcount(key: String, min: String, max: String): ParameterizedRedisCommand<Int64> {
        return sortedSetCommandsBuilderImpl.zlexcount(key, min, max)
    }

    public static func zmpop(args: SortedSetOption, keys: Array<String>): ParameterizedRedisCommand<?(String, (String, 
        Float64))> {
        return sortedSetCommandsBuilderImpl.zmpop(args, keys)
    }

    public static func zmpop(args: SortedSetOption, count: Int64, keys: Array<String>): ParameterizedRedisCommand<?(String, 
        ArrayList<(String, Float64)>)> {
        return sortedSetCommandsBuilderImpl.zmpop(args, count, keys)
    }

    public static func zmscore(key: String, members: Array<String>): ParameterizedRedisCommand<ArrayList<?Float64>> {
        return sortedSetCommandsBuilderImpl.zmscore(key, members)
    }

    public static func zpopmax(key: String): ParameterizedRedisCommand<?(String, Float64)> {
        return sortedSetCommandsBuilderImpl.zpopmax(key)
    }

    public static func zpopmax(key: String, count: Int64): ParameterizedRedisCommand<ArrayList<(String, Float64)>> {
        return sortedSetCommandsBuilderImpl.zpopmax(key, count)
    }

    public static func zpopmin(key: String): ParameterizedRedisCommand<?(String, Float64)> {
        return sortedSetCommandsBuilderImpl.zpopmin(key)
    }

    public static func zpopmin(key: String, count: Int64): ParameterizedRedisCommand<ArrayList<(String, Float64)>> {
        return sortedSetCommandsBuilderImpl.zpopmin(key, count)
    }

    public static func zrandmember(key: String): ParameterizedRedisCommand<?String> {
        return sortedSetCommandsBuilderImpl.zrandmember(key)
    }

    public static func zrandmember(key: String, count: Int64): ParameterizedRedisCommand<ArrayList<String>> {
        return sortedSetCommandsBuilderImpl.zrandmember(key, count)
    }

    public static func zrandmemberWithScores(key: String, count: Int64): ParameterizedRedisCommand<ArrayList<(String, 
        Float64)>> {
        return sortedSetCommandsBuilderImpl.zrandmemberWithScores(key, count)
    }

    public static func zrangeByLex(key: String, min: String, max: String): ParameterizedRedisCommand<ArrayList<String>> {
        return sortedSetCommandsBuilderImpl.zrangeByLex(key, min, max)
    }

    public static func zrangeByLex(key: String, min: String, max: String, offset: Int64, count: Int64): ParameterizedRedisCommand<ArrayList<String>> {
        return sortedSetCommandsBuilderImpl.zrangeByLex(key, min, max, offset, count)
    }

    public static func zrangeByScore(key: String, min: String, max: String): ParameterizedRedisCommand<ArrayList<String>> {
        return sortedSetCommandsBuilderImpl.zrangeByScore(key, min, max)
    }

    public static func zrangeByScore(key: String, min: String, max: String, offset: Int64, count: Int64): ParameterizedRedisCommand<ArrayList<String>> {
        return sortedSetCommandsBuilderImpl.zrangeByScore(key, min, max, offset, count)
    }

    public static func zrangeByScore(key: String, min: Float64, max: Float64): ParameterizedRedisCommand<ArrayList<String>> {
        return sortedSetCommandsBuilderImpl.zrangeByScore(key, min, max)
    }

    public static func zrangeByScore(key: String, min: Float64, max: Float64, offset: Int64, count: Int64): ParameterizedRedisCommand<ArrayList<String>> {
        return sortedSetCommandsBuilderImpl.zrangeByScore(key, min, max, offset, count)
    }

    public static func zrangeByScoreWithScores(key: String, min: String, max: String): ParameterizedRedisCommand<ArrayList<(String, 
        Float64)>> {
        return sortedSetCommandsBuilderImpl.zrangeByScoreWithScores(key, min, max)
    }

    public static func zrangeByScoreWithScores(key: String, min: String, max: String, offset: Int64, count: Int64): ParameterizedRedisCommand<ArrayList<(String, 
        Float64)>> {
        return sortedSetCommandsBuilderImpl.zrangeByScoreWithScores(key, min, max, offset, count)
    }

    public static func zrangeByScoreWithScores(key: String, min: Float64, max: Float64): ParameterizedRedisCommand<ArrayList<(String, 
        Float64)>> {
        return sortedSetCommandsBuilderImpl.zrangeByScoreWithScores(key, min, max)
    }

    public static func zrangeByScoreWithScores(key: String, min: Float64, max: Float64, offset: Int64, count: Int64): ParameterizedRedisCommand<ArrayList<(String, 
        Float64)>> {
        return sortedSetCommandsBuilderImpl.zrangeByScoreWithScores(key, min, max, offset, count)
    }

    public static func zrangestore(dest: String, src: String, params: ZRangeParams): ParameterizedRedisCommand<Int64> {
        return sortedSetCommandsBuilderImpl.zrangestore(dest, src, params)
    }

    public static func zrank(key: String, member: String): ParameterizedRedisCommand<?Int64> {
        return sortedSetCommandsBuilderImpl.zrank(key, member)
    }

    public static func zrankWithScore(key: String, member: String): ParameterizedRedisCommand<?(Int64, Float64)> {
        return sortedSetCommandsBuilderImpl.zrankWithScore(key, member)
    }

    public static func zrem(key: String, members: Array<String>): ParameterizedRedisCommand<Int64> {
        return sortedSetCommandsBuilderImpl.zrem(key, members)
    }

    public static func zremrangeByLex(key: String, min: String, max: String): ParameterizedRedisCommand<Int64> {
        return sortedSetCommandsBuilderImpl.zremrangeByLex(key, min, max)
    }

    public static func zremrangeByRank(key: String, start: Int64, stop: Int64): ParameterizedRedisCommand<Int64> {
        return sortedSetCommandsBuilderImpl.zremrangeByRank(key, start, stop)
    }

    public static func zremrangeByScore(key: String, min: Float64, max: Float64): ParameterizedRedisCommand<Int64> {
        return sortedSetCommandsBuilderImpl.zremrangeByScore(key, min, max)
    }

    public static func zremrangeByScore(key: String, min: String, max: String): ParameterizedRedisCommand<Int64> {
        return sortedSetCommandsBuilderImpl.zremrangeByScore(key, min, max)
    }

    public static func zrevrange(key: String, start: Int64, stop: Int64): ParameterizedRedisCommand<ArrayList<String>> {
        return sortedSetCommandsBuilderImpl.zrevrange(key, start, stop)
    }

    public static func zrevrangeWithScores(key: String, start: Int64, stop: Int64): ParameterizedRedisCommand<ArrayList<(String, 
        Float64)>> {
        return sortedSetCommandsBuilderImpl.zrevrangeWithScores(key, start, stop)
    }

    public static func zrevrangeByLex(key: String, min: String, max: String): ParameterizedRedisCommand<ArrayList<String>> {
        return sortedSetCommandsBuilderImpl.zrevrangeByLex(key, min, max)
    }

    public static func zrevrangeByLex(key: String, min: String, max: String, offset: Int64, count: Int64): ParameterizedRedisCommand<ArrayList<String>> {
        return sortedSetCommandsBuilderImpl.zrevrangeByLex(key, min, max, offset, count)
    }

    public static func zrevrangeByScore(key: String, min: String, max: String): ParameterizedRedisCommand<ArrayList<String>> {
        return sortedSetCommandsBuilderImpl.zrevrangeByScore(key, min, max)
    }

    public static func zrevrangeByScore(key: String, min: String, max: String, offset: Int64, count: Int64): ParameterizedRedisCommand<ArrayList<String>> {
        return sortedSetCommandsBuilderImpl.zrevrangeByScore(key, min, max, offset, count)
    }

    public static func zrevrangeByScore(key: String, min: Float64, max: Float64): ParameterizedRedisCommand<ArrayList<String>> {
        return sortedSetCommandsBuilderImpl.zrevrangeByScore(key, min, max)
    }

    public static func zrevrangeByScore(key: String, min: Float64, max: Float64, offset: Int64, count: Int64): ParameterizedRedisCommand<ArrayList<String>> {
        return sortedSetCommandsBuilderImpl.zrevrangeByScore(key, min, max, offset, count)
    }

    public static func zrevrangeByScoreWithScores(key: String, min: String, max: String): ParameterizedRedisCommand<ArrayList<(String, 
        Float64)>> {
        return sortedSetCommandsBuilderImpl.zrevrangeByScoreWithScores(key, min, max)
    }

    public static func zrevrangeByScoreWithScores(key: String, min: String, max: String, offset: Int64, count: Int64): ParameterizedRedisCommand<ArrayList<(String, 
        Float64)>> {
        return sortedSetCommandsBuilderImpl.zrevrangeByScoreWithScores(key, min, max, offset, count)
    }

    public static func zrevrangeByScoreWithScores(key: String, min: Float64, max: Float64): ParameterizedRedisCommand<ArrayList<(String, 
        Float64)>> {
        return sortedSetCommandsBuilderImpl.zrevrangeByScoreWithScores(key, min, max)
    }

    public static func zrevrangeByScoreWithScores(key: String, min: Float64, max: Float64, offset: Int64, count: Int64): ParameterizedRedisCommand<ArrayList<(String, 
        Float64)>> {
        return sortedSetCommandsBuilderImpl.zrevrangeByScoreWithScores(key, min, max, offset, count)
    }

    public static func zrevrank(key: String, member: String): ParameterizedRedisCommand<?Int64> {
        return sortedSetCommandsBuilderImpl.zrevrank(key, member)
    }

    public static func zrevrankWithScore(key: String, member: String): ParameterizedRedisCommand<?(Int64, Float64)> {
        return sortedSetCommandsBuilderImpl.zrevrankWithScore(key, member)
    }

    public static func zscan(key: String, cursor: String): ParameterizedRedisCommand<(String, ArrayList<(String, 
        Float64)>)> {
        return sortedSetCommandsBuilderImpl.zscan(key, cursor)
    }

    public static func zscan(key: String, cursor: String, params: ScanParams): ParameterizedRedisCommand<(String, 
        ArrayList<(String, Float64)>)> {
        return sortedSetCommandsBuilderImpl.zscan(key, cursor, params)
    }

    public static func zunion(params: ZParams, keys: Array<String>): ParameterizedRedisCommand<ArrayList<String>> {
        return sortedSetCommandsBuilderImpl.zunion(params, keys)
    }

    public static func zunionWithScores(params: ZParams, keys: Array<String>): ParameterizedRedisCommand<ArrayList<(String, 
        Float64)>> {
        return sortedSetCommandsBuilderImpl.zunionWithScores(params, keys)
    }

    public static func zunionstore(dstKey: String, keys: Array<String>): ParameterizedRedisCommand<Int64> {
        return sortedSetCommandsBuilderImpl.zunionstore(dstKey, keys)
    }

    public static func zunionstore(dstKey: String, params: ZParams, keys: Array<String>): ParameterizedRedisCommand<Int64> {
        return sortedSetCommandsBuilderImpl.zunionstore(dstKey, params, keys)
    }

    public static func xack(key: String, group: String, ids: Array<StreamEntryID>): ParameterizedRedisCommand<Int64> {
        return streamCommandsBuilderImpl.xack(key, group, ids)
    }

    public static func xadd(key: String, hash: Map<String, String>): ParameterizedRedisCommand<?StreamEntryID> {
        return streamCommandsBuilderImpl.xadd(key, hash)
    }

    public static func xadd(key: String, id: StreamEntryID, hash: Map<String, String>): ParameterizedRedisCommand<?StreamEntryID> {
        return streamCommandsBuilderImpl.xadd(key, id, hash)
    }

    public static func xadd(key: String, params: XAddParams, hash: Map<String, String>): ParameterizedRedisCommand<?StreamEntryID> {
        return streamCommandsBuilderImpl.xadd(key, params, hash)
    }

    public static func xautoclaim(
        key: String,
        group: String,
        consumerName: String,
        minIdleTime: Int64,
        start: StreamEntryID,
        params: XAutoClaimParams
    ): ParameterizedRedisCommand<(StreamEntryID, ArrayList<StreamEntry>)> {
        return streamCommandsBuilderImpl.xautoclaim(key, group, consumerName, minIdleTime, start, params)
    }

    public static func xautoclaimJustId(
        key: String,
        group: String,
        consumerName: String,
        minIdleTime: Int64,
        start: StreamEntryID,
        params: XAutoClaimParams
    ): ParameterizedRedisCommand<(StreamEntryID, ArrayList<StreamEntryID>)> {
        return streamCommandsBuilderImpl.xautoclaimJustId(key, group, consumerName, minIdleTime, start, params)
    }

    public static func xclaim(
        key: String,
        group: String,
        consumerName: String,
        minIdleTime: Int64,
        params: XClaimParams,
        ids: Array<StreamEntryID>
    ): ParameterizedRedisCommand<ArrayList<StreamEntry>> {
        return streamCommandsBuilderImpl.xclaim(key, group, consumerName, minIdleTime, params, ids)
    }

    public static func xclaimJustId(
        key: String,
        group: String,
        consumerName: String,
        minIdleTime: Int64,
        params: XClaimParams,
        ids: Array<StreamEntryID>
    ): ParameterizedRedisCommand<ArrayList<StreamEntryID>> {
        return streamCommandsBuilderImpl.xclaimJustId(key, group, consumerName, minIdleTime, params, ids)
    }

    public static func xdel(key: String, ids: Array<StreamEntryID>): ParameterizedRedisCommand<Int64> {
        return streamCommandsBuilderImpl.xdel(key, ids)
    }

    public static func xgroupCreate(key: String, groupName: String, makeStream: Bool): ParameterizedRedisCommand<String> {
        return streamCommandsBuilderImpl.xgroupCreate(key, groupName, makeStream)
    }

    public static func xgroupCreate(key: String, groupName: String, id: StreamEntryID, makeStream: Bool): ParameterizedRedisCommand<String> {
        return streamCommandsBuilderImpl.xgroupCreate(key, groupName, id, makeStream)
    }

    public static func xgroupCreateConsumer(key: String, groupName: String, consumerName: String): ParameterizedRedisCommand<Bool> {
        return streamCommandsBuilderImpl.xgroupCreateConsumer(key, groupName, consumerName)
    }

    public static func xgroupDelConsumer(key: String, groupName: String, consumerName: String): ParameterizedRedisCommand<Int64> {
        return streamCommandsBuilderImpl.xgroupDelConsumer(key, groupName, consumerName)
    }

    public static func xgroupDestroy(key: String, groupName: String): ParameterizedRedisCommand<Int64> {
        return streamCommandsBuilderImpl.xgroupDestroy(key, groupName)
    }

    public static func xgroupSetID(key: String, groupName: String, id: StreamEntryID): ParameterizedRedisCommand<String> {
        return streamCommandsBuilderImpl.xgroupSetID(key, groupName, id)
    }

    public static func xinfoConsumers(key: String, group: String): ParameterizedRedisCommand<ArrayList<StreamConsumerInfo>> {
        return streamCommandsBuilderImpl.xinfoConsumers(key, group)
    }

    public static func xinfoGroups(key: String): ParameterizedRedisCommand<ArrayList<StreamGroupInfo>> {
        return streamCommandsBuilderImpl.xinfoGroups(key)
    }

    public static func xinfoStream(key: String): ParameterizedRedisCommand<StreamInfo> {
        return streamCommandsBuilderImpl.xinfoStream(key)
    }

    public static func xinfoStreamFull(key: String): ParameterizedRedisCommand<StreamFullInfo> {
        return streamCommandsBuilderImpl.xinfoStreamFull(key)
    }

    public static func xinfoStreamFull(key: String, count: Int64): ParameterizedRedisCommand<StreamFullInfo> {
        return streamCommandsBuilderImpl.xinfoStreamFull(key, count)
    }

    public static func xlen(key: String): ParameterizedRedisCommand<Int64> {
        return streamCommandsBuilderImpl.xlen(key)
    }

    public static func xpending(key: String, groupName: String): ParameterizedRedisCommand<StreamPendingSummary> {
        return streamCommandsBuilderImpl.xpending(key, groupName)
    }

    public static func xpending(key: String, groupName: String, params: XPendingParams): ParameterizedRedisCommand<ArrayList<StreamPendingEntry>> {
        return streamCommandsBuilderImpl.xpending(key, groupName, params)
    }

    public static func xrange(key: String, start: ?StreamEntryID, end: ?StreamEntryID): ParameterizedRedisCommand<ArrayList<StreamEntry>> {
        return streamCommandsBuilderImpl.xrange(key, start, end)
    }

    public static func xrange(key: String, start: ?StreamEntryID, end: ?StreamEntryID, count: Int64): ParameterizedRedisCommand<ArrayList<StreamEntry>> {
        return streamCommandsBuilderImpl.xrange(key, start, end, count)
    }

    public static func xrange(key: String, start: String, end: String): ParameterizedRedisCommand<ArrayList<StreamEntry>> {
        return streamCommandsBuilderImpl.xrange(key, start, end)
    }

    public static func xrange(key: String, start: String, end: String, count: Int64): ParameterizedRedisCommand<ArrayList<StreamEntry>> {
        return streamCommandsBuilderImpl.xrange(key, start, end, count)
    }

    public static func xread(xreadParams: XReadParams, streams: Map<String, StreamEntryID>): ParameterizedRedisCommand<?ArrayList<(String, 
        ArrayList<StreamEntry>)>> {
        return streamCommandsBuilderImpl.xread(xreadParams, streams)
    }

    public static func xreadGroup(
        groupName: String,
        consumer: String,
        params: XReadGroupParams,
        streams: Map<String, StreamEntryID>
    ): ParameterizedRedisCommand<?ArrayList<(String, ArrayList<StreamEntry>)>> {
        return streamCommandsBuilderImpl.xreadGroup(groupName, consumer, params, streams)
    }

    public static func xrevrange(key: String, end: ?StreamEntryID, start: ?StreamEntryID): ParameterizedRedisCommand<ArrayList<StreamEntry>> {
        return streamCommandsBuilderImpl.xrevrange(key, end, start)
    }

    public static func xrevrange(key: String, end: ?StreamEntryID, start: ?StreamEntryID, count: Int64): ParameterizedRedisCommand<ArrayList<StreamEntry>> {
        return streamCommandsBuilderImpl.xrevrange(key, end, start, count)
    }

    public static func xrevrange(key: String, end: String, start: String): ParameterizedRedisCommand<ArrayList<StreamEntry>> {
        return streamCommandsBuilderImpl.xrevrange(key, end, start)
    }

    public static func xrevrange(key: String, end: String, start: String, count: Int64): ParameterizedRedisCommand<ArrayList<StreamEntry>> {
        return streamCommandsBuilderImpl.xrevrange(key, end, start, count)
    }

    public static func xtrim(key: String, maxLen: Int64, approximate: Bool): ParameterizedRedisCommand<Int64> {
        return streamCommandsBuilderImpl.xtrim(key, maxLen, approximate)
    }

    public static func xtrim(key: String, params: XTrimParams): ParameterizedRedisCommand<Int64> {
        return streamCommandsBuilderImpl.xtrim(key, params)
    }

    public static func set(key: String, value: String): ParameterizedRedisCommand<String> {
        return stringCommandsBuilder.set(key, value)
    }

    public static func set(key: String, value: String, params: SetParams): ParameterizedRedisCommand<?String> {
        return stringCommandsBuilder.set(key, value, params)
    }

    public static func get(key: String): ParameterizedRedisCommand<?String> {
        return stringCommandsBuilder.get(key)
    }

    public static func setGet(key: String, value: String): ParameterizedRedisCommand<?String> {
        return stringCommandsBuilder.setGet(key, value)
    }

    public static func setGet(key: String, value: String, params: SetParams): ParameterizedRedisCommand<?String> {
        return stringCommandsBuilder.setGet(key, value, params)
    }

    public static func getDel(key: String): ParameterizedRedisCommand<?String> {
        return stringCommandsBuilder.getDel(key)
    }

    public static func getEx(key: String, params: GetExParams): ParameterizedRedisCommand<?String> {
        return stringCommandsBuilder.getEx(key, params)
    }

    public static func setrange(key: String, offset: Int64, value: String): ParameterizedRedisCommand<Int64> {
        return stringCommandsBuilder.setrange(key, offset, value)
    }

    public static func getrange(key: String, startOffset: Int64, endOffset: Int64): ParameterizedRedisCommand<?String> {
        return stringCommandsBuilder.getrange(key, startOffset, endOffset)
    }

    public static func getSet(key: String, value: String): ParameterizedRedisCommand<?String> {
        return stringCommandsBuilder.getSet(key, value)
    }

    public static func setnx(key: String, value: String): ParameterizedRedisCommand<Int64> {
        return stringCommandsBuilder.setnx(key, value)
    }

    public static func setex(key: String, seconds: Int64, value: String): ParameterizedRedisCommand<String> {
        return stringCommandsBuilder.setex(key, seconds, value)
    }

    public static func psetex(key: String, milliseconds: Int64, value: String): ParameterizedRedisCommand<String> {
        return stringCommandsBuilder.psetex(key, milliseconds, value)
    }

    public static func mget(keys: Array<String>): ParameterizedRedisCommand<Array<?String>> {
        return stringCommandsBuilder.mget(keys)
    }

    public static func mset(keysvalues: Array<String>): ParameterizedRedisCommand<String> {
        return stringCommandsBuilder.mset(keysvalues)
    }

    public static func msetnx(keysvalues: Array<String>): ParameterizedRedisCommand<Int64> {
        return stringCommandsBuilder.msetnx(keysvalues)
    }

    public static func incr(key: String): ParameterizedRedisCommand<Int64> {
        return stringCommandsBuilder.incr(key)
    }

    public static func incrBy(key: String, increment: Int64): ParameterizedRedisCommand<Int64> {
        return stringCommandsBuilder.incrBy(key, increment)
    }

    public static func incrByFloat(key: String, increment: Float64): ParameterizedRedisCommand<Float64> {
        return stringCommandsBuilder.incrByFloat(key, increment)
    }

    public static func decr(key: String): ParameterizedRedisCommand<Int64> {
        return stringCommandsBuilder.decr(key)
    }

    public static func decrBy(key: String, decrement: Int64): ParameterizedRedisCommand<Int64> {
        return stringCommandsBuilder.decrBy(key, decrement)
    }

    public static func append(key: String, value: String): ParameterizedRedisCommand<Int64> {
        return stringCommandsBuilder.append(key, value)
    }

    public static func substr(key: String, start: Int64, end: Int64): ParameterizedRedisCommand<?String> {
        return stringCommandsBuilder.substr(key, start, end)
    }

    public static func strlen(key: String): ParameterizedRedisCommand<Int64> {
        return stringCommandsBuilder.strlen(key)
    }

    public static func multi(): ParameterizedRedisCommand<String> {
        return transactionCommandsBuilder.multi()
    }

    public static func exec(): ParameterizedRedisCommand<ArrayList<RedisMessage>> {
        return transactionCommandsBuilder.exec()
    }

    public static func discard(): ParameterizedRedisCommand<String> {
        return transactionCommandsBuilder.discard()
    }

    public static func watch(keys: Array<String>): ParameterizedRedisCommand<String> {
        return transactionCommandsBuilder.watch(keys)
    }

    public static func unwatch(): ParameterizedRedisCommand<String> {
        return transactionCommandsBuilder.unwatch()
    }

    public static func spublish(channel: String, message: String): ParameterizedRedisCommand<Int64> {
        let commandArgs = CommandArgs().key(channel).add(message)
        return ParameterizedRedisCommand<Int64>(
            CommandType.SPUBLISH,
            commandArgs,
            ResponseBuilderFactory.integerBuilder
        )
    }
}
