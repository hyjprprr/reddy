package ohos_app_cangjie_entry.ui

import kit.ArkUI.*
import ohos.arkui.state_macro_manage.*
import std.collection.ArrayList
import reddy_ui_core.{CONN_UNGROUPED, ConnRow}

/** 杩炴帴鐘舵€佺潃鑹诧細宸茶繛鎺ョ豢銆佸け璐?鏃犳晥榛勩€佸叾浣欑伆銆?*/
func connStatusColor(state: String): Int64 {
    if (state.startsWith("宸茶繛鎺?)) {
        return UI_TOKENS.success
    }
    if (state.startsWith("杩炴帴澶辫触") || state == "绔彛鏃犳晥") {
        return UI_TOKENS.warn
    }
    return UI_TOKENS.textTertiary
}

/**
 * 杩炴帴闈㈡澘锛氱姸鎬併€佸湴鍧€/绔彛/DB/瀵嗙爜杈撳叆銆佽繛鎺?鏂紑/搴旂敤 DB銆佹渶杩戣繛鎺ャ€? * 杩炴帴妗ｆ浠ャ€屽睍绀烘爣绛?+ 涓嬫爣鍥炶皟銆嶄紶鍏ワ紝閬垮厤瀛愬寘鍙嶅悜渚濊禆鐖跺寘妯″瀷绫诲瀷銆? */
@Component
public class ConnPane {
    @Prop
    var themeVersion: Int64
    @Prop
    var stateText: String
    @Prop
    var detailText: String
    @Prop
    var host: String
    @Prop
    var port: String
    @Prop
    var dbText: String
    @Prop
    var password: String
    @Prop
    var onHost: (String) -> Unit
    @Prop
    var onPort: (String) -> Unit
    @Prop
    var onDb: (String) -> Unit
    @Prop
    var onPassword: (String) -> Unit
    @Prop
    var onConnect: () -> Unit
    @Prop
    var onDisconnect: () -> Unit
    @Prop
    var onApplyDb: () -> Unit
    @Prop
    var rows: ArrayList<ConnRow>
    @Prop
    var folders: ArrayList<String>
    @Prop
    var onToggleFolder: (String) -> Unit
    @Prop
    var onCreateFolder: () -> Unit
    @Prop
    var onDeleteFolder: (String) -> Unit
    @Prop
    var onConnectEntry: (Int64) -> Unit
    @Prop
    var onDeleteEntry: (Int64) -> Unit
    @Prop
    var onCycleGroup: (Int64) -> Unit
    @Prop
    var onMoveEntry: (Int64, Int64) -> Unit
    @Prop
    var onExport: () -> Unit
    @Prop
    var onImport: () -> Unit
    @Prop
    var renamingFolder: String
    @Prop
    var renameText: String
    @Prop
    var onBeginRename: (String) -> Unit
    @Prop
    var onRenameText: (String) -> Unit
    @Prop
    var onCommitRename: () -> Unit
    @Prop
    var mode: String
    @Prop
    var masterName: String
    @Prop
    var onMode: (String) -> Unit
    @Prop
    var onMasterName: (String) -> Unit
    @Prop
    var tlsEnabled: Bool
    @Prop
    var tlsVerifyName: String
    @Prop
    var tlsCa: String
    @Prop
    var onTls: (Bool) -> Unit
    @Prop
    var onTlsVerifyName: (String) -> Unit
    @Prop
    var onTlsCa: (String) -> Unit
    @Prop
    var serverLines: ArrayList<String>
    @Prop
    var serverTrend: String
    @Prop
    var onRefreshServer: () -> Unit

    @Builder
    func serverCard() {
        if (this.serverLines.size > 0) {
            Column() {
                Row() {
                    Text("鏈嶅姟鍣ㄦ瑙?)
                        .fontSize(12)
                        .fontColor(UI_TOKENS.textSecondary)
                        .layoutWeight(1)
                    Button("鍒锋柊")
                        .fontSize(11)
                        .height(26)
                        .backgroundColor(UI_TOKENS.bgPage)
                        .fontColor(UI_TOKENS.textSecondary)
                        .borderRadius(6)
                        .onClick({ _ => this.onRefreshServer() })
                }
                .width(100.percent)
                .alignItems(VerticalAlign.Center)

                ForEach(this.serverLines,
                    itemGenerator: { item: String, index: Int64 =>
                        Text(item)
                            .fontSize(11)
                            .fontColor(UI_TOKENS.textSecondary)
                            .width(100.percent)
                            .margin(top: 4)
                    },
                    keyGenerator: { item: String, index: Int64 => "sv-${index}-${item}" })

                if (this.serverTrend.size > 0) {
                    Text(this.serverTrend)
                        .fontSize(11)
                        .fontColor(UI_TOKENS.textTertiary)
                        .width(100.percent)
                        .margin(top: 6)
                }
            }
            .width(320)
            .padding(top: 10, right: 12, bottom: 10, left: 12)
            .backgroundColor(UI_TOKENS.bgSurface)
            .borderRadius(10)
            .margin(top: 12)
            .alignItems(HorizontalAlign.Start)
        }
    }

    func build() {
        Scroll() {
            Column() {
                Column() {
                    Text(this.stateText)
                    .fontSize(15)
                    .fontColor(connStatusColor(this.stateText))
                Text(this.detailText)
                    .fontSize(12)
                    .fontColor(UI_TOKENS.textSecondary)
                    .margin(top: 6)
            }
            .width(320)
            .height(52)
            .alignItems(HorizontalAlign.Start)

            this.serverCard()

            Text("鍦板潃")
                .fontSize(12)
                .fontColor(UI_TOKENS.textTertiary)
                .margin(top: 4)
            TextInput(placeholder: "127.0.0.1", text: this.host)
                .fontSize(13)
                .fontColor(UI_TOKENS.textPrimary)
                .backgroundColor(UI_TOKENS.bgSurface)
                .borderRadius(10)
                .height(40)
                .width(320)
                .margin(top: 6)
                .onChange({ value => this.onHost(value) })

            Text("绔彛")
                .fontSize(12)
                .fontColor(UI_TOKENS.textTertiary)
                .margin(top: 10)
            TextInput(placeholder: "6379", text: this.port)
                .fontSize(13)
                .fontColor(UI_TOKENS.textPrimary)
                .backgroundColor(UI_TOKENS.bgSurface)
                .borderRadius(10)
                .height(40)
                .width(320)
                .margin(top: 6)
                .onChange({ value => this.onPort(value) })

            Text("DB")
                .fontSize(12)
                .fontColor(UI_TOKENS.textTertiary)
                .margin(top: 10)
            TextInput(placeholder: "0", text: this.dbText)
                .fontSize(13)
                .fontColor(UI_TOKENS.textPrimary)
                .backgroundColor(UI_TOKENS.bgSurface)
                .borderRadius(10)
                .height(40)
                .width(320)
                .margin(top: 6)
                .onChange({ value => this.onDb(value) })

            Text("瀵嗙爜锛堝彲绌猴級")
                .fontSize(12)
                .fontColor(UI_TOKENS.textTertiary)
                .margin(top: 10)
            TextInput(placeholder: "鐣欑┖琛ㄧず鏃犲瘑鐮?, text: this.password)
                .fontSize(13)
                .fontColor(UI_TOKENS.textPrimary)
                .backgroundColor(UI_TOKENS.bgSurface)
                .borderRadius(10)
                .height(40)
                .width(320)
                .margin(top: 6)
                .onChange({ value => this.onPassword(value) })

            Text("鎷撴墤")
                .fontSize(12)
                .fontColor(UI_TOKENS.textTertiary)
                .margin(top: 10)
            Row() {
                Text("鍗曟満")
                    .fontSize(12)
                    .fontColor(if (this.mode == "standalone") { UI_TOKENS.accent } else { UI_TOKENS.textSecondary })
                    .padding(top: 6, right: 12, bottom: 6, left: 12)
                    .borderRadius(8)
                    .backgroundColor(if (this.mode == "standalone") { UI_TOKENS.accentWash } else { UI_TOKENS.bgSurface })
                    .onClick({ _ => this.onMode("standalone") })
                Text("鍝ㄥ叺")
                    .fontSize(12)
                    .fontColor(if (this.mode == "sentinel") { UI_TOKENS.accent } else { UI_TOKENS.textSecondary })
                    .padding(top: 6, right: 12, bottom: 6, left: 12)
                    .borderRadius(8)
                    .margin(left: 8)
                    .backgroundColor(if (this.mode == "sentinel") { UI_TOKENS.accentWash } else { UI_TOKENS.bgSurface })
                    .onClick({ _ => this.onMode("sentinel") })
                Text("闆嗙兢")
                    .fontSize(12)
                    .fontColor(if (this.mode == "cluster") { UI_TOKENS.accent } else { UI_TOKENS.textSecondary })
                    .padding(top: 6, right: 12, bottom: 6, left: 12)
                    .borderRadius(8)
                    .margin(left: 8)
                    .backgroundColor(if (this.mode == "cluster") { UI_TOKENS.accentWash } else { UI_TOKENS.bgSurface })
                    .onClick({ _ => this.onMode("cluster") })
            }
            .width(320)
            .margin(top: 6)

            if (this.mode == "sentinel") {
                Text("Master 鍚?)
                    .fontSize(12)
                    .fontColor(UI_TOKENS.textTertiary)
                    .margin(top: 10)
                TextInput(placeholder: "mymaster", text: this.masterName)
                    .fontSize(13)
                    .fontColor(UI_TOKENS.textPrimary)
                    .backgroundColor(UI_TOKENS.bgSurface)
                    .borderRadius(10)
                    .height(40)
                    .width(320)
                    .margin(top: 6)
                    .onChange({ value => this.onMasterName(value) })
            }

            Row() {
                Text(if (this.tlsEnabled) { "TLS锛氬紑" } else { "TLS锛氬叧" })
                    .fontSize(12)
                    .fontColor(if (this.tlsEnabled) { UI_TOKENS.accent } else { UI_TOKENS.textSecondary })
                    .padding(top: 6, right: 12, bottom: 6, left: 12)
                    .borderRadius(8)
                    .backgroundColor(if (this.tlsEnabled) { UI_TOKENS.accentWash } else { UI_TOKENS.bgSurface })
                    .onClick({ _ => this.onTls(!this.tlsEnabled) })
            }
            .width(320)
            .margin(top: 10)

            if (this.tlsEnabled) {
                Text("TLS 鏈嶅姟鍣ㄥ悕")
                    .fontSize(12)
                    .fontColor(UI_TOKENS.textTertiary)
                    .margin(top: 10)
                TextInput(placeholder: "redis.example.com", text: this.tlsVerifyName)
                    .fontSize(13)
                    .fontColor(UI_TOKENS.textPrimary)
                    .backgroundColor(UI_TOKENS.bgSurface)
                    .borderRadius(10)
                    .height(40)
                    .width(320)
                    .margin(top: 6)
                    .onChange({ value => this.onTlsVerifyName(value) })
                Text("CA 璇佷功 PEM")
                    .fontSize(12)
                    .fontColor(UI_TOKENS.textTertiary)
                    .margin(top: 10)
                TextInput(placeholder: "-----BEGIN CERTIFICATE-----", text: this.tlsCa)
                    .fontSize(12)
                    .fontColor(UI_TOKENS.textPrimary)
                    .backgroundColor(UI_TOKENS.bgSurface)
                    .borderRadius(10)
                    .height(80)
                    .width(320)
                    .margin(top: 6)
                    .onChange({ value => this.onTlsCa(value) })
            }

            Row() {
                Button("杩炴帴")
                    .fontSize(13)
                    .height(38)
                    .width(96)
                    .backgroundColor(UI_TOKENS.accent)
                    .fontColor(0xFFFFFFFF)
                    .borderRadius(10)
                    .onClick({ _ => this.onConnect() })
                Button("鏂紑")
                    .fontSize(13)
                    .height(38)
                    .width(96)
                    .backgroundColor(UI_TOKENS.bgSurface)
                    .fontColor(UI_TOKENS.textSecondary)
                    .borderRadius(10)
                    .margin(left: 10)
                    .onClick({ _ => this.onDisconnect() })
                Text("搴旂敤 DB")
                    .fontSize(12)
                    .fontColor(UI_TOKENS.accent)
                    .margin(left: 14)
                    .onClick({ _ => this.onApplyDb() })
                Text("閲嶈繛")
                    .fontSize(12)
                    .fontColor(UI_TOKENS.textSecondary)
                    .margin(left: 14)
                    .onClick({ _ => this.onConnect() })
                Text("瀵煎嚭")
                    .fontSize(12)
                    .fontColor(UI_TOKENS.textSecondary)
                    .margin(left: 14)
                    .onClick({ _ => this.onExport() })
                Text("瀵煎叆")
                    .fontSize(12)
                    .fontColor(UI_TOKENS.textSecondary)
                    .margin(left: 14)
                    .onClick({ _ => this.onImport() })
            }
            .width(320)
            .margin(top: 16)
            .alignItems(VerticalAlign.Center)

            Row() {
                Text("鏈€杩戣繛鎺?)
                    .fontSize(13)
                    .fontColor(UI_TOKENS.textSecondary)
                    .layoutWeight(1)
                Text("鏂板缓鏂囦欢澶?)
                    .fontSize(12)
                    .fontColor(UI_TOKENS.accent)
                    .onClick({ _ => this.onCreateFolder() })
            }
            .width(320)
            .margin(top: 26)
            .alignItems(VerticalAlign.Center)

            if (this.renamingFolder.size > 0) {
                Row() {
                    TextInput(placeholder: "鏂囦欢澶瑰悕", text: this.renameText)
                        .fontSize(12)
                        .height(34)
                        .layoutWeight(1)
                        .backgroundColor(UI_TOKENS.bgSurface)
                        .borderRadius(8)
                        .onChange({ value => this.onRenameText(value) })
                    Text("纭畾")
                        .fontSize(12)
                        .fontColor(UI_TOKENS.accent)
                        .margin(left: 10)
                        .onClick({ _ => this.onCommitRename() })
                    Text("鍙栨秷")
                        .fontSize(12)
                        .fontColor(UI_TOKENS.textTertiary)
                        .margin(left: 10)
                        .onClick({ _ => this.onBeginRename("") })
                }
                .width(320)
                .margin(top: 8)
                .alignItems(VerticalAlign.Center)
            }

            Column() {
                ForEach(this.rows,
                    itemGenerator: { item: ConnRow, index: Int64 =>
                        if (item.kind == "folder") {
                            Row() {
                                Text(if (item.expanded) { "鈻?" } else { "鈻?" })
                                    .fontSize(12)
                                    .fontColor(UI_TOKENS.textTertiary)
                                Text(item.label)
                                    .fontSize(12)
                                    .fontColor(UI_TOKENS.textSecondary)
                                    .layoutWeight(1)
                                    .onClick({ _ => this.onToggleFolder(item.group) })
                                if (item.group != CONN_UNGROUPED) {
                                    Text("鏀瑰悕")
                                        .fontSize(12)
                                        .fontColor(UI_TOKENS.textSecondary)
                                        .onClick({ _ => this.onBeginRename(item.group) })
                                    Text("鍒犻櫎")
                                        .fontSize(12)
                                        .fontColor(UI_TOKENS.textTertiary)
                                        .margin(left: 10)
                                        .onClick({ _ => this.onDeleteFolder(item.group) })
                                }
                            }
                            .width(320)
                            .height(36)
                            .padding(top: 0, right: 12, bottom: 0, left: 12)
                            .margin(top: 6)
                            .alignItems(VerticalAlign.Center)
                        } else {
                            Row() {
                                Text(item.label)
                                    .fontSize(12)
                                    .fontColor(UI_TOKENS.textPrimary)
                                    .layoutWeight(1)
                                    .padding(left: if (item.indent) { 16.0 } else { 0.0 })
                                Text("鈫?)
                                    .fontSize(12)
                                    .fontColor(UI_TOKENS.textSecondary)
                                    .onClick({ _ => this.onMoveEntry(item.entryIndex, -1) })
                                Text("鈫?)
                                    .fontSize(12)
                                    .fontColor(UI_TOKENS.textSecondary)
                                    .margin(left: 6)
                                    .onClick({ _ => this.onMoveEntry(item.entryIndex, 1) })
                                Text("杩炴帴")
                                    .fontSize(12)
                                    .fontColor(UI_TOKENS.accent)
                                    .onClick({ _ => this.onConnectEntry(item.entryIndex) })
                                Text("鍒嗙粍")
                                    .fontSize(12)
                                    .fontColor(UI_TOKENS.textSecondary)
                                    .margin(left: 12)
                                    .onClick({ _ => this.onCycleGroup(item.entryIndex) })
                                Text("鍒犻櫎")
                                    .fontSize(12)
                                    .fontColor(UI_TOKENS.textTertiary)
                                    .margin(left: 12)
                                    .onClick({ _ => this.onDeleteEntry(item.entryIndex) })
                            }
                            .width(320)
                            .height(44)
                            .padding(top: 0, right: 12, bottom: 0, left: 12)
                            .backgroundColor(UI_TOKENS.bgSurface)
                            .borderRadius(10)
                            .margin(top: 6)
                            .alignItems(VerticalAlign.Center)
                        }
                    },
                    keyGenerator: { item: ConnRow, index: Int64 => "${item.kind}:${item.label}:${index}" })
            }
            .width(320)
            .alignItems(HorizontalAlign.Start)
            }
            .width(100.percent)
            .padding(top: 24, right: 20, bottom: 24, left: 20)
            .alignItems(HorizontalAlign.Start)
        }
        .width(100.percent)
        .layoutWeight(1)
    }
}

