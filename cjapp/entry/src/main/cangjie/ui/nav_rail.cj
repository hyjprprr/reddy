package ohos_app_cangjie_entry.ui

import kit.ArkUI.*
import ohos.arkui.state_macro_manage.*

/**
 * 宸︿晶瀵艰埅杞細Logo + 浜斿叆鍙ｏ紙杩炴帴/閿?缁堢/璁㈤槄/璁剧疆锛夈€? * 鍙寔鏈夈€屽綋鍓嶉€変腑 + 閫変腑鍥炶皟銆嶏紝涓嶇涓氬姟鐘舵€侊紱灞忓箷鏍囪瘑涓庣埗缁勪欢淇濇寔鍚屼竴濂楀瓧绗︿覆銆? */
@Component
public class NavRail {
    @Prop
    var themeVersion: Int64
    @Prop
    var nav: String
    @Prop
    var onSelect: (String) -> Unit
    @Prop
    var wide: Bool

    func build() {
        Column() {
            Text("R")
                .fontSize(20)
                .fontColor(UI_TOKENS.accent)
                .width(52)
                .height(52)
                .backgroundColor(UI_TOKENS.accentWash)
                .borderRadius(14)
                .textAlign(TextAlign.Center)
                .margin(bottom: 18)

            Column() {
                NavItem(themeVersion: this.themeVersion, label: "杩炴帴", active: this.nav == "conn", onSelect: { => this.onSelect("conn") })
            }
            .width(64)
            Column() {
                NavItem(themeVersion: this.themeVersion, label: "閿?, active: this.nav == "keys", onSelect: { => this.onSelect("keys") })
            }
            .width(64)
            .margin(top: 6)
            Column() {
                NavItem(themeVersion: this.themeVersion, label: "缁堢", active: this.nav == "console", onSelect: { => this.onSelect("console") })
            }
            .width(64)
            .margin(top: 6)
            Column() {
                NavItem(themeVersion: this.themeVersion, label: "璁㈤槄", active: this.nav == "pubsub", onSelect: { => this.onSelect("pubsub") })
            }
            .width(64)
            .margin(top: 6)
            Column() {
                NavItem(themeVersion: this.themeVersion, label: "璁剧疆", active: this.nav == "settings", onSelect: { => this.onSelect("settings") })
            }
            .width(64)
            .margin(top: 6)
        }
        .width(if (this.wide) { 140.0 } else { 88.0 })
        .height(100.percent)
        .padding(top: 18, right: 0, bottom: 18, left: 0)
        .backgroundColor(UI_TOKENS.bgRail)
        .alignItems(HorizontalAlign.Center)
    }
}


