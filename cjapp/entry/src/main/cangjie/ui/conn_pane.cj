package ohos_app_cangjie_entry.ui

import kit.ArkUI.*
import ohos.arkui.state_macro_manage.*
import std.collection.ArrayList
import reddy_ui_core.{CONN_UNGROUPED, ConnRow}

/** 连接状态着色：已连接绿、失败/无效黄、其余灰。 */
func connStatusColor(state: String): Int64 {
    if (state.startsWith("已连接")) {
        return UI_TOKENS.success
    }
    if (state.startsWith("连接失败") || state == "端口无效") {
        return UI_TOKENS.warn
    }
    return UI_TOKENS.textTertiary
}

/**
 * 连接面板：状态、地址/端口/DB/密码输入、连接/断开/应用 DB、最近连接。
 * 连接档案以「展示标签 + 下标回调」传入，避免子包反向依赖父包模型类型。
 */
@Component
public class ConnPane {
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

            Text("地址")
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

            Text("端口")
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

            Text("密码（可空）")
                .fontSize(12)
                .fontColor(UI_TOKENS.textTertiary)
                .margin(top: 10)
            TextInput(placeholder: "留空表示无密码", text: this.password)
                .fontSize(13)
                .fontColor(UI_TOKENS.textPrimary)
                .backgroundColor(UI_TOKENS.bgSurface)
                .borderRadius(10)
                .height(40)
                .width(320)
                .margin(top: 6)
                .onChange({ value => this.onPassword(value) })

            Text("拓扑")
                .fontSize(12)
                .fontColor(UI_TOKENS.textTertiary)
                .margin(top: 10)
            Row() {
                Text("单机")
                    .fontSize(12)
                    .fontColor(if (this.mode == "standalone") { UI_TOKENS.accent } else { UI_TOKENS.textSecondary })
                    .padding(top: 6, right: 12, bottom: 6, left: 12)
                    .borderRadius(8)
                    .backgroundColor(if (this.mode == "standalone") { UI_TOKENS.accentWash } else { UI_TOKENS.bgSurface })
                    .onClick({ _ => this.onMode("standalone") })
                Text("哨兵")
                    .fontSize(12)
                    .fontColor(if (this.mode == "sentinel") { UI_TOKENS.accent } else { UI_TOKENS.textSecondary })
                    .padding(top: 6, right: 12, bottom: 6, left: 12)
                    .borderRadius(8)
                    .margin(left: 8)
                    .backgroundColor(if (this.mode == "sentinel") { UI_TOKENS.accentWash } else { UI_TOKENS.bgSurface })
                    .onClick({ _ => this.onMode("sentinel") })
                Text("集群")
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
                Text("Master 名")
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
                Text(if (this.tlsEnabled) { "TLS：开" } else { "TLS：关" })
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
                Text("TLS 服务器名")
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
                Text("CA 证书 PEM")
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
                Button("连接")
                    .fontSize(13)
                    .height(38)
                    .width(96)
                    .backgroundColor(UI_TOKENS.accent)
                    .fontColor(0xFFFFFFFF)
                    .borderRadius(10)
                    .onClick({ _ => this.onConnect() })
                Button("断开")
                    .fontSize(13)
                    .height(38)
                    .width(96)
                    .backgroundColor(UI_TOKENS.bgSurface)
                    .fontColor(UI_TOKENS.textSecondary)
                    .borderRadius(10)
                    .margin(left: 10)
                    .onClick({ _ => this.onDisconnect() })
                Text("应用 DB")
                    .fontSize(12)
                    .fontColor(UI_TOKENS.accent)
                    .margin(left: 14)
                    .onClick({ _ => this.onApplyDb() })
                Text("重连")
                    .fontSize(12)
                    .fontColor(UI_TOKENS.textSecondary)
                    .margin(left: 14)
                    .onClick({ _ => this.onConnect() })
                Text("导出")
                    .fontSize(12)
                    .fontColor(UI_TOKENS.textSecondary)
                    .margin(left: 14)
                    .onClick({ _ => this.onExport() })
                Text("导入")
                    .fontSize(12)
                    .fontColor(UI_TOKENS.textSecondary)
                    .margin(left: 14)
                    .onClick({ _ => this.onImport() })
            }
            .width(320)
            .margin(top: 16)
            .alignItems(VerticalAlign.Center)

            Row() {
                Text("最近连接")
                    .fontSize(13)
                    .fontColor(UI_TOKENS.textSecondary)
                    .layoutWeight(1)
                Text("新建文件夹")
                    .fontSize(12)
                    .fontColor(UI_TOKENS.accent)
                    .onClick({ _ => this.onCreateFolder() })
            }
            .width(320)
            .margin(top: 26)
            .alignItems(VerticalAlign.Center)

            if (this.renamingFolder.size > 0) {
                Row() {
                    TextInput(placeholder: "文件夹名", text: this.renameText)
                        .fontSize(12)
                        .height(34)
                        .layoutWeight(1)
                        .backgroundColor(UI_TOKENS.bgSurface)
                        .borderRadius(8)
                        .onChange({ value => this.onRenameText(value) })
                    Text("确定")
                        .fontSize(12)
                        .fontColor(UI_TOKENS.accent)
                        .margin(left: 10)
                        .onClick({ _ => this.onCommitRename() })
                    Text("取消")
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
                                Text(if (item.expanded) { "▾ " } else { "▸ " })
                                    .fontSize(12)
                                    .fontColor(UI_TOKENS.textTertiary)
                                Text(item.label)
                                    .fontSize(12)
                                    .fontColor(UI_TOKENS.textSecondary)
                                    .layoutWeight(1)
                                    .onClick({ _ => this.onToggleFolder(item.group) })
                                if (item.group != CONN_UNGROUPED) {
                                    Text("改名")
                                        .fontSize(12)
                                        .fontColor(UI_TOKENS.textSecondary)
                                        .onClick({ _ => this.onBeginRename(item.group) })
                                    Text("删除")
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
                                Text("↑")
                                    .fontSize(12)
                                    .fontColor(UI_TOKENS.textSecondary)
                                    .onClick({ _ => this.onMoveEntry(item.entryIndex, -1) })
                                Text("↓")
                                    .fontSize(12)
                                    .fontColor(UI_TOKENS.textSecondary)
                                    .margin(left: 6)
                                    .onClick({ _ => this.onMoveEntry(item.entryIndex, 1) })
                                Text("连接")
                                    .fontSize(12)
                                    .fontColor(UI_TOKENS.accent)
                                    .onClick({ _ => this.onConnectEntry(item.entryIndex) })
                                Text("分组")
                                    .fontSize(12)
                                    .fontColor(UI_TOKENS.textSecondary)
                                    .margin(left: 12)
                                    .onClick({ _ => this.onCycleGroup(item.entryIndex) })
                                Text("删除")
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
