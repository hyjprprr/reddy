/**
 * 全局值浮层：复杂结构查看 + 全类型编辑。
 *
 * 由根页面的 ValueOverlayModel 驱动，挂在根 Stack 的最外层。和之前挂在第三栏
 * ValuePane 内部相比，这里不会被分栏裁切，也不会被 dock 或后续 Scroll 盖住；
 * 连接页、键页、值页都可以通过同一个模型打开同一个浮层。
 */
import { FONT_SCALE_KEY, scaledFont } from '../format/FontScale';
import pasteboard from '@ohos.pasteboard';
import { promptAction, LengthMetrics, LengthUnit } from '@kit.ArkUI';
import { ChainStep, RichLine, RichSegment } from '../format/FormatTypes';
import { CELL_VIEWS, cellViewLabel } from '../format/CellFormat';
import {
  EF_RAW, EF_JSON, EF_YAML, editorHighlightSegments
} from '../format/EditorFormat';
import {
  R_KEY, R_STRING, R_NUMBER, R_BOOL, R_NULL, R_PUNCT, R_INDEX,
  R_COMMENT, R_BRACE
} from '../format/RichText';
import { Logger } from '../common/logger/Logger';
import {
  ValueOverlayModel, OVERLAY_INSPECT, OVERLAY_EDIT
} from './ValueOverlayModel';
import { ModalCard } from './OverlayFrame';
import {
  CONTENT_MAX_H, CONTENT_MIN_H, W_DIALOG_LARGE, W_DIALOG_XLARGE
} from './UiMetrics';

@Component
export struct ValueOverlay {
  @StorageLink(FONT_SCALE_KEY) private fontScale: number = 1.0;
  @ObjectLink model: ValueOverlayModel;
  @Prop monoSize: number = 11.5;
  onSaveEdit: (text: string) => void = () => {
  };
  onCancelEdit: () => void = () => {
  };
  onFieldChange: (value: string) => void = () => {
  };
  onLatChange: (value: string) => void = () => {
  };
  onIndexChange: (index: number) => void = () => {
  };
  onPlainValueChange: (value: string) => void = () => {
  };
  onInspectClose: () => void = () => {
  };

  private editorController: RichEditorStyledStringController = new RichEditorStyledStringController();
  @State private copyPressed: string = '';
  private copyPressTimer: number = -1;

  aboutToAppear(): void {
    this.editorController.onContentChanged({
      onDidChange: (rangeBefore: TextRange, rangeAfter: TextRange): void => {
        this.onEditorContentChanged();
      }
    });
  }

  aboutToDisappear(): void {
    if (this.copyPressTimer >= 0) {
      clearTimeout(this.copyPressTimer);
      this.copyPressTimer = -1;
    }
  }

  // ---------------------------------------------------------------- 着色编辑区

  private editorText(): string {
    const styled: MutableStyledString = this.editorController.getStyledString();
    if (styled !== undefined && styled !== null) {
      return styled.getString();
    }
    return this.model.editDraft;
  }

  private segmentColor(role: string): Resource {
    if (role === R_KEY) {
      return $r('app.color.code_key');
    }
    if (role === R_STRING) {
      return $r('app.color.code_string');
    }
    if (role === R_NUMBER) {
      return $r('app.color.code_number');
    }
    if (role === R_BOOL) {
      return $r('app.color.code_bool');
    }
    if (role === R_NULL) {
      return $r('app.color.code_null');
    }
    if (role === R_INDEX) {
      return $r('app.color.code_index');
    }
    if (role === R_BRACE) {
      return $r('app.color.code_brace');
    }
    if (role === R_COMMENT) {
      return $r('app.color.code_comment');
    }
    if (role === R_PUNCT) {
      return $r('app.color.code_punct');
    }
    return $r('app.color.code_text');
  }

  private applyEditorStyles(styled: MutableStyledString, text: string): void {
    if (styled.length > 0) {
      styled.removeStyle(0, styled.length, StyledStringKey.FONT);
    }
    const segments: RichSegment[] = editorHighlightSegments(text, this.model.editFormat);
    const size: LengthMetrics = new LengthMetrics(
      scaledFont(this.monoSize, this.fontScale), LengthUnit.FP);
    let offset: number = 0;
    for (let i: number = 0; i < segments.length; i++) {
      const segment: RichSegment = segments[i];
      if (segment.text.length > 0) {
        const style: SpanStyle = {
          start: offset,
          length: segment.text.length,
          styledKey: StyledStringKey.FONT,
          styledValue: new TextStyle({
            fontColor: this.segmentColor(segment.role),
            fontFamily: 'HarmonyOS Sans Mono',
            fontSize: size
          })
        };
        styled.setStyle(style);
        offset += segment.text.length;
      }
    }
  }

  private resetEditorStyledText(): void {
    const styled: MutableStyledString = new MutableStyledString(this.model.editDraft);
    this.applyEditorStyles(styled, this.model.editDraft);
    this.editorController.setStyledString(styled);
  }

  private onEditorContentChanged(): void {
    const text: string = this.editorText();
    this.model.editDraft = text;
    const styled: MutableStyledString = this.editorController.getStyledString();
    if (styled !== undefined && styled !== null) {
      this.applyEditorStyles(styled, text);
    }
    this.onPlainValueChange(text);
  }

  private applyFormat(target: string): void {
    this.model.applyEditFormat(target);
    this.resetEditorStyledText();
    this.onPlainValueChange(this.model.editDraft);
  }

  // ---------------------------------------------------------------- 复制反馈

  private copyText(text: string, label: string): void {
    try {
      pasteboard.getSystemPasteboard().setDataSync(
        pasteboard.createData(pasteboard.MIMETYPE_TEXT_PLAIN, text));
      promptAction.showToast({ message: label + '已复制', duration: 1800 });
      Logger.info(label + '已复制', 'ui');
    } catch (err) {
      const reason: string = (err as Error).message;
      promptAction.showToast({ message: label + '复制失败：' + reason, duration: 3000 });
      Logger.warn(label + '复制失败：' + reason, 'ui');
    }
  }

  private beginCopyPress(id: string): void {
    if (this.copyPressTimer >= 0) {
      clearTimeout(this.copyPressTimer);
      this.copyPressTimer = -1;
    }
    this.copyPressed = id;
  }

  private endCopyPress(): void {
    if (this.copyPressTimer >= 0) {
      clearTimeout(this.copyPressTimer);
    }
    this.copyPressTimer = setTimeout(() => {
      this.copyPressed = '';
      this.copyPressTimer = -1;
    }, 700);
  }

  private copyShadow(id: string): ShadowOptions {
    return this.copyPressed === id
      ? { radius: 8, color: $r('app.color.glass_shadow'), offsetX: 0, offsetY: 2 }
      : { radius: 0, color: Color.Transparent, offsetX: 0, offsetY: 0 };
  }

  @Builder
  copyLink(id: string, text: string, label: string, hint: string, primary: boolean) {
    Text(label)
      .fontSize(scaledFont(11, this.fontScale))
      .fontColor(primary ? $r('app.color.accent') : $r('app.color.text_secondary'))
      .padding({ left: 6, right: 6, top: 4, bottom: 4 })
      .borderRadius(6)
      .backgroundColor(this.copyPressed === id
        ? $r('app.color.accent_soft') : Color.Transparent)
      .shadow(this.copyShadow(id))
      .scale({ x: this.copyPressed === id ? 0.96 : 1, y: this.copyPressed === id ? 0.96 : 1 })
      .animation({ duration: 90, curve: Curve.EaseInOut })
      .onTouch((event: TouchEvent) => {
        if (event.type === TouchType.Down) {
          this.beginCopyPress(id);
        } else if (event.type === TouchType.Up || event.type === TouchType.Cancel) {
          this.endCopyPress();
        }
      })
      .onClick(() => this.copyText(text, hint))
  }

  /** 徽章色走主题令牌：深色主题下自动换成亮一档的同语义色。 */
  private profileChipColor(): Resource {
    if (this.model.inspectProfile.typeKind === 'structured') {
      return $r('app.color.type_json');
    }
    if (this.model.inspectProfile.typeKind === 'encoded') {
      return $r('app.color.type_hash');
    }
    if (this.model.inspectProfile.typeKind === 'binary') {
      return $r('app.color.type_bitmap');
    }
    return $r('app.color.text_secondary');
  }

  // ---------------------------------------------------------------- 富文本树

  @Builder
  richContent() {
    Column({ space: 0 }) {
      ForEach(this.model.inspectVisibleLines(), (line: RichLine) => {
        Row({ space: 6 }) {
          Text(line.no.toString())
            .fontSize(scaledFont(9, this.fontScale))
            .fontFamily('HarmonyOS Sans Mono')
            .fontColor($r('app.color.code_comment'))
            .width(26)
            .textAlign(TextAlign.End)
          Text(line.collapsible
            ? (this.model.inspectFoldedAt(line.path) ? '▸' : '▾') : ' ')
            .fontSize(scaledFont(10, this.fontScale))
            .fontColor($r('app.color.code_brace'))
            .width(10)
            .textAlign(TextAlign.Center)
            .onClick(() => {
              if (line.collapsible) {
                this.model.toggleInspectFold(line.path);
              }
            })
          Text() {
            ForEach(line.segments, (segment: RichSegment, index: number) => {
              Span(segment.text)
                .fontSize(scaledFont(this.monoSize, this.fontScale))
                .fontColor(this.segmentColor(segment.role))
            }, (segment: RichSegment, index: number) => 'ovseg-' +
              this.model.inspectFormat.format + '-' + line.no.toString() + '-' + index.toString())
          }
          .fontFamily('HarmonyOS Sans Mono')
          .layoutWeight(1)
          .copyOption(CopyOptions.LocalDevice)
          if (line.collapsible && this.model.inspectFoldedAt(line.path)) {
            Text('// ' + line.foldedCount.toString() + ' items')
              .fontSize(scaledFont(9, this.fontScale))
              .fontColor($r('app.color.code_comment'))
          }
        }
        .width('100%')
        .padding({ top: 1, bottom: 1 })
        .alignItems(VerticalAlign.Top)
      }, (line: RichLine) => 'ovrich-' + this.model.inspectFormat.format + '-' +
        this.model.inspectFormat.layer.toString() + '-' + line.no.toString())
    }
    .width('100%')
    .padding({ left: 8, right: 8, top: 8, bottom: 8 })
    .backgroundColor($r('app.color.bg_code'))
    .border({ width: 1, color: $r('app.color.border_default') })
    .borderRadius(6)
  }

  @Builder
  inspectContent() {
    Column({ space: 10 }) {
      // 标题与关闭按钮由 ModalCard 统一提供；这里只放类型徽章。
      Row({ space: 6 }) {
        Text(this.model.inspectProfile.encoding)
          .fontSize(scaledFont(8, this.fontScale))
          .fontColor($r('app.color.accent'))
          .padding({ left: 5, right: 5, top: 2, bottom: 2 })
          .borderRadius(4)
          .backgroundColor($r('app.color.accent_soft'))
          .accessibilityText('编码 ' + this.model.inspectProfile.encoding)
        Text(this.model.inspectProfile.type)
          .fontSize(scaledFont(8, this.fontScale))
          .fontColor(this.profileChipColor())
          .padding({ left: 5, right: 5, top: 2, bottom: 2 })
          .borderRadius(4)
          .backgroundColor($r('app.color.bg_surface_tertiary'))
          .accessibilityText('类型 ' + this.model.inspectProfile.type)
      }
      .width('100%')

      Scroll() {
        Column({ space: 10 }) {
          if (this.model.inspectFormat.steps.length > 1) {
            Row({ space: 6 }) {
              ForEach(this.model.inspectFormat.steps, (step: ChainStep, index: number) => {
                Text(step.label)
                  .fontSize(scaledFont(10, this.fontScale))
                  .fontColor(index === this.model.inspectFormat.layer
                    ? $r('app.color.accent') : $r('app.color.text_secondary'))
                  .padding({ left: 7, right: 7, top: 4, bottom: 4 })
                  .borderRadius(5)
                  .backgroundColor(index === this.model.inspectFormat.layer
                    ? $r('app.color.accent_soft') : $r('app.color.bg_code'))
                  .onClick(() => this.model.selectInspectLayer(index))
              }, (step: ChainStep, index: number) => 'ovlayer-' + index.toString())
            }
            .width('100%')
          }
          Row({ space: 6 }) {
            ForEach(CELL_VIEWS, (id: string) => {
              Text(cellViewLabel(id))
                .fontSize(scaledFont(10, this.fontScale))
                .fontColor(id === this.model.inspectFormat.format
                  ? $r('app.color.accent') : $r('app.color.text_secondary'))
                .padding({ left: 7, right: 7, top: 4, bottom: 4 })
                .borderRadius(5)
                .backgroundColor(id === this.model.inspectFormat.format
                  ? $r('app.color.accent_soft') : $r('app.color.bg_code'))
                .onClick(() => this.model.switchInspectFormat(id))
            }, (id: string) => 'ovview-' + id)
          }
          .width('100%')

          if (this.model.inspectFormat.note.length > 0) {
            Text(this.model.inspectFormat.note)
              .fontSize(scaledFont(10, this.fontScale))
              .fontColor($r('app.color.text_tertiary'))
              .lineHeight(14)
              .width('100%')
          }
          Column() {
            if (this.model.inspectFormat.lines.length > 0) {
              this.richContent()
            } else {
              Text(this.model.inspectFormat.text)
                .fontSize(scaledFont(this.monoSize, this.fontScale))
                .fontFamily('HarmonyOS Sans Mono')
                .fontColor($r('app.color.text_primary'))
                .copyOption(CopyOptions.LocalDevice)
                .width('100%')
            }
          }
          .width('100%')
          .padding(6)
          .backgroundColor($r('app.color.bg_code'))
          .border({ width: 1, color: $r('app.color.border_strong') })
          .borderRadius(8)

          Row({ space: 10 }) {
            this.copyLink('ov-copy-render',
              this.model.inspectFormat.text.length > 0
                ? this.model.inspectFormat.text : this.model.inspectRaw,
              '复制内容', '内容', true)
            this.copyLink('ov-copy-raw', this.model.inspectRaw, '复制文本', '文本', false)
          }
          .width('100%')
          .padding({ top: 2 })
        }
        .width('100%')
        .padding({ left: 12, right: 12, top: 10, bottom: 12 })
        .alignItems(HorizontalAlign.Start)
      }
      .scrollBar(BarState.Auto)
      .edgeEffect(EdgeEffect.Spring)
    }
    .width('100%')
  }

  @Builder
  editContent() {
    Column({ space: 10 }) {
      Text(this.model.editKey)
        .fontSize(scaledFont(10, this.fontScale))
        .fontColor($r('app.color.text_secondary'))
        .width('100%')
        .maxLines(1)
        .textOverflow({ overflow: TextOverflow.Ellipsis })

      if (this.model.editHint.length > 0) {
        Text(this.model.editHint)
          .fontSize(scaledFont(10, this.fontScale))
          .fontColor($r('app.color.text_tertiary'))
          .width('100%')
      }

      if (this.model.editNeedsField) {
        TextInput({
          placeholder: '成员 / 字段名',
          text: this.model.editField
        })
          .fontSize(scaledFont(this.monoSize, this.fontScale))
          .placeholderFont({ size: this.monoSize, weight: FontWeight.Normal })
          .placeholderColor($r('app.color.text_tertiary'))
          .fontColor($r('app.color.text_primary'))
          .backgroundColor($r('app.color.bg_code'))
          .width('100%')
          .onChange((value: string) => this.onFieldChange(value))
      }

      if (this.model.editNeedsIndex) {
        TextInput({
          placeholder: '位偏移',
          text: this.model.editIndex.toString()
        })
          .fontSize(scaledFont(this.monoSize, this.fontScale))
          .placeholderFont({ size: this.monoSize, weight: FontWeight.Normal })
          .placeholderColor($r('app.color.text_tertiary'))
          .fontColor($r('app.color.text_primary'))
          .backgroundColor($r('app.color.bg_code'))
          .width('100%')
          .onChange((value: string) => this.onIndexChange(Number(value)))
      }

      if (this.model.editNeedsLat) {
        Row({ space: 8 }) {
          TextInput({ placeholder: '经度', text: this.model.editValue })
            .fontSize(scaledFont(this.monoSize, this.fontScale))
            .fontColor($r('app.color.text_primary'))
            .backgroundColor($r('app.color.bg_code'))
            .layoutWeight(1)
            .onChange((value: string) => {
              this.model.editDraft = value;
              this.onPlainValueChange(value);
            })
          TextInput({ placeholder: '纬度', text: this.model.editLat })
            .fontSize(scaledFont(this.monoSize, this.fontScale))
            .fontColor($r('app.color.text_primary'))
            .backgroundColor($r('app.color.bg_code'))
            .layoutWeight(1)
            .onChange((value: string) => this.onLatChange(value))
        }
        .width('100%')
      }

      if (this.model.editRemove) {
        Text('将删除：' + (this.model.editField.length > 0
          ? this.model.editField : this.model.editValue))
          .fontSize(scaledFont(this.monoSize, this.fontScale))
          .fontFamily('HarmonyOS Sans Mono')
          .fontColor($r('app.color.text_primary'))
          .backgroundColor($r('app.color.bg_code'))
          .border({ width: 1, color: $r('app.color.border_default') })
          .borderRadius(7)
          .padding(10)
          .width('100%')
      } else if (this.model.editStructured) {
        Row({ space: 6 }) {
          Text('原文')
            .fontSize(scaledFont(11, this.fontScale))
            .height(28)
            .padding({ left: 10, right: 10 })
            .borderRadius(7)
            .fontColor(this.model.editFormat === EF_RAW
              ? $r('app.color.accent') : $r('app.color.text_secondary'))
            .backgroundColor(this.model.editFormat === EF_RAW
              ? $r('app.color.accent_soft') : $r('app.color.bg_code'))
            .onClick(() => this.applyFormat(EF_RAW))
          Text('JSON')
            .fontSize(scaledFont(11, this.fontScale))
            .height(28)
            .padding({ left: 10, right: 10 })
            .borderRadius(7)
            .fontColor(this.model.editFormat === EF_JSON
              ? $r('app.color.accent') : $r('app.color.text_secondary'))
            .backgroundColor(this.model.editFormat === EF_JSON
              ? $r('app.color.accent_soft') : $r('app.color.bg_code'))
            .onClick(() => this.applyFormat(EF_JSON))
          Text('YAML')
            .fontSize(scaledFont(11, this.fontScale))
            .height(28)
            .padding({ left: 10, right: 10 })
            .borderRadius(7)
            .fontColor(this.model.editFormat === EF_YAML
              ? $r('app.color.accent') : $r('app.color.text_secondary'))
            .backgroundColor(this.model.editFormat === EF_YAML
              ? $r('app.color.accent_soft') : $r('app.color.bg_code'))
            .onClick(() => this.applyFormat(EF_YAML))
        }
        .width('100%')

        RichEditor({ controller: this.editorController })
          .width('100%')
          .constraintSize({ minHeight: CONTENT_MIN_H, maxHeight: CONTENT_MAX_H })
          .caretColor($r('app.color.accent'))
          .selectedBackgroundColor($r('app.color.accent_soft'))
          .backgroundColor($r('app.color.bg_code'))
          .border({ width: 1, color: $r('app.color.border_default') })
          .borderRadius(7)
          .padding({ left: 8, right: 8, top: 6, bottom: 6 })
          .copyOptions(CopyOptions.LocalDevice)
          .onReady(() => this.resetEditorStyledText())

        if (this.model.editFormatHint.length > 0) {
          Text(this.model.editFormatHint)
            .fontSize(scaledFont(10, this.fontScale))
            .fontColor($r('app.color.danger'))
            .width('100%')
        }
        Text('直接在上方着色区编辑；保存只提交纯文本，并自动还原为原结构写回 Redis。')
          .fontSize(scaledFont(10, this.fontScale))
          .fontColor($r('app.color.text_tertiary'))
          .width('100%')
      } else if (!this.model.editNeedsLat) {
        TextInput({ text: this.model.editDraft })
          .fontSize(scaledFont(this.monoSize, this.fontScale))
          .fontFamily('HarmonyOS Sans Mono')
          .fontColor($r('app.color.text_primary'))
          .backgroundColor($r('app.color.bg_code'))
          .border({ width: 1, color: $r('app.color.border_default') })
          .borderRadius(7)
          .width('100%')
          .onChange((value: string) => {
            this.model.editDraft = value;
            this.onPlainValueChange(value);
          })
      }

    }
    .width('100%')
  }

  @Builder
  editFooter() {
    Row({ space: 6 }) {
      Button('取消')
        .height(30)
        .fontSize(scaledFont(11.5, this.fontScale))
        .layoutWeight(1)
        .backgroundColor($r('app.color.bg_surface_tertiary'))
        .fontColor($r('app.color.text_primary'))
        .onClick(() => this.onCancelEdit())
      Button('保存')
        .height(30)
        .fontSize(scaledFont(11.5, this.fontScale))
        .layoutWeight(1.6)
        .onClick(() => {
          const finalText: string = this.model.editStructured && !this.model.editRemove
            ? this.editorText() : this.model.editDraft;
          this.model.editDraft = finalText;
          this.onSaveEdit(this.model.editRemove ? this.model.editValue : this.model.commitText());
        })
    }
    .width('100%')
  }

  private closeInspect(): void {
    this.model.close();
    this.onInspectClose();
  }

  build() {
    if (this.model.visible) {
      if (this.model.kind === OVERLAY_INSPECT) {
        ModalCard({
          title: this.model.inspectTitle,
          desiredWidth: W_DIALOG_XLARGE,
          closeButtonId: 'value-inspect-close',
          content: () => {
            this.inspectContent()
          },
          onDismiss: () => this.closeInspect()
        })
      } else if (this.model.kind === OVERLAY_EDIT) {
        // 草稿不能因为误点遮罩丢失：只能走取消/保存/关闭按钮
        ModalCard({
          title: this.model.editTitle,
          desiredWidth: W_DIALOG_LARGE,
          closeButtonId: 'value-edit-close',
          dismissible: false,
          showFooter: true,
          content: () => {
            this.editContent()
          },
          footer: () => {
            this.editFooter()
          },
          onDismiss: () => this.onCancelEdit()
        })
      }
    }
  }
}
