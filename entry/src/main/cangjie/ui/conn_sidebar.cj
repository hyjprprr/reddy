package ohos_app_cangjie_entry.ui

import kit.ArkUI.*
import ohos.arkui.state_macro_manage.*
import reddy_engine.i18n.tr
import std.collection.ArrayList

/**
 * 展开布局（三栏）左侧的连接侧栏：紧凑的连接档案列表，点按即连接。
 * 与 ConnPane（完整表单）不同，这里只做「选连接」。
 */
@Component
public class ConnSidebar {
    @Prop
    var themeVersion: Int64
    @Prop
    var labels: ArrayList<String>
    @Prop
    var onConnect: (Int64) -> Unit

    func build() {
        Column() {
            Text(tr("conn.list.title"))
                .fontSize(fsz(13))
                .fontColor(UI_TOKENS.textSecondary)
                .margin(bottom: 8)

            List() {
                ForEach(this.labels,
                    itemGenerator: { item: String, index: Int64 =>
                        ListItem() {
                            Text(item)
                                .fontSize(fsz(12))
                                .fontColor(UI_TOKENS.textPrimary)
                                .width(100.percent)
                                .height(40)
                                .textAlign(TextAlign.Start)
                                .padding(top: 0, right: 10, bottom: 0, left: 10)
                                .borderRadius(8)
                                .backgroundColor(UI_TOKENS.bgSurface)
                                .onClick({ _ => this.onConnect(index) })
                        }
                        .margin(bottom: 6)
                    },
                    keyGenerator: { item: String, index: Int64 => item })
            }
            .width(100.percent)
            .layoutWeight(1)
        }
        .width(100.percent)
        .height(100.percent)
        .padding(top: 14, right: 10, bottom: 14, left: 10)
        .backgroundColor(UI_TOKENS.bgRail)
        .alignItems(HorizontalAlign.Start)
    }
}

