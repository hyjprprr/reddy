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

package redis_sdk.client

/**
 * UnifiedRedisClient, 用于执行哨兵模式、集群模式、单实例模式都支持的命令。
 */
public open class UnifiedRedisClient <: UnifiedRedisCommands & Resource {
    private let clientConfig: RedisClientConfigBase

    private let commandExecutor: CommandExecutor

    private let bitMapCommands: BitMapCommandsImpl

    private let functionCommands: FunctionCommandsImpl

    private let geospatialCommands: GeospatialCommandsImpl

    private let hyperLogLogCommands: HyperLogLogCommandsImpl

    private let keyCommands: KeyCommandsImpl

    private let listCommands: ListCommandsImpl

    private let hashCommands: HashCommandsImpl

    private let scriptCommands: ScriptCommandsImpl

    private let setCommands: SetCommandsImpl

    private let sortedSetCommands: SortedSetCommandsImpl

    private let streamCommands: StreamCommandsImpl

    private let stringCommands: StringCommandsImpl

    private let jsonCommands: JsonCommandsImpl

    private let bloomFilterCommands: BloomFilterCommandsImpl

    private let cuckooFilterCommands: CuckooFilterCommandsImpl

    private let searchCommands: SearchCommandsImpl

    public init(clientConfig: RedisClientConfigBase, commandExecutor: CommandExecutor) {
        this.clientConfig = clientConfig
        this.commandExecutor = commandExecutor
        this.bitMapCommands = BitMapCommandsImpl(commandExecutor)
        this.functionCommands = FunctionCommandsImpl(commandExecutor)
        this.geospatialCommands = GeospatialCommandsImpl(commandExecutor)
        this.hyperLogLogCommands = HyperLogLogCommandsImpl(commandExecutor)
        this.keyCommands = KeyCommandsImpl(commandExecutor)
        this.listCommands = ListCommandsImpl(commandExecutor)
        this.hashCommands = HashCommandsImpl(commandExecutor)
        this.scriptCommands = ScriptCommandsImpl(commandExecutor)
        this.setCommands = SetCommandsImpl(commandExecutor)
        this.sortedSetCommands = SortedSetCommandsImpl(commandExecutor)
        this.streamCommands = StreamCommandsImpl(commandExecutor)
        this.stringCommands = StringCommandsImpl(commandExecutor)
        this.jsonCommands = JsonCommandsImpl(commandExecutor)
        this.bloomFilterCommands = BloomFilterCommandsImpl(commandExecutor)
        this.cuckooFilterCommands = CuckooFilterCommandsImpl(commandExecutor)
        this.searchCommands = SearchCommandsImpl(commandExecutor)
    }

    public func getCommandExecutor(): CommandExecutor {
        return this.commandExecutor
    }

    public func getClientConfig(): RedisClientConfigBase {
        return clientConfig
    }

    public func isClosed(): Bool {
        this.commandExecutor.isClosed()
    }

    public func close() {
        this.commandExecutor.close()
    }

    public func getBitMapCommands(): BitMapCommands {
        return this.bitMapCommands
    }

    public func getKeyCommands(): KeyCommands {
        return this.keyCommands
    }

    public func getListCommands(): ListCommands {
        return this.listCommands
    }

    public func getHashCommands(): HashCommands {
        return this.hashCommands
    }

    public func getSetCommands(): SetCommands {
        return this.setCommands
    }

    public func getSortedSetCommands(): SortedSetCommands {
        return this.sortedSetCommands
    }

    public func getStringCommands(): StringCommands {
        return this.stringCommands
    }

    public open func ping(): String {
        let command = RedisCommandBuilder.ping()
        return commandExecutor.broadcastCommand(command)
    }

    public open func flushDB(): String {
        let command = RedisCommandBuilder.flushDB()
        return commandExecutor.broadcastCommand(command)
    }

    public open func flushAll(): String {
        let command = RedisCommandBuilder.flushAll()
        return commandExecutor.broadcastCommand(command)
    }

    public open func configSet(parameter: String, value: String): String {
        let command = RedisCommandBuilder.configSet(parameter, value)
        return commandExecutor.broadcastCommand(command)
    }

    public open func publish(channel: String, message: String): Int64 {
        let command = RedisCommandBuilder.publish(channel, message)
        return commandExecutor.executeCommand<Int64>(command)
    }

    public func bitcount(key: String): Int64 {
        checkIsInMulti()
        return bitMapCommands.bitcount(key)
    }

    public func bitcount(key: String, start: Int64, end: Int64): Int64 {
        checkIsInMulti()
        return bitMapCommands.bitcount(key, start, end)
    }

    public func bitcount(key: String, start: Int64, end: Int64, option: BitCountOption): Int64 {
        checkIsInMulti()
        return bitMapCommands.bitcount(key, start, end, option)
    }

    public func bitfield(key: String, arguments: Array<String>): ?ArrayList<Int64> {
        checkIsInMulti()
        return bitMapCommands.bitfield(key, arguments)
    }

    public func bitfieldReadonly(key: String, arguments: Array<String>): ArrayList<Int64> {
        checkIsInMulti()
        return bitMapCommands.bitfieldReadonly(key, arguments)
    }

    public func bitop(op: BitOP, destKey: String, srcKeys: Array<String>): Int64 {
        checkIsInMulti()
        return bitMapCommands.bitop(op, destKey, srcKeys)
    }

    public func bitpos(key: String, value: Bool): Int64 {
        checkIsInMulti()
        return bitMapCommands.bitpos(key, value)
    }

    public func bitpos(key: String, value: Bool, params: BitPosParams): Int64 {
        checkIsInMulti()
        return bitMapCommands.bitpos(key, value, params)
    }

    public func getbit(key: String, offset: Int64): Bool {
        checkIsInMulti()
        return bitMapCommands.getbit(key, offset)
    }

    public func setbit(key: String, offset: Int64, value: Bool): Bool {
        checkIsInMulti()
        return bitMapCommands.setbit(key, offset, value)
    }

    public func fcall(name: String, keys: ArrayList<String>, args: ArrayList<String>): ?Any {
        checkIsInMulti()
        return functionCommands.fcall(name, keys, args)
    }

    public func fcallReadonly(name: String, keys: ArrayList<String>, args: ArrayList<String>): ?Any {
        checkIsInMulti()
        return functionCommands.fcallReadonly(name, keys, args)
    }

    public func functionDelete(libraryName: String): String {
        checkIsInMulti()
        return functionCommands.functionDelete(libraryName)
    }

    public func functionDump(): Array<Byte> {
        checkIsInMulti()
        return functionCommands.functionDump()
    }

    public func functionFlush(): String {
        checkIsInMulti()
        return functionCommands.functionFlush()
    }

    public func functionFlush(flushMode: FlushMode): String {
        checkIsInMulti()
        return functionCommands.functionFlush(flushMode)
    }

    public func functionKill(): String {
        checkIsInMulti()
        return functionCommands.functionKill()
    }

    public func functionList(): ArrayList<LibraryInfo> {
        checkIsInMulti()
        return functionCommands.functionList()
    }

    public func functionList(libraryNamePattern: String): ArrayList<LibraryInfo> {
        checkIsInMulti()
        return functionCommands.functionList(libraryNamePattern)
    }

    public func functionListWithCode(): ArrayList<LibraryInfo> {
        checkIsInMulti()
        return functionCommands.functionListWithCode()
    }

    public func functionListWithCode(libraryNamePattern: String): ArrayList<LibraryInfo> {
        checkIsInMulti()
        return functionCommands.functionListWithCode(libraryNamePattern)
    }

    public func functionLoad(functionCode: String): String {
        checkIsInMulti()
        return functionCommands.functionLoad(functionCode)
    }

    public func functionLoadReplace(functionCode: String): String {
        checkIsInMulti()
        return functionCommands.functionLoadReplace(functionCode)
    }

    public func functionRestore(serializedValue: Array<Byte>): String {
        checkIsInMulti()
        return functionCommands.functionRestore(serializedValue)
    }

    public func functionRestore(serializedValue: Array<Byte>, policy: FunctionRestorePolicy): String {
        checkIsInMulti()
        return functionCommands.functionRestore(serializedValue, policy)
    }

    public func functionStats(): FunctionStats {
        checkIsInMulti()
        return functionCommands.functionStats()
    }

    public func geoadd(key: String, longitude: Float64, latitude: Float64, member: String): Int64 {
        checkIsInMulti()
        return geospatialCommands.geoadd(key, longitude, latitude, member)
    }

    public func geoadd(key: String, memberCoordinateMap: Map<String, GeoCoordinate>, params: GeoAddParams): Int64 {
        checkIsInMulti()
        return geospatialCommands.geoadd(key, memberCoordinateMap, params)
    }

    public func geoadd(key: String, memberCoordinateMap: Map<String, GeoCoordinate>): Int64 {
        checkIsInMulti()
        return geospatialCommands.geoadd(key, memberCoordinateMap)
    }

    public func geodist(key: String, member1: String, member2: String, geoUnit: GeoUnit): ?Float64 {
        checkIsInMulti()
        return geospatialCommands.geodist(key, member1, member2, geoUnit)
    }

    public func geodist(key: String, member1: String, member2: String): ?Float64 {
        checkIsInMulti()
        return geospatialCommands.geodist(key, member1, member2)
    }

    public func geohash(key: String, members: Array<String>): ArrayList<?String> {
        checkIsInMulti()
        return geospatialCommands.geohash(key, members)
    }

    public func geopos(key: String, members: Array<String>): ArrayList<?GeoCoordinate> {
        checkIsInMulti()
        return geospatialCommands.geopos(key, members)
    }

    public func georadius(
        key: String,
        longitude: Float64,
        latitude: Float64,
        radius: Float64,
        geoUnit: GeoUnit,
        params: GeoRadiusParam
    ): ArrayList<GeoRadiusResponse> {
        checkIsInMulti()
        return geospatialCommands.georadius(key, longitude, latitude, radius, geoUnit, params)
    }

    public func georadius(
        key: String,
        longitude: Float64,
        latitude: Float64,
        radius: Float64,
        geoUnit: GeoUnit
    ): ArrayList<GeoRadiusResponse> {
        checkIsInMulti()
        return geospatialCommands.georadius(key, longitude, latitude, radius, geoUnit)
    }

    public func georadiusStore(
        key: String,
        longitude: Float64,
        latitude: Float64,
        radius: Float64,
        geoUnit: GeoUnit,
        store: GeoRadiusStoreParam,
        params: GeoRadiusParam
    ): Int64 {
        checkIsInMulti()
        return geospatialCommands.georadiusStore(key, longitude, latitude, radius, geoUnit, store, params)
    }

    public func georadiusStore(
        key: String,
        longitude: Float64,
        latitude: Float64,
        radius: Float64,
        geoUnit: GeoUnit,
        store: GeoRadiusStoreParam
    ): Int64 {
        checkIsInMulti()
        return geospatialCommands.georadiusStore(key, longitude, latitude, radius, geoUnit, store)
    }

    public func georadiusReadonly(
        key: String,
        longitude: Float64,
        latitude: Float64,
        radius: Float64,
        geoUnit: GeoUnit,
        params: GeoRadiusParam
    ): ArrayList<GeoRadiusResponse> {
        checkIsInMulti()
        return geospatialCommands.georadiusReadonly(key, longitude, latitude, radius, geoUnit, params)
    }

    public func georadiusReadonly(
        key: String,
        longitude: Float64,
        latitude: Float64,
        radius: Float64,
        geoUnit: GeoUnit
    ): ArrayList<GeoRadiusResponse> {
        checkIsInMulti()
        return geospatialCommands.georadiusReadonly(key, longitude, latitude, radius, geoUnit)
    }

    public func georadiusByMember(
        key: String,
        member: String,
        radius: Float64,
        unit: GeoUnit,
        params: GeoRadiusParam
    ): ArrayList<GeoRadiusResponse> {
        checkIsInMulti()
        return geospatialCommands.georadiusByMember(key, member, radius, unit, params)
    }

    public func georadiusByMember(
        key: String,
        member: String,
        radius: Float64,
        unit: GeoUnit
    ): ArrayList<GeoRadiusResponse> {
        checkIsInMulti()
        return geospatialCommands.georadiusByMember(key, member, radius, unit)
    }

    public func georadiusByMemberStore(
        key: String,
        member: String,
        radius: Float64,
        unit: GeoUnit,
        store: GeoRadiusStoreParam,
        params: GeoRadiusParam
    ): Int64 {
        checkIsInMulti()
        return geospatialCommands.georadiusByMemberStore(key, member, radius, unit, store, params)
    }

    public func georadiusByMemberStore(
        key: String,
        member: String,
        radius: Float64,
        unit: GeoUnit,
        store: GeoRadiusStoreParam
    ): Int64 {
        checkIsInMulti()
        return geospatialCommands.georadiusByMemberStore(key, member, radius, unit, store)
    }

    public func georadiusByMemberReadonly(
        key: String,
        member: String,
        radius: Float64,
        unit: GeoUnit,
        params: GeoRadiusParam
    ): ArrayList<GeoRadiusResponse> {
        checkIsInMulti()
        return geospatialCommands.georadiusByMemberReadonly(key, member, radius, unit, params)
    }

    public func georadiusByMemberReadonly(
        key: String,
        member: String,
        radius: Float64,
        unit: GeoUnit
    ): ArrayList<GeoRadiusResponse> {
        checkIsInMulti()
        return geospatialCommands.georadiusByMemberReadonly(key, member, radius, unit)
    }

    public func geosearch(key: String, member: String, radius: Float64, unit: GeoUnit): ArrayList<GeoRadiusResponse> {
        checkIsInMulti()
        return geospatialCommands.geosearch(key, member, radius, unit)
    }

    public func geosearch(key: String, coord: GeoCoordinate, radius: Float64, unit: GeoUnit): ArrayList<GeoRadiusResponse> {
        checkIsInMulti()
        return geospatialCommands.geosearch(key, coord, radius, unit)
    }

    public func geosearch(key: String, member: String, width: Float64, height: Float64, unit: GeoUnit): ArrayList<GeoRadiusResponse> {
        checkIsInMulti()
        return geospatialCommands.geosearch(key, member, width, height, unit)
    }

    public func geosearch(key: String, coord: GeoCoordinate, width: Float64, height: Float64, unit: GeoUnit): ArrayList<GeoRadiusResponse> {
        checkIsInMulti()
        return geospatialCommands.geosearch(key, coord, width, height, unit)
    }

    public func geosearch(key: String, params: GeoSearchParam): ArrayList<GeoRadiusResponse> {
        checkIsInMulti()
        return geospatialCommands.geosearch(key, params)
    }

    public func geosearchStore(dest: String, src: String, member: String, radius: Float64, unit: GeoUnit): Int64 {
        checkIsInMulti()
        return geospatialCommands.geosearchStore(dest, src, member, radius, unit)
    }

    public func geosearchStore(dest: String, src: String, coord: GeoCoordinate, radius: Float64, unit: GeoUnit): Int64 {
        checkIsInMulti()
        return geospatialCommands.geosearchStore(dest, src, coord, radius, unit)
    }

    public func geosearchStore(dest: String, src: String, member: String, width: Float64, height: Float64, unit: GeoUnit): Int64 {
        checkIsInMulti()
        return geospatialCommands.geosearchStore(dest, src, member, width, height, unit)
    }

    public func geosearchStore(
        dest: String,
        src: String,
        coord: GeoCoordinate,
        width: Float64,
        height: Float64,
        unit: GeoUnit
    ): Int64 {
        checkIsInMulti()
        return geospatialCommands.geosearchStore(dest, src, coord, width, height, unit)
    }

    public func geosearchStore(dest: String, src: String, params: GeoSearchParam): Int64 {
        checkIsInMulti()
        return geospatialCommands.geosearchStore(dest, src, params)
    }

    public func geosearchStoreStoreDist(dest: String, src: String, params: GeoSearchParam): Int64 {
        checkIsInMulti()
        return geospatialCommands.geosearchStoreStoreDist(dest, src, params)
    }

    public func pfadd(key: String, elements: Array<String>): Bool {
        checkIsInMulti()
        return hyperLogLogCommands.pfadd(key, elements)
    }

    public func pfcount(keys: Array<String>): Int64 {
        checkIsInMulti()
        return hyperLogLogCommands.pfcount(keys)
    }

    public func pfmerge(destkey: String, sourcekeys: Array<String>): String {
        checkIsInMulti()
        return hyperLogLogCommands.pfmerge(destkey, sourcekeys)
    }

    public func jsonset(key: String, path: String, value: String): String {
        checkIsInMulti()
        return jsonCommands.jsonset(key, path, value)
    }

    public func jsonset(key: String, path: String, value: String, params: JsonSetParams): ?String {
        checkIsInMulti()
        return jsonCommands.jsonset(key, path, value, params)
    }

    public func jsonmset(keyspathsvalues: Array<(String, String, String)>): String {
        checkIsInMulti()
        return jsonCommands.jsonmset(keyspathsvalues)
    }

    public func jsonget(key: String): ?String {
        checkIsInMulti()
        return jsonCommands.jsonget(key)
    }

    public func jsonget(key: String, path: String): ?String {
        checkIsInMulti()
        return jsonCommands.jsonget(key, path)
    }

    public func jsonget(key: String, path: String, params: JsonGetParams): ?String {
        checkIsInMulti()
        return jsonCommands.jsonget(key, path, params)
    }

    public func jsonmget(keys: Array<String>, path: String): ArrayList<?String> {
        checkIsInMulti()
        return jsonCommands.jsonmget(keys, path)
    }

    public func jsonArrAppend(key: String, path: String, values: Array<String>): ArrayList<?Int64> {
        checkIsInMulti()
        return jsonCommands.jsonArrAppend(key, path, values)
    }

    public func jsonArrIndex(key: String, path: String, value: String): ArrayList<?Int64> {
        checkIsInMulti()
        return jsonCommands.jsonArrIndex(key, path, value)
    }

    public func jsonArrIndex(key: String, path: String, value: String, start: Int64): ArrayList<?Int64> {
        checkIsInMulti()
        return jsonCommands.jsonArrIndex(key, path, value, start)
    }

    public func jsonArrIndex(key: String, path: String, value: String, start: Int64, end: Int64): ArrayList<?Int64> {
        checkIsInMulti()
        return jsonCommands.jsonArrIndex(key, path, value, start, end)
    }

    public func jsonArrInsert(key: String, path: String, index: Int64, values: Array<String>): ArrayList<?Int64> {
        checkIsInMulti()
        return jsonCommands.jsonArrInsert(key, path, index, values)
    }

    public func jsonArrLen(key: String, path: String): ArrayList<?Int64> {
        checkIsInMulti()
        return jsonCommands.jsonArrLen(key, path)
    }

    public func jsonArrPop(key: String, path: String): ArrayList<?String> {
        checkIsInMulti()
        return jsonCommands.jsonArrPop(key, path)
    }

    public func jsonArrPop(key: String, path: String, index: Int64): ArrayList<?String> {
        checkIsInMulti()
        return jsonCommands.jsonArrPop(key, path, index)
    }

    public func jsonArrTrim(key: String, path: String, start: Int64, stop: Int64): ArrayList<?Int64> {
        checkIsInMulti()
        return jsonCommands.jsonArrTrim(key, path, start, stop)
    }

    public func jsonClear(key: String, path: String): Int64 {
        checkIsInMulti()
        return jsonCommands.jsonClear(key, path)
    }

    public func jsonDebug(key: String, path: String, params: JsonDebugParams): ArrayList<Int64> {
        checkIsInMulti()
        return jsonCommands.jsonDebug(key, path, params)
    }

    public func jsonDel(key: String, path: String): Int64 {
        checkIsInMulti()
        return jsonCommands.jsonDel(key, path)
    }

    public func jsonMerge(key: String, path: String, value: String): String {
        checkIsInMulti()
        return jsonCommands.jsonMerge(key, path, value)
    }

    public func jsonNumIncrBy(key: String, path: String, value: Int64): ArrayList<?Int64> {
        checkIsInMulti()
        return jsonCommands.jsonNumIncrBy(key, path, value)
    }

    public func jsonNumIncrBy(key: String, path: String, value: Float64): ArrayList<?Float64> {
        checkIsInMulti()
        return jsonCommands.jsonNumIncrBy(key, path, value)
    }

    public func jsonNumMultBy(key: String, path: String, value: Int64): ArrayList<?Int64> {
        checkIsInMulti()
        return jsonCommands.jsonNumMultBy(key, path, value)
    }

    public func jsonNumMultBy(key: String, path: String, value: Float64): ArrayList<?Float64> {
        checkIsInMulti()
        return jsonCommands.jsonNumMultBy(key, path, value)
    }

    public func jsonObjKeys(key: String): ArrayList<String> {
        checkIsInMulti()
        return jsonCommands.jsonObjKeys(key)
    }

    public func jsonObjKeys(key: String, path: String): ArrayList<?ArrayList<String>> {
        checkIsInMulti()
        return jsonCommands.jsonObjKeys(key, path)
    }

    public func jsonObjLen(key: String): ?Int64 {
        checkIsInMulti()
        return jsonCommands.jsonObjLen(key)
    }

    public func jsonObjLen(key: String, path: String): ArrayList<?Int64> {
        checkIsInMulti()
        return jsonCommands.jsonObjLen(key, path)
    }

    public func jsonStrAppend(key: String, path: String, value: String): ArrayList<?Int64> {
        checkIsInMulti()
        return jsonCommands.jsonStrAppend(key, path, value)
    }

    public func jsonStrLen(key: String, path: String): ArrayList<?Int64> {
        checkIsInMulti()
        return jsonCommands.jsonStrLen(key, path)
    }

    public func jsonToggle(key: String, path: String): ArrayList<?Int64> {
        checkIsInMulti()
        return jsonCommands.jsonToggle(key, path)
    }

    public func jsonType(key: String, path: String): ArrayList<?ArrayList<String>> {
        checkIsInMulti()
        return jsonCommands.jsonType(key, path)
    }

    public func jsonResp(key: String, path: String): String {
        checkIsInMulti()
        return jsonCommands.jsonResp(key, path)
    }

    public func jsonResp(key: String): String {
        checkIsInMulti()
        return jsonCommands.jsonResp(key)
    }

    public func bfadd(key: String, item: String): Bool {
        checkIsInMulti()
        return bloomFilterCommands.bfadd(key, item)
    }

    public func bfcard(key: String): Int64 {
        checkIsInMulti()
        return bloomFilterCommands.bfcard(key)
    }

    public func bfexists(key: String, item: String): Bool {
        checkIsInMulti()
        return bloomFilterCommands.bfexists(key, item)
    }

    public func bfinfo(key: String): BloomFilterInfo {
        checkIsInMulti()
        return bloomFilterCommands.bfinfo(key)
    }

    public func bfinfo(key: String, section: BloomFilterInfoSection): Int64 {
        checkIsInMulti()
        return bloomFilterCommands.bfinfo(key, section)
    }

    public func bfinsert(key: String, items: Array<String>): ArrayList<Bool> {
        checkIsInMulti()
        return bloomFilterCommands.bfinsert(key, items)
    }

    public func bfinsert(key: String, items: Array<String>, params: BloomFilterInsertParams): ArrayList<Bool> {
        checkIsInMulti()
        return bloomFilterCommands.bfinsert(key, items, params)
    }

    public func bfloadchunk(key: String, iterator: Int64, data: Array<Byte>): String {
        checkIsInMulti()
        return bloomFilterCommands.bfloadchunk(key, iterator, data)
    }

    public func bfmadd(key: String, items: Array<String>): ArrayList<Bool> {
        checkIsInMulti()
        return bloomFilterCommands.bfmadd(key, items)
    }

    public func bfmexists(key: String, items: Array<String>): ArrayList<Bool> {
        checkIsInMulti()
        return bloomFilterCommands.bfmexists(key, items)
    }

    public func bfreserve(key: String, errorRate: Float64, capacity: Int64): String {
        checkIsInMulti()
        return bloomFilterCommands.bfreserve(key, errorRate, capacity)
    }

    public func bfreserve(
        key: String,
        errorRate: Float64,
        capacity: Int64,
        params: BloomFilterReserveParams
    ): String {
        checkIsInMulti()
        return bloomFilterCommands.bfreserve(key, errorRate, capacity, params)
    }

    public func bfscandump(key: String, iterator: Int64): (Int64, ?Array<Byte>) {
        checkIsInMulti()
        return bloomFilterCommands.bfscandump(key, iterator)
    }

    public func cfadd(key: String, item: String): Bool {
        checkIsInMulti()
        return cuckooFilterCommands.cfadd(key, item)
    }

    public func cfaddnx(key: String, item: String): Bool {
        checkIsInMulti()
        return cuckooFilterCommands.cfaddnx(key, item)
    }

    public func cfcount(key: String, item: String): Int64 {
        checkIsInMulti()
        return cuckooFilterCommands.cfcount(key, item)
    }

    public func cfdel(key: String, item: String): Bool {
        checkIsInMulti()
        return cuckooFilterCommands.cfdel(key, item)
    }

    public func cfexists(key: String, item: String): Bool {
        checkIsInMulti()
        return cuckooFilterCommands.cfexists(key, item)
    }

    public func cfinfo(key: String): CuckooFilterInfo {
        checkIsInMulti()
        return cuckooFilterCommands.cfinfo(key)
    }

    public func cfinsert(key: String, items: Array<String>): ArrayList<Int64> {
        checkIsInMulti()
        return cuckooFilterCommands.cfinsert(key, items)
    }

    public func cfinsert(key: String, items: Array<String>, params: CuckooFilterInsertParams): ArrayList<Int64> {
        checkIsInMulti()
        return cuckooFilterCommands.cfinsert(key, items, params)
    }

    public func cfinsertnx(key: String, items: Array<String>): ArrayList<Int64> {
        checkIsInMulti()
        return cuckooFilterCommands.cfinsertnx(key, items)
    }

    public func cfinsertnx(key: String, items: Array<String>, params: CuckooFilterInsertParams): ArrayList<Int64> {
        checkIsInMulti()
        return cuckooFilterCommands.cfinsertnx(key, items, params)
    }

    public func cfloadchunk(key: String, iterator: Int64, data: Array<Byte>): String {
        checkIsInMulti()
        return cuckooFilterCommands.cfloadchunk(key, iterator, data)
    }

    public func cfmexists(key: String, items: Array<String>): ArrayList<Bool> {
        checkIsInMulti()
        return cuckooFilterCommands.cfmexists(key, items)
    }

    public func cfreserve(key: String, capacity: Int64): String {
        checkIsInMulti()
        return cuckooFilterCommands.cfreserve(key, capacity)
    }

    public func cfreserve(key: String, capacity: Int64, params: CuckooFilterReserveParams): String {
        checkIsInMulti()
        return cuckooFilterCommands.cfreserve(key, capacity, params)
    }

    public func cfscandump(key: String, iterator: Int64): (Int64, ?Array<Byte>) {
        checkIsInMulti()
        return cuckooFilterCommands.cfscandump(key, iterator)
    }

    public func ftList(): HashSet<String> {
        checkIsInMulti()
        return searchCommands.ftList()
    }

    public func ftAggregate(index: String, query: String): AggregateResult {
        checkIsInMulti()
        return searchCommands.ftAggregate(index, query)
    }

    public func ftAggregate(index: String, query: String, params: AggregateParams): AggregateResult {
        checkIsInMulti()
        return searchCommands.ftAggregate(index, query, params)
    }

    public func ftAliasAdd(alias: String, index: String): String {
        checkIsInMulti()
        return searchCommands.ftAliasAdd(alias, index)
    }

    public func ftAliasDel(alias: String): String {
        checkIsInMulti()
        return searchCommands.ftAliasDel(alias)
    }

    public func ftAliasUpdate(alias: String, index: String): String {
        checkIsInMulti()
        return searchCommands.ftAliasUpdate(alias, index)
    }

    public func ftAlter(index: String, fields: Array<SearchSchemaField>): String {
        checkIsInMulti()
        return searchCommands.ftAlter(index, fields)
    }

    public func ftAlter(index: String, fields: Array<SearchSchemaField>, skipInitialScan: Bool): String {
        checkIsInMulti()
        return searchCommands.ftAlter(index, fields, skipInitialScan)
    }

    public func ftConfigGet(option: String): HashMap<String, ?String> {
        checkIsInMulti()
        return searchCommands.ftConfigGet(option)
    }

    public func ftConfigSet(option: String, value: String): String {
        checkIsInMulti()
        return searchCommands.ftConfigSet(option, value)
    }

    public func ftCreate(index: String, schema: Array<SearchSchemaField>): String {
        checkIsInMulti()
        return searchCommands.ftCreate(index, schema)
    }

    public func ftCreate(index: String, params: SearchCreateParams, schema: Array<SearchSchemaField>): String {
        checkIsInMulti()
        return searchCommands.ftCreate(index, params, schema)
    }

    public func ftCursorDel(index: String, cursorId: Int64): String {
        checkIsInMulti()
        return searchCommands.ftCursorDel(index, cursorId)
    }

    public func ftCursorRead(index: String, cursorId: Int64): AggregateResult {
        checkIsInMulti()
        return searchCommands.ftCursorRead(index, cursorId)
    }

    public func ftCursorRead(index: String, cursorId: Int64, count: Int64): AggregateResult {
        checkIsInMulti()
        return searchCommands.ftCursorRead(index, cursorId, count)
    }

    public func ftDictAdd(dict: String, terms: Array<String>): Int64 {
        checkIsInMulti()
        return searchCommands.ftDictAdd(dict, terms)
    }

    public func ftDictDel(dict: String, terms: Array<String>): Int64 {
        checkIsInMulti()
        return searchCommands.ftDictDel(dict, terms)
    }

    public func ftDictDump(dict: String): ArrayList<String> {
        checkIsInMulti()
        return searchCommands.ftDictDump(dict)
    }

    public func ftDropIndex(index: String): String {
        checkIsInMulti()
        return searchCommands.ftDropIndex(index)
    }

    public func ftDropIndex(index: String, deleteDocs: Bool): String {
        checkIsInMulti()
        return searchCommands.ftDropIndex(index, deleteDocs)
    }

    public func ftExplain(index: String, query: String): String {
        checkIsInMulti()
        return searchCommands.ftExplain(index, query)
    }

    public func ftExplain(index: String, query: String, dialect: Int64): String {
        checkIsInMulti()
        return searchCommands.ftExplain(index, query, dialect)
    }

    public func ftExplainCli(index: String, query: String): ArrayList<String> {
        checkIsInMulti()
        return searchCommands.ftExplainCli(index, query)
    }

    public func ftExplainCli(index: String, query: String, dialect: Int64): ArrayList<String> {
        checkIsInMulti()
        return searchCommands.ftExplainCli(index, query, dialect)
    }

    public func ftInfo(index: String): HashMap<String, Any> {
        checkIsInMulti()
        return searchCommands.ftInfo(index)
    }

    public func ftProfile(index: String, queryType: SearchProfileType, query: String): SearchProfileResult {
        checkIsInMulti()
        return searchCommands.ftProfile(index, queryType, query)
    }

    public func ftProfile(
        index: String,
        queryType: SearchProfileType,
        query: String,
        limited: Bool
    ): SearchProfileResult {
        checkIsInMulti()
        return searchCommands.ftProfile(index, queryType, query, limited)
    }

    public func ftSearch(index: String, query: String): SearchResult {
        checkIsInMulti()
        return searchCommands.ftSearch(index, query)
    }

    public func ftSearch(index: String, query: String, params: SearchParams): SearchResult {
        checkIsInMulti()
        return searchCommands.ftSearch(index, query, params)
    }

    public func ftSpellCheck(index: String, query: String): ArrayList<SpellCheckResult> {
        checkIsInMulti()
        return searchCommands.ftSpellCheck(index, query)
    }

    public func ftSpellCheck(index: String, query: String, params: SpellCheckParams): ArrayList<SpellCheckResult> {
        checkIsInMulti()
        return searchCommands.ftSpellCheck(index, query, params)
    }

    public func ftSynDump(index: String): HashMap<String, ArrayList<String>> {
        checkIsInMulti()
        return searchCommands.ftSynDump(index)
    }

    public func ftSynUpdate(index: String, synonymGroupId: String, terms: Array<String>): String {
        checkIsInMulti()
        return searchCommands.ftSynUpdate(index, synonymGroupId, terms)
    }

    public func ftSynUpdate(index: String, synonymGroupId: String, terms: Array<String>, skipInitialScan: Bool): String {
        checkIsInMulti()
        return searchCommands.ftSynUpdate(index, synonymGroupId, terms, skipInitialScan)
    }

    public func ftTagVals(index: String, fieldName: String): HashSet<String> {
        checkIsInMulti()
        return searchCommands.ftTagVals(index, fieldName)
    }

    public func exists(key: String): Bool {
        checkIsInMulti()
        return keyCommands.exists(key)
    }

    public func exists(keys: Array<String>): Int64 {
        checkIsInMulti()
        return keyCommands.exists(keys)
    }

    public func persist(key: String): Int64 {
        checkIsInMulti()
        return keyCommands.persist(key)
    }

    public func Type(key: String): String {
        checkIsInMulti()
        return keyCommands.Type(key)
    }

    public func dump(key: String): ?Array<Byte> {
        checkIsInMulti()
        return keyCommands.dump(key)
    }

    public func restore(key: String, ttl: Int64, serializedValue: Array<Byte>): String {
        checkIsInMulti()
        return keyCommands.restore(key, ttl, serializedValue)
    }

    public func restore(key: String, ttl: Int64, serializedValue: Array<Byte>, params: RestoreParams): String {
        checkIsInMulti()
        return keyCommands.restore(key, ttl, serializedValue, params)
    }

    public func expire(key: String, seconds: Int64): Int64 {
        checkIsInMulti()
        return keyCommands.expire(key, seconds)
    }

    public func expire(key: String, seconds: Int64, expiryOption: ExpiryOption): Int64 {
        checkIsInMulti()
        return keyCommands.expire(key, seconds, expiryOption)
    }

    public func pexpire(key: String, milliseconds: Int64): Int64 {
        checkIsInMulti()
        return keyCommands.pexpire(key, milliseconds)
    }

    public func pexpire(key: String, milliseconds: Int64, expiryOption: ExpiryOption): Int64 {
        checkIsInMulti()
        return keyCommands.pexpire(key, milliseconds, expiryOption)
    }

    public func expireTime(key: String): Int64 {
        checkIsInMulti()
        return keyCommands.expireTime(key)
    }

    public func pexpireTime(key: String): Int64 {
        checkIsInMulti()
        return keyCommands.pexpireTime(key)
    }

    public func expireAt(key: String, unixTime: Int64): Int64 {
        checkIsInMulti()
        return keyCommands.expireAt(key, unixTime)
    }

    public func expireAt(key: String, unixTime: Int64, expiryOption: ExpiryOption): Int64 {
        checkIsInMulti()
        return keyCommands.expireAt(key, unixTime, expiryOption)
    }

    public func pexpireAt(key: String, millisecondsTimestamp: Int64): Int64 {
        checkIsInMulti()
        return keyCommands.pexpireAt(key, millisecondsTimestamp)
    }

    public func pexpireAt(key: String, millisecondsTimestamp: Int64, expiryOption: ExpiryOption): Int64 {
        checkIsInMulti()
        return keyCommands.pexpireAt(key, millisecondsTimestamp, expiryOption)
    }

    public func ttl(key: String): Int64 {
        checkIsInMulti()
        return keyCommands.ttl(key)
    }

    public func pttl(key: String): Int64 {
        checkIsInMulti()
        return keyCommands.pttl(key)
    }

    public func touch(key: String): Int64 {
        checkIsInMulti()
        return keyCommands.touch(key)
    }

    public func touch(keys: Array<String>): Int64 {
        checkIsInMulti()
        return keyCommands.touch(keys)
    }

    public func sort(key: String): ArrayList<String> {
        checkIsInMulti()
        return keyCommands.sort(key)
    }

    public func sort(key: String, dstkey: String): Int64 {
        checkIsInMulti()
        return keyCommands.sort(key, dstkey)
    }

    public func sort(key: String, sortingParameters: SortingParams): ArrayList<?String> {
        checkIsInMulti()
        return keyCommands.sort(key, sortingParameters)
    }

    public func sort(key: String, sortingParameters: SortingParams, dstkey: String): Int64 {
        checkIsInMulti()
        return keyCommands.sort(key, sortingParameters, dstkey)
    }

    public func sortReadonly(key: String, sortingParams: SortingParams): ArrayList<?String> {
        checkIsInMulti()
        return keyCommands.sort(key, sortingParams)
    }

    public func del(key: String): Int64 {
        checkIsInMulti()
        return keyCommands.del(key)
    }

    public func del(keys: Array<String>): Int64 {
        checkIsInMulti()
        return keyCommands.del(keys)
    }

    public func unlink(key: String): Int64 {
        checkIsInMulti()
        return keyCommands.unlink(key)
    }

    public func unlink(keys: Array<String>): Int64 {
        checkIsInMulti()
        return keyCommands.unlink(keys)
    }

    public func copy(srcKey: String, dstkey: String, replace: Bool): Bool {
        checkIsInMulti()
        return keyCommands.copy(srcKey, dstkey, replace)
    }

    public func rename(oldkey: String, newkey: String): String {
        checkIsInMulti()
        return keyCommands.rename(oldkey, newkey)
    }

    public func renamenx(oldkey: String, newkey: String): Int64 {
        checkIsInMulti()
        return keyCommands.renamenx(oldkey, newkey)
    }

    public func migrate(host: String, port: Int64, key: String, timeout: Int64): String {
        checkIsInMulti()
        return keyCommands.migrate(host, port, key, timeout)
    }

    public func migrate(host: String, port: Int64, timeout: Int64, params: MigrateParams, keys: Array<String>): String {
        checkIsInMulti()
        return keyCommands.migrate(host, port, timeout, params, keys)
    }

    public func keys(pattern: String): HashSet<String> {
        checkIsInMulti()
        return keyCommands.keys(pattern)
    }

    public func scan(cursor: String): (String, ArrayList<String>) {
        checkIsInMulti()
        return keyCommands.scan(cursor)
    }

    public func scan(cursor: String, params: ScanParams): (String, ArrayList<String>) {
        checkIsInMulti()
        return keyCommands.scan(cursor, params)
    }

    public func randomKey(): ?String {
        checkIsInMulti()
        return keyCommands.randomKey()
    }

    public func objectRefcount(key: String): ?Int64 {
        checkIsInMulti()
        return keyCommands.objectRefcount(key)
    }

    public func objectEncoding(key: String): ?String {
        checkIsInMulti()
        return keyCommands.objectEncoding(key)
    }

    public func objectIdletime(key: String): ?Int64 {
        checkIsInMulti()
        return keyCommands.objectIdletime(key)
    }

    public func objectFreq(key: String): ?Int64 {
        checkIsInMulti()
        return keyCommands.objectFreq(key)
    }

    public func memoryUsage(key: String): ?Int64 {
        checkIsInMulti()
        return keyCommands.memoryUsage(key)
    }

    public func memoryUsage(key: String, samples: Int64): ?Int64 {
        checkIsInMulti()
        return keyCommands.memoryUsage(key, samples)
    }

    public func blmove(
        source: String,
        destination: String,
        fromDir: ListDirection,
        toDir: ListDirection,
        timeout: Float64
    ): ?String {
        checkIsInMulti()
        return listCommands.blmove(source, destination, fromDir, toDir, timeout)
    }

    public func blmpop(timeout: Float64, direction: ListDirection, keys: Array<String>): ?(String, ArrayList<String>) {
        checkIsInMulti()
        return listCommands.blmpop(timeout, direction, keys)
    }

    public func blmpop(timeout: Float64, direction: ListDirection, count: Int64, keys: Array<String>): ?(String, 
        ArrayList<String>) {
        checkIsInMulti()
        return listCommands.blmpop(timeout, direction, count, keys)
    }

    public func blpop(timeout: Int64, keys: Array<String>): ?(String, String) {
        checkIsInMulti()
        return listCommands.blpop(timeout, keys)
    }

    public func blpop(timeout: Float64, keys: Array<String>): ?(String, String) {
        checkIsInMulti()
        return listCommands.blpop(timeout, keys)
    }

    public func brpop(timeout: Int64, keys: Array<String>): ?(String, String) {
        checkIsInMulti()
        return listCommands.brpop(timeout, keys)
    }

    public func brpop(timeout: Float64, keys: Array<String>): ?(String, String) {
        checkIsInMulti()
        return listCommands.brpop(timeout, keys)
    }

    public func brpoplpush(source: String, destination: String, timeout: Int64): ?String {
        checkIsInMulti()
        return listCommands.brpoplpush(source, destination, timeout)
    }

    public func lindex(key: String, index: Int64): ?String {
        checkIsInMulti()
        return listCommands.lindex(key, index)
    }

    public func linsert(key: String, wherePos: ListPosition, pivot: String, value: String): Int64 {
        checkIsInMulti()
        return listCommands.linsert(key, wherePos, pivot, value)
    }

    public func llen(key: String): Int64 {
        checkIsInMulti()
        return listCommands.llen(key)
    }

    public func lmove(source: String, destination: String, fromDir: ListDirection, toDir: ListDirection): ?String {
        checkIsInMulti()
        return listCommands.lmove(source, destination, fromDir, toDir)
    }

    public func lmpop(direction: ListDirection, keys: Array<String>): ?(String, ArrayList<String>) {
        checkIsInMulti()
        return listCommands.lmpop(direction, keys)
    }

    public func lmpop(direction: ListDirection, count: Int64, keys: Array<String>): ?(String, ArrayList<String>) {
        checkIsInMulti()
        return listCommands.lmpop(direction, count, keys)
    }

    public func lpop(key: String): ?String {
        checkIsInMulti()
        return listCommands.lpop(key)
    }

    public func lpop(key: String, count: Int64): ?ArrayList<String> {
        checkIsInMulti()
        return listCommands.lpop(key, count)
    }

    public func lpos(key: String, value: String): ?Int64 {
        checkIsInMulti()
        return listCommands.lpos(key, value)
    }

    public func lpos(key: String, value: String, args: LPosParams): ?Int64 {
        checkIsInMulti()
        return listCommands.lpos(key, value, args)
    }

    public func lpos(key: String, value: String, args: LPosParams, count: Int64): ?ArrayList<Int64> {
        checkIsInMulti()
        return listCommands.lpos(key, value, args, count)
    }

    public func lpush(key: String, values: Array<String>): Int64 {
        checkIsInMulti()
        return listCommands.lpush(key, values)
    }

    public func lpushx(key: String, values: Array<String>): Int64 {
        checkIsInMulti()
        return listCommands.lpushx(key, values)
    }

    public func lrange(key: String, start: Int64, stop: Int64): ArrayList<String> {
        checkIsInMulti()
        return listCommands.lrange(key, start, stop)
    }

    public func lrem(key: String, count: Int64, value: String): Int64 {
        checkIsInMulti()
        return listCommands.lrem(key, count, value)
    }

    public func lset(key: String, index: Int64, value: String): String {
        checkIsInMulti()
        return listCommands.lset(key, index, value)
    }

    public func ltrim(key: String, start: Int64, stop: Int64): String {
        checkIsInMulti()
        return listCommands.ltrim(key, start, stop)
    }

    public func rpop(key: String): ?String {
        checkIsInMulti()
        return listCommands.rpop(key)
    }

    public func rpop(key: String, count: Int64): ?ArrayList<String> {
        checkIsInMulti()
        return listCommands.rpop(key, count)
    }

    public func rpoplpush(source: String, destination: String): ?String {
        checkIsInMulti()
        return listCommands.rpoplpush(source, destination)
    }

    public func rpush(key: String, values: Array<String>): Int64 {
        checkIsInMulti()
        return listCommands.rpush(key, values)
    }

    public func rpushx(key: String, values: Array<String>): Int64 {
        checkIsInMulti()
        return listCommands.rpushx(key, values)
    }

    public func hset(key: String, field: String, value: String): Int64 {
        checkIsInMulti()
        return hashCommands.hset(key, field, value)
    }

    public func hset(key: String, hash: Map<String, String>): Int64 {
        checkIsInMulti()
        return hashCommands.hset(key, hash)
    }

    public func hget(key: String, field: String): ?String {
        checkIsInMulti()
        return hashCommands.hget(key, field)
    }

    public func hsetnx(key: String, field: String, value: String): Int64 {
        checkIsInMulti()
        return hashCommands.hsetnx(key, field, value)
    }

    public func hmset(key: String, hash: Map<String, String>): String {
        checkIsInMulti()
        return hashCommands.hmset(key, hash)
    }

    public func hmget(key: String, fields: Array<String>): ArrayList<?String> {
        checkIsInMulti()
        return hashCommands.hmget(key, fields)
    }

    public func hincrBy(key: String, field: String, value: Int64): Int64 {
        checkIsInMulti()
        return hashCommands.hincrBy(key, field, value)
    }

    public func hincrByFloat(key: String, field: String, value: Float64): Float64 {
        checkIsInMulti()
        return hashCommands.hincrByFloat(key, field, value)
    }

    public func hexists(key: String, field: String): Bool {
        checkIsInMulti()
        return hashCommands.hexists(key, field)
    }

    public func hdel(key: String, field: Array<String>): Int64 {
        checkIsInMulti()
        return hashCommands.hdel(key, field)
    }

    public func hlen(key: String): Int64 {
        checkIsInMulti()
        return hashCommands.hlen(key)
    }

    public func hkeys(key: String): HashSet<String> {
        checkIsInMulti()
        return hashCommands.hkeys(key)
    }

    public func hvals(key: String): ArrayList<String> {
        checkIsInMulti()
        return hashCommands.hvals(key)
    }

    public func hgetAll(key: String): HashMap<String, String> {
        checkIsInMulti()
        return hashCommands.hgetAll(key)
    }

    public func hrandfield(key: String): ?String {
        checkIsInMulti()
        return hashCommands.hrandfield(key)
    }

    public func hrandfield(key: String, count: Int64): ArrayList<String> {
        checkIsInMulti()
        return hashCommands.hrandfield(key, count)
    }

    public func hrandfieldWithValues(key: String, count: Int64): ArrayList<(String, String)> {
        checkIsInMulti()
        return hashCommands.hrandfieldWithValues(key, count)
    }

    public func hscan(key: String, cursor: String): (String, ArrayList<(String, String)>) {
        checkIsInMulti()
        return hashCommands.hscan(key, cursor)
    }

    public func hscan(key: String, cursor: String, params: ScanParams): (String, ArrayList<(String, String)>) {
        checkIsInMulti()
        return hashCommands.hscan(key, cursor, params)
    }

    public func hstrlen(key: String, field: String): Int64 {
        checkIsInMulti()
        return hashCommands.hstrlen(key, field)
    }

    public func eval(script: String): ?Any {
        checkIsInMulti()
        return scriptCommands.eval(script)
    }

    public func eval(script: String, keyCount: Int64, params: Array<String>): ?Any {
        checkIsInMulti()
        return scriptCommands.eval(script, keyCount, params)
    }

    public func eval(script: String, keys: ArrayList<String>, args: ArrayList<String>): ?Any {
        checkIsInMulti()
        return scriptCommands.eval(script, keys, args)
    }

    public func evalReadonly(script: String, keys: ArrayList<String>, args: ArrayList<String>): ?Any {
        checkIsInMulti()
        return scriptCommands.evalReadonly(script, keys, args)
    }

    public func evalsha(sha1: String): ?Any {
        checkIsInMulti()
        return scriptCommands.evalsha(sha1)
    }

    public func evalsha(sha1: String, keyCount: Int64, params: Array<String>): ?Any {
        checkIsInMulti()
        return scriptCommands.evalsha(sha1, keyCount, params)
    }

    public func evalsha(sha1: String, keys: ArrayList<String>, args: ArrayList<String>): ?Any {
        checkIsInMulti()
        return scriptCommands.evalsha(sha1, keys, args)
    }

    public func evalshaReadonly(sha1: String, keys: ArrayList<String>, args: ArrayList<String>): ?Any {
        checkIsInMulti()
        return scriptCommands.evalshaReadonly(sha1, keys, args)
    }

    public func scriptExists(sha1: String): Bool {
        checkIsInMulti()
        return scriptCommands.scriptExists(sha1)
    }

    public func scriptExists(sha1: Array<String>): ArrayList<Bool> {
        checkIsInMulti()
        return scriptCommands.scriptExists(sha1)
    }

    public func scriptFlush(): String {
        checkIsInMulti()
        return scriptCommands.scriptFlush()
    }

    public func scriptFlush(flushMode: FlushMode): String {
        checkIsInMulti()
        return scriptCommands.scriptFlush(flushMode)
    }

    public func scriptKill(): String {
        checkIsInMulti()
        return scriptCommands.scriptKill()
    }

    public func scriptLoad(script: String): String {
        checkIsInMulti()
        return scriptCommands.scriptLoad(script)
    }

    public func sadd(key: String, member: Array<String>): Int64 {
        checkIsInMulti()
        return setCommands.sadd(key, member)
    }

    public func scard(key: String): Int64 {
        checkIsInMulti()
        return setCommands.scard(key)
    }

    public func sdiff(keys: Array<String>): HashSet<String> {
        checkIsInMulti()
        return setCommands.sdiff(keys)
    }

    public func sdiffstore(destination: String, keys: Array<String>): Int64 {
        checkIsInMulti()
        return setCommands.sdiffstore(destination, keys)
    }

    public func sinter(keys: Array<String>): HashSet<String> {
        checkIsInMulti()
        return setCommands.sinter(keys)
    }

    public func sintercard(keys: Array<String>): Int64 {
        checkIsInMulti()
        return setCommands.sintercard(keys)
    }

    public func sintercard(limit: Int64, keys: Array<String>): Int64 {
        checkIsInMulti()
        return setCommands.sintercard(limit, keys)
    }

    public func sinterstore(destination: String, keys: Array<String>): Int64 {
        checkIsInMulti()
        return setCommands.sinterstore(destination, keys)
    }

    public func sismember(key: String, member: String): Bool {
        checkIsInMulti()
        return setCommands.sismember(key, member)
    }

    public func smembers(key: String): HashSet<String> {
        checkIsInMulti()
        return setCommands.smembers(key)
    }

    public func smismember(key: String, member: Array<String>): ArrayList<Bool> {
        checkIsInMulti()
        return setCommands.smismember(key, member)
    }

    public func smove(source: String, destination: String, member: String): Bool {
        checkIsInMulti()
        return setCommands.smove(source, destination, member)
    }

    public func spop(key: String): ?String {
        checkIsInMulti()
        return setCommands.spop(key)
    }

    public func spop(key: String, count: Int64): HashSet<String> {
        checkIsInMulti()
        return setCommands.spop(key, count)
    }

    public func srandmember(key: String): ?String {
        checkIsInMulti()
        return setCommands.srandmember(key)
    }

    public func srandmember(key: String, count: Int64): ArrayList<String> {
        checkIsInMulti()
        return setCommands.srandmember(key, count)
    }

    public func srem(key: String, member: Array<String>): Int64 {
        checkIsInMulti()
        return setCommands.srem(key, member)
    }

    public func sunion(keys: Array<String>): HashSet<String> {
        checkIsInMulti()
        return setCommands.sunion(keys)
    }

    public func sunionstore(destination: String, keys: Array<String>): Int64 {
        checkIsInMulti()
        return setCommands.sunionstore(destination, keys)
    }

    public func sscan(key: String, cursor: String): (String, ArrayList<String>) {
        checkIsInMulti()
        return setCommands.sscan(key, cursor)
    }

    public func sscan(key: String, cursor: String, params: ScanParams): (String, ArrayList<String>) {
        checkIsInMulti()
        return setCommands.sscan(key, cursor, params)
    }

    public func bzmpop(timeout: Int64, args: SortedSetOption, keys: Array<String>): ?(String, (String, Float64)) {
        checkIsInMulti()
        return sortedSetCommands.bzmpop(timeout, args, keys)
    }

    public func bzmpop(timeout: Int64, args: SortedSetOption, count: Int64, keys: Array<String>): ?(String, ArrayList<(String, 
        Float64)>) {
        checkIsInMulti()
        return sortedSetCommands.bzmpop(timeout, args, count, keys)
    }

    public func zadd(key: String, score: Float64, member: String): ?Int64 {
        checkIsInMulti()
        return sortedSetCommands.zadd(key, score, member)
    }

    public func zadd(key: String, score: Float64, member: String, params: ZAddParams): ?Int64 {
        checkIsInMulti()
        return sortedSetCommands.zadd(key, score, member, params)
    }

    public func zadd(key: String, scoreMembers: Map<String, Float64>): ?Int64 {
        checkIsInMulti()
        return sortedSetCommands.zadd(key, scoreMembers)
    }

    public func zadd(key: String, scoreMembers: Map<String, Float64>, params: ZAddParams): ?Int64 {
        checkIsInMulti()
        return sortedSetCommands.zadd(key, scoreMembers, params)
    }

    public func zaddIncr(key: String, score: Float64, member: String, params: ZAddParams): ?Float64 {
        checkIsInMulti()
        return sortedSetCommands.zaddIncr(key, score, member, params)
    }

    public func zscore(key: String, member: String): ?Float64 {
        checkIsInMulti()
        return sortedSetCommands.zscore(key, member)
    }

    public func bzpopmax(timeout: Int64, keys: Array<String>): ?(String, (String, Float64)) {
        checkIsInMulti()
        return sortedSetCommands.bzpopmax(timeout, keys)
    }

    public func bzpopmin(timeout: Int64, keys: Array<String>): ?(String, (String, Float64)) {
        checkIsInMulti()
        return sortedSetCommands.bzpopmin(timeout, keys)
    }

    public func zcard(key: String): Int64 {
        checkIsInMulti()
        return sortedSetCommands.zcard(key)
    }

    public func zcount(key: String, min: Float64, max: Float64): Int64 {
        checkIsInMulti()
        return sortedSetCommands.zcount(key, min, max)
    }

    public func zcount(key: String, min: String, max: String): Int64 {
        checkIsInMulti()
        return sortedSetCommands.zcount(key, min, max)
    }

    public func zdiff(keys: Array<String>): ArrayList<String> {
        checkIsInMulti()
        return sortedSetCommands.zdiff(keys)
    }

    public func zdiffWithScores(keys: Array<String>): ArrayList<(String, Float64)> {
        checkIsInMulti()
        return sortedSetCommands.zdiffWithScores(keys)
    }

    public func zdiffstore(dstKey: String, keys: Array<String>): Int64 {
        checkIsInMulti()
        return sortedSetCommands.zdiffstore(dstKey, keys)
    }

    public func zrange(key: String, start: Int64, stop: Int64): ArrayList<String> {
        checkIsInMulti()
        return sortedSetCommands.zrange(key, start, stop)
    }

    public func zrange(key: String, params: ZRangeParams): ArrayList<String> {
        checkIsInMulti()
        return sortedSetCommands.zrange(key, params)
    }

    public func zrangeWithScores(key: String, start: Int64, stop: Int64): ArrayList<(String, Float64)> {
        checkIsInMulti()
        return sortedSetCommands.zrangeWithScores(key, start, stop)
    }

    public func zrangeWithScores(key: String, params: ZRangeParams): ArrayList<(String, Float64)> {
        checkIsInMulti()
        return sortedSetCommands.zrangeWithScores(key, params)
    }

    public func zincrby(key: String, increment: Float64, member: String): Float64 {
        checkIsInMulti()
        return sortedSetCommands.zincrby(key, increment, member)
    }

    public func zincrby(key: String, increment: Float64, member: String, params: ZIncrByParams): ?Float64 {
        checkIsInMulti()
        return sortedSetCommands.zincrby(key, increment, member, params)
    }

    public func zinter(params: ZParams, keys: Array<String>): ArrayList<String> {
        checkIsInMulti()
        return sortedSetCommands.zinter(params, keys)
    }

    public func zinterWithScores(params: ZParams, keys: Array<String>): ArrayList<(String, Float64)> {
        checkIsInMulti()
        return sortedSetCommands.zinterWithScores(params, keys)
    }

    public func zintercard(keys: Array<String>): Int64 {
        checkIsInMulti()
        return sortedSetCommands.zintercard(keys)
    }

    public func zintercard(limit: Int64, keys: Array<String>): Int64 {
        checkIsInMulti()
        return sortedSetCommands.zintercard(limit, keys)
    }

    public func zinterstore(dstKey: String, sets: Array<String>): Int64 {
        checkIsInMulti()
        return sortedSetCommands.zinterstore(dstKey, sets)
    }

    public func zinterstore(dstKey: String, params: ZParams, sets: Array<String>): Int64 {
        checkIsInMulti()
        return sortedSetCommands.zinterstore(dstKey, params, sets)
    }

    public func zlexcount(key: String, min: String, max: String): Int64 {
        checkIsInMulti()
        return sortedSetCommands.zlexcount(key, min, max)
    }

    public func zmpop(args: SortedSetOption, keys: Array<String>): ?(String, (String, Float64)) {
        checkIsInMulti()
        return sortedSetCommands.zmpop(args, keys)
    }

    public func zmpop(args: SortedSetOption, count: Int64, keys: Array<String>): ?(String, ArrayList<(String, Float64)>) {
        checkIsInMulti()
        return sortedSetCommands.zmpop(args, count, keys)
    }

    public func zmscore(key: String, members: Array<String>): ArrayList<?Float64> {
        checkIsInMulti()
        return sortedSetCommands.zmscore(key, members)
    }

    public func zpopmax(key: String): ?(String, Float64) {
        checkIsInMulti()
        return sortedSetCommands.zpopmax(key)
    }

    public func zpopmax(key: String, count: Int64): ArrayList<(String, Float64)> {
        checkIsInMulti()
        return sortedSetCommands.zpopmax(key, count)
    }

    public func zpopmin(key: String): ?(String, Float64) {
        checkIsInMulti()
        return sortedSetCommands.zpopmin(key)
    }

    public func zpopmin(key: String, count: Int64): ArrayList<(String, Float64)> {
        checkIsInMulti()
        return sortedSetCommands.zpopmin(key, count)
    }

    public func zrandmember(key: String): ?String {
        checkIsInMulti()
        return sortedSetCommands.zrandmember(key)
    }

    public func zrandmember(key: String, count: Int64): ArrayList<String> {
        checkIsInMulti()
        return sortedSetCommands.zrandmember(key, count)
    }

    public func zrandmemberWithScores(key: String, count: Int64): ArrayList<(String, Float64)> {
        checkIsInMulti()
        return sortedSetCommands.zrandmemberWithScores(key, count)
    }

    public func zrangeByLex(key: String, min: String, max: String): ArrayList<String> {
        checkIsInMulti()
        return sortedSetCommands.zrangeByLex(key, min, max)
    }

    public func zrangeByLex(key: String, min: String, max: String, offset: Int64, count: Int64): ArrayList<String> {
        checkIsInMulti()
        return sortedSetCommands.zrangeByLex(key, min, max, offset, count)
    }

    public func zrangeByScore(key: String, min: String, max: String): ArrayList<String> {
        checkIsInMulti()
        return sortedSetCommands.zrangeByScore(key, min, max)
    }

    public func zrangeByScore(key: String, min: String, max: String, offset: Int64, count: Int64): ArrayList<String> {
        checkIsInMulti()
        return sortedSetCommands.zrangeByScore(key, min, max, offset, count)
    }

    public func zrangeByScore(key: String, min: Float64, max: Float64): ArrayList<String> {
        checkIsInMulti()
        return sortedSetCommands.zrangeByScore(key, min, max)
    }

    public func zrangeByScore(key: String, min: Float64, max: Float64, offset: Int64, count: Int64): ArrayList<String> {
        checkIsInMulti()
        return sortedSetCommands.zrangeByScore(key, min, max, offset, count)
    }

    public func zrangeByScoreWithScores(key: String, min: String, max: String): ArrayList<(String, Float64)> {
        checkIsInMulti()
        return sortedSetCommands.zrangeByScoreWithScores(key, min, max)
    }

    public func zrangeByScoreWithScores(key: String, min: String, max: String, offset: Int64, count: Int64): ArrayList<(String, 
        Float64)> {
        checkIsInMulti()
        return sortedSetCommands.zrangeByScoreWithScores(key, min, max, offset, count)
    }

    public func zrangeByScoreWithScores(key: String, min: Float64, max: Float64): ArrayList<(String, Float64)> {
        checkIsInMulti()
        return sortedSetCommands.zrangeByScoreWithScores(key, min, max)
    }

    public func zrangeByScoreWithScores(key: String, min: Float64, max: Float64, offset: Int64, count: Int64): ArrayList<(String, 
        Float64)> {
        checkIsInMulti()
        return sortedSetCommands.zrangeByScoreWithScores(key, min, max, offset, count)
    }

    public func zrangestore(dest: String, src: String, params: ZRangeParams): Int64 {
        checkIsInMulti()
        return sortedSetCommands.zrangestore(dest, src, params)
    }

    public func zrank(key: String, member: String): ?Int64 {
        checkIsInMulti()
        return sortedSetCommands.zrank(key, member)
    }

    public func zrankWithScore(key: String, member: String): ?(Int64, Float64) {
        checkIsInMulti()
        return sortedSetCommands.zrankWithScore(key, member)
    }

    public func zrem(key: String, members: Array<String>): Int64 {
        checkIsInMulti()
        return sortedSetCommands.zrem(key, members)
    }

    public func zremrangeByLex(key: String, min: String, max: String): Int64 {
        checkIsInMulti()
        return sortedSetCommands.zremrangeByLex(key, min, max)
    }

    public func zremrangeByRank(key: String, start: Int64, stop: Int64): Int64 {
        checkIsInMulti()
        return sortedSetCommands.zremrangeByRank(key, start, stop)
    }

    public func zremrangeByScore(key: String, min: Float64, max: Float64): Int64 {
        checkIsInMulti()
        return sortedSetCommands.zremrangeByScore(key, min, max)
    }

    public func zremrangeByScore(key: String, min: String, max: String): Int64 {
        checkIsInMulti()
        return sortedSetCommands.zremrangeByScore(key, min, max)
    }

    public func zrevrange(key: String, start: Int64, stop: Int64): ArrayList<String> {
        checkIsInMulti()
        return sortedSetCommands.zrevrange(key, start, stop)
    }

    public func zrevrangeWithScores(key: String, start: Int64, stop: Int64): ArrayList<(String, Float64)> {
        checkIsInMulti()
        return sortedSetCommands.zrevrangeWithScores(key, start, stop)
    }

    public func zrevrangeByLex(key: String, min: String, max: String): ArrayList<String> {
        checkIsInMulti()
        return sortedSetCommands.zrevrangeByLex(key, min, max)
    }

    public func zrevrangeByLex(key: String, min: String, max: String, offset: Int64, count: Int64): ArrayList<String> {
        checkIsInMulti()
        return sortedSetCommands.zrevrangeByLex(key, min, max, offset, count)
    }

    public func zrevrangeByScore(key: String, min: String, max: String): ArrayList<String> {
        checkIsInMulti()
        return sortedSetCommands.zrevrangeByScore(key, min, max)
    }

    public func zrevrangeByScore(key: String, min: String, max: String, offset: Int64, count: Int64): ArrayList<String> {
        checkIsInMulti()
        return sortedSetCommands.zrevrangeByScore(key, min, max, offset, count)
    }

    public func zrevrangeByScore(key: String, min: Float64, max: Float64): ArrayList<String> {
        checkIsInMulti()
        return sortedSetCommands.zrevrangeByScore(key, min, max)
    }

    public func zrevrangeByScore(key: String, min: Float64, max: Float64, offset: Int64, count: Int64): ArrayList<String> {
        checkIsInMulti()
        return sortedSetCommands.zrevrangeByScore(key, min, max, offset, count)
    }

    public func zrevrangeByScoreWithScores(key: String, min: String, max: String): ArrayList<(String, Float64)> {
        checkIsInMulti()
        return sortedSetCommands.zrevrangeByScoreWithScores(key, min, max)
    }

    public func zrevrangeByScoreWithScores(key: String, min: String, max: String, offset: Int64, count: Int64): ArrayList<(String, 
        Float64)> {
        checkIsInMulti()
        return sortedSetCommands.zrevrangeByScoreWithScores(key, min, max, offset, count)
    }

    public func zrevrangeByScoreWithScores(key: String, min: Float64, max: Float64): ArrayList<(String, Float64)> {
        checkIsInMulti()
        return sortedSetCommands.zrevrangeByScoreWithScores(key, min, max)
    }

    public func zrevrangeByScoreWithScores(key: String, min: Float64, max: Float64, offset: Int64, count: Int64): ArrayList<(String, 
        Float64)> {
        checkIsInMulti()
        return sortedSetCommands.zrevrangeByScoreWithScores(key, min, max, offset, count)
    }

    public func zrevrank(key: String, member: String): ?Int64 {
        checkIsInMulti()
        return sortedSetCommands.zrevrank(key, member)
    }

    public func zrevrankWithScore(key: String, member: String): ?(Int64, Float64) {
        checkIsInMulti()
        return sortedSetCommands.zrevrankWithScore(key, member)
    }

    public func zscan(key: String, cursor: String): (String, ArrayList<(String, Float64)>) {
        checkIsInMulti()
        return sortedSetCommands.zscan(key, cursor)
    }

    public func zscan(key: String, cursor: String, params: ScanParams): (String, ArrayList<(String, Float64)>) {
        checkIsInMulti()
        return sortedSetCommands.zscan(key, cursor, params)
    }

    public func zunion(params: ZParams, keys: Array<String>): ArrayList<String> {
        checkIsInMulti()
        return sortedSetCommands.zunion(params, keys)
    }

    public func zunionWithScores(params: ZParams, keys: Array<String>): ArrayList<(String, Float64)> {
        checkIsInMulti()
        return sortedSetCommands.zunionWithScores(params, keys)
    }

    public func zunionstore(dstKey: String, keys: Array<String>): Int64 {
        checkIsInMulti()
        return sortedSetCommands.zunionstore(dstKey, keys)
    }

    public func zunionstore(dstKey: String, params: ZParams, keys: Array<String>): Int64 {
        checkIsInMulti()
        return sortedSetCommands.zunionstore(dstKey, params, keys)
    }

    public func xack(key: String, group: String, ids: Array<StreamEntryID>): Int64 {
        checkIsInMulti()
        return streamCommands.xack(key, group, ids)
    }

    public func xadd(key: String, hash: Map<String, String>): ?StreamEntryID {
        checkIsInMulti()
        return streamCommands.xadd(key, hash)
    }

    public func xadd(key: String, id: StreamEntryID, hash: Map<String, String>): ?StreamEntryID {
        checkIsInMulti()
        return streamCommands.xadd(key, id, hash)
    }

    public func xadd(key: String, params: XAddParams, hash: Map<String, String>): ?StreamEntryID {
        checkIsInMulti()
        return streamCommands.xadd(key, params, hash)
    }

    public func xautoclaim(
        key: String,
        group: String,
        consumerName: String,
        minIdleTime: Int64,
        start: StreamEntryID,
        params: XAutoClaimParams
    ): (StreamEntryID, ArrayList<StreamEntry>) {
        checkIsInMulti()
        return streamCommands.xautoclaim(key, group, consumerName, minIdleTime, start, params)
    }

    public func xautoclaimJustId(
        key: String,
        group: String,
        consumerName: String,
        minIdleTime: Int64,
        start: StreamEntryID,
        params: XAutoClaimParams
    ): (StreamEntryID, ArrayList<StreamEntryID>) {
        checkIsInMulti()
        return streamCommands.xautoclaimJustId(key, group, consumerName, minIdleTime, start, params)
    }

    public func xclaim(
        key: String,
        group: String,
        consumerName: String,
        minIdleTime: Int64,
        params: XClaimParams,
        ids: Array<StreamEntryID>
    ): ArrayList<StreamEntry> {
        checkIsInMulti()
        return streamCommands.xclaim(key, group, consumerName, minIdleTime, params, ids)
    }

    public func xclaimJustId(
        key: String,
        group: String,
        consumerName: String,
        minIdleTime: Int64,
        params: XClaimParams,
        ids: Array<StreamEntryID>
    ): ArrayList<StreamEntryID> {
        checkIsInMulti()
        return streamCommands.xclaimJustId(key, group, consumerName, minIdleTime, params, ids)
    }

    public func xdel(key: String, ids: Array<StreamEntryID>): Int64 {
        checkIsInMulti()
        return streamCommands.xdel(key, ids)
    }

    public func xgroupCreate(key: String, groupName: String, makeStream: Bool): String {
        checkIsInMulti()
        return streamCommands.xgroupCreate(key, groupName, makeStream)
    }

    public func xgroupCreate(key: String, groupName: String, id: StreamEntryID, makeStream: Bool): String {
        checkIsInMulti()
        return streamCommands.xgroupCreate(key, groupName, id, makeStream)
    }

    public func xgroupCreateConsumer(key: String, groupName: String, consumerName: String): Bool {
        checkIsInMulti()
        return streamCommands.xgroupCreateConsumer(key, groupName, consumerName)
    }

    public func xgroupDelConsumer(key: String, groupName: String, consumerName: String): Int64 {
        checkIsInMulti()
        return streamCommands.xgroupDelConsumer(key, groupName, consumerName)
    }

    public func xgroupDestroy(key: String, groupName: String): Int64 {
        checkIsInMulti()
        return streamCommands.xgroupDestroy(key, groupName)
    }

    public func xgroupSetID(key: String, groupName: String, id: StreamEntryID): String {
        checkIsInMulti()
        return streamCommands.xgroupSetID(key, groupName, id)
    }

    public func xinfoConsumers(key: String, group: String): ArrayList<StreamConsumerInfo> {
        checkIsInMulti()
        return streamCommands.xinfoConsumers(key, group)
    }

    public func xinfoGroups(key: String): ArrayList<StreamGroupInfo> {
        checkIsInMulti()
        return streamCommands.xinfoGroups(key)
    }

    public func xinfoStream(key: String): StreamInfo {
        checkIsInMulti()
        return streamCommands.xinfoStream(key)
    }

    public func xinfoStreamFull(key: String): StreamFullInfo {
        checkIsInMulti()
        return streamCommands.xinfoStreamFull(key)
    }

    public func xinfoStreamFull(key: String, count: Int64): StreamFullInfo {
        checkIsInMulti()
        return streamCommands.xinfoStreamFull(key, count)
    }

    public func xlen(key: String): Int64 {
        checkIsInMulti()
        return streamCommands.xlen(key)
    }

    public func xpending(key: String, groupName: String): StreamPendingSummary {
        checkIsInMulti()
        return streamCommands.xpending(key, groupName)
    }

    public func xpending(key: String, groupName: String, params: XPendingParams): ArrayList<StreamPendingEntry> {
        checkIsInMulti()
        return streamCommands.xpending(key, groupName, params)
    }

    public func xrange(key: String, start: ?StreamEntryID, end: ?StreamEntryID): ArrayList<StreamEntry> {
        checkIsInMulti()
        return streamCommands.xrange(key, start, end)
    }

    public func xrange(key: String, start: ?StreamEntryID, end: ?StreamEntryID, count: Int64): ArrayList<StreamEntry> {
        checkIsInMulti()
        return streamCommands.xrange(key, start, end, count)
    }

    public func xrange(key: String, start: String, end: String): ArrayList<StreamEntry> {
        checkIsInMulti()
        return streamCommands.xrange(key, start, end)
    }

    public func xrange(key: String, start: String, end: String, count: Int64): ArrayList<StreamEntry> {
        checkIsInMulti()
        return streamCommands.xrange(key, start, end, count)
    }

    public func xread(xreadParams: XReadParams, streams: Map<String, StreamEntryID>): ?ArrayList<(String, ArrayList<StreamEntry>)> {
        checkIsInMulti()
        return streamCommands.xread(xreadParams, streams)
    }

    public func xreadGroup(
        groupName: String,
        consumer: String,
        params: XReadGroupParams,
        streams: Map<String, StreamEntryID>
    ): ?ArrayList<(String, ArrayList<StreamEntry>)> {
        checkIsInMulti()
        return streamCommands.xreadGroup(groupName, consumer, params, streams)
    }

    public func xrevrange(key: String, end: ?StreamEntryID, start: ?StreamEntryID): ArrayList<StreamEntry> {
        checkIsInMulti()
        return streamCommands.xrevrange(key, end, start)
    }

    public func xrevrange(key: String, end: ?StreamEntryID, start: ?StreamEntryID, count: Int64): ArrayList<StreamEntry> {
        checkIsInMulti()
        return streamCommands.xrevrange(key, end, start, count)
    }

    public func xrevrange(key: String, end: String, start: String): ArrayList<StreamEntry> {
        checkIsInMulti()
        return streamCommands.xrevrange(key, end, start)
    }

    public func xrevrange(key: String, end: String, start: String, count: Int64): ArrayList<StreamEntry> {
        checkIsInMulti()
        return streamCommands.xrevrange(key, end, start, count)
    }

    public func xtrim(key: String, maxLen: Int64, approximate: Bool): Int64 {
        checkIsInMulti()
        return streamCommands.xtrim(key, maxLen, approximate)
    }

    public func xtrim(key: String, params: XTrimParams): Int64 {
        checkIsInMulti()
        return streamCommands.xtrim(key, params)
    }

    public func set(key: String, value: String): String {
        checkIsInMulti()
        return stringCommands.set(key, value)
    }

    public func set(key: String, value: String, params: SetParams): ?String {
        checkIsInMulti()
        return stringCommands.set(key, value, params)
    }

    public func get(key: String): ?String {
        checkIsInMulti()
        return stringCommands.get(key)
    }

    public func setGet(key: String, value: String): ?String {
        checkIsInMulti()
        return stringCommands.setGet(key, value)
    }

    public func setGet(key: String, value: String, params: SetParams): ?String {
        checkIsInMulti()
        return stringCommands.setGet(key, value, params)
    }

    public func getDel(key: String): ?String {
        checkIsInMulti()
        return stringCommands.getDel(key)
    }

    public func getEx(key: String, params: GetExParams): ?String {
        checkIsInMulti()
        return stringCommands.getEx(key, params)
    }

    public func setrange(key: String, offset: Int64, value: String): Int64 {
        checkIsInMulti()
        return stringCommands.setrange(key, offset, value)
    }

    public func getrange(key: String, startOffset: Int64, endOffset: Int64): ?String {
        checkIsInMulti()
        return stringCommands.getrange(key, startOffset, endOffset)
    }

    public func getSet(key: String, value: String): ?String {
        checkIsInMulti()
        return stringCommands.getSet(key, value)
    }

    public func setnx(key: String, value: String): Int64 {
        checkIsInMulti()
        return stringCommands.setnx(key, value)
    }

    public func setex(key: String, seconds: Int64, value: String): String {
        checkIsInMulti()
        return stringCommands.setex(key, seconds, value)
    }

    public func psetex(key: String, milliseconds: Int64, value: String): String {
        checkIsInMulti()
        return stringCommands.psetex(key, milliseconds, value)
    }

    public func mget(keys: Array<String>): Array<?String> {
        checkIsInMulti()
        return stringCommands.mget(keys)
    }

    public func mset(keysvalues: Array<String>): String {
        checkIsInMulti()
        return stringCommands.mset(keysvalues)
    }

    public func msetnx(keysvalues: Array<String>): Int64 {
        checkIsInMulti()
        return stringCommands.msetnx(keysvalues)
    }

    public func incr(key: String): Int64 {
        checkIsInMulti()
        return stringCommands.incr(key)
    }

    public func incrBy(key: String, increment: Int64): Int64 {
        checkIsInMulti()
        return stringCommands.incrBy(key, increment)
    }

    public func incrByFloat(key: String, increment: Float64): Float64 {
        checkIsInMulti()
        return stringCommands.incrByFloat(key, increment)
    }

    public func decr(key: String): Int64 {
        checkIsInMulti()
        return stringCommands.decr(key)
    }

    public func decrBy(key: String, decrement: Int64): Int64 {
        checkIsInMulti()
        return stringCommands.decrBy(key, decrement)
    }

    public func append(key: String, value: String): Int64 {
        checkIsInMulti()
        return stringCommands.append(key, value)
    }

    public func substr(key: String, start: Int64, end: Int64): ?String {
        checkIsInMulti()
        return stringCommands.substr(key, start, end)
    }

    public func strlen(key: String): Int64 {
        checkIsInMulti()
        return stringCommands.strlen(key)
    }

    public open func checkIsInMulti(): Unit {}
}
