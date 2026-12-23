package ohos_app_cangjie_entry.ui

import kit.ArkUI.*
import ohos.arkui.state_macro_manage.*

/**
 * 面板骨架：值。内容按里程碑补齐，先复用统一占位。
 */
@Component
public class ValuePane {
    func build() {
        Column() {
            PlaceholderPane(title: "值", hint: "类型化预览与读写将在这里重建（M4）。")
        }
        .width(100.percent)
        .layoutWeight(1)
    }
}
