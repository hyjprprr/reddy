package ohos_app_cangjie_entry

import kit.ArkUI.*
import kit.PerformanceAnalysisKit.Hilog
import ohos.arkui.state_macro_manage.*
import ohos.arkui.ui_context.{AnimatorDirection, AnimatorFill, AnimatorOptions, AnimatorResult}
import ohos_app_cangjie_entry.ui.ConnPane
import ohos_app_cangjie_entry.ui.ConnSidebar
import ohos_app_cangjie_entry.ui.ConsolePane
import ohos_app_cangjie_entry.ui.KeyPane
import ohos_app_cangjie_entry.ui.NavItem
import ohos_app_cangjie_entry.ui.NavRail
import ohos_app_cangjie_entry.ui.PlaceholderPane
import ohos_app_cangjie_entry.ui.PubSubPane
import ohos_app_cangjie_entry.ui.SettingsPane
import ohos_app_cangjie_entry.ui.UiTaskRunner
import ohos_app_cangjie_entry.ui.applyThemeMode
import reddy_engine.*
import reddy_engine.format.{formatBytes, F_TEXT, FormatState}
import reddy_host.StreamKeyStat
import reddy_ui_core.TaskToken
import reddy_ui_core.{CONN_UNGROUPED, ConnRow, buildConnRows}
import std.collection.ArrayList
import std.time.DateTime

/**
 * 搴旂敤澶栧３锛圡2锛夛細瀵艰埅 + 杩炴帴椤靛凡缁忔槸鍙敤鐨勪細璇濋潰鏉裤€? *
 * 杩炴帴椤碉細寤鸿繛/鏂紑銆丏B 鍒囨崲銆佸疄渚嬫瑙堛€佹渶杩戣繛鎺ワ紙preferences 鎸佷箙鍖栵級銆? * 鍏朵綑闈㈡澘浠嶆槸鍗犱綅锛屾寜閲岀▼纰戦€愪釜鏇挎崲銆? */

let NAV_CONN: String = "conn"
let NAV_KEYS: String = "keys"
let NAV_CONSOLE: String = "console"
let NAV_PUBSUB: String = "pubsub"
let NAV_SETTINGS: String = "settings"

func navTitle(nav: String): String {
    if (nav == NAV_CONN) {
        return "杩炴帴"
    }
    if (nav == NAV_KEYS) {
        return "閿?
    }
    if (nav == NAV_CONSOLE) {
        return "缁堢"
    }
    if (nav == NAV_PUBSUB) {
        return "璁㈤槄 / 鍙戝竷"
    }
    return "璁剧疆"
}

func navHint(nav: String): String {
    if (nav == NAV_KEYS) {
        return "杩炴帴鍚庣敤 SCAN 娴忚閿┖闂淬€?
    }
    if (nav == NAV_CONSOLE) {
        return "鍛戒护琛屻€佸巻鍙蹭笌蹇嵎閿皢鍦ㄨ繖閲岄噸寤恒€?
    }
    if (nav == NAV_PUBSUB) {
        return "棰戦亾璁㈤槄涓?Stream 娑堣垂缁勫皢鍦ㄨ繖閲岄噸寤恒€?
    }
    if (nav == NAV_SETTINGS) {
        return "涓婚銆佹樉绀哄亸濂戒笌鎻″Э寮€鍏冲皢鍦ㄨ繖閲岄噸寤恒€?
    }
    return "杩炴帴鍒楄〃銆佸簱鍒囨崲涓庡疄渚嬫瑙堝皢鍦ㄨ繖閲岄噸寤恒€?
}

func consoleLineColor(line: String): Int64 {
    if (line.startsWith(">")) {
        return THEME_ACCENT
    }
    if (line.startsWith("ERR")) {
        return THEME_DANGER
    }
    return THEME_TEXT_PRIMARY
}

func navCellBg(nav: String, key: String): Int64 {
    if (nav == key) {
        return THEME_ACCENT_WASH
    }
    return THEME_BG_RAIL
}

func navCellFg(nav: String, key: String): Int64 {
    if (nav == key) {
        return THEME_ACCENT
    }
    return THEME_TEXT_TERTIARY
}

func statusColor(state: String): Int64 {
    if (state.startsWith("宸茶繛鎺?)) {
        return THEME_SUCCESS
    }
    if (state.startsWith("杩炴帴澶辫触") || state == "绔彛鏃犳晥") {
        return THEME_WARN
    }
    return THEME_TEXT_TERTIARY
}

@Entry
@Component
class EntryView {
    @State
    var nav: String = NAV_CONN

    @State
    var host: String = "127.0.0.1"

    @State
    var port: String = "16379"

    @State
    var password: String = ""

    @State
    var connMode: String = "standalone"

    @State
    var masterName: String = "mymaster"

    @State
    var tlsEnabled: Bool = false

    @State
    var tlsVerifyName: String = ""

    @State
    var tlsCa: String = ""

    @State
    var dbText: String = "0"

    @State
    var stateText: String = "鏈繛鎺?

    @State
    var detailText: String = ""

    @State
    var profiles: ArrayList<ConnProfile> = ArrayList<ConnProfile>()

    @State
    var profileLabels: ArrayList<String> = ArrayList<String>()

    @State
    var folders: ArrayList<String> = ArrayList<String>()

    @State
    var collapsedGroups: ArrayList<String> = ArrayList<String>()

    @State
    var connRowsList: ArrayList<ConnRow> = ArrayList<ConnRow>()

    @State
    var renamingFolder: String = ""

    @State
    var renameText: String = ""

    @State
    var widthVp: Float64 = 390.0

    @State
    var wideFlag: Bool = false

    @State
    var threeCol: Bool = false

    @State
    var tick: Int64 = 0

    private var animator: ?AnimatorResult = None

    @State
    var keys: ArrayList<String> = ArrayList<String>()

    @State
    var keyMode: String = "list"

    @State
    var treeItems: ArrayList<KeyTreeRow> = ArrayList<KeyTreeRow>()

    @State
    var scanCursor: String = "0"

    @State
    var scanPattern: String = ""

    @State
    var selectedKey: String = ""

    @State
    var previewType: String = ""

    @State
    var previewSize: String = ""

    @State
    var previewBody: String = ""

    @State
    var previewNote: String = ""

    @State
    var previewFormat: String = ""

    @State
    var previewFormatIds: ArrayList<String> = ArrayList<String>()

    @State
    var previewFormatLabels: ArrayList<String> = ArrayList<String>()

    @State
    var previewCanLoadAll: Bool = false

    @State
    var previewEditable: Bool = false

    @State
    var previewRawType: String = ""

    @State
    var editText: String = ""

    @State
    var readOnly: Bool = false

    @State
    var cmdText: String = ""

    @State
    var consoleLines: ArrayList<ConsoleLine> = ArrayList<ConsoleLine>()

    @State
    var history: ArrayList<String> = ArrayList<String>()

    @State
    var suggestions: ArrayList<String> = ArrayList<String>()

    @State
    var shortcutHints: ArrayList<String> = ArrayList<String>()

    @State
    var subLabels: ArrayList<String> = ArrayList<String>()

    @State
    var subMessages: ArrayList<String> = ArrayList<String>()

    @State
    var subInput: String = ""

    @State
    var subFilter: String = ""

    @State
    var subPatternMode: Bool = false

    @State
    var subPaused: Bool = false

    @State
    var subPausedCount: Int64 = 0

    @State
    var subStatus: String = ""

    @State
    var pubTab: String = "sub"

    @State
    var streamKeyLabels: ArrayList<String> = ArrayList<String>()

    @State
    var streamKeyInput: String = ""

    @State
    var streamSelected: String = ""

    @State
    var streamEntries: ArrayList<String> = ArrayList<String>()

    @State
    var streamFields: String = ""

    @State
    var streamStatus: String = ""

    @State
    var streamCanMore: Bool = false

    @State
    var pubChannel: String = ""

    @State
    var pubPayload: String = ""

    @State
    var pubReceipts: ArrayList<String> = ArrayList<String>()

    @State
    var serverLines: ArrayList<String> = ArrayList<String>()

    @State
    var serverTrend: String = ""

    @State
    var themeMode: String = "system"

    @State
    var monoFont: String = "medium"

    @State
    var timeDisplay: String = "relative"

    @State
    var binaryDisplay: String = "hex"

    @State
    var dangerConfirm: String = "always"

    @State
    var refreshIntervalText: String = "0"

    @State
    var settingsStatus: String = ""

    @State
    var themeVersion: Int64 = 0

    @State
    var diagLines: ArrayList<String> = ArrayList<String>()

    @State
    var diagStatus: String = ""

    @State
    var logLines: ArrayList<String> = ArrayList<String>()

    @State
    var logCount: Int64 = 0

    @State
    var feedbackInput: String = ""

    @State
    var feedbackStatus: String = ""

    @State
    var feedbackLines: ArrayList<String> = ArrayList<String>()

    @State
    var alertText: String = ""

    private let conn: RedisConn = RedisConn()
    private let tasks: UiTaskRunner = UiTaskRunner()
    private let viewer: ValueViewer = ValueViewer()
    private var shortcuts: ConsoleShortcuts = ConsoleShortcuts()
    private let pubsub: PubSubController = PubSubController()
    private let subscriptions: SubscriptionSet = SubscriptionSet()
    private var subLog: ArrayList<PubMessage> = ArrayList<PubMessage>()
    private var subKeys: ArrayList<String> = ArrayList<String>()
    private var subKinds: ArrayList<String> = ArrayList<String>()
    private var subNames: ArrayList<String> = ArrayList<String>()
    private var pendingSubStatus: String = ""
    private var streamRaw: ArrayList<StreamEntry> = ArrayList<StreamEntry>()
    private var streamLastId: String = ""
    private var streamNames: ArrayList<String> = ArrayList<String>()
    private var pendingStreamStats: Array<StreamKeyStat> = Array<StreamKeyStat>()
    private var pendingStreamEntries: Array<StreamEntry> = Array<StreamEntry>()
    private var pendingStreamMore: Bool = false
    private var pendingStreamStatus: String = ""
    private var pendingPublishChannel: String = ""
    private var pendingPublishPayload: String = ""
    private var publishLog: ArrayList<PublishReceipt> = ArrayList<PublishReceipt>()
    private let serverTrendModel: ServerTrend = ServerTrend()
    private var pendingSnapshot: ?ServerSnapshot = None
    private var settingsDoc: SettingsDocument = SettingsDocument()
    private var refreshSeconds: Int64 = 0
    private var lastRefreshMs: Int64 = 0
    private var pendingDiagLines: ArrayList<String> = ArrayList<String>()
    private let logBuffer: LogBuffer = LogBuffer()
    private var feedbackAll: ArrayList<String> = ArrayList<String>()
    private var pendingFeedbackLines: ArrayList<String> = ArrayList<String>()
    private var pendingFeedbackError: String = ""
    private let keyModel: KeyListModel = KeyListModel()
    private var expandedPaths: Array<String> = Array<String>()

    // 鍚庡彴 SCAN 缁撴灉鏆傚瓨锛堝伐浣滅嚎绋嬪啓銆乿sync 鎺掔┖鍚庡湪 UI 绾跨▼璇诲彇锛夈€?    private var pendingKind: String = ""
    private var pendingExact: String = ""
    private var pendingCursor: String = ""
    private var pendingKeys: ArrayList<String> = ArrayList<String>()
    private var pendingPreviewType: String = ""
    private var pendingPreviewSize: String = ""
    private var pendingPreviewBody: String = ""
    private var pendingState: ?FormatState = None
    private var pendingRawType: String = ""
    private var pendingConsole: ?ConsoleExecution = None
    private var pendingConsoleLine: String = ""
    private var reconnectInFlight: Bool = false

    private func applyProfile(profile: ConnProfile): Unit {
        this.host = profile.host
        this.port = profile.port.toString()
        this.dbText = profile.db.toString()
        if (profile.password.size > 0) {
            this.password = profile.password
        } else {
            this.password = loadCredential(credentialRef(profile))
        }
    }

    private func doConnect(): Unit {
        let port = parsePortText(this.port)
        if (port == 0) {
            this.stateText = "绔彛鏃犳晥"
            this.detailText = ""
            return
        }
        let profile = ConnProfile("", this.host.trimAscii(), port, parseCount(this.dbText), this.password)
        this.stateText = "杩炴帴涓€?
        this.detailText = ""
        // 杩炴帴 + INFO + DBSIZE 鏀惧埌鍚庡彴绾跨▼锛孶I 绾跨▼鍙礋璐ｆ彁浜や笌灞曠ず銆?        this.submitTask("conn:open", { =>
            let failure = this.conn.connect(profile, this.connMode, this.masterName, this.tlsEnabled, this.tlsVerifyName, this.tlsCa)
            if (failure.size > 0) {
                return "ERR|" + failure
            }
            this.conn.setReadOnly(this.readOnly)
            saveCredential(credentialRef(profile), profile.password)
            this.openSubscriptions(profile)
            let summary = this.conn.serverSummary()
            let keys = this.conn.dbsize()
            return "OK|" + profile.label() + "|" + summary + "|" + keys.toString()
        })
    }

    /** 鍚庡彴浠诲姟缁撴灉鍥炰富绾跨▼鍚庣殑搴旂敤锛堢敱 vsync 婊寸瓟椹卞姩锛夈€?*/
    private func drainTasks(): Unit {
        this.tasks.drain({ token, value =>
            if (token.scope == "conn:open") {
                this.applyConnResult(value)
            } else if (token.scope == "keys:scan:first") {
                this.applyScanFirst()
            } else if (token.scope == "keys:scan:more") {
                this.applyScanMore()
            } else if (token.scope == "keys:preview") {
                this.applyPreview()
            } else if (token.scope == "keys:preview:loadall") {
                this.applyPreview()
            } else if (token.scope == "keys:preview:save") {
                if (value == "OK") {
                    this.previewNote = "宸插啓鍏?" + this.selectedKey
                    this.selectKey(this.selectedKey)
                } else {
                    this.previewNote = value
                }
            } else if (token.scope == "console:run") {
                this.applyConsoleRun()
            } else if (token.scope == "stream:keys") {
                this.applyStreamKeys()
            } else if (token.scope == "stream:entries") {
                this.applyStreamEntries()
            } else if (token.scope == "stream:xadd") {
                this.applyStreamXadd()
            } else if (token.scope == "pubsub:publish") {
                this.applyPublish(value)
            } else if (token.scope == "server:info") {
                this.applyServerInfo(value)
            } else if (token.scope == "diag:run") {
                this.applySelfCheck()
            } else if (token.scope == "feedback:load") {
                this.applyFeedback()
            } else if (token.scope == "conn:auto") {
                this.reconnectInFlight = false
                if (value.startsWith("OK|")) {
                    this.applyConnResult(value)
                } else {
                    this.stateText = "閲嶈繛澶辫触"
                }
            }
        })
        this.drainSubscriptions()
        this.maybeRefreshServer()
        if (this.conn.lostConnection) {
            this.conn.lostConnection = false
            this.conn.connected = false
            this.stateText = "杩炴帴宸叉柇寮€锛屾鍦ㄩ噸杩炩€?
            this.detailText = ""
            this.autoReconnect()
        }
        if (!this.tasks.isBusy() && this.subscriptions.size() == 0 && this.refreshSeconds == 0) {
            this.stopTick()
        }
    }

    /** 鏂嚎鍚庤嚜鍔ㄩ噸杩炰竴娆★紙閫€閬?1.5s锛夛紱鐢ㄥ綋鍓嶈〃鍗?+ 鎷撴墤 + TLS 閲嶅缓浼氳瘽銆?*/
    private func autoReconnect(): Unit {
        if (this.reconnectInFlight) {
            return
        }
        let port = parsePortText(this.port)
        if (port == 0) {
            this.stateText = "杩炴帴宸叉柇寮€"
            return
        }
        this.reconnectInFlight = true
        let profile = ConnProfile("", this.host.trimAscii(), port, parseCount(this.dbText), this.password)
        let mode = this.connMode
        let master = this.masterName
        let tlsEn = this.tlsEnabled
        let verifyName = this.tlsVerifyName
        let ca = this.tlsCa
        this.submitTask("conn:auto", { =>
            sleep(Duration.millisecond * 1500)
            let failure = this.conn.connect(profile, mode, master, tlsEn, verifyName, ca)
            if (failure.size > 0) {
                return "ERR|" + failure
            }
            return "OK|" + profile.label() + "|" + this.conn.serverSummary() + "|" + this.conn.dbsize().toString()
        })
    }

    private func applyConnResult(value: String) {
        if (value.startsWith("ERR|")) {
            this.stateText = "杩炴帴澶辫触锛?{value[4..]}"
            this.detailText = ""
            this.logEvent("E", "conn", this.stateText)
            return
        }
        let parts = value.split("|")
        if (parts.size < 4) {
            this.stateText = "杩炴帴澶辫触锛氱粨鏋滃紓甯?
            return
        }
        this.stateText = "宸茶繛鎺?${parts[1]}"
        this.detailText = "${parts[2]} 路 keys=${parts[3]}"
        let profile = ConnProfile("", this.host.trimAscii(), parsePortText(this.port), parseCount(this.dbText),
            this.password)
        this.profiles = upsertProfile(this.profiles, profile)
        saveProfiles(this.profiles)
        this.refreshProfileLabels()
        this.loadServerInfo()
        this.logEvent("I", "conn", this.stateText)
    }

    private func doDisconnect(): Unit {
        if (!this.conn.connected) {
            this.stateText = "鏈繛鎺?
            this.detailText = ""
            return
        }
        this.conn.close()
        this.pubsub.close()
        this.stateText = "鏈繛鎺?
        this.detailText = ""
        this.serverLines = ArrayList<String>()
        this.serverTrend = ""
        this.serverTrendModel.clear()
        this.logEvent("I", "conn", "宸叉柇寮€杩炴帴")
    }

    private func doSelectDb(db: Int64): Unit {
        if (db < 0) {
            this.stateText = "DB 搴忓彿鏃犳晥"
            return
        }
        this.dbText = db.toString()
        if (!this.conn.connected) {
            this.stateText = "鏈繛鎺?
            return
        }
        let profile = ConnProfile("", this.host.trimAscii(), parsePortText(this.port), db, this.password)
        let failure = this.conn.connect(profile, this.connMode, this.masterName, this.tlsEnabled, this.tlsVerifyName, this.tlsCa)
        if (failure.size > 0) {
            this.stateText = "杩炴帴澶辫触锛?{failure}"
            return
        }
        saveCredential(credentialRef(profile), profile.password)
        this.conn.setReadOnly(this.readOnly)
        this.stateText = "宸茶繛鎺?${profile.label()}"
        this.detailText = "${this.conn.serverSummary()} 路 keys=${this.conn.dbsize()}"
    }

    private func loadAndConnect(profile: ConnProfile): Unit {
        this.applyProfile(profile)
        this.doConnect()
    }

    private func scanFirst(): Unit {
        if (!this.conn.connected) {
            this.stateText = "鏈繛鎺?
            return
        }
        let pattern = scanMatch(this.scanPattern.trimAscii())
        this.submitTask("keys:scan:first", { =>
            let page = scanKeys(this.conn, pattern, "0", 200)
            this.pendingKind = "page"
            this.pendingCursor = page.cursor
            this.pendingKeys = page.keys
            return "OK"
        })
    }

    private func scanMore(): Unit {
        if (!this.conn.connected) {
            this.stateText = "鏈繛鎺?
            return
        }
        if (this.scanCursor == "0") {
            return
        }
        let cursor = this.scanCursor
        let pattern = scanMatch(this.scanPattern.trimAscii())
        this.submitTask("keys:scan:more", { =>
            let page = scanKeys(this.conn, pattern, cursor, 200)
            this.pendingKind = "more"
            this.pendingCursor = page.cursor
            this.pendingKeys = page.keys
            return "OK"
        })
    }

    private func applyScanFirst(): Unit {
        this.keyModel.reset()
        this.keyModel.append(toKeyRows(this.pendingKeys), this.pendingCursor, this.pendingCursor == "0")
        this.scanCursor = this.pendingCursor
        this.rebuildKeyViews()
        this.selectedKey = ""
        this.previewType = ""
        this.previewSize = ""
        this.previewBody = ""
    }

    private func applyScanMore(): Unit {
        this.keyModel.append(toKeyRows(this.pendingKeys), this.pendingCursor, this.pendingCursor == "0")
        this.scanCursor = this.pendingCursor
        this.rebuildKeyViews()
    }

    /** 閲嶆柊璁＄畻鍒楄〃 / 鏍戜袱绉嶈鍥撅細鍏堟寜褰撳墠杈撳叆鏈湴杩囨护锛屽啀鎸夊睍寮€闆嗗悎鎽婂钩鐩綍鏍戙€?*/
    private func rebuildKeyViews(): Unit {
        let rows = this.currentKeyRows()
        let flat = ArrayList<String>()
        for (row in rows) {
            flat.add(row.key)
        }
        this.keys = flat
        this.treeItems = treeItemList(flattenIndex(buildKeyIndex(rows), this.expandedPaths))
    }

    private func treeItemList(rows: Array<KeyTreeRow>): ArrayList<KeyTreeRow> {
        let out = ArrayList<KeyTreeRow>()
        for (row in rows) {
            out.add(row)
        }
        return out
    }

    private func currentKeyRows(): Array<KeyRow> {
        let needle = this.scanPattern.trimAscii()
        let filtered = if (hasWildcard(needle)) { this.keyModel.filteredBy("") } else { this.keyModel.filteredBy(needle) }
        return filtered.all()
    }

    private func toggleKeyPath(path: String): Unit {
        this.expandedPaths = accordionToggle(this.expandedPaths, path)
        this.treeItems = treeItemList(flattenIndex(buildKeyIndex(this.currentKeyRows()), this.expandedPaths))
    }

    private func toggleKeyMode(): Unit {
        this.keyMode = if (this.keyMode == "tree") { "list" } else { "tree" }
    }

    private func reloadHistory(): Unit {
        match (appContext) {
            case Some(ctx) => this.history = loadHistory(ctx)
            case None => ()
        }
    }

    private func reloadShortcuts(): Unit {
        this.shortcuts = loadShortcutStats()
        this.shortcutHints = arrayToList(this.shortcuts.top(5))
    }

    private func refreshSuggestions(value: String): Unit {
        this.suggestions = arrayToList(completeInput(value, REDIS_COMMANDS, this.keys.toArray()))
    }

    private func applySuggestion(candidate: String): Unit {
        this.cmdText = replaceLastToken(this.cmdText, candidate)
        this.refreshSuggestions(this.cmdText)
    }

    private func recordCommand(line: String): Unit {
        this.shortcuts.record(line, DateTime.now().toUnixTimeStamp().toNanoseconds() / 1000000)
        saveShortcutStats(this.shortcuts)
        this.shortcutHints = arrayToList(this.shortcuts.top(5))
    }

    func timeText(): String {
        let seconds = (DateTime.now().toUnixTimeStamp().toSeconds() + 8 * 3600) % 86400
        let h = seconds / 3600
        let m = (seconds % 3600) / 60
        let s = seconds % 60
        return pad2(h) + ":" + pad2(m) + ":" + pad2(s)
    }

    func pad2(value: Int64): String {
        return if (value < 10) { "0" + value.toString() } else { value.toString() }
    }

    private func loadServerInfo(): Unit {
        if (!this.conn.connected) {
            return
        }
        this.submitTask("server:info", { =>
            let info = this.conn.run("INFO", ArrayList<String>())
            if (info.startsWith("ERR")) {
                return "ERR|" + info
            }
            this.pendingSnapshot = Some(parseInfo(info))
            return "OK"
        })
    }

    private func applyServerInfo(value: String): Unit {
        if (value.startsWith("ERR|")) {
            return
        }
        match (this.pendingSnapshot) {
            case Some(snapshot) =>
                let lines = ArrayList<String>()
                let version = if (snapshot.version.size > 0) { snapshot.version } else { "unknown" }
                lines.add("Redis ${version} 路 ${snapshot.mode} 路 ${snapshot.role}")
                lines.add("杩愯 ${snapshot.uptimeSeconds}s 路 瀹㈡埛绔?${snapshot.connectedClients} 路 鍓湰 ${snapshot.replicas}")
                lines.add("鍐呭瓨 ${formatBytes(snapshot.usedMemory)} / ${formatBytes(snapshot.maxMemory)} 路 纰庣墖鐜?${fmtRatio(snapshot.memFragmentation)}")
                lines.add("鍛戒腑鐜?${fmtPercent(snapshot.hitRate)} 路 hits ${snapshot.hits} / misses ${snapshot.misses}")
                lines.add("闈炵┖ DB ${visibleKeyspaces(snapshot.keyspaces.toArray()).size} 涓?)
                this.serverLines = lines
                let ops = numericInt(snapshot.value("Stats", "instantaneous_ops_per_sec"))
                this.serverTrendModel.push(TrendSample(snapshot.usedMemory, ops, DateTime.now().toUnixTimeStamp().toSeconds()))
                this.serverTrend = this.buildTrendText()
            case None => ()
        }
    }

    private func buildTrendText(): String {
        let levels = "鈻佲杺鈻冣杽鈻呪枂鈻団枅"
        let runes = levels.toRuneArray()
        var out = "鍐呭瓨瓒嬪娍 "
        var i: Int64 = 0
        while (i < this.serverTrendModel.size()) {
            let ratio = this.serverTrendModel.ratioAt(i, "memory")
            var index = Int64(ratio * 8.0)
            if (index > 7) {
                index = 7
            }
            if (index < 0) {
                index = 0
            }
            out = out + runes[index].toString()
            i += 1
        }
        return out + "  锛?{this.serverTrendModel.size()} 娆￠噰鏍凤級"
    }

    private func fmtPercent(value: Float64): String {
        if (value < 0.0) {
            return "鈥?
        }
        return (Int64(value * 100.0 + 0.5)).toString() + "%"
    }

    private func fmtRatio(value: Float64): String {
        if (value < 0.0) {
            return "鈥?
        }
        let scaled = Int64(value * 100.0 + 0.5)
        return (scaled / 100).toString() + "." + pad2(scaled % 100)
    }

    private func loadSettings(): Unit {
        let raw = readPreference("redis_easy_settings", "settings.v1")
        let parsed = parseSettingsDocument(raw)
        this.settingsDoc = parsed.doc
        this.syncSettingsState()
        this.settingsStatus = if (parsed.damaged) { "璁剧疆鏂囦欢鎹熷潖锛屽凡鍥炶惤榛樿鍊? } else { "" }
    }

    private func settingsValue(key: String): String {
        return resolveSettingValue(this.settingsDoc, key, "", ArrayList<SettingValue>())
    }

    private func syncSettingsState(): Unit {
        this.themeMode = normalizeThemeMode(this.settingsValue(KEY_THEME))
        applyThemeMode(this.themeMode)
        this.themeVersion = this.themeVersion + 1
        this.monoFont = this.settingsValue(KEY_MONO_FONT)
        this.timeDisplay = this.settingsValue(KEY_TIME_DISPLAY)
        this.binaryDisplay = this.settingsValue(KEY_BINARY_DISPLAY)
        this.dangerConfirm = this.settingsValue(KEY_DANGER_CONFIRM)
        this.refreshSeconds = parseRefreshSeconds(this.settingsValue(KEY_REFRESH_INTERVAL))
        this.refreshIntervalText = this.refreshSeconds.toString()
    }

    private func saveSettings(): Unit {
        writePreference("redis_easy_settings", "settings.v1", serializeSettings(this.settingsDoc))
    }

    private func applySettingValue(key: String, value: String): Unit {
        let outcome = validateSetting(this.settingsDoc, key, value, "", ArrayList<SettingValue>())
        if (!outcome.ok) {
            this.settingsStatus = outcome.reason
            return
        }
        applySettingUpdate(this.settingsDoc, key, value, "", ArrayList<SettingValue>())
        this.saveSettings()
        this.syncSettingsState()
        this.settingsStatus = if (key == KEY_REFRESH_INTERVAL) {
            "鍒锋柊闂撮殧锛? + refreshLabel(this.refreshSeconds)
        } else {
            "宸叉洿鏂?" + key
        }
        if (this.refreshSeconds > 0) {
            this.lastRefreshMs = 0
            this.ensureTick()
        }
        this.logEvent("I", "ui", this.settingsStatus)
    }

    private func setRefreshInterval(raw: String): Unit {
        this.refreshIntervalText = raw
    }

    private func resetAppearanceSettings(): Unit {
        resetSettingGroup(this.settingsDoc, appearanceKeys())
        this.saveSettings()
        this.syncSettingsState()
        this.settingsStatus = "宸查噸缃瑙傝缃?
    }

    private func runSelfCheck(): Unit {
        this.submitTask("diag:run", { =>
            this.pendingDiagLines = runSelfChecks(this.conn)
            return "OK"
        })
    }

    private func applySelfCheck(): Unit {
        this.diagLines = this.pendingDiagLines
        var failed: Int64 = 0
        for (line in this.diagLines) {
            if (line.startsWith("鉁?)) {
                failed = failed + 1
            }
        }
        this.diagStatus = "鑷瀹屾垚 路 ${this.diagLines.size} 椤癸紝澶辫触 ${failed} 椤?
        this.logEvent("I", "app", this.diagStatus)
    }

    private func logEvent(level: String, category: String, message: String): Unit {
        this.logBuffer.record(level, category, message, DateTime.now().toUnixTimeStamp().toSeconds())
        this.refreshLogView()
    }

    private func refreshLogView(): Unit {
        let entries = this.logBuffer.entries()
        let lines = ArrayList<String>()
        let start = if (entries.size > 200) { entries.size - 200 } else { 0 }
        var i = start
        while (i < entries.size) {
            let entry = entries[i]
            lines.add(timeOfEpoch(entry.time) + " " + entry.level + " " + entry.category + "  " + entry.message)
            i += 1
        }
        this.logLines = lines
        this.logCount = this.logBuffer.size()
    }

    private func timeOfEpoch(seconds: Int64): String {
        let local = (seconds + 8 * 3600) % 86400
        return pad2(local / 3600) + ":" + pad2((local % 3600) / 60) + ":" + pad2(local % 60)
    }

    private func clearLog(): Unit {
        this.logBuffer.clear()
        this.refreshLogView()
    }

    private func loadFeedback(): Unit {
        this.submitTask("feedback:load", { =>
            let fetch = fetchIssues()
            this.pendingFeedbackLines = fetch.lines
            this.pendingFeedbackError = fetch.error
            return "OK"
        })
    }

    private func applyFeedback(): Unit {
        if (this.pendingFeedbackError.size > 0) {
            this.feedbackStatus = this.pendingFeedbackError
            this.feedbackLines = ArrayList<String>()
            this.logEvent("E", "app", "鍙嶉鍔犺浇澶辫触锛? + this.pendingFeedbackError)
            return
        }
        this.feedbackAll = this.pendingFeedbackLines
        this.feedbackStatus = "鍏?${this.feedbackAll.size} 鏉?issue"
        this.rebuildFeedback()
    }

    private func rebuildFeedback(): Unit {
        let needle = this.feedbackInput.trimAscii()
        let lines = ArrayList<String>()
        for (item in this.feedbackAll) {
            if (needle.size == 0 || item.contains(needle)) {
                lines.add(item)
            }
        }
        this.feedbackLines = lines
    }

    private func setFeedbackInput(value: String): Unit {
        this.feedbackInput = value
        this.rebuildFeedback()
    }

    private func maybeRefreshServer(): Unit {
        if (this.refreshSeconds <= 0 || !this.conn.connected) {
            return
        }
        let now = DateTime.now().toUnixTimeStamp().toNanoseconds() / 1000000
        if (now - this.lastRefreshMs < this.refreshSeconds * 1000) {
            return
        }
        this.lastRefreshMs = now
        this.loadServerInfo()
    }

    /** 寤虹珛璁㈤槄杩炴帴骞舵仮澶嶆棦鏈夎闃咃紱鍦ㄨ繛鎺ユ垚鍔熷悗鐨勫悗鍙颁换鍔￠噷璋冪敤銆?*/
    private func openSubscriptions(profile: ConnProfile): Unit {
        let problem = this.pubsub.ensure(profile.host, profile.port, profile.password, this.connMode,
            this.masterName, this.tlsEnabled, this.tlsVerifyName, this.tlsCa)
        if (problem.size > 0) {
            this.pendingSubStatus = "璁㈤槄杩炴帴澶辫触锛? + problem
            return
        }
        for (item in this.subscriptions.all()) {
            let failed = this.pubsub.subscribe(item.kind, item.name)
            if (failed.size > 0) {
                this.pendingSubStatus = failed
            }
        }
    }

    private func drainSubscriptions(): Unit {
        let events = this.pubsub.drain()
        if (events.size > 0) {
            if (this.subPaused) {
                this.subPausedCount = this.subPausedCount + events.size
            } else {
                for (event in events) {
                    this.subLog.add(PubMessage(event.kind, event.channel, "", event.message, this.timeText()))
                }
                while (this.subLog.size > 200) {
                    this.subLog.remove(at: 0)
                }
                this.rebuildSubMessages()
            }
        }
        if (this.pendingSubStatus.size > 0) {
            this.subStatus = this.pendingSubStatus
            this.pendingSubStatus = ""
        }
    }

    private func rebuildSubMessages(): Unit {
        let filtered = filterMessages(this.subLog.toArray(), "", this.subFilter)
        let lines = ArrayList<String>()
        for (msg in filtered) {
            let prefix = if (msg.isPatternHit()) { "[妯″紡] " } else { "" }
            let payload = if (msg.payload.size > 200) { msg.payload[..200] + "鈥? } else { msg.payload }
            lines.add(msg.time + "  " + prefix + msg.channel + "  路  " + payload)
        }
        this.subMessages = lines
    }

    private func refreshSubLabels(): Unit {
        let labels = ArrayList<String>()
        let keys = ArrayList<String>()
        let kinds = ArrayList<String>()
        let names = ArrayList<String>()
        for (item in this.subscriptions.all()) {
            labels.add(if (item.kind == SUB_PATTERN) { "[妯″紡] " + item.name } else { item.name })
            keys.add(item.key())
            kinds.add(item.kind)
            names.add(item.name)
        }
        this.subLabels = labels
        this.subKeys = keys
        this.subKinds = kinds
        this.subNames = names
    }

    private func subscribeChannel(): Unit {
        let name = this.subInput.trimAscii()
        if (name.size == 0) {
            return
        }
        let kind = if (this.subPatternMode) { SUB_PATTERN } else { SUB_EXACT }
        if (this.subscriptions.add(kind, name)) {
            let problem = this.pubsub.subscribe(kind, name)
            this.subStatus = if (problem.size > 0) { problem } else { "宸茶闃?" + name }
            this.refreshSubLabels()
            this.ensureTick()
        }
        this.subInput = ""
    }

    private func unsubscribeAt(index: Int64): Unit {
        if (index < 0 || index >= this.subNames.size) {
            return
        }
        let kind = this.subKinds[index]
        let name = this.subNames[index]
        this.subscriptions.remove(kind, name)
        this.pubsub.unsubscribe(kind, name)
        this.refreshSubLabels()
        this.subStatus = "宸插彇娑堣闃?" + name
    }

    private func toggleSubPause(): Unit {
        this.subPaused = !this.subPaused
        if (!this.subPaused) {
            this.subPausedCount = 0
            this.rebuildSubMessages()
        }
    }

    private func switchPubTab(tab: String): Unit {
        this.pubTab = tab
        if (tab == "stream" && this.streamKeyLabels.size == 0) {
            this.loadStreamKeys()
        }
    }

    private func loadStreamKeys(): Unit {
        if (!this.conn.connected) {
            this.streamStatus = "鏈繛鎺?
            return
        }
        this.submitTask("stream:keys", { =>
            this.pendingStreamStats = this.conn.streamKeyStats(100)
            return "OK"
        })
    }

    private func applyStreamKeys(): Unit {
        let labels = ArrayList<String>()
        let names = ArrayList<String>()
        for (stat in this.pendingStreamStats) {
            labels.add(stat.name + "  路 len " + stat.len.toString() + "  路 groups " + stat.groups.toString())
            names.add(stat.name)
        }
        this.streamKeyLabels = labels
        this.streamNames = names
        this.streamStatus = "鍏?${this.pendingStreamStats.size} 涓?stream"
    }

    private func selectStreamAt(index: Int64): Unit {
        if (index < 0 || index >= this.streamNames.size) {
            return
        }
        this.streamSelected = this.streamNames[index]
        this.streamKeyInput = this.streamSelected
        this.streamRaw = ArrayList<StreamEntry>()
        this.streamLastId = ""
        this.loadStreamPage(false)
    }

    private func loadStreamPage(more: Bool): Unit {
        let key = this.streamSelected
        if (key.size == 0) {
            return
        }
        let start = if (more && this.streamLastId.size > 0) { this.streamLastId } else { "-" }
        this.submitTask("stream:entries", { =>
            this.pendingStreamEntries = this.conn.streamEntries(key, start, "+", 50)
            this.pendingStreamMore = more
            return "OK"
        })
    }

    private func applyStreamEntries(): Unit {
        let incoming = this.pendingStreamEntries
        let merged = if (this.pendingStreamMore) {
            mergeNewEntries(this.streamRaw.toArray(), incoming)
        } else {
            incoming
        }
        this.streamRaw = ArrayList<StreamEntry>()
        for (entry in merged) {
            this.streamRaw.add(entry)
        }
        if (incoming.size > 0) {
            this.streamLastId = incoming[incoming.size - 1].id
        }
        this.streamCanMore = incoming.size >= 50
        this.rebuildStreamLines()
    }

    private func rebuildStreamLines(): Unit {
        let lines = ArrayList<String>()
        for (entry in this.streamRaw) {
            var fields = ""
            for (pair in entry.fields) {
                if (pair.size >= 2) {
                    if (fields.size > 0) {
                        fields = fields + "  "
                    }
                    fields = fields + pair[0] + "=" + pair[1]
                }
            }
            lines.add(entry.id + "  " + fields)
        }
        this.streamEntries = lines
    }

    private func parseStreamFields(text: String): Array<FieldPair> {
        let pairs = ArrayList<FieldPair>()
        for (token in text.split(" ")) {
            let part = token.trimAscii()
            if (part.size == 0) {
                continue
            }
            let eq = part.toRuneArray()
            var pos: Int64 = -1
            var i: Int64 = 0
            while (i < eq.size) {
                if (eq[i] == r'=') {
                    pos = i
                    break
                }
                i += 1
            }
            if (pos <= 0) {
                continue
            }
            let fieldBuilder = StringBuilder()
            var k: Int64 = 0
            while (k < pos) {
                fieldBuilder.append(eq[k])
                k += 1
            }
            let valueBuilder = StringBuilder()
            k = pos + 1
            while (k < eq.size) {
                valueBuilder.append(eq[k])
                k += 1
            }
            pairs.add(FieldPair(fieldBuilder.toString(), valueBuilder.toString()))
        }
        return pairs.toArray()
    }

    private func xaddStream(): Unit {
        let key = if (this.streamKeyInput.trimAscii().size > 0) { this.streamKeyInput.trimAscii() } else { this.streamSelected }
        let fields = this.parseStreamFields(this.streamFields)
        let problem = validateXadd(key, fieldPairsToArgs(fields))
        if (problem.size > 0) {
            this.streamStatus = problem
            return
        }
        let command = xaddCommand(key, fieldPairsToArgs(fields))
        this.submitTask("stream:xadd", { =>
            this.pendingStreamStatus = this.conn.executeArrayCommand(command)
            return "OK"
        })
    }

    private func applyStreamXadd(): Unit {
        let reply = this.pendingStreamStatus
        if (reply.startsWith("ERR")) {
            this.streamStatus = reply
            return
        }
        this.streamStatus = "宸茶拷鍔?" + reply
        this.streamFields = ""
        if (this.streamSelected.size > 0) {
            this.loadStreamPage(false)
        } else {
            this.loadStreamKeys()
        }
    }

    private func publishMessage(): Unit {
        let channel = this.pubChannel.trimAscii()
        let payload = this.pubPayload
        let problem = validatePublish(channel, payload)
        if (problem.size > 0) {
            this.subStatus = problem
            return
        }
        this.pendingPublishChannel = channel
        this.pendingPublishPayload = payload
        this.submitTask("pubsub:publish", { =>
            let args = ArrayList<String>()
            args.add(channel)
            args.add(payload)
            let reply = this.conn.run("PUBLISH", args)
            if (reply.startsWith("ERR")) {
                return "ERR|" + reply
            }
            return "OK|" + reply
        })
    }

    private func applyPublish(value: String): Unit {
        if (value.startsWith("ERR|")) {
            this.subStatus = value["ERR|".size..]
            return
        }
        let receivers = parseCount(value["OK|".size..])
        let receipt = PublishReceipt(this.pendingPublishChannel, this.pendingPublishPayload, receivers, this.timeText())
        let next = rememberPublish(this.publishLog.toArray(), receipt, 5)
        this.publishLog = ArrayList<PublishReceipt>()
        for (item in next) {
            this.publishLog.add(item)
        }
        let lines = ArrayList<String>()
        for (item in this.publishLog) {
            lines.add(item.summary() + " 路 " + item.detail())
        }
        this.pubReceipts = lines
        this.subStatus = "宸插彂甯冨埌 " + this.pendingPublishChannel + "锛?{receivers} 涓闃呯锛?
        this.pubPayload = ""
        this.logEvent("I", "data", this.subStatus)
    }

    private func runCommand(): Unit {
        let line = this.cmdText.trimAscii()
        if (line.size == 0) {
            return
        }
        this.cmdText = ""
        this.suggestions = ArrayList<String>()
        if (!this.conn.connected) {
            this.appendConsole(ConsoleLine("> " + line, "cmd", 0))
            this.appendConsole(ConsoleLine("鏈繛鎺?, "err", 0))
            return
        }
        this.submitTask("console:run", { =>
            let execution = consoleRun(line, { args => ConnCommandExecutor(this.conn).execute(args) }, this.readOnly)
            this.pendingConsole = Some(execution)
            this.pendingConsoleLine = line
            return "OK"
        })
    }

    private func applyConsoleRun(): Unit {
        match (this.pendingConsole) {
            case Some(execution) =>
                var hasCommand = false
                for (item in execution.lines) {
                    if (item.kind == "cmd") {
                        hasCommand = true
                    }
                }
                if (!hasCommand) {
                    this.appendConsole(ConsoleLine("> " + this.pendingConsoleLine, "cmd", 0))
                }
                for (item in execution.lines) {
                    this.appendConsole(item)
                }
                this.appendConsole(ConsoleLine("鑰楁椂 ${execution.elapsedMs} ms", "note", 0))
                if (execution.ok) {
                    this.recordCommand(this.pendingConsoleLine)
                }
            case None => ()
        }
        this.history = pushHistory(this.history, this.pendingConsoleLine)
        match (appContext) {
            case Some(ctx) => saveHistory(ctx, this.history)
            case None => ()
        }
    }

    private func appendConsole(item: ConsoleLine): Unit {
        let next = ArrayList<ConsoleLine>()
        let start = if (this.consoleLines.size > 500) { this.consoleLines.size - 500 } else { 0 }
        var i = start
        while (i < this.consoleLines.size) {
            next.add(this.consoleLines[i])
            i += 1
        }
        next.add(item)
        this.consoleLines = next
    }

    private func reuseHistory(line: String): Unit {
        this.cmdText = line
        this.refreshSuggestions(line)
    }

    private func selectKey(key: String): Unit {
        this.selectedKey = key
        this.previewType = ""
        this.previewSize = ""
        this.previewBody = ""
        this.previewNote = ""
        this.previewFormat = ""
        this.previewFormatIds = ArrayList<String>()
        this.previewFormatLabels = ArrayList<String>()
        this.previewCanLoadAll = false
        this.previewEditable = false
        this.previewRawType = ""
        this.editText = ""
        this.submitTask("keys:preview", { =>
            let rawType = keyType(this.conn, key)
            let state = this.viewer.open(this.conn, key)
            this.pendingRawType = rawType
            this.pendingState = Some(state)
            return "OK"
        })
    }

    private func applyPreview(): Unit {
        match (this.pendingState) {
            case Some(state) => this.applyPreviewState(state)
            case None => ()
        }
    }

    private func applyPreviewState(state: FormatState): Unit {
        this.previewType = valueSummary(state)
        this.previewSize = ""
        this.previewBody = valueBody(state)
        this.previewNote = valueNote(state)
        this.previewFormat = state.format
        this.previewFormatIds = valueFormatIds(state)
        this.previewFormatLabels = valueFormatLabels(state)
        this.previewCanLoadAll = state.canLoadAll
        this.previewRawType = this.pendingRawType
        this.previewEditable = this.pendingRawType == "string" && state.format == F_TEXT && !state.truncated
        this.editText = if (this.previewEditable) { state.text } else { "" }
    }

    private func toggleReadOnly(): Unit {
        this.readOnly = !this.readOnly
        this.stateText = if (this.readOnly) { "鍙妯″紡" } else { "鍙啓妯″紡" }
        if (this.conn.connected) {
            this.conn.setReadOnly(this.readOnly)
        }
    }

    private func saveEditedValue(): Unit {
        if (!this.previewEditable || this.selectedKey.size == 0) {
            return
        }
        let key = this.selectedKey
        let value = this.editText
        let readOnly = this.readOnly
        this.submitTask("keys:preview:save", { =>
            let problem = writeStringValue(this.conn, key, value, readOnly)
            if (problem.size > 0) {
                return problem
            }
            return "OK"
        })
    }

    /** 瑙嗗浘鍒囨崲鍙噸娓叉煋宸插姞杞藉瓧鑺傦紝涓嶅彂浠讳綍鏈嶅姟绔懡浠ゃ€?*/
    private func switchPreviewFormat(formatId: String): Unit {
        if (this.selectedKey.size == 0) {
            return
        }
        this.applyPreviewState(this.viewer.switchTo(formatId))
    }

    private func loadAllPreview(): Unit {
        if (this.selectedKey.size == 0) {
            return
        }
        this.submitTask("keys:preview:loadall", { =>
            let state = this.viewer.loadAll()
            this.pendingState = Some(state)
            return "OK"
        })
    }

    private func dropProfile(profile: ConnProfile): Unit {
        removeCredential(credentialRef(profile))
        this.profiles = removeProfile(this.profiles, profile)
        saveProfiles(this.profiles)
        this.refreshProfileLabels()
    }

    /** 鎶婅繛鎺ユ。妗堟槧灏勬垚灞曠ず鏍囩锛屼緵 ConnPane 瀛愮粍浠舵寜涓嬫爣鍥炶皟銆?*/
    private func refreshProfileLabels(): Unit {
        let labels = ArrayList<String>()
        for (profile in this.profiles) {
            labels.add(profile.label())
        }
        this.profileLabels = labels
        this.refreshConnRows()
    }

    private func refreshConnRows(): Unit {
        let labels = ArrayList<String>()
        let groups = ArrayList<String>()
        for (profile in this.profiles) {
            labels.add(profile.label())
            groups.add(profile.group)
        }
        this.connRowsList = buildConnRows(labels, groups, this.folders, this.collapsedGroups)
    }

    private func createFolder(): Unit {
        this.folders.add("鏂囦欢澶? + (this.folders.size + 1).toString())
        saveFolders(this.folders)
        this.refreshConnRows()
    }

    private func beginRename(name: String): Unit {
        this.renamingFolder = name
        this.renameText = name
    }

    private func commitRename(): Unit {
        let oldName = this.renamingFolder
        let trimmed = this.renameText.trimAscii()
        this.renamingFolder = ""
        if (oldName.size == 0 || trimmed.size == 0 || trimmed == oldName) {
            return
        }
        for (folder in this.folders) {
            if (folder == trimmed) {
                return
            }
        }
        let next = ArrayList<String>()
        for (folder in this.folders) {
            if (folder == oldName) {
                next.add(trimmed)
            } else {
                next.add(folder)
            }
        }
        this.folders = next
        saveFolders(this.folders)
        for (profile in this.profiles) {
            if (profile.group == oldName) {
                profile.group = trimmed
            }
        }
        saveProfiles(this.profiles)
        let collapsed = ArrayList<String>()
        for (item in this.collapsedGroups) {
            if (item == oldName) {
                collapsed.add(trimmed)
            } else {
                collapsed.add(item)
            }
        }
        this.collapsedGroups = collapsed
        saveCollapsed(this.collapsedGroups)
        this.refreshConnRows()
    }

    private func deleteFolder(name: String): Unit {
        let next = ArrayList<String>()
        for (folder in this.folders) {
            if (folder != name) {
                next.add(folder)
            }
        }
        this.folders = next
        saveFolders(this.folders)
        for (profile in this.profiles) {
            if (profile.group == name) {
                profile.group = ""
            }
        }
        saveProfiles(this.profiles)
        let cols = ArrayList<String>()
        for (item in this.collapsedGroups) {
            if (item != name) {
                cols.add(item)
            }
        }
        this.collapsedGroups = cols
        saveCollapsed(this.collapsedGroups)
        this.refreshConnRows()
    }

    private func toggleFolder(name: String): Unit {
        let next = ArrayList<String>()
        var found = false
        for (item in this.collapsedGroups) {
            if (item == name) {
                found = true
            } else {
                next.add(item)
            }
        }
        if (!found) {
            next.add(name)
        }
        this.collapsedGroups = next
        saveCollapsed(this.collapsedGroups)
        this.refreshConnRows()
    }

    private func cycleGroup(index: Int64): Unit {
        if (index < 0 || index >= this.profiles.size) {
            return
        }
        let options = ArrayList<String>()
        options.add("")
        for (folder in this.folders) {
            options.add(folder)
        }
        let current = this.profiles[index].group
        var pos: Int64 = 0
        var i: Int64 = 0
        while (i < options.size) {
            if (options[i] == current) {
                pos = i
            }
            i += 1
        }
        let next = options[(pos + 1) % options.size]
        this.profiles[index].group = next
        saveProfiles(this.profiles)
        this.refreshConnRows()
    }

    private func moveEntry(index: Int64, dir: Int64): Unit {
        let target = index + dir
        if (index < 0 || target < 0 || index >= this.profiles.size || target >= this.profiles.size) {
            return
        }
        if (this.profiles[index].group != this.profiles[target].group) {
            return
        }
        let next = ArrayList<ConnProfile>()
        var i: Int64 = 0
        while (i < this.profiles.size) {
            if (i == index) {
                next.add(this.profiles[target])
            } else if (i == target) {
                next.add(this.profiles[index])
            } else {
                next.add(this.profiles[i])
            }
            i += 1
        }
        this.profiles = next
        saveProfiles(this.profiles)
        this.refreshConnRows()
    }

    private func exportProfiles(): Unit {
        saveProfiles(this.profiles)
        let result = exportProfilesToFile()
        if (result.startsWith("ERR")) {
            this.stateText = result
        } else {
            this.stateText = "宸插鍑猴細" + result
        }
    }

    private func importProfiles(): Unit {
        let result = importProfilesFromFile()
        if (result.startsWith("ERR")) {
            this.stateText = result
            return
        }
        this.folders = loadFolders()
        this.collapsedGroups = loadCollapsed()
        this.profiles = loadProfiles()
        this.refreshProfileLabels()
        this.stateText = "宸插鍏?
    }

    /** 褰撳墠瀵艰埅瀵瑰簲鐨勫紩鎿庡睆骞曟爣璇嗭紝鐢ㄤ簬鏂偣甯冨眬鍐崇瓥銆?*/
    private func shellScreen(): String {
        if (this.nav == NAV_KEYS) {
            return SCREEN_KEYS
        }
        if (this.nav == NAV_PUBSUB) {
            return SCREEN_PUBSUB
        }
        if (this.nav == NAV_CONSOLE) {
            return SCREEN_KEYS
        }
        return SCREEN_CONNS
    }

    /** 鏄惁杩涘叆瀹藉睆锛堝弻/涓夋爮锛夛紝鐢卞紩鎿?planFor 缁熶竴鍒ゅ畾锛岄€変腑鐘舵€佷笉鍥犲搴﹀彉鍖栬€岄噸缃€?*/
    private func applyWidth(width: Float64): Unit {
        this.widthVp = width
        let plan = planFor(width, this.shellScreen())
        this.wideFlag = plan.columns > 1
        this.threeCol = plan.columns >= 3
    }

    private func selectNav(key: String): Unit {
        this.nav = key
        let plan = planFor(this.widthVp, this.shellScreen())
        this.wideFlag = plan.columns > 1
        this.threeCol = plan.columns >= 3
    }

    /** 鍚姩 UI 绾跨▼ vsync 婊寸瓟锛圓nimator onFrame锛夛紝鐢ㄤ簬鍚庡彴浠诲姟缁撴灉鍥炰富绾跨▼鎺掔┖銆?*/
    /** 鎸夐渶鍚姩 vsync 婊寸瓟锛堜粎鍦ㄦ湁浜嬪湪閫旀椂杩愯锛岀┖闂插嵆鍋滐紝闄嶄綆鍔熻€楋級銆?*/
    private func ensureTick(): Unit {
        match (this.animator) {
            case Some(_) => return
            case None =>
                let opts = AnimatorOptions(duration: 16, easing: "linear", delay: 0,
                    fill: AnimatorFill.Forwards, direction: AnimatorDirection.Normal, iterations: -1,
                    begin: 0.0, end: 1.0)
                let anim = getUIContext().createAnimator(opts)
                anim.onFrame = { v => this.drainTasks() }
                anim.play()
                this.animator = Some(anim)
        }
    }

    private func stopTick(): Unit {
        match (this.animator) {
            case Some(anim) =>
                try {
                    anim.cancel()
                } catch (err: Exception) {
                    ()
                }
                this.animator = None
            case None => ()
        }
    }

    /** 鎻愪氦鍚庡彴浠诲姟骞剁‘淇濇淮绛斿湪杩愯銆?*/
    private func submitTask(scope: String, work: () -> String): Unit {
        this.tasks.submit(scope, work)
        this.ensureTick()
    }

    private func expandedList(): ArrayList<String> {
        let out = ArrayList<String>()
        for (path in this.expandedPaths) {
            out.add(path)
        }
        return out
    }

    @Builder
    func keyPaneView() {
        KeyPane(
            themeVersion: this.themeVersion,
            keys: this.keys,
            treeItems: this.treeItems,
            expanded: this.expandedList(),
            keyMode: this.keyMode,
            scanPattern: this.scanPattern,
            selectedKey: this.selectedKey,
            previewType: this.previewType,
            previewSize: this.previewSize,
            previewBody: this.previewBody,
            previewNote: this.previewNote,
            previewFormat: this.previewFormat,
            formatIds: this.previewFormatIds,
            formatLabels: this.previewFormatLabels,
            previewCanLoadAll: this.previewCanLoadAll,
            previewEditable: this.previewEditable,
            editText: this.editText,
            readOnly: this.readOnly,
            hasMore: this.scanCursor != "0",
            wide: this.wideFlag,
            onPatternChange: { value =>
                this.scanPattern = value
                this.rebuildKeyViews()
            },
            onScan: { => this.scanFirst() },
            onLoadMore: { => this.scanMore() },
            onSelect: { item => this.selectKey(item) },
            onToggleMode: { => this.toggleKeyMode() },
            onTogglePath: { path => this.toggleKeyPath(path) },
            onSwitchFormat: { formatId => this.switchPreviewFormat(formatId) },
            onLoadAll: { => this.loadAllPreview() },
            onEditChange: { value => this.editText = value },
            onSaveEdit: { => this.saveEditedValue() },
            onToggleReadOnly: { => this.toggleReadOnly() })
    }

    func build() {
        Row() {
            // ---- 宸︿晶瀵艰埅鏍?----
            NavRail(themeVersion: this.themeVersion, nav: this.nav, onSelect: { key => this.selectNav(key) }, wide: this.wideFlag)

            // ---- 鍙充晶涓诲尯 ----
            Column() {
                Row() {
                    Text(navTitle(this.nav))
                        .fontSize(17)
                        .fontColor(THEME_TEXT_PRIMARY)
                        .layoutWeight(1)
                    Text("浠撻 UI 路 M2")
                        .fontSize(11)
                        .fontColor(THEME_TEXT_TERTIARY)
                }
                .width(100.percent)
                .height(56)
                .padding(top: 0, right: 20, bottom: 0, left: 20)
                .backgroundColor(THEME_BG_SURFACE)
                .alignItems(VerticalAlign.Center)

                if (this.nav == NAV_CONN) {
                    ConnPane(
                        themeVersion: this.themeVersion,
                        stateText: this.stateText,
                        detailText: this.detailText,
                        host: this.host,
                        port: this.port,
                        dbText: this.dbText,
                        password: this.password,
                        rows: this.connRowsList,
                        folders: this.folders,
                        onHost: { value => this.host = value },
                        onPort: { value => this.port = value },
                        onDb: { value => this.dbText = value },
                        onPassword: { value => this.password = value },
                        onConnect: { => this.doConnect() },
                        onDisconnect: { => this.doDisconnect() },
                        onApplyDb: { => this.doSelectDb(parseCount(this.dbText)) },
                        onToggleFolder: { name => this.toggleFolder(name) },
                        onCreateFolder: { => this.createFolder() },
                        onDeleteFolder: { name => this.deleteFolder(name) },
                        onConnectEntry: { index => this.loadAndConnect(this.profiles[index]) },
                        onDeleteEntry: { index => this.dropProfile(this.profiles[index]) },
                        onCycleGroup: { index => this.cycleGroup(index) },
                        onMoveEntry: { index, dir => this.moveEntry(index, dir) },
                        onExport: { => this.exportProfiles() },
                        onImport: { => this.importProfiles() },
                        renamingFolder: this.renamingFolder,
                        renameText: this.renameText,
                        onBeginRename: { name => this.beginRename(name) },
                        onRenameText: { value => this.renameText = value },
                        onCommitRename: { => this.commitRename() },
                        mode: this.connMode,
                        masterName: this.masterName,
                        onMode: { value => this.connMode = value },
                        onMasterName: { value => this.masterName = value },
                        tlsEnabled: this.tlsEnabled,
                        tlsVerifyName: this.tlsVerifyName,
                        tlsCa: this.tlsCa,
                        onTls: { value => this.tlsEnabled = value },
                        onTlsVerifyName: { value => this.tlsVerifyName = value },
                        onTlsCa: { value => this.tlsCa = value },
                        serverLines: this.serverLines,
                        serverTrend: this.serverTrend,
                        onRefreshServer: { => this.loadServerInfo() })
                } else if (this.nav == NAV_CONSOLE) {
                    ConsolePane(
                        themeVersion: this.themeVersion,
                        lines: this.consoleLines,
                        history: this.history,
                        cmdText: this.cmdText,
                        suggestions: this.suggestions,
                        shortcutHints: this.shortcutHints,
                        onCmdChange: { value =>
                            this.cmdText = value
                            this.refreshSuggestions(value)
                        },
                        onRun: { => this.runCommand() },
                        onHistory: { item => this.reuseHistory(item) },
                        onSuggest: { item => this.applySuggestion(item) })
                } else if (this.nav == NAV_KEYS) {
                    if (this.threeCol) {
                        Row() {
                            Column() {
                                ConnSidebar(themeVersion: this.themeVersion, labels: this.profileLabels,
                                    onConnect: { index => this.loadAndConnect(this.profiles[index]) })
                            }
                            .width(220)
                            .height(100.percent)
                            this.keyPaneView()
                        }
                        .width(100.percent)
                        .layoutWeight(1)
                    } else {
                        this.keyPaneView()
                    }
                } else if (this.nav == NAV_PUBSUB) {
                    PubSubPane(
                        themeVersion: this.themeVersion,
                        tab: this.pubTab,
                        labels: this.subLabels,
                        messages: this.subMessages,
                        channelInput: this.subInput,
                        filterInput: this.subFilter,
                        patternMode: this.subPatternMode,
                        paused: this.subPaused,
                        pausedCount: this.subPausedCount,
                        status: this.subStatus,
                        streamKeyLabels: this.streamKeyLabels,
                        streamKeyInput: this.streamKeyInput,
                        streamSelected: this.streamSelected,
                        streamEntries: this.streamEntries,
                        streamFields: this.streamFields,
                        streamStatus: this.streamStatus,
                        streamCanMore: this.streamCanMore,
                        pubChannel: this.pubChannel,
                        pubPayload: this.pubPayload,
                        pubReceipts: this.pubReceipts,
                        onTab: { tab => this.switchPubTab(tab) },
                        onInput: { value => this.subInput = value },
                        onToggleMode: { => this.subPatternMode = !this.subPatternMode },
                        onSubscribe: { => this.subscribeChannel() },
                        onUnsubscribe: { index => this.unsubscribeAt(index) },
                        onFilter: { value =>
                            this.subFilter = value
                            this.rebuildSubMessages()
                        },
                        onTogglePause: { => this.toggleSubPause() },
                        onStreamKeyInput: { value => this.streamKeyInput = value },
                        onLoadStreamKeys: { => this.loadStreamKeys() },
                        onSelectStream: { index => this.selectStreamAt(index) },
                        onStreamFields: { value => this.streamFields = value },
                        onXadd: { => this.xaddStream() },
                        onLoadMoreStream: { => this.loadStreamPage(true) },
                        onPubChannel: { value => this.pubChannel = value },
                        onPubPayload: { value => this.pubPayload = value },
                        onPublish: { => this.publishMessage() })
                } else if (this.nav == NAV_SETTINGS) {
                    SettingsPane(
                        themeVersion: this.themeVersion,
                        themeMode: this.themeMode,
                        monoFont: this.monoFont,
                        timeDisplay: this.timeDisplay,
                        binaryDisplay: this.binaryDisplay,
                        dangerConfirm: this.dangerConfirm,
                        refreshInterval: this.refreshIntervalText,
                        readOnly: this.readOnly,
                        status: this.settingsStatus,
                        diagLines: this.diagLines,
                        diagStatus: this.diagStatus,
                        logLines: this.logLines,
                        logCount: this.logCount,
                        feedbackInput: this.feedbackInput,
                        feedbackStatus: this.feedbackStatus,
                        feedbackLines: this.feedbackLines,
                        onSet: { key, value => this.applySettingValue(key, value) },
                        onRefreshInterval: { value => this.setRefreshInterval(value) },
                        onToggleReadOnly: { => this.toggleReadOnly() },
                        onResetAppearance: { => this.resetAppearanceSettings() },
                        onRunDiag: { => this.runSelfCheck() },
                        onClearLog: { => this.clearLog() },
                        onFeedbackInput: { value => this.setFeedbackInput(value) },
                        onLoadFeedback: { => this.loadFeedback() })
                } else {
                    PlaceholderPane(title: navTitle(this.nav), hint: navHint(this.nav))
                }
            }
            .layoutWeight(1)
            .height(100.percent)
            .backgroundColor(THEME_BG_PAGE)
        }
        .width(100.percent)
        .height(100.percent)
        .backgroundColor(THEME_BG_PAGE)
        .onAreaChange({ oldArea, area => this.applyWidth(area.width.value) })
        .onAppear({ =>
            this.folders = loadFolders()
            this.collapsedGroups = loadCollapsed()
            this.profiles = loadProfiles()
            this.refreshProfileLabels()
            this.reloadHistory()
            this.reloadShortcuts()
            this.loadSettings()
            this.refreshLogView()
            if (lastProfileProblem.size > 0) {
                this.stateText = "杩炴帴閰嶇疆鎹熷潖锛屽凡浣跨敤榛樿閰嶇疆"
                this.logEvent("E", "conn", lastProfileProblem)
            }
            if (this.settingsStatus.size > 0) {
                this.logEvent("E", "ui", this.settingsStatus)
            }
        })
    }
}

