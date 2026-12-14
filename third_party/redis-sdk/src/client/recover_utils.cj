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

public class RecoverUtils {
    /**
     * 判断是否为通信异常
     */
    public static func isTransportException(ex: Exception) {
        if (let Some(transportEx) <- (ex as TransportException)) {
            return true
        }

        if (let Some(transportEx) <- (ex as SocketException)) {
            return true
        }

        var cause = ex
        while (let Some(causeEmbbed) <- (cause as CauseEmbedded)) {
            if (let Some(innerCause) <- causeEmbbed.getCause()) {
                if (refEq(innerCause, cause)) {
                    break
                }

                if (let Some(transportEx) <- (innerCause as TransportException)) {
                    return true
                }

                if (let Some(transportEx) <- (ex as SocketException)) {
                    return true
                }

                cause = innerCause
            }
        }

        return false
    }

    /**
     * 计算重试过程中需要等待的睡眠时间
     */
    public static func getBackoffSleepMillis(attemptsLeft: Int64, deadline: DateTime): Int64 {
        if (attemptsLeft <= 0) {
            return 0
        }

        let millisLeft = deadline.toUnixTimeStamp().toMilliseconds() - DateTime
            .now()
            .toUnixTimeStamp()
            .toMilliseconds()
        if (millisLeft < 0) {
            throw RedisException("Retry deadline exceeded.")
        }

        if (attemptsLeft == 1) {
            return millisLeft
        }

        return millisLeft / (attemptsLeft * (attemptsLeft - 1))
    }
}
