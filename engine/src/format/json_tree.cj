package reddy_engine.format

import std.collection.ArrayList
import reddy_engine.i18n.tf
import reddy_engine.i18n.tr

/**
 * 严格 JSON 解析与树形展开。
 *
 * 为什么不用平台 JSON API：它的返回要靠动态类型遍历，且对手写解析无法给出
 * 「第几个字符出错」这种可读信息，而探测恰恰需要区分「完整 JSON」与
 * 「被截断的 JSON」——前者才能算判定成功。
 *
 * 因此这里实现 RFC 8259 的严格子集：拒绝单引号、尾逗号、前导零、`NaN`、
 * 未加引号的键与字符串里的裸控制字符。解析失败一律返回原因，不抛到调用方。
 */

public const J_OBJECT: String = "object"
public const J_ARRAY: String = "array"
public const J_STRING: String = "string"
public const J_NUMBER: String = "number"
public const J_BOOLEAN: String = "boolean"
public const J_NULL: String = "null"

/** 解析树的节点。字段偏宽是为了让十几种形态共用一种结构，避免联合类型的类型收窄开销。 */
public class JsonNode {
    public let kind: String
    /** 字符串值 / 数字原文 / 布尔字面量。 */
    public var text: String = ""
    /** 对象成员名；数组为空。 */
    public var keys: Array<String> = Array<String>()
    public var children: Array<JsonNode> = Array<JsonNode>()

    public init(kind: String) {
        this.kind = kind
    }

    public func size(): Int64 {
        if (this.kind == J_OBJECT || this.kind == J_ARRAY) {
            return this.children.size
        }
        return 0
    }
}

class ParseFailure <: Exception {
    init(message: String) {
        super(message)
    }
}

const MAX_DEPTH: Int64 = 64
const MAX_NODES: Int64 = 200000

let TRUE_RUNES: Array<Rune> = "true".toRuneArray()
let FALSE_RUNES: Array<Rune> = "false".toRuneArray()
let NULL_RUNES: Array<Rune> = "null".toRuneArray()

class JsonParser {
    private let runes: Array<Rune>
    private var pos: Int64 = 0
    private var nodes: Int64 = 0

    init(text: String) {
        this.runes = text.toRuneArray()
    }

    func parse(): JsonNode {
        this.skipSpace()
        let node = this.parseValue(0)
        this.skipSpace()
        if (this.pos < this.runes.size) {
            throw ParseFailure("第 " + (this.pos + 1).toString() + " 个字符后存在多余内容") // i18n-ignore: tech
        }
        return node
    }

    private func parseValue(depth: Int64): JsonNode {
        if (depth > MAX_DEPTH) {
            throw ParseFailure("嵌套超过 " + MAX_DEPTH.toString() + " 层") // i18n-ignore: tech
        }
        this.nodes += 1
        if (this.nodes > MAX_NODES) {
            throw ParseFailure("节点数超过 " + MAX_NODES.toString() + "，不再展开") // i18n-ignore: tech
        }
        if (this.pos >= this.runes.size) {
            throw ParseFailure("内容意外结束") // i18n-ignore: tech
        }
        let ch = this.runes[this.pos]
        if (ch == r'{') {
            return this.parseObject(depth)
        }
        if (ch == r'[') {
            return this.parseArray(depth)
        }
        if (ch == r'"') {
            let node = JsonNode(J_STRING)
            node.text = this.parseString()
            return node
        }
        if (ch == r't' || ch == r'f' || ch == r'n') {
            return this.parseLiteral()
        }
        if (ch == r'-' || (ch >= r'0' && ch <= r'9')) {
            return this.parseNumber()
        }
        throw ParseFailure("第 " + (this.pos + 1).toString() + " 个字符无法识别：" + runeText(ch)) // i18n-ignore: tech
    }

    private func parseObject(depth: Int64): JsonNode {
        let node = JsonNode(J_OBJECT)
        let keys = ArrayList<String>()
        let children = ArrayList<JsonNode>()
        this.pos += 1 // {
        this.skipSpace()
        if (this.peek() == r'}') {
            this.pos += 1
            node.keys = keys.toArray()
            node.children = children.toArray()
            return node
        }
        while (true) {
            this.skipSpace()
            if (this.peek() != r'"') {
                throw ParseFailure("第 " + (this.pos + 1).toString() + " 个字符处缺少带引号的键") // i18n-ignore: tech
            }
            let key = this.parseString()
            this.skipSpace()
            if (this.peek() != r':') {
                throw ParseFailure("第 " + (this.pos + 1).toString() + " 个字符处缺少冒号") // i18n-ignore: tech
            }
            this.pos += 1
            this.skipSpace()
            keys.add(key)
            children.add(this.parseValue(depth + 1))
            node.keys = keys.toArray()
            node.children = children.toArray()
            this.skipSpace()
            let ch = this.peek()
            if (ch == r',') {
                this.pos += 1
                this.skipSpace()
                if (this.peek() == r'}') {
                    throw ParseFailure("对象末尾多了一个逗号") // i18n-ignore: tech
                }
                continue
            }
            if (ch == r'}') {
                this.pos += 1
                return node
            }
            throw ParseFailure("第 " + (this.pos + 1).toString() + " 个字符处缺少逗号或右花括号") // i18n-ignore: tech
        }
        throw ParseFailure("unreachable")
    }

    private func parseArray(depth: Int64): JsonNode {
        let node = JsonNode(J_ARRAY)
        let children = ArrayList<JsonNode>()
        this.pos += 1 // [
        this.skipSpace()
        if (this.peek() == r']') {
            this.pos += 1
            node.children = children.toArray()
            return node
        }
        while (true) {
            this.skipSpace()
            children.add(this.parseValue(depth + 1))
            node.children = children.toArray()
            this.skipSpace()
            let ch = this.peek()
            if (ch == r',') {
                this.pos += 1
                this.skipSpace()
                if (this.peek() == r']') {
                    throw ParseFailure("数组末尾多了一个逗号") // i18n-ignore: tech
                }
                continue
            }
            if (ch == r']') {
                this.pos += 1
                return node
            }
            throw ParseFailure("第 " + (this.pos + 1).toString() + " 个字符处缺少逗号或右方括号") // i18n-ignore: tech
        }
        throw ParseFailure("unreachable")
    }

    private func parseString(): String {
        this.pos += 1 // 开引号
        let out = ArrayList<Rune>()
        while (this.pos < this.runes.size) {
            let ch = this.runes[this.pos]
            if (ch == r'"') {
                this.pos += 1
                return String(out.toArray())
            }
            if (ch == r'\\') {
                this.pos += 1
                out.add(this.parseEscape())
                continue
            }
            let code = UInt32(ch)
            if (code < 0x20) {
                throw ParseFailure("字符串中包含裸控制字符（U+" + hexUpper(Int64(code)) + "）") // i18n-ignore: tech
            }
            out.add(ch)
            this.pos += 1
        }
        throw ParseFailure("字符串缺少结束引号") // i18n-ignore: tech
    }

    private func parseEscape(): Rune {
        if (this.pos >= this.runes.size) {
            throw ParseFailure("转义序列不完整") // i18n-ignore: tech
        }
        let ch = this.runes[this.pos]
        this.pos += 1
        if (ch == r'"' || ch == r'\\' || ch == r'/') {
            return ch
        }
        if (ch == r'b') {
            return Rune(UInt32(0x08))
        }
        if (ch == r'f') {
            return Rune(UInt32(0x0C))
        }
        if (ch == r'n') {
            return r'\n'
        }
        if (ch == r'r') {
            return r'\r'
        }
        if (ch == r't') {
            return r'\t'
        }
        if (ch == r'u') {
            let cp = this.parseHex4()
            // UTF-16 代理项：\uD83D\uDE00 成对时合并成一个码位；落单的按替换符处理
            if (cp >= 0xD800 && cp <= 0xDBFF) {
                if (this.pos + 6 <= this.runes.size && this.runes[this.pos] == r'\\' &&
                    this.runes[this.pos + 1] == r'u') {
                    let saved = this.pos
                    this.pos += 2
                    let lo = this.parseHex4()
                    if (lo >= 0xDC00 && lo <= 0xDFFF) {
                        return Rune(UInt32(0x10000 + ((cp - 0xD800) << 10) + (lo - 0xDC00)))
                    }
                    this.pos = saved
                }
                return Rune(UInt32(0xFFFD))
            }
            if (cp >= 0xDC00 && cp <= 0xDFFF) {
                return Rune(UInt32(0xFFFD))
            }
            return Rune(UInt32(cp))
        }
        throw ParseFailure("未知转义 \\" + runeText(ch)) // i18n-ignore: tech
    }

    private func parseHex4(): Int64 {
        if (this.pos + 4 > this.runes.size) {
            throw ParseFailure("\\u 转义不足 4 位") // i18n-ignore: tech
        }
        var cp: Int64 = 0
        var i: Int64 = 0
        while (i < 4) {
            let v = hexRuneValue(this.runes[this.pos + i])
            if (v < 0) {
                throw ParseFailure("\\u 转义含非法十六进制字符") // i18n-ignore: tech
            }
            cp = cp * 16 + v
            i += 1
        }
        this.pos += 4
        return cp
    }

    private func parseLiteral(): JsonNode {
        if (runesStartsWithAt(this.runes, this.pos, TRUE_RUNES)) {
            this.pos += 4
            let node = JsonNode(J_BOOLEAN)
            node.text = "true"
            return node
        }
        if (runesStartsWithAt(this.runes, this.pos, FALSE_RUNES)) {
            this.pos += 5
            let node = JsonNode(J_BOOLEAN)
            node.text = "false"
            return node
        }
        if (runesStartsWithAt(this.runes, this.pos, NULL_RUNES)) {
            this.pos += 4
            return JsonNode(J_NULL)
        }
        throw ParseFailure("第 " + (this.pos + 1).toString() + " 个字符处的字面量非法") // i18n-ignore: tech
    }

    /** 严格数字：禁止 `01`、`+1`、`.5`、`1.`、`NaN`、`Infinity`。 */
    private func parseNumber(): JsonNode {
        let start = this.pos
        if (this.peek() == r'-') {
            this.pos += 1
        }
        if (this.peek() == r'0') {
            this.pos += 1
            let next = this.peek()
            if (next >= r'0' && next <= r'9') {
                throw ParseFailure("数字不允许前导零") // i18n-ignore: tech
            }
        } else if (this.peek() >= r'1' && this.peek() <= r'9') {
            while (this.peek() >= r'0' && this.peek() <= r'9') {
                this.pos += 1
            }
        } else {
            throw ParseFailure("第 " + (this.pos + 1).toString() + " 个字符处数字非法") // i18n-ignore: tech
        }
        if (this.peek() == r'.') {
            this.pos += 1
            if (!(this.peek() >= r'0' && this.peek() <= r'9')) {
                throw ParseFailure("小数点后缺少数字") // i18n-ignore: tech
            }
            while (this.peek() >= r'0' && this.peek() <= r'9') {
                this.pos += 1
            }
        }
        if (this.peek() == r'e' || this.peek() == r'E') {
            this.pos += 1
            if (this.peek() == r'+' || this.peek() == r'-') {
                this.pos += 1
            }
            if (!(this.peek() >= r'0' && this.peek() <= r'9')) {
                throw ParseFailure("指数部分缺少数字") // i18n-ignore: tech
            }
            while (this.peek() >= r'0' && this.peek() <= r'9') {
                this.pos += 1
            }
        }
        let node = JsonNode(J_NUMBER)
        node.text = runesToText(this.runes, start, this.pos)
        return node
    }

    private func skipSpace(): Unit {
        while (this.pos < this.runes.size) {
            let ch = this.runes[this.pos]
            if (ch == r' ' || ch == r'\t' || ch == r'\n' || ch == r'\r') {
                this.pos += 1
                continue
            }
            return
        }
    }

    /** 读当前位置的码位；越界时给 NUL 哨兵（合法 JSON 不会包含裸 NUL）。 */
    private func peek(): Rune {
        if (this.pos < this.runes.size) {
            return this.runes[this.pos]
        }
        return EOF_RUNE
    }
}

public class JsonParseResult {
    public var ok: Bool = false
    public var error: String = ""
    public var node: JsonNode = JsonNode(J_NULL)
    /** 顶层形态，用于提示「对象 / 数组」。 */
    public var top: String = ""
}

/**
 * 解析 JSON。
 * 判定成功必须整段解析通过——只有前缀是 JSON 的值（如 `{"a":1} 追加日志`）
 * 不能算 JSON，否则界面会把后面的日志当成格式错误隐藏掉。
 */
public func parseJson(text: String): JsonParseResult {
    let result = JsonParseResult()
    let trimmed = trimText(text)
    if (runeCount(trimmed) == 0) {
        result.error = "内容为空" // i18n-ignore: tech
        return result
    }
    try {
        let parser = JsonParser(trimmed)
        let node = parser.parse()
        result.ok = true
        result.node = node
        result.top = node.kind
    } catch (err: Exception) {
        result.error = err.message
    }
    return result
}

/**
 * 解开「被写成 JSON 字符串字面量的 JSON」。
 *
 * 有些客户端先把对象 JSON.stringify 成字符串，再存进 Redis string，
 * 值就变成 `"{\"a\":1}"`：整段是一个 JSON 字符串，解开一层才是对象/数组。
 * 只有解开后确为对象或数组才算数——`"hello"` 这类普通字符串原样返回。
 * 返回 None 表示未命中这种双重编码。
 */
public func unwrapJsonString(text: String): ?JsonParseResult {
    var inner = ""
    let outer = parseJson(text)
    let runes = text.toRuneArray()
    if (outer.ok && outer.node.kind == J_STRING) {
        // 合法的字符串字面量："{\"a\":1}"，parseJson 已经解开转义
        inner = trimText(outer.node.text)
    } else if (runes.size >= 2 && runes[0] == r'"' && runes[runes.size - 1] == r'"') {
        // 手工拼接的坏包装："{"a":1}"——内部引号没转义，标准解析会在第 4 个字符失败。
        // 只在首尾成对引号、中间是对象/数组时剥掉外壳，避免把普通带引号文本误判。
        inner = trimText(runesToText(runes, 1, runes.size - 1))
    } else {
        return None
    }
    let innerRunes = inner.toRuneArray()
    if (innerRunes.size == 0 || (innerRunes[0] != r'{' && innerRunes[0] != r'[')) {
        return None
    }
    let parsed = parseJson(inner)
    if (!parsed.ok || (parsed.top != J_OBJECT && parsed.top != J_ARRAY)) {
        return None
    }
    return Some(parsed)
}

func preview(node: JsonNode, width: Int64): String {
    if (node.kind == J_STRING) {
        let flat = joinStrings(node.text.split("\n"), "\\n")
        if (runeCount(flat) > width) {
            return "\"" + runeSubstring(flat, 0, width) + "…\""
        }
        return "\"" + flat + "\""
    }
    if (node.kind == J_NULL) {
        return "null"
    }
    return node.text
}

/**
 * 展开成可渲染的行。对象成员的标签用键名，数组用 `[i]`；
 * 容器节点自身也占一行（显示元素个数），这样折叠后仍能看出结构。
 */
public func flattenJson(root: JsonNode, maxRows: Int64): Array<FormatRow> {
    let rows = ArrayList<FormatRow>()
    if (root.kind != J_OBJECT && root.kind != J_ARRAY) {
        rows.add(FormatRow("$", 0, tr("fmt.json.row.value"), preview(root, 200), root.kind))
        return rows.toArray()
    }
    walkJson(root, "", 0, rows, maxRows)
    if (rows.size >= maxRows) {
        rows.add(FormatRow("$more", 0, "…", tf("fmt.json.maxRows", [maxRows.toString()]), "note"))
    }
    return rows.toArray()
}

func containerLabel(node: JsonNode): String {
    if (node.kind == J_OBJECT) {
        return tf("fmt.cell.objectFields", [node.size().toString()])
    }
    return tf("fmt.cell.arrayItems", [node.size().toString()])
}

func walkJson(node: JsonNode, path: String, depth: Int64, rows: ArrayList<FormatRow>, maxRows: Int64): Unit {
    if (rows.size >= maxRows) {
        return
    }
    let isObject = node.kind == J_OBJECT
    let count = node.size()
    var i: Int64 = 0
    while (i < count) {
        if (rows.size >= maxRows) {
            return
        }
        let child = node.children[i]
        let label = if (isObject) { node.keys[i] } else { "[" + i.toString() + "]" }
        let childPath = if (isObject) { path + "/" + label } else { path + "/" + i.toString() }
        let nested = child.kind == J_OBJECT || child.kind == J_ARRAY
        rows.add(FormatRow(childPath, depth, label,
            if (nested) { containerLabel(child) } else { preview(child, 200) }, child.kind))
        if (nested) {
            walkJson(child, childPath, depth + 1, rows, maxRows)
        }
        i += 1
    }
}
