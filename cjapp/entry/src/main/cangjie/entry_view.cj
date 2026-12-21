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
import reddy_engine.*
import reddy_ui_core.TaskToken
import reddy_ui_core.{CONN_UNGROUPED, ConnRow, buildConnRows}
import std.collection.ArrayList

/**
 * 应用外壳（M2）：导航 + 连接页已经是可用的会话面板。
 *
 * 连接页：建连/断开、DB 切换、实例概览、最近连接（preferences 持久化）。
 * 其余面板仍是占位，按里程碑逐个替换。
 */

let NAV_CONN: String = "conn"
let NAV_KEYS: String = "keys"
let NAV_CONSOLE: String = "console"
let NAV_PUBSUB: String = "pubsub"
let NAV_SETTINGS: String = "settings"

func navTitle(nav: String): String {
    if (nav == NAV_CONN) {
        return "连接"
    }
    if (nav == NAV_KEYS) {
        return "键"
    }
    if (nav == NAV_CONSOLE) {
        return "终端"
    }
    if (nav == NAV_PUBSUB) {
        return "订阅 / 发布"
    }
    return "设置"
}

func navHint(nav: String): String {
    if (nav == NAV_KEYS) {
        return "连接后用 SCAN 浏览键空间。"
    }
    if (nav == NAV_CONSOLE) {
        return "命令行、历史与快捷键将在这里重建。"
    }
    if (nav == NAV_PUBSUB) {
        return "频道订阅与 Stream 消费组将在这里重建。"
    }
    if (nav == NAV_SETTINGS) {
        return "主题、显示偏好与握姿开关将在这里重建。"
    }
    return "连接列表、库切换与实例概览将在这里重建。"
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
    if (state.startsWith("已连接")) {
        return THEME_SUCCESS
    }
    if (state.startsWith("连接失败") || state == "端口无效") {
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
    var stateText: String = "未连接"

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
    var cmdText: String = ""

    @State
    var consoleLines: ArrayList<String> = ArrayList<String>()

    @State
    var history: ArrayList<String> = ArrayList<String>()

    @State
    var alertText: String = ""

    private let conn: RedisConn = RedisConn()
    private let tasks: UiTaskRunner = UiTaskRunner()

    // 后台 SCAN 结果暂存（工作线程写、vsync 排空后在 UI 线程读取）。
    private var pendingKind: String = ""
    private var pendingExact: String = ""
    private var pendingCursor: String = ""
    private var pendingKeys: ArrayList<String> = ArrayList<String>()
    private var pendingPreviewType: String = ""
    private var pendingPreviewSize: String = ""
    private var pendingPreviewBody: String = ""
    private var pendingConsole: ArrayList<String> = ArrayList<String>()
    private var pendingConsoleLine: String = ""
    private var reconnectInFlight: Bool = false

    private func applyProfile(profile: ConnProfile): Unit {
        this.host = profile.host
        this.port = profile.port.toString()
        this.dbText = profile.db.toString()
        this.password = profile.password
    }

    private func doConnect(): Unit {
        let port = parsePortText(this.port)
        if (port == 0) {
            this.stateText = "端口无效"
            this.detailText = ""
            return
        }
        let profile = ConnProfile("", this.host.trimAscii(), port, parseCount(this.dbText), this.password)
        this.stateText = "连接中…"
        this.detailText = ""
        // 连接 + INFO + DBSIZE 放到后台线程，UI 线程只负责提交与展示。
        this.submitTask("conn:open", { =>
            let failure = this.conn.connect(profile, this.connMode, this.masterName, this.tlsEnabled, this.tlsVerifyName, this.tlsCa)
            if (failure.size > 0) {
                return "ERR|" + failure
            }
            let summary = this.conn.serverSummary()
            let keys = this.conn.dbsize()
            return "OK|" + profile.label() + "|" + summary + "|" + keys.toString()
        })
    }

    /** 后台任务结果回主线程后的应用（由 vsync 滴答驱动）。 */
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
            } else if (token.scope == "console:run") {
                this.applyConsoleRun()
            } else if (token.scope == "conn:auto") {
                this.reconnectInFlight = false
                if (value.startsWith("OK|")) {
                    this.applyConnResult(value)
                } else {
                    this.stateText = "重连失败"
                }
            }
        })
        if (this.conn.lostConnection) {
            this.conn.lostConnection = false
            this.conn.connected = false
            this.stateText = "连接已断开，正在重连…"
            this.detailText = ""
            this.autoReconnect()
        }
        if (!this.tasks.isBusy()) {
            this.stopTick()
        }
    }

    /** 断线后自动重连一次（退避 1.5s）；用当前表单 + 拓扑 + TLS 重建会话。 */
    private func autoReconnect(): Unit {
        if (this.reconnectInFlight) {
            return
        }
        let port = parsePortText(this.port)
        if (port == 0) {
            this.stateText = "连接已断开"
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
            this.stateText = "连接失败：${value[4..]}"
            this.detailText = ""
            return
        }
        let parts = value.split("|")
        if (parts.size < 4) {
            this.stateText = "连接失败：结果异常"
            return
        }
        this.stateText = "已连接 ${parts[1]}"
        this.detailText = "${parts[2]} · keys=${parts[3]}"
        let profile = ConnProfile("", this.host.trimAscii(), parsePortText(this.port), parseCount(this.dbText),
            this.password)
        this.profiles = upsertProfile(this.profiles, profile)
        saveProfiles(this.profiles)
        this.refreshProfileLabels()
    }

    private func doDisconnect(): Unit {
        if (!this.conn.connected) {
            this.stateText = "未连接"
            this.detailText = ""
            return
        }
        this.conn.close()
        this.stateText = "未连接"
        this.detailText = ""
    }

    private func doSelectDb(db: Int64): Unit {
        if (db < 0) {
            this.stateText = "DB 序号无效"
            return
        }
        this.dbText = db.toString()
        if (!this.conn.connected) {
            this.stateText = "未连接"
            return
        }
        let profile = ConnProfile("", this.host.trimAscii(), parsePortText(this.port), db, this.password)
        let failure = this.conn.connect(profile, this.connMode, this.masterName, this.tlsEnabled, this.tlsVerifyName, this.tlsCa)
        if (failure.size > 0) {
            this.stateText = "连接失败：${failure}"
            return
        }
        this.stateText = "已连接 ${profile.label()}"
        this.detailText = "${this.conn.serverSummary()} · keys=${this.conn.dbsize()}"
    }

    private func loadAndConnect(profile: ConnProfile): Unit {
        this.applyProfile(profile)
        this.doConnect()
    }

    private func scanFirst(): Unit {
        if (!this.conn.connected) {
            this.stateText = "未连接"
            return
        }
        let pattern = this.scanPattern.trimAscii()
        this.submitTask("keys:scan:first", { =>
            if (pattern.size > 0 && !pattern.contains("*") && !pattern.contains("?")) {
                if (keyExists(this.conn, pattern)) {
                    this.pendingKind = "exact"
                    this.pendingExact = pattern
                    return "OK"
                }
            }
            let page = scanKeys(this.conn, pattern, "0", 200)
            this.pendingKind = "page"
            this.pendingCursor = page.cursor
            this.pendingKeys = page.keys
            return "OK"
        })
    }

    private func scanMore(): Unit {
        if (!this.conn.connected) {
            this.stateText = "未连接"
            return
        }
        if (this.scanCursor == "0") {
            return
        }
        let cursor = this.scanCursor
        let pattern = this.scanPattern.trimAscii()
        this.submitTask("keys:scan:more", { =>
            let page = scanKeys(this.conn, pattern, cursor, 200)
            this.pendingKind = "more"
            this.pendingCursor = page.cursor
            this.pendingKeys = page.keys
            return "OK"
        })
    }

    private func applyScanFirst(): Unit {
        if (this.pendingKind == "exact") {
            let only = ArrayList<String>()
            only.add(this.pendingExact)
            this.keys = only
            this.scanCursor = "0"
            this.selectKey(this.pendingExact)
            return
        }
        this.keys = this.pendingKeys
        this.scanCursor = this.pendingCursor
        this.selectedKey = ""
        this.previewType = ""
        this.previewSize = ""
        this.previewBody = ""
    }

    private func applyScanMore(): Unit {
        let merged = ArrayList<String>()
        for (item in this.keys) {
            merged.add(item)
        }
        for (item in this.pendingKeys) {
            merged.add(item)
        }
        this.keys = merged
        this.scanCursor = this.pendingCursor
    }

    private func reloadHistory(): Unit {
        match (appContext) {
            case Some(ctx) => this.history = loadHistory(ctx)
            case None => ()
        }
    }

    private func runCommand(): Unit {
        let line = this.cmdText.trimAscii()
        if (line.size == 0) {
            return
        }
        let prompt = "> " + line
        this.cmdText = ""
        if (!this.conn.connected) {
            this.appendConsole(prompt)
            this.appendConsole("ERR 未连接")
            return
        }
        this.appendConsole(prompt)
        this.submitTask("console:run", { =>
            let result = executeCommandLine(this.conn, line)
            let out = ArrayList<String>()
            if (result.lines.size == 0) {
                out.add("(empty)")
            }
            for (item in result.lines) {
                out.add(clipText(item, 400))
            }
            this.pendingConsole = out
            this.pendingConsoleLine = line
            return "OK"
        })
    }

    private func applyConsoleRun(): Unit {
        for (item in this.pendingConsole) {
            this.appendConsole(item)
        }
        this.history = pushHistory(this.history, this.pendingConsoleLine)
        match (appContext) {
            case Some(ctx) => saveHistory(ctx, this.history)
            case None => ()
        }
    }

    private func appendConsole(line: String): Unit {
        let next = ArrayList<String>()
        for (item in this.consoleLines) {
            next.add(item)
        }
        next.add(line)
        this.consoleLines = next
    }

    private func reuseHistory(line: String): Unit {
        this.cmdText = line
    }

    private func selectKey(key: String): Unit {
        this.selectedKey = key
        this.previewType = ""
        this.previewSize = ""
        this.previewBody = ""
        this.submitTask("keys:preview", { =>
            let preview = readPreview(this.conn, key)
            this.pendingPreviewType = preview.keyType
            this.pendingPreviewSize = preview.sizeText
            this.pendingPreviewBody = preview.body
            return "OK"
        })
    }

    private func applyPreview(): Unit {
        this.previewType = this.pendingPreviewType
        this.previewSize = this.pendingPreviewSize
        this.previewBody = this.pendingPreviewBody
    }

    private func dropProfile(profile: ConnProfile): Unit {
        this.profiles = removeProfile(this.profiles, profile)
        saveProfiles(this.profiles)
        this.refreshProfileLabels()
    }

    /** 把连接档案映射成展示标签，供 ConnPane 子组件按下标回调。 */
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
        this.folders.add("文件夹" + (this.folders.size + 1).toString())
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
            this.stateText = "已导出：" + result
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
        this.stateText = "已导入"
    }

    /** 当前导航对应的引擎屏幕标识，用于断点布局决策。 */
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

    /** 是否进入宽屏（双/三栏），由引擎 planFor 统一判定，选中状态不因宽度变化而重置。 */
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

    /** 启动 UI 线程 vsync 滴答（Animator onFrame），用于后台任务结果回主线程排空。 */
    /** 按需启动 vsync 滴答（仅在有事在途时运行，空闲即停，降低功耗）。 */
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

    /** 提交后台任务并确保滴答在运行。 */
    private func submitTask(scope: String, work: () -> String): Unit {
        this.tasks.submit(scope, work)
        this.ensureTick()
    }

    @Builder
    func keyPaneView() {
        KeyPane(
            keys: this.keys,
            scanPattern: this.scanPattern,
            selectedKey: this.selectedKey,
            previewType: this.previewType,
            previewSize: this.previewSize,
            previewBody: this.previewBody,
            hasMore: this.scanCursor != "0",
            wide: this.wideFlag,
            onPatternChange: { value => this.scanPattern = value },
            onScan: { => this.scanFirst() },
            onLoadMore: { => this.scanMore() },
            onSelect: { item => this.selectKey(item) })
    }

    func build() {
        Row() {
            // ---- 左侧导航栏 ----
            NavRail(nav: this.nav, onSelect: { key => this.selectNav(key) }, wide: this.wideFlag)

            // ---- 右侧主区 ----
            Column() {
                Row() {
                    Text(navTitle(this.nav))
                        .fontSize(17)
                        .fontColor(THEME_TEXT_PRIMARY)
                        .layoutWeight(1)
                    Text("仓颉 UI · M2")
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
                        onTlsCa: { value => this.tlsCa = value })
                } else if (this.nav == NAV_CONSOLE) {
                    ConsolePane(
                        lines: this.consoleLines,
                        history: this.history,
                        cmdText: this.cmdText,
                        onCmdChange: { value => this.cmdText = value },
                        onRun: { => this.runCommand() },
                        onHistory: { item => this.reuseHistory(item) })
                } else if (this.nav == NAV_KEYS) {
                    if (this.threeCol) {
                        Row() {
                            Column() {
                                ConnSidebar(labels: this.profileLabels,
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
                    PubSubPane()
                } else if (this.nav == NAV_SETTINGS) {
                    SettingsPane()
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
        })
    }
}
