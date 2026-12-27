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

public open class RecoverableRedisSubscriberBuilder <: RedisSubscriberBuilder {
    public static func builder(): RecoverableRedisSubscriberBuilder {
        return RecoverableRedisSubscriberBuilder()
    }

    public static func builder(clientConfig: RedisClientConfig): RecoverableRedisSubscriberBuilder {
        return RecoverableRedisSubscriberBuilder(clientConfig)
    }

    public static func buildRecoverableRedisSubscriber(host: String, port: UInt16): RecoverableRedisSubscriber {
        let clientBuilder = builder()
        return clientBuilder.host(host).port(port).build()
    }

    public static func buildRecoverableRedisSubscriber(host: String, port: UInt16, password: String): RecoverableRedisSubscriber {
        let clientBuilder = builder()
        return clientBuilder.host(host).port(port).password(password).build()
    }

    public static func buildRecoverableRedisSubscriber(host: String, port: UInt16, user: String, password: String): RecoverableRedisSubscriber {
        let clientBuilder = builder()
        return clientBuilder.host(host).port(port).user(user).password(password).build()
    }

    /**
     * Protected Constructor
     */
    init() {
        super()
    }

    /**
     * Protected Constructor
     */
    init(clientConfig: RedisClientConfig) {
        super(clientConfig)
    }

    public func maxSubscriberRecoverDuration(maxSubscriberRecoverDuration: Duration) {
        redisClientConfig.maxSubscriberRecoverDuration = maxSubscriberRecoverDuration
        return this
    }

    public func recoverAttemptsPerMinute(recoverAttemptsPerMinute: Int64) {
        redisClientConfig.recoverAttemptsPerMinute = recoverAttemptsPerMinute
        return this
    }

    public open func build(): RecoverableRedisSubscriber {
        let tcpEndpoint = RedisClientBuilder.buildClientEndPoint(this.redisClientConfig)
        let subscribeHandler = RedisSubscriberHandler.getInstance()
        configEndpoint(tcpEndpoint, subscribeHandler)

        let commandExecutor = DefaultCommandExecutor(tcpEndpoint)
        let recoverableRedisSubscriber = RecoverableRedisSubscriber(commandExecutor, subscribeHandler)
        recoverableRedisSubscriber.setCheckSubscribeMessageInterval(redisClientConfig.checkSubscribeMessageInterval)
        let recoverAttemptsPerMinute = redisClientConfig.recoverAttemptsPerMinute
        if (recoverAttemptsPerMinute > 0) {
            recoverableRedisSubscriber.setRecoverAttemptsPerMinute(redisClientConfig.recoverAttemptsPerMinute)
        }
        recoverableRedisSubscriber.setMaxSubscriberRecoverDuration(redisClientConfig.maxSubscriberRecoverDuration)

        let handshakeInfo = RedisClientBuilder.getHandShakeInfo(this.redisClientConfig)
        let clientInitializer: RedisClientInitializer = RedisClientInitializer(
            commandExecutor.getRespVersionAware(),
            handshakeInfo,
            redisClientConfig.waitResponseTimeout
        )
        tcpEndpoint.setConnectionInitializer(clientInitializer)

        tcpEndpoint.start()
        return recoverableRedisSubscriber
    }
}
