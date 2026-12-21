package ohos_app_cangjie_entry.ui

import kit.ArkUI.*
import ohos.arkui.state_macro_manage.*
import std.collection.ArrayList

/**
 * 键面板：SCAN 输入、键列表、值预览。
 *
 * 宽屏（双/三栏）：列表 320vp + 右侧预览并排。
 * 窄屏（单栏）：列表占满，选中键后在下方叠出预览区。
 */
@Component
public class KeyPane {
    @Prop
    var keys: ArrayList<String>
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

    @Builder
    func keyListBody() {
        Row() {
            TextInput(placeholder: "*", text: this.scanPattern)
                .fontSize(12)
                .height(36)
                .layoutWeight(1)
                .backgroundColor(UI_TOKENS.bgSurface)
                .borderRadius(10)
                .onChange({ value => this.onPatternChange(value) })
            Button("扫描")
                .fontSize(12)
                .height(36)
                .width(72)
                .margin(left: 8)
                .backgroundColor(UI_TOKENS.accent)
                .fontColor(0xFFFFFFFF)
                .borderRadius(10)
                .onClick({ _ => this.onScan() })
        }
        .width(100.percent)
        .alignItems(VerticalAlign.Center)

        Text("共 ${this.keys.size} 个键")
            .fontSize(11)
            .fontColor(UI_TOKENS.textTertiary)
            .margin(top: 8)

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
                    Button("加载更多")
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
    func keyPreviewBody() {
        Text(this.selectedKey)
            .fontSize(14)
            .fontColor(UI_TOKENS.textPrimary)
            .maxLines(2)
        Text("${this.previewType} · ${this.previewSize}")
            .fontSize(11)
            .fontColor(UI_TOKENS.textTertiary)
            .margin(top: 6)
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
                        Text("选择左侧的键查看预览")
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
