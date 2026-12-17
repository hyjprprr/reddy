package ohos_app_cangjie_entry

import std.collection.ArrayList
import std.collection.HashMap
import std.convert.Parsable
import ohos.ark_interop.JSCallInfo
import ohos.ark_interop.JSContext
import ohos.ark_interop.JSValue
import reddy_engine.*
import reddy_engine.format.joinStrings

func dbEntryJson(entry: DbEntry): String {
    return "{\"db\":" + entry.db.toString() +
        ",\"alias\":\"" + escapeBridgeJson(entry.alias) +
        "\",\"keys\":" + entry.keys.toString() +
        ",\"active\":" + booleans(entry.active) + "}"
}

func dbAliasesJson(aliases: HashMap<Int64, String>): String {
    let parts = ArrayList<String>()
    for ((db, alias) in aliases) {
        parts.add("\"db" + db.toString() + "\":\"" + escapeBridgeJson(alias) + "\"")
    }
    return "{" + joinStrings(parts.toArray(), ",") + "}"
}

/** 别名清洗：只接 `dbN` 键，长度与空白规则在引擎内统一。 */
func cjDbNormalizeAliasesImpl(runtime: JSContext, callInfo: JSCallInfo): JSValue {
    let keys = readStringArray(callInfo[0])
    let values = readStringArray(callInfo[1])
    let raw = HashMap<String, String>()
    var i: Int64 = 0
    while (i < keys.size) {
        raw[keys[i]] = if (i < values.size) { values[i] } else { "" }
        i += 1
    }
    return runtime.string(dbAliasesJson(normalizeDbAliases(raw))).toJSValue()
}

/** 序列化映射：库号数组 → `{"dbN":"alias"}`。 */
func cjDbAliasesToRecordImpl(runtime: JSContext, callInfo: JSCallInfo): JSValue {
    let dbs = readStringArray(callInfo[0])
    let aliases = readStringArray(callInfo[1])
    let raw: HashMap<Int64, String> = HashMap<Int64, String>()
    var i: Int64 = 0
    while (i < dbs.size) {
        try {
            raw[Int64.parse(dbs[i])] = if (i < aliases.size) { aliases[i] } else { "" }
        } catch (err: Exception) {
            ()
        }
        i += 1
    }
    let out = ArrayList<String>()
    for ((db, alias) in raw) {
        out.add("\"db" + db.toString() + "\":\"" + escapeBridgeJson(alias) + "\"")
    }
    return runtime.string("{" + joinStrings(out.toArray(), ",") + "}").toJSValue()
}

func cjDbBuildEntriesImpl(runtime: JSContext, callInfo: JSCallInfo): JSValue {
    let aliasDbs = readStringArray(callInfo[0])
    let aliasValues = readStringArray(callInfo[1])
    let countDbs = readStringArray(callInfo[2])
    let counts = readStringArray(callInfo[3])
    let aliases: HashMap<Int64, String> = HashMap<Int64, String>()
    var i: Int64 = 0
    while (i < aliasDbs.size) {
        try {
            aliases[Int64.parse(aliasDbs[i])] = if (i < aliasValues.size) { aliasValues[i] } else { "" }
        } catch (err: Exception) {
            ()
        }
        i += 1
    }
    let keyCounts: HashMap<Int64, Int64> = HashMap<Int64, Int64>()
    i = 0
    while (i < countDbs.size) {
        try {
            keyCounts[Int64.parse(countDbs[i])] = if (i < counts.size) { Int64.parse(counts[i]) } else { -1 }
        } catch (err: Exception) {
            ()
        }
        i += 1
    }
    let currentDb = Int64(callInfo[4].toNumber())
    let maxDb = Int64(callInfo[5].toNumber())
    let out = ArrayList<String>()
    for (entry in buildDbEntries(aliases, keyCounts, currentDb, maxDb)) {
        out.add(dbEntryJson(entry))
    }
    return runtime.string("[" + joinStrings(out.toArray(), ",") + "]").toJSValue()
}

func cjDbParseKeyspaceImpl(runtime: JSContext, callInfo: JSCallInfo): JSValue {
    match (parseKeyspaceLine(callInfo[0].toString())) {
        case Some(entry) => runtime.string(dbEntryJson(entry)).toJSValue()
        case None => runtime.string("null").toJSValue()
    }
}

func cjDbSelectSucceededImpl(runtime: JSContext, callInfo: JSCallInfo): JSValue {
    return runtime.boolean(selectSucceeded(callInfo[0].toString(),
        callInfo[1].toBoolean())).toJSValue()
}

func cjConnNormalizePemImpl(runtime: JSContext, callInfo: JSCallInfo): JSValue {
    return runtime.string(normalizePem(callInfo[0].toString())).toJSValue()
}

func cjProfileNewFolderIdImpl(runtime: JSContext, _: JSCallInfo): JSValue {
    return runtime.string(newFolderId()).toJSValue()
}

func cjProfileDisplayNameImpl(runtime: JSContext, callInfo: JSCallInfo): JSValue {
    return runtime.string(connectionDisplayName(callInfo[0].toString(), callInfo[1].toString(),
        Int64(callInfo[2].toNumber()))).toJSValue()
}

func cjProfileGroupNameImpl(runtime: JSContext, callInfo: JSCallInfo): JSValue {
    return runtime.string(connectionGroupName(callInfo[0].toString())).toJSValue()
}

func cjProfileNormalizeFoldersImpl(runtime: JSContext, callInfo: JSCallInfo): JSValue {
    return runtime.string(stringArrayJson(normalizeFolders(readStringArray(callInfo[0])))).toJSValue()
}

func cjProfileNormalizeAliasesImpl(runtime: JSContext, callInfo: JSCallInfo): JSValue {
    let keys = readStringArray(callInfo[0])
    let values = readStringArray(callInfo[1])
    let raw = HashMap<String, String>()
    var i: Int64 = 0
    while (i < keys.size) {
        raw[keys[i]] = if (i < values.size) { values[i] } else { "" }
        i += 1
    }
    let out = ArrayList<String>()
    for ((key, value) in normalizeAliases(raw)) {
        out.add("\"" + escapeBridgeJson(key) + "\":\"" + escapeBridgeJson(value) + "\"")
    }
    return runtime.string("{" + joinStrings(out.toArray(), ",") + "}").toJSValue()
}

func cjRedactArgsImpl(runtime: JSContext, callInfo: JSCallInfo): JSValue {
    return runtime.string(stringArrayJson(redactArgs(readStringArray(callInfo[0])))).toJSValue()
}

func cjRedactLineImpl(runtime: JSContext, callInfo: JSCallInfo): JSValue {
    return runtime.string(redactLine(callInfo[0].toString())).toJSValue()
}

func cjLogCategoryLabelImpl(runtime: JSContext, callInfo: JSCallInfo): JSValue {
    return runtime.string(logCategoryLabel(callInfo[0].toString())).toJSValue()
}

func cjLogNormalizeCategoryImpl(runtime: JSContext, callInfo: JSCallInfo): JSValue {
    return runtime.string(normalizeLogCategory(callInfo[0].toString())).toJSValue()
}
