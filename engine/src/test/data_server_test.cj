package reddy_engine.test

import reddy_engine.*
import std.unittest.*
import std.unittest.testmacro.*

func sampleInfo(): String {
    return "# Server\nredis_version:7.0.11\nredis_mode:standalone\ntcp_port:6379\nos:Linux\nuptime_in_seconds:86400\n\n" +
        "# Clients\nconnected_clients:3\n\n" +
        "# Memory\nused_memory:1048576\nmaxmemory:2097152\nmem_fragmentation_ratio:1.25\n\n" +
        "# Stats\nkeyspace_hits:75\nkeyspace_misses:25\ninstantaneous_ops_per_sec:12\n\n" +
        "# Replication\nrole:master\nconnected_slaves:2\n\n" +
        "# Persistence\nrdb_last_save_time:1700000000\nrdb_changes_since_last_save:7\naof_enabled:1\n\n" +
        "# Keyspace\ndb0:keys=10,expires=2,avg_ttl=3600\ndb1:keys=0,expires=0,avg_ttl=0\ndb2:keys=5,expires=1,avg_ttl=120\ndb0_distrib_strings_sizes:2=1,4=2\n"
}

func nearFloat(actual: Float64, expected: Float64): Bool {
    let diff = if (actual > expected) { actual - expected } else { expected - actual }
    return diff < 0.00001
}

@Test
func testParseInfoCoreFields(): Unit {
    let snapshot = parseInfo(sampleInfo())
    @Expect(snapshot.version, "7.0.11")
    @Expect(snapshot.mode, "standalone")
    @Expect(snapshot.role, "master")
    @Expect(snapshot.port, "6379")
    @Expect(snapshot.os, "Linux")
    @Expect(snapshot.uptimeSeconds, 86400)
    @Expect(snapshot.usedMemory, 1048576)
    @Expect(snapshot.maxMemory, 2097152)
    @Expect(nearFloat(snapshot.memFragmentation, 1.25), true)
    @Expect(snapshot.hits, 75)
    @Expect(snapshot.misses, 25)
    @Expect(nearFloat(snapshot.hitRate, 0.75), true)
    @Expect(snapshot.connectedClients, 3)
    @Expect(snapshot.replicas, 2)
    @Expect(snapshot.rdbLastSave, 1700000000)
    @Expect(snapshot.rdbChanges, 7)
    @Expect(snapshot.aofEnabled, true)
    @Expect(snapshot.groups.size, 7)
    @Expect(snapshot.value("Stats", "instantaneous_ops_per_sec"), "12")
}

@Test
func testParseInfoKeyspaces(): Unit {
    let snapshot = parseInfo(sampleInfo())
    @Expect(snapshot.keyspaces.size, 3)
    @Expect(snapshot.keyspaces[0].keys, 10)
    @Expect(snapshot.keyspaces[0].expires, 2)
    @Expect(snapshot.keyspaces[0].avgTtl, 3600)
    let all = snapshot.keyspaces.toArray()
    @Expect(visibleKeyspaces(all).size, 2)
    @Expect(emptyKeyspaceCount(all), 1)
    @Expect(allKeyspaces(all).size, 3)
    @Expect(dbNumber("db2"), 2)
    @Expect(dbNumber("db0"), 0)
    @Expect(dbNumber("x9"), -1)
    let shuffled = [allKeyspaces(all)[2], all[0], all[1]]
    let sorted = allKeyspaces(shuffled)
    @Expect(sorted[0].db, "db0")
    @Expect(sorted[2].db, "db2")
    @Expect(snapshot.distributions.size, 1)
    @Expect(snapshot.distributions[0].db, "db0")
    @Expect(snapshot.distributions[0].groups.size, 1)
    @Expect(snapshot.distributions[0].groups[0].key, "strings_sizes")
    @Expect(snapshot.distributions[0].groups[0].value, "2=1,4=2")
}

@Test
func testParseInfoDegradesWhenEmpty(): Unit {
    let empty = parseInfo("")
    @Expect(empty.groups.size, 1)
    @Expect(empty.usedMemory, -1)
    @Expect(empty.hitRate, -1.0)
    @Expect(infoBlockReason("ERR unknown command 'INFO'").contains("rename-command"), true)
    @Expect(infoBlockReason("NOAUTH Authentication required").contains("无权"), true)
    @Expect(infoBlockReason("ERR busy"), "")
}

@Test
func testParseClusterNodes(): Unit {
    let text = "aaa 127.0.0.1:7000@17000 master,myself - 0 1700000000000 1 connected 0-5460\n" +
        "bbb 127.0.0.1:7001@17001 master - 0 1700000000000 2 connected 5461-10922\n" +
        "ccc 127.0.0.1:7003@17003 slave aaa 0 1700000000000 4 connected"
    let nodes = parseClusterNodes(text)
    @Expect(nodes.size, 3)
    @Expect(nodes[0].address, "127.0.0.1:7000")
    @Expect(nodes[0].role, "master")
    @Expect(nodes[2].master, "aaa")
    @Expect(nodes[0].slots, "0-5460")
    @Expect(nodes[2].slots, "—")
}

@Test
func testServerTrendKeepsFixedLength(): Unit {
    let trend = ServerTrend(3)
    trend.push(TrendSample(100, 5, 1))
    trend.push(TrendSample(200, 10, 2))
    trend.push(TrendSample(400, 20, 3))
    trend.push(TrendSample(800, 40, 4))
    @Expect(trend.size(), 3)
    @Expect(trend.all()[0].memory, 200)
    @Expect(nearFloat(trend.ratioAt(2, "memory"), 1.0), true)
    @Expect(nearFloat(trend.ratioAt(0, "ops"), 0.25), true)
    trend.clear()
    @Expect(trend.size(), 0)
    @Expect(nearFloat(trend.ratioAt(0, "memory"), 0.0), true)
}
