package reddy_engine.test

import reddy_engine.*
import reddy_engine.core.*
import std.unittest.*
import std.unittest.testmacro.*

@Test
func testKeyMetaPhaseOne(): Unit {
    let keys = ["a", "b"]
    let plan = KeyMetaReader.phaseOnePlan(keys)
    @Expect(plan.commands().size, 6)
    @Expect(hCmd(plan.commands()[0]), "TYPE a")
    let replies: Array<RespValue> = [
        hB("string"), hB("embstr"), hI(-1),
        hB("none"), RespError("ERR no such key"), hI(-2)
    ]
    let metas = KeyMetaReader.decodePhaseOne(plan, replies, keys)
    @Expect(metas.size, 2)
    @Expect(metas[0].rawType, "string")
    @Expect(metas[0].encoding, "embstr")
    @Expect(metas[0].ttl, -1)
    @Expect(metas[0].exists, true)
    @Expect(metas[1].exists, false)
    @Expect(metas[1].rawType, "unknown")
    @Expect(metas[1].ttl, -2)
}

@Test
func testKeyMetaPhaseTwoStringBecomesHll(): Unit {
    let keys = ["a"]
    let metas = KeyMetaReader.decodePhaseOne(KeyMetaReader.phaseOnePlan(keys),
        [hB("string"), hB("embstr"), hI(-1)], keys)
    let plan = KeyMetaReader.phaseTwoPlan(metas, true)
    @Expect(hPlans(plan.commands()), "STRLEN a | GETRANGE a 0 15")
    let done = KeyMetaReader.decodePhaseTwo(plan, [hI(12), hB("HYLL-data")], metas, true)
    @Expect(done[0].size, 12)
    @Expect(done[0].sizeSource, "STRLEN")
    @Expect(done[0].typeId, T_HLL)
    @Expect(done[0].sizeKind, SIZE_BYTES)
    @Expect(sizeCommandOf(done[0], true), "STRLEN a")
}

@Test
func testKeyMetaSkipsMissingKeys(): Unit {
    let keys = ["a", "gone"]
    let metas = KeyMetaReader.decodePhaseOne(KeyMetaReader.phaseOnePlan(keys), [
        hB("string"), hB("embstr"), hI(-1),
        hB("none"), RespError("ERR no such key"), hI(-2)
    ], keys)
    let plan = KeyMetaReader.phaseTwoPlan(metas, true)
    // 只有存在的键才进第二轮：a 的 STRLEN + 头部样本
    @Expect(plan.commands().size, 2)
    let done = KeyMetaReader.decodePhaseTwo(plan, [hI(12), hB("plain")], metas, true)
    @Expect(done[1].exists, false)
    @Expect(done[1].size, -1)
    @Expect(done[1].sizeKind, SIZE_UNKNOWN)
    @Expect(done[1].typeId, T_UNKNOWN)
}

@Test
func testKeyMetaZsetGeoIsOnlySuggestion(): Unit {
    let meta = KeyMeta()
    meta.key = "z"
    meta.rawType = "zset"
    meta.typeId = "zset"
    meta.exists = true
    let plan = KeyMetaReader.phaseTwoPlan([meta], true)
    @Expect(hPlans(plan.commands()), "ZCARD z | ZRANGE z 0 2 WITHSCORES")
    let done = KeyMetaReader.decodePhaseTwo(plan,
        [hI(1), hA([hB("Beijing"), hB("4069143385368154")])], [meta], true)
    @Expect(done[0].size, 1)
    @Expect(done[0].sizeKind, SIZE_COUNT)
    @Expect(done[0].suggestGeo, true)
    @Expect(done[0].typeId, T_ZSET)
}

@Test
func testKeyMetaJsonUsesMemoryUsage(): Unit {
    let meta = KeyMeta()
    meta.key = "j"
    meta.rawType = "rejson-rl"
    meta.typeId = T_JSON
    meta.exists = true
    @Expect(sizeCommandOf(meta, true), "MEMORY USAGE j")
    let plan = KeyMetaReader.phaseTwoPlan([meta], true)
    @Expect(hCmd(plan.commands()[0]), "MEMORY USAGE j")
    let done = KeyMetaReader.decodePhaseTwo(plan, [hI(64)], [meta], true)
    @Expect(done[0].size, 64)
    @Expect(done[0].sizeKind, SIZE_BYTES)
    @Expect(done[0].sizeSource, "MEMORY")
}
