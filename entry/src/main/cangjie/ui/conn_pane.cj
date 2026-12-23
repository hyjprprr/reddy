package ohos_app_cangjie_entry.ui

import kit.ArkUI.*
import ohos.arkui.state_macro_manage.*
import std.collection.ArrayList
import reddy_logic.uicore.{CONN_UNGROUPED, ConnRow}

/** 连接状态着色：已连接绿、失败/无效黄、其余灰。 */
public func connStatusColor(state: String): Int64 {
    if (state.startsWith("已连接")) {
        return UI_TOKENS.success
    }
    if (state.startsWith("连接失败") || state == "端口无效") {
        return UI_TOKENS.warn
    }
    return UI_TOKENS.textTertiary
}

/**
 * 连接面板：连接列表 / 新建表单 / 服务器概览。
 * 连接档案以「展示标签 + 下标回调」传入，避免子包反向依赖父包模型类型。
 */
@Component
public class ConnPane {
    @Prop
    var themeVersion: Int64

    @State
    var caExpanded: Bool = false
    @Prop
    var stateText: String
    @Prop
    var notice: String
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
    var profileTotal: Int64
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
    var caStatus: String
    @Prop
    var onPickCa: () -> Unit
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
    @Prop
    var composing: Bool
    @Prop
    var onCompose: () -> Unit
    @Prop
    var onCancelCompose: () -> Unit
    @Prop
    var onOpenKeys: () -> Unit

    private func profileCount(): Int64 {
        return this.profileTotal
    }

    @Builder
    func serverCard() {
        if (this.serverLines.size > 0) {
            Column() {
                Row() {
                    Text("服务器概览")
                        .fontSize(fsz(12))
                        .fontColor(UI_TOKENS.textSecondary)
                        .layoutWeight(1)
                    Button("浏览键")
                        .fontSize(fsz(11))
                        .height(26)
                        .backgroundColor(UI_TOKENS.accentWash)
                        .fontColor(UI_TOKENS.accent)
                        .borderRadius(6)
                        .margin(right: 8)
                        .onClick({ _ => this.onOpenKeys() })
                    Button("刷新")
                        .fontSize(fsz(11))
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
                            .fontSize(fsz(11))
                            .fontColor(UI_TOKENS.textSecondary)
                            .width(100.percent)
                            .margin(top: 4)
                    },
                    keyGenerator: { item: String, index: Int64 => "sv-${index}-${item}" })

                if (this.serverTrend.size > 0) {
                    Text(this.serverTrend)
                        .fontSize(fsz(11))
                        .fontColor(UI_TOKENS.textTertiary)
                        .width(100.percent)
                        .margin(top: 6)
                }
            }
            .width(100.percent)
            .padding(top: 10, right: 12, bottom: 10, left: 12)
            .backgroundColor(UI_TOKENS.bgSurface)
            .borderRadius(10)
            .margin(top: 12)
            .alignItems(HorizontalAlign.Start)
        }
    }

    @Builder
    func emptyState() {
        Column() {
            Text("⇄")
                .fontSize(fsz(28))
                .fontColor(UI_TOKENS.textTertiary)
            Text("还没有任何连接")
                .fontSize(fsz(14))
                .fontColor(UI_TOKENS.textPrimary)
                .margin(top: 8)
            Text("添加一个 Redis 连接后即可浏览键与值。地址支持单机、Sentinel 与 Cluster 三种拓扑。")
                .fontSize(fsz(12))
                .fontColor(UI_TOKENS.textSecondary)
                .textAlign(TextAlign.Center)
                .lineHeight(18)
                .constraintSize(maxWidth: 360)
                .margin(top: 8)
            Button("新建连接")
                .fontSize(fsz(12))
                .height(32)
                .margin(top: 12)
                .backgroundColor(UI_TOKENS.accent)
                .fontColor(0xFFFFFFFF)
                .borderRadius(16)
                .onClick({ _ => this.onCompose() })
        }
        .width(100.percent)
        .layoutWeight(1)
        .justifyContent(FlexAlign.Center)
        .alignItems(HorizontalAlign.Center)
        .padding(16)
    }

    @Builder
    func connHeader() {
        Row() {
            Text("连接")
                .fontSize(fsz(16))
                .fontColor(UI_TOKENS.textPrimary)
            Text(this.profileCount().toString())
                .fontSize(fsz(11))
                .fontColor(UI_TOKENS.textTertiary)
                .margin(left: 8)
                .layoutWeight(1)
            if (!this.composing) {
                Text("+ 连接")
                    .fontSize(fsz(12))
                    .fontColor(UI_TOKENS.accent)
                    .onClick({ _ => this.onCompose() })
                Text("+ 文件夹")
                    .fontSize(fsz(12))
                    .fontColor(UI_TOKENS.accent)
                    .margin(left: 14)
                    .onClick({ _ => this.onCreateFolder() })
            } else {
                Text("取消")
                    .fontSize(fsz(12))
                    .fontColor(UI_TOKENS.textSecondary)
                    .onClick({ _ => this.onCancelCompose() })
            }
        }
        .width(100.percent)
        .height(44)
        .alignItems(VerticalAlign.Center)
    }

    @Builder
    func connForm() {
        Column() {
            Column() {
                Text(this.stateText)
                    .fontSize(fsz(15))
                    .fontColor(connStatusColor(this.stateText))
                Text(this.detailText)
                    .fontSize(fsz(12))
                    .fontColor(UI_TOKENS.textSecondary)
                    .margin(top: 6)
            }
            .width(100.percent)
            .alignItems(HorizontalAlign.Start)

            this.serverCard()

            Text("地址")
                .fontSize(fsz(12))
                .fontColor(UI_TOKENS.textTertiary)
                .margin(top: 10)
            TextInput(placeholder: "127.0.0.1", text: this.host)
                .fontSize(fsz(13))
                .fontColor(UI_TOKENS.textPrimary)
                .backgroundColor(UI_TOKENS.bgSurface)
                .borderRadius(10)
                .height(40)
                .width(100.percent)
                .margin(top: 6)
                .onChange({ value => this.onHost(value) })

            Text("端口")
                .fontSize(fsz(12))
                .fontColor(UI_TOKENS.textTertiary)
                .margin(top: 10)
            TextInput(placeholder: "6379", text: this.port)
                .fontSize(fsz(13))
                .fontColor(UI_TOKENS.textPrimary)
                .backgroundColor(UI_TOKENS.bgSurface)
                .borderRadius(10)
                .height(40)
                .width(100.percent)
                .margin(top: 6)
                .onChange({ value => this.onPort(value) })

            Text("DB")
                .fontSize(fsz(12))
                .fontColor(UI_TOKENS.textTertiary)
                .margin(top: 10)
            TextInput(placeholder: "0", text: this.dbText)
                .fontSize(fsz(13))
                .fontColor(UI_TOKENS.textPrimary)
                .backgroundColor(UI_TOKENS.bgSurface)
                .borderRadius(10)
                .height(40)
                .width(100.percent)
                .margin(top: 6)
                .onChange({ value => this.onDb(value) })

            Text("密码（可空）")
                .fontSize(fsz(12))
                .fontColor(UI_TOKENS.textTertiary)
                .margin(top: 10)
            TextInput(placeholder: "留空表示无密码", text: this.password)
                .fontSize(fsz(13))
                .fontColor(UI_TOKENS.textPrimary)
                .backgroundColor(UI_TOKENS.bgSurface)
                .borderRadius(10)
                .height(40)
                .width(100.percent)
                .margin(top: 6)
                .onChange({ value => this.onPassword(value) })

            Text("拓扑")
                .fontSize(fsz(12))
                .fontColor(UI_TOKENS.textTertiary)
                .margin(top: 10)
            Row() {
                Text("单机")
                    .fontSize(fsz(12))
                    .fontColor(if (this.mode == "standalone") { UI_TOKENS.accent } else { UI_TOKENS.textSecondary })
                    .padding(top: 6, right: 12, bottom: 6, left: 12)
                    .borderRadius(8)
                    .backgroundColor(if (this.mode == "standalone") { UI_TOKENS.accentWash } else { UI_TOKENS.bgSurface })
                    .onClick({ _ => this.onMode("standalone") })
                Text("哨兵")
                    .fontSize(fsz(12))
                    .fontColor(if (this.mode == "sentinel") { UI_TOKENS.accent } else { UI_TOKENS.textSecondary })
                    .padding(top: 6, right: 12, bottom: 6, left: 12)
                    .borderRadius(8)
                    .margin(left: 8)
                    .backgroundColor(if (this.mode == "sentinel") { UI_TOKENS.accentWash } else { UI_TOKENS.bgSurface })
                    .onClick({ _ => this.onMode("sentinel") })
                Text("集群")
                    .fontSize(fsz(12))
                    .fontColor(if (this.mode == "cluster") { UI_TOKENS.accent } else { UI_TOKENS.textSecondary })
                    .padding(top: 6, right: 12, bottom: 6, left: 12)
                    .borderRadius(8)
                    .margin(left: 8)
                    .backgroundColor(if (this.mode == "cluster") { UI_TOKENS.accentWash } else { UI_TOKENS.bgSurface })
                    .onClick({ _ => this.onMode("cluster") })
            }
            .width(100.percent)
            .margin(top: 6)

            if (this.mode == "sentinel") {
                Text("Master 名")
                    .fontSize(fsz(12))
                    .fontColor(UI_TOKENS.textTertiary)
                    .margin(top: 10)
                TextInput(placeholder: "mymaster", text: this.masterName)
                    .fontSize(fsz(13))
                    .fontColor(UI_TOKENS.textPrimary)
                    .backgroundColor(UI_TOKENS.bgSurface)
                    .borderRadius(10)
                    .height(40)
                    .width(100.percent)
                    .margin(top: 6)
                    .onChange({ value => this.onMasterName(value) })
            }

            Row() {
                Text(if (this.tlsEnabled) { "TLS：开" } else { "TLS：关" })
                    .fontSize(fsz(12))
                    .fontColor(if (this.tlsEnabled) { UI_TOKENS.accent } else { UI_TOKENS.textSecondary })
                    .padding(top: 6, right: 12, bottom: 6, left: 12)
                    .borderRadius(8)
                    .backgroundColor(if (this.tlsEnabled) { UI_TOKENS.accentWash } else { UI_TOKENS.bgSurface })
                    .onClick({ _ => this.onTls(!this.tlsEnabled) })
            }
            .width(100.percent)
            .margin(top: 10)

            if (this.tlsEnabled) {
                Text("TLS 服务器名")
                    .fontSize(fsz(12))
                    .fontColor(UI_TOKENS.textTertiary)
                    .margin(top: 10)
                TextInput(placeholder: "redis.example.com", text: this.tlsVerifyName)
                    .fontSize(fsz(13))
                    .fontColor(UI_TOKENS.textPrimary)
                    .backgroundColor(UI_TOKENS.bgSurface)
                    .borderRadius(10)
                    .height(40)
                    .width(100.percent)
                    .margin(top: 6)
                    .onChange({ value => this.onTlsVerifyName(value) })
                Row() {
                    Text("CA 证书（高级，可选）")
                        .fontSize(fsz(12))
                        .fontColor(UI_TOKENS.textTertiary)
                        .layoutWeight(1)
                        .onClick({ _ => this.caExpanded = !this.caExpanded })
                    Text("选择文件")
                        .fontSize(fsz(12))
                        .fontColor(UI_TOKENS.accent)
                        .onClick({ _ => this.onPickCa() })
                }
                .width(100.percent)
                .margin(top: 10)
                .alignItems(VerticalAlign.Center)
                if (this.caStatus.size > 0) {
                    Text(this.caStatus)
                        .fontSize(fsz(11))
                        .fontColor(if (this.caStatus.startsWith("证书已识别")) {
                            UI_TOKENS.success
                        } else {
                            UI_TOKENS.danger
                        })
                        .margin(top: 4)
                }
                if (this.caExpanded) {
                    TextInput(placeholder: "-----BEGIN CERTIFICATE-----", text: this.tlsCa)
                        .fontSize(fsz(12))
                        .fontColor(UI_TOKENS.textPrimary)
                        .backgroundColor(UI_TOKENS.bgSurface)
                        .borderRadius(10)
                        .height(80)
                        .width(100.percent)
                        .margin(top: 6)
                        .onChange({ value => this.onTlsCa(value) })
                }
            }

            Row() {
                Button("连接")
                    .fontSize(fsz(13))
                    .height(38)
                    .layoutWeight(1)
                    .backgroundColor(UI_TOKENS.accent)
                    .fontColor(0xFFFFFFFF)
                    .borderRadius(10)
                    .onClick({ _ => this.onConnect() })
                Button("断开")
                    .fontSize(fsz(13))
                    .height(38)
                    .layoutWeight(1)
                    .backgroundColor(UI_TOKENS.bgSurface)
                    .fontColor(UI_TOKENS.textSecondary)
                    .borderRadius(10)
                    .margin(left: 10)
                    .onClick({ _ => this.onDisconnect() })
            }
            .width(100.percent)
            .margin(top: 16)
            .alignItems(VerticalAlign.Center)

            Row() {
                Text("应用 DB")
                    .fontSize(fsz(12))
                    .fontColor(UI_TOKENS.accent)
                    .onClick({ _ => this.onApplyDb() })
                Text("重连")
                    .fontSize(fsz(12))
                    .fontColor(UI_TOKENS.textSecondary)
                    .margin(left: 14)
                    .onClick({ _ => this.onConnect() })
                Text("导出")
                    .fontSize(fsz(12))
                    .fontColor(UI_TOKENS.textSecondary)
                    .margin(left: 14)
                    .onClick({ _ => this.onExport() })
                Text("导入")
                    .fontSize(fsz(12))
                    .fontColor(UI_TOKENS.textSecondary)
                    .margin(left: 14)
                    .onClick({ _ => this.onImport() })
            }
            .width(100.percent)
            .margin(top: 12)
            .alignItems(VerticalAlign.Center)
        }
        .width(100.percent)
        .alignItems(HorizontalAlign.Start)
    }

    @Builder
    func connList() {
        Column() {
            if (this.renamingFolder.size > 0) {
                Row() {
                    TextInput(placeholder: "文件夹名", text: this.renameText)
                        .fontSize(fsz(12))
                        .height(34)
                        .layoutWeight(1)
                        .backgroundColor(UI_TOKENS.bgSurface)
                        .borderRadius(8)
                        .onChange({ value => this.onRenameText(value) })
                    Text("确定")
                        .fontSize(fsz(12))
                        .fontColor(UI_TOKENS.accent)
                        .margin(left: 10)
                        .onClick({ _ => this.onCommitRename() })
                    Text("取消")
                        .fontSize(fsz(12))
                        .fontColor(UI_TOKENS.textTertiary)
                        .margin(left: 10)
                        .onClick({ _ => this.onBeginRename("") })
                }
                .width(100.percent)
                .margin(top: 8)
                .alignItems(VerticalAlign.Center)
            }

            ForEach(this.rows,
                itemGenerator: { item: ConnRow, index: Int64 =>
                    if (item.kind == "folder") {
                        Row() {
                            Text(if (item.expanded) { "▾" } else { "▸" })
                                .fontSize(fsz(12))
                                .fontColor(UI_TOKENS.textTertiary)
                            Text(item.label)
                                .fontSize(fsz(12))
                                .fontColor(UI_TOKENS.textSecondary)
                                .layoutWeight(1)
                                .onClick({ _ => this.onToggleFolder(item.group) })
                            if (item.group != CONN_UNGROUPED) {
                                Text("改名")
                                    .fontSize(fsz(12))
                                    .fontColor(UI_TOKENS.textSecondary)
                                    .onClick({ _ => this.onBeginRename(item.group) })
                                Text("删除")
                                    .fontSize(fsz(12))
                                    .fontColor(UI_TOKENS.textTertiary)
                                    .margin(left: 10)
                                    .onClick({ _ => this.onDeleteFolder(item.group) })
                            }
                        }
                        .width(100.percent)
                        .height(36)
                        .padding(top: 0, right: 12, bottom: 0, left: 12)
                        .margin(top: 6)
                        .alignItems(VerticalAlign.Center)
                    } else {
                        Row() {
                            Text(item.label)
                                .fontSize(fsz(13))
                                .fontColor(UI_TOKENS.textPrimary)
                                .layoutWeight(1)
                                .maxLines(1)
                                .textOverflow(TextOverflow.Ellipsis)
                                .padding(left: if (item.indent) { 16.0 } else { 0.0 })
                            Text("↑")
                                .fontSize(fsz(14))
                                .fontColor(UI_TOKENS.textSecondary)
                                .padding(left: 8)
                                .onClick({ _ => this.onMoveEntry(item.entryIndex, -1) })
                            Text("↓")
                                .fontSize(fsz(14))
                                .fontColor(UI_TOKENS.textSecondary)
                                .padding(left: 8)
                                .onClick({ _ => this.onMoveEntry(item.entryIndex, 1) })
                            Text("连接")
                                .fontSize(fsz(13))
                                .fontColor(UI_TOKENS.accent)
                                .padding(left: 8)
                                .onClick({ _ => this.onConnectEntry(item.entryIndex) })
                            Text("分组")
                                .fontSize(fsz(12))
                                .fontColor(UI_TOKENS.textSecondary)
                                .padding(left: 10)
                                .onClick({ _ => this.onCycleGroup(item.entryIndex) })
                            Text("删除")
                                .fontSize(fsz(12))
                                .fontColor(UI_TOKENS.textTertiary)
                                .padding(left: 10)
                                .onClick({ _ => this.onDeleteEntry(item.entryIndex) })
                        }
                        .width(100.percent)
                        .height(48)
                        .padding(top: 0, right: 12, bottom: 0, left: 12)
                        .backgroundColor(UI_TOKENS.bgSurface)
                        .borderRadius(10)
                        .margin(top: 6)
                        .alignItems(VerticalAlign.Center)
                    }
                },
                keyGenerator: { item: ConnRow, index: Int64 => "${item.kind}:${item.label}:${index}" })
        }
        .width(100.percent)
        .alignItems(HorizontalAlign.Start)
    }

    func build() {
        Scroll() {
            Column() {
                this.connHeader()

                if (this.notice.size > 0) {
                    Text(this.notice)
                        .fontSize(fsz(11))
                        .fontColor(UI_TOKENS.warn)
                        .width(100.percent)
                        .margin(top: 4, bottom: 6)
                }

                if (this.composing) {
                    this.connForm()
                    Text("最近连接")
                        .fontSize(fsz(13))
                        .fontColor(UI_TOKENS.textSecondary)
                        .margin(top: 24)
                    this.connList()
                } else if (this.rows.size == 0) {
                    this.emptyState()
                } else {
                    this.serverCard()
                    this.connList()
                }
            }
            .width(100.percent)
            .padding(top: 12, right: 16, bottom: 24, left: 16)
            .alignItems(HorizontalAlign.Start)
        }
        .width(100.percent)
        .layoutWeight(1)
        .align(Alignment.TopStart)
    }
}
