/**
 * 应用外壳的通用零件：顶栏、侧边轨、底部标签栏、空态、错误条、可拖拽分隔条。
 *
 * 全部只吃 props + 回调，不持有业务状态——外壳的布局与导航状态集中在
 * `pages/Index.ets`，这些零件在单栏/双栏/三栏里复用同一份实现。
 */

import { FONT_SCALE_KEY, scaledFont } from '../format/FontScale';
import { componentUtils, curves } from '@kit.ArkUI';
import { Logger } from '../common/logger/Logger';
import { GlassTokens } from './GlassTokens';
import { DockParticles } from './DockParticles';
import { DbEntry } from '../service/connection/DbSwitch';

/** dock 内局部坐标点（vp）；ArkTS 禁止对象字面量当类型，必须具名。 */
interface DockPoint {
  x: number;
  y: number;
}

/**
 * 顶栏右侧胶囊统一规格。此前库/状态/主题三个控件分别靠 padding 撑高，
 * 字号又各不相同（10/11/12），实测高度对不齐；改成钉死同一个高度与圆角，
 * 内部内容各自居中，视觉上才是同一排控件。
 *
 * 另外把「图标槽」和「文字槽」分开：矢量图标 12vp、文字行 16vp，两者都放进
 * 24vp 胶囊的垂直中心。这样 10pt / 11pt / 12pt 的文字混排时，视觉基线仍然
 * 落在同一条线上——只统一外框高度并不能保证这一点。
 */
const TOPBAR_H: number = 48;
const TOPBAR_PAD_X: number = 12;
const TOPBAR_PILL_H: number = 24;
const TOPBAR_PILL_RADIUS: number = 7;
const TOPBAR_PILL_GAP: number = 6;
const TOPBAR_PILL_PAD_X: number = 8;
const TOPBAR_TEXT_SLOT_H: number = 16;
const TOPBAR_ICON_SLOT: number = 12;

export class RailItem {
  id: string = '';
  glyph: string = '';
  label: string = '';

  constructor(id: string, glyph: string, label: string) {
    this.id = id;
    this.glyph = glyph;
    this.label = label;
  }
}

/**
 * 图标渲染统一走各组件的成员 @Builder `navIcon`（见 AppRail / AppTabBar）：
 * 文本字形（⇄ ›_）与矢量符号（⚙）混排保持同一套单色细线风格，设置的
 * 齿轮用 sys.symbol.gearshape——Unicode ⚙ 加 U+FE0E 也会被系统 emoji
 * 字体接管成彩色/实心字形；SymbolGlyph 是细线矢量，可随激活态着色。
 *
 * 不能用全局 @Builder 函数：颜色随激活态变化，全局 Builder 按值传参
 * 不与组件状态建立依赖（ArkUS 文档明确按值传递不触发 Builder 内刷新），
 * 实测切换 tab 后旧图标的 accent 色不褪、新图标不变蓝。成员 Builder
 * 体内直接引用 this.active 才能建立观察依赖。
 */

@Component
export struct TopBar {
  @StorageLink(FONT_SCALE_KEY) private fontScale: number = 1.0;
  @Prop crumb: string = '';
  @Prop status: string = '';
  @Prop statusOk: boolean = false;
  @Prop themeGlyph: string = '◐';
  @Prop themeLabel: string = '跟随系统';
  @Prop canBack: boolean = false;
  @Prop readOnly: boolean = false;
  /** 全局库选择器：connected 时显示当前库胶囊，点击展开库列表。 */
  @Prop connected: boolean = false;
  @Prop dbLabel: string = '';
  @Prop dbEntries: DbEntry[] = [];
  @Prop dbPickerOpen: boolean = false;
  @Prop dbSwitchStatus: string = '';
  onBack: () => void = () => {
  };
  onTheme: () => void = () => {
  };
  onPickDb: (db: number) => void = () => {
  };
  onToggleDbPicker: () => void = () => {
  };

  /** 下拉面板相对顶栏根节点的水平偏移：点开时实测触发胶囊的位置。 */
  @State private pickerX: number = 0;
  /** 顶栏实测宽度（vp）：面板宽度和边界都从这里夹，不能写死屏幕宽。 */
  @State private rootW: number = 0;

  /** 面板宽度最多 190vp，窄栏按顶栏宽度收窄并留 8vp 安全边距。 */
  private panelWidth(): number {
    const available: number = Math.max(120, this.rootW - 16);
    return Math.min(190, available);
  }

  /** 左对齐触发胶囊，但要夹在顶栏内——否则右侧胶囊展开时会冲出屏幕。 */
  private panelX(): number {
    const width: number = this.panelWidth();
    const maxX: number = Math.max(8, this.rootW - width - 8);
    return Math.min(Math.max(this.pickerX, 8), maxX);
  }

  /**
   * 面板高度随条目数伸缩：只有 1 个库（集群连接）时只占一行，不空出一大片；
   * 库多到接近整屏时封顶，由内部 Scroll 接管。行高 26 + 行距 2、状态行 20、
   * 面板 padding 与边框合计 14——这些数必须与下方布局严格一致，否则封顶
   * 判断会偏，出现最后一行被切或底部空白。
   */
  private panelHeight(): number {
    const n: number = this.dbEntries.length;
    const listH: number = n <= 0 ? 0 : n * 26 + (n - 1) * 2;
    const statusH: number = this.dbSwitchStatus.length > 0 ? 20 : 0;
    const cap: number = statusH > 0 ? 286 : 266;
    return Math.min(statusH + listH + 14, cap);
  }

  /** 点开前量一次胶囊相对顶栏的 x；量不到就退回 8vp，至少不会越界。 */
  private locateDbPicker(): void {
    try {
      const root: componentUtils.ComponentInfo = componentUtils.getRectangleById('topbar-root');
      const trigger: componentUtils.ComponentInfo = componentUtils.getRectangleById('topbar-db-trigger');
      this.rootW = px2vp(root.size.width as number);
      this.pickerX = px2vp(trigger.windowOffset.x - root.windowOffset.x);
    } catch (err) {
      this.pickerX = 8;
    }
  }

  build() {
    Stack({ alignContent: Alignment.TopStart }) {
      Row({ space: 8 }) {
        if (this.canBack) {
          Text('‹')
            .fontSize(scaledFont(22, this.fontScale))
            .width(28)
            .height(28)
            .lineHeight(28)
            .textAlign(TextAlign.Center)
            .fontColor($r('app.color.text_secondary'))
            .onClick(() => this.onBack())
        }
        // 品牌标：兔子剪影（SVG，fillColor 随主题着色）。文字标已去掉，
        // 顶栏只留图标省横向空间；18vp 与面包屑文字同高一行。
        Image($r('app.media.reddy_mark'))
          .width(18)
          .height(18)
          .fillColor($r('app.color.accent'))

        Text(this.crumb)
          .fontSize(scaledFont(12, this.fontScale))
          .lineHeight(18)
          .fontColor($r('app.color.text_secondary'))
          .maxLines(1)
          // 键名/连接名常是 fms-order:xxx 这种无空格长 token。默认的按词省略
          // 会把整段缩成 fms-… 而右边还空着一大截；按字符断行才用满可用宽度。
          .wordBreak(WordBreak.BREAK_ALL)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
          .layoutWeight(1)

        // 右侧胶囊收成一个独立右簇：簇内固定 6vp，簇与面包屑之间沿用 8vp。
        // 这样窄屏压缩的只有 crumb，四个胶囊的间距不会被一起挤变形。
        Row({ space: TOPBAR_PILL_GAP }) {
          // 全局库选择器：箭头用系统矢量 chevron，不再是字体字形「⌄」——
          // 后者随字体基线漂移；展开时整体旋转 180°。
          if (this.connected) {
            Row({ space: 4 }) {
              Text('▤')
                .fontSize(scaledFont(10, this.fontScale))
                .width(TOPBAR_ICON_SLOT)
                .height(TOPBAR_TEXT_SLOT_H)
                .lineHeight(TOPBAR_TEXT_SLOT_H)
                .textAlign(TextAlign.Center)
                .fontColor($r('app.color.accent'))
              Text(this.dbLabel)
                .fontSize(scaledFont(10, this.fontScale))
                .height(TOPBAR_TEXT_SLOT_H)
                .lineHeight(TOPBAR_TEXT_SLOT_H)
                .fontColor($r('app.color.accent'))
                .maxLines(1)
                .textOverflow({ overflow: TextOverflow.Ellipsis })
                .constraintSize({ maxWidth: 78 })
              SymbolGlyph($r('sys.symbol.chevron_down'))
                .fontSize(TOPBAR_ICON_SLOT)
                .width(TOPBAR_ICON_SLOT)
                .height(TOPBAR_ICON_SLOT)
                .fontColor([this.dbPickerOpen
                  ? $r('app.color.accent') : $r('app.color.text_secondary')])
            }
            .id('topbar-db-trigger')
            .height(TOPBAR_PILL_H)
            .padding({ left: TOPBAR_PILL_PAD_X, right: TOPBAR_PILL_PAD_X })
            .borderRadius(TOPBAR_PILL_RADIUS)
            .backgroundColor($r('app.color.accent_soft'))
            .alignItems(VerticalAlign.Center)
            .onClick(() => {
              this.locateDbPicker();
              this.onToggleDbPicker();
            })
          }

          if (this.readOnly) {
            Row() {
              Text('只读')
                .fontSize(scaledFont(10, this.fontScale))
                .height(TOPBAR_TEXT_SLOT_H)
                .lineHeight(TOPBAR_TEXT_SLOT_H)
                .fontColor($r('app.color.warning'))
            }
            .height(TOPBAR_PILL_H)
            .padding({ left: TOPBAR_PILL_PAD_X, right: TOPBAR_PILL_PAD_X })
            .borderRadius(TOPBAR_PILL_RADIUS)
            .backgroundColor($r('app.color.warning_soft'))
            .alignItems(VerticalAlign.Center)
            .justifyContent(FlexAlign.Center)
          }

          if (this.status.length > 0) {
            Row({ space: 4 }) {
              Row() {
                Circle()
                  .width(6)
                  .height(6)
                  .fill(this.statusOk
                    ? $r('app.color.success') : $r('app.color.text_tertiary'))
              }
              .width(TOPBAR_ICON_SLOT)
              .height(TOPBAR_TEXT_SLOT_H)
              .justifyContent(FlexAlign.Center)
              Text(this.status)
                .fontSize(scaledFont(11, this.fontScale))
                .height(TOPBAR_TEXT_SLOT_H)
                .lineHeight(TOPBAR_TEXT_SLOT_H)
                .fontColor(this.statusOk
                  ? $r('app.color.success') : $r('app.color.text_secondary'))
                .maxLines(1)
                .textOverflow({ overflow: TextOverflow.Ellipsis })
            }
            // 窄屏上顶栏只有 440vp：状态文字必须能被压缩，否则它会把主题按钮挤出屏幕
            .constraintSize({ maxWidth: this.themeLabel.length > 0 ? 200 : 132 })
            .height(TOPBAR_PILL_H)
            .padding({ left: TOPBAR_PILL_PAD_X, right: TOPBAR_PILL_PAD_X })
            .borderRadius(TOPBAR_PILL_RADIUS)
            .backgroundColor($r('app.color.bg_surface_tertiary'))
            .alignItems(VerticalAlign.Center)
          }

          Row({ space: 4 }) {
            Text(this.themeGlyph)
              .fontSize(scaledFont(12, this.fontScale))
              .width(TOPBAR_ICON_SLOT)
              .height(TOPBAR_TEXT_SLOT_H)
              .lineHeight(TOPBAR_TEXT_SLOT_H)
              .textAlign(TextAlign.Center)
              .fontColor($r('app.color.text_secondary'))
            if (this.themeLabel.length > 0) {
              Text(this.themeLabel)
                .fontSize(scaledFont(11, this.fontScale))
                .height(TOPBAR_TEXT_SLOT_H)
                .lineHeight(TOPBAR_TEXT_SLOT_H)
                .fontColor($r('app.color.text_secondary'))
            }
          }
          .height(TOPBAR_PILL_H)
          .padding({ left: TOPBAR_PILL_PAD_X, right: TOPBAR_PILL_PAD_X })
          .borderRadius(TOPBAR_PILL_RADIUS)
          .backgroundColor($r('app.color.bg_surface_tertiary'))
          .alignItems(VerticalAlign.Center)
          .onClick(() => this.onTheme())
        }
        .alignItems(VerticalAlign.Center)
        .flexShrink(0)
      }
      .width('100%')
      .height(TOPBAR_H)
      .padding({ left: TOPBAR_PAD_X, right: TOPBAR_PAD_X })
      .alignItems(VerticalAlign.Center)
      .backgroundColor($r('app.color.bg_surface'))
      .border({ width: { bottom: 1 }, color: $r('app.color.border_default') })

      // 下拉作为顶栏根 Stack 的兄弟浮层：显式高度 + 内部滚动，避免 16 个库
      // 把面板撑到屏幕外；x 按触发胶囊定位并夹进顶栏，窄屏不再右侧裁切。
      if (this.connected && this.dbPickerOpen) {
        Column() {
          if (this.dbSwitchStatus.length > 0) {
            Text(this.dbSwitchStatus)
              .fontSize(scaledFont(9, this.fontScale))
              .fontColor($r('app.color.danger'))
              .width('100%')
              .height(20)
              .padding({ left: 8, right: 8, top: 4, bottom: 4 })
          }
          Scroll() {
            Column({ space: 2 }) {
              ForEach(this.dbEntries, (entry: DbEntry) => {
                Row({ space: 6 }) {
                  Circle()
                    .width(5)
                    .height(5)
                    .fill(entry.active
                      ? $r('app.color.accent') : $r('app.color.text_tertiary'))
                  Text(entry.label())
                    .fontSize(scaledFont(10, this.fontScale))
                    .fontColor(entry.active
                      ? $r('app.color.accent') : $r('app.color.text_primary'))
                    .layoutWeight(1)
                    .maxLines(1)
                    .textOverflow({ overflow: TextOverflow.Ellipsis })
                  if (entry.keys >= 0) {
                    Text(entry.keys.toString())
                      .fontSize(scaledFont(9, this.fontScale))
                      .fontColor($r('app.color.text_tertiary'))
                  }
                }
                .width('100%')
                .height(26)
                .padding({ left: 8, right: 8 })
                .backgroundColor(entry.active
                  ? $r('app.color.accent_soft') : Color.Transparent)
                .borderRadius(5)
                .onClick(() => this.onPickDb(entry.db))
              }, (entry: DbEntry) => 'dbpick-' + entry.db.toString())
            }
            .width('100%')
          }
          .width('100%')
          .layoutWeight(1)
          .scrollBar(BarState.Auto)
        }
        .width(this.panelWidth())
        .height(this.panelHeight())
        .padding(6)
        .backgroundColor($r('app.color.bg_surface'))
        .border({ width: 1, color: $r('app.color.border_default') })
        .borderRadius(8)
        .shadow({ radius: 12, color: '#33000000', offsetY: 4 })
        .clip(true)
        .position({ x: this.panelX(), y: 42 })
        .zIndex(40)
      }
    }
    .width('100%')
    .height(48)
    .id('topbar-root')
    .onAreaChange((_o: Area, nv: Area) => {
      this.rootW = nv.width as number;
    })
  }
}

@Component
export struct AppRail {
  @StorageLink(FONT_SCALE_KEY) private fontScale: number = 1.0;
  @Prop items: RailItem[] = [];
  @Prop @Watch('onActiveChanged') active: string = '';
  @Prop labels: boolean = false;
  onPick: (id: string) => void = () => {
  };

  /** 滑动高亮滑块：切换导航时从原条目滑到新条目（y 由固定行高推算）。 */
  @State private indY: number = 0;
  @State private indScale: number = 1;
  @State private indVisible: boolean = false;
  /** 「先鼓后收」第二段动画句柄；连点时先清旧的再起新的。 */
  private indTimer: number = -1;

  onActiveChanged(): void {
    this.syncIndicator(this.indVisible);
  }

  /**
   * 导航图标统一渲染入口（成员 Builder）：颜色在体内由 this.active 推导，
   * 状态变化能建立依赖触发刷新——全局 Builder 按值传参做不到这一点。
   * 图标与文字各占固定高度槽位：字形行高差（›_ 比 ⇄ 高）会带偏基线。
   */
  @Builder
  navIcon(item: RailItem, size: number, slot: number) {
    if (item.id === 'settings') {
      SymbolGlyph($r('sys.symbol.gearshape'))
        .fontSize(size + 2)
        .height(slot)
        .fontColor([this.active === item.id
          ? $r('app.color.accent') : $r('app.color.text_tertiary')])
        .animation({ duration: 200, curve: Curve.Friction })
    } else {
      Text(item.glyph)
        .fontSize(size)
        .height(slot)
        .textAlign(TextAlign.Center)
        .fontColor(this.active === item.id
          ? $r('app.color.accent') : $r('app.color.text_tertiary'))
        .animation({ duration: 200, curve: Curve.Friction })
    }
  }

  /**
   * 把高亮滑块放到当前激活条目的位置：条目行高固定且等距，
   * y = 下标 × (行高 + 间距)。animate 时滑块滑过去，途中先鼓再收。
   */
  private syncIndicator(animate: boolean): void {
    const idx: number = this.items.findIndex((item: RailItem) => item.id === this.active);
    if (idx < 0) {
      return;
    }
    const y: number = idx * ((this.labels ? 44 : 40) + 2);
    if (!animate || !this.indVisible) {
      this.indY = y;
      this.indScale = 1;
      this.indVisible = true;
      return;
    }
    if (this.indTimer >= 0) {
      clearTimeout(this.indTimer);
      this.indTimer = -1;
    }
    this.getUIContext().animateTo({ curve: curves.springMotion(0.30, 0.62) }, () => {
      this.indY = y;
      this.indScale = 1.18;
    });
    this.indTimer = setTimeout(() => {
      this.getUIContext().animateTo({ curve: curves.springMotion(0.34, 0.68) }, () => {
        this.indScale = 1;
      });
      this.indTimer = -1;
    }, 170);
  }

  aboutToDisappear(): void {
    if (this.indTimer >= 0) {
      clearTimeout(this.indTimer);
      this.indTimer = -1;
    }
  }

  build() {
    Column() {
      Stack({ alignContent: Alignment.Start }) {
        // 滑动高亮：垫在条目下面的胶囊底，切换导航时从原位置滑到新位置，
        // 途中先鼓一下再收回。不参与布局、不接收事件。
        if (this.indVisible) {
          Column()
            .width('100%')
            .height(this.labels ? 44 : 40)
            .borderRadius(8)
            .backgroundColor($r('app.color.accent_soft'))
            .position({ x: 0, y: this.indY })
            .scale({ x: this.indScale, y: this.indScale })
            .hitTestBehavior(HitTestMode.None)
        }
        Column({ space: 2 }) {
          ForEach(this.items, (item: RailItem) => {
            Column({ space: 3 }) {
              // 图标与文字各占固定高度的槽位再居中：字符字形（⇄ ›_）与
              // 符号字形的行高各不相同，不钉死高度时整列的重心会随激活项上下漂
              this.navIcon(item, 15, 22);
              if (this.labels) {
                Text(item.label)
                  .fontSize(scaledFont(10, this.fontScale))
                  .height(14)
                  .textAlign(TextAlign.Center)
                  .fontColor(this.active === item.id ? $r('app.color.accent') : $r('app.color.text_secondary'))
                  .animation({ duration: 200, curve: Curve.Friction })
              }
            }
            .width('100%')
            .height(this.labels ? 44 : 40)
            .justifyContent(FlexAlign.Center)
            .onClick(() => this.onPick(item.id))
          }, (item: RailItem) => item.id)
          Blank()
        }
        .width('100%')
      }
      .width('100%')
      .onAreaChange(() => this.syncIndicator(false))
    }
    .width(this.labels ? 68 : 48)
    .height('100%')
    .padding({ top: 8, left: 5, right: 5 })
    .backgroundColor($r('app.color.bg_surface'))
    .border({ width: { right: 1 }, color: $r('app.color.border_default') })
  }
}

/**
 * 单栏底部的悬浮液态玻璃导航胶囊。
 *
 * 光效的行为对照参考视频：
 * - 平时看不到光斑，只有当前激活的 tab 用主题色高亮；
 * - 手指或鼠标在导航区域滑动时，一团径向光斑出现在指针位置并实时跟踪，
 *   抬起或移出导航后停留片刻再淡出；
 * - 光斑被胶囊圆角裁剪（clip），永远不会溢出导航边缘；光斑贴近边缘时
 *   渐变被边缘截住，被照到的那段边缘内侧会自然变亮。
 *
 * 玻璃质感：高透明底 + backdropBlur 让身后的内容透上来，再叠一层
 * 「上亮下暗」的透镜渐变模拟玻璃曲面反光。
 */
@Component
export struct AppTabBar {
  @StorageLink(FONT_SCALE_KEY) private fontScale: number = 1.0;
  @Prop items: RailItem[] = [];
  @Prop @Watch('onActiveChanged') active: string = '';
  onPick: (id: string) => void = () => {
  };

  /**
   * dock 图标统一渲染入口（成员 Builder）：颜色在体内由 this.active 推导，
   * 切换 tab 时图标颜色才能随激活态刷新——全局 Builder 按值传参不建立
   * 依赖（实测高亮冻在旧 tab 上）。槽位钉死高度，字形行高差不带偏基线。
   */
  @Builder
  navIcon(item: RailItem, size: number, slot: number) {
    if (item.id === 'settings') {
      // 齿轮是矢量符号，没有 textShadow；直接给 SymbolGlyph 挂 shadow 会按
      // 方形槽位 bounds 糊出一圈方块光晕（实测阴影压在图标边框上）。改成
      // 叠一层同款齿轮做模糊辉光：底层本身是齿轮形状，blur 只沿图案轮廓
      // 扩散，上层保留清晰细线，与其他字形 textShadow 的发光形态一致。
      Stack() {
        SymbolGlyph($r('sys.symbol.gearshape'))
          .fontSize(size + 2)
          .height(slot)
          .fontColor([$r('app.color.accent')])
          .blur(3)
          .opacity(this.active === item.id ? 0.6 : 0)
          .animation({ duration: 200, curve: Curve.Friction })
        SymbolGlyph($r('sys.symbol.gearshape'))
          .fontSize(size + 2)
          .height(slot)
          .fontColor([this.active === item.id
            ? $r('app.color.accent') : $r('app.color.text_tertiary')])
      }
      .height(slot)
    } else {
      Text(item.glyph)
        .fontSize(size)
        .height(slot)
        .textAlign(TextAlign.Center)
        .fontColor(this.active === item.id
          ? $r('app.color.accent') : $r('app.color.text_tertiary'))
        // 字形本体发光：textShadow 沿字形轮廓，不会像容器 shadow 那样糊出一圈方块
        .textShadow(this.active === item.id
          ? [{ radius: 6, color: GlassTokens.glow(), offsetX: 0, offsetY: 0 }]
          : [])
        .animation({ duration: 200, curve: Curve.Friction })
    }
  }

  /**
   * 焦点 tab 几何：条目 layoutWeight(1) 等宽，由胶囊实测宽度推算。
   * 用于粒子爆发起止点与沙漏收腰的触点定位。
   */
  @State private dockW: number = 0;
  @State private focusIdx: number = 0;
  /** 上一次焦点序号：切换时从旧位置向新位置散射粒子。 */
  private prevFocusIdx: number = 0;

  /**
   * 揉面形变：按下时整个 dock（含内部图标文字）一起被压扁下沉，
   * 拖动时按方向倾斜——像手指把面团按下去再揉。「形变影响整个 dock」，
   * 所以内容层不再反向 scale 抵消；字形随容器轻微压扁是预期效果。
   *
   * - pinchStrength：0~1，按下的力度，驱动整体 scaleY 压缩 + translateY 下沉
   * - kneadTilt：-1~1，拖动方向驱动的 z 轴倾斜（向右拖为负角）
   */
  @State private pinchStrength: number = 0;
  @State private kneadTilt: number = 0;
  private pinchTimer: number = -1;

  /** 触点停住后几帧内把形变收回 0。 */
  private releasePinch(): void {
    if (this.pinchTimer >= 0) {
      clearInterval(this.pinchTimer);
      this.pinchTimer = -1;
    }
    this.pinchTimer = setInterval(() => {
      this.pinchStrength -= 0.25;
      this.kneadTilt *= 0.8;
      if (this.pinchStrength <= 0.03 && Math.abs(this.kneadTilt) <= 0.03) {
        this.pinchStrength = 0;
        this.kneadTilt = 0;
        clearInterval(this.pinchTimer);
        this.pinchTimer = -1;
      }
    }, 20);
  }

  /** 粒子请求：递增序号触发 DockParticles 的 @Watch。 */
  @State private emitSeq: number = 0;
  /** 滑动期间持续发射，松手后关闭，已发出的光尘走完 lifetime 自然消散。 */
  @State private emitActive: boolean = false;
  @State private emitX: number = 0;
  @State private emitY: number = 0;
  @State private emitDx: number = 0;
  @State private emitDy: number = 0;
  @State private burstSeq: number = 0;
  @State private burstFromX: number = 0;
  @State private burstFromY: number = 0;
  @State private burstToX: number = 0;
  @State private burstToY: number = 0;
  /** 粒子画布尺寸（vp）：onAreaChange 里按 dock 实测同步。 */
  @State private canvasW: number = 300;
  @State private canvasH: number = 60;

  /** 单个条目宽度（vp）；dock 还没量到时返回 0，调用方据此跳过。 */
  private itemWidth(): number {
    const count: number = this.items.length;
    return this.dockW > 0 && count > 0 ? (this.dockW - 12) / count : 0;
  }

  /** 条目中心的 dock 内局部坐标（vp）。 */
  private centerOf(idx: number): DockPoint {
    return { x: 6 + (idx + 0.5) * this.itemWidth(), y: 30 } as DockPoint;
  }

  onActiveChanged(): void {
    const count: number = this.items.length;
    if (this.itemWidth() <= 0 || count === 0) {
      return;
    }
    const idx: number = this.items.findIndex((item: RailItem) => item.id === this.active);
    if (idx < 0) {
      return;
    }
    const oldCenter: DockPoint = this.centerOf(this.prevFocusIdx);
    const newCenter: DockPoint = this.centerOf(idx);
    this.burstFromX = oldCenter.x;
    this.burstFromY = oldCenter.y;
    this.burstToX = newCenter.x;
    this.burstToY = newCenter.y;
    this.burstSeq++;
    this.prevFocusIdx = idx;
    this.focusIdx = idx;
  }

  aboutToDisappear(): void {
    // 粒子组件自己清理定时器；这里无需额外动作
  }

  /** 光斑中心（dock 内局部坐标）；初始值放到屏幕外，反正透明看不见。 */
  @State private glowX: number = -999;
  @State private glowY: number = -999;
  @State private glowOpacity: number = 0;
  /**
   * 触点/鼠标当前覆盖的条目下标，-1 表示不在任何条目上。
   * 滑动或鼠标移动经过哪个 tab，哪个 tab 就放大，离开后弹回。
   */
  @State private hoverIdx: number = -1;
  /** 淡出用的延迟句柄；滑动没停就继续亮，不能被旧定时器提前熄灭。 */
  private fadeTimer: number = -1;
  /** 最后一次按下/移动的窗口坐标：Up 事件拿不到落点时用它兜底。 */
  private lastWX: number = 0;
  private lastWY: number = 0;
  /**
   * 手势起点窗口坐标：pan 接管后触摸事件转 Cancel，onTouch 不再上报位置，
   * pan 的 offsetX/Y（相对手势起点的累计位移，vp）加上起点即当前窗口坐标。
   */
  private panBaseX: number = 0;
  private panBaseY: number = 0;
  /**
   * 拖尾光晕是否直接贴住落点：新触摸的第一帧光晕要从屏幕外「就位」，
   * 位置不能带时长过渡（否则三圈尾巴从屏幕角落飞进来），置真后这一帧
   * 用 0ms 贴住，之后的移动再恢复各自的过渡时长。
   */
  @State private snapTrail: boolean = false;
  /** 光斑定位失败的日志只记一次：手势每次移动都会走到 catch，重复记会刷满日志。 */
  private glowSkipLogged: boolean = false;

  private showGlow(windowX: number, windowY: number): void {
    if (this.fadeTimer >= 0) {
      clearTimeout(this.fadeTimer);
      this.fadeTimer = -1;
    }
    // TouchObject.x/y 是相对「命中目标」的坐标——滑动途中命中的子组件会变，
    // 直接用会漂移；窗口坐标减去 dock 自己的窗口偏移才是稳定的局部坐标
    try {
      const rect: componentUtils.ComponentInfo = componentUtils.getRectangleById('glassDock');
      const nextX: number = windowX - px2vp(rect.windowOffset.x);
      const nextY: number = windowY - px2vp(rect.windowOffset.y);
      const dx: number = nextX - this.glowX;
      const dy: number = nextY - this.glowY;
      this.snapTrail = this.glowOpacity === 0;
      this.glowX = nextX;
      this.glowY = nextY;
      this.lastWX = windowX;
      this.lastWY = windowY;
      this.glowOpacity = 1;
      // 揉面：按下即整体压扁下沉，拖动方向转成 z 轴倾斜（右拖为正角）。
      // 首帧光斑从屏幕外就位，dx/dy 是几百 vp 的假位移，倾斜要清零。
      if (this.pinchTimer >= 0) {
        clearInterval(this.pinchTimer);
        this.pinchTimer = -1;
      }
      this.pinchStrength = 1;
      this.kneadTilt = this.snapTrail ? 0 : Math.max(-1, Math.min(1, dx / 40));
      // 粒子发射器跟随触点；官方 Particle 按 emitSeq/emitActive 动态同步。
      this.emitX = nextX;
      this.emitY = nextY;
      this.emitDx = this.snapTrail ? 0 : dx;
      this.emitDy = this.snapTrail ? 0 : dy;
      this.emitSeq++;
      if (!this.emitActive) {
        this.emitActive = true;
      }
    } catch (err) {
      // 组件还没挂到窗口上时拿不到矩形，跳过这一次即可，光斑下次移动会跟上。
      // 这条路径在滑动中被高频触发，所以只记第一次。
      if (!this.glowSkipLogged) {
        this.glowSkipLogged = true;
        Logger.debug('glow skip: ' + (err as Error).message, 'ui');
      }
      return;
    }
  }

  /** 抬起或移出后光斑先停留片刻再散掉，而不是瞬间消失。 */
  private scheduleFade(): void {
    if (this.fadeTimer >= 0) {
      clearTimeout(this.fadeTimer);
    }
    this.fadeTimer = setTimeout(() => {
      this.glowOpacity = 0;
      this.emitActive = false;
      this.fadeTimer = -1;
      // 光斑散掉的同时揉面形变回弹
      this.releasePinch();
    }, 420);
  }

  /**
   * 窗口坐标 → 覆盖的条目下标；不在任何条目上返回 -1。
   *
   * 不用 rect.size 判宽：ComponentInfo 的 size 单位在不同版本里表现不一致，
   * 而条目等宽（layoutWeight(1) 均分），相邻 windowOffset 之差就是宽度——
   * offset 单位（px）已在光斑定位里实测验证过，只依赖它最稳。
   * 滑动手势不会触发子项的 onClick（click 自带滑动容差），滑动选择与
   * 悬停放大都靠这里补。
   */
  private hitIndex(windowX: number, windowY: number): number {
    const count: number = this.items.length;
    if (count === 0) {
      return -1;
    }
    const lefts: number[] = [];
    const tops: number[] = [];
    for (let i: number = 0; i < count; i++) {
      try {
        const rect: componentUtils.ComponentInfo =
          componentUtils.getRectangleById('dock_' + this.items[i].id);
        lefts.push(px2vp(rect.windowOffset.x));
        tops.push(px2vp(rect.windowOffset.y));
      } catch (err) {
        // 拿不到矩形就整轮放弃，宁可不切也不能误切
        Logger.warn('dock hit skip: ' + (err as Error).message, 'ui');
        return -1;
      }
    }
    // TouchEvent/MouseEvent 的 windowX/Y 实测已是 vp（注入 px/密度 = 上报值），
    // 而 windowOffset 是 px（px2vp 换算过）——别对坐标再做一次 px2vp，
    // 否则会双重换算永远命中第一项
    const x: number = windowX;
    const y: number = windowY;
    for (let i: number = 0; i < count; i++) {
      // 末项没有右邻，用前一项的间距延伸（条目等宽）
      const right: number = i + 1 < count ? lefts[i + 1] : lefts[i] + (lefts[i] - lefts[i - 1]);
      if (x >= lefts[i] && x < right && y >= tops[i] && y <= tops[i] + 60) {
        return i;
      }
    }
    return -1;
  }

  /** 松手/抬起点命中检查：光效停在哪个条目上就切到哪个 tab。 */
  private selectAt(windowX: number, windowY: number): void {
    const hit: number = this.hitIndex(windowX, windowY);
    if (hit >= 0) {
      this.onPick(this.items[hit].id);
    }
  }

  /**
   * 触摸只负责光效与悬停放大：按下出现、移动跟随、抬起/取消后延迟淡出。
   * 移动途中触点覆盖的条目实时放大（尾巴跟随），抬起时若覆盖了某个条目
   * 则顺手切页；取消（被系统手势打断）只淡出不切页。
   * 点按场景交给 dockItem 的 onClick，两处都触发时结果一致（同一个 tab）。
   */
  private handleTouch(event: TouchEvent): void {
    if (event.type === TouchType.Down || event.type === TouchType.Move) {
      if (event.touches.length === 0) {
        this.scheduleFade();
        this.hoverIdx = -1;
        return;
      }
      const point: TouchObject = event.touches[0];
      if (event.type === TouchType.Down) {
        this.panBaseX = point.windowX;
        this.panBaseY = point.windowY;
      }
      this.showGlow(point.windowX, point.windowY);
      this.hoverIdx = this.hitIndex(point.windowX, point.windowY);
    } else if (event.type === TouchType.Up) {
      // Up 事件里 touches 可能为空，落点在 changedTouches 上；
      // 兜底用最后一次 Move 的窗口坐标（光效本来就停在松手位置）
      let wx: number = this.lastWX;
      let wy: number = this.lastWY;
      if (event.changedTouches.length > 0) {
        wx = event.changedTouches[0].windowX;
        wy = event.changedTouches[0].windowY;
      }
      Logger.info('dockUp type=Up ct=' + event.changedTouches.length +
        ' wx=' + wx + ' wy=' + wy, 'ui');
      this.selectAt(wx, wy);
      this.scheduleFade();
      this.hoverIdx = -1;
    } else {
      Logger.info('dockUp type=' + event.type, 'ui');
      this.scheduleFade();
      this.hoverIdx = -1;
    }
  }

  @Builder
  dockItem(item: RailItem, idx: number) {
    Column({ space: 3 }) {
      // 图标与文字钉死高度后垂直居中：字符字形自带行高差异（›_ 比 ⇄ 高），
      // 靠内容撑高会让每个条目的文字基线错位，看起来一高一矮不整齐
      this.navIcon(item, 17, 24);
      Text(item.label)
        .fontSize(scaledFont(9.5, this.fontScale))
        .height(13)
        .textAlign(TextAlign.Center)
        .fontColor(this.active === item.id ? $r('app.color.accent') : $r('app.color.text_tertiary'))
        .textShadow(this.active === item.id
          ? [{ radius: 4, color: GlassTokens.glow(), offsetX: 0, offsetY: 0 }]
          : [])
        .animation({ duration: 200, curve: Curve.Friction })
    }
    .layoutWeight(1)
    .height('100%')
    .justifyContent(FlexAlign.Center)
    .borderRadius(26)
    // 图标与文字始终保持原尺寸：宽增高压作用在 dock 容器本身（见 build
    // 里的沙漏裁剪），这里不再 scale 内容，否则字形被压扁、命中推断也漂移。
    // 激活态的发光已经落到图标/文字本体（navIcon + label 的 textShadow）。
    // 点按选择统一收口到 glassDock 的 onTouch Up（selectAt）：不能在这里再挂
    // onClick——click 手势自带滑动容差，手指在 dock 上小距离滑动后松开时
    // click 仍会触发「按下位置」的条目，而松手点已经落在另一个 tab 上，且
    // click 在 Up 之后到达，会把 selectAt 按松手位置选好的 tab 覆盖回按下
    // 位置（实测滑动松开后激活的 tab 不对）。选择来源只有 selectAt 一个，
    // 点按（Up 命中即点按）与滑动行为天然一致。
    .id('dock_' + item.id)
  }

  build() {
    Column() {
      Stack({ alignContent: Alignment.Start }) {
        // 滑动光效：官方 Particle 双层发光（柔光晕 + 亮核），覆盖在胶囊之上、
        // 命中测试关闭。高斯色场 + 透明度/缩放曲线让光尘扩散消散，比手绘
        // 白点更有体积感；松手 emitRate 归零，空闲期零粒子、零合成开销。
        DockParticles({
          canvasWidth: this.canvasW,
          canvasHeight: this.canvasH,
          emitting: this.glowOpacity > 0,
          emitSeq: this.emitSeq,
          emitActive: this.emitActive,
          emitX: this.emitX,
          emitY: this.emitY,
          emitDx: this.emitDx,
          emitDy: this.emitDy,
          burstSeq: this.burstSeq,
          burstToX: this.burstToX,
          burstToY: this.burstToY
        })
        .width(this.canvasW)
        .height(this.canvasH)

        // 导航条目：铺在光斑之上。胶囊占屏宽约 3/4（拇指友好且不显空旷），
        // 条目在 Row 里 layoutWeight(1) 均分——保持等宽是 selectAt
        // 「相邻 windowOffset 之差即条目宽度」命中推断的前提
        Row() {
          ForEach(this.items, (item: RailItem, idx: number) => {
            this.dockItem(item, idx)
          }, (item: RailItem) => item.id)
        }
        .width('100%')
        .height('100%')
        .padding({ left: 6, right: 6 })
      }
      // 揉面：整个 dock 连同里面的图标文字一起被按下、压扁、下沉、随拖动
      // 倾斜——形变施加在容器上，内容层不反向抵消，才有「整体被揉动」的观感。
      .width('75%')
      .height(60)
      .borderRadius(GlassTokens.radiusPill())
      .scale({ x: 1 + 0.04 * this.pinchStrength, y: 1 - 0.16 * this.pinchStrength })
      .translate({ y: 5 * this.pinchStrength })
      .rotate({ angle: 6 * this.kneadTilt, centerX: '50%', centerY: '50%' })
      .animation({ duration: 180, curve: curves.springMotion(0.34, 0.68) })
      .id('glassDock')
      // backdropBlur 只对「身后的内容」起效；透明度越高越要靠它把透上来的
      // 内容磨成朦胧的光斑，而不是清晰的文字。色值统一走 GlassTokens，
      // 与文件夹头/键树目录同源，改主题只改一处
      .linearGradient({
        angle: 180,
        colors: [
          [GlassTokens.lume(), 0],
          [GlassTokens.body(), 0.28],
          [GlassTokens.body(), 0.66],
          [GlassTokens.shade(), 1]
        ]
      })
      .backdropBlur(18)
      .border({ width: GlassTokens.stroke(), color: GlassTokens.rim() })
      .shadow({ radius: 22, color: GlassTokens.shadow(), offsetX: 0, offsetY: 8 })
      // 裁掉溢出的粒子，光斑贴边时被截住的渐变正好把那段边缘照亮。
      // 不用 clipShape：手机模拟器上 PathShape 裁剪会把整个胶囊画空（残影）。
      .clip(true)
      // 胶囊宽度变化（首帧布局/旋转/滑动变宽）时同步粒子画布尺寸与焦点几何
      .onAreaChange((_o: Area, nv: Area) => {
        this.dockW = nv.width as number;
        this.canvasW = nv.width as number;
        this.canvasH = nv.height as number;
      })
      // 触屏：按下即出现、移动即跟随、抬起后延迟淡出；滑动过不切页
      .onTouch((event: TouchEvent) => {
        this.handleTouch(event);
      })
      // dock 内层拖动手势：没有它，dock 上的左右滑动会被内容层的全局横滑
      // 手势抢先识别，dock 的触摸序列以 Cancel 收场——selectAt 拿不到 Up，
      // 松手时激活的 tab 是全局手势按方向切出来的相邻项而不是松手位置
      // （实测从终端滑到设置松开，激活的是终端）。内层手势优先参与竞争，
      // All 方向把横滑/竖滑全局手势都挡在 dock 之外；拖动中 touch 已
      // Cancel，位置改由 pan 位移 + 按下起点推算，选择仍收口到 selectAt。
      .gesture(PanGesture({ fingers: 1, direction: PanDirection.All, distance: 5 })
        .onActionUpdate((event: GestureEvent) => {
          const wx: number = this.panBaseX + event.offsetX;
          const wy: number = this.panBaseY + event.offsetY;
          this.showGlow(wx, wy);
          this.hoverIdx = this.hitIndex(wx, wy);
        })
        .onActionEnd(() => {
          this.selectAt(this.lastWX, this.lastWY);
          this.scheduleFade();
          this.hoverIdx = -1;
        })
        .onActionCancel(() => {
          this.scheduleFade();
          this.hoverIdx = -1;
        }))
      // 鼠标：悬停滑动即出现并放大覆盖的条目，按下拖动同样跟随，
      // 松开时命中选页，移出淡出并取消放大
      .onMouse((event: MouseEvent) => {
        if (event.action === MouseAction.Move || event.action === MouseAction.Press) {
          this.showGlow(event.windowX, event.windowY);
          this.hoverIdx = this.hitIndex(event.windowX, event.windowY);
        } else if (event.action === MouseAction.Release) {
          this.selectAt(event.windowX, event.windowY);
          this.scheduleFade();
        }
      })
      .onHover((isHover: boolean) => {
        if (!isHover) {
          this.scheduleFade();
          this.hoverIdx = -1;
        }
      })
    }
    .width('100%')
    .padding({ left: 14, right: 14, bottom: 10 })
  }
}

/**
 * 展开/收起的折线箭头。
 *
 * 不用字符「▸」：字形跟着字体走，转起来重心还会飘，跟旁边的计数挨太近时
 * 两个东西看着像叠在一起。画出来的小折线尺寸固定、居中可控。
 */
@Component
export struct Chevron {
  @StorageLink(FONT_SCALE_KEY) private fontScale: number = 1.0;
  @Prop open: boolean = false;
  /** 折线边长。属性名不能叫 size：CustomComponent 基类已经有同名的 size。 */
  @Prop arm: number = 8;
  @Prop color: ResourceColor = $r('app.color.text_tertiary');
  @Prop strokeWidth: number = 1.6;

  build() {
    Stack() {
      Line()
        .width(this.arm + 2)
        .height(this.arm + 2)
        .startPoint([1, 1])
        .endPoint([this.arm + 1, this.arm / 2 + 1])
        .stroke(this.color)
        .strokeWidth(this.strokeWidth)
        .strokeLineCap(LineCapStyle.Round)
      Line()
        .width(this.arm + 2)
        .height(this.arm + 2)
        .startPoint([this.arm + 1, this.arm / 2 + 1])
        .endPoint([1, this.arm + 1])
        .stroke(this.color)
        .strokeWidth(this.strokeWidth)
        .strokeLineCap(LineCapStyle.Round)
    }
    .width(this.arm + 2)
    .height(this.arm + 2)
    .rotate({ angle: this.open ? 90 : 0, centerX: '50%', centerY: '50%' })
    .animation({ duration: 200, curve: Curve.EaseInOut })
  }
}

/**
 * 绘制的文件夹图标（替换字符「▣」）。
 *
 * 三层叠出立体感：展开时中间露出一截「纸」表示打开，闭合时只有
 * 标签 + 渐变盒体。字符图标在不同字体下形状不可控，画出来的形状
 * 深浅主题都稳定。
 */
@Component
export struct FolderIcon {
  @StorageLink(FONT_SCALE_KEY) private fontScale: number = 1.0;
  @Prop expanded: boolean = false;

  build() {
    // 扁平化：图标只用实色造型，展开态靠「纸片」换成主题色表达状态。
    // 不再叠径向辉光—— chrome 保持安静，亮点留给值内容。
    Stack({ alignContent: Alignment.Center }) {
      Stack({ alignContent: Alignment.TopStart }) {
        // 标签
        Column()
          .width(8.5)
          .height(5)
          .borderRadius({ topLeft: 2.5, topRight: 1.5 })
          .backgroundColor(GlassTokens.iconDeep())
        // 盒体
        Column()
          .width(19)
          .height(10)
          .borderRadius({ topRight: 2.5, bottomLeft: 2.5, bottomRight: 2.5 })
          .linearGradient({
            angle: 180,
            colors: [
              [GlassTokens.iconBody(), 0],
              [GlassTokens.iconDeep(), 1]
            ]
          })
          .offset({ y: 5 })
        // 展开时的开口：一条主题色横带，像抽屉拉开露出的内衬。
        // 用扁实心色而不是发光——展开状态一眼可读，又不给 chrome 加高光。
        if (this.expanded) {
          Column()
            .width(13)
            .height(3)
            .borderRadius(1.5)
            .backgroundColor(GlassTokens.accent())
            .offset({ x: 3, y: 6.5 })
        }
      }
      .width(19)
      .height(15)
    }
    .width(19)
    .height(15)
    .clip(false)
  }
}

/**
 * 手风琴文件夹的分组头。
 *
 * 扁平化：折叠时是安静的细线条，展开时只换一层极淡主题色实底 + 一道细描边，
 * 状态由图标纸片、计数与箭头的主题色表达——不再用径向辉光、整行渐变亮面
 * 或投影，避免 chrome 抢了值内容的戏。右侧计数是纯文字固定槽位，箭头是
 * 手绘折线，三个控件之间留足间距。
 */
@Component
export struct FolderHeader {
  @StorageLink(FONT_SCALE_KEY) private fontScale: number = 1.0;
  @Prop title: string = '';
  @Prop count: number = 0;
  @Prop expanded: boolean = false;
  @Prop dragOver: boolean = false;
  /** 嵌套深度：顶层 0。缩进量按层数递增，让层级一眼可读。 */
  @Prop depth: number = 0;
  /** 分组菜单（重命名/删除）。为空则不显示菜单按钮。 */
  onMenu: () => void = () => {
  };
  onToggle: () => void = () => {
  };
  /**
   * 菜单按钮的点击不能连带触发整行的展开/收起。
   *
   * 子控件的点击会冒泡到父级，ArkUI 没有「阻止冒泡」的开关，只能用一个标记
   * 让父级认出这次点击不是开合。定时清掉是为了防止标记残留吞掉下一次点击。
   */
  private suppressToggle: boolean = false;

  build() {
    Row({ space: 8 }) {
      FolderIcon({ expanded: this.expanded })
      Text(this.title)
        .fontSize(scaledFont(12.5, this.fontScale))
        .fontWeight(FontWeight.Medium)
        .fontColor($r('app.color.text_primary'))
        .layoutWeight(1)
        .maxLines(1)
        .textOverflow({ overflow: TextOverflow.Ellipsis })
      // 右侧一组：计数、箭头、菜单。
      // 计数原来是带底色的胶囊，紧挨着箭头时两个色块糊在一起像叠了，
      // 现在退回纯文字并占一个固定槽位，箭头改手绘折线，组内留足间距
      Row({ space: 10 }) {
        Text(this.count.toString())
          .fontSize(scaledFont(10, this.fontScale))
          .fontWeight(FontWeight.Medium)
          .fontColor($r('app.color.text_secondary'))
          .width(18)
          .textAlign(TextAlign.Center)
        Chevron({
          open: this.expanded,
          color: this.expanded || this.dragOver
            ? $r('app.color.accent') : $r('app.color.text_tertiary')
        })
        // 分组菜单：重命名与删除分组。分组是独立实体，这两件事只能从分组本身发起
        Text('⋯')
          .fontSize(scaledFont(13, this.fontScale))
          .fontWeight(FontWeight.Bold)
          .width(18)
          .height(18)
          .textAlign(TextAlign.Center)
          .fontColor(this.expanded || this.dragOver
            ? $r('app.color.accent') : $r('app.color.text_tertiary'))
          .onClick(() => {
            this.suppressToggle = true;
            this.onMenu();
            setTimeout(() => {
              this.suppressToggle = false;
            }, 120);
          })
      }
      .alignItems(VerticalAlign.Center)
    }
    .width('100%')
    .height(38)
    .alignItems(VerticalAlign.Center)
    .padding({ left: 10 + this.depth * 16, right: 7 })
    .borderRadius(GlassTokens.radiusCard())
    // 扁平实底：折叠态透明，展开/拖入态只换一层极淡主题色，不做渐变亮面
    .backgroundColor(this.expanded || this.dragOver
      ? GlassTokens.washSoft() : Color.Transparent)
    .border({
      width: GlassTokens.stroke(),
      color: this.dragOver
        ? GlassTokens.accent()
        : (this.expanded ? GlassTokens.washRim() : GlassTokens.rim())
    })
    .animation({ duration: 180, curve: Curve.EaseInOut })
    .onClick(() => {
      // 菜单按钮的那次点击不算开合
      if (this.suppressToggle) {
        this.suppressToggle = false;
        return;
      }
      this.onToggle();
    })
  }
}

@Component
export struct EmptyState {
  @StorageLink(FONT_SCALE_KEY) private fontScale: number = 1.0;
  @Prop glyph: string = '⌗';
  @Prop title: string = '';
  @Prop detail: string = '';
  @Prop actionText: string = '';
  @Prop secondaryText: string = '';
  onAction: () => void = () => {
  };
  onSecondary: () => void = () => {
  };

  build() {
    Column({ space: 8 }) {
      Text(this.glyph)
        .fontSize(scaledFont(28, this.fontScale))
        .fontColor($r('app.color.text_tertiary'))
      Text(this.title)
        .fontSize(scaledFont(14, this.fontScale))
        .fontWeight(FontWeight.Medium)
        .fontColor($r('app.color.text_primary'))
        .textAlign(TextAlign.Center)
      if (this.detail.length > 0) {
        Text(this.detail)
          .fontSize(scaledFont(11.5, this.fontScale))
          .fontColor($r('app.color.text_secondary'))
          .textAlign(TextAlign.Center)
          .maxLines(4)
          .lineHeight(18)
          .constraintSize({ maxWidth: 360 })
      }
      Row({ space: 8 }) {
        if (this.actionText.length > 0) {
          Button(this.actionText)
            .height(32)
            .fontSize(scaledFont(12, this.fontScale))
            .onClick(() => this.onAction())
        }
        if (this.secondaryText.length > 0) {
          Button(this.secondaryText)
            .height(32)
            .fontSize(scaledFont(12, this.fontScale))
            .backgroundColor($r('app.color.bg_surface_tertiary'))
            .fontColor($r('app.color.text_primary'))
            .onClick(() => this.onSecondary())
        }
      }
      .margin({ top: 4 })
    }
    .width('100%')
    .height('100%')
    .justifyContent(FlexAlign.Center)
    .padding(16)
  }
}

/** 连接失败/读取失败的提示条，带重试入口。 */
@Component
export struct ErrorBanner {
  @StorageLink(FONT_SCALE_KEY) private fontScale: number = 1.0;
  @Prop text: string = '';
  @Prop actionText: string = '重试';
  @Prop dismissable: boolean = false;
  onAction: () => void = () => {
  };
  onDismiss: () => void = () => {
  };

  build() {
    Row({ space: 8 }) {
      Text('!')
        .fontSize(scaledFont(11, this.fontScale))
        .fontWeight(FontWeight.Bold)
        .width(16)
        .height(16)
        .textAlign(TextAlign.Center)
        .borderRadius(8)
        .fontColor($r('app.color.danger'))
        .backgroundColor($r('app.color.bg_surface'))
      Text(this.text)
        .fontSize(scaledFont(11, this.fontScale))
        .fontColor($r('app.color.danger'))
        .layoutWeight(1)
        .maxLines(3)
      if (this.actionText.length > 0) {
        Text(this.actionText)
          .fontSize(scaledFont(11, this.fontScale))
          .fontWeight(FontWeight.Medium)
          .fontColor($r('app.color.accent'))
          .onClick(() => this.onAction())
      }
      if (this.dismissable) {
        Text('×')
          .fontSize(scaledFont(13, this.fontScale))
          .fontColor($r('app.color.danger'))
          .onClick(() => this.onDismiss())
      }
    }
    .width('100%')
    .padding({ left: 10, right: 10, top: 7, bottom: 7 })
    .backgroundColor($r('app.color.warning_soft'))
    .border({ width: { bottom: 1 }, color: $r('app.color.warning_border') })
  }
}

/**
 * 三栏之间的可拖拽分隔条。
 *
 * PanGesture 给的是「从按下算起」的累计位移，这里换成增量再交给父组件，
 * 父组件只管把新宽度夹到合法区间——否则快速拖动时宽度会按累计值反复跳。
 */
@Component
export struct SplitHandle {
  @StorageLink(FONT_SCALE_KEY) private fontScale: number = 1.0;
  /** 供自动化定位分隔条；界面本身不依赖这个 id。 */
  @Prop handleId: string = '';
  /** 当前被拖拽那一栏的宽度（vp），作为拖拽起点。 */
  @Prop paneWidth: number = 216;
  @State private dragging: boolean = false;
  private grabX: number = 0;
  private grabWidth: number = 0;
  onResize: (widthVp: number) => void = () => {
  };

  build() {
    Column() {
      Divider()
        .vertical(true)
        .color(this.dragging ? $r('app.color.accent') : $r('app.color.border_default'))
        .strokeWidth(1)
    }
    .id(this.handleId)
    .width(9)
    .height('100%')
    .justifyContent(FlexAlign.Center)
    .backgroundColor(this.dragging ? $r('app.color.accent_soft') : $r('app.color.bg_surface'))
    // 用绝对坐标算新宽度，而不是累加 PanGesture 的 offsetX：
    // offsetX 在不同设备上单位与符号约定不一致（实测模拟器上会把右拖算成左拖），
    // 累加一次就会朝着反方向跑；绝对坐标没有这个问题，也不怕丢事件
    .onTouch((event: TouchEvent) => {
      if (event.touches.length === 0) {
        this.dragging = false;
        return;
      }
      const point: TouchObject = event.touches[0];
      if (event.type === TouchType.Down) {
        this.grabX = point.windowX;
        this.grabWidth = this.paneWidth;
        this.dragging = true;
      } else if (event.type === TouchType.Move) {
        this.onResize(this.grabWidth + (point.windowX - this.grabX));
      } else {
        this.dragging = false;
      }
    })
  }
}
