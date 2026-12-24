package ohos_app_cangjie_entry.ui

import kit.ArkUI.*
import ohos.arkui.state_macro_manage.*
import std.collection.ArrayList
import reddy_engine.ConsoleLine

/** 终端行着色：命令回显 / 错误 / 提示 / 普通输出。 */
func consoleLineColor(kind: String): Int64 {
    if (kind == "cmd") {
        return UI_TOKENS.accent
    }
    if (kind == "err") {
        return UI_TOKENS.danger
    }
    if (kind == "warn") {
        return UI_TOKENS.warn
    }
    if (kind == "note" || kind == "nil" || kind == "empty") {
        return UI_TOKENS.textTertiary
    }
    return UI_TOKENS.textPrimary
}

/** 历史项截断，避免超长命令撑破单行。 */
func clipConsole(text: String, limit: Int64): String {
    if (text.size <= limit) {
        return text
    }
    return text[..limit] + "…"
}

/**
 * 终端面板：命令输出、输入框、历史。
 * 行模型由引擎给出（kind + indent），这里只按语义上色。
 * 未连接时整页让位给空态，不显示输入条与历史，与 ArkTS 源码一致。
 */
@Component
public class ConsolePane {
    @Prop
    var themeVersion: Int64
    @Prop
    var connected: Bool
    @Prop
    var lines: ArrayList<ConsoleLine>
    @Prop
    var history: ArrayList<String>
    @Prop
    var cmdText: String
    @Prop
    var suggestions: ArrayList<String>
    @Prop
    var shortcutHints: ArrayList<String>
    @Prop
    var onCmdChange: (String) -> Unit
    @Prop
    var onRun: () -> Unit
    @Prop
    var onHistory: (String) -> Unit
    @Prop
    var onSuggest: (String) -> Unit
    @Prop
    var dbText: String
    @Prop
    var onToggleDbPicker: () -> Unit

    /** 历史导航游标：-1 表示不在历史里（新输入）。历史按「新→旧」存放。 */
    @State
    var histIndex: Int64 = -1

    private func stepHistory(up: Bool): Unit {
        if (this.history.size == 0) {
            return
        }
        if (up) {
            if (this.histIndex < 0) {
                this.histIndex = 0
            } else if (this.histIndex < this.history.size - 1) {
                this.histIndex += 1
            }
        } else {
            if (this.histIndex > 0) {
                this.histIndex -= 1
            } else {
                this.histIndex = -1
                this.onHistory("")
                return
            }
        }
        if (this.histIndex >= 0 && this.histIndex < this.history.size) {
            this.onHistory(this.history[this.histIndex])
        }
    }

    @Builder
    func emptyState() {
        Column() {
            Text(">_")
                .fontSize(fsz(28))
                .fontColor(UI_TOKENS.textTertiary)
            Text("未连接")
                .fontSize(fsz(14))
                .fontColor(UI_TOKENS.textPrimary)
                .margin(top: 8)
            Text("终端会把命令发到当前连接。先在左侧连接列表里连上一个实例。")
                .fontSize(fsz(12))
                .fontColor(UI_TOKENS.textSecondary)
                .textAlign(TextAlign.Center)
                .lineHeight(18)
                .constraintSize(maxWidth: 360)
                .margin(top: 8)
        }
        .width(100.percent)
        .layoutWeight(1)
        .justifyContent(FlexAlign.Center)
        .alignItems(HorizontalAlign.Center)
        .padding(16)
    }

    @Builder
    func outputArea() {
        Row() {
            Text("输出")
                .fontSize(fsz(11))
                .fontColor(UI_TOKENS.textTertiary)
        }
        .width(100.percent)
        .padding(left: 12, right: 12, top: 6)

        List() {
            ForEach(this.lines,
                itemGenerator: { item: ConsoleLine, index: Int64 =>
                    ListItem() {
                        Text(if (item.text.size == 0) { " " } else { item.text })
                            .fontSize(fsz(12))
                            .fontColor(consoleLineColor(item.kind))
                            .width(100.percent)
                            .textAlign(TextAlign.Start)
                            .padding(left: Float64(item.indent) * 12.0, right: 0)
                    }
                    .margin(bottom: 1)
                },
                keyGenerator: { item: ConsoleLine, index: Int64 => "${index}-${item.kind}-${item.text}" })
            if (this.lines.size == 0) {
                ListItem() {
                    Column() {
                        Text("输入任意命令开始，比如 PING / INFO / SCAN 0 COUNT 20")
                            .fontSize(fsz(11))
                            .fontColor(UI_TOKENS.textTertiary)
                            .textAlign(TextAlign.Center)
                            .width(100.percent)
                    }
                    .width(100.percent)
                    .padding(top: 24, bottom: 24)
                    .alignItems(HorizontalAlign.Center)
                }
            }
        }
        .width(100.percent)
        .layoutWeight(1)
        .alignListItem(ListItemAlign.Start)
        .padding(left: 12, right: 12, top: 4, bottom: 8)
    }

    @Builder
    func suggestionRow() {
        if (this.shortcutHints.size > 0) {
            Scroll() {
                Row() {
                    ForEach(this.shortcutHints,
                        itemGenerator: { item: String, index: Int64 =>
                            Text(item)
                                .fontSize(fsz(11))
                                .fontColor(UI_TOKENS.accent)
                                .padding(left: 8, right: 8, top: 4, bottom: 4)
                                .borderRadius(4)
                                .backgroundColor(UI_TOKENS.accentWash)
                                .margin(right: 4)
                                .onClick({ _ => this.onSuggest(item) })
                        },
                        keyGenerator: { item: String, index: Int64 => "hint-${index}-${item}" })
                }
                .width(100.percent)
            }
            .width(100.percent)
            .scrollable(ScrollDirection.Horizontal)
            .scrollBar(BarState.Off)
            .padding(left: 12, right: 12, bottom: 6)
        }

        if (this.suggestions.size > 0) {
            Scroll() {
                Row() {
                    ForEach(this.suggestions,
                        itemGenerator: { item: String, index: Int64 =>
                            Text(item)
                                .fontSize(fsz(11))
                                .fontColor(UI_TOKENS.accent)
                                .padding(left: 8, right: 8, top: 4, bottom: 4)
                                .borderRadius(4)
                                .backgroundColor(UI_TOKENS.accentWash)
                                .margin(right: 4)
                                .onClick({ _ => this.onSuggest(item) })
                        },
                        keyGenerator: { item: String, index: Int64 => "sug-${index}-${item}" })
                }
                .width(100.percent)
            }
            .width(100.percent)
            .scrollable(ScrollDirection.Horizontal)
            .scrollBar(BarState.Off)
            .padding(left: 12, right: 12, bottom: 6)
        }
    }

    @Builder
    func historyRow() {
        if (this.history.size > 0) {
            Row() {
                Text("历史")
                    .fontSize(fsz(10))
                    .fontColor(UI_TOKENS.textTertiary)
                    .margin(right: 6)
                Scroll() {
                    Row() {
                        ForEach(this.history,
                            itemGenerator: { item: String, index: Int64 =>
                                Text(clipConsole(item, 40))
                                    .fontSize(fsz(11))
                                    .fontColor(UI_TOKENS.textSecondary)
                                    .padding(left: 8, right: 8, top: 4, bottom: 4)
                                    .borderRadius(4)
                                    .backgroundColor(UI_TOKENS.bgSurfaceTertiary)
                                    .margin(right: 4)
                                    .onClick({ _ => this.onHistory(item) })
                            },
                            keyGenerator: { item: String, index: Int64 => "${index}-${item}" })
                    }
                }
                .scrollable(ScrollDirection.Horizontal)
                .scrollBar(BarState.Off)
                .layoutWeight(1)
            }
            .width(100.percent)
            .padding(left: 12, right: 12, bottom: 6)
            .alignItems(VerticalAlign.Center)
        }
    }

    @Builder
    func inputBar() {
        Row() {
            Text("db${this.dbText.trimAscii()}>")
                .fontSize(fsz(12))
                .fontColor(UI_TOKENS.accent)
                .padding(left: 8, right: 8, top: 4, bottom: 4)
                .borderRadius(4)
                .backgroundColor(UI_TOKENS.accentWash)
                .margin(right: 8)
                .onClick({ _ => this.onToggleDbPicker() })
            TextInput(placeholder: "输入命令，↑↓ 历史，Tab 补全", text: this.cmdText)
                .fontSize(fsz(12))
                .height(36)
                .layoutWeight(1)
                .backgroundColor(UI_TOKENS.bgSurfaceTertiary)
                .borderRadius(8)
                .onChange({ value =>
                    this.histIndex = -1
                    this.onCmdChange(value)
                })
                .onSubmit({ _ =>
                    this.histIndex = -1
                    this.onRun()
                })
                .onKeyEvent({ event =>
                    if (event.keyType == KeyType.Down) {
                        if (event.keyCode == 4096) {
                            this.stepHistory(true)
                        } else if (event.keyCode == 2048) {
                            this.stepHistory(false)
                        }
                    }
                })
            Button("执行")
                .fontSize(fsz(12))
                .height(36)
                .width(72)
                .margin(left: 8)
                .backgroundColor(UI_TOKENS.accent)
                .fontColor(0xFFFFFFFF)
                .borderRadius(8)
                .onClick({ _ => this.onRun() })
        }
        .width(100.percent)
        .alignItems(VerticalAlign.Center)
        .padding(left: 12, right: 12, top: 8, bottom: 8)
        .backgroundColor(UI_TOKENS.bgSurface)
    }

    func build() {
        Column() {
            if (!this.connected) {
                this.emptyState()
            } else {
                this.outputArea()
                this.suggestionRow()
                this.historyRow()
                this.inputBar()
            }
        }
        .width(100.percent)
        .layoutWeight(1)
        .alignItems(HorizontalAlign.Start)
        .backgroundColor(UI_TOKENS.bgPage)
    }
}
