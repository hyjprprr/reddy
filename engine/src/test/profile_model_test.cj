package reddy_engine.test

import reddy_engine.*
import reddy_engine.i18n.tr
import reddy_engine.i18n.tf
import std.collection.ArrayList
import std.collection.HashMap
import std.unittest.*
import std.unittest.testmacro.*

func makeProfile(id: String, name: String, host: String, port: Int64): Profile {
    let profile = Profile()
    profile.id = id
    profile.name = name
    profile.host = host
    profile.port = port
    profile.updatedAt = 1
    return profile
}

@Test
func testProfileBasicsAndNormalization(): Unit {
    let profile = makeProfile("1", "", "10.0.1.1", 6379)
    @Expect(connectionDisplayName(profile.name, profile.host, profile.port), "10.0.1.1:6379")
    profile.name = "生产缓存"
    @Expect(connectionDisplayName(profile.name, profile.host, profile.port), "生产缓存")
    profile.topology = "unknown"
    @Expect(profile.isValid(), true)
    let folders = normalizeFolders([" 华东 ", tr("profile.ungrouped"), "华东", ""])
    @Expect(folders.size, 1)
    @Expect(folders[0], "华东")
    @Expect(connectionGroupName("  "), "")
    let aliases = HashMap<String, String>()
    aliases["db2"] = " 会话缓存 "
    aliases["db01"] = "坏"
    aliases["0"] = "坏"
    let normalized = normalizeAliases(aliases)
    @Expect(normalized.size, 1)
    @Expect(normalized["db2"], "会话缓存")
}

@Test
func testProfileRoundTrip(): Unit {
    let profile = makeProfile("1", "生产缓存", "10.0.1.1", 6379)
    profile.tls = true
    profile.caPem = "PEM"
    profile.username = "app"
    profile.db = 3
    profile.topology = "sentinel"
    profile.masterName = "mymaster"
    profile.credentialRef = "cred-1"
    profile.dbAliases["db2"] = "会话缓存"
    let folders: Array<FolderRec> = [FolderRec("fa", "华东")]
    let nodes: Array<TreeNodeRef> = [
        TreeNodeRef("folder", "fa", ""),
        TreeNodeRef("entry", "1", "fa")
    ]
    let doc = stringifyProfiles([profile], ["fa"], folders, nodes)
    let parsed = parseProfiles(doc)
    @Expect(parsed.problem, "")
    @Expect(parsed.profiles.size, 1)
    @Expect(parsed.profiles[0].host, "10.0.1.1")
    @Expect(parsed.profiles[0].tls, true)
    @Expect(parsed.profiles[0].topology, "sentinel")
    @Expect(parsed.profiles[0].masterName, "mymaster")
    @Expect(parsed.profiles[0].credentialRef, "cred-1")
    @Expect(parsed.profiles[0].dbAliases["db2"], "会话缓存")
    @Expect(parsed.folders.size, 1)
    @Expect(parsed.nodes.size, 2)
    @Expect(parsed.expandedFolders.size, 1)
    @Expect(parsed.profiles[0].group, "")
}

@Test
func testProfileLegacyMigration(): Unit {
    let legacy = "{\"schemaVersion\":1,\"profiles\":[" +
        "{\"id\":\"1\",\"name\":\"生产缓存\",\"host\":\"10.0.1.1\",\"port\":6379,\"group\":\"华东\"}," +
        "{\"id\":\"2\",\"host\":\"10.0.1.2\",\"port\":6380,\"group\":\"华东\"}," +
        "{\"id\":\"3\",\"host\":\"127.0.0.1\",\"port\":6379}" +
        "],\"folders\":[\"华东\",\"空分组\"],\"expandedGroups\":[\"华东\"]}"
    let parsed = parseProfiles(legacy)
    @Expect(parsed.profiles.size, 3)
    @Expect(parsed.folders.size, 2)
    @Expect(parsed.nodes.size, 5)
    @Expect(parsed.expandedFolders.size, 1)
    @Expect(parsed.profiles[0].group, "")
    var topEntries: Int64 = 0
    var eastEntries: Int64 = 0
    var eastFolderId = ""
    for (folder in parsed.folders) {
        if (folder.name == "华东") {
            eastFolderId = folder.id
        }
    }
    for (node in parsed.nodes) {
        if (node.kind == "entry" && node.parentId.size == 0) {
            topEntries += 1
        }
        if (node.kind == "entry" && node.parentId == eastFolderId) {
            eastEntries += 1
        }
    }
    @Expect(topEntries, 1)
    @Expect(eastEntries, 2)
}

@Test
func testProfileCorruptionAndInvalidRows(): Unit {
    let broken = parseProfiles("not-json")
    @Expect(broken.profiles.size, 0)
    @Expect(broken.problem.size > 0, true)
    let partial = parseProfiles("{\"profiles\":[{\"id\":\"1\",\"host\":\"h\",\"port\":1}," +
        "{\"id\":\"\",\"host\":\"\",\"port\":0}]}")
    @Expect(partial.profiles.size, 1)
    @Expect(partial.profiles[0].name, "h:1")
    @Expect(partial.problem.contains("跳过"), true)
    @Expect(parseProfiles("").profiles.size, 0)
}

@Test
func testProfileFolderDedupeAndBadNodes(): Unit {
    let doc = "{\"schemaVersion\":2,\"profiles\":[{\"id\":\"1\",\"host\":\"h\",\"port\":1}]," +
        "\"folders\":[{\"id\":\"fa\",\"name\":\"华东\"},{\"id\":\"fa\",\"name\":\"重复\"}," +
        "{\"id\":\"fb\",\"name\":\"\"}]," +
        "\"nodes\":[{\"kind\":\"folder\",\"id\":\"fa\",\"parentId\":\"\"}," +
        "{\"kind\":\"entry\",\"id\":\"1\",\"parentId\":\"fa\"}," +
        "{\"kind\":\"entry\",\"id\":\"1\",\"parentId\":\"fa\"}," +
        "{\"kind\":\"folder\",\"id\":\"ghost\",\"parentId\":\"\"}," +
        "{\"kind\":\"entry\",\"id\":\"2\",\"parentId\":\"missing\"}]}"
    let parsed = parseProfiles(doc)
    // 重号文件夹补新 id 后保留（名字不重复），空名/幽灵节点被丢弃
    @Expect(parsed.folders.size, 2)
    @Expect(parsed.nodes.size, 2)
}
