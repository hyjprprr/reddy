package reddy_engine

import std.collection.ArrayList
import reddy_engine.i18n.tr
import std.convert.Parsable

/**
 * Redis INFO 的解析与语义分组（纯逻辑，不依赖 UI 与设备 API）。
 *
 * INFO 原文直接铺在界面上既难读又容易漏掉关键指标；这里把它按 `# Section`
 * 切成组，再派生出身份、内存、命中率、Keyspace、复制与持久化几组字段。
 * 所有数值缺失都返回 -1，界面据此显示「—」而不是把 0 误读成真实取值。
 */
public class InfoField {
    public let key: String
    public let value: String

    public init(key: String, value: String) {
        this.key = key
        this.value = value
    }
}

public class InfoGroup {
    public var name: String
    public let fields = ArrayList<InfoField>()

    public init(name: String) {
        this.name = name
    }

    public func get(key: String): String {
        for (field in this.fields) {
            if (field.key == key) {
                return field.value
            }
        }
        return ""
    }
}

public class KeyspaceStat {
    public let db: String
    public var keys: Int64 = -1
    public var expires: Int64 = -1
    public var avgTtl: Int64 = -1

    public init(db: String) {
        this.db = db
    }
}

public class DbDistribution {
    public let db: String
    public let groups = ArrayList<InfoField>()

    public init(db: String) {
        this.db = db
    }
}

public class ServerSnapshot {
    public let groups = ArrayList<InfoGroup>()
    public let keyspaces = ArrayList<KeyspaceStat>()
    /** Redis 8 的 `dbN_distrib_*` 分组：键按类型/大小的分布。 */
    public let distributions = ArrayList<DbDistribution>()
    public var version: String = ""
    public var mode: String = ""
    public var role: String = ""
    public var port: String = ""
    public var os: String = ""
    public var uptimeSeconds: Int64 = -1
    public var usedMemory: Int64 = -1
    public var maxMemory: Int64 = -1
    public var memFragmentation: Float64 = -1.0
    public var hits: Int64 = -1
    public var misses: Int64 = -1
    public var hitRate: Float64 = -1.0
    public var connectedClients: Int64 = -1
    public var replicas: Int64 = -1
    public var rdbLastSave: Int64 = -1
    public var rdbChanges: Int64 = -1
    public var aofEnabled: Bool = false

    public init() {}

    public func group(name: String): InfoGroup {
        for (group in this.groups) {
            if (group.name == name) {
                return group
            }
        }
        return InfoGroup(name)
    }

    public func value(section: String, key: String): String {
        return this.group(section).get(key)
    }
}

public func numericInt(text: String): Int64 {
    if (text.size == 0) {
        return -1
    }
    try {
        return Int64.parse(text)
    } catch (err: Exception) {
        return -1
    }
}

public func numericFloat(text: String): Float64 {
    if (text.size == 0) {
        return -1.0
    }
    try {
        return Float64.parse(text)
    } catch (err: Exception) {
        return -1.0
    }
}

func parseKeyspaceValue(name: String, value: String): KeyspaceStat {
    let stat = KeyspaceStat(name)
    for (part in value.split(",")) {
        let pair = part.split("=")
        if (pair.size != 2) {
            continue
        }
        if (pair[0] == "keys") {
            stat.keys = numericInt(pair[1])
        } else if (pair[0] == "expires") {
            stat.expires = numericInt(pair[1])
        } else if (pair[0] == "avg_ttl") {
            stat.avgTtl = numericInt(pair[1])
        }
    }
    return stat
}

/** 解析 INFO 文本；空输入返回空快照而不是抛错。 */
public func parseInfo(text: String): ServerSnapshot {
    let snapshot = ServerSnapshot()
    var current = "Server"
    var group = InfoGroup(current)
    snapshot.groups.add(group)

    for (rawLine in text.split("\n")) {
        let line = trimServerText(rawLine)
        if (line.size == 0) {
            continue
        }
        if (line.startsWith("#")) {
            let name = stripSection(line)
            if (name.size > 0) {
                current = name
                // INFO 常以 `# Server` 开头，默认组也是 Server；空组改名而不是再压一个，
                // 否则 snapshot.group('Server') 会先命中那个空组，所有身份字段都取不到。
                if (group.fields.size == 0) {
                    group.name = current
                } else {
                    group = InfoGroup(current)
                    snapshot.groups.add(group)
                }
            }
            continue
        }
        let parts = line.split(":")
        if (parts.size < 2 || parts[0].size == 0) {
            continue
        }
        let key = parts[0]
        let value = joinFrom(parts, 1, ":")
        group.fields.add(InfoField(key, value))
        if (isKeyspaceKey(key)) {
            snapshot.keyspaces.add(parseKeyspaceValue(key, value))
        } else if (key.startsWith("db") && key.contains("_distrib_")) {
            let parts = key.split("_distrib_")
            if (parts.size == 2) {
                distributionOf(snapshot, parts[0]).groups.add(InfoField(parts[1], value))
            }
        }
    }

    snapshot.version = snapshot.group("Server").get("redis_version")
    snapshot.mode = snapshot.group("Server").get("redis_mode")
    snapshot.role = snapshot.group("Replication").get("role")
    if (snapshot.role.size == 0) {
        snapshot.role = snapshot.group("Server").get("redis_mode")
    }
    snapshot.port = snapshot.group("Server").get("tcp_port")
    snapshot.os = snapshot.group("Server").get("os")
    snapshot.uptimeSeconds = numericInt(snapshot.group("Server").get("uptime_in_seconds"))

    snapshot.usedMemory = numericInt(snapshot.group("Memory").get("used_memory"))
    snapshot.maxMemory = numericInt(snapshot.group("Memory").get("maxmemory"))
    snapshot.memFragmentation = numericFloat(snapshot.group("Memory").get("mem_fragmentation_ratio"))
    snapshot.hits = numericInt(snapshot.group("Stats").get("keyspace_hits"))
    snapshot.misses = numericInt(snapshot.group("Stats").get("keyspace_misses"))
    if (snapshot.hits >= 0 && snapshot.misses >= 0 && snapshot.hits + snapshot.misses > 0) {
        snapshot.hitRate = Float64(snapshot.hits) / Float64(snapshot.hits + snapshot.misses)
    }
    snapshot.connectedClients = numericInt(snapshot.group("Clients").get("connected_clients"))
    snapshot.replicas = numericInt(snapshot.group("Replication").get("connected_slaves"))
    snapshot.rdbLastSave = numericInt(snapshot.group("Persistence").get("rdb_last_save_time"))
    snapshot.rdbChanges = numericInt(snapshot.group("Persistence").get("rdb_changes_since_last_save"))
    snapshot.aofEnabled = snapshot.group("Persistence").get("aof_enabled") == "1"
    return snapshot
}

func trimServerText(text: String): String {
    let runes = text.toRuneArray()
    var start: Int64 = 0
    while (start < runes.size && isSpaceRune(runes[start])) {
        start += 1
    }
    var end = runes.size
    while (end > start && isSpaceRune(runes[end - 1])) {
        end -= 1
    }
    if (start >= end) {
        return ""
    }
    return runesToTextLocal(runes[start..end])
}

func isSpaceRune(r: Rune): Bool {
    return r == r' ' || r == r'\t' || r == r'\r' || r == r'\n'
}

func stripSection(line: String): String {
    var start: Int64 = 0
    while (start < line.size && line[start] == 35) {
        start += 1
    }
    var text = line[start..line.size]
    text = trimServerText(text)
    return text
}

func joinFrom(parts: Array<String>, from: Int64, sep: String): String {
    var out = ""
    var i = from
    while (i < parts.size) {
        if (i > from) {
            out += sep
        }
        out += parts[i]
        i += 1
    }
    return out
}

public class ClusterNodeView {
    public let id: String
    public var address: String = ""
    public var role: String = ""
    public var slots: String = ""
    public var master: String = ""

    public init(id: String) {
        this.id = id
    }
}

/** 解析 `CLUSTER NODES`：只取界面需要的地址、角色、槽位与主节点。 */
public func parseClusterNodes(text: String): Array<ClusterNodeView> {
    let nodes = ArrayList<ClusterNodeView>()
    for (rawLine in text.split("\n")) {
        let line = trimServerText(rawLine)
        if (line.size == 0) {
            continue
        }
        let cols = splitWhitespace(line)
        if (cols.size < 8) {
            continue
        }
        let node = ClusterNodeView(cols[0])
        let addressParts = cols[1].split("@")
        node.address = addressParts[0]
        let flags = cols[2].split(",")
        let roles = ArrayList<String>()
        for (flag in flags) {
            if (flag != "myself") {
                roles.add(flag)
            }
        }
        node.role = if (roles.size == 0) { "—" } else { joinStringsList(roles.toArray(), ",") }
        node.master = if (cols[3] == "-") { "—" } else { cols[3] }
        let slots = ArrayList<String>()
        var c: Int64 = 8
        while (c < cols.size) {
            slots.add(cols[c])
            c += 1
        }
        node.slots = if (slots.size == 0) { "—" } else { joinStringsList(slots.toArray(), " ") }
        nodes.add(node)
    }
    return nodes.toArray()
}

/** INFO 被禁用 / 无权限时返回可读原因，其他错误返回空串。 */
public func infoBlockReason(error: String): String {
    let lower = error.toAsciiLower()
    if (lower.contains("unknown command") || lower.contains("err unknown")) {
        return tr("err.info.disabled")
    }
    if (lower.contains("noauth") || lower.contains("noperm") || lower.contains("permission")) {
        return tr("err.info.noPermission")
    }
    return ""
}

/** 从 INFO 的库名（如 db2）解析出库号；解析不出返回 -1。 */
public func dbNumber(db: String): Int64 {
    if (db.size <= 2 || !db.startsWith("db")) {
        return -1
    }
    return numericInt(db[2..db.size])
}

/**
 * 概览展示用的全部逻辑库：按库号升序，空库保留（keys=0 照常显示）。
 * INFO 里 key 为 dbN 的行都算一个逻辑库，当前库高亮由视图按 activeDb 判断。
 */
public func allKeyspaces(stats: Array<KeyspaceStat>): Array<KeyspaceStat> {
    let out = ArrayList<KeyspaceStat>()
    for (stat in stats) {
        out.add(stat)
    }
    var i: Int64 = 1
    while (i < out.size) {
        let current = out[i]
        var j = i - 1
        while (j >= 0 && dbNumber(out[j].db) > dbNumber(current.db)) {
            out[j + 1] = out[j]
            j -= 1
        }
        out[j + 1] = current
        i += 1
    }
    return out.toArray()
}

/** 空库折叠：只保留非空库，空库数量单独给出。 */
public func visibleKeyspaces(stats: Array<KeyspaceStat>): Array<KeyspaceStat> {
    let out = ArrayList<KeyspaceStat>()
    for (stat in stats) {
        if (stat.keys > 0) {
            out.add(stat)
        }
    }
    return out.toArray()
}

public func emptyKeyspaceCount(stats: Array<KeyspaceStat>): Int64 {
    var count: Int64 = 0
    for (stat in stats) {
        if (stat.keys <= 0) {
            count += 1
        }
    }
    return count
}

func splitWhitespace(line: String): Array<String> {
    let out = ArrayList<String>()
    let runes = line.toRuneArray()
    var current = ArrayList<Rune>()
    for (r in runes) {
        if (r == r' ' || r == r'\t' || r == r'\r') {
            if (current.size > 0) {
                out.add(runesToTextLocal(current.toArray()))
                current = ArrayList<Rune>()
            }
        } else {
            current.add(r)
        }
    }
    if (current.size > 0) {
        out.add(runesToTextLocal(current.toArray()))
    }
    return out.toArray()
}

func runesToTextLocal(runes: Array<Rune>): String {
    let builder = StringBuilder()
    for (r in runes) {
        builder.append(r)
    }
    return builder.toString()
}

func joinStringsList(parts: Array<String>, separator: String): String {
    var out = ""
    var i: Int64 = 0
    while (i < parts.size) {
        if (i > 0) {
            out += separator
        }
        out += parts[i]
        i += 1
    }
    return out
}

/**
 * 只认 `db<数字>`：Redis 8 的 INFO 还有 `db0_distrib_*` 这类统计行，
 * 它们不是逻辑库，误收会得到一串键数为「—」的假行。
 */
func isKeyspaceKey(key: String): Bool {
    if (!key.startsWith("db") || key.size <= 2) {
        return false
    }
    var i: Int64 = 2
    while (i < key.size) {
        if (key[i] < 48 || key[i] > 57) {
            return false
        }
        i += 1
    }
    return true
}
func distributionOf(snapshot: ServerSnapshot, db: String): DbDistribution {
    for (dist in snapshot.distributions) {
        if (dist.db == db) {
            return dist
        }
    }
    let created = DbDistribution(db)
    snapshot.distributions.add(created)
    return created
}