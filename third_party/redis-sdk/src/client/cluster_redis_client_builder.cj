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
 * 创建集群模式的Redis客户端
 */
public class ClusterRedisClientBuilder <: RedisClientBuilderBase {
    public static func builder(): ClusterRedisClientBuilder {
        return ClusterRedisClientBuilder()
    }

    public static func builder(clusterConfig: ClusterRedisClientConfig): ClusterRedisClientBuilder {
        return ClusterRedisClientBuilder(clusterConfig)
    }

    public static func buildClusterRedisClient(host: String, port: UInt16): ClusterRedisClient {
        let clientBuilder = builder()
        return clientBuilder.addClusterHostAndPort(host, port).build()
    }

    public static func buildClusterRedisClient(password: String, host: String, port: UInt16): ClusterRedisClient {
        let clientBuilder = builder()
        return clientBuilder.addClusterHostAndPort(host, port).password(password).build()
    }

    public static func buildClusterRedisClient(user: String, password: String, host: String, port: UInt16): ClusterRedisClient {
        let clientBuilder = builder()
        return clientBuilder.addClusterHostAndPort(host, port).user(user).password(password).build()
    }

    public static func buildClusterRedisClient(hostAndPorts: Array<HostAndPort>): ClusterRedisClient {
        let clientBuilder = builder()
        clientBuilder.addClusterHostAndPorts(ArrayList<HostAndPort>(hostAndPorts))
        return clientBuilder.build()
    }

    public static func buildClusterRedisClient(password: String, hostAndPorts: Array<HostAndPort>): ClusterRedisClient {
        let clientBuilder = builder()
        return clientBuilder.addClusterHostAndPorts(ArrayList<HostAndPort>(hostAndPorts)).password(password).build()
    }

    public static func buildClusterRedisClient(user: String, password: String, hostAndPorts: Array<HostAndPort>): ClusterRedisClient {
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

    public func maxAttempts(maxAttempts: Int64) {
        if (maxAttempts > 0) {
            clusterConfig.maxAttempts = maxAttempts
        }
        return this
    }

    public func maxTotalRetriesDuration(maxTotalRetriesDuration: Duration) {
        clusterConfig.maxTotalRetriesDuration = maxTotalRetriesDuration
        return this
    }

    public func topologyRefreshPeriod(topologyRefreshPeriod: Duration) {
        clusterConfig.topologyRefreshPeriod = topologyRefreshPeriod
        return this
    }

    public func closeClusterInfoCacheDelayDuration(closeClusterInfoCacheDelayDuration: Duration) {
        clusterConfig.closeClusterInfoCacheDelayDuration = closeClusterInfoCacheDelayDuration
        return this
    }

    public func build(): ClusterRedisClient {
        let clusterConnectionProvider = ClusterConnectionProvider(clusterConfig)
        let clusterCommandExecutor = ClusterCommandExecutor(
            clusterConnectionProvider,
            clusterConfig.maxAttempts,
            clusterConfig.maxTotalRetriesDuration
        )
        clusterConnectionProvider.initialize()
        let redisClient = ClusterRedisClient(this.clusterConfig, clusterCommandExecutor)
        return redisClient
    }
}
