package ohos_app_cangjie_entry.ui

import kit.ArkUI.*
import ohos.arkui.state_macro_manage.*
import std.collection.ArrayList
import reddy_engine.{KEY_TREE_ROW_GROUP, KeyTreeRow, isExpanded}

/**
 * 閿潰鏉匡細SCAN 杈撳叆銆佸垪琛?/ 鏍戜袱绉嶆ā寮忋€佽繃婊ゃ€侀敭鍒楄〃銆佸€奸瑙堛€? * 瀹藉睆锛堝弻/涓夋爮锛夛細鍒楄〃 320vp + 鍙充晶棰勮骞舵帓銆? * 绐勫睆锛堝崟鏍忥級锛氬垪琛ㄥ崰婊★紝閫変腑閿悗鍦ㄤ笅鏂瑰彔鍑洪瑙堝尯銆? */

func keyTreeArrow(expanded: ArrayList<String>, item: KeyTreeRow): String {
    if (item.kind != KEY_TREE_ROW_GROUP) {
        return ""
    }
    return if (isExpanded(expanded.toArray(), item.path)) { "鈻? } else { "鈻? }
}

func keyTreeLabel(item: KeyTreeRow): String {
    if (item.kind == KEY_TREE_ROW_GROUP) {
        return item.label + "  (" + item.count.toString() + ")"
    }
    return item.label
}

@Component
public class KeyPane {
    @Prop
    var themeVersion: Int64
    @Prop
    var keys: ArrayList<String>
    @Prop
    var treeItems: ArrayList<KeyTreeRow>
    @Prop
    var expanded: ArrayList<String>
    @Prop
    var keyMode: String
    @Prop
    var scanPattern: String
    @Prop
    var selectedKey: String
    @Prop
    var previewType: String
    @Prop
    var previewSize: String
    @Prop
    var previewBody: String
    @Prop
    var previewNote: String
    @Prop
    var previewFormat: String
    @Prop
    var formatIds: ArrayList<String>
    @Prop
    var formatLabels: ArrayList<String>
    @Prop
    var previewCanLoadAll: Bool
    @Prop
    var previewEditable: Bool
    @Prop
    var editText: String
    @Prop
    var readOnly: Bool
    @Prop
    var hasMore: Bool
    @Prop
    var wide: Bool
    @Prop
    var onPatternChange: (String) -> Unit
    @Prop
    var onScan: () -> Unit
    @Prop
    var onLoadMore: () -> Unit
    @Prop
    var onSelect: (String) -> Unit
    @Prop
    var onToggleMode: () -> Unit
    @Prop
    var onTogglePath: (String) -> Unit
    @Prop
    var onSwitchFormat: (String) -> Unit
    @Prop
    var onLoadAll: () -> Unit
    @Prop
    var onEditChange: (String) -> Unit
    @Prop
    var onSaveEdit: () -> Unit
    @Prop
    var onToggleReadOnly: () -> Unit

    @Builder
    func keyToolbar() {
        Row() {
            TextInput(placeholder: "杩囨护鎴?SCAN 妯″紡锛堝惈 * ?锛?, text: this.scanPattern)
                .fontSize(12)
                .height(36)
                .layoutWeight(1)
                .backgroundColor(UI_TOKENS.bgSurface)
                .borderRadius(10)
                .onChange({ value => this.onPatternChange(value) })
            Button(if (this.keyMode == "tree") { "鏍? } else { "鍒楄〃" })
                .fontSize(12)
                .height(36)
                .width(56)
                .margin(left: 8)
                .backgroundColor(UI_TOKENS.bgSurface)
                .fontColor(UI_TOKENS.textSecondary)
                .borderRadius(10)
                .onClick({ _ => this.onToggleMode() })
            Button("鎵弿")
                .fontSize(12)
                .height(36)
                .width(64)
                .margin(left: 8)
                .backgroundColor(UI_TOKENS.accent)
                .fontColor(0xFFFFFFFF)
                .borderRadius(10)
                .onClick({ _ => this.onScan() })
        }
        .width(100.percent)
        .alignItems(VerticalAlign.Center)
    }

    @Builder
    func flatKeyList() {
        List() {
            ForEach(this.keys,
                itemGenerator: { item: String, index: Int64 =>
                    ListItem() {
                        Text(item)
                            .fontSize(12)
                            .fontColor(UI_TOKENS.textPrimary)
                            .width(100.percent)
                            .height(40)
                            .textAlign(TextAlign.Start)
                            .padding(top: 0, right: 10, bottom: 0, left: 10)
                            .borderRadius(8)
                            .backgroundColor(if (item == this.selectedKey) { UI_TOKENS.accentWash } else { UI_TOKENS.bgSurface })
                            .onClick({ _ => this.onSelect(item) })
                    }
                    .margin(bottom: 6)
                },
                keyGenerator: { item: String, index: Int64 => item })
            if (this.hasMore) {
                ListItem() {
                    Button("鍔犺浇鏇村")
                        .fontSize(12)
                        .height(36)
                        .width(100.percent)
                        .backgroundColor(UI_TOKENS.bgSurface)
                        .fontColor(UI_TOKENS.textSecondary)
                        .borderRadius(10)
                        .onClick({ _ => this.onLoadMore() })
                }
                .margin(bottom: 6)
            }
        }
        .width(100.percent)
        .layoutWeight(1)
        .margin(top: 10)
    }

    @Builder
    func treeKeyList() {
        List() {
            ForEach(this.treeItems,
                itemGenerator: { item: KeyTreeRow, index: Int64 =>
                    ListItem() {
                        Row() {
                            Text(keyTreeArrow(this.expanded, item))
                                .fontSize(11)
                                .fontColor(UI_TOKENS.textTertiary)
                                .width(14)
                            Text(keyTreeLabel(item))
                                .fontSize(12)
                                .fontColor(if (item.kind == KEY_TREE_ROW_GROUP) { UI_TOKENS.textSecondary } else { UI_TOKENS.textPrimary })
                                .layoutWeight(1)
                                .maxLines(1)
                                .textOverflow(TextOverflow.Ellipsis)
                        }
                        .width(100.percent)
                        .height(36)
                        .padding(left: 4.0 + Float64(item.depth) * 14.0, right: 10)
                        .borderRadius(8)
                        .backgroundColor(if (item.kind != KEY_TREE_ROW_GROUP && item.fullKey == this.selectedKey) { UI_TOKENS.accentWash } else { UI_TOKENS.bgSurface })
                        .onClick({ _ =>
                            if (item.kind == KEY_TREE_ROW_GROUP) {
                                this.onTogglePath(item.path)
                            } else {
                                this.onSelect(item.fullKey)
                            }
                        })
                    }
                    .margin(bottom: 4)
                },
                keyGenerator: { item: KeyTreeRow, index: Int64 => item.kind + item.path + item.fullKey })
            if (this.hasMore) {
                ListItem() {
                    Button("鍔犺浇鏇村")
                        .fontSize(12)
                        .height(36)
                        .width(100.percent)
                        .backgroundColor(UI_TOKENS.bgSurface)
                        .fontColor(UI_TOKENS.textSecondary)
                        .borderRadius(10)
                        .onClick({ _ => this.onLoadMore() })
                }
                .margin(bottom: 6)
            }
        }
        .width(100.percent)
        .layoutWeight(1)
        .margin(top: 10)
    }

    @Builder
    func keyListBody() {
        this.keyToolbar()

        Text(if (this.keyMode == "tree") {
            "鐩綍鏍?路 ${this.treeItems.size} 琛?
        } else {
            "鍏?${this.keys.size} 涓敭"
        })
            .fontSize(11)
            .fontColor(UI_TOKENS.textTertiary)
            .margin(top: 8)

        if (this.keyMode == "tree") {
            this.treeKeyList()
        } else {
            this.flatKeyList()
        }
    }

    @Builder
    func keyPreviewBody() {
        Text(this.selectedKey)
            .fontSize(14)
            .fontColor(UI_TOKENS.textPrimary)
            .maxLines(2)
        Row() {
            Text(this.previewType)
                .fontSize(11)
                .fontColor(UI_TOKENS.textTertiary)
                .layoutWeight(1)
            Button(if (this.readOnly) { "鍙" } else { "鍙啓" })
                .fontSize(11)
                .height(26)
                .backgroundColor(if (this.readOnly) { UI_TOKENS.bgSurface } else { UI_TOKENS.accentWash })
                .fontColor(if (this.readOnly) { UI_TOKENS.warn } else { UI_TOKENS.textSecondary })
                .borderRadius(8)
                .onClick({ _ => this.onToggleReadOnly() })
        }
        .width(100.percent)
        .margin(top: 6)
        .alignItems(VerticalAlign.Center)
        if (this.formatLabels.size > 0) {
            Scroll() {
                Row() {
                    ForEach(this.formatLabels,
                        itemGenerator: { label: String, index: Int64 =>
                            Button(label)
                                .fontSize(11)
                                .height(28)
                                .margin(right: 6)
                                .backgroundColor(if (this.formatIds[index] == this.previewFormat) { UI_TOKENS.accentWash } else { UI_TOKENS.bgSurface })
                                .fontColor(if (this.formatIds[index] == this.previewFormat) { UI_TOKENS.accent } else { UI_TOKENS.textSecondary })
                                .borderRadius(8)
                                .onClick({ _ => this.onSwitchFormat(this.formatIds[index]) })
                        },
                        keyGenerator: { label: String, index: Int64 => label + index.toString() })
                }
            }
            .width(100.percent)
            .scrollable(ScrollDirection.Horizontal)
            .scrollBar(BarState.Off)
            .margin(top: 8)
        }
        if (this.previewNote.size > 0) {
            Text(this.previewNote)
                .fontSize(11)
                .fontColor(UI_TOKENS.textTertiary)
                .margin(top: 6)
                .maxLines(4)
                .textOverflow(TextOverflow.Ellipsis)
        }
        if (this.previewCanLoadAll) {
            Button("鍔犺浇鍏ㄩ儴")
                .fontSize(11)
                .height(28)
                .margin(top: 6)
                .backgroundColor(UI_TOKENS.bgSurface)
                .fontColor(UI_TOKENS.textSecondary)
                .borderRadius(8)
                .onClick({ _ => this.onLoadAll() })
        }
        if (this.previewEditable) {
            Row() {
                TextInput(placeholder: "鍊煎唴瀹?, text: this.editText)
                    .fontSize(12)
                    .height(36)
                    .layoutWeight(1)
                    .backgroundColor(UI_TOKENS.bgSurface)
                    .borderRadius(8)
                    .onChange({ value => this.onEditChange(value) })
                Button("淇濆瓨")
                    .fontSize(11)
                    .height(32)
                    .width(64)
                    .margin(left: 8)
                    .backgroundColor(UI_TOKENS.accent)
                    .fontColor(0xFFFFFFFF)
                    .borderRadius(8)
                    .enabled(!this.readOnly)
                    .onClick({ _ => this.onSaveEdit() })
            }
            .width(100.percent)
            .margin(top: 8)
            .alignItems(VerticalAlign.Center)
        } else {
            Scroll() {
                Column() {
                    Text(this.previewBody)
                        .fontSize(12)
                        .fontColor(UI_TOKENS.textSecondary)
                        .width(100.percent)
                        .textAlign(TextAlign.Start)
                }
                .width(100.percent)
                .alignItems(HorizontalAlign.Start)
            }
            .width(100.percent)
            .layoutWeight(1)
            .align(Alignment.TopStart)
            .margin(top: 12)
        }
    }

    func build() {
        if (this.wide) {
            Row() {
                Column() {
                    this.keyListBody()
                }
                .width(320)
                .height(100.percent)
                .padding(top: 14, right: 12, bottom: 14, left: 12)
                .alignItems(HorizontalAlign.Start)

                Column() {
                    if (this.selectedKey.size == 0) {
                        Text("閫夋嫨宸︿晶鐨勯敭鏌ョ湅棰勮")
                            .fontSize(12)
                            .fontColor(UI_TOKENS.textTertiary)
                    } else {
                        this.keyPreviewBody()
                    }
                }
                .layoutWeight(1)
                .height(100.percent)
                .padding(top: 14, right: 16, bottom: 14, left: 8)
                .alignItems(HorizontalAlign.Start)
            }
            .width(100.percent)
            .layoutWeight(1)
        } else {
            Column() {
                this.keyListBody()
                if (this.selectedKey.size > 0) {
                    Column() {
                        this.keyPreviewBody()
                    }
                    .width(100.percent)
                    .height(180)
                    .padding(top: 10, right: 4, bottom: 0, left: 4)
                    .alignItems(HorizontalAlign.Start)
                }
            }
            .width(100.percent)
            .layoutWeight(1)
            .padding(top: 14, right: 12, bottom: 14, left: 12)
            .alignItems(HorizontalAlign.Start)
        }
    }
}

