package ohos_app_cangjie_entry.ui

import kit.ArkUI.*
import ohos.arkui.state_macro_manage.*

/**
 * 面板骨架：订阅 / 发布。内容按里程碑补齐，先复用统一占位。
 */
@Component
public class PubSubPane {
    func build() {
        Column() {
            PlaceholderPane(title: "订阅 / 发布", hint: "频道订阅与 Stream 消费组将在这里重建。")
        }
        .width(100.percent)
        .layoutWeight(1)
    }
}
