package reddy_engine.format

/**
 * 显示偏好中的时间格式（纯逻辑，不依赖系统 API）。
 *
 * 调用方负责提供当前毫秒数与时区偏移；这里只做换算，
 * 让三种格式可以在宿主单测里逐条断言。
 */

public const TIME_RELATIVE: String = "relative"
public const TIME_LOCAL: String = "local"
public const TIME_UTC: String = "utc"

/** 民用日期换算：输入为 1970-01-01 起的天数，输出年月日。 */
public func civilFromDays(days: Int64): (Int64, Int64, Int64) {
    let z = days + 719468
    let era = floorDiv((if (z >= 0) { z } else { z - 146096 }), 146097)
    let doe = z - era * 146097
    let yoe = (doe - doe / 1460 + doe / 36524 - doe / 146096) / 365
    var y = yoe + era * 400
    let doy = doe - (365 * yoe + yoe / 4 - yoe / 100)
    let mp = (5 * doy + 2) / 153
    let d = doy - (153 * mp + 2) / 5 + 1
    let m = mp + (if (mp < 10) { 3 } else { -9 })
    if (m <= 2) {
        y += 1
    }
    return (y, m, d)
}

func pad(value: Int64, width: Int64): String {
    return padNumber(value, width)
}

/** 绝对时间文本。`localOffsetMinutes` 传本地相对 UTC 的偏移分钟数（东八区为 -480）。 */
public func formatTimestamp(epochMs: Int64, mode: String, localOffsetMinutes: Int64): String {
    // Date.getTimezoneOffset() 的语义是「本地时间加多少分钟等于 UTC」，
    // 东八区返回 -480，因此本地时间要减去这个偏移。
    let offsetMinutes = if (mode == TIME_LOCAL) { localOffsetMinutes } else { 0 }
    let seconds = floorDiv(epochMs, 1000) - offsetMinutes * 60
    let days = floorDiv(seconds, 86400)
    let rem = seconds - days * 86400
    let (y, m, d) = civilFromDays(days)
    let hour = rem / 3600
    let minute = (rem % 3600) / 60
    let second = rem % 60
    return pad(y, 4) + "-" + pad(m, 2) + "-" + pad(d, 2) + " " +
        pad(hour, 2) + ":" + pad(minute, 2) + ":" + pad(second, 2) +
        (if (mode == TIME_UTC) { " UTC" } else { " 本地" })
}

/**
 * 消息时间码 `HH:mm:ss.SSS`（本地时区）。
 *
 * 调用方提供毫秒与偏移；这里只做换算，便于逐条断言，
 * 也让消息流与终端回显共用一套时间源。
 */
public func formatClockMs(epochMs: Int64, localOffsetMinutes: Int64): String {
    // 偏移语义同上：本地时间 = UTC + (-offset) 分钟
    let shifted = epochMs - localOffsetMinutes * 60000
    let seconds = floorDiv(shifted, 1000)
    let days = floorDiv(seconds, 86400)
    let rem = seconds - days * 86400
    let millis = floorMod(shifted, 1000)
    let hour = rem / 3600
    let minute = (rem % 3600) / 60
    let second = rem % 60
    return pad(hour, 2) + ":" + pad(minute, 2) + ":" + pad(second, 2) + "." + pad(millis, 3)
}

/** TTL 展示：相对时间保留秒数，绝对时间换算成到期时刻。 */
public func formatTtl(ttl: Int64, nowMs: Int64, mode: String, offsetMinutes: Int64): String {
    if (ttl == -1) {
        return "永久"
    }
    if (ttl <= 0) {
        return "已过期"
    }
    if (mode == TIME_RELATIVE) {
        return "TTL " + ttl.toString() + "s"
    }
    return "到期 " + formatTimestamp(nowMs + ttl * 1000, mode, offsetMinutes)
}
