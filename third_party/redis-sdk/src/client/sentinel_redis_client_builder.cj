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
 * 创建哨兵模式的连接Master的Redis客户端
 */
public class SentinelRedisClientBuilder <: RedisClientBuilderBase {
    public static func builder(masterName: String): SentinelRedisClientBuilder {
        return SentinelRedisClientBuilder(masterName)
    }

    public static func builder(sentinelConfig: SentinelRedisClientConfig): SentinelRedisClientBuilder {
        return SentinelRedisClientBuilder(sentinelConfig)
    }

    public static func buildSentineledClient(masterName: String, hostAndPorts: Array<HostAndPort>): RedisClient {
        let clientBuilder = builder(masterName)
        return clientBuilder.addSentinelHostAndPorts(hostAndPorts).build()
    }

    public static func buildSentinelAuthClient(
        masterName: String,
        sentinelPassword: String,
        hostAndPorts: Array<HostAndPort>
    ): RedisClient {
        let clientBuilder = builder(masterName)
        return clientBuilder.addSentinelHostAndPorts(hostAndPorts).sentinelPassword(sentinelPassword).build()
    }

    public static func buildSentinelAuthClient(
        masterName: String,
        sentinelUser: String,
        sentinelPassword: String,
        hostAndPorts: Array<HostAndPort>
    ): RedisClient {
        let clientBuilder = builder(masterName)
        return clientBuilder
            .addSentinelHostAndPorts(hostAndPorts)
            .sentinelUser(sentinelUser)
            .sentinelPassword(sentinelPassword)
            .build()
    }

    public static func buildMasterAuthClient(
        masterName: String,
        masterPassword: String,
        hostAndPorts: Array<HostAndPort>
    ): RedisClient {
        let clientBuilder = builder(masterName)
        return clientBuilder.addSentinelHostAndPorts(hostAndPorts).masterPassword(masterPassword).build()
    }

    public static func buildMasterAuthClient(
        masterName: String,
        masterUser: String,
        masterPassword: String,
        hostAndPorts: Array<HostAndPort>
    ): RedisClient {
        let clientBuilder = builder(masterName)
        return clientBuilder
            .addSentinelHostAndPorts(hostAndPorts)
            .masterUser(masterUser)
            .masterPassword(masterPassword)
            .build()
    }

    public static func buildSentinelAndMasterAuthClient(
        masterName: String,
        sentinelPassword: String,
        masterPassword: String,
        hostAndPorts: Array<HostAndPort>
    ): RedisClient {
        let clientBuilder = builder(masterName)
        return clientBuilder
            .addSentinelHostAndPorts(hostAndPorts)
            .sentinelPassword(sentinelPassword)
            .masterPassword(masterPassword)
            .build()
    }

    public static func buildSentinelAndMasterAuthClient(
        masterName: String,
        sentinelUser: String,
        sentinelPassword: String,
        masterUser: String,
        masterPassword: String,
        hostAndPorts: Array<HostAndPort>
    ): RedisClient {
        let clientBuilder = builder(masterName)
        return clientBuilder
            .addSentinelHostAndPorts(hostAndPorts)
            .sentinelUser(sentinelUser)
            .sentinelPassword(sentinelPassword)
            .masterUser(masterUser)
            .masterPassword(masterPassword)
            .build()
    }

    private let sentinelConfig: SentinelRedisClientConfig

    /**
     * Private Constructor
     */
    private init(masterName: String) {
        this(SentinelRedisClientConfig(masterName))
    }

    /**
     * Private Constructor
     */
    private init(sentinelConfig: SentinelRedisClientConfig) {
        super(sentinelConfig)
        this.sentinelConfig = sentinelConfig
    }

    public func addSentinelHostAndPort(hostAndPort: HostAndPort) {
        sentinelConfig.addSentinelHostAndPort(hostAndPort)
        return this
    }

    public func addSentinelHostAndPort(host: String, port: UInt16) {
        sentinelConfig.addSentinelHostAndPort(host, port)
        return this
    }

    public func addSentinelHostAndPorts(hostAndPorts: Array<HostAndPort>) {
        sentinelConfig.addSentinelHostAndPorts(hostAndPorts)
        return this
    }

    public func addSentinelHostAndPorts(hostAndPorts: ArrayList<HostAndPort>) {
        sentinelConfig.addSentinelHostAndPorts(hostAndPorts)
        return this
    }

    public func sentinelUser(sentinelUser: String) {
        sentinelConfig.sentinelUser = sentinelUser
        return this
    }

    public func sentinelPassword(sentinelPassword: Array<Byte>) {
        sentinelConfig.sentinelPassword = sentinelPassword
        return this
    }

    public func sentinelPassword(sentinelPassword: String) {
        sentinelConfig.sentinelPassword = sentinelPassword.toArray()
        return this
    }

    public func maxAttempts(maxAttempts: Int64) {
        if (maxAttempts > 0) {
            sentinelConfig.maxAttempts = maxAttempts
        }
        return this
    }

    public func maxTotalRetriesDuration(maxTotalRetriesDuration: Duration) {
        sentinelConfig.maxTotalRetriesDuration = maxTotalRetriesDuration
        return this
    }

    public func closeSentinelManagerDelayDuration(closeSentinelManagerDelayDuration: Duration) {
        sentinelConfig.closeSentinelManagerDelayDuration = closeSentinelManagerDelayDuration
        return this
    }

    public func masterUser(masterUser: String) {
        sentinelConfig.user = masterUser
        return this
    }

    public func masterPassword(masterPassword: Array<Byte>) {
        sentinelConfig.password = masterPassword
        return this
    }

    public func masterPassword(masterPassword: String) {
        sentinelConfig.password = masterPassword.toArray()
        return this
    }

    public func build(): RedisClient {
        let sentinelMasterProvider = SentinelMasterProvider(sentinelConfig)
        let sentinelCommandExectuor: SentinelCommandExectuor
        if (sentinelConfig.maxAttempts > 1) {
            sentinelCommandExectuor = SentinelCommandExectuor(
                sentinelMasterProvider,
                sentinelConfig.maxAttempts,
                sentinelConfig.maxTotalRetriesDuration
            )
        } else {
            sentinelCommandExectuor = SentinelCommandExectuor(sentinelMasterProvider)
        }

        sentinelMasterProvider.initialize()

        let redisClient = RedisClient(this.sentinelConfig, sentinelCommandExectuor)
        return redisClient
    }

    static func buildSentinelSubscriber(
        hostAndPort: HostAndPort,
        sentinelConfig: SentinelRedisClientConfig,
        threadPool: ThreadPool
    ): RedisSubscriber {
        let tcpEndpoint = buildSentinelEndPoint(hostAndPort, sentinelConfig, threadPool)

        // 添加编解码器
        let subscribeHandler = RedisSubscriberHandler.getInstance()
        RedisSubscriberBuilder.configEndpoint(tcpEndpoint, subscribeHandler)

        let commandExecutor = DefaultCommandExecutor(tcpEndpoint)
        let redisSubscriber = RedisSubscriber(commandExecutor, subscribeHandler)
        redisSubscriber.setCheckSubscribeMessageInterval(sentinelConfig.checkSubscribeMessageInterval)

        let handshakeInfo = getSentinelHandShakeInfo(sentinelConfig)
        let clientInitializer: RedisClientInitializer = RedisClientInitializer(
            commandExecutor.getRespVersionAware(),
            handshakeInfo,
            sentinelConfig.waitResponseTimeout
        )
        tcpEndpoint.setConnectionInitializer(clientInitializer)
        tcpEndpoint.start()
        // 设置ClientInitializer之后再验证连接
        RedisClientBuilder.validClientEndPoint(tcpEndpoint)
        return redisSubscriber
    }

    /**
     * 创建连接Sentinel的ClientTcpEndpoint
     */
    private static func buildSentinelEndPoint(
        hostAndPort: HostAndPort,
        sentinelConfig: SentinelRedisClientConfig,
        threadPool: ThreadPool
    ): ClientTcpEndpoint {
        let config = ClientEndpointConfig()
        config.host = hostAndPort.host
        config.port = hostAndPort.port

        sentinelConfig.configTcpEndpointOptions(config)
        let tcpEndpoint = ClientTcpEndpoint(config, threadPool)
        return tcpEndpoint
    }

    /**
     * 获取Sentinel实例的认证信息
     */
    private static func getSentinelHandShakeInfo(sentinelConfig: SentinelRedisClientConfig): ClientHandshakeInfo {
        let handshakeInfo = ClientHandshakeInfo()
        if (let Some(respVersion) <- sentinelConfig.respVersion) {
            handshakeInfo.respVersion = respVersion
        }

        if (let Some(user) <- sentinelConfig.sentinelUser) {
            handshakeInfo.user = user
        }

        if (let Some(password) <- sentinelConfig.sentinelPassword) {
            handshakeInfo.password = password
        }

        if (let Some(clientName) <- sentinelConfig.clientName) {
            handshakeInfo.clientName = clientName
        }

        return handshakeInfo
    }
}
