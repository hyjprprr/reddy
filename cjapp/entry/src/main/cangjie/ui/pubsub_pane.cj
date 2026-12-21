package ohos_app_cangjie_entry.ui

import kit.ArkUI.*
import ohos.arkui.state_macro_manage.*
import std.collection.ArrayList

/**
 * 璁㈤槄 / Stream 宸ヤ綔鍙帮細
 * - 璁㈤槄锛氶閬?妯″紡璁㈤槄銆佽繃婊ゃ€佹殏鍋溿€佹秷鎭祦锛? * - Stream锛歬ey 鍒楄〃銆佹潯鐩椂闂寸嚎銆佸姞杞芥洿澶氫笌 XADD 杩藉姞銆? */
@Component
public class PubSubPane {
    @Prop
    var themeVersion: Int64
    @Prop
    var tab: String
    @Prop
    var labels: ArrayList<String>
    @Prop
    var messages: ArrayList<String>
    @Prop
    var channelInput: String
    @Prop
    var filterInput: String
    @Prop
    var patternMode: Bool
    @Prop
    var paused: Bool
    @Prop
    var pausedCount: Int64
    @Prop
    var status: String
    @Prop
    var streamKeyLabels: ArrayList<String>
    @Prop
    var streamKeyInput: String
    @Prop
    var streamSelected: String
    @Prop
    var streamEntries: ArrayList<String>
    @Prop
    var streamFields: String
    @Prop
    var streamStatus: String
    @Prop
    var streamCanMore: Bool
    @Prop
    var pubChannel: String
    @Prop
    var pubPayload: String
    @Prop
    var pubReceipts: ArrayList<String>
    @Prop
    var onTab: (String) -> Unit
    @Prop
    var onInput: (String) -> Unit
    @Prop
    var onToggleMode: () -> Unit
    @Prop
    var onSubscribe: () -> Unit
    @Prop
    var onUnsubscribe: (Int64) -> Unit
    @Prop
    var onFilter: (String) -> Unit
    @Prop
    var onTogglePause: () -> Unit
    @Prop
    var onStreamKeyInput: (String) -> Unit
    @Prop
    var onLoadStreamKeys: () -> Unit
    @Prop
    var onSelectStream: (Int64) -> Unit
    @Prop
    var onStreamFields: (String) -> Unit
    @Prop
    var onXadd: () -> Unit
    @Prop
    var onLoadMoreStream: () -> Unit
    @Prop
    var onPubChannel: (String) -> Unit
    @Prop
    var onPubPayload: (String) -> Unit
    @Prop
    var onPublish: () -> Unit

    @Builder
    func tabBar() {
        Row() {
            Button("璁㈤槄")
                .fontSize(12)
                .height(32)
                .width(88)
                .backgroundColor(if (this.tab == "sub") { UI_TOKENS.accentWash } else { UI_TOKENS.bgSurface })
                .fontColor(if (this.tab == "sub") { UI_TOKENS.accent } else { UI_TOKENS.textSecondary })
                .borderRadius(8)
                .onClick({ _ => this.onTab("sub") })
            Button("Stream")
                .fontSize(12)
                .height(32)
                .width(88)
                .margin(left: 8)
                .backgroundColor(if (this.tab == "stream") { UI_TOKENS.accentWash } else { UI_TOKENS.bgSurface })
                .fontColor(if (this.tab == "stream") { UI_TOKENS.accent } else { UI_TOKENS.textSecondary })
                .borderRadius(8)
                .onClick({ _ => this.onTab("stream") })
        }
        .width(100.percent)
        .margin(bottom: 10)
    }

    @Builder
    func subBody() {
        Row() {
            TextInput(placeholder: "棰戦亾鎴栨ā寮忥紝渚嬪 news.*", text: this.channelInput)
                .fontSize(12)
                .height(36)
                .layoutWeight(1)
                .backgroundColor(UI_TOKENS.bgSurface)
                .borderRadius(10)
                .onChange({ value => this.onInput(value) })
                .onSubmit({ _ => this.onSubscribe() })
            Button(if (this.patternMode) { "妯″紡" } else { "绮剧‘" })
                .fontSize(12)
                .height(36)
                .width(56)
                .margin(left: 8)
                .backgroundColor(UI_TOKENS.bgSurface)
                .fontColor(UI_TOKENS.textSecondary)
                .borderRadius(10)
                .onClick({ _ => this.onToggleMode() })
            Button("璁㈤槄")
                .fontSize(12)
                .height(36)
                .width(64)
                .margin(left: 8)
                .backgroundColor(UI_TOKENS.accent)
                .fontColor(0xFFFFFFFF)
                .borderRadius(10)
                .onClick({ _ => this.onSubscribe() })
        }
        .width(100.percent)
        .alignItems(VerticalAlign.Center)

        if (this.labels.size > 0) {
            Scroll() {
                Row() {
                    ForEach(this.labels,
                        itemGenerator: { item: String, index: Int64 =>
                            Button(item + "  脳")
                                .fontSize(11)
                                .height(28)
                                .margin(right: 6)
                                .backgroundColor(UI_TOKENS.accentWash)
                                .fontColor(UI_TOKENS.accent)
                                .borderRadius(8)
                                .onClick({ _ => this.onUnsubscribe(index) })
                        },
                        keyGenerator: { item: String, index: Int64 => "sub-${index}-${item}" })
                }
            }
            .width(100.percent)
            .scrollable(ScrollDirection.Horizontal)
            .scrollBar(BarState.Off)
            .margin(top: 8)
        }

        Row() {
            TextInput(placeholder: "鍙戝竷棰戦亾", text: this.pubChannel)
                .fontSize(12)
                .height(32)
                .layoutWeight(1)
                .backgroundColor(UI_TOKENS.bgSurface)
                .borderRadius(8)
                .onChange({ value => this.onPubChannel(value) })
            TextInput(placeholder: "娑堟伅鍐呭", text: this.pubPayload)
                .fontSize(12)
                .height(32)
                .layoutWeight(1)
                .margin(left: 8)
                .backgroundColor(UI_TOKENS.bgSurface)
                .borderRadius(8)
                .onChange({ value => this.onPubPayload(value) })
            Button("鍙戝竷")
                .fontSize(11)
                .height(32)
                .width(64)
                .margin(left: 8)
                .backgroundColor(UI_TOKENS.bgSurface)
                .fontColor(UI_TOKENS.textSecondary)
                .borderRadius(8)
                .onClick({ _ => this.onPublish() })
        }
        .width(100.percent)
        .margin(top: 10)
        .alignItems(VerticalAlign.Center)

        if (this.pubReceipts.size > 0) {
            Text(this.pubReceipts[0])
                .fontSize(10)
                .fontColor(UI_TOKENS.textTertiary)
                .maxLines(1)
                .textOverflow(TextOverflow.Ellipsis)
                .margin(top: 6)
        }

        Row() {
            TextInput(placeholder: "鎸夐閬撴垨鍐呭杩囨护", text: this.filterInput)
                .fontSize(12)
                .height(32)
                .layoutWeight(1)
                .backgroundColor(UI_TOKENS.bgSurface)
                .borderRadius(8)
                .onChange({ value => this.onFilter(value) })
            Button(if (this.paused) { "缁х画" } else { "鏆傚仠" })
                .fontSize(11)
                .height(32)
                .width(64)
                .margin(left: 8)
                .backgroundColor(UI_TOKENS.bgSurface)
                .fontColor(UI_TOKENS.textSecondary)
                .borderRadius(8)
                .onClick({ _ => this.onTogglePause() })
        }
        .width(100.percent)
        .margin(top: 10)
        .alignItems(VerticalAlign.Center)

        Text(if (this.paused) {
            "宸叉殏鍋滃睍绀?路 鏂板 ${this.pausedCount} 鏉?
        } else if (this.status.size > 0) {
            this.status
        } else {
            "鍏?${this.messages.size} 鏉℃秷鎭?
        })
            .fontSize(11)
            .fontColor(UI_TOKENS.textTertiary)
            .margin(top: 8)

        List() {
            ForEach(this.messages,
                itemGenerator: { item: String, index: Int64 =>
                    ListItem() {
                        Text(item)
                            .fontSize(12)
                            .fontColor(UI_TOKENS.textPrimary)
                            .width(100.percent)
                            .textAlign(TextAlign.Start)
                    }
                    .margin(bottom: 4)
                },
                keyGenerator: { item: String, index: Int64 => "msg-${index}-${item}" })
        }
        .width(100.percent)
        .layoutWeight(1)
        .alignListItem(ListItemAlign.Start)
        .margin(top: 8)
    }

    @Builder
    func streamBody() {
        Row() {
            TextInput(placeholder: "stream key", text: this.streamKeyInput)
                .fontSize(12)
                .height(36)
                .layoutWeight(1)
                .backgroundColor(UI_TOKENS.bgSurface)
                .borderRadius(10)
                .onChange({ value => this.onStreamKeyInput(value) })
            Button("鍔犺浇 keys")
                .fontSize(12)
                .height(36)
                .width(88)
                .margin(left: 8)
                .backgroundColor(UI_TOKENS.bgSurface)
                .fontColor(UI_TOKENS.textSecondary)
                .borderRadius(10)
                .onClick({ _ => this.onLoadStreamKeys() })
        }
        .width(100.percent)
        .alignItems(VerticalAlign.Center)

        if (this.streamKeyLabels.size > 0) {
            Scroll() {
                Row() {
                    ForEach(this.streamKeyLabels,
                        itemGenerator: { item: String, index: Int64 =>
                            Button(item)
                                .fontSize(11)
                                .height(28)
                                .margin(right: 6)
                                .backgroundColor(if (this.streamSelected.size > 0 && item.startsWith(this.streamSelected + "  ")) { UI_TOKENS.accentWash } else { UI_TOKENS.bgSurface })
                                .fontColor(UI_TOKENS.textSecondary)
                                .borderRadius(8)
                                .onClick({ _ => this.onSelectStream(index) })
                        },
                        keyGenerator: { item: String, index: Int64 => "sk-${index}-${item}" })
                }
            }
            .width(100.percent)
            .scrollable(ScrollDirection.Horizontal)
            .scrollBar(BarState.Off)
            .margin(top: 8)
        }

        Row() {
            TextInput(placeholder: "瀛楁锛屼緥濡?f1=v1 f2=v2", text: this.streamFields)
                .fontSize(12)
                .height(32)
                .layoutWeight(1)
                .backgroundColor(UI_TOKENS.bgSurface)
                .borderRadius(8)
                .onChange({ value => this.onStreamFields(value) })
            Button("XADD")
                .fontSize(11)
                .height(32)
                .width(64)
                .margin(left: 8)
                .backgroundColor(UI_TOKENS.accent)
                .fontColor(0xFFFFFFFF)
                .borderRadius(8)
                .onClick({ _ => this.onXadd() })
        }
        .width(100.percent)
        .margin(top: 10)
        .alignItems(VerticalAlign.Center)

        Text(if (this.streamStatus.size > 0) {
            this.streamStatus
        } else if (this.streamSelected.size > 0) {
            this.streamSelected + " 路 ${this.streamEntries.size} 鏉?
        } else {
            "鍏堥€夋嫨鎴栬緭鍏ヤ竴涓?stream key"
        })
            .fontSize(11)
            .fontColor(UI_TOKENS.textTertiary)
            .margin(top: 8)

        List() {
            ForEach(this.streamEntries,
                itemGenerator: { item: String, index: Int64 =>
                    ListItem() {
                        Text(item)
                            .fontSize(12)
                            .fontColor(UI_TOKENS.textPrimary)
                            .width(100.percent)
                            .textAlign(TextAlign.Start)
                    }
                    .margin(bottom: 4)
                },
                keyGenerator: { item: String, index: Int64 => "se-${index}-${item}" })
            if (this.streamCanMore) {
                ListItem() {
                    Button("鍔犺浇鏇村")
                        .fontSize(11)
                        .height(32)
                        .width(100.percent)
                        .backgroundColor(UI_TOKENS.bgSurface)
                        .fontColor(UI_TOKENS.textSecondary)
                        .borderRadius(8)
                        .onClick({ _ => this.onLoadMoreStream() })
                }
                .margin(bottom: 4)
            }
        }
        .width(100.percent)
        .layoutWeight(1)
        .alignListItem(ListItemAlign.Start)
        .margin(top: 8)
    }

    func build() {
        Column() {
            this.tabBar()
            if (this.tab == "sub") {
                this.subBody()
            } else {
                this.streamBody()
            }
        }
        .width(100.percent)
        .layoutWeight(1)
        .padding(top: 14, right: 20, bottom: 14, left: 20)
        .alignItems(HorizontalAlign.Start)
    }
}

