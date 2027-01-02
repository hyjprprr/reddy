package reddy_engine.test

import reddy_engine.*
import reddy_engine.i18n.{tr, tf}
import reddy_engine.core.*
import std.unittest.*
import std.unittest.testmacro.*

func hB(text: String): RespValue {
    return RespBulk(utf8Encode(text))
}

func hI(value: Int64): RespValue {
    return RespInteger(value, value.toString())
}

func hA(items: Array<RespValue>): RespValue {
    return RespArray(items)
}

func hPage(limit: Int64): PageRequest {
    return PageRequest.first(limit)
}

func hCmd(plan: Array<String>): String {
    var out = ""
    var i: Int64 = 0
    while (i < plan.size) {
        if (i > 0) {
            out += " "
        }
        out += plan[i]
        i += 1
    }
    return out
}

func hPlans(plan: Array<Array<String>>): String {
    var out = ""
    var i: Int64 = 0
    while (i < plan.size) {
        if (i > 0) {
            out += " | "
        }
        out += hCmd(plan[i])
        i += 1
    }
    return out
}

func hWrite(kind: String, key: String): WriteOp {
    return WriteOp(kind, key)
}

@Test
func testStringHandlerPlanAndDecode(): Unit {
    let handler = StringValueHandler()
    @Expect(hPlans(handler.readPlan("k", hPage(100))), "STRLEN k | GETRANGE k 0 99")
    let view = handler.decode([hI(500), hB("hello")], hPage(100))
    @Expect(view.total, 500)
    @Expect(view.text, "hello")
    @Expect(view.hasMore, true)
    @Expect(view.note.contains("500"), true)
    let short = handler.decode([hI(3), hB("abc")], hPage(100))
    @Expect(short.hasMore, false)
    let op = hWrite(W_SET, "k")
    op.value = "v"
    @Expect(hCmd(handler.writePlan(op)[0]), "SET k v")
    let ttl = hWrite(W_TTL, "k")
    ttl.ttlSeconds = 60
    @Expect(hCmd(handler.writePlan(ttl)[0]), "EXPIRE k 60")
    @Expect(hCmd(handler.writePlan(hWrite(W_TTL, "k"))[0]), "PERSIST k")
    @Expect(handler.writePlan(hWrite(W_ADD, "k")).size, 0)
    let failed = handler.decode([RespError("WRONGTYPE bad"), hB("")], hPage(10))
    @Expect(failed.note.contains("WRONGTYPE"), true)
}

@Test
func testJsonHandler(): Unit {
    let handler = JsonValueHandler()
    @Expect(hCmd(handler.readPlan("j", hPage(10))[0]), "JSON.GET j")
    let view = handler.decode([hB("{\"a\":1}")], hPage(10))
    @Expect(view.text.contains("\n"), true)
    @Expect(handler.decode([hB("not-json")], hPage(10)).text, "not-json")
    let op = hWrite(W_SET, "j")
    op.value = "{}"
    @Expect(hCmd(handler.writePlan(op)[0]), "JSON.SET j $ {}")
}

@Test
func testHashHandlerPlanDecodeAndWrites(): Unit {
    let handler = HashValueHandler()
    let page = PageRequest.first(50)
    page.pattern = "a*"
    @Expect(hPlans(handler.readPlan("h", page)), "HLEN h | HSCAN h 0 COUNT 50 MATCH a*")
    let view = handler.decode([hI(2), hA([hB("7"), hA([hB("f1"), hB("v1"), hB("f2"), hB("v2")])])], hPage(50))
    @Expect(view.rows.size, 2)
    @Expect(view.rows[0].id, "f1")
    @Expect(view.rows[1].cells[1], "v2")
    @Expect(view.cursor, "7")
    @Expect(view.hasMore, true)
    let last = handler.decode([hI(2), hA([hB("0"), hA([hB("f1"), hB("v1")])])], hPage(50))
    @Expect(last.hasMore, false)
    let update = hWrite(W_UPDATE, "h")
    update.field = "f"
    update.value = "v"
    @Expect(hCmd(handler.writePlan(update)[0]), "HSET h f v")
    let remove = hWrite(W_REMOVE, "h")
    remove.field = "f"
    @Expect(hCmd(handler.writePlan(remove)[0]), "HDEL h f")
}

@Test
func testListHandlerPagingAndWrites(): Unit {
    let handler = ListValueHandler()
    let page = PageRequest.first(50)
    page.offset = 100
    @Expect(hPlans(handler.readPlan("l", page)), "LLEN l | LRANGE l 100 149")
    let view = handler.decode([hI(5000), hA([hB("a"), hB("b")])], page)
    @Expect(view.rows[0].id, "100")
    @Expect(view.rows[1].cells[0], "101")
    @Expect(view.hasMore, true)
    @Expect(view.cursor, "102")
    let tail = handler.decode([hI(2), hA([hB("a"), hB("b")])], hPage(50))
    @Expect(tail.hasMore, false)
    let add = hWrite(W_ADD, "l")
    add.value = "x"
    @Expect(hCmd(handler.writePlan(add)[0]), "RPUSH l x")
    let update = hWrite(W_UPDATE, "l")
    update.index = 3
    update.value = "x"
    @Expect(hCmd(handler.writePlan(update)[0]), "LSET l 3 x")
    @Expect(handler.writePlan(hWrite(W_UPDATE, "l")).size, 0)
    let remove = hWrite(W_REMOVE, "l")
    remove.value = "x"
    @Expect(hCmd(handler.writePlan(remove)[0]), "LREM l 0 x")
    let trim = hWrite(W_TRIM, "l")
    trim.value = "0,9"
    @Expect(hCmd(handler.writePlan(trim)[0]), "LTRIM l 0 9")
    trim.value = "0"
    @Expect(handler.writePlan(trim).size, 0)
}

@Test
func testSetHandlerPlanAndWrites(): Unit {
    let handler = SetValueHandler()
    @Expect(hPlans(handler.readPlan("s", hPage(20))), "SCARD s | SSCAN s 0 COUNT 20")
    let view = handler.decode([hI(3), hA([hB("0"), hA([hB("a"), hB("b")])])], hPage(20))
    @Expect(view.rows.size, 2)
    @Expect(view.rows[1].id, "b")
    @Expect(view.hasMore, false)
    let add = hWrite(W_ADD, "s")
    add.value = "m"
    @Expect(hCmd(handler.writePlan(add)[0]), "SADD s m")
    let remove = hWrite(W_REMOVE, "s")
    remove.value = "m"
    @Expect(hCmd(handler.writePlan(remove)[0]), "SREM s m")
    let update = hWrite(W_UPDATE, "s")
    update.field = "old"
    update.value = "new"
    @Expect(hPlans(handler.writePlan(update)), "SREM s old | SADD s new")
    let same = hWrite(W_UPDATE, "s")
    same.field = "m"
    same.value = "m"
    @Expect(handler.writePlan(same).size, 0)
}

@Test
func testZsetHandlerBothProtocolShapes(): Unit {
    let handler = ZsetValueHandler()
    @Expect(hPlans(handler.readPlan("z", hPage(20))), "ZCARD z | ZRANGE z 0 19 WITHSCORES")
    let descPage = PageRequest.first(20)
    descPage.desc = true
    @Expect(hCmd(handler.readPlan("z", descPage)[1]), "ZRANGE z 0 19 WITHSCORES REV")
    let memberPage = PageRequest.first(20)
    memberPage.order = ORDER_MEMBER
    @Expect(hCmd(handler.readPlan("z", memberPage)[1]), "ZRANGEBYLEX z - + LIMIT 0 20")

    let flat = handler.decode([hI(2), hA([hB("m1"), hB("2"), hB("m2"), hB("10")])], hPage(20))
    @Expect(flat.rows.size, 2)
    @Expect(flat.rows[0].cells[2], "2")
    @Expect(flat.rows[1].cells[0], "2")
    let nested = handler.decode([hI(2), hA([hA([hB("m1"), hI(2)]), hA([hB("m2"), hI(10)])])], hPage(20))
    @Expect(nested.rows.size, 2)
    @Expect(nested.rows[1].cells[2], "10")
    let descDecodePage = PageRequest.first(2)
    descDecodePage.desc = true
    let desc = handler.decode([hI(100), hA([hB("a"), hB("9"), hB("b"), hB("8")])], descDecodePage)
    @Expect(desc.rows[0].cells[0], "100")
    let member = handler.decode([hI(5), hA([hB("a"), hB("b")])], memberPage)
    @Expect(member.rows.size, 2)
    @Expect(member.note.contains("分值相同"), true)

    let update = hWrite(W_UPDATE, "z")
    update.field = "m"
    update.score = "3.5"
    @Expect(hCmd(handler.writePlan(update)[0]), "ZADD z 3.5 m")
    let add = hWrite(W_ADD, "z")
    add.field = "m"
    @Expect(handler.writePlan(add).size, 0)
    let incr = hWrite(W_INCR, "z")
    incr.field = "m"
    incr.value = "2"
    @Expect(hCmd(handler.writePlan(incr)[0]), "ZINCRBY z 2 m")
}

@Test
func testGeoHandler(): Unit {
    let handler = GeoValueHandler()
    @Expect(hPlans(handler.readPlan("g", PageRequest.first(10))), "ZCARD g | ZRANGE g 0 9 WITHSCORES")
    let score = hB("3479099956230698")
    let view = handler.decode([hI(1), hA([hB("Palermo"), score])], PageRequest.first(10))
    @Expect(view.rows.size, 1)
    @Expect(view.rows[0].cells[1], "13.361389")
    @Expect(view.rows[0].cells[2], "38.115556")
    @Expect(view.note.contains("不加载在线底图"), true)
    let add = hWrite(W_ADD, "g")
    add.field = "Palermo"
    add.value = "13.361389"
    add.lat = "38.115556"
    @Expect(hCmd(handler.writePlan(add)[0]), "GEOADD g 13.361389 38.115556 Palermo")
    let remove = hWrite(W_REMOVE, "g")
    remove.field = "Palermo"
    @Expect(hCmd(handler.writePlan(remove)[0]), "ZREM g Palermo")
    @Expect(hCmd(handler.searchPlan("g", "Palermo", 200)[0]),
        "GEOSEARCH g FROMMEMBER Palermo BYRADIUS 200 km ASC WITHCOORD")
    let found = handler.decodeSearch([hA([hA([hB("Palermo"), hA([hB("13.361389"), hB("38.115556")])])])])
    @Expect(found.rows[0].id, "Palermo")
    @Expect(found.rows[0].cells[1] + "," + found.rows[0].cells[2], "13.361389,38.115556")
}

@Test
func testStreamHandlerPagingAndGroups(): Unit {
    let handler = StreamValueHandler()
    @Expect(hPlans(handler.readPlan("st", hPage(100))),
        "XLEN st | XREVRANGE st + - COUNT 100 | XINFO GROUPS st")
    let groups = hA([hA([hB("name"), hB("g1"), hB("consumers"), hI(2), hB("pending"), hI(3), hB("lag"), hI(5)])])
    let view = handler.decode([hI(2), hA([hA([hB("1700-0"), hA([hB("f"), hB("v")])])]), groups], hPage(100))
    @Expect(view.rows.size, 1)
    @Expect(view.rows[0].id, "1700-0")
    @Expect(view.rows[0].cells[1], "f=v")
    @Expect(view.note.contains("g1"), true)
    @Expect(view.note.contains("lag 5"), true)
    @Expect(view.note.contains("pending 3"), true)
    let mapGroups = RespMap([
        RespMapEntry(hB("name"), hB("g2")),
        RespMapEntry(hB("consumers"), hI(1)),
        RespMapEntry(hB("pending"), hI(0)),
        RespMapEntry(hB("lag"), hI(7))
    ])
    let v3 = handler.decode([hI(0), hA(Array<RespValue>()), hA([mapGroups])], hPage(10))
    @Expect(v3.note.contains("g2") && v3.note.contains("lag 7"), true)
    let noGroup = handler.decode([hI(0), hA(Array<RespValue>()), hA(Array<RespValue>())], hPage(10))
    @Expect(noGroup.note, tr("value.groups.none"))
    let add = hWrite(W_ADD, "st")
    add.field = "f"
    add.value = "v"
    @Expect(hCmd(handler.writePlan(add)[0]), "XADD st * f v")
    let remove = hWrite(W_REMOVE, "st")
    remove.value = "1700-0"
    @Expect(hCmd(handler.writePlan(remove)[0]), "XDEL st 1700-0")
}

@Test
func testBitmapHandler(): Unit {
    let handler = BitmapValueHandler()
    @Expect(hPlans(handler.readPlan("b", hPage(10))), "STRLEN b | BITCOUNT b | GETRANGE b 0 9")
    let view = handler.decode([hI(2), hI(3), RespBulk([UInt8(1), UInt8(160)])], hPage(10))
    @Expect(view.rows.size, 2)
    @Expect(view.rows[0].cells[1], "00000001")
    @Expect(view.rows[1].cells[1], "10100000")
    @Expect(view.note.contains(tf("value.note.bitmap", ["3"])), true)
    let update = hWrite(W_UPDATE, "b")
    update.index = 5
    update.value = "1"
    @Expect(hCmd(handler.writePlan(update)[0]), "SETBIT b 5 1")
    update.value = "0"
    @Expect(hCmd(handler.writePlan(update)[0]), "SETBIT b 5 0")
    let remove = hWrite(W_REMOVE, "b")
    remove.index = 5
    @Expect(hCmd(handler.writePlan(remove)[0]), "SETBIT b 5 0")
    @Expect(handler.writePlan(hWrite(W_REMOVE, "b")).size, 0)
}

@Test
func testHllHandler(): Unit {
    let handler = HllValueHandler()
    @Expect(hPlans(handler.readPlan("h", hPage(10))), "PFCOUNT h | STRLEN h")
    let view = handler.decode([hI(1234), hI(12)], hPage(10))
    @Expect(view.text, "1234")
    @Expect(view.note.contains("不可逐项读取"), true)
    @Expect(view.note.contains("0.81"), true)
    let add = hWrite(W_ADD, "h")
    add.value = "x"
    @Expect(hCmd(handler.writePlan(add)[0]), "PFADD h x")
    @Expect(handler.writePlan(hWrite(W_REMOVE, "h")).size, 0)
}

@Test
func testHandlerForMapsAllTypes(): Unit {
    let types = [T_STRING, T_HASH, T_LIST, T_SET, T_ZSET, T_GEO, T_STREAM, T_BITMAP, T_HLL, T_UNKNOWN]
    for (typeId in types) {
        match (handlerFor(typeId, true)) {
            case Some(handler) => @Expect(handler.id(), typeId)
            case None => @Expect(typeId, "missing")
        }
    }
    match (handlerFor(T_JSON, true)) {
        case Some(handler) => @Expect(handler.id(), T_JSON)
        case None => @Expect("json-missing", T_JSON)
    }
    match (handlerFor(T_JSON, false)) {
        case Some(_) => @Expect("json-without-module", "none")
        case None => @Expect(true, true)
    }
}
