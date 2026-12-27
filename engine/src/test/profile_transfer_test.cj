package reddy_engine.test

import reddy_engine.*
import std.collection.ArrayList
import std.collection.HashMap
import std.unittest.*
import std.unittest.testmacro.*

func transferProfile(id: String, host: String, hasCred: Bool, pending: Bool): Profile {
    let profile = Profile()
    profile.id = id
    profile.name = "生产"
    profile.host = host
    profile.port = 6379
    profile.credentialRef = if (hasCred) { "cred-" + id } else { "" }
    profile.credentialPending = pending
    profile.updatedAt = 1
    return profile
}

@Test
func testExportOmitsCredentialAndKeepsFlag(): Unit {
    let profiles = ArrayList<Profile>()
    profiles.add(transferProfile("1", "10.0.1.1", true, false))
    profiles.add(transferProfile("2", "10.0.1.2", false, false))
    let folders: ArrayList<FolderRec> = ArrayList<FolderRec>()
    folders.add(FolderRec("f1", "生产"))
    let nodes: ArrayList<TreeNodeRef> = ArrayList<TreeNodeRef>()
    nodes.add(TreeNodeRef("folder", "f1", ""))
    nodes.add(TreeNodeRef("entry", "1", "f1"))
    nodes.add(TreeNodeRef("entry", "2", ""))
    let exported = exportProfiles(profiles, folders, nodes, "1.0.0", 1764858000000)
    @Expect(exported.contains("credentialRef"), false)
    @Expect(exported.contains("cred-1"), false)
    @Expect(exported.contains("password"), false)
    @Expect(exported.contains("\"hasCredential\":true"), true)
    @Expect(exported.contains("\"name\":\"生产\""), true)
    @Expect(exported.contains("\"parentId\":\"f1\""), true)
    @Expect(exported.contains("\"appVersion\":\"1.0.0\""), true)
}

@Test
func testImportMarksPendingAndNeedsPassword(): Unit {
    let profiles = ArrayList<Profile>()
    profiles.add(transferProfile("1", "10.0.1.1", true, false))
    profiles.add(transferProfile("2", "10.0.1.2", false, false))
    let folders: ArrayList<FolderRec> = ArrayList<FolderRec>()
    folders.add(FolderRec("f1", "生产"))
    let nodes: ArrayList<TreeNodeRef> = ArrayList<TreeNodeRef>()
    nodes.add(TreeNodeRef("folder", "f1", ""))
    nodes.add(TreeNodeRef("entry", "1", "f1"))
    let exported = exportProfiles(profiles, folders, nodes, "1.0.0", 1)
    let imported = importProfiles(exported, 2)
    @Expect(imported.ok, true)
    @Expect(imported.profiles.size, 2)
    @Expect(imported.profiles[0].credentialRef, "")
    @Expect(imported.profiles[0].credentialPending, true)
    @Expect(imported.profiles[0].readyToConnect(), false)
    @Expect(imported.profiles[1].credentialPending, false)
    @Expect(imported.profiles[1].readyToConnect(), true)
    @Expect(imported.folders.size, 1)
    @Expect(imported.nodes.size, 3)
    @Expect(imported.profiles[0].updatedAt, 2)
    let roundTrip = importProfiles(exportProfiles(imported.profiles, imported.folders,
        imported.nodes, "1.0.0", 3), 4)
    @Expect(roundTrip.profiles[0].credentialPending, true)
    @Expect(roundTrip.profiles[0].credentialRef, "")
}

@Test
func testImportRejectsBadDocuments(): Unit {
    let empty = importProfiles("   ", 1)
    @Expect(empty.ok, false)
    @Expect(empty.reason.contains("为空"), true)
    let broken = importProfiles("not json", 1)
    @Expect(broken.ok, false)
    @Expect(broken.reason.contains("JSON"), true)
    let wrong = importProfiles("{\"schema\":\"other\",\"schemaVersion\":1}", 1)
    @Expect(wrong.ok, false)
    @Expect(wrong.reason.contains("schema"), true)
    let noVersion = importProfiles("{\"schema\":\"reddy.profiles\"}", 1)
    @Expect(noVersion.ok, false)
    @Expect(noVersion.reason.contains("版本"), true)
    let future = importProfiles("{\"schema\":\"reddy.profiles\",\"schemaVersion\":9}", 1)
    @Expect(future.ok, false)
    @Expect(future.reason.contains("v9"), true)
}

@Test
func testImportSkipsBadRowsAndRebuildsTree(): Unit {
    let raw = "{\"schema\":\"reddy.profiles\",\"schemaVersion\":1,\"profiles\":[" +
        "{\"id\":\"1\",\"host\":\"h\",\"port\":6379}," +
        "{\"id\":\"2\",\"host\":\"\",\"port\":0}," +
        "{\"id\":\"3\",\"host\":\"h3\",\"port\":6380,\"topology\":\"weird\"," +
        "\"hasCredential\":true,\"dbAliases\":{\"db01\":\"坏\",\"db2\":\" 会话 \"}}]," +
        "\"folders\":[{\"id\":\"f1\",\"name\":\"生产\"},{\"id\":\"f1\",\"name\":\"生产\"}," +
        "{\"id\":\"\",\"name\":\"\"}]," +
        "\"nodes\":[{\"kind\":\"folder\",\"id\":\"f1\",\"parentId\":\"\"}," +
        "{\"kind\":\"entry\",\"id\":\"1\",\"parentId\":\"f1\"}," +
        "{\"kind\":\"entry\",\"id\":\"1\",\"parentId\":\"f1\"}," +
        "{\"kind\":\"entry\",\"id\":\"3\",\"parentId\":\"missing\"}," +
        "{\"kind\":\"folder\",\"id\":\"ghost\",\"parentId\":\"\"}]}"
    let result = importProfiles(raw, 1)
    @Expect(result.ok, true)
    @Expect(result.profiles.size, 2)
    @Expect(result.skipped, 1)
    // 与 ArkTS 一致：重号文件夹补新 id 后保留
    @Expect(result.folders.size, 2)
    @Expect(result.profiles[1].topology, "standalone")
    @Expect(result.profiles[1].dbAliases.size, 1)
    @Expect(result.profiles[1].dbAliases["db2"], "会话")
    var topLevel = 0
    for (node in result.nodes) {
        if (node.id == "3" && node.parentId.size == 0) {
            topLevel += 1
        }
    }
    @Expect(topLevel, 1)
    @Expect(result.nodes.size, 3)
    @Expect(exportSummary(2, 1), "2 条连接 / 1 个文件夹")
}
