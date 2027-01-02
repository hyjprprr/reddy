package ohos_app_cangjie_entry

import std.collection.ArrayList
import reddy_engine.i18n.{tr, tf}
import std.convert.*
import kit.AbilityKit.UIAbilityContext
import ohos.data.preferences.*
import ohos.file.fs.{FileIo, OpenMode}
import reddy_engine.{FOLDER_PATH_SEP, FolderRec, Profile, TreeNodeRef, folderPathLeaf, folderPathParent, folderPathsNormalized, parseProfiles, stringifyProfiles}

/*
 * 连接档案持久化。
 *
 * 目标格式与 ArkTS 版一致：`redis_easy_connections / profiles.v1`（JSON 文档）。
 * 若首次读取时还没有 v1，就把旧的 `reddy_ui / conn.profiles`（0x1F 分隔）只读迁移一次，
 * 写入 v1 后保留旧键，便于回滚。
 */
let V1_STORE_NAME: String = "redis_easy_connections"
let V1_KEY: String = "profiles.v1"

let LEGACY_STORE_NAME: String = "reddy_ui"
let LEGACY_KEY: String = "conn.profiles"
let LEGACY_FIELD_SEP: String = "\u{1F}"

var appContext: ?UIAbilityContext = None

func setAppContext(ctx: UIAbilityContext): Unit {
    appContext = Some(ctx)
}

func parseCount(text: String): Int64 {
    try {
        return Int64.parse(text.trimAscii())
    } catch (err: Exception) {
        return 0
    }
}

func escapeField(text: String): String {
    return text.replace(LEGACY_FIELD_SEP, " ").replace("\n", " ")
}

func encodeLegacyProfiles(profiles: ArrayList<ConnProfile>): String {
    var out = ""
    for (p in profiles) {
        let line = "${escapeField(p.name)}${LEGACY_FIELD_SEP}${escapeField(p.host)}${LEGACY_FIELD_SEP}${p.port}${LEGACY_FIELD_SEP}${p.db}"
        if (out.size > 0) {
            out = out + "\n"
        }
        out = out + line
    }
    return out
}

func decodeLegacyProfiles(raw: String): ArrayList<ConnProfile> {
    let list = ArrayList<ConnProfile>()
    for (line in raw.split("\n")) {
        if (line.size == 0) {
            continue
        }
        let parts = line.split(LEGACY_FIELD_SEP)
        if (parts.size < 4) {
            continue
        }
        let port = parsePortText(parts[2])
        if (port == 0) {
            continue
        }
        let db = parseCount(parts[3])
        list.add(ConnProfile(parts[0], parts[1], port, db, ""))
    }
    return list
}

/** 最近一次读偏好文件时抛出的异常；空串表示正常。 */
var lastPreferenceProblem: String = ""

func readPreference(store: String, key: String): String {
    lastPreferenceProblem = ""
    match (appContext) {
        case Some(ctx) =>
            try {
                let prefs = Preferences.getPreferences(ctx, store)
                let value = prefs.get(key, StringData(""))
                match (value) {
                    case StringData(raw) => return raw
                    case _ => return ""
                }
            } catch (err: Exception) {
                // 文件被截断/写坏时 Preferences 在打开阶段就会抛错；不能吞掉，
                // 否则界面只会看到「连接凭空消失」而没有任何解释。
                lastPreferenceProblem = tf("ui.store.readFailed", [store, err.message])
                return ""
            }
        case None => return ""
    }
}

/** 偏好框架把坏文件改名成 `<store>.broken`；只有「正式文件缺失 + 备份存在」才说明是降级启动。 */
func brokenStoreBackup(store: String): String {
    match (appContext) {
        case Some(ctx) =>
            let base = ctx.filesDir + "/../preferences/" + store
            try {
                if (!FileIo.access(base) && FileIo.access(base + ".broken")) {
                    return tf("ui.store.brokenBackup", [store])
                }
            } catch (err: Exception) {
                return ""
            }
            return ""
        case None => return ""
    }
}

func writePreference(store: String, key: String, value: String): Unit {
    match (appContext) {
        case Some(ctx) =>
            try {
                let prefs = Preferences.getPreferences(ctx, store)
                prefs.put(key, StringData(value))
                prefs.flush()
            } catch (err: Exception) {
                ()
            }
        case None => ()
    }
}

func profileToConn(profile: Profile): ConnProfile {
    var port: UInt16 = 0
    if (profile.port > 0 && profile.port <= 65535) {
        port = UInt16(profile.port)
    }
    let topo = if (profile.topology.size > 0) { profile.topology } else { "standalone" }
    return ConnProfile(profile.name, profile.host, port, profile.db, "", group: profile.group,
        topology: topo, tlsEnabled: profile.tls, masterName: profile.masterName, caPem: profile.caPem,
        credentialPending: profile.credentialPending)
}

func profileNodeId(conn: ConnProfile): String {
    return "p:" + conn.name + "|" + conn.host + ":" + conn.port.toString() + ":" + conn.db.toString()
}

func connToProfile(conn: ConnProfile): Profile {
    let profile = Profile()
    profile.id = profileNodeId(conn)
    profile.name = conn.name
    profile.host = conn.host
    profile.port = Int64(conn.port)
    profile.db = conn.db
    profile.topology = if (conn.topology.size > 0) { conn.topology } else { "standalone" }
    profile.tls = conn.tlsEnabled
    profile.masterName = conn.masterName
    profile.caPem = conn.caPem
    profile.group = conn.group
    profile.credentialPending = conn.credentialPending
    return profile
}

func folderNodeId(name: String): String {
    return "f:" + name
}

func folderNameById(folders: ArrayList<FolderRec>, id: String): String {
    for (folder in folders) {
        if (folder.id == id) {
            return folder.name
        }
    }
    return ""
}

func folderParentNodeId(nodes: ArrayList<TreeNodeRef>, id: String): String {
    for (node in nodes) {
        if (node.kind == "folder" && node.id == id) {
            return node.parentId
        }
    }
    return ""
}

/** 由 nodes 的父链还原「父 / 子」路径；兼容旧数据里 folder.name 本身就是路径。 */
func folderPathById(folders: ArrayList<FolderRec>, nodes: ArrayList<TreeNodeRef>, id: String): String {
    let names = ArrayList<String>()
    var current = id
    let seen = ArrayList<String>()
    while (current.size > 0 && !seen.contains(current)) {
        seen.add(current)
        let name = folderNameById(folders, current)
        if (name.size == 0) {
            break
        }
        names.add(name)
        current = folderParentNodeId(nodes, current)
    }
    if (names.size == 0) {
        return ""
    }
    let builder = StringBuilder()
    var first = true
    var i = names.size - 1
    while (i >= 0) {
        if (!first) {
            builder.append(FOLDER_PATH_SEP)
        }
        builder.append(names[i])
        first = false
        i -= 1
    }
    return builder.toString()
}

func profilesFromRawV1(raw: String): ArrayList<ConnProfile> {
    let list = ArrayList<ConnProfile>()
    if (raw.trimAscii().size == 0) {
        return list
    }
    let parsed = parseProfiles(raw)
    for (profile in parsed.profiles) {
        if (profile.isValid()) {
            let conn = profileToConn(profile)
            // schema v2 的 folder 归属在 nodes 里；映射回 ConnProfile.group。
            for (node in parsed.nodes) {
                if (node.kind == "entry" && node.id == profile.id && node.parentId.size > 0) {
                    let path = folderPathById(parsed.folders, parsed.nodes, node.parentId)
                    if (path.size > 0) {
                        conn.group = path
                    }
                }
            }
            list.add(conn)
        }
    }
    return list
}

func persistV1(profiles: ArrayList<ConnProfile>): Unit {
    let items = ArrayList<Profile>()
    for (conn in profiles) {
        items.add(connToProfile(conn))
    }
    let folderPaths = folderPathsNormalized(loadFolders())
    let folders = ArrayList<FolderRec>()
    let nodes = ArrayList<TreeNodeRef>()
    for (path in folderPaths) {
        let parent = folderPathParent(path)
        let parentId = if (parent.size > 0) { folderNodeId(parent) } else { "" }
        folders.add(FolderRec(folderNodeId(path), folderPathLeaf(path)))
        nodes.add(TreeNodeRef("folder", folderNodeId(path), parentId))
    }
    for (conn in profiles) {
        var parentId = ""
        for (path in folderPaths) {
            if (conn.group == path) {
                parentId = folderNodeId(path)
            }
        }
        nodes.add(TreeNodeRef("entry", profileNodeId(conn), parentId))
    }
    let json = stringifyProfiles(items.toArray(), ArrayList<String>().toArray(), folders.toArray(), nodes.toArray())
    writePreference(V1_STORE_NAME, V1_KEY, json)
}

/** 最近一次加载 profiles.v1 时发现的问题；空串表示正常。 */
var lastProfileProblem: String = ""

/** 档案唯一键：同名 + 同地址 + 同库视为同一份（复制品靠不同名称保留）。 */
func profileIdentity(profile: ConnProfile): String {
    return profile.name + "\u{1F}" + profile.host + ":" + profile.port.toString() + ":" + profile.db.toString()
}

/** 清理旧版本遗留的完全同名同址重复档案，避免列表重复行/hidden 行随状态变化冒出。 */
func dedupeProfiles(profiles: ArrayList<ConnProfile>): ArrayList<ConnProfile> {
    let next = ArrayList<ConnProfile>()
    let seen = ArrayList<String>()
    for (profile in profiles) {
        let id = profileIdentity(profile)
        var exists = false
        for (item in seen) {
            if (item == id) {
                exists = true
                break
            }
        }
        if (!exists) {
            seen.add(id)
            next.add(profile)
        }
    }
    return next
}

func loadProfiles(): ArrayList<ConnProfile> {
    lastProfileProblem = ""
    let rawV1 = readPreference(V1_STORE_NAME, V1_KEY)
    let v1 = profilesFromRawV1(rawV1)
    if (v1.size > 0) {
        return dedupeProfiles(v1)
    }
    if (rawV1.trimAscii().size > 0) {
        let parsed = parseProfiles(rawV1)
        if (parsed.problem.size > 0) {
            lastProfileProblem = parsed.problem
        }
    } else if (lastPreferenceProblem.size > 0) {
        lastProfileProblem = lastPreferenceProblem
    } else {
        let broken = brokenStoreBackup(V1_STORE_NAME)
        if (broken.size > 0) {
            lastProfileProblem = broken
        }
    }
    // 迁移旧格式：只读 legacy，写入 v1，旧键保留。
    let legacy = dedupeProfiles(decodeLegacyProfiles(readPreference(LEGACY_STORE_NAME, LEGACY_KEY)))
    if (legacy.size > 0) {
        persistV1(legacy)
        return legacy
    }
    return defaultProfiles()
}

func saveProfiles(profiles: ArrayList<ConnProfile>): Unit {
    persistV1(dedupeProfiles(profiles))
}

let EXPORT_FILE: String = "/reddy-profiles-export.json"

/** 把当前 profiles.v1 文档导出到应用 files 目录，返回路径或 ERR。 */
func exportProfilesToFile(): String {
    match (appContext) {
        case Some(ctx) =>
            let raw = readPreference(V1_STORE_NAME, V1_KEY)
            let path = ctx.filesDir + EXPORT_FILE
            try {
                let file = FileIo.open(path, mode: OpenMode.CREATE | OpenMode.READ_WRITE | OpenMode.TRUNC)
                FileIo.write(file.fd, raw)
                FileIo.close(file)
                return path
            } catch (err: Exception) {
                return "ERR " + err.message
            }
        case None => return "ERR " + tr("ui.store.noContext")
    }
}

/** 从应用 files 目录的导出文件导入 profiles.v1（覆盖写入）。 */
func importProfilesFromFile(): String {
    match (appContext) {
        case Some(ctx) =>
            let path = ctx.filesDir + EXPORT_FILE
            try {
                if (!FileIo.access(path)) {
                    return "ERR " + tr("ui.store.exportNotFound")
                }
                let raw = FileIo.readText(path)
                if (raw.trimAscii().size == 0) {
                    return "ERR " + tr("ui.store.exportEmpty")
                }
                let parsed = parseProfiles(raw)
                if (parsed.profiles.size == 0) {
                    let reason = if (parsed.problem.size > 0) { parsed.problem } else { tr("ui.store.noImportable") }
                    return "ERR " + reason
                }
                writePreference(V1_STORE_NAME, V1_KEY, raw)
                return "OK " + path
            } catch (err: Exception) {
                return "ERR " + err.message
            }
        case None => return "ERR " + tr("ui.store.noContext")
    }
}

let FOLDERS_KEY: String = "conn.folders"
// 偏好文件是 XML，不能用 0x1F 等控制字符作分隔符（会导致整份偏好损坏）。
let LIST_SEP: String = "\n"

func loadFolders(): ArrayList<String> {
    let folders = ArrayList<String>()
    let raw = readPreference(V1_STORE_NAME, FOLDERS_KEY).replace(LEGACY_FIELD_SEP, LIST_SEP)
    for (part in raw.split(LIST_SEP)) {
        if (part.size > 0) {
            folders.add(part)
        }
    }
    return folderPathsNormalized(folders)
}

func saveFolders(folders: ArrayList<String>): Unit {
    var text = ""
    for (folder in folders) {
        if (text.size > 0) {
            text = text + LIST_SEP
        }
        text = text + escapeField(folder)
    }
    writePreference(V1_STORE_NAME, FOLDERS_KEY, text)
}

let COLLAPSED_KEY: String = "conn.collapsed"

func loadCollapsed(): ArrayList<String> {
    let items = ArrayList<String>()
    let raw = readPreference(V1_STORE_NAME, COLLAPSED_KEY).replace(LEGACY_FIELD_SEP, LIST_SEP)
    for (part in raw.split(LIST_SEP)) {
        if (part.size > 0) {
            items.add(part)
        }
    }
    return items
}

func saveCollapsed(items: ArrayList<String>): Unit {
    var text = ""
    for (item in items) {
        if (text.size > 0) {
            text = text + LIST_SEP
        }
        text = text + escapeField(item)
    }
    writePreference(V1_STORE_NAME, COLLAPSED_KEY, text)
}

func upsertProfile(profiles: ArrayList<ConnProfile>, profile: ConnProfile): ArrayList<ConnProfile> {
    // 名称优先匹配（同名同址才算同一个）；无名称时按地址只替换第一个，
    // 否则会把同址的复制品一并替换/合并成空名对象。
    let next = ArrayList<ConnProfile>()
    var replaced = false
    for (p in profiles) {
        let sameKey = if (profile.name.size > 0) {
            p.name == profile.name && p.host == profile.host && p.port == profile.port && p.db == profile.db
        } else {
            p.host == profile.host && p.port == profile.port && p.db == profile.db
        }
        if (!replaced && sameKey) {
            next.add(profile)
            replaced = true
        } else {
            next.add(p)
        }
    }
    if (!replaced) {
        next.add(profile)
    }
    return next
}

func removeProfile(profiles: ArrayList<ConnProfile>, target: ConnProfile): ArrayList<ConnProfile> {
    // 只删「相同名称 + 相同地址」的第一个，避免把仅名称不同的复制品一并删掉。
    let next = ArrayList<ConnProfile>()
    var removed = false
    for (p in profiles) {
        if (!removed && p.host == target.host && p.port == target.port && p.db == target.db && p.name == target.name) {
            removed = true
            continue
        }
        next.add(p)
    }
    return next
}
