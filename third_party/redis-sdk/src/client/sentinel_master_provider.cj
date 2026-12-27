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

public open class SentinelMasterProvider <: Hashable & Equatable<SentinelMasterProvider> & ToString {
    private static let logger: Logger = LoggerFactory.getLogger("redis-sdk")

    private let id: Int64

    private static let idGenerator = AtomicInt64(0)

    private let sentinelManager: SentinelManager

    private let masterName: String

    private let sentinelConfig: SentinelRedisClientConfig

    private let respVersionAware: RespVersionAware = DefaultRespVersionAware()

    private let currentMaster: AtomicReference<HostAndPort>

    private let masterEndpoint: AtomicReference<ClientTcpEndpoint>

    private let switchMasterLock = Mutex()

    private let switchingMaster = AtomicBool(false)

    private let initialized = AtomicBool(false)

    private let subscribeMode: Bool

    public init(sentinelConfig: SentinelRedisClientConfig) {
        this(sentinelConfig, subscribeMode: false)
    }

    public init(sentinelConfig: SentinelRedisClientConfig, subscribeMode!: Bool) {
        this.id = idGenerator.fetchAdd(1)
        this.masterName = sentinelConfig.masterName
        this.sentinelConfig = sentinelConfig
        this.sentinelManager = SentinelManager.getSentinelManager(sentinelConfig)
        this.subscribeMode = subscribeMode
        this.currentMaster = AtomicReference<HostAndPort>(sentinelManager.getCurrentMaster())
        let endpoint = sentinelManager.buildMasterEndPoint(subscribeMode)
        let handshakeInfo = RedisClientBuilder.getHandShakeInfo(sentinelConfig)
        let clientInitializer: RedisClientInitializer = RedisClientInitializer(
            this.respVersionAware,
            handshakeInfo,
            sentinelConfig.waitResponseTimeout
        )
        endpoint.setConnectionInitializer(clientInitializer)
        endpoint.start()
        RedisClientBuilder.validClientEndPoint(endpoint)

        this.masterEndpoint = AtomicReference<ClientTcpEndpoint>(endpoint)
    }

    public func getSentinelConfig() {
        return this.sentinelConfig
    }

    public func getRespVersion(): ?ProtocolVersion {
        return respVersionAware.getRespVersion()
    }

    public open func initialize() {
        if (initialized.compareAndSwap(false, true)) {
            sentinelManager.addMasterProvider(this)
        }
    }

    public open func getMasterEndpoint(): ClientTcpEndpoint {
        if (switchingMaster.load()) {
            // 正在切换Master，等待切换完毕
            synchronized(switchMasterLock) {
                return masterEndpoint.load()
            }
        } else {
            return masterEndpoint.load()
        }

        throw RedisException("Could not connect to master")
    }

    public open func switchMaster(newMaster: HostAndPort): Unit {
        if (needSwitch(newMaster)) {
            try {
                switchingMaster.store(true)
                doSwitchMaster(newMaster)
            } finally {
                switchingMaster.store(false)
            }
        }
    }

    private func doSwitchMaster(newMaster: HostAndPort) {
        let oldMaster = currentMaster.load()
        synchronized(switchMasterLock) {
            if (currentMaster.compareAndSwap(oldMaster, newMaster)) {
                // 关闭旧的Master的连接
                let oldEndpoint = masterEndpoint.load()
                oldEndpoint.stop()

                try {
                    let endpoint = sentinelManager.buildMasterEndPoint(subscribeMode)

                    let handshakeInfo = RedisClientBuilder.getHandShakeInfo(sentinelConfig)
                    let clientInitializer: RedisClientInitializer = RedisClientInitializer(
                        respVersionAware,
                        handshakeInfo,
                        sentinelConfig.waitResponseTimeout
                    )
                    endpoint.setConnectionInitializer(clientInitializer)
                    endpoint.start()
                    // 设置ClientInitializer之后再验证连接
                    RedisClientBuilder.validClientEndPoint(endpoint)

                    currentMaster.store(newMaster)
                    masterEndpoint.store(endpoint)
                } catch (ex: Exception) {
                    logger.error("Failure to connect master: ${newMaster}", ex)
                    if (let Some(redisEx) <- (ex as RedisException)) {
                        throw redisEx
                    }

                    throw RedisException("Failure to connect master: ${newMaster}", ex)
                }
            }
        }
    }

    private func needSwitch(newMaster: HostAndPort) {
        let oldMaster = currentMaster.load()
        if (refEq(newMaster, oldMaster)) {
            return false
        }

        return newMaster != oldMaster
    }

    public open func close() {
        let endpoint = masterEndpoint.load()
        endpoint.stop()
        sentinelManager.removeMasterProvider(this)
    }

    public override func toString(): String {
        return "SentinelMasterProvider{id: ${id}, master name: ${masterName}}"
    }

    @OverflowWrapping
    public override func hashCode(): Int64 {
        var hashCode = 53 * id
        hashCode = hashCode + masterName.hashCode()
        return hashCode
    }

    public operator override func ==(other: SentinelMasterProvider): Bool {
        if (id != other.id) {
            return false
        }

        if (masterName != other.masterName) {
            return false
        }

        return true
    }

    public operator override func !=(other: SentinelMasterProvider): Bool {
        if (id != other.id) {
            return true
        }

        if (masterName != other.masterName) {
            return true
        }

        return false
    }
}
