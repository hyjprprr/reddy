package ohos_app_cangjie_entry

import kit.ArkUI.*
import kit.PerformanceAnalysisKit.Hilog
import ohos.arkui.state_macro_manage.*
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
    var dbText: String = "0"

    @State
    var stateText: String = "未连接"

    @State
    var detailText: String = ""

    @State
    var profiles: ArrayList<ConnProfile> = ArrayList<ConnProfile>()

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
        let failure = this.conn.connect(profile)
        if (failure.size > 0) {
            this.stateText = "连接失败：${failure}"
            this.detailText = ""
            return
        }
        this.stateText = "已连接 ${profile.label()}"
        let keys = this.conn.dbsize()
        this.detailText = "${this.conn.serverSummary()} · keys=${keys}"
        this.profiles = upsertProfile(this.profiles, profile)
        saveProfiles(this.profiles)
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
        let failure = this.conn.connect(profile)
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
        if (pattern.size > 0 && !pattern.contains("*") && !pattern.contains("?")) {
            if (keyExists(this.conn, pattern)) {
                let only = ArrayList<String>()
                only.add(pattern)
                this.keys = only
                this.scanCursor = "0"
                this.selectKey(pattern)
                return
            }
        }
        let page = scanKeys(this.conn, pattern, "0", 200)
        this.keys = page.keys
        this.scanCursor = page.cursor
        this.selectedKey = ""
        this.previewType = ""
        this.previewSize = ""
        this.previewBody = ""
    }

    private func scanMore(): Unit {
        if (!this.conn.connected) {
            this.stateText = "未连接"
            return
        }
        if (this.scanCursor == "0") {
            return
        }
        let page = scanKeys(this.conn, this.scanPattern.trimAscii(), this.scanCursor, 200)
        let merged = ArrayList<String>()
        for (item in this.keys) {
            merged.add(item)
        }
        for (item in page.keys) {
            merged.add(item)
        }
        this.keys = merged
        this.scanCursor = page.cursor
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
        if (!this.conn.connected) {
            this.appendConsole(prompt)
            this.appendConsole("ERR 未连接")
            this.cmdText = ""
            return
        }
        let result = executeCommandLine(this.conn, line)
        this.appendConsole(prompt)
        if (result.lines.size == 0) {
            this.appendConsole("(empty)")
        }
        for (item in result.lines) {
            this.appendConsole(clipText(item, 400))
        }
        this.cmdText = ""
        this.history = pushHistory(this.history, line)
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

    private func selectKey(key: String): Unit {        let preview = readPreview(this.conn, key)
        this.selectedKey = preview.key
        this.previewType = preview.keyType
        this.previewSize = preview.sizeText
        this.previewBody = preview.body
    }

    private func dropProfile(profile: ConnProfile): Unit {
        this.profiles = removeProfile(this.profiles, profile)
        saveProfiles(this.profiles)
    }

    func build() {
        Row() {
            // ---- 左侧导航栏 ----
            Column() {
                Text("R")
                    .fontSize(20)
                    .fontColor(THEME_ACCENT)
                    .width(52)
                    .height(52)
                    .backgroundColor(THEME_ACCENT_WASH)
                    .borderRadius(14)
                    .textAlign(TextAlign.Center)
                    .margin(bottom: 18)

                Text("连接")
                    .fontSize(12)
                    .fontColor(navCellFg(this.nav, NAV_CONN))
                    .width(64)
                    .height(48)
                    .textAlign(TextAlign.Center)
                    .backgroundColor(navCellBg(this.nav, NAV_CONN))
                    .borderRadius(12)
                    .onClick({ _ => this.nav = NAV_CONN })

                Text("键")
                    .fontSize(12)
                    .fontColor(navCellFg(this.nav, NAV_KEYS))
                    .width(64)
                    .height(48)
                    .textAlign(TextAlign.Center)
                    .backgroundColor(navCellBg(this.nav, NAV_KEYS))
                    .borderRadius(12)
                    .margin(top: 6)
                    .onClick({ _ => this.nav = NAV_KEYS })

                Text("终端")
                    .fontSize(12)
                    .fontColor(navCellFg(this.nav, NAV_CONSOLE))
                    .width(64)
                    .height(48)
                    .textAlign(TextAlign.Center)
                    .backgroundColor(navCellBg(this.nav, NAV_CONSOLE))
                    .borderRadius(12)
                    .margin(top: 6)
                    .onClick({ _ => this.nav = NAV_CONSOLE })

                Text("订阅")
                    .fontSize(12)
                    .fontColor(navCellFg(this.nav, NAV_PUBSUB))
                    .width(64)
                    .height(48)
                    .textAlign(TextAlign.Center)
                    .backgroundColor(navCellBg(this.nav, NAV_PUBSUB))
                    .borderRadius(12)
                    .margin(top: 6)
                    .onClick({ _ => this.nav = NAV_PUBSUB })

                Text("设置")
                    .fontSize(12)
                    .fontColor(navCellFg(this.nav, NAV_SETTINGS))
                    .width(64)
                    .height(48)
                    .textAlign(TextAlign.Center)
                    .backgroundColor(navCellBg(this.nav, NAV_SETTINGS))
                    .borderRadius(12)
                    .margin(top: 6)
                    .onClick({ _ => this.nav = NAV_SETTINGS })
            }
            .width(88)
            .height(100.percent)
            .padding(top: 18, right: 0, bottom: 18, left: 0)
            .backgroundColor(THEME_BG_RAIL)
            .alignItems(HorizontalAlign.Center)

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
                    Column() {
                        Column() {
                            Text(this.stateText)
                                .fontSize(15)
                                .fontColor(statusColor(this.stateText))
                            Text(this.detailText)
                                .fontSize(12)
                                .fontColor(THEME_TEXT_SECONDARY)
                                .margin(top: 6)
                        }
                        .width(320)
                        .height(52)
                        .alignItems(HorizontalAlign.Start)

                        Text("地址")
                            .fontSize(12)
                            .fontColor(THEME_TEXT_TERTIARY)
                            .margin(top: 4)
                        TextInput(placeholder: "127.0.0.1", text: this.host)
                            .fontSize(13)
                            .fontColor(THEME_TEXT_PRIMARY)
                            .backgroundColor(THEME_BG_SURFACE)
                            .borderRadius(10)
                            .height(40)
                            .width(320)
                            .margin(top: 6)
                            .onChange({ value => this.host = value })

                        Text("端口")
                            .fontSize(12)
                            .fontColor(THEME_TEXT_TERTIARY)
                            .margin(top: 10)
                        TextInput(placeholder: "6379", text: this.port)
                            .fontSize(13)
                            .fontColor(THEME_TEXT_PRIMARY)
                            .backgroundColor(THEME_BG_SURFACE)
                            .borderRadius(10)
                            .height(40)
                            .width(320)
                            .margin(top: 6)
                            .onChange({ value => this.port = value })

                        Text("DB")
                            .fontSize(12)
                            .fontColor(THEME_TEXT_TERTIARY)
                            .margin(top: 10)
                        TextInput(placeholder: "0", text: this.dbText)
                            .fontSize(13)
                            .fontColor(THEME_TEXT_PRIMARY)
                            .backgroundColor(THEME_BG_SURFACE)
                            .borderRadius(10)
                            .height(40)
                            .width(320)
                            .margin(top: 6)
                            .onChange({ value => this.dbText = value })

                        Text("密码（可空）")
                            .fontSize(12)
                            .fontColor(THEME_TEXT_TERTIARY)
                            .margin(top: 10)
                        TextInput(placeholder: "留空表示无密码", text: this.password)
                            .fontSize(13)
                            .fontColor(THEME_TEXT_PRIMARY)
                            .backgroundColor(THEME_BG_SURFACE)
                            .borderRadius(10)
                            .height(40)
                            .width(320)
                            .margin(top: 6)
                            .onChange({ value => this.password = value })

                        Row() {
                            Button("连接")
                                .fontSize(13)
                                .height(38)
                                .width(96)
                                .backgroundColor(THEME_ACCENT)
                                .fontColor(0xFFFFFFFF)
                                .borderRadius(10)
                                .onClick({ _ => this.doConnect() })
                            Button("断开")
                                .fontSize(13)
                                .height(38)
                                .width(96)
                                .backgroundColor(THEME_BG_SURFACE)
                                .fontColor(THEME_TEXT_SECONDARY)
                                .borderRadius(10)
                                .margin(left: 10)
                                .onClick({ _ => this.doDisconnect() })
                            Text("应用 DB")
                                .fontSize(12)
                                .fontColor(THEME_ACCENT)
                                .margin(left: 14)
                                .onClick({ _ => this.doSelectDb(parseCount(this.dbText)) })
                        }
                        .width(320)
                        .margin(top: 16)
                        .alignItems(VerticalAlign.Center)

                        Text("最近连接")
                            .fontSize(13)
                            .fontColor(THEME_TEXT_SECONDARY)
                            .margin(top: 26)

                        Column() {
                            ForEach(this.profiles,
                                itemGenerator: { item: ConnProfile, index: Int64 =>
                                    Row() {
                                        Text(item.label())
                                            .fontSize(12)
                                            .fontColor(THEME_TEXT_PRIMARY)
                                            .layoutWeight(1)
                                        Text("连接")
                                            .fontSize(12)
                                            .fontColor(THEME_ACCENT)
                                            .onClick({ _ => this.loadAndConnect(item) })
                                        Text("删除")
                                            .fontSize(12)
                                            .fontColor(THEME_TEXT_TERTIARY)
                                            .margin(left: 16)
                                            .onClick({ _ => this.dropProfile(item) })
                                    }
                                    .width(320)
                                    .height(44)
                                    .padding(top: 0, right: 12, bottom: 0, left: 12)
                                    .backgroundColor(THEME_BG_SURFACE)
                                    .borderRadius(10)
                                    .margin(top: 8)
                                    .alignItems(VerticalAlign.Center)
                                },
                                keyGenerator: { item: ConnProfile, index: Int64 => item.label() })
                        }
                        .width(320)
                        .alignItems(HorizontalAlign.Start)
                    }
                    .width(100.percent)
                    .layoutWeight(1)
                    .padding(top: 24, right: 20, bottom: 0, left: 20)
                    .alignItems(HorizontalAlign.Start)
                } else if (this.nav == NAV_CONSOLE) {
                    Column() {
                        List() {
                            ForEach(this.consoleLines,
                                itemGenerator: { item: String, index: Int64 =>
                                    ListItem() {
                                        Text(item)
                                            .fontSize(12)
                                            .fontColor(consoleLineColor(item))
                                            .width(100.percent)
                                            .textAlign(TextAlign.Start)
                                    }
                                    .margin(bottom: 4)
                                },
                                keyGenerator: { item: String, index: Int64 => "${index}-${item}" })
                        }
                        .width(100.percent)
                        .layoutWeight(1)
                        .alignListItem(ListItemAlign.Start)

                        Row() {
                            TextInput(placeholder: "输入命令，例如 GET orders", text: this.cmdText)
                                .fontSize(13)
                                .height(40)
                                .layoutWeight(1)
                                .backgroundColor(THEME_BG_SURFACE)
                                .borderRadius(10)
                                .onChange({ value => this.cmdText = value })
                                .onSubmit({ _ => this.runCommand() })
                            Button("执行")
                                .fontSize(13)
                                .height(40)
                                .width(80)
                                .margin(left: 8)
                                .backgroundColor(THEME_ACCENT)
                                .fontColor(0xFFFFFFFF)
                                .borderRadius(10)
                                .onClick({ _ => this.runCommand() })
                        }
                        .width(100.percent)
                        .margin(top: 10)
                        .alignItems(VerticalAlign.Center)

                        Text("历史")
                            .fontSize(12)
                            .fontColor(THEME_TEXT_TERTIARY)
                            .margin(top: 12)

                        List() {
                            ForEach(this.history,
                                itemGenerator: { item: String, index: Int64 =>
                                    ListItem() {
                                        Text(clipText(item, 120))
                                            .fontSize(12)
                                            .fontColor(THEME_TEXT_SECONDARY)
                                            .width(100.percent)
                                            .height(34)
                                            .textAlign(TextAlign.Start)
                                            .onClick({ _ => this.reuseHistory(item) })
                                    }
                                },
                                keyGenerator: { item: String, index: Int64 => "${index}-${item}" })
                        }
                        .width(100.percent)
                        .height(150)
                    }
                    .width(100.percent)
                    .layoutWeight(1)
                    .padding(top: 14, right: 20, bottom: 14, left: 20)
                    .alignItems(HorizontalAlign.Start)
                } else if (this.nav == NAV_KEYS) {
                    Row() {
                        Column() {
                            Row() {
                                TextInput(placeholder: "*", text: this.scanPattern)
                                    .fontSize(12)
                                    .height(36)
                                    .layoutWeight(1)
                                    .backgroundColor(THEME_BG_SURFACE)
                                    .borderRadius(10)
                                    .onChange({ value => this.scanPattern = value })
                                Button("扫描")
                                    .fontSize(12)
                                    .height(36)
                                    .width(72)
                                    .margin(left: 8)
                                    .backgroundColor(THEME_ACCENT)
                                    .fontColor(0xFFFFFFFF)
                                    .borderRadius(10)
                                    .onClick({ _ => this.scanFirst() })
                            }
                            .width(100.percent)
                            .alignItems(VerticalAlign.Center)

                            Text("共 ${this.keys.size} 个键")
                                .fontSize(11)
                                .fontColor(THEME_TEXT_TERTIARY)
                                .margin(top: 8)

                            List() {
                                ForEach(this.keys,
                                    itemGenerator: { item: String, index: Int64 =>
                                        ListItem() {
                                            Text(item)
                                                .fontSize(12)
                                                .fontColor(THEME_TEXT_PRIMARY)
                                                .width(100.percent)
                                                .height(40)
                                                .textAlign(TextAlign.Start)
                                                .padding(top: 0, right: 10, bottom: 0, left: 10)
                                                .borderRadius(8)
                                                .backgroundColor(
                                                    if (item == this.selectedKey) { THEME_ACCENT_WASH } else {
                                                        THEME_BG_SURFACE
                                                    })
                                                .onClick({ _ => this.selectKey(item) })
                                        }
                                        .margin(bottom: 6)
                                    },
                                    keyGenerator: { item: String, index: Int64 => item })
                                if (this.scanCursor != "0") {
                                    ListItem() {
                                        Button("加载更多")
                                            .fontSize(12)
                                            .height(36)
                                            .width(100.percent)
                                            .backgroundColor(THEME_BG_SURFACE)
                                            .fontColor(THEME_TEXT_SECONDARY)
                                            .borderRadius(10)
                                            .onClick({ _ => this.scanMore() })
                                    }
                                    .margin(bottom: 6)
                                }
                            }
                            .width(100.percent)
                            .layoutWeight(1)
                            .margin(top: 10)
                        }
                        .width(320)
                        .height(100.percent)
                        .padding(top: 14, right: 12, bottom: 14, left: 12)
                        .alignItems(HorizontalAlign.Start)

                        Column() {
                            if (this.selectedKey.size == 0) {
                                Text("选择左侧的键查看预览")
                                    .fontSize(12)
                                    .fontColor(THEME_TEXT_TERTIARY)
                            } else {
                                Text(this.selectedKey)
                                    .fontSize(14)
                                    .fontColor(THEME_TEXT_PRIMARY)
                                    .maxLines(2)
                                Text("${this.previewType} · ${this.previewSize}")
                                    .fontSize(11)
                                    .fontColor(THEME_TEXT_TERTIARY)
                                    .margin(top: 6)
                                Scroll() {
                                    Column() {
                                        Text(this.previewBody)
                                            .fontSize(12)
                                            .fontColor(THEME_TEXT_SECONDARY)
                                            .width(100.percent)
                                            .textAlign(TextAlign.Start)
                                    }
                                    .width(100.percent)
                                    .alignItems(HorizontalAlign.Start)
                                }
                                .width(100.percent)
                                .layoutWeight(1)
                                .align(Alignment.TopStart)
                                .margin(top: 12)
                            }
                        }
                        .layoutWeight(1)
                        .height(100.percent)
                        .padding(top: 14, right: 16, bottom: 14, left: 8)
                        .alignItems(HorizontalAlign.Start)
                    }
                    .width(100.percent)
                    .layoutWeight(1)
                } else {
                    Column() {
                        Text(navTitle(this.nav))
                            .fontSize(15)
                            .fontColor(THEME_TEXT_SECONDARY)
                        Text(navHint(this.nav))
                            .fontSize(12)
                            .fontColor(THEME_TEXT_TERTIARY)
                            .margin(top: 10)
                    }
                    .width(100.percent)
                    .layoutWeight(1)
                    .padding(top: 28, right: 20, bottom: 0, left: 20)
                    .alignItems(HorizontalAlign.Start)
                }
            }
            .layoutWeight(1)
            .height(100.percent)
            .backgroundColor(THEME_BG_PAGE)
        }
        .width(100.percent)
        .height(100.percent)
        .backgroundColor(THEME_BG_PAGE)
        .onAppear({ =>
            this.profiles = loadProfiles()
            this.reloadHistory()
        })
    }
}
