import { FONT_SCALE_KEY, scaledFont } from '../format/FontScale';
import pasteboard from '@ohos.pasteboard';
import { promptAction } from '@kit.ArkUI';
import { EmptyState } from './ShellParts';
import {
  KeyMeta, ValueView, ValueRow, PageRequest, SIZE_BYTES, SIZE_COUNT,
  W_ADD, W_UPDATE, W_REMOVE
} from '../data/DataTypes';
import { sortValueRows, rowIndex } from '../data/ValueEdit';
import {
  canCopyWhole, canEditWhole, canAdd, addLabel, canEditRow, canRemoveRow,
  rowRemoveValue, rowEditValue, isScoreEdit, canInspectCell
} from '../data/ValueActions';
import {
  Candidate, ChainStep, FormatRow, FormatState, RichLine, RichSegment
} from '../format/FormatTypes';
import { formatBytes } from '../format/Limits';
import { TIME_RELATIVE } from '../format/TimeDisplay';
import { printableDump } from '../format/Hex';
import { Logger } from '../common/logger/Logger';
import {
  CELL_VIEWS, cellViewLabel, renderCellValue, cellHasStructure, cellSummary
} from '../format/CellFormat';
import { ValueProfile, profileValue } from '../format/ValueProfile';
import {
  R_KEY, R_STRING, R_NUMBER, R_BOOL, R_NULL, R_PUNCT, R_INDEX,
  R_COMMENT, R_BRACE, R_TEXT
} from '../format/RichText';
import {
  REFRESH_PRESETS, REFRESH_MAX_SECONDS, parseRefreshSeconds, refreshLabel,
  isPreset, countdownText
} from '../service/settings/RefreshInterval';

/** 值类型视图：按十类键切换，字符串另走格式探测链路。 */
const VIEW_TYPES: string[] = [
  'string', 'json', 'hash', 'list', 'set', 'zset', 'stream', 'bitmap', 'hll', 'geo'
];

/** 刷新图标旋转槽：必须是正方形，ArkUI 的百分比中心才落在图标正中。 */
const REFRESH_SPIN_SLOT: number = 12;

/**
 * 键详情栏。
 *
 * 这里只负责呈现与收集输入，不直接碰连接：元信息、值页、写命令都由外壳
 * 预先算好再传进来。好处是同一套 UI 在演示数据、真实连接和只读连接下
 * 都能复用，也不需要在组件里散落 `if (readOnly)` 之外的连接状态判断。
 */
@Component
export struct ValuePane {
  @StorageLink(FONT_SCALE_KEY) private fontScale: number = 1.0;
  @Prop @Watch('onKeyChange') keyName: string = '';
  @Prop keyType: string = '';
  /** 探测出的逻辑类型：作为 keyType 后面的小徽章，不替换底层类型标签。 */
  @Prop detectedType: string = '';
  @Prop ttlText: string = '';
  @Prop connected: boolean = false;
  @Prop demo: boolean = false;
  @Prop readOnly: boolean = false;
  @Prop meta: KeyMeta = new KeyMeta();
  @Prop valueView: ValueView = ValueView.empty('');
  @Prop formatState: FormatState = new FormatState();
  @Prop status: string = '';
  @Prop editing: boolean = false;
  @Prop editField: string = '';
  @Prop editValue: string = '';
  @Prop monoSize: number = 11.5;
  @Prop timeMode: string = TIME_RELATIVE;
  @Prop binaryDisplay: string = 'hex';
  @Prop nowMs: number = 0;
  @Prop valuePage: PageRequest = PageRequest.first(100);
  @Prop editKind: string = '';
  @Prop editIndex: number = -1;
  @Prop editRowId: string = '';
  /** 自动刷新：来自外壳的设置镜像，本组件只展示与收集改档动作。 */
  @Prop refreshSeconds: number = 0;
  @Prop refreshLeft: number = 0;
  @Prop refreshPaused: boolean = false;
  /** 自动刷新到点由外壳递增，值页只把它翻成一次整圈动画，不自己计时。 */
  @Prop @Watch('onRefreshPulse') refreshPulse: number = 0;
  @State private searchText: string = '';
  @State private sortBy: string = '';
  @State private sortDesc: boolean = false;
  /** 单元格值查看浮层：hash 字段值 / list 元素 / stream 字段共用，完全本地不碰连接。 */
  @State private cellOpen: boolean = false;
  @State private cellTitle: string = '';
  @State private cellRaw: string = '';
  @State private cellFormat: FormatState = new FormatState();
  /** 后台对该值的编码/类型初判，打开时算一次，只做角标不参与展示决策。 */
  @State private cellProfile: ValueProfile = new ValueProfile();
  /** JSON 树折叠路径。用数组而不是 Set：@State 对数组重新赋值一定能触发刷新。 */
  @State private cellFolded: string[] = [];
  /** 整键值页 JSON 树的折叠路径，与单元格浮层各自独立。 */
  @State private formatFolded: string[] = [];
  @State private refreshMenuOpen: boolean = false;
  @State private refreshCustomOpen: boolean = false;
  @State private refreshCustomText: string = '';
  @State private refreshCustomHint: string = '';
  /** 旋转角度累加，避免 360 → 0 时反向倒转；每拍加一整圈。 */
  @State private refreshSpinAngle: number = 0;
  /** 当前按压中的复制入口 id；同一时刻只有一个，用来做高光+阴影反馈。 */
  @State private copyPressed: string = '';
  /** 松手后短暂保留高光，否则 90ms 动画还没起来就没了；离开页面时清理。 */
  private copyPressTimer: number = -1;

  onSwitchView: (id: string) => void = () => {
  };
  onSelectLayer: (layer: number) => void = () => {
  };
  onRemember: (scope: string) => void = () => {
  };
  onLoadMore: () => void = () => {
  };
  onLoadAll: () => void = () => {
  };
  onRefresh: () => void = () => {
  };
  onSetRefresh: (seconds: number) => void = () => {
  };
  onDeleteKey: () => void = () => {
  };
  onBeginEdit: (field: string, value: string) => void = () => {
  };
  onEditValueChange: (value: string) => void = () => {
  };
  onCommitEdit: () => void = () => {
  };
  onCancelEdit: () => void = () => {
  };
  onValueQuery: (match: string) => void = () => {
  };
  onValuePage: (offset: number) => void = () => {
  };
  onBeginOp: (kind: string, field: string, value: string, index: number, rowId: string) => void = () => {
  };
  onEditFieldChange: (value: string) => void = () => {
  };
  /** 单元格浮层开合通知外壳收走 dock：浮层是模态的，不该被导航胶囊压住。 */
  onInspectorChange: (open: boolean) => void = () => {
  };

  private refreshButtonText(): string {
    return countdownText(this.refreshSeconds, this.refreshLeft, this.refreshPaused);
  }

  /** 倒计时归零时外壳推一次 pulse；左侧图标转一圈，作为"正在刷新"的即时反馈。 */
  onRefreshPulse(): void {
    this.refreshSpinAngle = this.refreshSpinAngle + 360;
  }

  /** 换键后整键树是新解析结果，旧的折叠路径不再对应同一棵结构，清空。 */
  onKeyChange(): void {
    this.formatFolded = [];
  }

  private refreshMenuTitle(): string {
    if (this.refreshSeconds <= 0) {
      return '自动刷新（当前关闭）';
    }
    if (this.refreshPaused) {
      return '自动刷新（已暂停 ' + refreshLabel(this.refreshSeconds) + '）';
    }
    return '自动刷新（倒计时 ' + this.refreshLeft.toString() + 's）';
  }

  private chooseRefresh(seconds: number): void {
    this.refreshMenuOpen = false;
    this.refreshCustomOpen = false;
    this.refreshCustomHint = '';
    this.onSetRefresh(seconds);
  }

  private commitCustomRefresh(): void {
    const seconds: number = parseRefreshSeconds(this.refreshCustomText);
    if (this.refreshCustomText.trim().length === 0 || seconds <= 0 ||
      this.refreshCustomText.trim() !== seconds.toString()) {
      this.refreshCustomHint = '请输入 1–' + REFRESH_MAX_SECONDS.toString() + ' 的整数秒';
      return;
    }
    this.chooseRefresh(seconds);
  }

  /** 操作能力按当前实际键类型算；视图切换只改呈现，不该改写命令的类型。 */
  private actionType(): string {
    return this.keyType.length > 0 ? this.keyType : this.valueView.type;
  }

  private firstColumnWidth(): number {
    return this.valueView.type === 'list' ? 44 : 96;
  }

  private displayRows(): ValueRow[] {
    return this.sortBy.length > 0
      ? sortValueRows(this.valueView.rows, this.sortBy, this.sortDesc)
      : this.valueView.rows;
  }

  /** 整张表都没有可写行时不渲染「操作」列，免得 bitmap / hll 空占 44vp。 */
  private hasRowOps(): boolean {
    if (this.readOnly) {
      return false;
    }
    const rows: ValueRow[] = this.displayRows();
    for (let i: number = 0; i < rows.length; i++) {
      if (canEditRow(this.valueView.type, rows[i]) || canRemoveRow(this.valueView.type, rows[i])) {
        return true;
      }
    }
    return false;
  }

  private sortLabel(): string {
    if (this.sortBy === 'field') {
      return '按字段';
    }
    if (this.sortBy === 'value') {
      return '按值';
    }
    if (this.sortBy === 'index') {
      return '按索引';
    }
    return '排序';
  }

  private cycleSort(): void {
    if (this.valueView.type === 'list') {
      this.sortBy = this.sortBy === 'index' ? 'value' : 'index';
    } else {
      this.sortBy = this.sortBy === 'field' ? 'value' : 'field';
    }
  }

  /** 复制并给明确结果反馈：没 toast 的复制等于没告诉用户成没成。 */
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

  aboutToDisappear(): void {
    if (this.copyPressTimer >= 0) {
      clearTimeout(this.copyPressTimer);
      this.copyPressTimer = -1;
    }
  }

  private copyShadow(id: string): ShadowOptions {
    return this.copyPressed === id
      ? { radius: 8, color: $r('app.color.glass_shadow'), offsetX: 0, offsetY: 2 }
      : { radius: 0, color: Color.Transparent, offsetX: 0, offsetY: 0 };
  }

  /** 打开单元格查看浮层：值已在内存里，纯本地渲染，不发命令。 */
  private openCellValue(title: string, raw: string): void {
    this.cellTitle = title;
    this.cellRaw = raw;
    this.cellProfile = profileValue(raw);
    this.cellFormat = renderCellValue(raw, '', -1);
    this.cellOpen = true;
    this.onInspectorChange(true);
  }

  /** 类型角标颜色：按初判类别取色，与键类型色板同色系。 */
  private profileChipColor(): string {
    if (this.cellProfile.typeKind === 'structured') {
      return '#0284C7';
    }
    if (this.cellProfile.typeKind === 'encoded') {
      return '#7C3AED';
    }
    if (this.cellProfile.typeKind === 'binary') {
      return '#15803D';
    }
    return '#667085';
  }

  private switchCellFormat(id: string): void {
    this.cellFolded = [];
    this.cellFormat = renderCellValue(this.cellRaw, id, this.cellFormat.layer);
  }

  private selectCellLayer(layer: number): void {
    this.cellFolded = [];
    this.cellFormat = renderCellValue(this.cellRaw, '', layer);
  }

  private isCellFolded(path: string): boolean {
    return this.cellFolded.indexOf(path) >= 0;
  }

  private toggleCellFold(path: string): void {
    if (this.isCellFolded(path)) {
      this.cellFolded = this.cellFolded.filter((item: string) => item !== path);
    } else {
      this.cellFolded = this.cellFolded.concat([path]);
    }
  }

  /** 折叠节点的子孙行不渲染；行号保持完整，和展开时一致。 */
  private cellVisibleLines(): RichLine[] {
    return this.cellFormat.lines.filter((line: RichLine) => {
      for (let i: number = 0; i < line.parents.length; i++) {
        if (this.isCellFolded(line.parents[i])) {
          return false;
        }
      }
      return true;
    });
  }

  /** 整键 JSON 树：折叠路径与可见行，和单元格浮层同逻辑。 */
  private isFormatFolded(path: string): boolean {
    return this.formatFolded.indexOf(path) >= 0;
  }

  private toggleFormatFold(path: string): void {
    if (this.isFormatFolded(path)) {
      this.formatFolded = this.formatFolded.filter((item: string) => item !== path);
    } else {
      this.formatFolded = this.formatFolded.concat([path]);
    }
  }

  private formatVisibleLines(): RichLine[] {
    return this.formatState.lines.filter((line: RichLine) => {
      for (let i: number = 0; i < line.parents.length; i++) {
        if (this.isFormatFolded(line.parents[i])) {
          return false;
        }
      }
      return true;
    });
  }

  /** 语义色走主题 token：浅色深字、深色亮字，跟着系统深浅色自动切。 */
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

  /** JSON 表格里按值类型分色：字符串/数字/布尔/null/对象/数组一眼可分。 */
  private rowKindColor(kind: string): Resource {
    if (kind === 'object') {
      return $r('app.color.code_brace');
    }
    if (kind === 'array') {
      return $r('app.color.code_index');
    }
    if (kind === 'string') {
      return $r('app.color.code_string');
    }
    if (kind === 'number') {
      return $r('app.color.code_number');
    }
    if (kind === 'boolean') {
      return $r('app.color.code_bool');
    }
    if (kind === 'null') {
      return $r('app.color.code_null');
    }
    if (kind === 'note') {
      return $r('app.color.code_comment');
    }
    return $r('app.color.code_text');
  }

  /** 复制图标：按下时高光 + 阴影 + 轻微缩放，松手恢复，结果由 toast 兜底。 */
  @Builder
  copyIcon(id: string, text: string) {
    SymbolGlyph($r('sys.symbol.doc_text_on_doc_text'))
      .fontSize(scaledFont(13, this.fontScale))
      .fontColor([this.copyPressed === id
        ? $r('app.color.accent') : $r('app.color.text_secondary')])
      .padding(3)
      .borderRadius(6)
      .backgroundColor(this.copyPressed === id
        ? $r('app.color.accent_soft') : Color.Transparent)
      .shadow(this.copyShadow(id))
      .scale({ x: this.copyPressed === id ? 0.92 : 1, y: this.copyPressed === id ? 0.92 : 1 })
      .animation({ duration: 90, curve: Curve.EaseInOut })
      .accessibilityText('复制值')
      .onTouch((event: TouchEvent) => {
        if (event.type === TouchType.Down) {
          this.beginCopyPress(id);
        } else if (event.type === TouchType.Up || event.type === TouchType.Cancel) {
          this.endCopyPress();
        }
      })
      .onClick(() => this.copyText(text, '值'))
  }

  /** 浮层里的「复制内容 / 复制文本」同样要有按压态和结果提示。 */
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

  /** 富文本行：行号 + 折叠箭头 + 语义分色片段。 */
  @Builder
  cellRichContent() {
    Column({ space: 0 }) {
      ForEach(this.cellVisibleLines(), (line: RichLine) => {
        Row({ space: 6 }) {
          Text(line.no.toString())
            .fontSize(scaledFont(9, this.fontScale))
            .fontFamily('HarmonyOS Sans Mono')
            .fontColor($r('app.color.code_comment'))
            .width(26)
            .textAlign(TextAlign.End)
          Text(line.collapsible ? (this.isCellFolded(line.path) ? '▸' : '▾') : ' ')
            .fontSize(scaledFont(10, this.fontScale))
            .fontColor($r('app.color.code_brace'))
            .width(10)
            .textAlign(TextAlign.Center)
            .onClick(() => {
              if (line.collapsible) {
                this.toggleCellFold(line.path);
              }
            })
          Text() {
            ForEach(line.segments, (segment: RichSegment, index: number) => {
              Span(segment.text)
                .fontSize(scaledFont(this.monoSize, this.fontScale))
                .fontColor(this.segmentColor(segment.role))
            }, (segment: RichSegment, index: number) => 'seg-' + this.cellFormat.format + '-' +
              this.cellFormat.layer.toString() + '-' + line.no.toString() + '-' + index.toString())
          }
          .fontFamily('HarmonyOS Sans Mono')
          .layoutWeight(1)
          .copyOption(CopyOptions.LocalDevice)
          if (line.collapsible && this.isCellFolded(line.path)) {
            Text('// ' + line.foldedCount.toString() + ' items')
              .fontSize(scaledFont(9, this.fontScale))
              .fontColor($r('app.color.code_comment'))
          }
        }
        .width('100%')
        .padding({ top: 1, bottom: 1 })
        .alignItems(VerticalAlign.Top)
      }, (line: RichLine) => 'rich-' + this.cellFormat.format + '-' +
        this.cellFormat.layer.toString() + '-' + line.no.toString())
    }
    .width('100%')
    .padding({ left: 8, right: 8, top: 8, bottom: 8 })
    .backgroundColor($r('app.color.bg_code'))
    .border({ width: 1, color: $r('app.color.border_default') })
    .borderRadius(6)
  }

  /**
   * 整键值页的富文本树，与 cellRichContent 同款：行号 + 折叠箭头 + 语义分色。
   * 区别只在数据源——这里读 formatState.lines / formatFolded，浮层那套读 cellFormat。
   */
  @Builder
  formatRichContent() {
    Column({ space: 0 }) {
      ForEach(this.formatVisibleLines(), (line: RichLine) => {
        Row({ space: 6 }) {
          Text(line.no.toString())
            .fontSize(scaledFont(9, this.fontScale))
            .fontFamily('HarmonyOS Sans Mono')
            .fontColor($r('app.color.code_comment'))
            .width(26)
            .textAlign(TextAlign.End)
          Text(line.collapsible ? (this.isFormatFolded(line.path) ? '▸' : '▾') : ' ')
            .fontSize(scaledFont(10, this.fontScale))
            .fontColor($r('app.color.code_brace'))
            .width(10)
            .textAlign(TextAlign.Center)
            .onClick(() => {
              if (line.collapsible) {
                this.toggleFormatFold(line.path);
              }
            })
          Text() {
            ForEach(line.segments, (segment: RichSegment, index: number) => {
              Span(segment.text)
                .fontSize(scaledFont(this.monoSize, this.fontScale))
                .fontColor(this.segmentColor(segment.role))
            }, (segment: RichSegment, index: number) => 'fseg-' + this.formatState.format + '-' +
              this.formatState.layer.toString() + '-' + line.no.toString() + '-' + index.toString())
          }
          .fontFamily('HarmonyOS Sans Mono')
          .layoutWeight(1)
          .copyOption(CopyOptions.LocalDevice)
          if (line.collapsible && this.isFormatFolded(line.path)) {
            Text('// ' + line.foldedCount.toString() + ' items')
              .fontSize(scaledFont(9, this.fontScale))
              .fontColor($r('app.color.code_comment'))
          }
        }
        .width('100%')
        .padding({ top: 1, bottom: 1 })
        .alignItems(VerticalAlign.Top)
      }, (line: RichLine) => 'frich-' + this.formatState.format + '-' +
        this.formatState.layer.toString() + '-' + line.no.toString())
    }
    .width('100%')
    .padding({ left: 8, right: 8, top: 8, bottom: 8 })
    .backgroundColor($r('app.color.bg_code'))
    .border({ width: 1, color: $r('app.color.border_default') })
    .borderRadius(6)
  }

  /**
   * 单元格值查看浮层：仿 DBX「查看成员」面板的居中卡片。
   *
   * 三处按用户反馈调整：
   * 1) 顶部不再有孤立的「原值 / 文本」链路文字，链路只在多层解码时以 chips 出现；
   * 2) 复制入口贴在内容容器下方，不再钉在全屏底部，卡片高度随内容自适应；
   * 3) 值内容有独立边框与背景，一眼能看出这是值的容器。
   * 后台初判的编码/类型两枚色块放在标题里字段名的后面。
   */
  @Builder
  cellInspector() {
    Column() {
      Row({ space: 6 }) {
        Text(this.cellTitle)
          .fontSize(scaledFont(12, this.fontScale))
          .fontFamily('HarmonyOS Sans Mono')
          .fontWeight(FontWeight.Medium)
          .fontColor($r('app.color.text_primary'))
          .maxLines(1)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
          .layoutWeight(1)
        // 后台初判：编码 + 类型，两枚小色块，只做提示不参与展示决策。
        Text(this.cellProfile.encoding)
          .fontSize(scaledFont(8, this.fontScale))
          .fontColor($r('app.color.accent'))
          .padding({ left: 5, right: 5, top: 2, bottom: 2 })
          .borderRadius(4)
          .backgroundColor($r('app.color.accent_soft'))
          .accessibilityText('编码 ' + this.cellProfile.encoding)
        Text(this.cellProfile.type)
          .fontSize(scaledFont(8, this.fontScale))
          .fontColor(this.profileChipColor())
          .padding({ left: 5, right: 5, top: 2, bottom: 2 })
          .borderRadius(4)
          .backgroundColor($r('app.color.bg_surface_tertiary'))
          .accessibilityText('类型 ' + this.cellProfile.type)
        Text('✕')
          .fontSize(scaledFont(14, this.fontScale))
          .fontColor($r('app.color.text_secondary'))
          .padding({ left: 6, right: 2 })
          .onClick(() => {
            this.cellOpen = false;
            this.onInspectorChange(false);
          })
      }
      .width('100%')
      .height(44)
      .padding({ left: 12, right: 8 })
      .border({ width: { bottom: 1 }, color: $r('app.color.border_default') })

      // 卡片高度随内容自适应；只有内容超过 72% 视口时才滚动，短值不留大空白。
      Scroll() {
        Column({ space: 10 }) {
          // 解码链路：仅在真的解出多层时出现，单层值不再显示孤立的「文本」。
          if (this.cellFormat.steps.length > 1) {
            Row({ space: 6 }) {
              ForEach(this.cellFormat.steps, (step: ChainStep, index: number) => {
                Text(step.label)
                  .fontSize(scaledFont(10, this.fontScale))
                  .fontColor(index === this.cellFormat.layer
                    ? $r('app.color.accent') : $r('app.color.text_secondary'))
                  .padding({ left: 7, right: 7, top: 4, bottom: 4 })
                  .borderRadius(5)
                  .backgroundColor(index === this.cellFormat.layer
                    ? $r('app.color.accent_soft') : $r('app.color.bg_code'))
                  .onClick(() => this.selectCellLayer(index))
              }, (step: ChainStep, index: number) => 'cell-layer-' + index.toString())
            }
            .width('100%')
          }
          // 固定视图栏：后台初判只上角标，默认仍展示原始文本，切哪种由用户决定。
          Row({ space: 6 }) {
            ForEach(CELL_VIEWS, (id: string) => {
              Text(cellViewLabel(id))
                .fontSize(scaledFont(10, this.fontScale))
                .fontColor(id === this.cellFormat.format
                  ? $r('app.color.accent') : $r('app.color.text_secondary'))
                .padding({ left: 7, right: 7, top: 4, bottom: 4 })
                .borderRadius(5)
                .backgroundColor(id === this.cellFormat.format
                  ? $r('app.color.accent_soft') : $r('app.color.bg_code'))
                .onClick(() => this.switchCellFormat(id))
            }, (id: string) => 'cell-view-' + id)
          }
          .width('100%')

          if (this.cellFormat.note.length > 0) {
            Text(this.cellFormat.note)
              .fontSize(scaledFont(10, this.fontScale))
              .fontColor($r('app.color.text_tertiary'))
              .lineHeight(14)
              .width('100%')
          }
          // 值内容容器：独立边框 + 背景，与视图栏、复制区分开。
          Column() {
            if (this.cellFormat.lines.length > 0) {
              this.cellRichContent()
            } else {
              Text(this.cellFormat.text)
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

          // 复制贴在内容下方，随卡片一起滚动；不再占用全屏底栏。
          Row({ space: 10 }) {
            this.copyLink('cell-copy-render',
              this.cellFormat.text.length > 0 ? this.cellFormat.text : this.cellRaw,
              '复制内容', '内容', true)
            this.copyLink('cell-copy-raw', this.cellRaw, '复制文本', '文本', false)
          }
          .width('100%')
          .padding({ top: 2 })
        }
        .width('100%')
        .padding({ left: 12, right: 12, top: 10, bottom: 12 })
        .alignItems(HorizontalAlign.Start)
      }
      .constraintSize({ maxHeight: '72%' })
      .width('100%')
      .scrollBar(BarState.Auto)
    }
    .width('92%')
    .constraintSize({ maxHeight: '84%' })
    .backgroundColor($r('app.color.bg_surface'))
    .border({ width: 1, color: $r('app.color.border_strong') })
    .borderRadius(12)
    .shadow({ radius: 20, color: '#33000000', offsetX: 0, offsetY: 8 })
  }

  private sizeText(): string {
    if (this.meta.size < 0) {
      return '体积 未知';
    }
    const unit: string = this.meta.sizeKind === SIZE_BYTES
      ? formatBytes(this.meta.size)
      : this.meta.sizeKind === SIZE_COUNT ? this.meta.size.toString() + ' 项' : '未知';
    return '体积 ' + unit;
  }

  @Builder
  viewSwitcher() {
    Column({ space: 6 }) {
      if (this.formatState.steps.length > 0) {
        // 单段文本没有「解码链」：steps[0] 就是原值。此前把 chainText「文本」
        // 和候选胶囊「文本」同时画出来，等于让用户看两遍同一个词。
        if (this.formatState.steps.length > 1 && this.formatState.chainText.length > 0) {
          Text(this.formatState.chainText)
            .fontSize(scaledFont(10, this.fontScale))
            .fontColor($r('app.color.text_tertiary'))
            .maxLines(2)
          Row({ space: 6 }) {
            ForEach(this.formatState.steps, (step: ChainStep, index: number) => {
              Text(step.label)
                .fontSize(scaledFont(10, this.fontScale))
                .fontColor(index === this.formatState.layer
                  ? $r('app.color.accent') : $r('app.color.text_secondary'))
                .padding({ left: 6, right: 6, top: 3, bottom: 3 })
                .borderRadius(4)
                .backgroundColor(index === this.formatState.layer
                  ? $r('app.color.accent_soft') : $r('app.color.bg_code'))
                .onClick(() => this.onSelectLayer(index))
            }, (step: ChainStep, index: number) => 'layer-' + index.toString())
          }
          .width('100%')
        }
        Row({ space: 6 }) {
          // 展示顺序文本优先（viewCandidates），判定仍看 candidates：
          // 「判定为 JSON」不因文本排在前面而退化。
          ForEach(this.formatState.viewCandidates.length > 0
            ? this.formatState.viewCandidates : this.formatState.candidates, (candidate: Candidate) => {
            Text(candidate.label)
              .fontSize(scaledFont(10, this.fontScale))
              .fontColor(candidate.id === this.formatState.format
                ? $r('app.color.accent') : $r('app.color.text_secondary'))
              .padding({ left: 6, right: 6, top: 3, bottom: 3 })
              .borderRadius(4)
              .backgroundColor(candidate.id === this.formatState.format
                ? $r('app.color.accent_soft') : $r('app.color.bg_code'))
              .onClick(() => this.onSwitchView(candidate.id))
          }, (candidate: Candidate) => 'fmt-' + candidate.id)
        }
        .width('100%')
      } else {
        Row({ space: 6 }) {
          ForEach(VIEW_TYPES, (id: string) => {
            Text(id)
              .fontSize(scaledFont(10, this.fontScale))
              .fontColor(id === this.valueView.type
                ? $r('app.color.accent') : $r('app.color.text_secondary'))
              .padding({ left: 6, right: 6, top: 3, bottom: 3 })
              .borderRadius(4)
              .backgroundColor(id === this.valueView.type
                ? $r('app.color.accent_soft') : $r('app.color.bg_code'))
              .onClick(() => this.onSwitchView(id))
          }, (id: string) => 'view-' + id)
        }
        .width('100%')
      }
    }
    .width('100%')
    .alignItems(HorizontalAlign.Start)
  }

  @Builder
  formatContent() {
    Column({ space: 8 }) {
      // 提示与「加载全部」放在正文之前：460 KB 的值正文有几千行，
      // 提示跟在后面等于藏起来了，用户会以为看到的就是全部内容。
      if (this.formatState.note.length > 0) {
        Text(this.formatState.note)
          .fontSize(scaledFont(10, this.fontScale))
          .fontColor($r('app.color.text_tertiary'))
          .lineHeight(14)
          .width('100%')
      }
      if (this.formatState.hardBlocked) {
        Text('超过安全上限，只能分段查看')
          .fontSize(scaledFont(10, this.fontScale))
          .fontColor($r('app.color.danger'))
          .width('100%')
      }
      if (this.formatState.canLoadAll) {
        Text('加载全部')
          .fontSize(scaledFont(10.5, this.fontScale))
          .fontColor($r('app.color.accent'))
          .onClick(() => this.onLoadAll())
      }
      if (this.formatState.lines.length > 0) {
        // JSON 走与 hash 单元格一致的富文本树：行号 + 折叠箭头 + 语义分色，
        // 而不是「字段/值」两列表格。整键与单元格共用 jsonRichLines / segmentColor。
        this.formatRichContent()
      } else if (this.formatState.rows.length > 0) {
        // JWT 这类没有富文本行的结构化视图仍走表格：列头 + 行分隔线 + 首列强调色。
        Row({ space: 8 }) {
          Text('字段')
            .fontSize(scaledFont(10, this.fontScale))
            .fontWeight(FontWeight.Medium)
            .fontColor($r('app.color.text_secondary'))
            .width(96)
          Text('值')
            .fontSize(scaledFont(10, this.fontScale))
            .fontWeight(FontWeight.Medium)
            .fontColor($r('app.color.text_secondary'))
            .layoutWeight(1)
        }
        .width('100%')
        .height(26)
        .padding({ left: 6, right: 6 })
        .backgroundColor($r('app.color.bg_code'))
        ForEach(this.formatState.rows, (row: FormatRow) => {
          Row({ space: 8 }) {
            Text(row.label)
              .fontSize(scaledFont(this.monoSize - 1, this.fontScale))
              .fontFamily('HarmonyOS Sans Mono')
              .fontColor($r('app.color.accent'))
              .padding({ left: row.depth * 8 })
              .width(96)
              .maxLines(1)
              .textOverflow({ overflow: TextOverflow.Ellipsis })
            Text(row.value)
              .fontSize(scaledFont(this.monoSize, this.fontScale))
              .fontFamily('HarmonyOS Sans Mono')
              .fontColor(this.rowKindColor(row.kind))
              .layoutWeight(1)
              .copyOption(CopyOptions.LocalDevice)
          }
          .width('100%')
          .padding({ left: 6, right: 6, top: 4, bottom: 4 })
          .border({ width: { bottom: 1 }, color: $r('app.color.border_default') })
        }, (row: FormatRow) => 'frow-' + row.id)
      } else {
        Text(this.binaryDisplay === 'printable' && this.formatState.format === 'hex'
          ? printableDump(this.currentLayerBytes(), 65536) : this.formatState.text)
          .fontSize(scaledFont(this.monoSize, this.fontScale))
          .fontFamily('HarmonyOS Sans Mono')
          .fontColor($r('app.color.text_primary'))
          .width('100%')
          .copyOption(CopyOptions.LocalDevice)
      }
    }
    .width('100%')
    .alignItems(HorizontalAlign.Start)
  }

  private currentLayerBytes(): Uint8Array {
    const layer: number = this.formatState.layer < 0 ? 0 : this.formatState.layer;
    if (layer >= this.formatState.steps.length) {
      return new Uint8Array(0);
    }
    return this.formatState.steps[layer].bytes;
  }

  @Builder
  valueTable() {
    Column({ space: 0 }) {
      if (this.valueView.type === 'hash' || this.valueView.type === 'list') {
        Row({ space: 8 }) {
          TextInput({
            placeholder: this.valueView.type === 'hash' ? '搜索字段名（* ? 通配）' : '搜索元素（* ? 通配）',
            text: this.searchText
          })
            .fontSize(scaledFont(10, this.fontScale))
            .placeholderFont({ size: 10, weight: FontWeight.Normal })
            .placeholderColor($r('app.color.text_tertiary'))
            .height(28)
            .width(160)
            .onChange((v: string) => {
              this.searchText = v;
              this.onValueQuery(v);
            })
          Text(this.sortLabel())
            .fontSize(scaledFont(10.5, this.fontScale))
            .fontColor($r('app.color.accent'))
            .onClick(() => this.cycleSort())
          Text(this.sortDesc ? '↓' : '↑')
            .fontSize(scaledFont(11, this.fontScale))
            .fontColor($r('app.color.accent'))
            .onClick(() => {
              this.sortDesc = !this.sortDesc;
            })
          if (!this.readOnly && canAdd(this.valueView.type)) {
            SymbolGlyph($r('sys.symbol.plus'))
              .fontSize(scaledFont(13, this.fontScale))
              .fontColor([$r('app.color.accent')])
              .accessibilityText('新增 ' + addLabel(this.valueView.type))
              .onClick(() => this.onBeginOp(W_ADD, '', '', -1, ''))
          }
        }
        .width('100%')
        .padding({ bottom: 6 })
      }
      Row({ space: 8 }) {
        ForEach(this.valueView.columns, (col: string, index: number) => {
          Text(col)
            .fontSize(scaledFont(10, this.fontScale))
            .fontWeight(FontWeight.Medium)
            .fontColor($r('app.color.text_secondary'))
            .width(index === 0 ? this.firstColumnWidth() : 0)
            .layoutWeight(index === 0 ? 0 : 1)
            .maxLines(1)
        }, (col: string, index: number) => 'head-' + index.toString())
        if (this.hasRowOps()) {
          Text('操作')
            .fontSize(scaledFont(10, this.fontScale))
            .fontColor($r('app.color.text_tertiary'))
            .width(44)
        }
      }
      .width('100%')
      .height(26)
      .padding({ left: 6, right: 6 })
      .backgroundColor($r('app.color.bg_code'))
        ForEach(this.displayRows(), (row: ValueRow) => {
        Row({ space: 8 }) {
          ForEach(row.cells, (cell: string, index: number) => {
            Row({ space: 3 }) {
              Text(cellHasStructure(cell) ? cellSummary(cell) : cell)
                .fontSize(scaledFont(this.monoSize, this.fontScale))
                .fontFamily('HarmonyOS Sans Mono')
                .fontColor(index === 0
                  ? $r('app.color.accent') : $r('app.color.text_primary'))
                .maxLines(1)
                .textOverflow({ overflow: TextOverflow.Ellipsis })
                .layoutWeight(1)
              // 结构化值给「查看」入口：JSON 树 / 解码链 / 格式切换都在浮层里。
              // zset 的分值列是固定浮点数字，不摆眼睛；成员列才可能有结构。
              if (canInspectCell(this.valueView.type, index, cell)) {
                SymbolGlyph($r('sys.symbol.eye'))
                  .fontSize(scaledFont(11, this.fontScale))
                  .fontColor([$r('app.color.accent')])
                  .accessibilityText('查看')
                  .onClick(() => this.openCellValue(
                    (this.valueView.columns[index] || '值') + ' · ' + row.id, cell))
              }
            }
            .width(index === 0 ? this.firstColumnWidth() : 0)
            .layoutWeight(index === 0 ? 0 : 1)
          }, (cell: string, index: number) => row.id + '-' + index.toString())
          if (!this.readOnly &&
            (canEditRow(this.valueView.type, row) || canRemoveRow(this.valueView.type, row))) {
            Row({ space: 6 }) {
              if (canEditRow(this.valueView.type, row)) {
                SymbolGlyph($r('sys.symbol.pencil_line'))
                  .fontSize(scaledFont(11, this.fontScale))
                  .fontColor([$r('app.color.accent')])
                  .accessibilityText('修改')
                  .onClick(() => this.onBeginOp(W_UPDATE, row.id,
                    rowEditValue(this.valueView.type, row), rowIndex(row.id), row.id))
              }
              if (canRemoveRow(this.valueView.type, row)) {
                SymbolGlyph($r('sys.symbol.trash'))
                  .fontSize(scaledFont(11, this.fontScale))
                  .fontColor([$r('app.color.danger')])
                  .accessibilityText('删除')
                  .onClick(() => this.onBeginOp(W_REMOVE, row.id,
                    rowRemoveValue(this.valueView.type, row), rowIndex(row.id), row.id))
              }
            }
            .width(44)
          }
        }
        .width('100%')
        .padding({ left: 6, right: 6, top: 4, bottom: 4 })
        .border({ width: { bottom: 1 }, color: $r('app.color.border_default') })
      }, (row: ValueRow) => row.id)
      if (this.valueView.type === 'list') {
        Row({ space: 12 }) {
          SymbolGlyph($r('sys.symbol.chevron_left'))
            .fontSize(scaledFont(12, this.fontScale))
            .fontColor([this.valuePage.offset > 0
              ? $r('app.color.accent') : $r('app.color.text_tertiary')])
            .accessibilityText('上一页')
            .onClick(() => {
              if (this.valuePage.offset > 0) {
                this.onValuePage(this.valuePage.offset - this.valuePage.limit);
              }
            })
          Text('第 ' + (Math.floor(this.valuePage.offset / this.valuePage.limit) + 1).toString() + ' 页')
            .fontSize(scaledFont(10, this.fontScale))
            .fontColor($r('app.color.text_secondary'))
          if (this.valueView.hasMore) {
            SymbolGlyph($r('sys.symbol.chevron_right'))
              .fontSize(scaledFont(12, this.fontScale))
              .fontColor([$r('app.color.accent')])
              .accessibilityText('下一页')
              .onClick(() => this.onValuePage(this.valuePage.offset + this.valuePage.limit))
          }
        }
        .width('100%')
        .padding({ top: 8 })
      }
    }
    .width('100%')
  }

  @Builder
  valueContent() {
    Column({ space: 6 }) {
      // 说明文案放在正文之前：460 KB 的字符串只显示前 64 KB，提示跟在正文后面时
      // 用户要先滑过几百行才会看到，等于没提示。
      if (this.valueView.note.length > 0 &&
        (this.valueView.rows.length > 0 || this.valueView.text.length > 0)) {
        Text(this.valueView.note)
          .fontSize(scaledFont(10, this.fontScale))
          .fontColor($r('app.color.text_tertiary'))
          .lineHeight(14)
      }
      if (this.valueView.rows.length > 0) {
        this.valueTable()
      } else if (this.valueView.text.length > 0) {
        Text(this.valueView.text)
          .fontSize(scaledFont(this.monoSize, this.fontScale))
          .fontFamily('HarmonyOS Sans Mono')
          .fontColor($r('app.color.text_primary'))
          .copyOption(CopyOptions.LocalDevice)
          .width('100%')
      } else {
        Text(this.valueView.note.length > 0 ? this.valueView.note : '该类型暂无内容视图')
          .fontSize(scaledFont(11, this.fontScale))
          .fontColor($r('app.color.text_tertiary'))
      }
      // 只在「按行渲染」的类型上计项数：string/json 的 total 是字节数，
      // 写成「共 471171 项」既不对也没意义，它们的量级已经由标题里的「体积」给出。
      if (this.valueView.total >= 0 && this.valueView.rows.length > 0) {
        Text('共 ' + this.valueView.total.toString() + ' 项')
          .fontSize(scaledFont(10, this.fontScale))
          .fontColor($r('app.color.text_tertiary'))
      }
      if (this.valueView.hasMore) {
        Text('加载更多')
          .fontSize(scaledFont(10.5, this.fontScale))
          .fontColor($r('app.color.accent'))
          .onClick(() => this.onLoadMore())
      }
    }
    .width('100%')
    .alignItems(HorizontalAlign.Start)
  }

  @Builder
  editArea() {
    Column({ space: 8 }) {
      if (this.readOnly) {
        Text('只读模式：新增、编辑、删除入口已禁用')
          .fontSize(scaledFont(10, this.fontScale))
          .fontColor($r('app.color.text_tertiary'))
      } else if (this.editing) {
        Text(this.editKind === W_ADD ? '新增'
          : this.editKind === W_REMOVE ? '删除 ' + this.editField
            : '编辑 ' + this.editField)
          .fontSize(scaledFont(10.5, this.fontScale))
          .fontColor($r('app.color.text_secondary'))
        if (this.editKind === W_ADD &&
          (this.valueView.type === 'hash' || this.valueView.type === 'stream')) {
          TextInput({
            placeholder: this.valueView.type === 'hash' ? '字段名' : '消息字段名',
            text: this.editField
          })
            .fontSize(scaledFont(this.monoSize, this.fontScale))
            .placeholderFont({ size: this.monoSize, weight: FontWeight.Normal })
            .placeholderColor($r('app.color.text_tertiary'))
            .fontColor($r('app.color.text_primary'))
            .backgroundColor($r('app.color.bg_code'))
            .width('100%')
            .onChange((value: string) => this.onEditFieldChange(value))
        }
        if (this.editKind === W_REMOVE) {
          Text('将删除：' + this.editValue)
            .fontSize(scaledFont(this.monoSize, this.fontScale))
            .fontFamily('HarmonyOS Sans Mono')
            .fontColor($r('app.color.text_primary'))
            .maxLines(2)
            .width('100%')
        } else {
          if (isScoreEdit(this.valueView.type, this.editKind)) {
            Text('分值')
              .fontSize(scaledFont(10, this.fontScale))
              .fontColor($r('app.color.text_tertiary'))
          }
          TextInput({ text: this.editValue })
            .fontSize(scaledFont(this.monoSize, this.fontScale))
            .fontFamily('HarmonyOS Sans Mono')
            .fontColor($r('app.color.text_primary'))
            .backgroundColor($r('app.color.bg_code'))
            .width('100%')
            .onChange((value: string) => this.onEditValueChange(value))
        }
        Row({ space: 12 }) {
          Row({ space: 4 }) {
            SymbolGlyph($r('sys.symbol.xmark'))
              .fontSize(scaledFont(12, this.fontScale))
              .fontColor([$r('app.color.text_secondary')])
            Text('取消')
              .fontSize(scaledFont(11, this.fontScale))
              .fontColor($r('app.color.text_secondary'))
          }
          .onClick(() => this.onCancelEdit())
          Row({ space: 4 }) {
            SymbolGlyph($r('sys.symbol.checkmark'))
              .fontSize(scaledFont(12, this.fontScale))
              .fontColor([$r('app.color.accent')])
            Text('保存')
              .fontSize(scaledFont(11, this.fontScale))
              .fontColor($r('app.color.accent'))
          }
          .onClick(() => this.onCommitEdit())
        }
      } else if (canAdd(this.valueView.type)) {
        // 只放开「一个输入框能写对命令」的类型：hash 字段、list 元素、set 成员、stream 消息。
        // 整值编辑/复制/删除已在顶栏以同一套矢量图标出现，这里不再复读一遍文字按钮。
        Row({ space: 4 }) {
          SymbolGlyph($r('sys.symbol.plus'))
            .fontSize(scaledFont(12, this.fontScale))
            .fontColor([$r('app.color.accent')])
          Text(addLabel(this.valueView.type))
            .fontSize(scaledFont(11, this.fontScale))
            .fontColor($r('app.color.accent'))
        }
        .onClick(() => this.onBeginOp(W_ADD, '', '', -1, ''))
      }
    }
    .width('100%')
    .alignItems(HorizontalAlign.Start)
  }

  /** 自动刷新下拉：预设档 + 自定义秒数，选中即写回设置中心。 */
  @Builder
  refreshMenuPanel() {
    Column({ space: 0 }) {
      Text(this.refreshMenuTitle())
        .fontSize(scaledFont(10, this.fontScale))
        .fontColor($r('app.color.text_secondary'))
        .width('100%')
        .padding({ bottom: 6 })
        .border({ width: { bottom: 1 }, color: $r('app.color.border_default') })

      if (this.refreshCustomOpen) {
        Row({ space: 6 }) {
          TextInput({
            placeholder: '1-' + REFRESH_MAX_SECONDS.toString(),
            text: this.refreshCustomText
          })
            .type(InputType.Number)
            .fontSize(scaledFont(10, this.fontScale))
            .placeholderFont({ size: 9, weight: FontWeight.Normal })
            .placeholderColor($r('app.color.text_tertiary'))
            .height(26)
            .width(72)
            .onChange((v: string) => {
              this.refreshCustomText = v;
              this.refreshCustomHint = '';
            })
          Text('确定')
            .fontSize(scaledFont(10, this.fontScale))
            .fontColor($r('app.color.accent'))
            .onClick(() => this.commitCustomRefresh())
          Text('取消')
            .fontSize(scaledFont(10, this.fontScale))
            .fontColor($r('app.color.text_secondary'))
            .onClick(() => {
              this.refreshCustomOpen = false;
              this.refreshMenuOpen = true;
            })
        }
        .width('100%')
        .padding({ top: 6 })
        if (this.refreshCustomHint.length > 0) {
          Text(this.refreshCustomHint)
            .fontSize(scaledFont(9, this.fontScale))
            .fontColor($r('app.color.danger'))
            .width('100%')
            .padding({ top: 4 })
        }
      } else {
        ForEach(REFRESH_PRESETS, (seconds: number) => {
          Row() {
            Text(refreshLabel(seconds))
              .fontSize(scaledFont(11, this.fontScale))
              .fontColor($r('app.color.text_primary'))
              .layoutWeight(1)
            if (seconds === this.refreshSeconds) {
              SymbolGlyph($r('sys.symbol.checkmark'))
                .fontSize(scaledFont(11, this.fontScale))
                .fontColor([$r('app.color.accent')])
            }
          }
          .width('100%')
          .height(27)
          .onClick(() => this.chooseRefresh(seconds))
        }, (seconds: number) => 'refresh-preset-' + seconds.toString())
        Row() {
          Text(this.refreshSeconds > 0 && !isPreset(this.refreshSeconds)
            ? '自定义 ' + refreshLabel(this.refreshSeconds) : '自定义…')
            .fontSize(scaledFont(11, this.fontScale))
            .fontColor($r('app.color.text_primary'))
            .layoutWeight(1)
        }
        .width('100%')
        .height(27)
        .onClick(() => {
          this.refreshCustomText = this.refreshSeconds > 0 ? this.refreshSeconds.toString() : '';
          this.refreshCustomHint = '';
          this.refreshCustomOpen = true;
        })
      }
    }
    .width(154)
    .padding(8)
    .backgroundColor($r('app.color.bg_surface'))
    .border({ width: 1, color: $r('app.color.border_strong') })
    .borderRadius(8)
    .shadow({ radius: 12, color: '#33000000', offsetX: 0, offsetY: 4 })
  }

  build() {
    Stack({ alignContent: Alignment.TopStart }) {
    Column() {
      if (this.keyName.length === 0) {
        EmptyState({
          glyph: '⌘',
          title: this.connected ? '选择一个键' : '未连接',
          detail: this.connected
            ? '在左侧键列表中选择一个键，这里会显示它的类型、TTL 与内容。'
            : '先在连接列表中选择一个连接，再浏览键。'
        })
      } else {
        Row({ space: 8 }) {
          Text(this.keyName)
            .fontSize(scaledFont(12.5, this.fontScale))
            .fontFamily('HarmonyOS Sans Mono')
            .fontWeight(FontWeight.Medium)
            .fontColor($r('app.color.text_primary'))
            .maxLines(1)
            // 等宽键名没有空格可断，按词省略会整段缩成 fms-… 且右侧留白；
            // 按字符断行才能让省略号紧贴可用宽度的末尾。
            .wordBreak(WordBreak.BREAK_ALL)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
            .layoutWeight(1)
          if (this.keyType.length > 0) {
            Text(this.keyType)
              .fontSize(scaledFont(10, this.fontScale))
              .fontColor($r('app.color.text_secondary'))
              .padding({ left: 6, right: 6, top: 2, bottom: 2 })
              .borderRadius(4)
              .backgroundColor($r('app.color.bg_surface_tertiary'))
          }
          // 底层标签保留，探测结论以徽章跟在后面：string 的值内容是 JSON 时，
          // 用户既能看出 Redis 里的真实类型，也能一眼看到「这段内容是 JSON」。
          if (this.detectedType.length > 0 && this.detectedType !== this.keyType) {
            Text(this.detectedType.toUpperCase())
              .fontSize(scaledFont(9, this.fontScale))
              .fontWeight(FontWeight.Medium)
              .fontColor($r('app.color.accent'))
              .padding({ left: 5, right: 5, top: 2, bottom: 2 })
              .borderRadius(4)
              .backgroundColor($r('app.color.accent_soft'))
          }
          if (this.ttlText.length > 0) {
            Text(this.ttlText)
              .fontSize(scaledFont(10, this.fontScale))
              .fontColor($r('app.color.text_tertiary'))
          }
          Stack({ alignContent: Alignment.TopEnd }) {
            Row({ space: 6 }) {
              // 刷新胶囊：左半手动刷新并显示倒计时，右半箭头展开频率菜单。
              Row({ space: 2 }) {
                Row({ space: 3 }) {
                  SymbolGlyph($r('sys.symbol.arrow_clockwise'))
                    .fontSize(REFRESH_SPIN_SLOT)
                    .width(REFRESH_SPIN_SLOT)
                    .height(REFRESH_SPIN_SLOT)
                    .fontColor([$r('app.color.accent')])
                    .rotate({ angle: this.refreshSpinAngle, centerX: '50%', centerY: '50%' })
                    .animation({ duration: 560, curve: Curve.EaseInOut })
                  Text(this.refreshButtonText())
                    .fontSize(scaledFont(9, this.fontScale))
                    .fontColor($r('app.color.accent'))
                    .width(26)
                    .textAlign(TextAlign.Center)
                }
                .padding({ left: 5, right: 2 })
                .accessibilityText('刷新')
                .onClick(() => {
                  this.refreshMenuOpen = false;
                  this.onRefresh();
                })
                SymbolGlyph($r('sys.symbol.chevron_down'))
                  .fontSize(scaledFont(8, this.fontScale))
                  .fontColor([$r('app.color.text_secondary')])
                  .padding({ right: 5, left: 1 })
                  .accessibilityText('自动刷新设置')
                  .onClick(() => {
                    this.refreshCustomOpen = false;
                    this.refreshMenuOpen = !this.refreshMenuOpen;
                  })
              }
              .height(24)
              .borderRadius(6)
              .backgroundColor($r('app.color.bg_code'))
              .border({ width: 1, color: $r('app.color.border_default') })

              // 只有 string / json 有单一整值：集合类型的 valueView.text 是空串，
              // 摆一个「复制值」只会复制出空气；成员复制走表格里的「查看」浮层。
              if (canCopyWhole(this.actionType())) {
                this.copyIcon('whole-copy-header', this.valueView.text)
              }
              if (!this.readOnly) {
                // 整值覆盖只对 string / json 有意义；zset / geo / bitmap 等
                // 需要额外维度，行级操作已经在表格里按类型收口。
                if (canEditWhole(this.actionType())) {
                  SymbolGlyph($r('sys.symbol.pencil_line'))
                    .fontSize(scaledFont(13, this.fontScale))
                    .fontColor([$r('app.color.text_secondary')])
                    .accessibilityText('编辑值')
                    .onClick(() => this.onBeginEdit('', this.valueView.text))
                }
                SymbolGlyph($r('sys.symbol.trash'))
                  .fontSize(scaledFont(13, this.fontScale))
                  .fontColor([$r('app.color.danger')])
                  .accessibilityText('删除键')
                  .onClick(() => this.onDeleteKey())
              }
            }
            .height(26)
          }
          .height(30)
        }
        .width('100%')
        .height(38)
        .padding({ left: 14, right: 14 })
        .border({ width: { bottom: 1 }, color: $r('app.color.border_default') })
        // 下拉菜单挂在这一行里；不把整行提层的话，后面渲染的 Scroll 会盖住菜单。
        .zIndex(10)

        Column({ space: 4 }) {
          Text(this.sizeText() +
            (this.meta.encoding.length > 0 ? ' · 编码 ' + this.meta.encoding : '') +
            (this.meta.sizeSource.length > 0 ? ' · 来源 ' + this.meta.sizeSource : ''))
            .fontSize(scaledFont(10, this.fontScale))
            .fontColor($r('app.color.text_tertiary'))
            .width('100%')
          if (this.status.length > 0) {
            Text(this.status)
              .fontSize(scaledFont(10, this.fontScale))
              .fontColor($r('app.color.warning'))
              .lineHeight(14)
              .width('100%')
          }
        }
        .width('100%')
        .padding({ left: 14, right: 14, top: 8, bottom: 4 })

        Scroll() {
          Column({ space: 12 }) {
            this.viewSwitcher()
            if (this.formatState.steps.length > 0) {
              this.formatContent()
            } else {
              this.valueContent()
            }
            this.editArea()
          }
        .width('100%')
        .padding({ left: 14, right: 14, bottom: 24 })
        .alignItems(HorizontalAlign.Start)
        // Scroll 在内容短于视口时会把子节点垂直居中，标题下方空出一大片。
        // 撑满最小高度后内容贴顶；内容变长仍可继续增高并滚动。
        .constraintSize({ minHeight: '100%' })
      }
      .layoutWeight(1)
        .width('100%')
        .scrollBar(BarState.Auto)
        .edgeEffect(EdgeEffect.Spring)
      }
    }
    .width('100%')
    .height('100%')

    // 单元格值查看浮层：半透明遮罩 + 居中自适应卡片，不再是全屏铺底。
    // 卡片自身有边框和圆角；点遮罩关闭，zIndex 提升避免被 Scroll 内容压住。
    if (this.cellOpen) {
      Stack({ alignContent: Alignment.Center }) {
        Column()
          .width('100%')
          .height('100%')
          .backgroundColor('#66000000')
          .onClick(() => {
            this.cellOpen = false;
            this.onInspectorChange(false);
          })
        this.cellInspector()
      }
      .width('100%')
      .height('100%')
      .zIndex(20)
    }

    // 刷新菜单放在最外层：标题行内的 zIndex 跨不过后续兄弟节点，
    // 会被视图切换器/表格盖住。透明遮罩顺手接管「点外部关闭」。
    if (this.refreshMenuOpen) {
      Stack({ alignContent: Alignment.TopEnd }) {
        Column()
          .width('100%')
          .height('100%')
          .onClick(() => {
            this.refreshMenuOpen = false;
            this.refreshCustomOpen = false;
          })
        Column() {
          this.refreshMenuPanel()
        }
        .margin({ top: 34, right: 14 })
      }
      .width('100%')
      .height('100%')
      .zIndex(40)
    }
    }
    .width('100%')
    .height('100%')
    .backgroundColor($r('app.color.bg_surface'))
  }
}
