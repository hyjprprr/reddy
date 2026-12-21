package ohos_app_cangjie_entry

import std.collection.ArrayList
import ohos.net.http.*
import reddy_engine.*

/*
 * 反馈页数据源：GitHub Issues 列表。
 * 网络不可用时返回空列表 + 可读原因，不抛异常，调用方保留已输入内容。
 */

class FeedbackState {
    var done: Bool = false
    var code: Int64 = 0
    var body: String = ""
    var error: String = ""
}

class FeedbackFetch {
    var lines: ArrayList<String> = ArrayList<String>()
    var error: String = ""
}

func fetchIssues(): FeedbackFetch {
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
        result.error = "请求超时，请检查网络后重试"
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
        result.error = "暂无 issue，或响应无法解析"
        return result
    }
    for (item in items) {
        result.lines.add("#" + item.number.toString() + " " + item.title + " · " + item.state + " · " + item.updatedAt)
    }
    return result
}
