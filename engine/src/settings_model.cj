package reddy_engine

import std.collection.ArrayList
import reddy_engine.i18n.{tr, tf}
import std.convert.Parsable
import reddy_engine.i18n.tr
import reddy_engine.core.trimWhitespace
import reddy_engine.format.parseJson
import reddy_engine.format.JsonNode
import reddy_engine.format.J_OBJECT
import reddy_engine.format.J_ARRAY
import reddy_engine.format.J_STRING

/**
 * 设置中心的纯逻辑层：默认值、三层解析、写入校验、schema 迁移链。
 * 不引用偏好存储与 UI，让「改了默认值会不会推走连接覆盖」这类问题能在单测里断言。
 */
public let SETTINGS_SCHEMA_VERSION: Int64 = 3
public let SCOPE_APP: String = "app"
public let SCOPE_CONNECTION: String = "connection"
public let SCOPE_SESSION: String = "session"
public let KEY_THEME: String = "theme.mode"
/** 应用级界面语言：system | zh-Hans | zh-Hant | ja | ko | en。仅 app 层解析与写入。 */
public let KEY_LANGUAGE: String = "display.language"
public let LANGUAGE_ALLOWED: Array<String> = ["system", "zh-Hans", "zh-Hant", "ja", "ko", "en"]
public let KEY_MONO_FONT: String = "display.monoFont"
public let KEY_TIME_DISPLAY: String = "display.time"
public let KEY_BINARY_DISPLAY: String = "display.binary"
public let KEY_DANGER_CONFIRM: String = "danger.confirm"
public let KEY_REFRESH_INTERVAL: String = "refresh.interval"
public let KEY_PROBE_BYTES: String = "limit.probeBytes"
public let KEY_VIEW_BYTES: String = "limit.viewBytes"
public let KEY_HARD_BYTES: String = "limit.hardBytes"
public let KEY_READ_ONLY: String = "connection.readOnly"
public let KEY_SESSION_EXEMPT: String = "session.confirmExempt"
/** 日志缓冲保留条数上限。 */
public let KEY_LOG_LIMIT: String = "log.limit"
/** 是否把日志落盘到应用沙箱。 */
public let KEY_LOG_PERSIST: String = "log.persist"
/** 终端历史（分隔符编码），与其它设置同存 settings.v1。 */
public let KEY_CONSOLE_HISTORY: String = "console.history"
/** 终端命令使用统计（补全/快捷提示的持久化来源）。 */
public let KEY_CONSOLE_SHORTCUTS: String = "console.shortcuts"
/** 终端输出缓冲行数上限。 */
public let KEY_CONSOLE_BUFFER: String = "console.bufferLines"
public let CONSOLE_BUFFER_DEFAULT: Int64 = 1000
public let CONSOLE_BUFFER_MIN: Int64 = 100
public let CONSOLE_BUFFER_MAX: Int64 = 10000
public let LOG_LIMIT_DEFAULT: Int64 = 400
public let LOG_LIMIT_MAX: Int64 = 5000
public let REFRESH_PRESETS: Array<Int64> = [0, 1, 3, 5, 10]
public let REFRESH_MAX_SECONDS: Int64 = 3600

public class SettingDef {
    public let key: String
    public let scope: String
    public let def: String
    public let allowed: Array<String>

    public init(key: String, scope: String, def: String, allowed: Array<String>) {
        this.key = key
        this.scope = scope
        this.def = def
        this.allowed = allowed
    }
}

public class SettingValue {
    public var key: String = ""
    public var value: String = ""

    public init(key: String, value: String) {
        this.key = key
        this.value = value
    }
}

public class ConnectionSettings {
    public var connId: String = ""
    public var values = ArrayList<SettingValue>()

    public init(connId: String) {
        this.connId = connId
    }
}

public class SettingsDocument {
    public var schemaVersion: Int64 = SETTINGS_SCHEMA_VERSION
    public var app = ArrayList<SettingValue>()
    public var connections = ArrayList<ConnectionSettings>()

    public init() {}
}

public class SettingsUpdate {
    public var ok: Bool = false
    public var reason: String = ""
    public var value: String = ""

    public init(ok: Bool, reason: String, value: String) {
        this.ok = ok
        this.reason = reason
        this.value = value
    }
}

public class SettingsParseResult {
    public var doc = SettingsDocument()
    public var damaged: Bool = false

    public init() {}
}

public func settingDefs(): Array<SettingDef> {
    return [
        SettingDef(KEY_THEME, SCOPE_APP, "system", ["system", "light", "dark"]),
        SettingDef(KEY_LANGUAGE, SCOPE_APP, "system", LANGUAGE_ALLOWED),
        SettingDef(KEY_MONO_FONT, SCOPE_APP, "medium", ["small", "medium", "large"]),
        SettingDef(KEY_TIME_DISPLAY, SCOPE_APP, "relative", ["relative", "local", "utc"]),
        SettingDef(KEY_BINARY_DISPLAY, SCOPE_APP, "hex", ["hex", "printable"]),
        SettingDef(KEY_DANGER_CONFIRM, SCOPE_APP, "always", ["always", "high", "off"]),
        SettingDef(KEY_REFRESH_INTERVAL, SCOPE_APP, "0", Array<String>()),
        SettingDef(KEY_PROBE_BYTES, SCOPE_APP, "4096", Array<String>()),
        SettingDef(KEY_VIEW_BYTES, SCOPE_APP, "65536", Array<String>()),
        SettingDef(KEY_HARD_BYTES, SCOPE_APP, "67108864", Array<String>()),
        SettingDef(KEY_READ_ONLY, SCOPE_CONNECTION, "false", ["true", "false"]),
        SettingDef(KEY_SESSION_EXEMPT, SCOPE_SESSION, "false", ["true", "false"]),
        SettingDef(KEY_LOG_LIMIT, SCOPE_APP, LOG_LIMIT_DEFAULT.toString(), Array<String>()),
        SettingDef(KEY_LOG_PERSIST, SCOPE_APP, "true", ["true", "false"]),
        SettingDef(KEY_CONSOLE_HISTORY, SCOPE_APP, "", Array<String>()),
        SettingDef(KEY_CONSOLE_SHORTCUTS, SCOPE_APP, "", Array<String>()),
        SettingDef(KEY_CONSOLE_BUFFER, SCOPE_APP, CONSOLE_BUFFER_DEFAULT.toString(), Array<String>())
    ]
}

public func findDef(key: String): ?SettingDef {
    for (def in settingDefs()) {
        if (def.key == key) {
            return def
        }
    }
    return None
}

public func settingsDefaultValue(key: String): String {
    match (findDef(key)) {
        case Some(def) => return def.def
        case None => return ""
    }
}

public func emptySettingsDocument(): SettingsDocument {
    return SettingsDocument()
}

public func appearanceKeys(): Array<String> {
    return [KEY_THEME, KEY_MONO_FONT, KEY_TIME_DISPLAY, KEY_BINARY_DISPLAY]
}

public func limitKeys(): Array<String> {
    return [KEY_PROBE_BYTES, KEY_VIEW_BYTES, KEY_HARD_BYTES]
}

func settingsValueOf(items: ArrayList<SettingValue>, key: String): ?String {
    for (item in items) {
        if (item.key == key) {
            return item.value
        }
    }
    return None
}

func settingsPutValue(items: ArrayList<SettingValue>, key: String, value: String): Unit {
    for (item in items) {
        if (item.key == key) {
            item.value = value
            return
        }
    }
    items.add(SettingValue(key, value))
}

func settingsConnValues(doc: SettingsDocument, connId: String): ArrayList<SettingValue> {
    for (conn in doc.connections) {
        if (conn.connId == connId) {
            return conn.values
        }
    }
    let created = ConnectionSettings(connId)
    doc.connections.add(created)
    return created.values
}

func settingsFindConnValues(doc: SettingsDocument, connId: String): ArrayList<SettingValue> {
    for (conn in doc.connections) {
        if (conn.connId == connId) {
            return conn.values
        }
    }
    return ArrayList<SettingValue>()
}

/** 三层解析：会话 > 连接覆盖 > 应用 > 内置默认。语言只认应用层，且非法存储值回落默认。 */
public func resolveSettingValue(doc: SettingsDocument, key: String, connId: String, session: ArrayList<SettingValue>): String {
    if (key == KEY_LANGUAGE) {
        match (settingsValueOf(doc.app, key)) {
            case Some(value) =>
                if (LANGUAGE_ALLOWED.contains(value)) {
                    return value
                }
                return settingsDefaultValue(key)
            case None => return settingsDefaultValue(key)
        }
    }
    match (settingsValueOf(session, key)) {
        case Some(value) => return value
        case None => ()
    }
    let def = match (findDef(key)) {
        case Some(found) => found
        case None => return ""
    }
    if (connId.size > 0 && def.scope != SCOPE_SESSION) {
        match (settingsValueOf(settingsFindConnValues(doc, connId), key)) {
            case Some(value) => return value
            case None => ()
        }
    }
    if (def.scope != SCOPE_SESSION) {
        match (settingsValueOf(doc.app, key)) {
            case Some(value) => return value
            case None => ()
        }
    }
    return def.def
}

/** 连接级项是否处于「跟随应用默认」（无任何连接覆盖）。 */
public func followsApp(doc: SettingsDocument, key: String, connId: String): Bool {
    match (settingsValueOf(settingsFindConnValues(doc, connId), key)) {
        case Some(_) => return false
        case None => return true
    }
}

/** 解析用户输入的刷新秒数；非法值按关闭处理。 */
public func parseRefreshSeconds(raw: String): Int64 {
    let text = trimWhitespace(raw)
    if (text.size == 0) {
        return 0
    }
    var seconds: Int64 = 0
    try {
        seconds = Int64.parse(text)
    } catch (err: Exception) {
        return 0
    }
    if (seconds < 0 || seconds > REFRESH_MAX_SECONDS) {
        return 0
    }
    return seconds
}

/** 解析终端输出缓冲行数；非法值回落默认，越界按上下限截断。 */
public func parseConsoleBuffer(raw: String): Int64 {
    match (settingsParsePositive(raw)) {
        case Some(num) =>
            if (num < CONSOLE_BUFFER_MIN) {
                return CONSOLE_BUFFER_DEFAULT
            }
            return if (num > CONSOLE_BUFFER_MAX) {
                CONSOLE_BUFFER_MAX
            } else {
                num
            }
        case None => return CONSOLE_BUFFER_DEFAULT
    }
}

/** 解析日志保留条数；非法值回落默认，越界按上限截断。 */
public func parseLogLimit(raw: String): Int64 {
    match (settingsParsePositive(raw)) {
        case Some(num) =>
            if (num <= 0) {
                return LOG_LIMIT_DEFAULT
            }
            return if (num > LOG_LIMIT_MAX) {
                LOG_LIMIT_MAX
            } else {
                num
            }
        case None => return LOG_LIMIT_DEFAULT
    }
}

public func refreshLabel(seconds: Int64): String {
    if (seconds <= 0) {
        return tr("settings.refresh.off")
    }
    return seconds.toString() + "s"
}

public func isRefreshPreset(seconds: Int64): Bool {
    return REFRESH_PRESETS.contains(seconds)
}

public func countdownText(seconds: Int64, left: Int64, paused: Bool): String {
    if (seconds <= 0) {
        return tr("settings.countdown.manual")
    }
    if (paused) {
        return tr("settings.countdown.paused")
    }
    return (if (left < 0) {
        0
    } else {
        left
    }).toString() + "s"
}

func settingsResolveOverridden(doc: SettingsDocument, key: String, pending: String, pendingKey: String, connId: String,
    session: ArrayList<SettingValue>): String {
    if (key == pendingKey) {
        return pending
    }
    return resolveSettingValue(doc, key, connId, session)
}

func settingsParsePositiveOrZero(text: String): Int64 {
    match (settingsParsePositive(text)) {
        case Some(value) => return value
        case None => return 0
    }
}

func settingsParsePositive(text: String): ?Int64 {
    let trimmed = trimWhitespace(text)
    if (trimmed.size == 0) {
        return None
    }
    try {
        return Some(Int64.parse(trimmed))
    } catch (err: Exception) {
        return None
    }
}

/** 写入校验：未知 key、非法枚举、非数字/非正阈值、破坏单调关系一律拒绝。 */
public func validateSetting(doc: SettingsDocument, key: String, value: String, connId: String,
    session: ArrayList<SettingValue>): SettingsUpdate {
    let def = match (findDef(key)) {
        case Some(found) => found
        case None => return SettingsUpdate(false, tf("settings.err.unknownKey", [key]), value)
    }
    if (def.allowed.size > 0 && !def.allowed.contains(value)) {
        return SettingsUpdate(false, tf("settings.err.outOfRange", [value]), value)
    }
    if (key == KEY_REFRESH_INTERVAL) {
        let trimmed = trimWhitespace(value)
        var seconds: Int64 = -1
        if (trimmed.size > 0) {
            try {
                seconds = Int64.parse(trimmed)
            } catch (err: Exception) {
                seconds = -1
            }
        }
        if (seconds < 0 || seconds > REFRESH_MAX_SECONDS || trimmed.size == 0) {
            return SettingsUpdate(false, tf("settings.err.refreshInterval", [REFRESH_MAX_SECONDS.toString()]),
                value)
        }
    }
    if (key == KEY_LOG_LIMIT) {
        match (settingsParsePositive(value)) {
            case Some(num) =>
                if (num <= 0 || num > LOG_LIMIT_MAX) {
                    return SettingsUpdate(false, tf("settings.err.logLimit", [LOG_LIMIT_MAX.toString()]), value)
                }
            case None => return SettingsUpdate(false, tf("settings.err.logLimit", [LOG_LIMIT_MAX.toString()]),
                value)
        }
    }
    if (key == KEY_CONSOLE_BUFFER) {
        let reason = tf("settings.err.consoleBuffer", [CONSOLE_BUFFER_MIN.toString(), CONSOLE_BUFFER_MAX.toString()])
        match (settingsParsePositive(value)) {
            case Some(num) =>
                if (num < CONSOLE_BUFFER_MIN || num > CONSOLE_BUFFER_MAX) {
                    return SettingsUpdate(false, reason, value)
                }
            case None => return SettingsUpdate(false, reason, value)
        }
    }
    if (key == KEY_PROBE_BYTES || key == KEY_VIEW_BYTES || key == KEY_HARD_BYTES) {
        match (settingsParsePositive(value)) {
            case Some(num) =>
                if (num <= 0) {
                    return SettingsUpdate(false, tr("settings.err.positiveThreshold"), value)
                }
            case None => return SettingsUpdate(false, tr("settings.err.positiveThreshold"), value)
        }
        let probeText = settingsResolveOverridden(doc, KEY_PROBE_BYTES, value, key, connId, session)
        let viewText = settingsResolveOverridden(doc, KEY_VIEW_BYTES, value, key, connId, session)
        let hardText = settingsResolveOverridden(doc, KEY_HARD_BYTES, value, key, connId, session)
        let probe = settingsParsePositiveOrZero(probeText)
        let viewBytes = settingsParsePositiveOrZero(viewText)
        let hard = settingsParsePositiveOrZero(hardText)
        if (!(probe > 0 && probe <= viewBytes && viewBytes <= hard)) {
            return SettingsUpdate(false, tr("settings.err.thresholdOrder"), value)
        }
    }
    return SettingsUpdate(true, "", value)
}

/** 校验通过后写入：scope=session 只进内存，其余写 app 或连接覆盖。 */
public func applySettingUpdate(doc: SettingsDocument, key: String, value: String, connId: String,
    session: ArrayList<SettingValue>): Bool {
    let outcome = validateSetting(doc, key, value, connId, session)
    if (!outcome.ok) {
        return false
    }
    let def = match (findDef(key)) {
        case Some(found) => found
        case None => return false
    }
    if (key == KEY_LANGUAGE) {
        // 应用级语言：即使调用方传入 connId，也只写 app 层，忽略连接/会话覆盖。
        settingsPutValue(doc.app, key, value)
        return true
    }
    if (def.scope == SCOPE_SESSION) {
        settingsPutValue(session, key, value)
    } else if (connId.size > 0) {
        settingsPutValue(settingsConnValues(doc, connId), key, value)
    } else {
        settingsPutValue(doc.app, key, value)
    }
    return true
}

public func clearSettingOverride(doc: SettingsDocument, key: String, connId: String): Unit {
    for (conn in doc.connections) {
        if (conn.connId != connId) {
            continue
        }
        var index = conn.values.size - 1
        while (index >= 0) {
            if (conn.values[index].key == key) {
                conn.values.remove(at: index)
            }
            index -= 1
        }
    }
}

public func resetSettingGroup(doc: SettingsDocument, keys: Array<String>): Unit {
    for (key in keys) {
        let def = match (findDef(key)) {
            case Some(found) => found
            case None => continue
        }
        if (def.scope != SCOPE_APP) {
            continue
        }
        var index = doc.app.size - 1
        while (index >= 0) {
            if (doc.app[index].key == key) {
                doc.app.remove(at: index)
            }
            index -= 1
        }
    }
}

public func serializeSettings(doc: SettingsDocument): String {
    let appParts = ArrayList<String>()
    for (item in doc.app) {
        appParts.add(
            "{\"key\":\"" + escapeProfileJson(item.key) + "\",\"value\":\"" + escapeProfileJson(item.value) + "\"}")
    }
    let connParts = ArrayList<String>()
    for (conn in doc.connections) {
        let valueParts = ArrayList<String>()
        for (item in conn.values) {
            valueParts.add(
                "{\"key\":\"" + escapeProfileJson(item.key) + "\",\"value\":\"" + escapeProfileJson(item.value) + "\"}")
        }
        connParts.add(
            "{\"connId\":\"" + escapeProfileJson(conn.connId) + "\",\"values\":[" + joinText(valueParts.toArray(), ",") +
                "]}")
    }
    return "{\"schemaVersion\":" + SETTINGS_SCHEMA_VERSION.toString() + ",\"app\":[" + joinText(appParts.toArray(), ",") +
        "],\"connections\":[" + joinText(connParts.toArray(), ",") + "]}"
}

func settingsLegacyDocument(root: JsonNode): SettingsDocument {
    let doc = SettingsDocument()
    doc.schemaVersion = SETTINGS_SCHEMA_VERSION
    var index: Int64 = 0
    while (index < root.keys.size) {
        let key = root.keys[index]
        let child = root.children[index]
        index += 1
        if (findDef(key).isNone() || child.kind != J_STRING) {
            continue
        }
        settingsPutValue(doc.app, key, child.text)
    }
    return doc
}

func settingsMigrate(doc: SettingsDocument): SettingsDocument {
    if (doc.schemaVersion == 2) {
        doc.schemaVersion = SETTINGS_SCHEMA_VERSION
        return doc
    }
    doc.schemaVersion = SETTINGS_SCHEMA_VERSION
    return doc
}

func settingsParseValues(node: JsonNode): ArrayList<SettingValue> {
    let items = ArrayList<SettingValue>()
    if (node.kind != J_ARRAY) {
        return items
    }
    for (item in node.children) {
        if (item.kind != J_OBJECT) {
            continue
        }
        let key = textOfNode(fieldOf(item, "key"))
        let value = textOfNode(fieldOf(item, "value"))
        if (key.size == 0) {
            continue
        }
        items.add(SettingValue(key, value))
    }
    return items
}

func settingsParseConnections(node: JsonNode): ArrayList<ConnectionSettings> {
    let conns = ArrayList<ConnectionSettings>()
    if (node.kind != J_ARRAY) {
        return conns
    }
    for (item in node.children) {
        if (item.kind != J_OBJECT) {
            continue
        }
        let connId = textOfNode(fieldOf(item, "connId"))
        if (connId.size == 0) {
            continue
        }
        let conn = ConnectionSettings(connId)
        match (fieldOf(item, "values")) {
            case Some(values) => conn.values = settingsParseValues(values)
            case None => ()
        }
        conns.add(conn)
    }
    return conns
}

func settingsRootHasKnownKey(root: JsonNode): Bool {
    for (key in root.keys) {
        if (findDef(key).isSome()) {
            return true
        }
    }
    return false
}

/** 解析磁盘 JSON；损坏一律回落默认值，并把 damaged 交给调用方备份原文。 */
public func parseSettingsDocument(text: String): SettingsParseResult {
    let result = SettingsParseResult()
    if (text.size == 0) {
        return result
    }
    let parsed = parseJson(text)
    if (!parsed.ok || parsed.top != J_OBJECT) {
        result.damaged = true
        return result
    }
    let root = parsed.node
    let versionNode = fieldOf(root, "schemaVersion")
    if (versionNode.isNone()) {
        if (settingsRootHasKnownKey(root)) {
            result.doc = settingsLegacyDocument(root)
            return result
        }
        result.damaged = true
        return result
    }
    let versionText = textOfNode(versionNode)
    var version: Int64 = 0
    try {
        version = Int64.parse(versionText)
    } catch (err: Exception) {
        result.damaged = true
        return result
    }
    if (version == 1) {
        result.doc = settingsLegacyDocument(root)
        return result
    }
    let appNode = fieldOf(root, "app")
    if (version > SETTINGS_SCHEMA_VERSION || appNode.isNone()) {
        result.damaged = true
        return result
    }
    let app = match (appNode) {
        case Some(node) =>
            if (node.kind != J_ARRAY) {
                result.damaged = true
                return result
            }
            settingsParseValues(node)
        case None => ArrayList<SettingValue>()
    }
    let doc = SettingsDocument()
    doc.schemaVersion = version
    doc.app = app
    match (fieldOf(root, "connections")) {
        case Some(node) => doc.connections = settingsParseConnections(node)
        case None => ()
    }
    result.doc = settingsMigrate(doc)
    return result
}
