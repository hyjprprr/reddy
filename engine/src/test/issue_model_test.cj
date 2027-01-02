package reddy_engine.test

import reddy_engine.*
import reddy_engine.i18n.{tr, tf}
import std.unittest.*
import std.unittest.testmacro.*

let ISSUE_SAMPLE: String = "[" +
    "{\"number\":12,\"title\":\"旧问题\",\"state\":\"open\"," +
    "\"updated_at\":\"2026-11-01T10:00:00Z\",\"labels\":[{\"name\":\"bug\"},{\"name\":\"UI\"}]," +
    "\"comments\":3,\"html_url\":\"https://github.com/hyjprprr/reddy/issues/12\"}," +
    "{\"number\":15,\"title\":\"最新问题\",\"state\":\"closed\"," +
    "\"updated_at\":\"2026-12-01T10:00:00Z\",\"labels\":[],\"comments\":0," +
    "\"html_url\":\"https://github.com/hyjprprr/reddy/issues/15\"}," +
    "{\"number\":13,\"title\":\"中间问题（PR 应过滤）\",\"state\":\"open\"," +
    "\"updated_at\":\"2026-11-15T10:00:00Z\",\"labels\":[],\"comments\":1," +
    "\"html_url\":\"https://github.com/hyjprprr/reddy/issues/13\"," +
    "\"pull_request\":{\"url\":\"xxx\"}}" +
    "]"

@Test
func testIssueApiUrlAndConstants(): Unit {
    let url = issuesApiUrl()
    @Expect(url.startsWith("https://api.github.com/repos/hyjprprr/reddy/issues"), true)
    @Expect(url.contains("state=all"), true)
    @Expect(url.contains("sort=updated"), true)
    @Expect(url.contains("direction=desc"), true)
    @Expect(url.contains("per_page=20"), true)
    @Expect(ISSUE_CACHE_TTL_MS, 1800000)
    @Expect(ISSUES_URL.endsWith("/hyjprprr/reddy/issues"), true)
}

@Test
func testIssueParseFiltersPrAndSorts(): Unit {
    let items = parseIssues(ISSUE_SAMPLE)
    @Expect(items.size, 2)
    @Expect(items[0].number, 15)
    @Expect(items[0].state, "closed")
    @Expect(items[1].number, 12)
    @Expect(items[1].labels.size, 2)
    @Expect(items[1].labels[0], "bug")
    @Expect(items[1].labels[1], "UI")
    @Expect(items[1].comments, 3)
    @Expect(items[0].url, "https://github.com/hyjprprr/reddy/issues/15")
}

@Test
func testIssueParseShuffledAndDefaults(): Unit {
    let shuffled = "[" +
        "{\"number\":1,\"title\":\"A\",\"state\":\"open\",\"updated_at\":\"2026-01-01T00:00:00Z\"}," +
        "{\"number\":2,\"title\":\"B\",\"state\":\"open\",\"updated_at\":\"2026-10-01T00:00:00Z\"}," +
        "{\"number\":3,\"title\":\"C\",\"state\":\"open\",\"updated_at\":\"2026-05-01T00:00:00Z\"}" +
        "]"
    let items = parseIssues(shuffled)
    @Expect(items[0].number, 2)
    @Expect(items[2].number, 1)
    @Expect(items[0].labels.size, 0)
    @Expect(items[0].comments, 0)
    @Expect(items[0].url.startsWith(ISSUES_URL), true)
    @Expect(items[0].url, ISSUES_URL + "/2")
}

@Test
func testIssueParseBadInputs(): Unit {
    @Expect(parseIssues("not json").size, 0)
    @Expect(parseIssues("{\"message\":\"API rate limit exceeded\"}").size, 0)
    @Expect(parseIssues("null").size, 0)
    @Expect(parseIssues("[]").size, 0)
    @Expect(parseIssues("[null, 3, \"x\", {\"number\":0,\"title\":\"skip\"}]").size, 0)
}

@Test
func testIssueCacheFreshness(): Unit {
    let now: Int64 = 1800000000000
    @Expect(cacheFresh(now - 1000, now), true)
    @Expect(cacheFresh(now - 29 * 60000, now), true)
    @Expect(cacheFresh(now - 31 * 60000, now), false)
    @Expect(cacheFresh(0, now), false)
    @Expect(cacheFresh(now + 1000, now), false)
    @Expect(cacheFresh(-1, now), false)
}

@Test
func testIssueSerializeRoundTrip(): Unit {
    let items = parseIssues(ISSUE_SAMPLE)
    let raw = serializeIssues(items)
    let restored = parseIssues(raw)
    @Expect(restored.size, 2)
    @Expect(restored[0].number, 15)
    @Expect(restored[0].title, items[0].title)
    @Expect(restored[0].labels.size, 0)
    @Expect(restored[1].number, 12)
    @Expect(restored[1].labels.size, 2)
    @Expect(restored[1].labels[1], "UI")
    @Expect(restored[1].comments, 3)
    @Expect(restored[1].url, items[1].url)

    let weird = IssueItem()
    weird.number = 7
    weird.title = "quote \" slash \\ line\n tab\t"
    weird.state = "open"
    weird.updatedAt = "2026-12-05T04:05:00Z"
    weird.labels.add("a\"b")
    weird.comments = 1
    weird.url = "https://github.com/hyjprprr/reddy/issues/7"
    let escaped = parseIssues(serializeIssues([weird]))
    @Expect(escaped.size, 1)
    @Expect(escaped[0].title, weird.title)
    @Expect(escaped[0].labels[0], "a\"b")
}

@Test
func testIssueTimeAndFailureReason(): Unit {
    let formatted = formatIssueTime("2026-12-05T04:05:00Z", 0)
    @Expect(formatted, "12-05 04:05")
    @Expect(formatIssueTime("2026-12-05T04:05:00Z", -480), "12-05 12:05")
    @Expect(formatIssueTime("nope", 0), "")
    @Expect(failureReason(403), tr("feedback.err.rateLimit"))
    @Expect(failureReason(429), tr("feedback.err.rateLimit"))
    @Expect(failureReason(0), tr("feedback.err.network"))
    @Expect(failureReason(500), tf("feedback.err.http", ["500"]))
}
