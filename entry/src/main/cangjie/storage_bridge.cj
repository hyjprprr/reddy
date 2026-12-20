package ohos_app_cangjie_entry

import std.collection.ArrayList
import std.convert.Parsable
import reddy_engine.*
import reddy_engine.format.joinStrings
import ohos.ark_interop.JSCallInfo
import ohos.ark_interop.JSContext
import ohos.ark_interop.JSValue

/**
 * 宿主存储与设置的桥出口。
 *
 * 设置解析/迁移/三层取值/写入校验、连接配置迁移与导入导出规则都在
 * reddy_engine 中实现；这里只做参数还原与 JSON 编码。
 */

// ---------------------------------------------------------------- 设置模型

func settingsSessionFromFlat(flat: Array<String>): ArrayList<SettingValue> {
    let session = ArrayList<SettingValue>()
    var i: Int64 = 0
    while (i + 1 < flat.size) {
        session.add(SettingValue(flat[i], flat[i + 1]))
        i += 2
    }
    return session
}

func settingsSessionJson(session: ArrayList<SettingValue>): String {
    let items = ArrayList<String>()
    for (item in session) {
        items.add("{\"key\":\"" + escapeBridgeJson(item.key) +
            "\",\"value\":\"" + escapeBridgeJson(item.value) + "\"}")
    }
    return "[" + joinStrings(items.toArray(), ",") + "]"
}

func settingsDocJson(doc: SettingsDocument): String {
    return serializeSettings(doc)
}

func cjSettingsDefsImpl(runtime: JSContext, _: JSCallInfo): JSValue {
    let items = ArrayList<String>()
    for (def in settingDefs()) {
        items.add("{\"key\":\"" + escapeBridgeJson(def.key) +
            "\",\"scope\":\"" + escapeBridgeJson(def.scope) +
            "\",\"def\":\"" + escapeBridgeJson(def.def) +
            "\",\"allowed\":" + stringArrayJson(def.allowed) + "}")
    }
    return runtime.string("[" + joinStrings(items.toArray(), ",") + "]").toJSValue()
}

func cjSettingsEmptyImpl(runtime: JSContext, _: JSCallInfo): JSValue {
    return runtime.string(settingsDocJson(emptySettingsDocument())).toJSValue()
}

func cjSettingsDefaultImpl(runtime: JSContext, callInfo: JSCallInfo): JSValue {
    return runtime.string(settingsDefaultValue(callInfo[0].toString())).toJSValue()
}

func cjSettingsParseImpl(runtime: JSContext, callInfo: JSCallInfo): JSValue {
    let parsed = parseSettingsDocument(callInfo[0].toString())
    return runtime.string("{\"doc\":" + settingsDocJson(parsed.doc) +
        ",\"damaged\":" + booleans(parsed.damaged) + "}").toJSValue()
}

func cjSettingsMigrateImpl(runtime: JSContext, callInfo: JSCallInfo): JSValue {
    let parsed = parseSettingsDocument(callInfo[0].toString())
    if (parsed.damaged) {
        return runtime.string(settingsDocJson(emptySettingsDocument())).toJSValue()
    }
    return runtime.string(settingsDocJson(parsed.doc)).toJSValue()
}

func cjSettingsResolveImpl(runtime: JSContext, callInfo: JSCallInfo): JSValue {
    let parsed = parseSettingsDocument(callInfo[0].toString())
    let session = settingsSessionFromFlat(readStringArray(callInfo[3]))
    return runtime.string(resolveSettingValue(parsed.doc, callInfo[1].toString(),
        callInfo[2].toString(), session)).toJSValue()
}

func cjSettingsFollowsImpl(runtime: JSContext, callInfo: JSCallInfo): JSValue {
    let parsed = parseSettingsDocument(callInfo[0].toString())
    return runtime.boolean(followsApp(parsed.doc, callInfo[1].toString(),
        callInfo[2].toString())).toJSValue()
}

func cjSettingsValidateImpl(runtime: JSContext, callInfo: JSCallInfo): JSValue {
    let parsed = parseSettingsDocument(callInfo[0].toString())
    let session = settingsSessionFromFlat(readStringArray(callInfo[4]))
    let outcome = validateSetting(parsed.doc, callInfo[1].toString(), callInfo[2].toString(),
        callInfo[3].toString(), session)
    return runtime.string("{\"ok\":" + booleans(outcome.ok) +
        ",\"reason\":\"" + escapeBridgeJson(outcome.reason) +
        "\",\"value\":\"" + escapeBridgeJson(outcome.value) + "\"}").toJSValue()
}

func cjSettingsApplyImpl(runtime: JSContext, callInfo: JSCallInfo): JSValue {
    let parsed = parseSettingsDocument(callInfo[0].toString())
    let session = settingsSessionFromFlat(readStringArray(callInfo[4]))
    let applied = applySettingUpdate(parsed.doc, callInfo[1].toString(), callInfo[2].toString(),
        callInfo[3].toString(), session)
    return runtime.string("{\"applied\":" + booleans(applied) +
        ",\"doc\":" + settingsDocJson(parsed.doc) +
        ",\"session\":" + settingsSessionJson(session) + "}").toJSValue()
}

func cjSettingsClearOverrideImpl(runtime: JSContext, callInfo: JSCallInfo): JSValue {
    let parsed = parseSettingsDocument(callInfo[0].toString())
    clearSettingOverride(parsed.doc, callInfo[1].toString(), callInfo[2].toString())
    return runtime.string(settingsDocJson(parsed.doc)).toJSValue()
}

func cjSettingsResetGroupImpl(runtime: JSContext, callInfo: JSCallInfo): JSValue {
    let parsed = parseSettingsDocument(callInfo[0].toString())
    resetSettingGroup(parsed.doc, readStringArray(callInfo[1]))
    return runtime.string(settingsDocJson(parsed.doc)).toJSValue()
}

func cjSettingsKeysImpl(runtime: JSContext, callInfo: JSCallInfo): JSValue {
    let group = callInfo[0].toString()
    let keys = if (group == "limit") { limitKeys() } else { appearanceKeys() }
    return runtime.string(stringArrayJson(keys)).toJSValue()
}

// ---------------------------------------------------------------- 连接配置

func profileJson(profile: Profile): String {
    let aliases = ArrayList<String>()
    for ((key, value) in profile.dbAliases) {
        aliases.add("\"" + escapeBridgeJson(key) + "\":\"" + escapeBridgeJson(value) + "\"")
    }
    return "{\"id\":\"" + escapeBridgeJson(profile.id) +
        "\",\"name\":\"" + escapeBridgeJson(profile.name) +
        "\",\"group\":\"" + escapeBridgeJson(profile.group) +
        "\",\"host\":\"" + escapeBridgeJson(profile.host) +
        "\",\"port\":" + profile.port.toString() +
        ",\"tls\":" + booleans(profile.tls) +
        ",\"caPem\":\"" + escapeBridgeJson(profile.caPem) +
        "\",\"username\":\"" + escapeBridgeJson(profile.username) +
        "\",\"db\":" + profile.db.toString() +
        ",\"topology\":\"" + escapeBridgeJson(profile.topology) +
        "\",\"masterName\":\"" + escapeBridgeJson(profile.masterName) +
        "\",\"credentialRef\":\"" + escapeBridgeJson(profile.credentialRef) +
        "\",\"credentialPending\":" + booleans(profile.credentialPending) +
        ",\"updatedAt\":" + profile.updatedAt.toString() +
        ",\"dbAliases\":{" + joinStrings(aliases.toArray(), ",") + "}}"
}

func profileFoldersJson(folders: ArrayList<FolderRec>): String {
    let items = ArrayList<String>()
    for (folder in folders) {
        items.add("{\"id\":\"" + escapeBridgeJson(folder.id) +
            "\",\"name\":\"" + escapeBridgeJson(folder.name) + "\"}")
    }
    return "[" + joinStrings(items.toArray(), ",") + "]"
}

func profileNodesJson(nodes: ArrayList<TreeNodeRef>): String {
    let items = ArrayList<String>()
    for (node in nodes) {
        items.add("{\"kind\":\"" + escapeBridgeJson(node.kind) +
            "\",\"id\":\"" + escapeBridgeJson(node.id) +
            "\",\"parentId\":\"" + escapeBridgeJson(node.parentId) + "\"}")
    }
    return "[" + joinStrings(items.toArray(), ",") + "]"
}

func profileListJson(profiles: ArrayList<Profile>): String {
    let items = ArrayList<String>()
    for (profile in profiles) {
        items.add(profileJson(profile))
    }
    return "[" + joinStrings(items.toArray(), ",") + "]"
}

func cjProfileParseImpl(runtime: JSContext, callInfo: JSCallInfo): JSValue {
    let parsed = parseProfiles(callInfo[0].toString())
    return runtime.string("{\"profiles\":" + profileListJson(parsed.profiles) +
        ",\"expandedFolders\":" + stringArrayJson(parsed.expandedFolders.toArray()) +
        ",\"folders\":" + profileFoldersJson(parsed.folders) +
        ",\"nodes\":" + profileNodesJson(parsed.nodes) +
        ",\"problem\":\"" + escapeBridgeJson(parsed.problem) + "\"}").toJSValue()
}

func cjProfileImportImpl(runtime: JSContext, callInfo: JSCallInfo): JSValue {
    let result = importProfiles(callInfo[0].toString(), Int64(callInfo[1].toNumber()))
    return runtime.string("{\"ok\":" + booleans(result.ok) +
        ",\"reason\":\"" + escapeBridgeJson(result.reason) +
        "\",\"profiles\":" + profileListJson(result.profiles) +
        ",\"folders\":" + profileFoldersJson(result.folders) +
        ",\"nodes\":" + profileNodesJson(result.nodes) +
        ",\"skipped\":" + result.skipped.toString() + "}").toJSValue()
}

func cjProfileExportImpl(runtime: JSContext, callInfo: JSCallInfo): JSValue {
    let parsed = parseProfiles(callInfo[0].toString())
    let exported = exportProfiles(parsed.profiles, parsed.folders, parsed.nodes,
        callInfo[1].toString(), Int64(callInfo[2].toNumber()))
    return runtime.string(exported).toJSValue()
}

func cjProfileSummaryImpl(runtime: JSContext, callInfo: JSCallInfo): JSValue {
    return runtime.string(exportSummary(Int64(callInfo[0].toNumber()),
        Int64(callInfo[1].toNumber()))).toJSValue()
}
