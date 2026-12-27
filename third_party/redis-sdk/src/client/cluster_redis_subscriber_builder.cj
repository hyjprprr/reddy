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
 * 创建集群模式的连接的Redis订阅者
 */
public class ClusterRedisSubscriberBuilder <: RedisClientBuilderBase {
    public static func builder(): ClusterRedisSubscriberBuilder {
        return ClusterRedisSubscriberBuilder()
    }

    public static func builder(clusterConfig: ClusterRedisClientConfig): ClusterRedisSubscriberBuilder {
        return ClusterRedisSubscriberBuilder(clusterConfig)
    }

    public static func buildClusterRedisSubscriber(host: String, port: UInt16): RedisSubscriber {
        let clientBuilder = builder()
        return clientBuilder.addClusterHostAndPort(host, port).build()
    }

    public static func buildClusterRedisSubscriber(password: String, host: String, port: UInt16): RedisSubscriber {
        let clientBuilder = builder()
        return clientBuilder.addClusterHostAndPort(host, port).password(password).build()
    }

    public static func buildClusterRedisSubscriber(user: String, password: String, host: String, port: UInt16): RedisSubscriber {
        let clientBuilder = builder()
        return clientBuilder.addClusterHostAndPort(host, port).user(user).password(password).build()
    }

    public static func buildClusterRedisSubscriber(hostAndPorts: Array<HostAndPort>): RedisSubscriber {
        let clientBuilder = builder()
        clientBuilder.addClusterHostAndPorts(ArrayList<HostAndPort>(hostAndPorts))
        return clientBuilder.build()
    }

    public static func buildClusterRedisSubscriber(password: String, hostAndPorts: Array<HostAndPort>): RedisSubscriber {
        let clientBuilder = builder()
        return clientBuilder.addClusterHostAndPorts(ArrayList<HostAndPort>(hostAndPorts)).password(password).build()
    }

    public static func buildClusterRedisSubscriber(user: String, password: String, hostAndPorts: Array<HostAndPort>): RedisSubscriber {
        let clientBuilder = builder()
        return clientBuilder
            .addClusterHostAndPorts(ArrayList<HostAndPort>(hostAndPorts))
            .user(user)
            .password(password)
            .build()
    }

    private let clusterConfig: ClusterRedisClientConfig

    /**
     * Private Constructor
     */
    private init() {
        this(ClusterRedisClientConfig())
    }

    /**
     * Private Constructor
     */
    private init(clusterConfig: ClusterRedisClientConfig) {
        super(clusterConfig)
        this.clusterConfig = clusterConfig
    }

    public func addClusterHostAndPort(hostAndPort: HostAndPort) {
        clusterConfig.addClusterHostAndPort(hostAndPort)
        return this
    }

    public func addClusterHostAndPort(host: String, port: UInt16) {
        clusterConfig.addClusterHostAndPort(host, port)
        return this
    }

    public func addClusterHostAndPorts(hostAndPorts: ArrayList<HostAndPort>) {
        clusterConfig.addClusterHostAndPorts(hostAndPorts)
        return this
    }

    public func closeClusterInfoCacheDelayDuration(closeClusterInfoCacheDelayDuration: Duration) {
        clusterConfig.closeClusterInfoCacheDelayDuration = closeClusterInfoCacheDelayDuration
        return this
    }

    public func checkSubscribeMessageInterval(checkSubscribeMessageInterval: Duration) {
        clusterConfig.checkSubscribeMessageInterval = checkSubscribeMessageInterval
        return this
    }

    public func build(): RedisSubscriber {
        let clusterProvider = ClusterConnectionProvider(clusterConfig, subscribeMode: true)
        let clusterCommandExecutor = ClusterCommandExecutor(
            clusterProvider,
            clusterConfig.maxAttempts,
            clusterConfig.maxTotalRetriesDuration
        )
        clusterProvider.initialize()

        let subscribeHandler = RedisSubscriberHandler.getInstance()
        let redisSubscriber = RedisSubscriber(clusterCommandExecutor, subscribeHandler)
        redisSubscriber.setCheckSubscribeMessageInterval(clusterConfig.checkSubscribeMessageInterval)
        return redisSubscriber
    }
}
