package ohos_app_cangjie_entry

import std.collection.ArrayList
import reddy_engine.i18n.tr
import std.time.DateTime
import ohos.data.preferences.*
import ohos.net.http.*
import reddy_engine.*

/*
 * 反馈页数据源：GitHub Issues 列表。
 * 缓存走 preferences（issue_feed.v1 / list + cachedAt），30 分钟 TTL；命中不发请求。
 * 网络不可用时返回空列表 + 可读原因，不抛异常，调用方保留已输入内容。
 */

class FeedbackState {
    var done: Bool = false
    var code: Int64 = 0
    var body: String = ""
    var error: String = ""
}

class FeedbackFetch {
    var items: ArrayList<IssueItem> = ArrayList<IssueItem>()
    var error: String = ""
    /** network / cache / none。 */
    var source: String = "none"
}

func feedbackNowMs(): Int64 {
    return DateTime.now().toUnixTimeStamp().toNanoseconds() / 1000000
}

/** 读取仍在有效期内的缓存；无/过期/损坏返回空结果（source=none）。 */
func readIssueCache(): FeedbackFetch {
    let result = FeedbackFetch()
    match (appContext) {
        case None => return result
        case Some(ctx) =>
            try {
                let prefs = Preferences.getPreferences(ctx, ISSUE_STORE_NAME)
                let raw = match (prefs.get(ISSUE_CACHE_KEY, StringData(""))) {
                    case StringData(text) => text
                    case _ => ""
                }
                let cachedAt = match (prefs.get(ISSUE_CACHED_AT_KEY, Integer(0))) {
                    case Integer(value) => value
                    case _ => 0
                }
                if (raw.size == 0 || !cacheFresh(cachedAt, feedbackNowMs())) {
                    return result
                }
                let parsed = parseIssues(raw)
                if (parsed.size == 0) {
                    return result
                }
                for (item in parsed) {
                    result.items.add(item)
                }
                result.source = "cache"
            } catch (err: Exception) {
                ()
            }
    }
    return result
}

/** 写入缓存（GitHub 原始字段形状，读回复用 parseIssues）；失败不影响本次结果。 */
func writeIssueCache(items: ArrayList<IssueItem>): Unit {
    match (appContext) {
        case Some(ctx) =>
            try {
                let prefs = Preferences.getPreferences(ctx, ISSUE_STORE_NAME)
                prefs.put(ISSUE_CACHE_KEY, StringData(serializeIssues(items.toArray())))
                prefs.put(ISSUE_CACHED_AT_KEY, Integer(feedbackNowMs()))
                prefs.flush()
            } catch (err: Exception) {
                ()
            }
        case None => ()
    }
}

func fetchIssues(force: Bool): FeedbackFetch {
    if (!force) {
        let cached = readIssueCache()
        if (cached.items.size > 0) {
            return cached
        }
    }
    let result = FeedbackFetch()
    let state = FeedbackState()
    let http = createHttp()
    let options = HttpRequestOptions()
    options.method = RequestMethod.Get
    options.connectTimeout = 8000
    options.readTimeout = 8000
    try {
        http.request(issuesApiUrl(), options, { error, response =>
            match (error) {
                case Some(err) => state.error = err.message
                case None => ()
            }
            match (response) {
                case Some(resp) =>
                    state.code = Int64(resp.responseCode)
                    match (resp.result) {
                        case StringData(text) => state.body = text
                        case ArrayData(bytes) => state.body = String.fromUtf8(bytes)
                        case _ => state.body = ""
                    }
                case None => ()
            }
            state.done = true
        })
    } catch (err: Exception) {
        result.error = err.message
        return result
    }
    var waited: Int64 = 0
    while (!state.done && waited < 10000) {
        sleep(Duration.millisecond * 100)
        waited += 100
    }
    if (!state.done) {
        result.error = tr("feedback.err.timeout")
        return result
    }
    if (state.error.size > 0) {
        result.error = state.error
        return result
    }
    if (state.code != 200) {
        result.error = failureReason(state.code)
        return result
    }
    let items = parseIssues(state.body)
    if (items.size == 0) {
        result.error = tr("feedback.err.noIssue")
        return result
    }
    for (item in items) {
        result.items.add(item)
    }
    writeIssueCache(result.items)
    result.source = "network"
    return result
}
