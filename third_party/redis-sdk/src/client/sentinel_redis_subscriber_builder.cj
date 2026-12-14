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
 * 创建哨兵模式的连接Master的Redis订阅者
 */
public class SentinelRedisSubscriberBuilder <: RedisClientBuilderBase {
    public static func builder(masterName: String): SentinelRedisSubscriberBuilder {
        return SentinelRedisSubscriberBuilder(masterName)
    }

    public static func builder(sentinelConfig: SentinelRedisClientConfig): SentinelRedisSubscriberBuilder {
        return SentinelRedisSubscriberBuilder(sentinelConfig)
    }

    public static func buildSentineledSubscriber(masterName: String, hostAndPorts: Array<HostAndPort>): RedisSubscriber {
        let clientBuilder = builder(masterName)
        return clientBuilder.addSentinelHostAndPorts(hostAndPorts).build()
    }

    public static func buildSentinelAuthSubscriber(
        masterName: String,
        sentinelPassword: String,
        hostAndPorts: Array<HostAndPort>
    ): RedisSubscriber {
        let clientBuilder = builder(masterName)
        return clientBuilder.addSentinelHostAndPorts(hostAndPorts).sentinelPassword(sentinelPassword).build()
    }

    public static func buildSentinelAuthSubscriber(
        masterName: String,
        sentinelUser: String,
        sentinelPassword: String,
        hostAndPorts: Array<HostAndPort>
    ): RedisSubscriber {
        let clientBuilder = builder(masterName)
        return clientBuilder
            .addSentinelHostAndPorts(hostAndPorts)
            .sentinelUser(sentinelUser)
            .sentinelPassword(sentinelPassword)
            .build()
    }

    public static func buildMasterAuthSubscriber(
        masterName: String,
        masterPassword: String,
        hostAndPorts: Array<HostAndPort>
    ): RedisSubscriber {
        let clientBuilder = builder(masterName)
        return clientBuilder.addSentinelHostAndPorts(hostAndPorts).masterPassword(masterPassword).build()
    }

    public static func buildMasterAuthSubscriber(
        masterName: String,
        masterUser: String,
        masterPassword: String,
        hostAndPorts: Array<HostAndPort>
    ): RedisSubscriber {
        let clientBuilder = builder(masterName)
        return clientBuilder
            .addSentinelHostAndPorts(hostAndPorts)
            .masterUser(masterUser)
            .masterPassword(masterPassword)
            .build()
    }

    public static func buildSentinelAndMasterAuthSubscriber(
        masterName: String,
        sentinelPassword: String,
        masterPassword: String,
        hostAndPorts: Array<HostAndPort>
    ): RedisSubscriber {
        let clientBuilder = builder(masterName)
        return clientBuilder
            .addSentinelHostAndPorts(hostAndPorts)
            .sentinelPassword(sentinelPassword)
            .masterPassword(masterPassword)
            .build()
    }

    public static func buildSentinelAndMasterAuthSubscriber(
        masterName: String,
        sentinelUser: String,
        sentinelPassword: String,
        masterUser: String,
        masterPassword: String,
        hostAndPorts: Array<HostAndPort>
    ): RedisSubscriber {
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

    public func checkSubscribeMessageInterval(checkSubscribeMessageInterval: Duration) {
        sentinelConfig.checkSubscribeMessageInterval = checkSubscribeMessageInterval
        return this
    }

    public func build(): RedisSubscriber {
        let sentinelMasterProvider = SentinelMasterProvider(sentinelConfig, subscribeMode: true)
        sentinelMasterProvider.initialize()
        let sentinelCommandExectuor = SentinelCommandExectuor(sentinelMasterProvider)

        let subscribeHandler = RedisSubscriberHandler.getInstance()
        let redisSubscriber = RedisSubscriber(sentinelCommandExectuor, subscribeHandler)
        redisSubscriber.setCheckSubscribeMessageInterval(sentinelConfig.checkSubscribeMessageInterval)
        return redisSubscriber
    }
}
