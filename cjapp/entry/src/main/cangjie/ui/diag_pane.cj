package ohos_app_cangjie_entry.ui

import kit.ArkUI.*
import ohos.arkui.state_macro_manage.*

/**
 * 面板骨架：诊断。内容按里程碑补齐，先复用统一占位。
 */
@Component
public class DiagPane {
    func build() {
        Column() {
            PlaceholderPane(title: "诊断", hint: "端到端自检与报告将在这里重建（M6）。")
        }
        .width(100.percent)
        .layoutWeight(1)
    }
}
