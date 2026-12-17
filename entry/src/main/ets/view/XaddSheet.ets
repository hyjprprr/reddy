/**
 * Stream XADD 追加弹层：指定 key + 任意多对字段/值，一次提交
 * `XADD key f1 v1 f2 v2 ...`。手机底部空间窄，三端统一走这个弹层，
 * 不再用只能填一对字段的紧凑条。
 *
 * 复用 ModalCard 做居中、遮罩、内容区滚动与 ESC 关闭；字段对用两条平行
 * 数组承载（@Link value 只能绑 string，不能绑数组元素的对象属性），
 * 提交时用 StreamModel 的纯函数组装成 string[][] 交给上层下发。
 */
import { ModalCard } from './OverlayFrame';
import { FloatingInput } from './FloatingInput';
import { CONTROL_H, GAP_TIGHT, RADIUS_CONTROL, W_DIALOG_LARGE } from './UiMetrics';
import { FONT_SCALE_KEY, scaledFont } from '../format/FontScale';
import { nextFieldPair } from '../shell/StreamModel';

@Component
export struct XaddSheet {
  @StorageLink(FONT_SCALE_KEY) private fontScale: number = 1.0;
  /** 开合状态由调用方持有；关闭时只置 false，不销毁弹层数据。 */
  @Link open: boolean;
  /** 目标 key：与 PubSubPane 的 xaddKey 双向绑定，key 选择器选中的值会预填。 */
  @Link keyText: string;
  /** 校验提示（key 空 / 字段不完整），由上层统一用 validateXadd 产生。 */
  @Prop hint: string = '';
  /** 提交回调：回传组装后的字段对，由上层发命令并刷新时间线。 */
  onSubmit: (key: string, fields: string[][]) => void = () => {};

  @State private fieldNames: string[] = [''];
  @State private fieldValues: string[] = [''];
  @State private localHint: string = '';

  aboutToAppear(): void {
    // 每次打开都从一对空行开始；keyText 由上层预填。
    if (this.fieldNames.length === 0) {
      this.fieldNames = [nextFieldPair().field];
      this.fieldValues = [nextFieldPair().value];
    }
  }

  /** 新增一对字段。 */
  private addField(): void {
    const pair = nextFieldPair();
    const names: string[] = this.fieldNames.slice();
    const values: string[] = this.fieldValues.slice();
    names.push(pair.field);
    values.push(pair.value);
    this.fieldNames = names;
    this.fieldValues = values;
  }

  /** 删除指定下标的一对；保持至少一行，删空后回填一行空行。 */
  private removeField(index: number): void {
    if (index < 0 || index >= this.fieldNames.length) {
      return;
    }
    const names: string[] = this.fieldNames.slice();
    const values: string[] = this.fieldValues.slice();
    names.splice(index, 1);
    values.splice(index, 1);
    if (names.length === 0) {
      names.push(nextFieldPair().field);
      values.push(nextFieldPair().value);
    }
    this.fieldNames = names;
    this.fieldValues = values;
  }

  /** 更新指定行的字段或值；$arr[i] 双向绑定在 ForEach 闭包里不可用，改显式写回。 */
  private updateField(index: number, which: string, value: string): void {
    if (index < 0 || index >= this.fieldNames.length) {
      return;
    }
    if (which === 'field') {
      const names: string[] = this.fieldNames.slice();
      names[index] = value;
      this.fieldNames = names;
    } else {
      const values: string[] = this.fieldValues.slice();
      values[index] = value;
      this.fieldValues = values;
    }
  }

  /** 提交：只回传数据，实际命令与校验由上层负责，避免组件重复实现协议。 */
  private submit(): void {
    const fields: string[][] = [];
    for (let i: number = 0; i < this.fieldNames.length; i++) {
      const name: string = this.fieldNames[i];
      const value: string = this.fieldValues[i];
      if (name.trim().length === 0 && value.length === 0) {
        continue;
      }
      fields.push([name, value]);
    }
    this.onSubmit(this.keyText, fields);
  }

  @Builder
  fieldRows() {
    Column() {
      ForEach(this.fieldNames, (name: string, index: number) => {
        Row() {
          TextInput({ text: this.fieldNames[index], placeholder: '字段名' })
            .fontSize(scaledFont(12, this.fontScale))
            .layoutWeight(1)
            .onChange((v: string) => this.updateField(index, 'field', v))
          TextInput({ text: this.fieldValues[index], placeholder: '值' })
            .fontSize(scaledFont(12, this.fontScale))
            .layoutWeight(1)
            .margin({ left: GAP_TIGHT })
            .onChange((v: string) => this.updateField(index, 'value', v))
          Text('✕')
            .fontSize(scaledFont(13, this.fontScale))
            .fontColor($r('app.color.text_tertiary'))
            .padding({ left: 8, right: 4 })
            .onClick(() => this.removeField(index))
        }
        .width('100%')
        .margin({ bottom: GAP_TIGHT })
      }, (name: string, index: number) => 'field-' + index.toString())
    }
    .width('100%')
  }

  @Builder
  sheetContent() {
    Column() {
      FloatingInput({ value: this.keyText, label: 'stream key' })
        .width('100%')
        .margin({ bottom: 12 })
      Text('字段 / 值（可添加多对，一次写入）')
        .fontSize(scaledFont(11, this.fontScale))
        .fontColor($r('app.color.text_secondary'))
        .width('100%')
        .margin({ bottom: 8 })
      this.fieldRows()
      Text('+ 添加字段')
        .fontSize(scaledFont(12, this.fontScale))
        .fontColor($r('app.color.accent'))
        .padding({ top: 6, bottom: 6 })
        .onClick(() => this.addField())
      if (this.hint.length > 0 || this.localHint.length > 0) {
        Text(this.localHint.length > 0 ? this.localHint : this.hint)
          .fontSize(scaledFont(11, this.fontScale))
          .fontColor($r('app.color.danger'))
          .width('100%')
          .margin({ top: 6 })
      }
    }
    .width('100%')
  }

  @Builder
  sheetFooter() {
    Row({ space: 12 }) {
      Button('取消')
        .fontSize(scaledFont(12, this.fontScale))
        .fontColor($r('app.color.text_secondary'))
        .backgroundColor($r('app.color.bg_surface_tertiary'))
        .layoutWeight(1)
        .height(CONTROL_H)
        .borderRadius(RADIUS_CONTROL)
        .onClick(() => this.open = false)
      Button('追加')
        .fontSize(scaledFont(12, this.fontScale))
        .fontColor(Color.White)
        .backgroundColor($r('app.color.accent'))
        .layoutWeight(1)
        .height(CONTROL_H)
        .borderRadius(RADIUS_CONTROL)
        .onClick(() => this.submit())
    }
    .width('100%')
  }

  build() {
    if (this.open) {
      ModalCard({
        title: 'XADD 追加',
        desiredWidth: W_DIALOG_LARGE,
        closeButtonId: 'xadd-sheet-close',
        showFooter: true,
        content: () => {
          this.sheetContent()
        },
        footer: () => {
          this.sheetFooter()
        },
        onDismiss: () => {
          this.open = false;
        }
      })
    }
  }
}
