package reddy_engine

import std.collection.ArrayList
import reddy_engine.i18n.tr
import reddy_engine.i18n.tf
import std.collection.HashMap
import std.convert.Parsable
import reddy_engine.core.trimWhitespace
import reddy_engine.format.parseJson
import reddy_engine.format.JsonNode
import reddy_engine.format.J_ARRAY
import reddy_engine.format.J_OBJECT

/**
 * 连接配置的导出与导入。
 * 导出的是「可公开」配置：地址、库号、拓扑、文件夹结构，外加一个
 * 「原来是否有密码」的布尔标记。凭据本身永远不进来。
 */

public let EXPORT_SCHEMA: String = "reddy.profiles"
public let EXPORT_VERSION: Int64 = 1

public class ImportResult {
    public var ok: Bool = false
    public var reason: String = ""
    public var profiles = ArrayList<Profile>()
    public var folders = ArrayList<FolderRec>()
    public var nodes = ArrayList<TreeNodeRef>()
    public var skipped: Int64 = 0

    public init() {}
}

func transferAliasesJson(profile: Profile): String {
    let parts = ArrayList<String>()
    for ((key, value) in profile.dbAliases) {
        parts.add("\"" + escapeProfileJson(key) + "\":\"" + escapeProfileJson(value) + "\"")
    }
    return "{" + joinText(parts.toArray(), ",") + "}"
}

func transferProfileJson(profile: Profile): String {
    let hasCredential = profile.hasCredential() || profile.credentialPending
    return "{\"id\":\"" + escapeProfileJson(profile.id) +
        "\",\"name\":\"" + escapeProfileJson(profile.name) +
        "\",\"host\":\"" + escapeProfileJson(profile.host) +
        "\",\"port\":" + profile.port.toString() +
        ",\"tls\":" + (if (profile.tls) { "true" } else { "false" }) +
        ",\"username\":\"" + escapeProfileJson(profile.username) +
        "\",\"db\":" + profile.db.toString() +
        ",\"topology\":\"" + escapeProfileJson(profile.topology) +
        "\",\"masterName\":\"" + escapeProfileJson(profile.masterName) +
        "\",\"hasCredential\":" + (if (hasCredential) { "true" } else { "false" }) +
        ",\"dbAliases\":" + transferAliasesJson(profile) + "}"
}

func transferFolderJson(folder: FolderRec): String {
    return "{\"id\":\"" + escapeProfileJson(folder.id) + "\",\"name\":\"" +
        escapeProfileJson(folder.name) + "\"}"
}

func transferNodeJson(node: TreeNodeRef): String {
    return "{\"kind\":\"" + escapeProfileJson(node.kind) + "\",\"id\":\"" +
        escapeProfileJson(node.id) + "\",\"parentId\":\"" + escapeProfileJson(node.parentId) + "\"}"
}

/** 导出为 JSON 文本。调用方负责落盘或写剪贴板。 */
public func exportProfiles(profiles: ArrayList<Profile>, folders: ArrayList<FolderRec>,
    nodes: ArrayList<TreeNodeRef>, appVersion: String, nowMs: Int64): String {
    let profileParts = ArrayList<String>()
    for (profile in profiles) {
        if (!profile.isValid()) {
            continue
        }
        profileParts.add(transferProfileJson(profile))
    }
    let folderParts = ArrayList<String>()
    for (folder in folders) {
        folderParts.add(transferFolderJson(folder))
    }
    let nodeParts = ArrayList<String>()
    for (node in nodes) {
        nodeParts.add(transferNodeJson(node))
    }
    return "{\"schema\":\"" + EXPORT_SCHEMA + "\",\"schemaVersion\":" + EXPORT_VERSION.toString() +
        ",\"exportedAt\":" + nowMs.toString() + ",\"appVersion\":\"" + escapeProfileJson(appVersion) +
        "\",\"profiles\":[" + joinText(profileParts.toArray(), ",") + "],\"folders\":[" +
        joinText(folderParts.toArray(), ",") + "],\"nodes\":[" +
        joinText(nodeParts.toArray(), ",") + "]}"
}

func transferIntOf(node: JsonNode, key: String, fallback: Int64): Int64 {
    match (fieldOf(node, key)) {
        case Some(value) =>
            try {
                return Int64.parse(value.text)
            } catch (err: Exception) {
                return fallback
            }
        case None => return fallback
    }
}

func transferAliases(node: ?JsonNode): HashMap<String, String> {
    let aliases = HashMap<String, String>()
    match (node) {
        case Some(value) =>
            if (value.kind != J_OBJECT) {
                return aliases
            }
            var i: Int64 = 0
            while (i < value.keys.size) {
                aliases[value.keys[i]] = textOfNode(Some(value.children[i]))
                i += 1
            }
        case None => ()
    }
    return aliases
}

func transferToProfile(dto: JsonNode, nowMs: Int64): ?Profile {
    let profile = Profile()
    profile.id = textOfNode(fieldOf(dto, "id"))
    profile.host = textOfNode(fieldOf(dto, "host"))
    profile.port = transferIntOf(dto, "port", 0)
    profile.name = connectionDisplayName(textOfNode(fieldOf(dto, "name")), profile.host, profile.port)
    profile.group = ""
    profile.tls = boolOfNode(fieldOf(dto, "tls"))
    profile.username = textOfNode(fieldOf(dto, "username"))
    profile.db = transferIntOf(dto, "db", 0)
    profile.topology = textOfNode(fieldOf(dto, "topology"))
    if (!PROFILE_TOPOLOGIES.contains(profile.topology)) {
        profile.topology = "standalone"
    }
    profile.masterName = textOfNode(fieldOf(dto, "masterName"))
    profile.credentialRef = ""
    profile.credentialPending = boolOfNode(fieldOf(dto, "hasCredential"))
    let aliases = transferAliases(fieldOf(dto, "dbAliases"))
    let normalized = HashMap<String, String>()
    for ((key, value) in aliases) {
        normalized[key] = value
    }
    profile.dbAliases = normalizeAliases(normalized)
    profile.updatedAt = nowMs
    if (profile.id.size == 0) {
        profile.id = profile.topology + "|" + profile.host + "|" + profile.port.toString() +
            "|" + profile.db.toString() + "|" +
            (if (profile.username.size > 0) { profile.username } else { "-" })
    }
    return if (profile.isValid()) { Some(profile) } else { None }
}

func transferArray(node: ?JsonNode): Array<JsonNode> {
    match (node) {
        case Some(value) =>
            if (value.kind == J_ARRAY) {
                return value.children
            }
            return Array<JsonNode>()
        case None => return Array<JsonNode>()
    }
}

/**
 * 解析导入文本。版本高于当前支持值时整体拒绝：
 * 新版可能带着旧版不认识的字段语义，挑着读会把一份配置读成另一份配置。
 */
public func importProfiles(raw: String, nowMs: Int64): ImportResult {
    let result = ImportResult()
    let trimmed = trimWhitespace(raw)
    if (trimmed.size == 0) {
        result.reason = tr("profile.import.empty")
        return result
    }
    let parsed = parseJson(trimmed)
    if (!parsed.ok || parsed.top != J_OBJECT) {
        result.reason = tr("profile.import.notJson")
        return result
    }
    let doc = parsed.node
    if (textOfNode(fieldOf(doc, "schema")) != EXPORT_SCHEMA) {
        result.reason = tr("profile.import.noSchema")
        return result
    }
    let version = transferIntOf(doc, "schemaVersion", 0)
    if (version <= 0) {
        result.reason = tr("profile.import.noVersion")
        return result
    }
    if (version > EXPORT_VERSION) {
        result.reason = tf("profile.import.versionNew", [version.toString(), EXPORT_VERSION.toString()])
        return result
    }
    for (entry in transferArray(fieldOf(doc, "profiles"))) {
        if (entry.kind != J_OBJECT) {
            result.skipped += 1
            continue
        }
        match (transferToProfile(entry, nowMs)) {
            case Some(profile) => result.profiles.add(profile)
            case None => result.skipped += 1
        }
    }

    let folderIds = ArrayList<String>()
    for (entry in transferArray(fieldOf(doc, "folders"))) {
        if (entry.kind != J_OBJECT) {
            continue
        }
        let name = connectionGroupName(textOfNode(fieldOf(entry, "name")))
        if (name.size == 0) {
            continue
        }
        var id = textOfNode(fieldOf(entry, "id"))
        if (id.size == 0 || folderIds.contains(id)) {
            id = newFolderId()
        }
        result.folders.add(FolderRec(id, name))
        folderIds.add(id)
    }

    let profileIds = ArrayList<String>()
    for (profile in result.profiles) {
        profileIds.add(profile.id)
    }
    let seen = ArrayList<String>()
    for (entry in transferArray(fieldOf(doc, "nodes"))) {
        if (entry.kind != J_OBJECT) {
            continue
        }
        let kind = if (textOfNode(fieldOf(entry, "kind")) == "folder") { "folder" } else { "entry" }
        let id = textOfNode(fieldOf(entry, "id"))
        let parentId = textOfNode(fieldOf(entry, "parentId"))
        if (id.size == 0 || seen.contains(id)) {
            continue
        }
        if (kind == "folder") {
            if (!folderIds.contains(id)) {
                continue
            }
        } else if (!profileIds.contains(id)) {
            continue
        }
        if (parentId.size > 0 && !folderIds.contains(parentId)) {
            continue
        }
        result.nodes.add(TreeNodeRef(kind, id, parentId))
        seen.add(id)
    }
    for (id in profileIds) {
        if (seen.contains(id)) {
            continue
        }
        result.nodes.add(TreeNodeRef("entry", id, ""))
        seen.add(id)
    }
    result.ok = true
    return result
}

/** 导出条数摘要，供界面提示使用。 */
public func exportSummary(profileCount: Int64, folderCount: Int64): String {
    return tf("profile.import.summary", [profileCount.toString(), folderCount.toString()])
}
