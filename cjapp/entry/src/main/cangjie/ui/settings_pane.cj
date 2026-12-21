package ohos_app_cangjie_entry.ui

import kit.ArkUI.*
import ohos.arkui.state_macro_manage.*
import std.collection.ArrayList

/**
 * 璁剧疆闈㈡澘锛氫富棰?瀛椾綋缂╂斁/鏃堕棿涓庝簩杩涘埗鏄剧ず/鍗遍櫓纭/鍒锋柊闂撮殧/鍙銆? * 閫夐」涓庢牎楠岀敱 `engine/settings_model` 鍐冲畾锛岄潰鏉垮彧璐熻矗灞曠ず涓庡洖璋冦€? */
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
    var onSet: (String, String) -> Unit
    @Prop
    var onRefreshInterval: (String) -> Unit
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

    @Builder
    func optionRow(title: String, key: String, current: String, options: ArrayList<String>, labels: ArrayList<String>) {
        Text(title)
            .fontSize(12)
            .fontColor(UI_TOKENS.textSecondary)
            .margin(top: 12)
        Row() {
            ForEach(labels,
                itemGenerator: { label: String, index: Int64 =>
                    Button(label)
                        .fontSize(11)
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

    func build() {
        Scroll() {
            Column() {
                Text("澶栬")
                    .fontSize(13)
                    .fontColor(UI_TOKENS.textPrimary)
                this.optionRow("涓婚", "theme.mode", this.themeMode,
                    arrayToList(["system", "light", "dark"]),
                    arrayToList(["璺熼殢绯荤粺", "娴呰壊", "娣辫壊"]))
                this.optionRow("瀛椾綋缂╂斁", "display.monoFont", this.monoFont,
                    arrayToList(["small", "medium", "large"]),
                    arrayToList(["灏?, "涓?, "澶?]))

                Text("鏄剧ず鍋忓ソ")
                    .fontSize(13)
                    .fontColor(UI_TOKENS.textPrimary)
                    .margin(top: 18)
                this.optionRow("鏃堕棿鏄剧ず", "display.time", this.timeDisplay,
                    arrayToList(["relative", "local", "utc"]),
                    arrayToList(["鐩稿", "鏈湴", "UTC"]))
                this.optionRow("浜岃繘鍒舵樉绀?, "display.binary", this.binaryDisplay,
                    arrayToList(["hex", "printable"]),
                    arrayToList(["鍗佸叚杩涘埗", "鍙墦鍗?]))

                Text("瀹夊叏")
                    .fontSize(13)
                    .fontColor(UI_TOKENS.textPrimary)
                    .margin(top: 18)
                this.optionRow("鍗遍櫓鎿嶄綔纭", "danger.confirm", this.dangerConfirm,
                    arrayToList(["always", "high", "off"]),
                    arrayToList(["鎬绘槸", "楂樺嵄", "鍏抽棴"]))
                Row() {
                    Text("杩炴帴鍙")
                        .fontSize(12)
                        .fontColor(UI_TOKENS.textSecondary)
                        .layoutWeight(1)
                    Button(if (this.readOnly) { "鍙" } else { "鍙啓" })
                        .fontSize(11)
                        .height(30)
                        .backgroundColor(if (this.readOnly) { UI_TOKENS.accentWash } else { UI_TOKENS.bgSurface })
                        .fontColor(if (this.readOnly) { UI_TOKENS.accent } else { UI_TOKENS.textSecondary })
                        .borderRadius(8)
                        .onClick({ _ => this.onToggleReadOnly() })
                }
                .width(100.percent)
                .margin(top: 12)
                .alignItems(VerticalAlign.Center)

                Text("鍒锋柊闂撮殧锛堢锛? 琛ㄧず鍏抽棴锛?)
                    .fontSize(12)
                    .fontColor(UI_TOKENS.textSecondary)
                    .margin(top: 18)
                Row() {
                    TextInput(placeholder: "0", text: this.refreshInterval)
                        .fontSize(12)
                        .height(34)
                        .layoutWeight(1)
                        .backgroundColor(UI_TOKENS.bgSurface)
                        .borderRadius(8)
                        .onChange({ value => this.onRefreshInterval(value) })
                    Button("搴旂敤")
                        .fontSize(11)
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

                Button("閲嶇疆澶栬璁剧疆")
                    .fontSize(11)
                    .height(32)
                    .margin(top: 18)
                    .backgroundColor(UI_TOKENS.bgSurface)
                    .fontColor(UI_TOKENS.textSecondary)
                    .borderRadius(8)
                    .onClick({ _ => this.onResetAppearance() })

                Text("璇婃柇")
                    .fontSize(13)
                    .fontColor(UI_TOKENS.textPrimary)
                    .margin(top: 18)
                Row() {
                    Text(this.diagStatus)
                        .fontSize(11)
                        .fontColor(UI_TOKENS.textTertiary)
                        .layoutWeight(1)
                    Button("杩愯鑷")
                        .fontSize(11)
                        .height(30)
                        .backgroundColor(UI_TOKENS.accent)
                        .fontColor(0xFFFFFFFF)
                        .borderRadius(8)
                        .onClick({ _ => this.onRunDiag() })
                }
                .width(100.percent)
                .margin(top: 6)
                .alignItems(VerticalAlign.Center)

                ForEach(this.diagLines,
                    itemGenerator: { item: String, index: Int64 =>
                        Text(item)
                            .fontSize(10)
                            .fontColor(if (item.startsWith("鉁?)) { UI_TOKENS.success } else { UI_TOKENS.danger })
                            .width(100.percent)
                            .margin(top: 4)
                    },
                    keyGenerator: { item: String, index: Int64 => "diag-${index}-${item}" })

                Row() {
                    Text("鏃ュ織 路 ${this.logCount} 鏉★紙涓婇檺 400锛?)
                        .fontSize(12)
                        .fontColor(UI_TOKENS.textSecondary)
                        .layoutWeight(1)
                    Button("娓呯┖")
                        .fontSize(11)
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
                            .fontSize(10)
                            .fontColor(if (item.contains(" E ")) { UI_TOKENS.danger } else { UI_TOKENS.textTertiary })
                            .width(100.percent)
                            .margin(top: 3)
                    },
                    keyGenerator: { item: String, index: Int64 => "log-${index}-${item}" })

                Text("鍙嶉涓庡叧浜?)
                    .fontSize(13)
                    .fontColor(UI_TOKENS.textPrimary)
                    .margin(top: 18)
                Text("Reddy 2.0.0-m0 路 鍘熺敓浠撻 UI 路 MIT License")
                    .fontSize(11)
                    .fontColor(UI_TOKENS.textTertiary)
                    .margin(top: 4)
                Text("杩炴帴銆侀敭鍊笺€佺粓绔€佽闃呬笌鏈嶅姟鍣ㄨ兘鍔涚敱浠撻寮曟搸涓庡涓诲眰鎻愪緵锛孉rkTS 浠呬繚鐣?UI 瀹夸富銆?)
                    .fontSize(10)
                    .fontColor(UI_TOKENS.textTertiary)
                    .margin(top: 4)

                Row() {
                    TextInput(placeholder: "鎸夋爣棰樿繃婊?issue", text: this.feedbackInput)
                        .fontSize(11)
                        .height(32)
                        .layoutWeight(1)
                        .backgroundColor(UI_TOKENS.bgSurface)
                        .borderRadius(8)
                        .onChange({ value => this.onFeedbackInput(value) })
                    Button("鍔犺浇 issues")
                        .fontSize(11)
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
                        .fontSize(10)
                        .fontColor(UI_TOKENS.textTertiary)
                        .margin(top: 6)
                }

                ForEach(this.feedbackLines,
                    itemGenerator: { item: String, index: Int64 =>
                        Text(item)
                            .fontSize(10)
                            .fontColor(UI_TOKENS.textSecondary)
                            .width(100.percent)
                            .margin(top: 3)
                    },
                    keyGenerator: { item: String, index: Int64 => "fb-${index}-${item}" })

                if (this.status.size > 0) {
                    Text(this.status)
                        .fontSize(11)
                        .fontColor(UI_TOKENS.textTertiary)
                        .margin(top: 12)
                }
            }
            .width(320)
            .padding(top: 24, right: 20, bottom: 24, left: 20)
            .alignItems(HorizontalAlign.Start)
        }
        .width(100.percent)
        .layoutWeight(1)
    }
}

func arrayToList(items: Array<String>): ArrayList<String> {
    let out = ArrayList<String>()
    for (item in items) {
        out.add(item)
    }
    return out
}

