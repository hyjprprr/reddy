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

package redis_sdk.client.commands

public class SetParams <: CompositeArg {
    private var existance: ?CommandKeyword = None
    private var expiration: ?CommandKeyword = None
    private var expirationValue: ?Int64 = None

    public func nx(): SetParams {
        this.existance = CommandKeyword.NX
        return this;
    }

    public func xx(): SetParams {
        this.existance = CommandKeyword.XX
        return this;
    }

    public func ex(timeout: Int64): SetParams {
        this.expiration = CommandKeyword.EX
        this.expirationValue = timeout
        return this;
    }

    public func ex(timeout: Duration): SetParams {
        this.expiration = CommandKeyword.EX
        this.expirationValue = timeout.toSeconds()
        return this;
    }

    public func exAt(timestamp: Int64): SetParams {
        this.expiration = CommandKeyword.EXAT
        this.expirationValue = timestamp
        return this;
    }

    public func exAt(timestamp: DateTime): SetParams {
        this.expiration = CommandKeyword.EXAT
        this.expirationValue = timestamp.toUnixTimeStamp().toSeconds()
        return this;
    }

    public func px(timeout: Int64): SetParams {
        this.expiration = CommandKeyword.PX
        this.expirationValue = timeout
        return this;
    }

    public func px(timeout: Duration): SetParams {
        this.expiration = CommandKeyword.PX
        this.expirationValue = timeout.toMilliseconds()
        return this;
    }

    public func pxAt(timestamp: Int64): SetParams {
        this.expiration = CommandKeyword.PXAT
        this.expirationValue = timestamp
        return this
    }

    public func pxAt(timestamp: DateTime): SetParams {
        this.expiration = CommandKeyword.PXAT
        this.expirationValue = timestamp.toUnixTimeStamp().toMilliseconds()
        return this
    }

    public func keepttl(): SetParams {
        this.expiration = CommandKeyword.KEEPTTL
        this.expirationValue = None
        return this
    }

    public func buildArgs(commandArgs: CommandArgs): Unit {
        if (let Some(existance) <- existance) {
            commandArgs.add(existance)
        }

        if (let Some(expiration) <- expiration) {
            commandArgs.add(expiration)
        }

        if (let Some(expirationValue) <- expirationValue) {
            commandArgs.add(expirationValue)
        }
    }
}

public class GetExParams <: CompositeArg {
    private var expiration: ?CommandKeyword = None
    private var expirationValue: ?Int64 = None

    public func ex(secondsToExpire: Int64): GetExParams {
        this.expiration = CommandKeyword.EX
        this.expirationValue = secondsToExpire
        return this;
    }

    public func ex(timeout: Duration): GetExParams {
        this.expiration = CommandKeyword.EX
        this.expirationValue = timeout.toSeconds()
        return this;
    }

    public func px(millisecondsToExpire: Int64): GetExParams {
        this.expiration = CommandKeyword.PX
        this.expirationValue = millisecondsToExpire
        return this;
    }

    public func px(timeout: Duration): GetExParams {
        this.expiration = CommandKeyword.PX
        this.expirationValue = timeout.toMilliseconds()
        return this;
    }

    public func exAt(seconds: Int64): GetExParams {
        this.expiration = CommandKeyword.EXAT
        this.expirationValue = seconds
        return this;
    }

    public func exAt(timestamp: DateTime): GetExParams {
        this.expiration = CommandKeyword.EXAT
        this.expirationValue = timestamp.toUnixTimeStamp().toSeconds()
        return this;
    }

    public func pxAt(milliseconds: Int64): GetExParams {
        this.expiration = CommandKeyword.PXAT
        this.expirationValue = milliseconds
        return this;
    }

    public func pxAt(timestamp: DateTime): GetExParams {
        this.expiration = CommandKeyword.PXAT
        this.expirationValue = timestamp.toUnixTimeStamp().toMilliseconds()
        return this
    }

    public func persist(): GetExParams {
        this.expiration = CommandKeyword.PERSIST
        this.expirationValue = None
        return this;
    }

    public func buildArgs(commandArgs: CommandArgs): Unit {
        if (let Some(expiration) <- expiration) {
            commandArgs.add(expiration)
        }

        if (let Some(expirationValue) <- expirationValue) {
            commandArgs.add(expirationValue)
        }
    }
}

public class RestoreParams <: CompositeArg {
    private var replaceVal: Bool = false

    private var absTtlVal: Bool = false

    private var idleTimeVal: ?Int64 = None<Int64>

    private var frequencyVal: ?Int64 = None<Int64>

    public func replace(): RestoreParams {
        this.replaceVal = true
        return this
    }

    public func absTtl(): RestoreParams {
        this.absTtlVal = true
        return this;
    }

    public func idleTime(idleTime: Int64): RestoreParams {
        this.idleTimeVal = idleTime
        return this;
    }

    public func frequency(frequency: Int64): RestoreParams {
        this.frequencyVal = frequency
        return this;
    }

    public func buildArgs(commandArgs: CommandArgs): Unit {
        if (replaceVal) {
            commandArgs.add(CommandKeyword.REPLACE);
        }

        if (absTtlVal) {
            commandArgs.add(CommandKeyword.ABSTTL);
        }

        // IDLETIME和FREQ参数只能传一个
        if (let Some(idleTime) <- idleTimeVal) {
            commandArgs.add(CommandKeyword.IDLETIME).add(idleTime);
        } else if (let Some(frequency) <- frequencyVal) {
            commandArgs.add(CommandKeyword.FREQ).add(frequency);
        }
    }
}

public class SortingParams <: CompositeArg {
    private let params = ArrayList<CommandArg>()

    public func by(pattern: String): SortingParams {
        return by(pattern.toArray());
    }

    public func by(pattern: Array<Byte>): SortingParams {
        params.add(BytesArg(CommandKeyword.BY))
        params.add(BytesArg(pattern))
        return this;
    }

    public func nosort(): SortingParams {
        params.add(BytesArg(CommandKeyword.BY))
        params.add(BytesArg(CommandKeyword.NOSORT))
        return this;
    }

    public func desc(): SortingParams {
        params.add(BytesArg(CommandKeyword.DESC))
        return this
    }

    public func asc(): SortingParams {
        params.add(BytesArg(CommandKeyword.ASC))
        return this
    }

    public func limit(start: Int64, count: Int64): SortingParams {
        params.add(BytesArg(CommandKeyword.LIMIT))
        params.add(IntegerArg(start))
        params.add(IntegerArg(count))
        return this;
    }

    public func alpha(): SortingParams {
        params.add(BytesArg(CommandKeyword.ALPHA))
        return this;
    }

    public func get(patterns: Array<String>): SortingParams {
        for (pattern in patterns) {
            params.add(BytesArg(CommandKeyword.GET))
            params.add(StringArg(pattern))
        }
        return this;
    }

    public func get(patterns: Array<Array<Byte>>): SortingParams {
        for (pattern in patterns) {
            params.add(BytesArg(CommandKeyword.GET));
            params.add(BytesArg(pattern))
        }
        return this;
    }

    public func buildArgs(commandArgs: CommandArgs): Unit {
        commandArgs.addAll(params)
    }
}

public class MigrateParams <: CompositeArg {
    private var copyVal: Bool = false
    private var replaceVal: Bool = false
    private var usernameVal: ?String = None<String>
    private var passwordVal: ?String = None<String>

    public func copy(): MigrateParams {
        this.copyVal = true
        return this;
    }

    public func replace(): MigrateParams {
        this.replaceVal = true
        return this;
    }

    public func auth(password: String): MigrateParams {
        this.passwordVal = password
        return this;
    }

    public func auth2(username: String, password: String): MigrateParams {
        this.usernameVal = username
        this.passwordVal = password
        return this
    }

    public func buildArgs(commandArgs: CommandArgs): Unit {
        if (copyVal) {
            commandArgs.add(CommandKeyword.COPY);
        }

        if (replaceVal) {
            commandArgs.add(CommandKeyword.REPLACE);
        }

        if (let Some(username) <- usernameVal) {
            if (let Some(password) <- passwordVal) {
                commandArgs.add(CommandKeyword.AUTH2).add(StringArg(username)).add(StringArg(password))
            }
        } else if (let Some(password) <- passwordVal) {
            commandArgs.add(CommandKeyword.AUTH).add(StringArg(password))
        }
    }
}

public class ScanParams <: CompositeArg {
    private var patternVal: ?CommandArg = None
    private var countVal: ?CommandArg = None
    private var typeVal: ?CommandArg = None

    public func Match(pattern: Array<Byte>): ScanParams {
        this.patternVal = BytesArg(pattern)
        return this
    }

    public func Match(pattern: String): ScanParams {
        this.patternVal = StringArg(pattern)
        return this
    }

    public func count(count: Int64): ScanParams {
        this.countVal = IntegerArg(count)
        return this
    }

    public func Type(typeVal: String): ScanParams {
        this.typeVal = StringArg(typeVal)
        return this
    }

    public func buildArgs(commandArgs: CommandArgs): Unit {
        if (let Some(pattern) <- patternVal) {
            commandArgs.add(CommandKeyword.MATCH)
            commandArgs.add(pattern)
        }

        if (let Some(count) <- countVal) {
            commandArgs.add(CommandKeyword.COUNT)
            commandArgs.add(count)
        }

        if (let Some(typeVal) <- typeVal) {
            commandArgs.add(CommandKeyword.TYPE)
            commandArgs.add(typeVal)
        }
    }
}

public class ExpiryOption <: CompositeArg {
    private var existArg: ?CommandKeyword = None<CommandKeyword>

    private var compareArg: ?CommandKeyword = None<CommandKeyword>

    public func nx(): ExpiryOption {
        this.existArg = CommandKeyword.NX
        return this
    }

    public func xx(): ExpiryOption {
        this.existArg = CommandKeyword.XX
        return this
    }

    public func gt(): ExpiryOption {
        this.compareArg = CommandKeyword.GT
        return this
    }

    public func lt(): ExpiryOption {
        this.compareArg = CommandKeyword.LT
        return this
    }

    public func buildArgs(commandArgs: CommandArgs): Unit {
        // NX和LG、GT互斥，NX和XX互斥
        if (let Some(expireArg) <- existArg) {
            commandArgs.add(expireArg)

            if (expireArg == CommandKeyword.XX) {
                if (let Some(timeCompareArg) <- compareArg) {
                    commandArgs.add(timeCompareArg)
                }
            }
        } else {
            if (let Some(timeCompareArg) <- compareArg) {
                commandArgs.add(timeCompareArg)
            }
        }
    }
}
