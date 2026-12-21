package ohos_app_cangjie_entry.ui

import kit.ArkUI.*
import ohos.arkui.state_macro_manage.*
import std.collection.ArrayList

/**
 * 灞曞紑甯冨眬锛堜笁鏍忥級宸︿晶鐨勮繛鎺ヤ晶鏍忥細绱у噾鐨勮繛鎺ユ。妗堝垪琛紝鐐规寜鍗宠繛鎺ャ€? * 涓?ConnPane锛堝畬鏁磋〃鍗曪級涓嶅悓锛岃繖閲屽彧鍋氥€岄€夎繛鎺ャ€嶃€? */
@Component
public class ConnSidebar {
    @Prop
    var themeVersion: Int64
    @Prop
    var labels: ArrayList<String>
    @Prop
    var onConnect: (Int64) -> Unit

    func build() {
        Column() {
            Text("杩炴帴")
                .fontSize(13)
                .fontColor(UI_TOKENS.textSecondary)
                .margin(bottom: 8)

            List() {
                ForEach(this.labels,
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
                                .backgroundColor(UI_TOKENS.bgSurface)
                                .onClick({ _ => this.onConnect(index) })
                        }
                        .margin(bottom: 6)
                    },
                    keyGenerator: { item: String, index: Int64 => item })
            }
            .width(100.percent)
            .layoutWeight(1)
        }
        .width(100.percent)
        .height(100.percent)
        .padding(top: 14, right: 10, bottom: 14, left: 10)
        .backgroundColor(UI_TOKENS.bgRail)
        .alignItems(HorizontalAlign.Start)
    }
}

