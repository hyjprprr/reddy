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
 */
@Component
public class ConsolePane {
    @Prop
    var themeVersion: Int64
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

    func build() {
        Column() {
            List() {
                ForEach(this.lines,
                    itemGenerator: { item: ConsoleLine, index: Int64 =>
                        ListItem() {
                            Text(item.text)
                                .fontSize(fsz(12))
                                .fontColor(consoleLineColor(item.kind))
                                .width(100.percent)
                                .textAlign(TextAlign.Start)
                                .padding(left: Float64(item.indent) * 12.0, right: 0)
                        }
                        .margin(bottom: 4)
                    },
                    keyGenerator: { item: ConsoleLine, index: Int64 => "${index}-${item.kind}-${item.text}" })
            }
            .width(100.percent)
            .layoutWeight(1)
            .alignListItem(ListItemAlign.Start)

            if (this.shortcutHints.size > 0) {
                Scroll() {
                    Row() {
                        ForEach(this.shortcutHints,
                            itemGenerator: { item: String, index: Int64 =>
                                Button(item)
                                    .fontSize(fsz(10))
                                    .height(24)
                                    .margin(right: 6)
                                    .backgroundColor(UI_TOKENS.bgSurface)
                                    .fontColor(UI_TOKENS.textTertiary)
                                    .borderRadius(6)
                                    .onClick({ _ => this.onSuggest(item) })
                            },
                            keyGenerator: { item: String, index: Int64 => "hint-${index}-${item}" })
                    }
                }
                .width(100.percent)
                .scrollable(ScrollDirection.Horizontal)
                .scrollBar(BarState.Off)
                .margin(top: 8)
            }

            if (this.suggestions.size > 0) {
                Scroll() {
                    Row() {
                        ForEach(this.suggestions,
                            itemGenerator: { item: String, index: Int64 =>
                                Button(item)
                                    .fontSize(fsz(11))
                                    .height(28)
                                    .margin(right: 6)
                                    .backgroundColor(UI_TOKENS.accentWash)
                                    .fontColor(UI_TOKENS.accent)
                                    .borderRadius(8)
                                    .onClick({ _ => this.onSuggest(item) })
                            },
                            keyGenerator: { item: String, index: Int64 => "sug-${index}-${item}" })
                    }
                }
                .width(100.percent)
                .scrollable(ScrollDirection.Horizontal)
                .scrollBar(BarState.Off)
                .margin(top: 6)
            }

            Text("历史")
                .fontSize(fsz(12))
                .fontColor(UI_TOKENS.textTertiary)
                .margin(top: 12)

            List() {
                ForEach(this.history,
                    itemGenerator: { item: String, index: Int64 =>
                        ListItem() {
                            Text(clipConsole(item, 120))
                                .fontSize(fsz(12))
                                .fontColor(UI_TOKENS.textSecondary)
                                .width(100.percent)
                                .height(34)
                                .textAlign(TextAlign.Start)
                                .onClick({ _ => this.onHistory(item) })
                        }
                    },
                    keyGenerator: { item: String, index: Int64 => "${index}-${item}" })
            }
            .width(100.percent)
            .height(120)

            Row() {
                TextInput(placeholder: "输入命令，例如 GET orders", text: this.cmdText)
                    .fontSize(fsz(13))
                    .height(40)
                    .layoutWeight(1)
                    .backgroundColor(UI_TOKENS.bgSurface)
                    .borderRadius(10)
                    .onChange({ value => this.onCmdChange(value) })
                    .onSubmit({ _ => this.onRun() })
                Button("执行")
                    .fontSize(fsz(13))
                    .height(40)
                    .width(80)
                    .margin(left: 8)
                    .backgroundColor(UI_TOKENS.accent)
                    .fontColor(0xFFFFFFFF)
                    .borderRadius(10)
                    .onClick({ _ => this.onRun() })
            }
            .width(100.percent)
            .margin(top: 8)
            .alignItems(VerticalAlign.Center)
        }
        .width(100.percent)
        .layoutWeight(1)
        .padding(top: 14, right: 20, bottom: 14, left: 20)
        .alignItems(HorizontalAlign.Start)
    }
}

