package ohos_app_cangjie_entry.ui

import kit.ArkUI.*
import ohos.arkui.state_macro_manage.*

/**
 * 左侧导航轨：Logo + 五入口（连接/键/终端/订阅/设置）。
 * 只持有「当前选中 + 选中回调」，不碰业务状态；屏幕标识与父组件保持同一套字符串。
 */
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
                .fontSize(fsz(20))
                .fontColor(UI_TOKENS.accent)
                .width(52)
                .height(52)
                .backgroundColor(UI_TOKENS.accentWash)
                .borderRadius(14)
                .textAlign(TextAlign.Center)
                .margin(bottom: 18)

            Column() {
                NavItem(themeVersion: this.themeVersion, label: "连接", active: this.nav == "conn", onSelect: { => this.onSelect("conn") })
            }
            .width(64)
            Column() {
                NavItem(themeVersion: this.themeVersion, label: "键", active: this.nav == "keys", onSelect: { => this.onSelect("keys") })
            }
            .width(64)
            .margin(top: 6)
            Column() {
                NavItem(themeVersion: this.themeVersion, label: "终端", active: this.nav == "console", onSelect: { => this.onSelect("console") })
            }
            .width(64)
            .margin(top: 6)
            Column() {
                NavItem(themeVersion: this.themeVersion, label: "订阅", active: this.nav == "pubsub", onSelect: { => this.onSelect("pubsub") })
            }
            .width(64)
            .margin(top: 6)
            Column() {
                NavItem(themeVersion: this.themeVersion, label: "设置", active: this.nav == "settings", onSelect: { => this.onSelect("settings") })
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


