package reddy_engine.test

import reddy_engine.*
import reddy_engine.core.*
import std.collection.ArrayList
import std.convert.Parsable
import std.unittest.*
import std.unittest.testmacro.*

@Test
func testScalarTags(): Unit {
    @Expect(wireInt(42).t, "i")
    @Expect(wireInt(42).v, "42")
    @Expect(wireText("hello").t, "s")
    @Expect(wireText("hello").v, "hello")
    @Expect(wireError("WRONGTYPE bad").t, "e")
    @Expect(wireError("WRONGTYPE bad").v, "WRONGTYPE bad")
    @Expect(wireNull().t, "n")
    @Expect(wireBigNumber("12345678901234567890").t, "bignum")
    @Expect(wireVerbatim("txt:hello").t, "verb")
}

@Test
func testBooleanAndDoubleValueSemantics(): Unit {
    @Expect(wireBool(true).t, "bool")
    @Expect(wireBool(true).v, "true")
    @Expect(wireBool(false).v, "false")
    let doubleNode = wireDouble(2.5)
    @Expect(doubleNode.t, "d")
    @Expect(Float64.parse(doubleNode.v), 2.5)
}

@Test
func testBytesKeepEveryValue(): Unit {
    let source = byteRange(1024)
    let node = wireBytes(source)
    @Expect(node.t, "b")
    @Expect(node.b.size, 1024)
    @Expect(bytesEqual(node.b, source), true)
}

@Test
func testEmptyBytesAndString(): Unit {
    @Expect(wireBytes(byteRange(0)).b.size, 0)
    @Expect(bytesEqual(wireText("").b, byteRange(0)), true)
    @Expect(wireText("").v.size, 0)
}

@Test
func testArrayPreservesOrderAndCount(): Unit {
    let node = wireArray(wireTextArray(["alpha", "beta", "gamma"]))
    @Expect(node.t, "a")
    @Expect(node.nodes.size, 3)
    @Expect(node.nodes[0].v, "alpha")
    @Expect(node.nodes[1].v, "beta")
    @Expect(node.nodes[2].v, "gamma")
}

@Test
func testNestedCompositeStructure(): Unit {
    let inner = wireArray(wireTextArray(["x", "y"]))
    let pairs = ArrayList<WireNode>()
    pairs.add(wireText("k1"))
    pairs.add(wireText("v1"))
    pairs.add(inner)
    let map = wireMap(pairs.toArray())
    @Expect(map.t, "m")
    @Expect(map.nodes.size, 3)
    @Expect(map.nodes[0].v, "k1")
    @Expect(map.nodes[1].v, "v1")
    @Expect(map.nodes[2].t, "a")
    @Expect(map.nodes[2].nodes.size, 2)
    @Expect(wireSet(wireTextArray(["s1"])).t, "set")
    @Expect(wirePush(wireTextArray(["p1"])).t, "push")
}

@Test
func testLargeTextArray(): Unit {
    let values = ArrayList<String>()
    var index: Int64 = 0
    while (index < 1000) {
        values.add("item-${index}")
        index = index + 1
    }
    let node = wireArray(wireTextArray(values.toArray()))
    @Expect(node.nodes.size, 1000)
    @Expect(node.nodes[0].v, "item-0")
    @Expect(node.nodes[999].v, "item-999")
}
