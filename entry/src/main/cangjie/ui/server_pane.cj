package ohos_app_cangjie_entry.ui

import kit.ArkUI.*
import ohos.arkui.state_macro_manage.*

/**
 * 面板骨架：服务器。内容按里程碑补齐，先复用统一占位。
 */
@Component
public class ServerPane {
    func build() {
        Column() {
            PlaceholderPane(title: "服务器", hint: "概览、趋势与集群节点将在这里重建（M6）。")
        }
        .width(100.percent)
        .layoutWeight(1)
    }
}
