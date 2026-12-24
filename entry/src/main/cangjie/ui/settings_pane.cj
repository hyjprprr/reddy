package ohos_app_cangjie_entry.ui

import kit.ArkUI.*
import ohos.arkui.state_macro_manage.*
import std.collection.ArrayList

/**
 * 设置面板：左侧竖排分区栏（常规/诊断/日志/反馈/关于）+ 右侧卡片分组。
 * 选项与校验由 `engine/settings_model` 决定，面板只负责展示与回调。
 */
@Component
public class SettingsPane {
    @Prop
    var themeVersion: Int64
    @Prop
    var themeMode: String
    @Prop
    var monoFont: String
    @Prop
    var timeDisplay: String
    @Prop
    var binaryDisplay: String
    @Prop
    var dangerConfirm: String
    @Prop
    var refreshInterval: String
    @Prop
    var logLimit: String
    @Prop
    var readOnly: Bool
    @Prop
    var status: String
    @Prop
    var diagLines: ArrayList<String>
    @Prop
    var diagStatus: String
    @Prop
    var diagHost: String
    @Prop
    var diagPort: String
    @Prop
    var diagDb: String
    @Prop
    var diagPassword: String
    @Prop
    var diagMode: String
    @Prop
    var onDiagHost: (String) -> Unit
    @Prop
    var onDiagPort: (String) -> Unit
    @Prop
    var onDiagDb: (String) -> Unit
    @Prop
    var onDiagPassword: (String) -> Unit
    @Prop
    var onDiagMode: (String) -> Unit
    @Prop
    var onDiagConnect: () -> Unit
    @Prop
    var onDiagReconnect: () -> Unit
    @Prop
    var onDiagDisconnect: () -> Unit
    @Prop
    var logLines: ArrayList<String>
    @Prop
    var logCount: Int64
    @Prop
    var feedbackInput: String
    @Prop
    var feedbackStatus: String
    @Prop
    var feedbackLines: ArrayList<String>
    @Prop
    var appVersion: String
    @Prop
    var buildTime: String
    @Prop
    var buildId: String
    @Prop
    var targetApi: String
    @Prop
    var onSet: (String, String) -> Unit
    @Prop
    var onRefreshInterval: (String) -> Unit
    @Prop
    var onLogLimit: (String) -> Unit
    @Prop
    var onToggleReadOnly: () -> Unit
    @Prop
    var onResetAppearance: () -> Unit
    @Prop
    var probeBytes: Int64
    @Prop
    var viewBytes: Int64
    @Prop
    var hardBytes: Int64
    @Prop
    var onSetLimit: (String, Int64) -> Unit
    @Prop
    var onRunDiag: () -> Unit
    @Prop
    var onClearLog: () -> Unit
    @Prop
    var onFeedbackInput: (String) -> Unit
    @Prop
    var onLoadFeedback: () -> Unit

    @State
    var section: String = "general"

    @State
    var pressedSection: String = ""

    @State
    var gripAssist: Bool = true

    @Prop
    var restoreScroll: Float64
    @Prop
    var onScrollPos: (Float64) -> Unit

    private let settingsScroller: Scroller = Scroller()

    @Builder
    func optionRow(title: String, key: String, current: String, options: ArrayList<String>, labels: ArrayList<String>) {
        Text(title)
            .fontSize(fsz(12))
            .fontColor(UI_TOKENS.textSecondary)
            .margin(top: 12)
        Row() {
            ForEach(labels,
                itemGenerator: { label: String, index: Int64 =>
                    Button(label)
                        .fontSize(fsz(11))
                        .height(30)
                        .margin(right: 8)
                        .backgroundColor(if (index < options.size && options[index] == current) { UI_TOKENS.accentWash } else { UI_TOKENS.bgSurfaceTertiary })
                        .fontColor(if (index < options.size && options[index] == current) { UI_TOKENS.accent } else { UI_TOKENS.textSecondary })
                        .borderRadius(8)
                        .onClick({ _ =>
                            if (index < options.size) {
                                this.onSet(key, options[index])
                            }
                        })
                },
                keyGenerator: { label: String, index: Int64 => "opt-${key}-${index}-${label}" })
        }
        .width(100.percent)
        .margin(top: 6)
    }

    @Builder
    func infoRow(title: String, value: String) {
        Row() {
            Text(title)
                .fontSize(fsz(12))
                .fontColor(UI_TOKENS.textSecondary)
                .layoutWeight(1)
            Text(if (value.size > 0) { value } else { "未注入" })
                .fontSize(fsz(12))
                .fontColor(UI_TOKENS.textPrimary)
        }
        .width(100.percent)
        .margin(top: 8)
        .alignItems(VerticalAlign.Center)
    }

    @Builder
    func sectionItem(label: String, key: String) {
        Row() {
            Text(label)
                .fontSize(fsz(12))
                .fontColor(if (this.section == key) { UI_TOKENS.accent } else { UI_TOKENS.textSecondary })
                .layoutWeight(1)
        }
        .width(100.percent)
        .height(36)
        .margin(top: 6)
        .padding(left: 14, right: 10)
        .borderRadius(8)
        .backgroundColor(if (this.section == key) { UI_TOKENS.accentWash } else { UI_TOKENS.bgSurface })
        .alignItems(VerticalAlign.Center)
        .scale(x: if (this.pressedSection == key) { 0.96 } else { 1.0 },
            y: if (this.pressedSection == key) { 0.96 } else { 1.0 })
        .onTouch({ event =>
            if (event.eventType == TouchType.Down) {
                this.pressedSection = key
            } else if (event.eventType == TouchType.Up || event.eventType == TouchType.Cancel) {
                this.pressedSection = ""
            }
        })
        .onClick({ _ => this.section = key })
    }

    @Builder
    func navColumn() {
        Column() {
            Column() {
                Image(BRAND_MARK_URI)
                    .width(26)
                    .height(26)
                    .fillColor(UI_TOKENS.textTertiary)
                    .opacity(0.30)
                ForEach(arrayToList(["R", "E", "D", "D", "Y"]),
                    itemGenerator: { ch: String, index: Int64 =>
                        Text(ch)
                            .fontSize(fsz(10))
                            .fontColor(UI_TOKENS.textTertiary)
                            .opacity(0.38)
                            .margin(top: 2)
                    },
                    keyGenerator: { ch: String, index: Int64 => "wm-${index}-${ch}" })
            }
            .width(100.percent)
            .layoutWeight(1)
            .justifyContent(FlexAlign.Center)

            Column() {
                this.sectionItem("常规", "general")
                this.sectionItem("诊断", "diag")
                this.sectionItem("日志", "logs")
                this.sectionItem("反馈", "feedback")
                this.sectionItem("关于", "about")
            }
            .width(100.percent)
        }
        .width(120)
        .height(100.percent)
        .padding(top: 18, right: 8, bottom: 18, left: 8)
        .backgroundColor(UI_TOKENS.bgSurface)
        .alignItems(HorizontalAlign.Center)
    }

    @Builder
    func gripRow() {
        Row() {
            Column() {
                Text("智感握姿")
                    .fontSize(fsz(12))
                    .fontColor(UI_TOKENS.textPrimary)
                Text("根据握持手把栏目让到非握持侧：右手握栏目在左、左手握在右。关闭后固定右手布局。")
                    .fontSize(fsz(10))
                    .fontColor(UI_TOKENS.textTertiary)
                    .margin(top: 2)
            }
            .layoutWeight(1)
            .alignItems(HorizontalAlign.Start)

            Row() {
                Text("")
                    .width(18)
                    .height(18)
                    .borderRadius(9)
                    .backgroundColor(Color.White)
            }
            .width(40)
            .height(22)
            .borderRadius(11)
            .padding(left: if (this.gripAssist) { 19 } else { 3 }, right: if (this.gripAssist) { 3 } else { 19 })
            .backgroundColor(if (this.gripAssist) { UI_TOKENS.accent } else { UI_TOKENS.bgSurfaceTertiary })
            .onClick({ _ => this.gripAssist = !this.gripAssist })
        }
        .width(100.percent)
        .height(48)
        .margin(top: 12)
        .alignItems(VerticalAlign.Center)
    }

    @Builder
    func limitRow(title: String, key: String, current: Int64) {
        Row() {
            Text(title)
                .fontSize(fsz(12))
                .fontColor(UI_TOKENS.textSecondary)
                .layoutWeight(1)
            Text(formatBytes(current))
                .fontSize(fsz(12))
                .fontColor(UI_TOKENS.textPrimary)
            Text("−")
                .fontSize(fsz(15))
                .fontColor(UI_TOKENS.accent)
                .padding(left: 14, right: 8)
                .onClick({ _ => this.onSetLimit(key, stepBytes(current, false)) })
            Text("+")
                .fontSize(fsz(15))
                .fontColor(UI_TOKENS.accent)
                .padding(left: 4, right: 4)
                .onClick({ _ => this.onSetLimit(key, stepBytes(current, true)) })
        }
        .width(100.percent)
        .height(36)
        .alignItems(VerticalAlign.Center)
    }

    @Builder
    func generalSection() {
        Scroll(this.settingsScroller) {
            Column() {
                Column() {
                    Text("外观")
                        .fontSize(fsz(12))
                        .fontColor(UI_TOKENS.textSecondary)
                    this.optionRow("主题", "theme.mode", this.themeMode,
                        arrayToList(["system", "light", "dark"]),
                        arrayToList(["跟随系统", "浅色", "深色"]))
                    this.gripRow()
                }
                .width(100.percent)
                .padding(16)
                .backgroundColor(UI_TOKENS.bgSurface)
                .borderRadius(14)
                .alignItems(HorizontalAlign.Start)

                Column() {
                    Text("显示偏好")
                        .fontSize(fsz(12))
                        .fontColor(UI_TOKENS.textSecondary)
                    this.optionRow("等宽字号", "display.monoFont", this.monoFont,
                        arrayToList(["small", "medium", "large"]),
                        arrayToList(["小", "中", "大"]))
                    this.optionRow("时间显示", "display.time", this.timeDisplay,
                        arrayToList(["relative", "local", "utc"]),
                        arrayToList(["相对时间", "本地时间", "UTC"]))
                    this.optionRow("二进制显示", "display.binary", this.binaryDisplay,
                        arrayToList(["hex", "printable"]),
                        arrayToList(["十六进制", "可打印字符"]))
                    Text("恢复外观默认（仅本分组）")
                        .fontSize(fsz(11))
                        .fontColor(UI_TOKENS.accent)
                        .margin(top: 14)
                        .onClick({ _ => this.onResetAppearance() })
                }
                .width(100.percent)
                .padding(16)
                .margin(top: 12)
                .backgroundColor(UI_TOKENS.bgSurface)
                .borderRadius(14)
                .alignItems(HorizontalAlign.Start)

                Column() {
                    Text("阈值与刷新 · 即时生效")
                        .fontSize(fsz(12))
                        .fontColor(UI_TOKENS.textSecondary)
                    this.limitRow("探测上限", "limit.probeBytes", this.probeBytes)
                    this.limitRow("展示上限", "limit.viewBytes", this.viewBytes)
                    this.limitRow("硬上限", "limit.hardBytes", this.hardBytes)
                    Text("自动刷新频率（即时生效 · 与值页下拉同源）")
                        .fontSize(fsz(11))
                        .fontColor(UI_TOKENS.textTertiary)
                        .margin(top: 10)
                }
                .width(100.percent)
                .padding(16)
                .margin(top: 12)
                .backgroundColor(UI_TOKENS.bgSurface)
                .borderRadius(14)
                .alignItems(HorizontalAlign.Start)

                Column() {
                    Text("安全")
                        .fontSize(fsz(12))
                        .fontColor(UI_TOKENS.textSecondary)
                    this.optionRow("危险操作确认", "danger.confirm", this.dangerConfirm,
                        arrayToList(["always", "high", "off"]),
                        arrayToList(["总是", "高危", "关闭"]))
                    Row() {
                        Text("连接只读")
                            .fontSize(fsz(12))
                            .fontColor(UI_TOKENS.textSecondary)
                            .layoutWeight(1)
                        Button(if (this.readOnly) { "只读" } else { "可写" })
                            .fontSize(fsz(11))
                            .height(30)
                            .backgroundColor(if (this.readOnly) { UI_TOKENS.accentWash } else { UI_TOKENS.bgSurfaceTertiary })
                            .fontColor(if (this.readOnly) { UI_TOKENS.accent } else { UI_TOKENS.textSecondary })
                            .borderRadius(8)
                            .onClick({ _ => this.onToggleReadOnly() })
                    }
                    .width(100.percent)
                    .margin(top: 12)
                    .alignItems(VerticalAlign.Center)

                    Text("刷新间隔（秒，0 表示关闭）")
                        .fontSize(fsz(12))
                        .fontColor(UI_TOKENS.textSecondary)
                        .margin(top: 18)
                    Row() {
                        TextInput(placeholder: "0", text: this.refreshInterval)
                            .fontSize(fsz(12))
                            .height(34)
                            .layoutWeight(1)
                            .backgroundColor(UI_TOKENS.bgSurfaceTertiary)
                            .borderRadius(8)
                            .onChange({ value => this.onRefreshInterval(value) })
                        Button("应用")
                            .fontSize(fsz(11))
                            .height(34)
                            .width(64)
                            .margin(left: 8)
                            .backgroundColor(UI_TOKENS.accent)
                            .fontColor(0xFFFFFFFF)
                            .borderRadius(8)
                            .onClick({ _ => this.onSet("refresh.interval", this.refreshInterval) })
                    }
                    .width(100.percent)
                    .margin(top: 6)
                    .alignItems(VerticalAlign.Center)

                }
                .width(100.percent)
                .padding(16)
                .margin(top: 12)
                .backgroundColor(UI_TOKENS.bgSurface)
                .borderRadius(14)
                .alignItems(HorizontalAlign.Start)

                if (this.status.size > 0) {
                    Text(this.status)
                        .fontSize(fsz(11))
                        .fontColor(UI_TOKENS.textTertiary)
                        .margin(top: 12)
                }
            }
            .width(100.percent)
            .padding(top: 20, right: 20, bottom: 24, left: 20)
            .alignItems(HorizontalAlign.Start)
        }
        .width(100.percent)
        .height(100.percent)
        .align(Alignment.TopStart)
        .onScrollStop({ =>
            match (this.settingsScroller.currentOffset()) {
                case Some(offset) => this.onScrollPos(offset.yOffset)
                case None => ()
            }
        })
        .onAppear({ =>
            if (this.restoreScroll > 0.5) {
                this.settingsScroller.scrollTo(xOffset: 0.0, yOffset: this.restoreScroll, animation: false)
            }
        })
    }

    @Builder
    func diagSection() {
        Scroll() {
            Column() {
                Text("诊断")
                    .fontSize(fsz(13))
                    .fontColor(UI_TOKENS.textPrimary)
                Row() {
                    Text("单机")
                        .fontSize(fsz(11))
                        .fontColor(if (this.diagMode == "standalone") { UI_TOKENS.accent } else { UI_TOKENS.textSecondary })
                        .padding(left: 10, right: 10, top: 4, bottom: 4)
                        .backgroundColor(if (this.diagMode == "standalone") { UI_TOKENS.accentWash } else { UI_TOKENS.bgSurfaceTertiary })
                        .borderRadius(8)
                        .onClick({ _ => this.onDiagMode("standalone") })
                    Text("Sentinel")
                        .fontSize(fsz(11))
                        .fontColor(if (this.diagMode == "sentinel") { UI_TOKENS.accent } else { UI_TOKENS.textSecondary })
                        .padding(left: 10, right: 10, top: 4, bottom: 4)
                        .backgroundColor(if (this.diagMode == "sentinel") { UI_TOKENS.accentWash } else { UI_TOKENS.bgSurfaceTertiary })
                        .borderRadius(8)
                        .margin(left: 6)
                        .onClick({ _ => this.onDiagMode("sentinel") })
                    Text("Cluster")
                        .fontSize(fsz(11))
                        .fontColor(if (this.diagMode == "cluster") { UI_TOKENS.accent } else { UI_TOKENS.textSecondary })
                        .padding(left: 10, right: 10, top: 4, bottom: 4)
                        .backgroundColor(if (this.diagMode == "cluster") { UI_TOKENS.accentWash } else { UI_TOKENS.bgSurfaceTertiary })
                        .borderRadius(8)
                        .margin(left: 6)
                        .onClick({ _ => this.onDiagMode("cluster") })
                }
                .width(100.percent)
                .margin(top: 8)

                Row() {
                    TextInput(placeholder: "主机", text: this.diagHost)
                        .fontSize(fsz(12))
                        .height(34)
                        .layoutWeight(1)
                        .backgroundColor(UI_TOKENS.bgSurfaceTertiary)
                        .borderRadius(8)
                        .onChange({ value => this.onDiagHost(value) })
                    TextInput(placeholder: "端口", text: this.diagPort)
                        .fontSize(fsz(12))
                        .height(34)
                        .width(96)
                        .margin(left: 8)
                        .backgroundColor(UI_TOKENS.bgSurfaceTertiary)
                        .borderRadius(8)
                        .onChange({ value => this.onDiagPort(value) })
                }
                .width(100.percent)
                .margin(top: 8)

                Row() {
                    TextInput(placeholder: "密码（无密码留空）", text: this.diagPassword)
                        .fontSize(fsz(12))
                        .height(34)
                        .layoutWeight(1)
                        .backgroundColor(UI_TOKENS.bgSurfaceTertiary)
                        .borderRadius(8)
                        .onChange({ value => this.onDiagPassword(value) })
                    TextInput(placeholder: "库", text: this.diagDb)
                        .fontSize(fsz(12))
                        .height(34)
                        .width(72)
                        .margin(left: 8)
                        .backgroundColor(UI_TOKENS.bgSurfaceTertiary)
                        .borderRadius(8)
                        .onChange({ value => this.onDiagDb(value) })
                }
                .width(100.percent)
                .margin(top: 8)

                Row() {
                    Button("连接")
                        .fontSize(fsz(11))
                        .height(32)
                        .backgroundColor(UI_TOKENS.accent)
                        .fontColor(0xFFFFFFFF)
                        .borderRadius(8)
                        .onClick({ _ => this.onDiagConnect() })
                    Button("重连")
                        .fontSize(fsz(11))
                        .height(32)
                        .margin(left: 8)
                        .backgroundColor(UI_TOKENS.bgSurfaceTertiary)
                        .fontColor(UI_TOKENS.textSecondary)
                        .borderRadius(8)
                        .onClick({ _ => this.onDiagReconnect() })
                    Button("断开")
                        .fontSize(fsz(11))
                        .height(32)
                        .margin(left: 8)
                        .backgroundColor(UI_TOKENS.bgSurfaceTertiary)
                        .fontColor(UI_TOKENS.textSecondary)
                        .borderRadius(8)
                        .onClick({ _ => this.onDiagDisconnect() })
                    Button("自检")
                        .fontSize(fsz(11))
                        .height(32)
                        .margin(left: 8)
                        .backgroundColor(UI_TOKENS.bgSurfaceTertiary)
                        .fontColor(UI_TOKENS.accent)
                        .borderRadius(8)
                        .onClick({ _ => this.onRunDiag() })
                }
                .width(100.percent)
                .margin(top: 10)

                Row() {
                    Text(this.diagStatus)
                        .fontSize(fsz(11))
                        .fontColor(UI_TOKENS.textTertiary)
                        .layoutWeight(1)
                        .maxLines(2)
                }
                .width(100.percent)
                .margin(top: 8)

                ForEach(this.diagLines,
                    itemGenerator: { item: String, index: Int64 =>
                        Text(item)
                            .fontSize(fsz(10))
                            .fontColor(if (item.startsWith("✓")) { UI_TOKENS.success } else { UI_TOKENS.danger })
                            .width(100.percent)
                            .margin(top: 4)
                    },
                    keyGenerator: { item: String, index: Int64 => "diag-${index}-${item}" })
            }
            .width(100.percent)
            .padding(16)
            .margin(top: 20, right: 20, bottom: 24, left: 20)
            .backgroundColor(UI_TOKENS.bgSurface)
            .borderRadius(14)
            .alignItems(HorizontalAlign.Start)
        }
        .width(100.percent)
        .height(100.percent)
        .align(Alignment.TopStart)
    }

    @Builder
    func logsSection() {
        Scroll() {
            Column() {
                Text("日志")
                    .fontSize(fsz(13))
                    .fontColor(UI_TOKENS.textPrimary)
                Text("日志保留条数（1–5000）")
                    .fontSize(fsz(12))
                    .fontColor(UI_TOKENS.textSecondary)
                    .margin(top: 12)
                Row() {
                    TextInput(placeholder: "400", text: this.logLimit)
                        .fontSize(fsz(12))
                        .height(34)
                        .layoutWeight(1)
                        .backgroundColor(UI_TOKENS.bgSurface)
                        .borderRadius(8)
                        .onChange({ value => this.onLogLimit(value) })
                    Button("应用")
                        .fontSize(fsz(11))
                        .height(34)
                        .width(64)
                        .margin(left: 8)
                        .backgroundColor(UI_TOKENS.accent)
                        .fontColor(0xFFFFFFFF)
                        .borderRadius(8)
                        .onClick({ _ => this.onSet("log.limit", this.logLimit) })
                }
                .width(100.percent)
                .margin(top: 6)
                .alignItems(VerticalAlign.Center)

                Row() {
                    Text("日志 · ${this.logCount} 条（上限 ${this.logLimit}）")
                        .fontSize(fsz(12))
                        .fontColor(UI_TOKENS.textSecondary)
                        .layoutWeight(1)
                    Button("清空")
                        .fontSize(fsz(11))
                        .height(28)
                        .backgroundColor(UI_TOKENS.bgSurface)
                        .fontColor(UI_TOKENS.textSecondary)
                        .borderRadius(6)
                        .onClick({ _ => this.onClearLog() })
                }
                .width(100.percent)
                .margin(top: 18)
                .alignItems(VerticalAlign.Center)

                ForEach(this.logLines,
                    itemGenerator: { item: String, index: Int64 =>
                        Text(item)
                            .fontSize(fsz(10))
                            .fontColor(if (item.contains(" E ")) { UI_TOKENS.danger } else { UI_TOKENS.textTertiary })
                            .width(100.percent)
                            .margin(top: 3)
                    },
                    keyGenerator: { item: String, index: Int64 => "log-${index}-${item}" })
            }
            .width(100.percent)
            .padding(16)
            .margin(top: 20, right: 20, bottom: 24, left: 20)
            .backgroundColor(UI_TOKENS.bgSurface)
            .borderRadius(14)
            .alignItems(HorizontalAlign.Start)
        }
        .width(100.percent)
        .height(100.percent)
        .align(Alignment.TopStart)
    }

    @Builder
    func feedbackSection() {
        Scroll() {
            Column() {
                Text("反馈")
                    .fontSize(fsz(13))
                    .fontColor(UI_TOKENS.textPrimary)
                Row() {
                    TextInput(placeholder: "按标题过滤 issue", text: this.feedbackInput)
                        .fontSize(fsz(11))
                        .height(32)
                        .layoutWeight(1)
                        .backgroundColor(UI_TOKENS.bgSurface)
                        .borderRadius(8)
                        .onChange({ value => this.onFeedbackInput(value) })
                    Button("加载 issues")
                        .fontSize(fsz(11))
                        .height(32)
                        .width(88)
                        .margin(left: 8)
                        .backgroundColor(UI_TOKENS.bgSurface)
                        .fontColor(UI_TOKENS.textSecondary)
                        .borderRadius(8)
                        .onClick({ _ => this.onLoadFeedback() })
                }
                .width(100.percent)
                .margin(top: 8)
                .alignItems(VerticalAlign.Center)

                if (this.feedbackStatus.size > 0) {
                    Text(this.feedbackStatus)
                        .fontSize(fsz(10))
                        .fontColor(UI_TOKENS.textTertiary)
                        .margin(top: 6)
                }

                ForEach(this.feedbackLines,
                    itemGenerator: { item: String, index: Int64 =>
                        Text(item)
                            .fontSize(fsz(10))
                            .fontColor(UI_TOKENS.textSecondary)
                            .width(100.percent)
                            .margin(top: 3)
                    },
                    keyGenerator: { item: String, index: Int64 => "fb-${index}-${item}" })
            }
            .width(100.percent)
            .padding(16)
            .margin(top: 20, right: 20, bottom: 24, left: 20)
            .backgroundColor(UI_TOKENS.bgSurface)
            .borderRadius(14)
            .alignItems(HorizontalAlign.Start)
        }
        .width(100.percent)
        .height(100.percent)
        .align(Alignment.TopStart)
    }

    @Builder
    func aboutSection() {
        Scroll() {
            Column() {
                Text("应用")
                    .fontSize(fsz(13))
                    .fontColor(UI_TOKENS.textPrimary)
                Text("Reddy · 原生仓颉 UI · MIT License")
                    .fontSize(fsz(11))
                    .fontColor(UI_TOKENS.textTertiary)
                    .margin(top: 4)
                this.infoRow("版本", this.appVersion)
                this.infoRow("构建时间", this.buildTime)
                this.infoRow("构建标识", this.buildId)
                this.infoRow("目标 API", this.targetApi)

                Text("授权说明")
                    .fontSize(fsz(13))
                    .fontColor(UI_TOKENS.textPrimary)
                    .margin(top: 18)
                Text("本项目以 MIT License 发布；第三方依赖分别按其各自许可证授权。")
                    .fontSize(fsz(11))
                    .fontColor(UI_TOKENS.textTertiary)
                    .margin(top: 4)

                Text("第三方依赖")
                    .fontSize(fsz(13))
                    .fontColor(UI_TOKENS.textPrimary)
                    .margin(top: 18)
                Text("redis-sdk · hyperion · cangjie-stdx · OpenSSL（详见 README）")
                    .fontSize(fsz(11))
                    .fontColor(UI_TOKENS.textTertiary)
                    .margin(top: 4)
            }
            .width(100.percent)
            .padding(16)
            .margin(top: 20, right: 20, bottom: 24, left: 20)
            .backgroundColor(UI_TOKENS.bgSurface)
            .borderRadius(14)
            .alignItems(HorizontalAlign.Start)
        }
        .width(100.percent)
        .height(100.percent)
        .align(Alignment.TopStart)
    }

    func build() {
        Row() {
            this.navColumn()

            Column() {
                if (this.section == "diag") {
                    this.diagSection()
                } else if (this.section == "logs") {
                    this.logsSection()
                } else if (this.section == "feedback") {
                    this.feedbackSection()
                } else if (this.section == "about") {
                    this.aboutSection()
                } else {
                    this.generalSection()
                }
            }
            .layoutWeight(1)
            .height(100.percent)
            .backgroundColor(UI_TOKENS.bgPage)
        }
        .width(100.percent)
        .height(100.percent)
        .backgroundColor(UI_TOKENS.bgPage)
    }
}

func arrayToList(items: Array<String>): ArrayList<String> {
    let out = ArrayList<String>()
    for (item in items) {
        out.add(item)
    }
    return out
}

/** 阈值展示：B / KB / MB，整除时不带小数，否则保留一位。 */
func formatBytes(size: Int64): String {
    let unit: Int64 = if (size >= 1048576) { 1048576 } else if (size >= 1024) { 1024 } else { 1 }
    let suffix = if (unit == 1048576) { " MB" } else if (unit == 1024) { " KB" } else { " B" }
    let whole = size / unit
    let tenth = (size % unit) * 10 / unit
    if (tenth == 0) {
        return whole.toString() + suffix
    }
    return whole.toString() + "." + tenth.toString() + suffix
}

/** 步进：小于 1KB 用 512B，1KB~1MB 用 1KB，超过 1MB 用 1MB；最小 512B。 */
func stepBytes(size: Int64, up: Bool): Int64 {
    let step: Int64 = if (size >= 1048576) { 1048576 } else if (size >= 1024) { 1024 } else { 512 }
    let next = if (up) { size + step } else { size - step }
    return if (next < 512) { 512 } else { next }
}
