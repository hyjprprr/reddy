package reddy_engine.format

import std.collection.ArrayList
import std.collection.HashMap

/**
 * 视图偏好记忆（纯逻辑部分）。
 *
 * 规则：**精确键优先，其次最长前缀**。用户把 `cache:page:home` 设成十六进制后，
 * 只影响这一个键；把 `cache:page:` 设为十六进制，才影响整组键。
 * 两条规则不能反过来——前缀应当只在该键没有单独选择时兜底，
 * 否则用户永远改不掉组内某个键。
 *
 * 上限 200 条：这是一个「顺手记住」的功能，不该无限增长吃掉存储。
 * 淘汰按插入顺序，最老的先走——偏好是最近用到的才有价值。
 */

const MAX_ENTRIES: Int64 = 200
const STORE_VERSION: Int64 = 1

public class ViewPreference {
    /** `key` 表示具体键，`prefix` 表示键前缀。 */
    public let scope: String
    public let target: String
    public let format: String

    public init(scope: String, target: String, format: String) {
        this.scope = scope
        this.target = target
        this.format = format
    }
}

/** 插入有序的字符串表：HashMap 负责查找，ArrayList 负责淘汰顺序。 */
class OrderedFormats {
    var order = ArrayList<String>()
    var values = HashMap<String, String>()

    func get(key: String): ?String {
        return this.values.get(key)
    }

    func remove(key: String): Unit {
        this.values.remove(key)
        var index: Int64 = 0
        while (index < this.order.size) {
            if (this.order[index] == key) {
                this.order.remove(at: index)
                return
            }
            index += 1
        }
    }

    func put(key: String, value: String): Unit {
        this.remove(key)
        this.order.add(key)
        this.values[key] = value
    }

    func size(): Int64 {
        return this.order.size
    }

    func oldest(): String {
        if (this.order.size == 0) {
            return ""
        }
        return this.order[0]
    }

    func entries(): Array<ViewPreference> {
        let out = ArrayList<ViewPreference>()
        for (key in this.order) {
            match (this.values.get(key)) {
                case Some(value) => out.add(ViewPreference("", key, value))
                case None => ()
            }
        }
        return out.toArray()
    }
}

func escapeJson(text: String): String {
    let sb = StringBuilder()
    for (r in text.toRuneArray()) {
        let code = Int64(UInt32(r))
        if (r == r'"') {
            sb.append("\\\"")
        } else if (r == r'\\') {
            sb.append("\\\\")
        } else if (r == r'\n') {
            sb.append("\\n")
        } else if (r == r'\r') {
            sb.append("\\r")
        } else if (r == r'\t') {
            sb.append("\\t")
        } else if (code < 0x20) {
            sb.append("\\u" + padNumber(code, 4))
        } else {
            sb.append(runeText(r))
        }
    }
    return sb.toString()
}

public class ViewPreferences {
    private let exact = OrderedFormats()
    private let prefixes = OrderedFormats()

    public init() {}

    /**
     * 解析某个键该用的视图；没有偏好时返回空串（由自动探测决定）。
     * 前缀匹配取最长的一条：`user:1001:` 比 `user:` 更具体。
     */
    public func resolve(key: String): String {
        match (this.exact.get(key)) {
            case Some(format) => return format
            case None => ()
        }
        var best = ""
        var bestLength: Int64 = -1
        let keyRunes = key.toRuneArray()
        for (entry in this.prefixes.entries()) {
            let prefix = entry.target
            let bare = if (runeCount(prefix) > 0 && prefix.toRuneArray()[prefix.toRuneArray().size - 1] == r'*') {
                runeSubstring(prefix, 0, runeCount(prefix) - 1)
            } else {
                prefix
            }
            if (runeCount(bare) > 0 && runesStartsWithAt(keyRunes, 0, bare.toRuneArray()) &&
                runeCount(bare) > bestLength) {
                best = entry.format
                bestLength = runeCount(prefix)
            }
        }
        return best
    }

    public func rememberKey(key: String, format: String): Unit {
        this.write(this.exact, key, format)
    }

    /** `prefix` 传不带 `*` 的原始前缀，存储时统一补 `*` 以免与同名键冲突。 */
    public func rememberPrefix(prefix: String, format: String): Unit {
        let normalized = if (runeCount(prefix) > 0 &&
            prefix.toRuneArray()[prefix.toRuneArray().size - 1] == r'*') {
            prefix
        } else {
            prefix + "*"
        }
        this.write(this.prefixes, normalized, format)
    }

    private func write(store: OrderedFormats, target: String, format: String): Unit {
        if (runeCount(format) == 0) {
            store.remove(target)
            return
        }
        // 重新插入以刷新淘汰顺序
        store.put(target, format)
        while (store.size() > MAX_ENTRIES) {
            let oldest = store.oldest()
            if (runeCount(oldest) == 0) {
                break
            }
            store.remove(oldest)
        }
    }

    public func forgetKey(key: String): Unit {
        this.exact.remove(key)
    }

    public func entries(): Array<ViewPreference> {
        let out = ArrayList<ViewPreference>()
        for (entry in this.exact.entries()) {
            out.add(ViewPreference("key", entry.target, entry.format))
        }
        for (entry in this.prefixes.entries()) {
            out.add(ViewPreference("prefix", entry.target, entry.format))
        }
        return out.toArray()
    }

    public func size(): Int64 {
        return this.exact.size() + this.prefixes.size()
    }

    public func toJson(): String {
        let exactParts = ArrayList<String>()
        for (entry in this.exact.entries()) {
            exactParts.add("\"" + escapeJson(entry.target) + "\":\"" + escapeJson(entry.format) + "\"")
        }
        let prefixParts = ArrayList<String>()
        for (entry in this.prefixes.entries()) {
            prefixParts.add("\"" + escapeJson(entry.target) + "\":\"" + escapeJson(entry.format) + "\"")
        }
        return "{\"version\":" + STORE_VERSION.toString() +
            ",\"exact\":{" + joinStrings(exactParts.toArray(), ",") + "}," +
            "\"prefix\":{" + joinStrings(prefixParts.toArray(), ",") + "}}"
    }

    /** 损坏的数据回退为空偏好：一个坏字段不该让用户连键都打不开。 */
    public static func fromJson(text: String): ViewPreferences {
        let prefs = ViewPreferences()
        if (runeCount(text) == 0) {
            return prefs
        }
        let parsed = parseJson(text)
        if (!parsed.ok || parsed.top != J_OBJECT) {
            return prefs
        }
        let root = parsed.node
        var i: Int64 = 0
        while (i < root.keys.size) {
            let section = root.keys[i]
            let child = root.children[i]
            i += 1
            if (section != "exact" && section != "prefix") {
                continue
            }
            if (child.kind != J_OBJECT) {
                continue
            }
            var k: Int64 = 0
            while (k < child.keys.size) {
                let target = child.keys[k]
                let value = child.children[k]
                k += 1
                if (value.kind != J_STRING || runeCount(value.text) == 0) {
                    continue
                }
                if (section == "exact") {
                    prefs.exact.put(target, value.text)
                } else {
                    prefs.prefixes.put(target, value.text)
                }
            }
        }
        return prefs
    }
}
