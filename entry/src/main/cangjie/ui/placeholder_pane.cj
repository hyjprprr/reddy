package ohos_app_cangjie_entry.ui

import kit.ArkUI.*
import ohos.arkui.state_macro_manage.*

/**
 * 尚未实现面板的统一占位骨架（订阅/设置等 M2 占位页复用）。
 * 颜色接 ui/theme.cj 之前先内联深色值，后续统一替换为 token。
 */
@Component
public class PlaceholderPane {
    @Prop
    var title: String
    @Prop
    var hint: String

    func build() {
        Column() {
            Text(this.title)
                .fontSize(15)
                .fontColor(UI_TOKENS.textSecondary)
            Text(this.hint)
                .fontSize(12)
                .fontColor(UI_TOKENS.textTertiary)
                .margin(top: 10)
        }
        .width(100.percent)
        .layoutWeight(1)
        .padding(top: 28, right: 20, bottom: 0, left: 20)
        .alignItems(HorizontalAlign.Start)
    }
}
