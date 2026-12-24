package ohos_app_cangjie_entry.ui

import kit.ArkUI.*
import ohos.arkui.state_macro_manage.*

/**
 * 浮动标签输入框（对齐原版 FloatingInput）。
 *
 * - 未输入且未聚焦：标签作为 placeholder 显示在输入框内；
 * - 聚焦或有内容：标签缩小并上浮到输入框顶边框上，文字上半部分悬在边框外，
 *   标签底色盖住其后的边框线；两种状态之间做缩放 + 位移动画。
 *
 * 输入内容由组件内部 @State 持有（initial 只在首次出现时灌入），避免交给
 * 父级 @Prop 再回传时被重置；每次编辑仍通过 onValue 通知父级。
 */
@Component
public class FloatField {
    @Prop
    var label: String
    @Prop
    var initial: String
    @Prop
    var onValue: (String) -> Unit

    @State
    var text: String = ""
    @State
    var focused: Bool = false
    @State
    var inited: Bool = false

    private func floated(): Bool {
        return this.focused || this.text.size > 0
    }

    private func animateFocus(next: Bool): Unit {
        try {
            getUIContext().animateTo(AnimateParam(duration: 220, curve: Curve.EaseOut), { => this.focused = next })
        } catch (_: Exception) {
            this.focused = next
        }
    }

    func build() {
        Stack(alignContent: Alignment.TopStart) {
            TextInput(placeholder: if (this.floated()) {
                ""
            } else {
                this.label
            }, text: this.text)
                .width(100.percent)
                .height(46)
                .fontSize(fsz(13))
                .fontColor(UI_TOKENS.textPrimary)
                .placeholderColor(UI_TOKENS.textTertiary)
                .backgroundColor(UI_TOKENS.bgSurface)
                .borderWidth(1)
                .borderColor(UI_TOKENS.border)
                .borderStyle(BorderStyle.Solid)
                .borderRadius(9)
                .padding(left: 12, right: 12)
                .onFocus({ => this.animateFocus(true) })
                .onBlur({ => this.animateFocus(false) })
                .onChange({ v =>
                    this.text = v
                    this.onValue(v)
                })
            Text(this.label)
                .fontSize(fsz(13))
                .fontColor(UI_TOKENS.textTertiary)
                .backgroundColor(UI_TOKENS.bgSurface)
                .padding(left: 4, right: 4)
                .offset(x: 10, y: if (this.floated()) {
                    -6
                } else {
                    14
                })
                .scale(x: if (this.floated()) {
                    Float32(0.72)
                } else {
                    Float32(1.0)
                }, y: if (this.floated()) {
                    Float32(0.72)
                } else {
                    Float32(1.0)
                })
                .opacity(if (this.floated()) {
                    1.0
                } else {
                    0.0
                })
        }
        .width(100.percent)
        .height(46)
        .clip(false)
        .onAppear({ =>
            if (!this.inited) {
                this.text = this.initial
                this.inited = true
            }
        })
    }
}
