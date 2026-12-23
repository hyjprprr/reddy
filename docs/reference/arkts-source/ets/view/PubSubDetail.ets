/**
 * 消息与 Stream 条目的全文详情浮层。
 *
 * 长 payload / 多字段条目在窄栏里会被截断，这里给出看全文的通道。定位用数据
 * 快照（DetailTarget），不把内容序列化进回调参数——payload 里的引号会破坏
 * 参数边界。JSON/YAML 识别走 format 层；识别失败只显示原始视图。
 */
import { PubMessage, capDrawerHeight } from '../shell/PubSubModel';
import { parseJson } from '../format/JsonTree';
import { GlassTokens } from './GlassTokens';
import { FONT_SCALE_KEY, scaledFont } from '../format/FontScale';
import { pasteboard } from '@kit.BasicServicesKit';
import { componentUtils } from '@kit.ArkUI';
import { KEY_ESCAPE } from '../shell/Shortcuts';
import { centeredOverlayBottomMargin } from './UiMetrics';
import { toastDone, toastFail } from './ActionToast';
import {
  SyntaxToken, syntaxTokens, SYN_KEY, SYN_STRING, SYN_NUMBER, SYN_BOOLEAN, SYN_LIST
} from '../format/MessageSyntax';

/** 头、视图切换、尾三块的固定高度合计，用于算内容区上限。 */
const DETAIL_CHROME_H: number = 140;
/** 内容区最矮保留高度，避免极端小视口下被压没。 */
const DETAIL_CONTENT_MIN_H: number = 80;

/** 详情目标：一条消息或一条 Stream 条目。 */
export class DetailTarget {
  title: string = '';
  subtitle: string = '';
  raw: string = '';
  fields: string[][] = [];
  kind: string = 'message';
  /** 消息在原始数组里的下标；-1 表示 Stream 条目或定位失败。 */
  sourceIndex: number = -1;
  /** Stream 条目的 entry ID；消息为空串。 */
  entryId: string = '';

  static forMessage(m: PubMessage, sourceIndex: number): DetailTarget {
    const t: DetailTarget = new DetailTarget();
    t.kind = 'message';
    t.title = m.channel;
    t.subtitle = m.time + (m.isPatternHit() ? ' · 模式 ' + m.pattern : ' · 精确');
    t.raw = m.payload;
    t.sourceIndex = sourceIndex;
    return t;
  }

  static forEntry(id: string, key: string, fields: string[][]): DetailTarget {
    const t: DetailTarget = new DetailTarget();
    t.kind = 'entry';
    t.title = id;
    t.subtitle = key + ' · ' + fields.length + ' 字段';
    t.raw = fields.map((p: string[]): string => p[0] + '=' + p[1]).join('\n');
    t.fields = fields;
    t.entryId = id;
    return t;
  }
}

/** 轻量格式检测：先 JSON，再 YAML 启发式（多行 + key: 或 - 列表）。 */
export function detectFormat(text: string): string {
  const trimmed: string = text.trim();
  if (trimmed.length === 0) {
    return 'raw';
  }
  if (trimmed.startsWith('{') || trimmed.startsWith('[')) {
    const parsed = parseJson(trimmed);
    if (parsed.ok) {
      return 'json';
    }
  }
  if (trimmed.includes('\n') &&
    (/^\s*[\w.-]+:\s/m.test(trimmed) || /^\s*-\s/m.test(trimmed))) {
    return 'yaml';
  }
  return 'raw';
}

@Component
export struct PubSubDetail {
  @StorageLink(FONT_SCALE_KEY) private fontScale: number = 1.0;
  @Prop @Watch('onTargetChanged') target: DetailTarget | null = null;
  @Link open: boolean;
  @Prop columns: number = 3;
  /** dock 让位高度：浮层底边抬到 dock 之上，dock 隐藏时自动回落。 */
  @Prop bottomInset: number = 0;
  @State private view: string = 'raw';
  @State private expandedFields: number[] = [];
  /** 视口高由根容器实测，避免固定百分比在带 dock 的窄屏上压住导航。 */
  @State private viewportH: number = 640;

  onClose(): void {
    this.open = false;
  }

  /** 目标变化时重置视图与字段展开，避免上一条的展开状态带到下一条。 */
  onTargetChanged(): void {
    this.resetView();
  }

  private resetView(): void {
    this.view = this.target === null ? 'raw' : detectFormat(this.target.raw);
    this.expandedFields = [];
  }

  private async copyRaw(): Promise<void> {
    if (this.target === null) {
      return;
    }
    try {
      const data: pasteboard.PasteData = pasteboard.createData(pasteboard.MIMETYPE_TEXT_PLAIN, this.target.raw);
      await pasteboard.getSystemPasteboard().setData(data);
      toastDone('已复制正文');
    } catch (err) {
      toastFail('复制正文失败：' + (err as Error).message);
    }
  }

  private viewTabs(): string[] {
    if (this.target === null) {
      return ['原始'];
    }
    const fmt: string = detectFormat(this.target.raw);
    if (fmt === 'json') {
      return ['原始', 'JSON'];
    }
    if (fmt === 'yaml') {
      return ['原始', 'YAML'];
    }
    return ['原始'];
  }

  private tokenColor(kind: string): Resource {
    if (kind === SYN_KEY) {
      return $r('app.color.code_key');
    }
    if (kind === SYN_STRING) {
      return $r('app.color.success');
    }
    if (kind === SYN_NUMBER) {
      return $r('app.color.type_stream');
    }
    if (kind === SYN_BOOLEAN) {
      return $r('app.color.type_hash');
    }
    if (kind === SYN_LIST) {
      return $r('app.color.accent');
    }
    return $r('app.color.code_text');
  }

  private markerColor(format: string): Resource {
    if (format === 'json') {
      return $r('app.color.accent');
    }
    if (format === 'yaml') {
      return $r('app.color.type_stream');
    }
    return $r('app.color.text_tertiary');
  }

  private tokenList(): SyntaxToken[] {
    return syntaxTokens(this.bodyText(), this.view.toLowerCase());
  }

  private fieldFormat(index: number): string {
    if (this.target === null) {
      return 'raw';
    }
    const pair: string[] = this.target.fields[index];
    if (pair === undefined || pair.length < 2) {
      return 'raw';
    }
    return detectFormat(pair[1]);
  }

  private isFieldExpanded(index: number): boolean {
    return this.expandedFields.indexOf(index) >= 0;
  }

  private toggleField(index: number): void {
    if (this.isFieldExpanded(index)) {
      this.expandedFields = this.expandedFields.filter(
        (i: number): boolean => i !== index);
    } else {
      this.expandedFields = this.expandedFields.concat(index);
    }
  }

  private fieldViewText(index: number): string {
    if (this.target === null) {
      return '';
    }
    const pair: string[] = this.target.fields[index];
    if (pair === undefined || pair.length < 2) {
      return '';
    }
    const format: string = this.fieldFormat(index);
    if (format === 'json') {
      try {
        return JSON.stringify(JSON.parse(pair[1]), null, 2);
      } catch (_) {
        return pair[1];
      }
    }
    return pair[1];
  }

  private fieldTokens(index: number): SyntaxToken[] {
    return syntaxTokens(this.fieldViewText(index), this.fieldFormat(index));
  }

  @Builder
  fieldTable() {
    Column() {
      if (this.target !== null) {
        ForEach(this.target.fields, (pair: string[], index: number) => {
          Column() {
            Row() {
              Text(pair[0])
                .fontSize(scaledFont(11, this.fontScale))
                .fontFamily('monospace')
                .fontColor($r('app.color.code_key'))
                .layoutWeight(1)
              if (this.fieldFormat(index) !== 'raw') {
                Text(this.fieldFormat(index).toUpperCase())
                  .fontSize(scaledFont(9, this.fontScale))
                  .fontColor(this.markerColor(this.fieldFormat(index)))
                  .padding({ left: 6, right: 6, top: 2, bottom: 2 })
                  .borderRadius(GlassTokens.radiusPill())
                  .onClick(() => this.toggleField(index))
              }
            }
            .width('100%')
            Text(pair[1])
              .fontSize(scaledFont(11, this.fontScale))
              .fontFamily('monospace')
              .fontColor($r('app.color.code_text'))
              .maxLines(1)
              .textOverflow({ overflow: TextOverflow.Ellipsis })
              .width('100%')
            if (this.isFieldExpanded(index)) {
              Text() {
                ForEach(this.fieldTokens(index), (token: SyntaxToken, i: number) => {
                  Span(token.text)
                    .fontSize(scaledFont(10, this.fontScale))
                    .fontColor(this.tokenColor(token.kind))
                }, (token: SyntaxToken, i: number) => 'field-' + index.toString() + '-' + i.toString())
              }
              .fontFamily('monospace')
              .width('100%')
              .padding({ top: 4, bottom: 4 })
              .backgroundColor($r('app.color.bg_code'))
            }
          }
          .width('100%')
          .alignItems(HorizontalAlign.Start)
          .padding({ top: 6, bottom: 6 })
          .border({ width: { bottom: 1 }, color: $r('app.color.border_default') })
        }, (pair: string[], index: number) => index.toString() + '-' + pair[0])
      }
    }
    .width('100%')
  }

  build() {
    Stack({ alignContent: Alignment.Center }) {
      if (this.open && this.target !== null) {
        // 遮罩：点击关闭
        Column()
          .width('100%')
          .height('100%')
          .backgroundColor($r('app.color.overlay_mask'))
          .onClick(() => this.onClose())

        // 详情卡：三端统一水平居中，高度按内容自适应并受 dock 让位封顶
        Column() {
          Row() {
            Column() {
              Text(this.target.title)
                .fontSize(scaledFont(14, this.fontScale))
                .fontColor($r('app.color.text_primary'))
                .maxLines(1)
                .textOverflow({ overflow: TextOverflow.Ellipsis })
              Text(this.target.subtitle)
                .fontSize(scaledFont(11, this.fontScale))
                .fontColor($r('app.color.text_secondary'))
            }
            .layoutWeight(1)
            .alignItems(HorizontalAlign.Start)

            Text('✕')
              .fontSize(16)
              .fontColor($r('app.color.text_secondary'))
              .padding(8)
              .onClick(() => this.onClose())
          }
          .width('100%')
          .padding({ left: 16, right: 16, top: 12, bottom: 12 })
          .border({ width: { bottom: 1 }, color: $r('app.color.border_default') })

          // 视图切换
          Row() {
            ForEach(this.viewTabs(), (tab: string) => {
              Text(tab)
                .fontSize(scaledFont(12, this.fontScale))
                .fontColor(this.viewLabelActive(tab) ? $r('app.color.accent') : $r('app.color.text_secondary'))
                .padding({ left: 12, right: 12, top: 5, bottom: 5 })
                .onClick(() => this.view = tab)
            }, (tab: string) => tab)
          }
          .width('100%')
          .padding({ left: 12, top: 8, bottom: 8 })

          Scroll() {
            Column() {
              if (this.target !== null && this.target.kind === 'entry') {
                this.fieldTable()
              }
              Text() {
                ForEach(this.tokenList(), (token: SyntaxToken, index: number) => {
                  Span(token.text)
                    .fontSize(scaledFont(12, this.fontScale))
                    .fontColor(this.tokenColor(token.kind))
                }, (token: SyntaxToken, index: number) => 'body-' + index.toString())
              }
              .fontFamily('monospace')
              .fontColor($r('app.color.code_text'))
              .textAlign(TextAlign.Start)
              .width('100%')
            }
            .padding(16)
            .width('100%')
          }
          // 内容少时按内容高度、多时封顶滚：不再用 layoutWeight 把卡片撑满
          .constraintSize({ maxHeight: Math.max(DETAIL_CONTENT_MIN_H,
            this.drawerMaxH() - DETAIL_CHROME_H) })
          .width('100%')
          .backgroundColor($r('app.color.bg_code'))

          Row() {
            Text(this.target.raw.length.toString() + ' 字符')
              .fontSize(scaledFont(11, this.fontScale))
              .fontColor($r('app.color.text_secondary'))
            Blank()
            Text('复制')
              .fontSize(scaledFont(12, this.fontScale))
              .fontColor($r('app.color.accent'))
              .onClick(() => this.copyRaw())
            Text('关闭')
              .fontSize(scaledFont(12, this.fontScale))
              .fontColor($r('app.color.text_secondary'))
              .margin({ left: 16 })
              .onClick(() => this.onClose())
          }
          .width('100%')
          .padding({ left: 16, right: 16, top: 10, bottom: 10 })
          .border({ width: { top: 1 }, color: $r('app.color.border_default') })
        }
        .width(this.columns === 1 ? '100%' : '640vp')
        .constraintSize({
          maxWidth: '92%',
          maxHeight: this.drawerMaxH()
        })
        // 居中后只需上移半段让位，卡片中心落在可用区域中点、底边不越 dock；
        // dock 隐藏时边距归零，卡片回到视口正中。
        .margin({ bottom: centeredOverlayBottomMargin(this.bottomInset) })
        .backgroundColor($r('app.color.bg_surface'))
        .borderRadius(GlassTokens.radiusCard())
        .shadow({ radius: 24, color: $r('app.color.overlay_shadow'), offsetY: 8 })
      }
    }
    .width('100%')
    .height('100%')
    // 关闭时根节点仍铺满工作台；让它自身不参与命中，否则会挡住底下的
    // 模式切换与分段按钮。打开时遮罩作为子节点照常接收点击。
    .hitTestBehavior(HitTestMode.Transparent)
    .onKeyEvent((event: KeyEvent): boolean => {
      if (event.type === KeyType.Down && event.keyCode === KEY_ESCAPE) {
        this.onClose();
        return true;
      }
      return false;
    })
    .onAppear(() => {
      this.measureViewport();
      this.resetView();
    })
  }

  /** 实测根容器高度，取不到时保留默认视口高，与 ModalCard 同源。 */
  private measureViewport(): void {
    try {
      const root: componentUtils.ComponentInfo = componentUtils.getRectangleById('app-root');
      const measured: number = px2vp(root.size.height as number);
      if (measured > 0) {
        this.viewportH = measured;
      }
    } catch (_) {
      // 根容器尚未进树时保留默认值
    }
  }

  /** 抽屉卡片高度上限：视口减 dock 让位减顶部留白。 */
  private drawerMaxH(): number {
    return capDrawerHeight(this.viewportH, this.bottomInset);
  }

  private viewLabelActive(tab: string): boolean {
    return this.view === tab ||
      (this.view === 'json' && tab === 'JSON') || (this.view === 'yaml' && tab === 'YAML');
  }

  private bodyText(): string {
    if (this.target === null) {
      return '';
    }
    if (this.view === 'JSON' || this.view === 'json') {
      // parseJson 只用于确认是合法 JSON；美化用标准 JSON.parse/stringify，
      // JsonNode 没有反向 toJson，不必绕它。
      const parsed = parseJson(this.target.raw);
      if (parsed.ok) {
        try {
          return JSON.stringify(JSON.parse(this.target.raw), null, 2);
        } catch (_) {
          return this.target.raw;
        }
      }
    }
    return this.target.raw;
  }
}
