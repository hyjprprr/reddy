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
                        .backgroundColor(if (index < options.size && options[index] == current) { UI_TOKENS.accentWash } else { UI_TOKENS.bgSurface })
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
    func generalSection() {
        Scroll() {
            Column() {
                Text("外观")
                    .fontSize(fsz(13))
                    .fontColor(UI_TOKENS.textPrimary)
                this.optionRow("主题", "theme.mode", this.themeMode,
                    arrayToList(["system", "light", "dark"]),
                    arrayToList(["跟随系统", "浅色", "深色"]))
                this.optionRow("字体缩放", "display.monoFont", this.monoFont,
                    arrayToList(["small", "medium", "large"]),
                    arrayToList(["小", "中", "大"]))

                Text("显示偏好")
                    .fontSize(fsz(13))
                    .fontColor(UI_TOKENS.textPrimary)
                    .margin(top: 18)
                this.optionRow("时间显示", "display.time", this.timeDisplay,
                    arrayToList(["relative", "local", "utc"]),
                    arrayToList(["相对", "本地", "UTC"]))
                this.optionRow("二进制显示", "display.binary", this.binaryDisplay,
                    arrayToList(["hex", "printable"]),
                    arrayToList(["十六进制", "可打印"]))

                Text("安全")
                    .fontSize(fsz(13))
                    .fontColor(UI_TOKENS.textPrimary)
                    .margin(top: 18)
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
                        .backgroundColor(if (this.readOnly) { UI_TOKENS.accentWash } else { UI_TOKENS.bgSurface })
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
                        .backgroundColor(UI_TOKENS.bgSurface)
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

                Button("重置外观设置")
                    .fontSize(fsz(11))
                    .height(32)
                    .margin(top: 18)
                    .backgroundColor(UI_TOKENS.bgSurface)
                    .fontColor(UI_TOKENS.textSecondary)
                    .borderRadius(8)
                    .onClick({ _ => this.onResetAppearance() })

                if (this.status.size > 0) {
                    Text(this.status)
                        .fontSize(fsz(11))
                        .fontColor(UI_TOKENS.textTertiary)
                        .margin(top: 12)
                }
            }
            .width(100.percent)
            .padding(top: 24, right: 20, bottom: 24, left: 20)
            .alignItems(HorizontalAlign.Start)
        }
        .width(100.percent)
        .height(100.percent)
        .align(Alignment.TopStart)
    }

    @Builder
    func diagSection() {
        Scroll() {
            Column() {
                Text("诊断")
                    .fontSize(fsz(13))
                    .fontColor(UI_TOKENS.textPrimary)
                Row() {
                    Text(this.diagStatus)
                        .fontSize(fsz(11))
                        .fontColor(UI_TOKENS.textTertiary)
                        .layoutWeight(1)
                    Button("运行自检")
                        .fontSize(fsz(11))
                        .height(30)
                        .backgroundColor(UI_TOKENS.accent)
                        .fontColor(0xFFFFFFFF)
                        .borderRadius(8)
                        .onClick({ _ => this.onRunDiag() })
                }
                .width(100.percent)
                .margin(top: 8)
                .alignItems(VerticalAlign.Center)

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
            .padding(top: 24, right: 20, bottom: 24, left: 20)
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
            .padding(top: 24, right: 20, bottom: 24, left: 20)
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
            .padding(top: 24, right: 20, bottom: 24, left: 20)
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
            .padding(top: 24, right: 20, bottom: 24, left: 20)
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
