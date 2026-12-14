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
 * RedisClient, 支持执行所有命令，包括哨兵模式和集群模式的管理命令。
 */
public open class RedisClient <: UnifiedRedisClient & CommandCommands & ConfigCommands & ControlCommands & DataBaseCommands & ModuleCommands & PubSubCommands & ServerCommands & SentinelCommands & ClusterCommands & ShardPubSubCommands {
    private let clusterCommands: ClusterCommandsImpl

    private let commandCommands: CommandCommandsImpl

    private let configCommands: ConfigCommandsImpl

    private let controlCommands: ControlCommandsImpl

    private let databaseCommands: DataBaseCommandsImpl

    private let moduleCommands: ModuleCommandsImpl

    private let pipelineCommands: PipelineCommandsImpl

    private let pubsubCommands: PubSubCommandsImpl

    private let serverCommands: ServerCommandsImpl

    private let sentinelCommands: SentinelCommandsImpl

    private let shardPubSubCommands: ShardPubSubCommandsImpl

    private let transactionCommands: TransactionCommandsImpl

    private var redisTransaction: ?RedisTransaction = None

    private var isInWatch: Bool = false

    public init(clientConfig: RedisClientConfigBase, commandExecutor: CommandExecutor) {
        super(clientConfig, commandExecutor)
        this.clusterCommands = ClusterCommandsImpl(commandExecutor)
        this.commandCommands = CommandCommandsImpl(commandExecutor)
        this.configCommands = ConfigCommandsImpl(commandExecutor)
        this.controlCommands = ControlCommandsImpl(commandExecutor)
        this.databaseCommands = DataBaseCommandsImpl(commandExecutor)
        this.moduleCommands = ModuleCommandsImpl(commandExecutor)
        this.pipelineCommands = PipelineCommandsImpl(commandExecutor)
        this.pubsubCommands = PubSubCommandsImpl(commandExecutor)
        this.serverCommands = ServerCommandsImpl(commandExecutor, clientConfig.shutdownTimeout)
        this.sentinelCommands = SentinelCommandsImpl(commandExecutor)
        this.shardPubSubCommands = ShardPubSubCommandsImpl(commandExecutor)
        this.transactionCommands = TransactionCommandsImpl(commandExecutor)
    }

    public func getAclCommands(): AclCommands {
        return this.controlCommands
    }

    public func getClientCommands(): ClientCommands {
        return this.controlCommands
    }

    public func getConfigCommands(): ConfigCommands {
        return this.configCommands
    }

    public func getCommandCommands(): CommandCommands {
        return this.commandCommands
    }

    public func getDataBaseCommands(): DataBaseCommands {
        return this.databaseCommands
    }

    public func getModuleCommands(): ModuleCommands {
        return this.moduleCommands
    }

    public func getPipelineCommands(): PipelineCommands {
        return this.pipelineCommands
    }

    public func executePipeline(commands: Array<RedisCommand>): Unit {
        checkIsInMulti()
        pipelineCommands.executePipeline(commands)
    }

    public func aclWhoAmI(): String {
        checkIsInMulti()
        return controlCommands.aclWhoAmI()
    }

    public func aclGenPass(): String {
        checkIsInMulti()
        return controlCommands.aclGenPass()
    }

    public func aclGenPass(bits: Int64): String {
        checkIsInMulti()
        return controlCommands.aclGenPass(bits)
    }

    public func aclList(): ArrayList<String> {
        checkIsInMulti()
        return controlCommands.aclList()
    }

    public func aclUsers(): ArrayList<String> {
        checkIsInMulti()
        return controlCommands.aclUsers()
    }

    public func aclGetUser(name: String): ?HashMap<String, Any> {
        checkIsInMulti()
        return controlCommands.aclGetUser(name)
    }

    public func aclSetUser(name: String): String {
        checkIsInMulti()
        return controlCommands.aclSetUser(name)
    }

    public func aclSetUser(name: String, rules: Array<String>): String {
        checkIsInMulti()
        return controlCommands.aclSetUser(name, rules)
    }

    public func aclDelUser(names: Array<String>): Int64 {
        checkIsInMulti()
        return controlCommands.aclDelUser(names)
    }

    public func aclCat(): ArrayList<String> {
        checkIsInMulti()
        return controlCommands.aclCat()
    }

    public func aclCat(category: String): ArrayList<String> {
        checkIsInMulti()
        return controlCommands.aclCat(category)
    }

    public func aclLog(): ArrayList<HashMap<String, Any>> {
        checkIsInMulti()
        return controlCommands.aclLog()
    }

    public func aclLog(limit: Int64): ArrayList<HashMap<String, Any>> {
        checkIsInMulti()
        return controlCommands.aclLog(limit)
    }

    public func aclLogReset(): String {
        checkIsInMulti()
        return controlCommands.aclLogReset()
    }

    public func aclLoad(): String {
        checkIsInMulti()
        return controlCommands.aclLoad()
    }

    public func aclSave(): String {
        checkIsInMulti()
        return controlCommands.aclSave()
    }

    public func aclDryRun(username: String, commandName: String, args: Array<String>): String {
        checkIsInMulti()
        return controlCommands.aclDryRun(username, commandName, args)
    }

    public func aclDryRun(username: String, redisCommand: RedisCommand): String {
        checkIsInMulti()
        return controlCommands.aclDryRun(username, redisCommand)
    }

    public func clientKill(ipPort: String): String {
        checkIsInMulti()
        return controlCommands.clientKill(ipPort)
    }

    public func clientKill(ip: String, port: Int64): String {
        checkIsInMulti()
        return controlCommands.clientKill(ip, port)
    }

    public func clientKill(params: ClientKillParams): Int64 {
        checkIsInMulti()
        return controlCommands.clientKill(params)
    }

    public func clientGetname(): ?String {
        checkIsInMulti()
        return controlCommands.clientGetname()
    }

    public func clientList(): String {
        checkIsInMulti()
        return controlCommands.clientList()
    }

    public func clientList(clientType: ClientType): String {
        checkIsInMulti()
        return controlCommands.clientList(clientType)
    }

    public func clientList(clientIds: Array<Int64>): String {
        checkIsInMulti()
        return controlCommands.clientList(clientIds)
    }

    public func clientInfo(): String {
        checkIsInMulti()
        return controlCommands.clientInfo()
    }

    public func clientSetInfo(attr: ClientAttributeOption, value: String): String {
        checkIsInMulti()
        return controlCommands.clientSetInfo(attr, value)
    }

    public func clientSetname(name: String): String {
        checkIsInMulti()
        return controlCommands.clientSetname(name)
    }

    public func clientId(): Int64 {
        checkIsInMulti()
        return controlCommands.clientId()
    }

    public func clientUnblock(clientId: Int64): Int64 {
        checkIsInMulti()
        return controlCommands.clientUnblock(clientId)
    }

    public func clientUnblock(clientId: Int64, unblockType: UnblockType): Int64 {
        checkIsInMulti()
        return controlCommands.clientUnblock(clientId, unblockType)
    }

    public func clientPause(timeout: Int64): String {
        checkIsInMulti()
        return controlCommands.clientPause(timeout)
    }

    public func clientPause(timeout: Int64, mode: ClientPauseMode): String {
        checkIsInMulti()
        return controlCommands.clientPause(timeout, mode)
    }

    public func clientUnpause(): String {
        checkIsInMulti()
        return controlCommands.clientUnpause()
    }

    public func clientNoEvictOn(): String {
        checkIsInMulti()
        return controlCommands.clientNoEvictOn()
    }

    public func clientNoEvictOff(): String {
        checkIsInMulti()
        return controlCommands.clientNoEvictOff()
    }

    public func clientNoTouchOn(): String {
        checkIsInMulti()
        return controlCommands.clientNoTouchOn()
    }

    public func clientNoTouchOff(): String {
        checkIsInMulti()
        return controlCommands.clientNoTouchOff()
    }

    public func configGet(patterns: Array<String>): HashMap<String, String> {
        checkIsInMulti()
        return configCommands.configGet(patterns)
    }

    public func configSet(parameter: String, value: String): String {
        checkIsInMulti()
        return configCommands.configSet(parameter, value)
    }

    public func configSet(parameterValues: Array<String>): String {
        checkIsInMulti()
        return configCommands.configSet(parameterValues)
    }

    public func configSet(parameterValues: Map<String, String>): String {
        checkIsInMulti()
        return configCommands.configSet(parameterValues)
    }

    public func configResetStat(): String {
        checkIsInMulti()
        return configCommands.configResetStat()
    }

    public func configRewrite(): String {
        checkIsInMulti()
        return configCommands.configRewrite()
    }

    public func commandCount(): Int64 {
        checkIsInMulti()
        return commandCommands.commandCount()
    }

    public func commandDocs(commands: Array<String>): HashMap<String, CommandDocument> {
        checkIsInMulti()
        return commandCommands.commandDocs(commands)
    }

    public func commandGetKeys(command: Array<String>): ArrayList<String> {
        checkIsInMulti()
        return commandCommands.commandGetKeys(command)
    }

    public func commandGetKeysAndFlags(command: Array<String>): ArrayList<(String, ArrayList<String>)> {
        checkIsInMulti()
        return commandCommands.commandGetKeysAndFlags(command)
    }

    public func commandInfo(commands: Array<String>): HashMap<String, CommandInfo> {
        checkIsInMulti()
        return commandCommands.commandInfo(commands)
    }

    public func commandList(): ArrayList<String> {
        checkIsInMulti()
        return commandCommands.commandList()
    }

    public func commandListFilterBy(filterByParams: CommandListFilterByParams): ArrayList<String> {
        checkIsInMulti()
        return commandCommands.commandListFilterBy(filterByParams)
    }

    public func role(): ReplicationRole {
        checkIsInMulti()
        return controlCommands.role()
    }

    public func memoryDoctor(): String {
        checkIsInMulti()
        return controlCommands.memoryDoctor()
    }

    public func memoryPurge(): String {
        checkIsInMulti()
        return controlCommands.memoryPurge()
    }

    public func memoryStats(): MemoryStat {
        checkIsInMulti()
        return controlCommands.memoryStats()
    }

    public func select(index: Int64): String {
        checkIsInMulti()
        return databaseCommands.select(index)
    }

    public func dbSize(): Int64 {
        checkIsInMulti()
        return databaseCommands.dbSize()
    }

    public func flushDB(): String {
        checkIsInMulti()
        return databaseCommands.flushDB()
    }

    public func flushDB(flushMode: FlushMode): String {
        checkIsInMulti()
        return databaseCommands.flushDB(flushMode)
    }

    public func flushAll(): String {
        checkIsInMulti()
        return databaseCommands.flushAll()
    }

    public func flushAll(flushMode: FlushMode): String {
        checkIsInMulti()
        return databaseCommands.flushAll(flushMode)
    }

    public func swapDB(index1: Int64, index2: Int64): String {
        checkIsInMulti()
        return databaseCommands.swapDB(index1, index2)
    }

    public func copy(srcKey: String, dstKey: String, db: Int64, replace: Bool): Bool {
        checkIsInMulti()
        return databaseCommands.copy(srcKey, dstKey, db, replace)
    }

    public func move(key: String, dbIndex: Int64): Int64 {
        checkIsInMulti()
        return databaseCommands.move(key, dbIndex)
    }

    public func migrate(host: String, port: Int64, key: String, destinationDB: Int64, timeout: Int64): String {
        checkIsInMulti()
        return databaseCommands.migrate(host, port, key, destinationDB, timeout)
    }

    public func migrate(
        host: String,
        port: Int64,
        destinationDB: Int64,
        timeout: Int64,
        params: MigrateParams,
        keys: Array<String>
    ): String {
        checkIsInMulti()
        return databaseCommands.migrate(host, port, destinationDB, timeout, params, keys)
    }

    public func moduleLoad(path: String): String {
        checkIsInMulti()
        return moduleCommands.moduleLoad(path)
    }

    public func moduleLoad(path: String, args: Array<String>): String {
        checkIsInMulti()
        return moduleCommands.moduleLoad(path, args)
    }

    public func moduleLoadEx(path: String, params: ModuleLoadExParams): String {
        checkIsInMulti()
        return moduleCommands.moduleLoadEx(path, params)
    }

    public func moduleUnload(name: String): String {
        checkIsInMulti()
        return moduleCommands.moduleUnload(name)
    }

    public func moduleList(): ArrayList<Module> {
        checkIsInMulti()
        return moduleCommands.moduleList()
    }

    public func publish(channel: String, message: String): Int64 {
        checkIsInMulti()
        return pubsubCommands.publish(channel, message)
    }

    public func pubsubChannels(): ArrayList<String> {
        checkIsInMulti()
        return pubsubCommands.pubsubChannels()
    }

    public func pubsubChannels(pattern: String): ArrayList<String> {
        checkIsInMulti()
        return pubsubCommands.pubsubChannels(pattern)
    }

    public func pubsubNumPat(): Int64 {
        checkIsInMulti()
        return pubsubCommands.pubsubNumPat()
    }

    public func pubsubNumSub(channels: Array<String>): HashMap<String, Int64> {
        checkIsInMulti()
        return pubsubCommands.pubsubNumSub(channels)
    }

    public func ping(): String {
        checkIsInMulti()
        return serverCommands.ping()
    }

    public func ping(message: String): String {
        checkIsInMulti()
        return serverCommands.ping(message)
    }

    public func echo(message: String): String {
        checkIsInMulti()
        return serverCommands.echo(message)
    }

    public func auth(password: String): String {
        checkIsInMulti()
        return serverCommands.auth(password)
    }

    public func auth(user: String, password: String): String {
        checkIsInMulti()
        return serverCommands.auth(user, password)
    }

    public func save(): String {
        checkIsInMulti()
        return serverCommands.save()
    }

    public func bgsave(): String {
        checkIsInMulti()
        return serverCommands.bgsave()
    }

    public func bgsaveSchedule(): String {
        checkIsInMulti()
        return serverCommands.bgsaveSchedule()
    }

    public func bgrewriteaof(): String {
        checkIsInMulti()
        return serverCommands.bgrewriteaof()
    }

    public func lastsave(): Int64 {
        checkIsInMulti()
        return serverCommands.lastsave()
    }

    public func shutdown(): Unit {
        checkIsInMulti()
        return serverCommands.shutdown()
    }

    public func shutdown(saveMode: SaveMode): Unit {
        checkIsInMulti()
        return serverCommands.shutdown(saveMode)
    }

    public func shutdown(shutdownParams: ShutdownParams): Unit {
        checkIsInMulti()
        return serverCommands.shutdown(shutdownParams)
    }

    public func shutdownAbort(): String {
        checkIsInMulti()
        return serverCommands.shutdownAbort()
    }

    public func info(): String {
        checkIsInMulti()
        return serverCommands.info()
    }

    public func info(section: String): String {
        checkIsInMulti()
        return serverCommands.info(section)
    }

    public func info(sections: Array<String>): String {
        checkIsInMulti()
        return serverCommands.info(sections)
    }

    public func slaveof(host: String, port: Int64): String {
        checkIsInMulti()
        return serverCommands.slaveof(host, port)
    }

    public func slaveofNoOne(): String {
        checkIsInMulti()
        return serverCommands.slaveofNoOne()
    }

    public func replicaof(host: String, port: Int64): String {
        checkIsInMulti()
        return serverCommands.replicaof(host, port)
    }

    public func replicaofNoOne(): String {
        checkIsInMulti()
        return serverCommands.replicaofNoOne()
    }

    public func wait(replicas: Int64, timeout: Int64): Int64 {
        checkIsInMulti()
        return serverCommands.wait(replicas, timeout)
    }

    public func waitReplicas(replicas: Int64, timeout: Int64): Int64 {
        checkIsInMulti()
        return serverCommands.waitReplicas(replicas, timeout)
    }

    public func waitAOF(numLocal: Int64, numReplicas: Int64, timeout: Int64): (Int64, Int64) {
        checkIsInMulti()
        return serverCommands.waitAOF(numLocal, numReplicas, timeout)
    }

    public func lolwut(): String {
        checkIsInMulti()
        return serverCommands.lolwut()
    }

    public func lolwut(lolwutParams: LolwutParams): String {
        checkIsInMulti()
        return serverCommands.lolwut(lolwutParams)
    }

    public func reset(): String {
        checkIsInMulti()
        return serverCommands.reset()
    }

    public func latencyDoctor(): String {
        checkIsInMulti()
        return serverCommands.latencyDoctor()
    }

    public func pubsubShardChannels(): ArrayList<String> {
        checkIsInMulti()
        return shardPubSubCommands.pubsubShardChannels()
    }

    public func pubsubShardChannels(pattern: String): ArrayList<String> {
        checkIsInMulti()
        return shardPubSubCommands.pubsubShardChannels(pattern)
    }

    public func pubsubShardNumSub(channels: Array<String>): HashMap<String, Int64> {
        checkIsInMulti()
        return shardPubSubCommands.pubsubShardNumSub(channels)
    }

    public func sentinelFailover(masterName: String): String {
        checkIsInMulti()
        return sentinelCommands.sentinelFailover(masterName)
    }

    public func sentinelGetMasterAddrByName(masterName: String): ?(String, String) {
        checkIsInMulti()
        return sentinelCommands.sentinelGetMasterAddrByName(masterName)
    }

    public func sentinelMaster(masterName: String): HashMap<String, String> {
        checkIsInMulti()
        return sentinelCommands.sentinelMaster(masterName)
    }

    public func sentinelMasters(): ArrayList<HashMap<String, String>> {
        checkIsInMulti()
        return sentinelCommands.sentinelMasters()
    }

    public func sentinelMonitor(masterName: String, ip: String, port: Int64, quorum: Int64): String {
        checkIsInMulti()
        return sentinelCommands.sentinelMonitor(masterName, ip, port, quorum)
    }

    public func sentinelMyId(): String {
        checkIsInMulti()
        return sentinelCommands.sentinelMyId()
    }

    public func sentinelRemove(masterName: String): String {
        checkIsInMulti()
        return sentinelCommands.sentinelRemove(masterName)
    }

    public func sentinelReplicas(masterName: String): ArrayList<HashMap<String, String>> {
        checkIsInMulti()
        return sentinelCommands.sentinelReplicas(masterName)
    }

    public func sentinelReset(pattern: String): Float64 {
        checkIsInMulti()
        return sentinelCommands.sentinelReset(pattern)
    }

    public func sentinelSentinels(masterName: String): ArrayList<HashMap<String, String>> {
        checkIsInMulti()
        return sentinelCommands.sentinelSentinels(masterName)
    }

    public func sentinelSet(masterName: String, parameterMap: Map<String, String>): String {
        checkIsInMulti()
        return sentinelCommands.sentinelSet(masterName, parameterMap)
    }

    public func asking(): String {
        checkIsInMulti()
        return clusterCommands.asking()
    }

    public func clusterAddSlots(slots: Array<Int64>): String {
        checkIsInMulti()
        return clusterCommands.clusterAddSlots(slots)
    }

    public func clusterAddSlotsRange(ranges: Array<Int64>): String {
        checkIsInMulti()
        return clusterCommands.clusterAddSlotsRange(ranges)
    }

    public func clusterBumpEpoch(): String {
        checkIsInMulti()
        return clusterCommands.clusterBumpEpoch()
    }

    public func clusterCountFailureReports(nodeId: String): Int64 {
        checkIsInMulti()
        return clusterCommands.clusterCountFailureReports(nodeId)
    }

    public func clusterCountKeysInSlot(slot: Int64): Int64 {
        checkIsInMulti()
        return clusterCommands.clusterCountKeysInSlot(slot)
    }

    public func clusterDelSlots(slots: Array<Int64>): String {
        checkIsInMulti()
        return clusterCommands.clusterDelSlots(slots)
    }

    public func clusterDelSlotsRange(ranges: Array<Int64>): String {
        checkIsInMulti()
        return clusterCommands.clusterDelSlotsRange(ranges)
    }

    public func clusterFailover(): String {
        checkIsInMulti()
        return clusterCommands.clusterFailover()
    }

    public func clusterFailover(failoverOption: ClusterFailoverOption): String {
        checkIsInMulti()
        return clusterCommands.clusterFailover(failoverOption)
    }

    public func clusterFlushSlots(): String {
        checkIsInMulti()
        return clusterCommands.clusterFlushSlots()
    }

    public func clusterForget(nodeId: String): String {
        checkIsInMulti()
        return clusterCommands.clusterForget(nodeId)
    }

    public func clusterGetKeysInSlot(slot: Int64, count: Int64): ArrayList<String> {
        checkIsInMulti()
        return clusterCommands.clusterGetKeysInSlot(slot, count)
    }

    public func clusterInfo(): String {
        checkIsInMulti()
        return clusterCommands.clusterInfo()
    }

    public func clusterKeySlot(key: String): Int64 {
        checkIsInMulti()
        return clusterCommands.clusterKeySlot(key)
    }

    public func clusterLinks(): ArrayList<HashMap<String, ?Any>> {
        checkIsInMulti()
        return clusterCommands.clusterLinks()
    }

    public func clusterMeet(ip: String, port: Int64) {
        checkIsInMulti()
        return clusterCommands.clusterMeet(ip, port)
    }

    public func clusterMyId(): ?String {
        checkIsInMulti()
        return clusterCommands.clusterMyId()
    }

    public func clusterMyShardId(): String {
        checkIsInMulti()
        return clusterCommands.clusterMyShardId()
    }

    public func clusterNodes(): String {
        checkIsInMulti()
        return clusterCommands.clusterNodes()
    }

    public func clusterReplicas(nodeId: String): ArrayList<String> {
        checkIsInMulti()
        return clusterCommands.clusterReplicas(nodeId)
    }

    public func clusterReplicate(nodeId: String): String {
        checkIsInMulti()
        return clusterCommands.clusterReplicate(nodeId)
    }

    public func clusterReset(): String {
        checkIsInMulti()
        return clusterCommands.clusterReset()
    }

    public func clusterReset(resetType: ClusterResetType): String {
        checkIsInMulti()
        return clusterCommands.clusterReset(resetType)
    }

    public func clusterSaveConfig(): String {
        checkIsInMulti()
        return clusterCommands.clusterSaveConfig()
    }

    public func clusterSetConfigEpoch(configEpoch: Int64): String {
        checkIsInMulti()
        return clusterCommands.clusterSetConfigEpoch(configEpoch)
    }

    public func clusterSetSlotImporting(slot: Int64, nodeId: String): String {
        checkIsInMulti()
        return clusterCommands.clusterSetSlotImporting(slot, nodeId)
    }

    public func clusterSetSlotMigrating(slot: Int64, nodeId: String): String {
        checkIsInMulti()
        return clusterCommands.clusterSetSlotMigrating(slot, nodeId)
    }

    public func clusterSetSlotNode(slot: Int64, nodeId: String): String {
        checkIsInMulti()
        return clusterCommands.clusterSetSlotNode(slot, nodeId)
    }

    public func clusterSetSlotStable(slot: Int64): String {
        checkIsInMulti()
        return clusterCommands.clusterSetSlotStable(slot)
    }

    public func clusterShards(): ArrayList<ClusterShardInfo> {
        checkIsInMulti()
        return clusterCommands.clusterShards()
    }

    public func readonly(): String {
        checkIsInMulti()
        return clusterCommands.readonly()
    }

    public func readwrite(): String {
        checkIsInMulti()
        return clusterCommands.readwrite()
    }

    public func clusterSlots(): ArrayList<Any> {
        checkIsInMulti()
        return clusterCommands.clusterSlots()
    }

    public func multi(): Transaction {
        checkIsInMulti()
        var transaction = RedisTransaction(this, this.getCommandExecutor())
        this.redisTransaction = transaction
        return transaction
    }

    public func watch(keys: Array<String>): String {
        checkIsInMulti()
        var status = transactionCommands.watch(keys)
        isInWatch = true
        return status
    }

    public func unwatch(): String {
        checkIsInMulti()
        let status = transactionCommands.unwatch()
        isInWatch = false
        return status
    }

    public func resetState() {
        if (isInWatch) {
            transactionCommands.unwatch()
            isInWatch = false
        }
        if (let Some(transaction) <- this.redisTransaction) {
            transaction.close()
        }
        this.redisTransaction = None
    }

    public func checkIsInMulti(): Unit {
        if (let Some(transaction) <- this.redisTransaction) {
            throw RedisException("Cannot use redis_sdk when in Multi. Please use Transaction or reset redis_sdk state.")
        }
    }
}
