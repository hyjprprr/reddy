package ohos_app_cangjie_entry.ui

import kit.ArkUI.*
import ohos.arkui.state_macro_manage.*
import std.collection.ArrayList

/** 终端行着色：命令回显 / 错误 / 普通输出。 */
func consoleLineColor(line: String): Int64 {
    if (line.startsWith(">")) {
        return UI_TOKENS.accent
    }
    if (line.startsWith("ERR")) {
        return UI_TOKENS.danger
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
 * 只持展示数据与回调，命令执行与历史持久化仍在父组件/宿主层。
 */
@Component
public class ConsolePane {
    @Prop
    var lines: ArrayList<String>
    @Prop
    var history: ArrayList<String>
    @Prop
    var cmdText: String
    @Prop
    var onCmdChange: (String) -> Unit
    @Prop
    var onRun: () -> Unit
    @Prop
    var onHistory: (String) -> Unit

    func build() {
        Column() {
            List() {
                ForEach(this.lines,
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
                    .backgroundColor(UI_TOKENS.bgSurface)
                    .borderRadius(10)
                    .onChange({ value => this.onCmdChange(value) })
                    .onSubmit({ _ => this.onRun() })
                Button("执行")
                    .fontSize(13)
                    .height(40)
                    .width(80)
                    .margin(left: 8)
                    .backgroundColor(UI_TOKENS.accent)
                    .fontColor(0xFFFFFFFF)
                    .borderRadius(10)
                    .onClick({ _ => this.onRun() })
            }
            .width(100.percent)
            .margin(top: 10)
            .alignItems(VerticalAlign.Center)

            Text("历史")
                .fontSize(12)
                .fontColor(UI_TOKENS.textTertiary)
                .margin(top: 12)

            List() {
                ForEach(this.history,
                    itemGenerator: { item: String, index: Int64 =>
                        ListItem() {
                            Text(clipConsole(item, 120))
                                .fontSize(12)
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
            .height(150)
        }
        .width(100.percent)
        .layoutWeight(1)
        .padding(top: 14, right: 20, bottom: 14, left: 20)
        .alignItems(HorizontalAlign.Start)
    }
}
