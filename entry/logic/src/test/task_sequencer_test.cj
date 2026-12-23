package reddy_logic.test

import reddy_logic.uicore.*
import std.unittest.*
import std.unittest.testmacro.*

@Test
func testSingleRequestIsCurrent(): Unit {
    let seq = TaskSequencer()
    let only = seq.issue("keys:scan")
    @Expect(seq.isCurrent(only), true)
}

@Test
func testLateOldResultDropped(): Unit {
    let seq = TaskSequencer()
    let first = seq.issue("keys:scan")
    let second = seq.issue("keys:scan")
    // 新请求已发出，旧的晚到必须被丢弃，新结果保留。
    @Expect(seq.isCurrent(first), false)
    @Expect(seq.isCurrent(second), true)
}

@Test
func testScopesAreIndependent(): Unit {
    let seq = TaskSequencer()
    let scan = seq.issue("keys:scan")
    let info = seq.issue("conn:info")
    // 不同作用域互不影响。
    @Expect(seq.isCurrent(scan), true)
    @Expect(seq.isCurrent(info), true)
    let scan2 = seq.issue("keys:scan")
    @Expect(seq.isCurrent(scan), false)
    @Expect(seq.isCurrent(scan2), true)
    @Expect(seq.isCurrent(info), true)
}

@Test
func testUnknownTokenRejected(): Unit {
    let seq = TaskSequencer()
    let stray = TaskToken(99, "never:issued")
    @Expect(seq.isCurrent(stray), false)
}
