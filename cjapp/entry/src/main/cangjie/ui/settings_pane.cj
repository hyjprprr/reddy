package ohos_app_cangjie_entry.ui

import kit.ArkUI.*
import ohos.arkui.state_macro_manage.*

/**
 * 面板骨架：设置。内容按里程碑补齐，先复用统一占位。
 */
@Component
public class SettingsPane {
    func build() {
        Column() {
            PlaceholderPane(title: "设置", hint: "主题、显示偏好与握姿开关将在这里重建。")
        }
        .width(100.percent)
        .layoutWeight(1)
    }
}
