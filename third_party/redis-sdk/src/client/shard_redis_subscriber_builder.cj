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

public class ShardRedisSubscriberBuilder {
    public static func builder(): ShardRedisSubscriberBuilder {
        return ShardRedisSubscriberBuilder()
    }

    public static func builder(clusterConfig: ClusterRedisClientConfig): ShardRedisSubscriberBuilder {
        return ShardRedisSubscriberBuilder(clusterConfig)
    }

    private let clusterConfig: ClusterRedisClientConfig

    /**
     * Private Constructor
     */
    private init() {
        this.clusterConfig = ClusterRedisClientConfig()
    }

    /**
     * Private Constructor
     */
    private init(clusterConfig: ClusterRedisClientConfig) {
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

    public func respVersion(respVersion: ProtocolVersion) {
        clusterConfig.respVersion = respVersion
        return this
    }

    public func respVersion(respVersion: Int64) {
        clusterConfig.respVersion = ProtocolVersion.fromInteger(respVersion)
        return this
    }

    public func user(user: String) {
        clusterConfig.user = user
        return this
    }

    public func password(password: Array<Byte>) {
        clusterConfig.password = password
        return this
    }

    public func password(password: String) {
        clusterConfig.password = password.toArray()
        return this
    }

    public func clientName(clientName: String) {
        clusterConfig.clientName = clientName
        return this
    }

    public func waitConnectionTimeout(waitConnectionTimeout: Duration) {
        clusterConfig.waitConnectionTimeout = waitConnectionTimeout
        return this
    }

    public func receiveBufferSize(receiveBufferSize: Int64) {
        clusterConfig.receiveBufferSize = receiveBufferSize
        return this
    }

    public func sendBufferSize(sendBufferSize: Int64) {
        clusterConfig.sendBufferSize = sendBufferSize
        return this
    }

    public func noDelay(noDelay: Bool) {
        clusterConfig.noDelay = noDelay
        return this
    }

    public func linger(linger: Duration) {
        clusterConfig.linger = linger
        return this
    }

    public func readTimeout(readTimeout: Duration) {
        clusterConfig.readTimeout = readTimeout
        return this
    }

    public func writeTimeout(writeTimeout: Duration) {
        clusterConfig.writeTimeout = writeTimeout
        return this
    }

    public func idleTimeout(idleTimeout: Duration) {
        clusterConfig.idleTimeout = idleTimeout
        return this
    }

    public func threadPoolName(threadPoolName: String) {
        clusterConfig.threadPoolName = threadPoolName
        return this
    }

    public func threadPoolQueueSize(threadPoolQueueSize: Int64) {
        clusterConfig.threadPoolQueueSize = threadPoolQueueSize
        return this
    }

    public func maxThreads(maxThreads: Int64) {
        clusterConfig.maxThreads = maxThreads
        return this
    }

    public func minThreads(minThreads: Int64) {
        clusterConfig.minThreads = minThreads
        return this
    }

    public func threadIdleTimeout(threadIdleTimeout: Duration) {
        clusterConfig.threadIdleTimeout = threadIdleTimeout
        return this
    }

    public func objectPoolLifo(objectPoolLifo: Bool) {
        clusterConfig.objectPoolLifo = objectPoolLifo
        return this
    }

    public func objectPoolEvictionIntervals(objectPoolEvictionIntervals: Duration) {
        clusterConfig.objectPoolEvictionIntervals = objectPoolEvictionIntervals
        return this
    }

    public func testOnCreate(testOnCreate: Bool) {
        clusterConfig.testOnCreate = testOnCreate
        return this
    }

    public func testOnBorrow(testOnBorrow: Bool) {
        clusterConfig.testOnBorrow = testOnBorrow
        return this
    }

    public func testOnReturn(testOnReturn: Bool) {
        clusterConfig.testOnReturn = testOnReturn
        return this
    }

    public func testWhileIdle(testWhileIdle: Bool) {
        clusterConfig.testWhileIdle = testWhileIdle
        return this
    }

    public func build(): ShardRedisSubscriber {
        let clusterConnectionProvider = ClusterConnectionProvider(clusterConfig, subscribeMode: true)
        let clusterCommandExecutor = ClusterCommandExecutor(
            clusterConnectionProvider,
            clusterConfig.maxAttempts,
            clusterConfig.maxTotalRetriesDuration
        )
        clusterConnectionProvider.initialize()

        let shardSubscriber = ShardRedisSubscriber(
            clusterConnectionProvider,
            RedisSubscriberHandler.getInstance()
        )
        return shardSubscriber
    }
}
