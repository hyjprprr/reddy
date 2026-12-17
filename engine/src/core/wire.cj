package reddy_engine.core

import std.collection.ArrayList

/**
 * 跨语言边界的值 DTO。
 *
 * 互操作桥两侧只交换这个扁平结构：`t` 是类型标签（与 ArkTS 侧
 * `CangjieWireNode.t` 一一对应），`v` 承载文本，`b` 承载二进制，
 * `nodes` 承载复合类型的子节点。放这里而不是放在 entry 里，是为了让
 * 类型映射规则可以在宿主上跑单测（entry 是 ohos-only 代码）。
 */
public class WireNode {
    public let t: String
    public let v: String
    public let b: Array<UInt8>
    public let nodes: Array<WireNode>

    public init(t: String, v: String, b: Array<UInt8>, nodes: Array<WireNode>) {
        this.t = t
        this.v = v
        this.b = b
        this.nodes = nodes
    }
}

func emptyBytes(): Array<UInt8> {
    return ArrayList<UInt8>().toArray()
}

func emptyNodes(): Array<WireNode> {
    return ArrayList<WireNode>().toArray()
}

func leaf(t: String, v: String): WireNode {
    return WireNode(t, v, emptyBytes(), emptyNodes())
}

func container(t: String, children: Array<WireNode>): WireNode {
    return WireNode(t, "", emptyBytes(), children)
}

/** 空值（RESP2 的 `$-1` / RESP3 的 `_`）。 */
public func wireNull(): WireNode {
    return leaf("n", "")
}

public func wireInt(value: Int64): WireNode {
    return leaf("i", value.toString())
}

/** 保留服务端原始十进制文本构造整数节点。 */
public func wireIntRaw(raw: String): WireNode {
    return leaf("i", raw)
}

/** 保留服务端原始文本构造浮点节点（inf / -inf / nan 也原样保留）。 */
public func wireDoubleRaw(raw: String): WireNode {
    return leaf("d", raw)
}

public func wireText(value: String): WireNode {
    return leaf("s", value)
}

public func wireError(value: String): WireNode {
    return leaf("e", value)
}

/** 二进制值：字节原样保留，跨界后长度与内容都不变。 */
public func wireBytes(value: Array<UInt8>): WireNode {
    return WireNode("b", "", value, emptyNodes())
}

public func wireBool(value: Bool): WireNode {
    return leaf("bool", if (value) {
        "true"
    } else {
        "false"
    })
}

public func wireDouble(value: Float64): WireNode {
    return leaf("d", value.toString())
}

public func wireBigNumber(value: String): WireNode {
    return leaf("bignum", value)
}

public func wireVerbatim(value: String): WireNode {
    return leaf("verb", value)
}

public func wireArray(children: Array<WireNode>): WireNode {
    return container("a", children)
}

public func wireSet(children: Array<WireNode>): WireNode {
    return container("set", children)
}

public func wirePush(children: Array<WireNode>): WireNode {
    return container("push", children)
}

/** Map 采用「键值交替」的扁平节点序列，与 RESP3 Map 的线序一致。 */
public func wireMap(pairs: Array<WireNode>): WireNode {
    return container("m", pairs)
}

/** 把任意字符串数组映射成一组文本节点，保持顺序。 */
public func wireTextArray(values: Array<String>): Array<WireNode> {
    let result = ArrayList<WireNode>()
    for (value in values) {
        result.add(wireText(value))
    }
    return result.toArray()
}

/** 按 UInt8 的完整取值域构造字节序列，供单测校验二进制不丢字节。 */
public func byteRange(length: Int64): Array<UInt8> {
    let result = ArrayList<UInt8>()
    var index: Int64 = 0
    while (index < length) {
        result.add(UInt8(index % 256))
        index = index + 1
    }
    return result.toArray()
}

/** 判断两个字节序列是否逐字节相等（长度不同直接判否）。 */
public func bytesEqual(left: Array<UInt8>, right: Array<UInt8>): Bool {
    if (left.size != right.size) {
        return false
    }
    var index: Int64 = 0
    while (index < left.size) {
        if (left[index] != right[index]) {
            return false
        }
        index = index + 1
    }
    return true
}
