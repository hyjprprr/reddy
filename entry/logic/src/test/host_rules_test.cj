package reddy_logic.test

import reddy_logic.host_core.*
import std.unittest.*
import std.unittest.testmacro.*

@Test
func testNormalizeTopology(): Unit {
    @Expect(normalizeTopology("standalone"), "standalone")
    @Expect(normalizeTopology("sentinel"), "sentinel")
    @Expect(normalizeTopology("cluster"), "cluster")
    @Expect(normalizeTopology(""), "standalone")
    @Expect(normalizeTopology("unknown"), "standalone")
    @Expect(normalizeTopology("CLUSTER"), "standalone")
}

@Test
func testWatchdogTiming(): Unit {
    @Expect(watchdogDelayMs(), 2000)
    @Expect(watchdogTickIsPeriodic(1), false)
    @Expect(watchdogTickIsPeriodic(2), false)
    @Expect(watchdogTickIsPeriodic(5), true)
    @Expect(watchdogTickIsPeriodic(10), true)
    @Expect(watchdogTickIsPeriodic(0), true)
}

@Test
func testPlanTlsWithoutCa(): Unit {
    let none = planTls("redis.example", "")
    @Expect(none.useCustomCa, false)
    @Expect(none.serverName, "redis.example")
    @Expect(planTls("redis.example", "   ").useCustomCa, false)
}

@Test
func testPlanTlsWithCa(): Unit {
    let ca = planTls("redis.example", "-----BEGIN CERTIFICATE-----")
    @Expect(ca.useCustomCa, true)
    @Expect(ca.serverName, "redis.example")
}

@Test
func testClassifyFailure(): Unit {
    @Expect(classifyFailure("WRONGTYPE Operation against a key"), "wrong_type")
    @Expect(classifyFailure("NOAUTH Authentication required"), "auth_failed")
    @Expect(classifyFailure("ERR invalid password"), "auth_failed")
    @Expect(classifyFailure("READONLY You can't write against a read only replica"), "read_only")
    @Expect(classifyFailure("ERR DB index is out of range"), "invalid_argument")
    @Expect(classifyFailure("ERR something else"), "server_error")
}
