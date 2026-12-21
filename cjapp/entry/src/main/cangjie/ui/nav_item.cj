package ohos_app_cangjie_entry.ui

import kit.ArkUI.*
import ohos.arkui.state_macro_manage.*

/**
 * 渚ц竟瀵艰埅椤癸紙瀛愮粍浠舵ā鏉匡級銆? * 楠岃瘉 @Prop 鍚屾椂鎵胯浇鏁版嵁锛坙abel/active锛変笌鍥炶皟锛坥nSelect锛夈€? * 棰滆壊鍏堝唴鑱旓紝鍚庣画缁熶竴鎺?ui/theme.cj 鐨?token銆? */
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

    func build() {
        Text(this.label)
            .fontSize(12)
            .fontColor(if (this.active) { UI_TOKENS.accent } else { UI_TOKENS.textTertiary })
            .width(64)
            .height(48)
            .textAlign(TextAlign.Center)
            .backgroundColor(if (this.active) { UI_TOKENS.accentWash } else { UI_TOKENS.bgRail })
            .borderRadius(12)
            .onClick({ _ => this.onSelect() })
    }
}

