package reddy_engine

import std.collection.ArrayList
import reddy_engine.i18n.{tr, tf}
import std.convert.Parsable
import reddy_engine.format.parseJson
import reddy_engine.format.JsonNode
import reddy_engine.format.J_ARRAY
import reddy_engine.format.J_OBJECT
import reddy_engine.format.civilFromDays
import reddy_engine.format.padNumber
import reddy_engine.format.floorDiv
import reddy_engine.format.runeText

/**
 * GitHub Issue 列表的纯数据层：URL 构造、响应解析、排序、缓存新鲜判定。
 * HTTP 与沙箱缓存留在宿主，网络不可用时返回可读失败原因。
 */

public let ISSUE_OWNER: String = "hyjprprr"
public let ISSUE_REPO: String = "reddy"
public let ISSUES_URL: String = "https://github.com/" + ISSUE_OWNER + "/" + ISSUE_REPO + "/issues"
public let ISSUE_CACHE_TTL_MS: Int64 = 30 * 60 * 1000
public let ISSUE_STORE_NAME: String = "issue_feed.v1"
public let ISSUE_CACHE_KEY: String = "list"
public let ISSUE_CACHED_AT_KEY: String = "cachedAt"

public class IssueItem {
    public var number: Int64 = 0
    public var title: String = ""
    public var state: String = "open"
    public var updatedAt: String = ""
    public var labels = ArrayList<String>()
    public var comments: Int64 = 0
    public var url: String = ""

    public init() {}
}

/** 构造 REST 请求 URL：全部状态、按更新时间倒序、取 20 条。 */
public func issuesApiUrl(): String {
    return "https://api.github.com/repos/" + ISSUE_OWNER + "/" + ISSUE_REPO +
        "/issues?state=all&sort=updated&direction=desc&per_page=20"
}

/** 缓存是否仍在有效期内。now 用毫秒时间戳。 */
public func cacheFresh(cachedAt: Int64, now: Int64): Bool {
    if (cachedAt <= 0 || now < cachedAt) {
        return false
    }
    return now - cachedAt < ISSUE_CACHE_TTL_MS
}

func issueDigits(text: String, start: Int64, count: Int64): ?Int64 {
    let runes = text.toRuneArray()
    if (start + count > runes.size) {
        return None
    }
    var value: Int64 = 0
    var i = start
    while (i < start + count) {
        let r = runes[i]
        if (r < r'0' || r > r'9') {
            return None
        }
        value = value * 10 + (Int64(UInt32(r)) - 48)
        i += 1
    }
    return Some(value)
}

func issueDaysFromCivil(year: Int64, month: Int64, day: Int64): Int64 {
    let y = if (month <= 2) { year - 1 } else { year }
    let era = floorDiv(if (y >= 0) { y } else { y - 399 }, 400)
    let yoe = y - era * 400
    let mp = if (month > 2) { month - 3 } else { month + 9 }
    let doy = (153 * mp + 2) / 5 + day - 1
    let doe = yoe * 365 + yoe / 4 - yoe / 100 + doy
    return era * 146097 + doe - 719468
}

/** 解析 ISO8601 到毫秒时间戳；非法返回 0。支持 Z 与 ±HH:mm 偏移。 */
public func parseIsoMs(iso: String): Int64 {
    let text = iso.trimAscii()
    if (text.size < 19) {
        return 0
    }
    let year = match (issueDigits(text, 0, 4)) {
        case Some(value) => value
        case None => return 0
    }
    let month = match (issueDigits(text, 5, 2)) {
        case Some(value) => value
        case None => return 0
    }
    let day = match (issueDigits(text, 8, 2)) {
        case Some(value) => value
        case None => return 0
    }
    let hour = match (issueDigits(text, 11, 2)) {
        case Some(value) => value
        case None => return 0
    }
    let minute = match (issueDigits(text, 14, 2)) {
        case Some(value) => value
        case None => return 0
    }
    let second = match (issueDigits(text, 17, 2)) {
        case Some(value) => value
        case None => 0
    }
    if (month < 1 || month > 12 || day < 1 || day > 31 || hour > 23 || minute > 59 || second > 60) {
        return 0
    }
    let days = issueDaysFromCivil(year, month, day)
    return days * 86400000 + hour * 3600000 + minute * 60000 + second * 1000
}

func issueIntOf(node: JsonNode, key: String): Int64 {
    match (fieldOf(node, key)) {
        case Some(value) =>
            try {
                return Int64.parse(value.text)
            } catch (err: Exception) {
                return 0
            }
        case None => return 0
    }
}

func issueLabels(node: JsonNode): ArrayList<String> {
    let labels = ArrayList<String>()
    match (fieldOf(node, "labels")) {
        case Some(value) =>
            if (value.kind != J_ARRAY) {
                return labels
            }
            for (label in value.children) {
                if (label.kind != J_OBJECT) {
                    continue
                }
                let name = textOfNode(fieldOf(label, "name"))
                if (name.size > 0) {
                    labels.add(name)
                }
            }
        case None => ()
    }
    return labels
}

func issueComesBefore(a: IssueItem, b: IssueItem): Bool {
    return parseIsoMs(a.updatedAt) > parseIsoMs(b.updatedAt)
}

/**
 * 解析 GitHub REST 的 issues 响应。非数组或非 JSON 返回空数组，
 * 单条字段缺失用安全默认，绝不抛异常（界面降级判断依赖 ok 标志）。
 */
public func parseIssues(json: String): Array<IssueItem> {
    let parsed = parseJson(json)
    if (!parsed.ok || parsed.top != J_ARRAY) {
        return Array<IssueItem>()
    }
    let items = ArrayList<IssueItem>()
    for (entry in parsed.node.children) {
        if (entry.kind != J_OBJECT) {
            continue
        }
        if (fieldOf(entry, "pull_request").isSome()) {
            continue
        }
        let number = issueIntOf(entry, "number")
        if (number <= 0) {
            continue
        }
        let item = IssueItem()
        item.number = number
        let title = textOfNode(fieldOf(entry, "title"))
        item.title = if (title.size > 0) { title } else { tr("feedback.untitled") }
        item.state = if (textOfNode(fieldOf(entry, "state")) == "closed") { "closed" } else { "open" }
        item.updatedAt = textOfNode(fieldOf(entry, "updated_at"))
        item.labels = issueLabels(entry)
        item.comments = issueIntOf(entry, "comments")
        let url = textOfNode(fieldOf(entry, "html_url"))
        item.url = if (url.size > 0) { url } else { ISSUES_URL + "/" + number.toString() }
        items.add(item)
    }
    let list = items.toArray()
    var i: Int64 = 1
    while (i < list.size) {
        let current = list[i]
        var j = i - 1
        while (j >= 0 && issueComesBefore(current, list[j])) {
            list[j + 1] = list[j]
            j -= 1
        }
        list[j + 1] = current
        i += 1
    }
    return list
}

/** ISO8601 → `MM-DD HH:mm`（本地时间，偏移语义同 Date.getTimezoneOffset）。 */
public func formatIssueTime(iso: String, localOffsetMinutes: Int64): String {
    let ms = parseIsoMs(iso)
    if (ms <= 0) {
        return ""
    }
    let seconds = floorDiv(ms, 1000) - localOffsetMinutes * 60
    let days = floorDiv(seconds, 86400)
    let rem = seconds - days * 86400
    let (_, month, day) = civilFromDays(days)
    let hour = rem / 3600
    let minute = (rem % 3600) / 60
    return padNumber(month, 2) + "-" + padNumber(day, 2) + " " +
        padNumber(hour, 2) + ":" + padNumber(minute, 2)
}

func issueEscapeJson(text: String): String {
    let sb = StringBuilder()
    for (r in text.toRuneArray()) {
        let code = Int64(UInt32(r))
        if (r == r'"') {
            sb.append("\\\"")
        } else if (r == r'\\') {
            sb.append("\\\\")
        } else if (r == r'\n') {
            sb.append("\\n")
        } else if (r == r'\r') {
            sb.append("\\r")
        } else if (r == r'\t') {
            sb.append("\\t")
        } else if (code < 0x20) {
            sb.append("\\u" + padNumber(code, 4))
        } else {
            sb.append(runeText(r))
        }
    }
    return sb.toString()
}

/** 把 Issue 列表序列化成 GitHub REST 同形 JSON，缓存读回时复用 parseIssues。 */
public func serializeIssues(items: Array<IssueItem>): String {
    let sb = StringBuilder()
    sb.append("[")
    var index: Int64 = 0
    while (index < items.size) {
        if (index > 0) {
            sb.append(",")
        }
        let item = items[index]
        sb.append("{\"number\":" + item.number.toString())
        sb.append(",\"title\":\"" + issueEscapeJson(item.title) + "\"")
        sb.append(",\"state\":\"" + issueEscapeJson(item.state) + "\"")
        sb.append(",\"updated_at\":\"" + issueEscapeJson(item.updatedAt) + "\"")
        sb.append(",\"labels\":[")
        var li: Int64 = 0
        while (li < item.labels.size) {
            if (li > 0) {
                sb.append(",")
            }
            sb.append("{\"name\":\"" + issueEscapeJson(item.labels[li]) + "\"}")
            li += 1
        }
        sb.append("]")
        sb.append(",\"comments\":" + item.comments.toString())
        sb.append(",\"html_url\":\"" + issueEscapeJson(item.url) + "\"}")
        index += 1
    }
    sb.append("]")
    return sb.toString()
}

/** HTTP 状态码 → 人类可读的失败原因。 */
public func failureReason(status: Int64): String {
    if (status == 403 || status == 429) {
        return tr("feedback.err.rateLimit")
    }
    if (status <= 0) {
        return tr("feedback.err.network")
    }
    return tf("feedback.err.http", [status.toString()])
}
