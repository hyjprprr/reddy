package ohos_app_cangjie_entry.ui

import kit.ArkUI.*
import ohos.arkui.state_macro_manage.*

/**
 * 侧边导航项（子组件模板）。
 * 验证 @Prop 同时承载数据（label/active）与回调（onSelect）。
 * 颜色先内联，后续统一从 ui/theme.cj 取 token。
 */
@Component
public class NavItem {
    @Prop
    var themeVersion: Int64
    @Prop
    var label: String
    @Prop
    var active: Bool
    @Prop
    var onSelect: () -> Unit

    @State
    var pressed: Bool = false

    func build() {
        Text(this.label)
            .fontSize(fsz(12))
            .fontColor(if (this.active) { UI_TOKENS.accent } else { UI_TOKENS.textTertiary })
            .width(64)
            .height(48)
            .textAlign(TextAlign.Center)
            .backgroundColor(if (this.active) { UI_TOKENS.accentWash } else { UI_TOKENS.bgRail })
            .borderRadius(12)
            .scale(x: if (this.pressed) { 0.94 } else { 1.0 }, y: if (this.pressed) { 0.94 } else { 1.0 })
            .onTouch({ event =>
                if (event.eventType == TouchType.Down) {
                    this.pressed = true
                } else if (event.eventType == TouchType.Up || event.eventType == TouchType.Cancel) {
                    this.pressed = false
                }
            })
            .onClick({ _ => this.onSelect() })
    }
}

