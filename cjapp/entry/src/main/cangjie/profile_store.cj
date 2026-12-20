package ohos_app_cangjie_entry

import std.convert.*
import kit.AbilityKit.UIAbilityContext
import ohos.data.preferences.*
import std.collection.ArrayList

/**
 * 连接档案持久化：preferences 里存一行一条，字段用 0x1F 分隔。
 *
 * 不落密码；格式刻意做得很土，就是为了迁移期一眼能看懂、出错好排查。
 */
let PROFILE_STORE_NAME: String = "reddy_ui"
let PROFILE_KEY: String = "conn.profiles"
let FIELD_SEP: String = "\u{1F}"

var appContext: ?UIAbilityContext = None

func setAppContext(ctx: UIAbilityContext): Unit {
    appContext = Some(ctx)
}

func escapeField(text: String): String {
    return text.replace(FIELD_SEP, " ").replace("\n", " ")
}

func encodeProfiles(profiles: ArrayList<ConnProfile>): String {
    var out = ""
    for (p in profiles) {
        let line = "${escapeField(p.name)}${FIELD_SEP}${escapeField(p.host)}${FIELD_SEP}${p.port}${FIELD_SEP}${p.db}"
        if (out.size > 0) {
            out = out + "\n"
        }
        out = out + line
    }
    return out
}

func decodeProfiles(raw: String): ArrayList<ConnProfile> {
    let list = ArrayList<ConnProfile>()
    for (line in raw.split("\n")) {
        if (line.size == 0) {
            continue
        }
        let parts = line.split(FIELD_SEP)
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

func parseCount(text: String): Int64 {
    try {
        return Int64.parse(text.trimAscii())
    } catch (err: Exception) {
        return 0
    }
}

func loadProfiles(): ArrayList<ConnProfile> {
    match (appContext) {
        case Some(ctx) =>
            try {
                let prefs = Preferences.getPreferences(ctx, PROFILE_STORE_NAME)
                let value = prefs.get(PROFILE_KEY, StringData(""))
                match (value) {
                    case StringData(raw) =>
                        let list = decodeProfiles(raw)
                        if (list.size == 0) {
                            return defaultProfiles()
                        }
                        return list
                    case _ => return defaultProfiles()
                }
            } catch (err: Exception) {
                return defaultProfiles()
            }
        case None => return defaultProfiles()
    }
}

func saveProfiles(profiles: ArrayList<ConnProfile>): Unit {
    match (appContext) {
        case Some(ctx) =>
            try {
                let prefs = Preferences.getPreferences(ctx, PROFILE_STORE_NAME)
                prefs.put(PROFILE_KEY, StringData(encodeProfiles(profiles)))
                prefs.flush()
            } catch (err: Exception) {
                ()
            }
        case None => ()
    }
}

func upsertProfile(profiles: ArrayList<ConnProfile>, profile: ConnProfile): ArrayList<ConnProfile> {
    let next = ArrayList<ConnProfile>()
    var replaced = false
    for (p in profiles) {
        if (p.host == profile.host && p.port == profile.port && p.db == profile.db) {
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
    let next = ArrayList<ConnProfile>()
    for (p in profiles) {
        if (p.host == target.host && p.port == target.port && p.db == target.db) {
            continue
        }
        next.add(p)
    }
    return next
}
