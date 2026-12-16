package reddy_engine.test

import reddy_engine.format.*
import std.unittest.*
import std.unittest.testmacro.*

@Test
func testParseValidJson(): Unit {
    let good = parseJson("{\"a\":1,\"b\":[true,null,\"中文\\n换行\"],\"c\":{\"d\":-1.5e3}}")
    @Expect(good.ok, true)
    @Expect(good.top, J_OBJECT)
    @Expect(good.node.keys.size, 3)
    @Expect(good.node.keys[0], "a")
    @Expect(good.node.children[0].kind, J_NUMBER)
    @Expect(good.node.children[0].text, "1")
    @Expect(good.node.children[1].kind, J_ARRAY)
    @Expect(good.node.children[1].children.size, 3)
    @Expect(good.node.children[2].children[0].kind, J_NUMBER)
    @Expect(good.node.children[2].children[0].text, "-1.5e3")
}

@Test
func testRejectsBrokenJson(): Unit {
    let cases: Array<String> = [
        "{\"a\":1,}",
        "[1,2,]",
        "{'a':1}",
        "{\"a\":01}",
        "{\"a\":NaN}",
        "{\"a\":1} 追加日志",
        "{a:1}",
        "{\"a\":\"x}",
        "{\"a\" 1}"
    ]
    for (text in cases) {
        let result = parseJson(text)
        @Expect(result.ok, false)
    }
}

@Test
func testTruncatedJsonReportsReason(): Unit {
    let truncated = parseJson("{\"a\":1,\"b\":")
    @Expect(truncated.ok, false)
    @Expect(truncated.error.size > 0, true)
}

@Test
func testUnicodeEscapes(): Unit {
    // \u 转义：基本区字符与代理对
    let parsed = parseJson("\"\\u4E2D\\uD83D\\uDE00\"")
    @Expect(parsed.ok, true)
    @Expect(parsed.node.kind, J_STRING)
    // 仓颉 String.size 是 UTF-8 字节数（中 3 + 😀 4 = 7），字符数要用 toRuneArray()
    @Expect(parsed.node.text.size, 7)
    @Expect(parsed.node.text.toRuneArray().size, 2)
    @Expect(UInt32(parsed.node.text.toRuneArray()[0]), 0x4E2D)
    @Expect(UInt32(parsed.node.text.toRuneArray()[1]), 0x1F600)
    // 落单的高位代理按替换符处理，不崩溃
    let lone = parseJson("\"\\uD83D\"")
    @Expect(lone.ok, true)
    @Expect(UInt32(lone.node.text.toRuneArray()[0]), 0xFFFD)
}

@Test
func testFlattenJson(): Unit {
    let good = parseJson("{\"a\":1,\"b\":[true,null,\"中文\\n换行\"],\"c\":{\"d\":-1.5e3}}")
    let rows = flattenJson(good.node, 100)
    // a(1) + b(容器 1 + 3 项) + c(容器 1 + d) = 7
    @Expect(rows.size, 7)
    @Expect(rows[0].depth, 0)
    @Expect(rows[0].id, "/a")
    @Expect(rows[1].label, "b")
    @Expect(rows[6].depth, 1)
    @Expect(rows[6].id, "/c/d")
    // 容器行显示成员数
    @Expect(rows[1].value, "[ 3 项 ]")
    @Expect(rows[5].value, "{ 1 个字段 }")
}

@Test
func testFlattenJsonRowCap(): Unit {
    let big = parseJson("[1,2,3,4,5,6,7,8,9,10]")
    let rows = flattenJson(big.node, 5)
    // 达到上限后停止展开，并补一行提示
    @Expect(rows.size, 6)
    @Expect(rows[5].id, "$more")
    @Expect(rows[5].value.contains("5 行上限"), true)
}

@Test
func testUnwrapJsonString(): Unit {
    // 客户端先 JSON.stringify 再存进 string 键：值整体是字符串字面量
    let wrapped = unwrapJsonString("\"{\\\"name\\\":\\\"redis_easy\\\",\\\"n\\\":7}\"")
    @Expect(wrapped.isSome(), true)
    let inner = wrapped.getOrThrow()
    @Expect(inner.ok, true)
    @Expect(inner.top, J_OBJECT)
    @Expect(inner.node.keys.size, 2)
    // 手工拼接的坏包装："{"a":1}"，内部引号没转义
    let badWrapped = unwrapJsonString("\"{\"a\":1}\"")
    @Expect(badWrapped.isSome(), true)
    @Expect(badWrapped.getOrThrow().top, J_OBJECT)
    // 数组外壳
    let arr = unwrapJsonString("\"[1,2,3]\"")
    @Expect(arr.isSome(), true)
    @Expect(arr.getOrThrow().top, J_ARRAY)
    // 普通字符串字面量不误判
    @Expect(unwrapJsonString("\"hello\"").isNone(), true)
}

@Test
func testDepthAndNodeCaps(): Unit {
    // 超过 64 层嵌套直接拒绝
    let sb = StringBuilder()
    var i: Int64 = 0
    while (i < 70) {
        sb.append("[")
        i += 1
    }
    while (i > 0) {
        sb.append("]")
        i -= 1
    }
    let deep = parseJson(sb.toString())
    @Expect(deep.ok, false)
}
