package ohos_app_cangjie_entry.ui

import kit.ArkUI.*
import ohos.arkui.state_macro_manage.*
import reddy_engine.i18n.tr

/**
 * 左侧导航轨：Logo + 四入口（连接/终端/订阅/设置）。
 * 键与服务器是「连接」工作区子页，不再占一级入口。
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

    /** 当前选中入口：由 AppStorage 驱动，规避主题缓存子树里 @Prop 快照不更新。 */
    @StorageProp["navKey"]
    let navKey: String = "conn"

    private func connActive(): Bool {
        return this.navKey == "conn" || this.navKey == "keys"
    }

    func build() {
        Column() {
            Image(BRAND_MARK_URI)
                .width(22)
                .height(22)
                .fillColor(UI_TOKENS.accent)
                .margin(bottom: 20)

            Column() {
                NavItem(themeVersion: this.themeVersion, label: tr("nav.conn"), active: this.connActive(), onSelect: { => this.onSelect("conn") })
            }
            .width(64)
            Column() {
                NavItem(themeVersion: this.themeVersion, label: tr("nav.console"), active: this.navKey == "console", onSelect: { => this.onSelect("console") })
            }
            .width(64)
            .margin(top: 6)
            Column() {
                NavItem(themeVersion: this.themeVersion, label: tr("nav.pubsub"), active: this.navKey == "pubsub", onSelect: { => this.onSelect("pubsub") })
            }
            .width(64)
            .margin(top: 6)
            Column() {
                NavItem(themeVersion: this.themeVersion, label: tr("nav.settings"), active: this.navKey == "settings", onSelect: { => this.onSelect("settings") })
            }
            .width(64)
            .margin(top: 6)
        }
        .width(if (this.wide) { 96.0 } else { 88.0 })
        .height(100.percent)
        .padding(top: 18, right: 0, bottom: 18, left: 0)
        .backgroundColor(UI_TOKENS.bgRail)
        .alignItems(HorizontalAlign.Center)
    }
}


