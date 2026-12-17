package reddy_engine

import reddy_engine.core.*

import std.collection.ArrayList
import std.collection.HashMap
import std.convert.Parsable

/**
 * 库切换的纯逻辑。
 *
 * 这一层不碰网络也不碰 UI，只回答三件事：
 *   1. 某个库号的展示名是什么（别名优先，缺省 `dbN`）；
 *   2. 选择器该列出哪些库（当前库、有键的库、有别名配置的库都要在）；
 *   3. 一次 SELECT 的结果算不算切换成功。
 *
 * 抽出来是为了让「切库四处同步」能被单测钉死：UI 只消费这里的结论，
 * 不再各自解析别名或判断成功，避免提示符说成功、键列表却没重扫的分裂。
 */

/** 库条目：选择器与提示符共用同一种形状。 */
public class DbEntry {
    /** 库号，发往服务端的 SELECT 参数。 */
    public var db: Int64 = 0
    /** 本地别名；空串表示未配置。 */
    public var alias: String = ""
    /** 键数；-1 表示未知（概览快照还没拿到）。 */
    public var keys: Int64 = -1
    /** 是否为当前库。 */
    public var active: Bool = false

    public init() {}

    /** 展示文案：有别名时「别名（dbN）」，否则「dbN」。 */
    public func label(): String {
        return if (this.alias.size > 0) { this.alias + "（db" + this.db.toString() + "）" } else { "db" + this.db.toString() }
    }

    /** 紧凑文案：用于顶栏胶囊，别名太长时只显示别名。 */
    public func shortLabel(): String {
        return if (this.alias.size > 0) { this.alias } else { "db" + this.db.toString() }
    }
}

public const MAX_DB_ALIAS: Int64 = 24

/** 别名清洗：去空白、夹长度，非法库号键直接丢弃。 */
public func normalizeDbAliases(raw: HashMap<String, String>): HashMap<Int64, String> {
    let out = HashMap<Int64, String>()
    for ((key, alias) in raw) {
        let db = parseDbKey(key)
        if (db < 0) {
            continue
        }
        let value = trimWhitespace(alias)
        if (value.size == 0) {
            continue
        }
        out[db] = truncateRunes(value, MAX_DB_ALIAS)
    }
    return out
}

func truncateRunes(text: String, maxRunes: Int64): String {
    let runes = text.toRuneArray()
    if (runes.size <= maxRunes) {
        return text
    }
    let builder = StringBuilder()
    var i: Int64 = 0
    while (i < maxRunes) {
        builder.append(runes[i])
        i += 1
    }
    return builder.toString()
}

/** 只接受 `dbN` 形式的键；前导零会造成两份别名争同一个库，统一拒绝。 */
func parseDbKey(key: String): Int64 {
    if (key.size < 3 || !key.startsWith("db")) {
        return -1
    }
    let digits = key[2..key.size]
    for (r in digits.toRuneArray()) {
        if (r < r'0' || r > r'9') {
            return -1
        }
    }
    if (digits.size > 1 && digits.startsWith("0")) {
        return -1
    }
    try {
        return Int64.parse(digits)
    } catch (err: Exception) {
        return -1
    }
}

/** 序列化用的普通映射；空映射写空对象，旧配置仍可读。 */
public func aliasesToRecord(aliases: HashMap<Int64, String>): HashMap<String, String> {
    let out = HashMap<String, String>()
    for ((db, alias) in aliases) {
        out["db" + db.toString()] = alias
    }
    return out
}

/**
 * 构造选择器列表。
 *
 * 至少列出 0..maxDb 的全部库（与概览的「全库」口径一致），再补上别名库
 * 和键数快照里出现过的库——否则用户配了别名 db7 却看不到它。
 * 去重后按库号升序，当前库排在最前（胶囊展开第一眼就能看到所在库）。
 */
public func buildDbEntries(aliases: HashMap<Int64, String>, keyCounts: HashMap<Int64, Int64>,
    currentDb: Int64, maxDb: Int64): Array<DbEntry> {
    let present = ArrayList<Int64>()
    var db: Int64 = 0
    while (db <= maxDb) {
        present.add(db)
        db += 1
    }
    for ((aliasDb, _alias) in aliases) {
        if (!present.contains(aliasDb)) {
            present.add(aliasDb)
        }
    }
    for ((countDb, _count) in keyCounts) {
        if (!present.contains(countDb)) {
            present.add(countDb)
        }
    }
    // 插入排序：保持稳定且不依赖平台排序 API
    var i: Int64 = 1
    while (i < present.size) {
        let current = present[i]
        var j = i - 1
        while (j >= 0 && present[j] > current) {
            present[j + 1] = present[j]
            j -= 1
        }
        present[j + 1] = current
        i += 1
    }

    let out = ArrayList<DbEntry>()
    for (entryDb in present) {
        let entry = DbEntry()
        entry.db = entryDb
        match (aliases.get(entryDb)) {
            case Some(alias) => entry.alias = alias
            case None => entry.alias = ""
        }
        match (keyCounts.get(entryDb)) {
            case Some(count) => entry.keys = count
            case None => entry.keys = -1
        }
        entry.active = entryDb == currentDb
        out.add(entry)
    }
    // 当前库置顶：展开列表时不用在十几行里找自己
    var activeIndex: Int64 = -1
    var k: Int64 = 0
    while (k < out.size) {
        if (out[k].active) {
            activeIndex = k
            break
        }
        k += 1
    }
    if (activeIndex > 0) {
        let reordered = ArrayList<DbEntry>()
        reordered.add(out[activeIndex])
        var m: Int64 = 0
        while (m < out.size) {
            if (m != activeIndex) {
                reordered.add(out[m])
            }
            m += 1
        }
        return reordered.toArray()
    }
    return out.toArray()
}

/** 从 `db2:keys=17,...` 这样的 Keyspace 行提取库号与键数；非 Keyspace 行返回 null。 */
public func parseKeyspaceLine(line: String): ?DbEntry {
    let trimmed = trimWhitespace(line)
    if (!trimmed.startsWith("db") || !trimmed.contains(":")) {
        return None
    }
    let parts = trimmed.split(":")
    let dbText = parts[0][2..parts[0].size]
    if (dbText.size == 0) {
        return None
    }
    for (r in dbText.toRuneArray()) {
        if (r < r'0' || r > r'9') {
            return None
        }
    }
    var rest = ""
    var i: Int64 = 1
    while (i < parts.size) {
        if (i > 1) {
            rest += ":"
        }
        rest += parts[i]
        i += 1
    }
    var keys: Int64 = -1
    for (field in rest.split(",")) {
        if (field.startsWith("keys=")) {
            try {
                keys = Int64.parse(trimWhitespace(field[5..field.size]))
            } catch (err: Exception) {
                return None
            }
        }
    }
    if (keys < 0) {
        return None
    }
    let entry = DbEntry()
    try {
        entry.db = Int64.parse(dbText)
    } catch (err: Exception) {
        return None
    }
    entry.keys = keys
    return Some(entry)
}

/**
 * SELECT 回复是否代表切换成功。
 *
 * 只认 +OK：错误回复、整数回复、半吊子的字符串都不是成功。
 * 失败时调用方必须保持提示符/键列表/概览原状，不许"假装切过去"。
 */
public func selectSucceeded(replyText: String, isError: Bool): Bool {
    return !isError && trimWhitespace(replyText).toAsciiUpper() == "OK"
}
