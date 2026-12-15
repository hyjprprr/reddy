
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

public abstract class RedisClientBuilderBase {
    private let clientConfig: RedisClientConfigBase

    /**
     * Private Constructor
     */
    protected init(clientConfig: RedisClientConfigBase) {
        this.clientConfig = clientConfig
    }

    public func respVersion(respVersion: ProtocolVersion) {
        clientConfig.respVersion = respVersion
        return this
    }

    public func respVersion(respVersion: Int64) {
        clientConfig.respVersion = ProtocolVersion.fromInteger(respVersion)
        return this
    }

    public func user(user: String) {
        clientConfig.user = user
        return this
    }

    public func password(password: Array<Byte>) {
        clientConfig.password = password
        return this
    }

    public func password(password: String) {
        clientConfig.password = password.toArray()
        return this
    }

    public func clientName(clientName: String) {
        clientConfig.clientName = clientName
        return this
    }

    /** 打开 TLS；哨兵/集群的所有节点连接受同一份配置约束。 */
    public func tlsEnabled(tlsEnabled: Bool) {
        clientConfig.tlsEnabled = tlsEnabled
        return this
    }

    /** 自定义 CA/SNI 等 TLS 细节；为空时退回系统信任链。 */
    public func tlsClientConfig(tlsClientConfig: TlsClientConfig) {
        clientConfig.tlsClientConfig = Some(tlsClientConfig)
        return this
    }

    public func waitResponseTimeout(waitResponseTimeout: Duration) {
        clientConfig.waitResponseTimeout = waitResponseTimeout
        return this
    }

    public func waitConnectionTimeout(waitConnectionTimeout: Duration) {
        clientConfig.waitConnectionTimeout = waitConnectionTimeout
        return this
    }

    public func asyncWrite(asyncWrite: Bool) {
        clientConfig.asyncWrite = asyncWrite
        return this
    }

    public func writeQueueSize(writeQueueSize: Int64) {
        clientConfig.writeQueueSize = writeQueueSize
        return this
    }

    public func writeBufferSize(writeBufferSize: Int64) {
        clientConfig.writeBufferSize = writeBufferSize
        return this
    }

    public func stickyRead(stickyRead: Bool) {
        clientConfig.stickyRead = stickyRead
        return this
    }

    public func execOnReadThread(execOnReadThread: Bool) {
        clientConfig.execOnReadThread = execOnReadThread
        return this
    }

    public func sliceExceedBuffer(sliceExceedBuffer: Bool) {
        clientConfig.sliceExceedBuffer = sliceExceedBuffer
        return this
    }

    public func maxMessageSizeInBytes(maxMessageSizeInBytes: Int64) {
        clientConfig.maxMessageSizeInBytes = maxMessageSizeInBytes
        return this
    }

    public func receiveBufferSize(receiveBufferSize: Int64) {
        clientConfig.receiveBufferSize = receiveBufferSize
        return this
    }

    public func sendBufferSize(sendBufferSize: Int64) {
        clientConfig.sendBufferSize = sendBufferSize
        return this
    }

    public func noDelay(noDelay: Bool) {
        clientConfig.noDelay = noDelay
        return this
    }

    public func linger(linger: Duration) {
        clientConfig.linger = linger
        return this
    }

    public func readTimeout(readTimeout: Duration) {
        clientConfig.readTimeout = readTimeout
        return this
    }

    public func writeTimeout(writeTimeout: Duration) {
        clientConfig.writeTimeout = writeTimeout
        return this
    }

    public func idleTimeout(idleTimeout: Duration) {
        clientConfig.idleTimeout = idleTimeout
        return this
    }

    public func bufferAllocateSize(bufferAllocateSize: Int64) {
        clientConfig.bufferAllocateSize = bufferAllocateSize
        return this
    }

    public func usePooledBufferAllocator(usePooledBufferAllocator: Bool) {
        clientConfig.usePooledBufferAllocator = usePooledBufferAllocator
        return this
    }

    public func maxPooledBuffers(maxPooledBuffers: Int64) {
        clientConfig.maxPooledBuffers = maxPooledBuffers
        return this
    }

    public func threadPoolName(threadPoolName: String) {
        clientConfig.threadPoolName = threadPoolName
        return this
    }

    public func threadPoolQueueSize(threadPoolQueueSize: Int64) {
        clientConfig.threadPoolQueueSize = threadPoolQueueSize
        return this
    }

    public func maxThreads(maxThreads: Int64) {
        clientConfig.maxThreads = maxThreads
        return this
    }

    public func minThreads(minThreads: Int64) {
        clientConfig.minThreads = minThreads
        return this
    }

    public func threadIdleTimeout(threadIdleTimeout: Duration) {
        clientConfig.threadIdleTimeout = threadIdleTimeout
        return this
    }

    public func useNonExclusiveObjectPool(useNonExclusiveObjectPool: Bool) {
        clientConfig.useNonExclusiveObjectPool = useNonExclusiveObjectPool
        return this
    }

    public func objectPoolLifo(objectPoolLifo: Bool) {
        clientConfig.objectPoolLifo = objectPoolLifo
        return this
    }

    public func objectPoolEvictionIntervals(objectPoolEvictionIntervals: Duration) {
        clientConfig.objectPoolEvictionIntervals = objectPoolEvictionIntervals
        return this
    }

    public func testOnCreate(testOnCreate: Bool) {
        clientConfig.testOnCreate = testOnCreate
        return this
    }

    public func testOnBorrow(testOnBorrow: Bool) {
        clientConfig.testOnBorrow = testOnBorrow
        return this
    }

    public func testOnReturn(testOnReturn: Bool) {
        clientConfig.testOnReturn = testOnReturn
        return this
    }

    public func testWhileIdle(testWhileIdle: Bool) {
        clientConfig.testWhileIdle = testWhileIdle
        return this
    }
}
