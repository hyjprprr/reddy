package reddy_engine

import std.collection.ArrayList
import reddy_engine.i18n.tr
import reddy_engine.i18n.tf
import std.collection.HashMap
import std.convert.Parsable
import std.time.DateTime
import reddy_engine.core.trimWhitespace
import reddy_engine.format.parseJson
import reddy_engine.format.JsonNode
import reddy_engine.format.J_OBJECT
import reddy_engine.format.J_ARRAY
import reddy_engine.format.J_STRING
import reddy_engine.format.J_NUMBER
import reddy_engine.format.J_BOOLEAN

/**
 * 可持久化的连接配置。
 * 刻意不含密码字段：密码只在宿主凭据存储里，配置只保留引用标识。
 */
public class Profile {
    public var id: String = ""
    public var name: String = ""
    public var group: String = ""
    public var host: String = ""
    public var port: Int64 = 6379
    public var tls: Bool = false
    public var caPem: String = ""
    public var username: String = ""
    public var db: Int64 = 0
    public var topology: String = "standalone"
    public var masterName: String = ""
    public var credentialRef: String = ""
    public var credentialPending: Bool = false
    public var dbAliases = HashMap<String, String>()
    public var updatedAt: Int64 = 0

    public init() {}

    public func hasCredential(): Bool {
        return this.credentialRef.size > 0
    }

    public func readyToConnect(): Bool {
        return !this.credentialPending
    }

    public func describe(): String {
        if (this.topology == "sentinel") {
            return this.host + ":" + this.port.toString() + "/" + this.masterName
        }
        let scheme = if (this.tls) { "rediss" } else { "redis" }
        return scheme + "://" + this.host + ":" + this.port.toString() + "/" + this.db.toString()
    }

    public func isValid(): Bool {
        return this.id.size > 0 && this.host.size > 0 && this.port > 0 && this.port <= 65535
    }
}

public class FolderRec {
    public var id: String = ""
    public var name: String = ""

    public init(id: String, name: String) {
        this.id = id
        this.name = name
    }
}

public class TreeNodeRef {
    public var kind: String = "entry"
    public var id: String = ""
    public var parentId: String = ""

    public init(kind: String, id: String, parentId: String) {
        this.kind = kind
        this.id = id
        this.parentId = parentId
    }
}

public class ParsedProfiles {
    public let profiles = ArrayList<Profile>()
    public let expandedFolders = ArrayList<String>()
    public let folders = ArrayList<FolderRec>()
    public let nodes = ArrayList<TreeNodeRef>()
    public var problem: String = ""

    public init() {}
}

public let UNGROUPED: String = tr("profile.ungrouped")
public let MAX_PROFILE_NAME: Int64 = 80
public let MAX_PROFILE_GROUP: Int64 = 40
public let PROFILE_TOPOLOGIES: Array<String> = ["standalone", "sentinel", "cluster"]

var profileFolderSeq: Int64 = 0

/** 文件夹 id 生成：时间戳 + 递增序号，同秒内也不重号。 */
public func newFolderId(): String {
    profileFolderSeq += 1
    return "f" + (DateTime.now().toUnixTimeStamp().toNanoseconds() / 1000000).toString() + "_" +
        profileFolderSeq.toString()
}

func cutRunes(text: String, maxRunes: Int64): String {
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

/** 显示名默认用地址，用户改名后不会被 host/port 覆盖。 */
public func connectionDisplayName(name: String, host: String, port: Int64): String {
    let trimmed = trimWhitespace(name)
    if (trimmed.size > 0) {
        return cutRunes(trimmed, MAX_PROFILE_NAME)
    }
    return host + ":" + port.toString()
}

/** 分组名统一在这里夹紧；空分组存空串而不是「未分组」字面量。 */
public func connectionGroupName(group: String): String {
    let trimmed = trimWhitespace(group)
    if (trimmed.size == 0) {
        return ""
    }
    return cutRunes(trimmed, MAX_PROFILE_GROUP)
}

/** 分组列表规范化：去空白、去重、夹紧长度，并丢「未分组」字面量。 */
public func normalizeFolders(folders: Array<String>): Array<String> {
    let out = ArrayList<String>()
    for (folder in folders) {
        let name = connectionGroupName(folder)
        if (name.size == 0 || name == UNGROUPED || out.contains(name)) {
            continue
        }
        out.add(name)
    }
    return out.toArray()
}

public func normalizeAliases(raw: HashMap<String, String>): HashMap<String, String> {
    let out = HashMap<String, String>()
    for ((key, value) in raw) {
        if (key.size < 3 || !key.startsWith("db")) {
            continue
        }
        let digits = key[2..key.size]
        var valid = true
        for (r in digits.toRuneArray()) {
            if (r < r'0' || r > r'9') {
                valid = false
                break
            }
        }
        if (!valid || (digits.size > 1 && digits.startsWith("0"))) {
            continue
        }
        let alias = trimWhitespace(value)
        if (alias.size == 0) {
            continue
        }
        out[key] = cutRunes(alias, 24)
    }
    return out
}

// ---------------------------------------------------------------- JSON 读取辅助

func fieldOf(node: JsonNode, name: String): ?JsonNode {
    if (node.kind != J_OBJECT) {
        return None
    }
    var i: Int64 = 0
    while (i < node.keys.size && i < node.children.size) {
        if (node.keys[i] == name) {
            return Some(node.children[i])
        }
        i += 1
    }
    return None
}

func textOfNode(node: ?JsonNode): String {
    match (node) {
        case Some(value) =>
            if (value.kind == J_STRING || value.kind == J_NUMBER || value.kind == J_BOOLEAN) {
                return value.text
            }
            return ""
        case None => return ""
    }
}

func boolOfNode(node: ?JsonNode): Bool {
    match (node) {
        case Some(value) => return value.kind == J_BOOLEAN && value.text == "true"
        case None => return false
    }
}

func intOfNode(node: ?JsonNode, fallback: Int64): Int64 {
    let text = textOfNode(node)
    if (text.size == 0) {
        return fallback
    }
    try {
        return Int64.parse(text)
    } catch (err: Exception) {
        return fallback
    }
}

func aliasesOfNode(node: ?JsonNode): HashMap<String, String> {
    let raw = HashMap<String, String>()
    match (node) {
        case Some(value) =>
            if (value.kind == J_OBJECT) {
                var i: Int64 = 0
                while (i < value.keys.size && i < value.children.size) {
                    raw[value.keys[i]] = value.children[i].text
                    i += 1
                }
            }
        case None => ()
    }
    return normalizeAliases(raw)
}

// ---------------------------------------------------------------- 解析 / 序列化

func toProfile(node: JsonNode): ?Profile {
    let profile = Profile()
    profile.id = textOfNode(fieldOf(node, "id"))
    profile.host = textOfNode(fieldOf(node, "host"))
    profile.port = intOfNode(fieldOf(node, "port"), 0)
    profile.name = connectionDisplayName(textOfNode(fieldOf(node, "name")), profile.host, profile.port)
    profile.group = connectionGroupName(textOfNode(fieldOf(node, "group")))
    profile.tls = boolOfNode(fieldOf(node, "tls"))
    profile.caPem = textOfNode(fieldOf(node, "caPem"))
    profile.username = textOfNode(fieldOf(node, "username"))
    profile.db = intOfNode(fieldOf(node, "db"), 0)
    profile.topology = textOfNode(fieldOf(node, "topology"))
    if (!PROFILE_TOPOLOGIES.contains(profile.topology)) {
        profile.topology = "standalone"
    }
    profile.masterName = textOfNode(fieldOf(node, "masterName"))
    profile.credentialRef = textOfNode(fieldOf(node, "credentialRef"))
    profile.credentialPending = boolOfNode(fieldOf(node, "credentialPending")) &&
        profile.credentialRef.size == 0
    profile.dbAliases = aliasesOfNode(fieldOf(node, "dbAliases"))
    profile.updatedAt = intOfNode(fieldOf(node, "updatedAt"), 0)
    return if (profile.isValid()) { Some(profile) } else { None }
}

func parseFolderRecs(raw: ?JsonNode): ArrayList<FolderRec> {
    let recs = ArrayList<FolderRec>()
    let ids = ArrayList<String>()
    let names = ArrayList<String>()
    match (raw) {
        case Some(node) =>
            if (node.kind != J_ARRAY) {
                return recs
            }
            for (item in node.children) {
                var id = ""
                var name = ""
                if (item.kind == J_STRING) {
                    name = connectionGroupName(item.text)
                    id = newFolderId()
                } else {
                    id = textOfNode(fieldOf(item, "id"))
                    name = connectionGroupName(textOfNode(fieldOf(item, "name")))
                }
                if (name.size == 0 || name == UNGROUPED) {
                    continue
                }
                if (id.size == 0 || ids.contains(id) || names.contains(name)) {
                    if (names.contains(name)) {
                        continue
                    }
                    id = newFolderId()
                }
                recs.add(FolderRec(id, name))
                ids.add(id)
                names.add(name)
            }
        case None => ()
    }
    return recs
}

func nodesContainEntry(nodes: Array<TreeNodeRef>): Bool {
    for (node in nodes) {
        if (node.kind == "entry") {
            return true
        }
    }
    return false
}

/** 解析持久化配置文档；任何异常都退化为空列表并给出问题说明。 */
public func parseProfiles(raw: String): ParsedProfiles {
    let result = ParsedProfiles()
    if (raw.size == 0) {
        return result
    }
    let parsed = parseJson(raw)
    if (!parsed.ok || parsed.node.kind != J_OBJECT) {
        result.problem = tr("profile.badSaved")
        return result
    }
    let doc = parsed.node
    let list = fieldOf(doc, "profiles")
    match (list) {
        case Some(node) =>
            if (node.kind == J_ARRAY) {
                for (item in node.children) {
                    match (toProfile(item)) {
                        case Some(profile) => result.profiles.add(profile)
                        case None => result.problem = tr("profile.partial")
                    }
                }
            }
        case None => ()
    }

    let folderList = parseFolderRecs(fieldOf(doc, "folders"))
    let nameToId = HashMap<String, String>()
    let folderIds = ArrayList<String>()
    for (folder in folderList) {
        nameToId[folder.name] = folder.id
        folderIds.add(folder.id)
        result.folders.add(folder)
    }
    for (profile in result.profiles) {
        let legacy = connectionGroupName(profile.group)
        if (legacy.size > 0 && legacy != UNGROUPED && !nameToId.contains(legacy)) {
            let rec = FolderRec(newFolderId(), legacy)
            result.folders.add(rec)
            nameToId[legacy] = rec.id
            folderIds.add(rec.id)
        }
    }

    let nodes = ArrayList<TreeNodeRef>()
    let nodeIds = ArrayList<String>()
    var rawNodesSize: Int64 = 0
    match (fieldOf(doc, "nodes")) {
        case Some(node) =>
            if (node.kind == J_ARRAY) {
                rawNodesSize = node.children.size
                for (item in node.children) {
                    let kind = if (textOfNode(fieldOf(item, "kind")) == "folder") { "folder" } else { "entry" }
                    let id = textOfNode(fieldOf(item, "id"))
                    let parentId = textOfNode(fieldOf(item, "parentId"))
                    if (id.size == 0 || nodeIds.contains(id)) {
                        continue
                    }
                    if (kind == "folder" && !folderIds.contains(id)) {
                        continue
                    }
                    if (parentId.size > 0 && !folderIds.contains(parentId)) {
                        continue
                    }
                    nodes.add(TreeNodeRef(kind, id, parentId))
                    nodeIds.add(id)
                }
            }
        case None => ()
    }
    if (rawNodesSize == 0 || (!nodesContainEntry(nodes.toArray()) && result.profiles.size > 0)) {
        nodes.clear()
        nodeIds.clear()
        for (profile in result.profiles) {
            let legacy = connectionGroupName(profile.group)
            if (legacy.size > 0 && legacy != UNGROUPED) {
                continue
            }
            nodes.add(TreeNodeRef("entry", profile.id, ""))
            nodeIds.add(profile.id)
        }
        for (folder in result.folders) {
            nodes.add(TreeNodeRef("folder", folder.id, ""))
            nodeIds.add(folder.id)
            for (profile in result.profiles) {
                if (connectionGroupName(profile.group) != folder.name) {
                    continue
                }
                nodes.add(TreeNodeRef("entry", profile.id, folder.id))
                nodeIds.add(profile.id)
            }
        }
    }
    for (node in nodes) {
        result.nodes.add(node)
    }

    var expandedSeen = false
    match (fieldOf(doc, "expandedFolders")) {
        case Some(node) =>
            if (node.kind == J_ARRAY) {
                expandedSeen = node.children.size > 0
                for (item in node.children) {
                    if (item.kind != J_STRING) {
                        continue
                    }
                    let id = item.text
                    if (id.size > 0 && nodeIds.contains(id) && !result.expandedFolders.contains(id)) {
                        result.expandedFolders.add(id)
                    }
                }
            }
        case None => ()
    }
    if (!expandedSeen) {
        match (fieldOf(doc, "expandedGroups")) {
            case Some(node) =>
                if (node.kind == J_ARRAY) {
                    for (item in node.children) {
                        if (item.kind != J_STRING) {
                            continue
                        }
                        match (nameToId.get(item.text)) {
                            case Some(id) =>
                                if (!result.expandedFolders.contains(id)) {
                                    result.expandedFolders.add(id)
                                }
                            case None => ()
                        }
                    }
                }
            case None => ()
        }
    }
    for (profile in result.profiles) {
        profile.group = ""
    }
    return result
}

func escapeProfileJson(text: String): String {
    let builder = StringBuilder()
    for (r in text.toRuneArray()) {
        if (r == r'"') {
            builder.append("\\\"")
        } else if (r == r'\\') {
            builder.append("\\\\")
        } else if (r == r'\n') {
            builder.append("\\n")
        } else if (r == r'\r') {
            builder.append("\\r")
        } else if (r == r'\t') {
            builder.append("\\t")
        } else {
            builder.append(r)
        }
    }
    return builder.toString()
}

func profileJson(profile: Profile): String {
    let aliases = ArrayList<String>()
    for ((key, value) in profile.dbAliases) {
        aliases.add("\"" + escapeProfileJson(key) + "\":\"" + escapeProfileJson(value) + "\"")
    }
    return "{\"id\":\"" + escapeProfileJson(profile.id) +
        "\",\"name\":\"" + escapeProfileJson(profile.name) +
        "\",\"group\":\"\"," +
        "\"host\":\"" + escapeProfileJson(profile.host) +
        "\",\"port\":" + profile.port.toString() +
        ",\"tls\":" + (if (profile.tls) { "true" } else { "false" }) +
        ",\"caPem\":\"" + escapeProfileJson(profile.caPem) +
        "\",\"username\":\"" + escapeProfileJson(profile.username) +
        "\",\"db\":" + profile.db.toString() +
        ",\"topology\":\"" + escapeProfileJson(profile.topology) +
        "\",\"masterName\":\"" + escapeProfileJson(profile.masterName) +
        "\",\"credentialRef\":\"" + escapeProfileJson(profile.credentialRef) +
        "\",\"credentialPending\":" + (if (profile.credentialPending) { "true" } else { "false" }) +
        ",\"updatedAt\":" + profile.updatedAt.toString() +
        ",\"dbAliases\":{" + joinText(aliases.toArray(), ",") + "}}"
}

public func stringifyProfiles(profiles: Array<Profile>, expandedFolders: Array<String>,
    folders: Array<FolderRec>, nodes: Array<TreeNodeRef>): String {
    let profileItems = ArrayList<String>()
    for (profile in profiles) {
        profileItems.add(profileJson(profile))
    }
    let expanded = ArrayList<String>()
    for (id in expandedFolders) {
        expanded.add("\"" + escapeProfileJson(id) + "\"")
    }
    let folderItems = ArrayList<String>()
    for (folder in folders) {
        folderItems.add("{\"id\":\"" + escapeProfileJson(folder.id) + "\",\"name\":\"" +
            escapeProfileJson(folder.name) + "\"}")
    }
    let nodeItems = ArrayList<String>()
    for (node in nodes) {
        nodeItems.add("{\"kind\":\"" + escapeProfileJson(node.kind) + "\",\"id\":\"" +
            escapeProfileJson(node.id) + "\",\"parentId\":\"" + escapeProfileJson(node.parentId) + "\"}")
    }
    return "{\"schemaVersion\":2,\"profiles\":[" + joinText(profileItems.toArray(), ",") +
        "],\"expandedFolders\":[" + joinText(expanded.toArray(), ",") +
        "],\"folders\":[" + joinText(folderItems.toArray(), ",") +
        "],\"nodes\":[" + joinText(nodeItems.toArray(), ",") + "]}"
}
