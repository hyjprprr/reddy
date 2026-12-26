package ohos_app_cangjie_entry.ui

import kit.ArkUI.*
import ohos.arkui.state_macro_manage.*
import std.collection.ArrayList
import reddy_engine.ConsoleLine
import ohos_app_cangjie_entry.ffi.copyPlainText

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
    if (kind == "note") {
        return UI_TOKENS.textSecondary
    }
    if (kind == "meta" || kind == "nil" || kind == "empty") {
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
    @Watch[onLinesChanged]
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
    /** 输入条下方让位高度（vp）：由外壳按「dock 是否可见 / 键盘是否弹起」算好传入。 */
    @Prop
    var bottomInset: Int64
    @Prop
    var onToggleDbPicker: () -> Unit
    /** 输入框聚焦/失焦：通知外壳收起 dock 并给输入条让出键盘高度。 */
    @Prop
    var onKeyboardActive: (Bool) -> Unit

    /** 输出区滚动控制器：新行进入布局后贴底。 */
    private let outputScroller: Scroller = Scroller()
    private var contentHeight: Float64 = 0.0
    private var viewportHeight: Float64 = 0.0
    private var followTail: Bool = true

    private func isNearBottom(tolerance: Float64): Bool {
        if (this.contentHeight <= 0.0) {
            return true
        }
        match (this.outputScroller.currentOffset()) {
            case Some(offset) =>
                return offset.yOffset + this.viewportHeight >= this.contentHeight - tolerance
            case None => return true
        }
    }

    /** 新行追加后：仅在用户处于底部时跟随贴底，上翻回看历史时保持位置。 */
    func onLinesChanged(): Unit {
        this.followTail = this.isNearBottom(48.0)
        if (!this.followTail) {
            return
        }
        try {
            this.outputScroller.scrollEdge(Edge.Bottom)
        } catch (err: Exception) {
            ()
        }
    }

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

    /** 建议行数据源：空输入给快捷指令，输入中给补全候选，二者互斥。 */
    private func suggestionItems(): ArrayList<String> {
        return if (this.cmdText.size == 0) { this.shortcutHints } else { this.suggestions }
    }

    /** 复制全部输出：逐行拼接后写系统剪贴板，结果用 toast 反馈。 */
    private func copyAllOutput(): Unit {
        var text = ""
        for (line in this.lines) {
            if (text.size > 0) {
                text = text + "\n"
            }
            text = text + line.text
        }
        if (text.size == 0) {
            return
        }
        let failure = copyPlainText(text)
        let message = if (failure.size == 0) { "输出已复制" } else { "复制失败：" + failure }
        getUIContext().getPromptAction().showToast(ShowToastOptions(message: message, duration: 1500))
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
            Blank()
            Text("复制全部")
                .fontSize(fsz(11))
                .fontColor(UI_TOKENS.accent)
                .onClick({ _ => this.copyAllOutput() })
        }
        .width(100.percent)
        .padding(left: 12, right: 12, top: 4)

        Scroll(this.outputScroller) {
            Column(space: 1) {
                ForEach(this.lines,
                    itemGenerator: { item: ConsoleLine, index: Int64 =>
                        Text(if (item.text.size == 0) { " " } else { item.text })
                            .fontSize(fsz(if (item.kind == "meta") { 11 } else { 12 }))
                            .fontFamily("HarmonyOS Sans Mono")
                            .fontColor(consoleLineColor(item.kind))
                            .width(100.percent)
                            .textAlign(TextAlign.Start)
                            .padding(left: Float64(item.indent) * 12.0, right: 0)
                    },
                    keyGenerator: { item: ConsoleLine, index: Int64 => "${index}-${item.kind}-${item.text}" })
                if (this.lines.size == 0) {
                    Text("输入任意命令开始，比如 PING / INFO / SCAN 0 COUNT 20")
                        .fontSize(fsz(11))
                        .fontColor(UI_TOKENS.textTertiary)
                        .textAlign(TextAlign.Center)
                        .width(100.percent)
                        .padding(top: 24, bottom: 24)
                }
            }
            .width(100.percent)
            .padding(left: 12, right: 12, top: 8, bottom: 12 + this.bottomInset + 64)
            .alignItems(HorizontalAlign.Start)
            // 新行进入布局后内容高度变化，此时贴底才落到真正的最后一行。
            .onAreaChange({ oldArea, area =>
                let nextHeight = area.height.value
                if (nextHeight != this.contentHeight) {
                    this.contentHeight = nextHeight
                    if (this.followTail) {
                        this.outputScroller.scrollEdge(Edge.Bottom)
                    }
                }
            })
        }
        .width(100.percent)
        .layoutWeight(1)
        .align(Alignment.Top)
        .onAreaChange({ oldArea, area => this.viewportHeight = area.height.value })
    }

    @Builder
    func suggestionRow() {
        if (this.suggestionItems().size > 0) {
            Scroll() {
                Row() {
                    ForEach(this.suggestionItems(),
                        itemGenerator: { item: String, index: Int64 =>
                            Text(item)
                                .fontSize(fsz(11))
                                .fontFamily("HarmonyOS Sans Mono")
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
    func inputBar() {
        Row() {
            Text("db${this.dbText.trimAscii()}>")
                .fontSize(fsz(12))
                .fontFamily("HarmonyOS Sans Mono")
                .fontColor(UI_TOKENS.accent)
                .padding(left: 8, right: 8, top: 4, bottom: 4)
                .borderRadius(4)
                .backgroundColor(UI_TOKENS.accentWash)
                .margin(right: 8)
                .onClick({ _ => this.onToggleDbPicker() })
            TextInput(placeholder: "输入命令，↑↓ 历史，Tab 补全", text: this.cmdText)
                .fontSize(fsz(12))
                .fontFamily("HarmonyOS Sans Mono")
                .height(36)
                .layoutWeight(1)
                .backgroundColor(UI_TOKENS.bgSurfaceTertiary)
                .borderRadius(8)
                // 在触摸按下时就先抬起输入条（早于输入框聚焦/系统计算键盘避让），
                // 让系统看到输入框已经在键盘上方，不会再把整页上抬。
                .onTouch({ event =>
                    if (event.eventType == TouchType.Down) {
                        this.onKeyboardActive(true)
                    }
                })
                .onFocus({ => this.onKeyboardActive(true) })
                .onBlur({ => this.onKeyboardActive(false) })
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
        // 输入条是整页最后一行：底部补上外壳算好的让位高度，才停在悬浮 dock 之上；
        // 键盘弹起时让位为 0，正好贴住键盘上沿。
        .padding(left: 12, right: 12, top: 8, bottom: 8)
        .backgroundColor(UI_TOKENS.bgSurface)
        .borderWidth(EdgeWidths(top: 1))
        .borderColor(UI_TOKENS.border)
    }

    func build() {
        Column() {
            if (!this.connected) {
                this.emptyState()
            } else {
                // 输入条做成悬浮层：主输出区始终保持满高，只有输入条按 bottomInset 上浮，
                // 键盘弹起时不再带动整页重排（避免顶部被推出视口）。
                Stack(alignContent: Alignment.Bottom) {
                    Column() {
                        this.outputArea()
                    }
                    .width(100.percent)
                    .height(100.percent)

                    // 输入条下方到下沿的空置区铺成输入条同色：
                    // 键盘上浮后这段就是键盘上沿，和输入条连成一片，不会出现灰色隔离带。
                    Row()
                        .width(100.percent)
                        .height(this.bottomInset)
                        .backgroundColor(UI_TOKENS.bgSurface)

                    Column() {
                        this.suggestionRow()
                        this.inputBar()
                    }
                    .width(100.percent)
                    .margin(bottom: this.bottomInset)
                }
                .width(100.percent)
                .layoutWeight(1)
            }
        }
        .width(100.percent)
        .layoutWeight(1)
        .alignItems(HorizontalAlign.Start)
        // 输出区用代码底色，输入条再用 surface 压一层并加顶边，与参考版一致。
        .backgroundColor(UI_TOKENS.bgSurfaceTertiary)
    }
}
