import { FONT_SCALE_KEY, scaledFont } from '../format/FontScale';
/**
 * 浮动标签输入框（outlined text field 风格）。
 *
 * 空且未聚焦：标签作为占位符显示在框内（11.5fp、次要色）。
 * 聚焦或有内容：标签缩小到 9fp 并上移跨在上边框上，用输入框底色挖出断口；
 * 聚焦时标签与描边一起转主题色，明确"正在编辑哪一格"。
 *
 * 用 @Link 双向绑定父组件状态；focus 状态各实例自己持有，
 * 父组件不必为每个字段再开一个 @State。控件高度固定 30vp，
 * 与拓扑 chip、TLS 行、按钮保持同一套网格。
 */
@Component
export struct FloatingInput {
  @StorageLink(FONT_SCALE_KEY) private fontScale: number = 1.0;
  @Link value: string;
  @Prop label: string = '';
  @Prop inputType: InputType = InputType.Normal;
  @Prop fieldWidth: Length = '100%';
  // 输入长度上限；默认给一个宽松值，未指定的字段等同不限。
  // IP 传 15（IPv4 的 255.255.255.255）、端口传 5（65535）。
  @Prop maxLength: number = 1024;
  @State private focused: boolean = false;

  build() {
    // placeholder 留空由浮动标签接管；字号/颜色配置仍保留，静态约定一致。
    // 注释放在 TextInput 之前，避免打断属性链的静态扫描。
    // maxLength 属性拦输入，onChange 截断兜底（粘贴/输入法可能绕过属性层）。
    Stack({ alignContent: Alignment.TopStart }) {
      TextInput({ text: this.value, placeholder: '' })
        .width('100%')
        .height(30)
        .fontSize(scaledFont(11.5, this.fontScale))
        .fontColor($r('app.color.text_primary'))
        .placeholderFont({ size: scaledFont(10.5, this.fontScale) })
        .placeholderColor($r('app.color.text_secondary'))
        .type(this.inputType)
        .maxLength(this.maxLength)
        .backgroundColor($r('app.color.bg_code'))
        .borderRadius(6)
        .border({
          width: 1,
          color: this.focused ? $r('app.color.accent_border') : $r('app.color.border_default')
        })
        .onFocus(() => {
          this.focused = true;
        })
        .onBlur(() => {
          this.focused = false;
        })
        .onChange((v: string) => {
          // 属性层 maxLength 之外的第二道闸：输入法联想/批量粘贴偶有绕过，
          // 截断到上限再写回 @Link，父组件状态也因此永远不超限。
          this.value = v.length > this.maxLength ? v.slice(0, this.maxLength) : v;
        })

      Text(this.label)
        .fontSize(scaledFont(this.focused || this.value.length > 0 ? 9 : 11.5, this.fontScale))
        .fontColor(this.focused ? $r('app.color.accent') : $r('app.color.text_secondary'))
        // 与输入框同色：标签跨在上边框时把那一段描边盖掉，形成断口
        .backgroundColor($r('app.color.bg_code'))
        .padding({ left: 3, right: 3 })
        .position({ x: 8, y: this.focused || this.value.length > 0 ? -5 : 7 })
        // 标签只是装饰，点击必须穿透到下面的输入框
        .hitTestBehavior(HitTestMode.None)
        .animation({ duration: 160, curve: Curve.EaseInOut })
    }
    .width(this.fieldWidth)
    .height(30)
    // 标签上移后会超出 Stack 顶部，必须允许溢出
    .clip(false)
  }
}
