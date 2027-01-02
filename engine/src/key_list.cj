package reddy_engine

import std.collection.ArrayList
import std.collection.HashMap

/**
 * 键列表的数据模型。
 *
 * 只管数据与「刷新后停在哪」，不碰 UI：LazyForEach 的数据源是薄薄一层包装，
 * 这样 10 万行的去重、分页、锚点恢复都能在宿主单测里跑。
 */
public class KeyRow {
    public let key: String
    public let typeId: String
    /** 秒，-1 表示永久。 */
    public let ttl: Int64
    /** 元素个数或字节数，用于列表右侧的粗略提示。 */
    public let size: Int64

    public init(key: String, typeId: String, ttl: Int64, size: Int64) {
        this.key = key
        this.typeId = typeId
        this.ttl = ttl
        this.size = size
    }

    /** 列表第二行的摘要文本：类型 + 规模，不放 TTL（TTL 在详情里更合适）。 */
    public func summary(): String {
        let unit = if (this.typeId == T_STRING) { "B" } else { " 项" } // i18n-ignore: tech
        if (this.size <= 0) {
            return this.typeId
        }
        return this.typeId + " · " + this.size.toString() + unit
    }
}

public class KeyListModel {
    private var items = ArrayList<KeyRow>()
    private var seen = HashMap<String, Bool>()
    /** SCAN 游标；'0' 且 done 表示已经翻到底。 */
    public var cursor: String = "0"
    public var done: Bool = false
    /** 已发出的 SCAN 轮次，用于「继续加载」提示与自检。 */
    public var pages: Int64 = 0
    /** 刷新前的首屏可见键，用于恢复滚动位置。 */
    private var anchorKey: String = ""
    private var anchorIndex: Int64 = 0

    public init() {}

    public func reset(): Unit {
        this.items.clear()
        this.seen.clear()
        this.cursor = "0"
        this.done = false
        this.pages = 0
        this.anchorKey = ""
        this.anchorIndex = 0
    }

    /**
     * 用 staged 的内容整体替换当前模型，但保留当前对象身份。
     * 返回旧滚动锚点在新数据中的下标，供列表恢复位置。
     */
    public func replaceWith(staged: KeyListModel): Int64 {
        let anchor = this.anchorKey
        let fallback = this.anchorIndex
        this.items.clear()
        for (row in staged.items) {
            this.items.add(row)
        }
        this.seen.clear()
        for ((key, value) in staged.seen) {
            this.seen[key] = value
        }
        this.cursor = staged.cursor
        this.done = staged.done
        this.pages = staged.pages
        this.anchorKey = staged.anchorKey
        this.anchorIndex = staged.anchorIndex
        if (anchor.size > 0) {
            let found = this.indexOfKey(anchor)
            if (found >= 0) {
                return found
            }
        }
        if (this.items.size == 0) {
            return 0
        }
        return if (fallback >= this.items.size) { this.items.size - 1 } else { fallback }
    }

    public func totalCount(): Int64 {
        return this.items.size
    }

    public func get(index: Int64): KeyRow {
        return this.items[index]
    }

    public func all(): Array<KeyRow> {
        return this.items.toArray()
    }

    /**
     * 本地子串过滤后的快照。只复制匹配行，不触碰原模型的游标与去重表：
     * 过滤是视图状态，不该影响已经扫描到第几页。
     */
    public func filteredBy(needle: String): KeyListModel {
        let out = KeyListModel()
        if (needle.size == 0) {
            out.append(this.items.toArray(), this.cursor, this.done)
            return out
        }
        let matched = ArrayList<KeyRow>()
        for (row in this.items) {
            if (row.key.contains(needle)) {
                matched.add(row)
            }
        }
        out.append(matched.toArray(), this.cursor, this.done)
        return out
    }

    /**
     * 追加一页 SCAN 结果；SCAN 在 rehash 期间会重复返回同一个键，
     * 这里按键去重并返回实际新增数。
     */
    public func append(page: Array<KeyRow>, nextCursor: String, isDone: Bool): Int64 {
        var added: Int64 = 0
        for (row in page) {
            if (row.key.size == 0 || this.seen.contains(row.key)) {
                continue
            }
            this.seen[row.key] = true
            this.items.add(row)
            added += 1
        }
        this.cursor = nextCursor
        this.done = isDone
        this.pages += 1
        return added
    }

    public func indexOfKey(key: String): Int64 {
        if (key.size == 0) {
            return -1
        }
        var i: Int64 = 0
        while (i < this.items.size) {
            if (this.items[i].key == key) {
                return i
            }
            i += 1
        }
        return -1
    }

    /** 删除一个键：摘掉行并清去重标记，返回它原来的下标（没找到返回 -1）。 */
    public func removeKey(key: String): Int64 {
        let index = this.indexOfKey(key)
        if (index < 0) {
            return -1
        }
        this.items.remove(at: index)
        this.seen.remove(key)
        return index
    }

    /** 记住首屏位置：只记「最上面那个仍存在的键 + 它的下标」两样。 */
    public func rememberAnchor(firstVisibleIndex: Int64): Unit {
        let index = if (firstVisibleIndex < 0) { 0 } else { firstVisibleIndex }
        if (index >= this.items.size) {
            return
        }
        this.anchorKey = this.items[index].key
        this.anchorIndex = index
    }

    /**
     * 刷新后该滚到哪一行：优先按锚点键找，找不到才退回原下标并夹紧。
     */
    public func anchorAfterReload(): Int64 {
        let found = this.indexOfKey(this.anchorKey)
        if (found >= 0) {
            return found
        }
        if (this.items.size == 0) {
            return 0
        }
        return if (this.anchorIndex >= this.items.size) { this.items.size - 1 } else { this.anchorIndex }
    }

    /** 顶部插入（新键出现在最前）——比 append 更接近刷新后的真实顺序。 */
    public func prepend(page: Array<KeyRow>): Int64 {
        let fresh = ArrayList<KeyRow>()
        for (row in page) {
            if (row.key.size == 0 || this.seen.contains(row.key)) {
                continue
            }
            this.seen[row.key] = true
            fresh.add(row)
        }
        if (fresh.size == 0) {
            return 0
        }
        // 把新行搬到最前
        let combined = ArrayList<KeyRow>()
        for (row in fresh) {
            combined.add(row)
        }
        for (row in this.items) {
            combined.add(row)
        }
        this.items.clear()
        for (row in combined) {
            this.items.add(row)
        }
        return fresh.size
    }

    /**
     * 造一批键用于长列表压测。
     * 顶层前缀故意做得长短不一：等宽前缀时任何列表看着都不卡。
     */
    public func generateDemo(count: Int64): Unit {
        let types = [T_STRING, T_HASH, T_LIST, T_SET, T_ZSET, T_STREAM]
        let groups = ["user", "order", "cache", "session", "queue", "cfg"]
        var i: Int64 = 0
        while (i < count) {
            let group = groups[i % groups.size]
            let n = i + 1
            let suffix = if (i % 3 == 0) { "profile" } else if (i % 3 == 1) { "detail" } else { "index" }
            let key = group + ":" + n.toString() + ":" + suffix
            let ttl = if (i % 7 == 0) { 3600 } else { -1 }
            this.items.add(KeyRow(key, types[i % types.size], ttl, (i % 97) + 1))
            this.seen[key] = true
            i += 1
        }
        this.done = false
        this.cursor = "demo"
    }
}
