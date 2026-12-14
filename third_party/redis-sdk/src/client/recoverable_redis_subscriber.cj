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
 * 持久化订阅，当连接断开之后会尝试恢复订阅
 */
public open class RecoverableRedisSubscriber <: RedisSubscriber {
    private var recoverAttemptsPerMinute = 3

    private var maxSubscriberRecoverDuration = Duration.minute * 20

    private let inRecoverMode = AtomicBool(false)

    public init(commandExecutor: CommandExecutor, subscriberHandler: RedisSubscriberHandler) {
        super(commandExecutor, subscriberHandler)
    }

    public func setRecoverAttemptsPerMinute(recoverAttemptsPerMinute: Int64) {
        this.recoverAttemptsPerMinute = recoverAttemptsPerMinute
    }

    public func setMaxSubscriberRecoverDuration(maxSubscriberRecoverDuration: Duration) {
        return this.maxSubscriberRecoverDuration = maxSubscriberRecoverDuration
    }

    public open func supportRecover(): Bool {
        return true
    }

    /**
     * 恢复订阅
     */
    public open func recover(): Unit {
        if (inRecoverMode.compareAndSwap(false, true)) {
            let subscribedChannels = getSubscribedChannels()
            let psubscribedChannels = getPsubscribedChannels()
            if (subscribedChannels.size == 0 && psubscribedChannels.size == 0) {
                this.exitBlockSubscribe()
                // 不需要进行恢复操作，下次订阅时会启动订阅线程
                return
            }

            try {
                // 将最大重试时间分成2分钟，做恢复操作
                let totalSeconds = maxSubscriberRecoverDuration.toSeconds()
                var recoverTaskRepeatTimes = maxSubscriberRecoverDuration.toSeconds() / 120
                if (totalSeconds % 120 > 0) {
                    recoverTaskRepeatTimes++
                }

                let maxRecoverDeadline = DateTime.now().addSeconds(totalSeconds)
                while (recoverTaskRepeatTimes > 0) {
                    super.checkOpen()
                    recoverTaskRepeatTimes--

                    let now = DateTime.now()
                    if (now > maxRecoverDeadline) {
                        break
                    }

                    var deadline = DateTime.now().addSeconds(120)
                    if (deadline > maxRecoverDeadline) {
                        deadline = maxRecoverDeadline
                    }

                    if (doRecover(subscribedChannels, psubscribedChannels, deadline)) {
                        logger.info("Recover subscriber successfully")
                        return
                    }
                }

                throw RedisException(
                    "Could no recover subscriber in ${maxSubscriberRecoverDuration.toMinutes()} minutes")
            } catch (ex: Exception) {
                logger.error("Failure to recover subscriber", ex)
                this.exitBlockSubscribe()
            } finally {
                inRecoverMode.store(false)
            }
        }
    }

    /**
     * 尝试订阅的恢复
     */
    private func doRecover(
        subscribedChannels: ArrayList<String>,
        psubscribedChannels: ArrayList<String>,
        deadline: DateTime
    ): Bool {
        var attemptsLeft = recoverAttemptsPerMinute * 2
        while (attemptsLeft > 0) {
            attemptsLeft--

            try {
                if (subscribedChannels.size > 0) {
                    this.subscribe(subscribedChannels.toArray())
                }

                if (psubscribedChannels.size > 0) {
                    this.psubscribe(psubscribedChannels.toArray())
                }

                return true
            } catch (ex: Exception) {
                if (logger.isDebugEnabled()) {
                    logger.warn("Failure to recover subscriber, will retry later", ex)
                } else {
                    logger.warn("Failure to recover subscriber, will retry later, error msg: ${ex.message}")
                }

                try {
                    let sleepTime = RecoverUtils.getBackoffSleepMillis(attemptsLeft, deadline)
                    if (sleepTime > 0) {
                        sleep(sleepTime * Duration.millisecond)
                    }
                } catch (ex2: Exception) {
                    if (logger.isDebugEnabled()) {
                        logger.debug("Error occured during recover subscriber", ex)
                    }

                    // 不再继续尝试恢复
                    attemptsLeft = 0
                }
            }
        }

        return false
    }
}
