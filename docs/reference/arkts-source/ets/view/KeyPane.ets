import { FONT_SCALE_KEY, scaledFont } from '../format/FontScale';
import { KeyDataSource } from '../shell/KeyDataSource';
import { KeyListModel, KeyRow } from '../shell/KeyListModel';
import {
  TREE_ROW_GROUP, TreeRow, isExpanded, accordionToggle, keyPrefixOf
} from '../shell/KeyTree';
import { TreeDataSource } from '../shell/TreeDataSource';
import { KeyTreeEngine } from '../shell/KeyTreeEngine';
import { Chevron, EmptyState, FolderIcon } from './ShellParts';
import { GlassTokens } from './GlassTokens';
import {
  CONTROL_H, ROW_H, RADIUS_MICRO, RADIUS_CONTROL, ICON_SLOT_W, COUNT_SLOT_W
} from './UiMetrics';
import {
  ACTIVE_OVERLAY_KEY, OVERLAY_NONE, OVERLAY_CONTEXT, claimOverlay, releaseOverlay
} from './OverlayFrame';
import pasteboard from '@ohos.pasteboard';
import { componentUtils } from '@kit.ArkUI';
import { Logger } from '../common/logger/Logger';
import { toastDone, toastFail } from './ActionToast';

/**
 * 键列表。
 *
 * 用 `LazyForEach` + `cachedCount`：10 万行时真正参与布局的只有视口内的
 * 十几行，滚动不需要遍历全表。行内不做任何字符串拼接之外的计算——
 * 每个可见行每帧都算一次类型映射，十行就是十次，看起来不多，
 * 但滚动时的掉帧往往就出在这种地方。
 */
function typeColor(type: string): ResourceColor {
  if (type === 'string') {
    return $r('app.color.type_string');
  }
  if (type === 'hash') {
    return $r('app.color.type_hash');
  }
  if (type === 'list') {
    return $r('app.color.type_list');
  }
  if (type === 'set') {
    return $r('app.color.type_set');
  }
  if (type === 'zset') {
    return $r('app.color.type_zset');
  }
  if (type === 'stream') {
    return $r('app.color.type_stream');
  }
  return $r('app.color.text_tertiary');
}

/** 未传数据源时用的空源：`LazyForEach` 不接受 null，也不想在 build 里写分支。 */
const EMPTY_SOURCE: KeyDataSource = new KeyDataSource(new KeyListModel());

@Component
export struct KeyPane {
  @StorageLink(FONT_SCALE_KEY) private fontScale: number = 1.0;
  /** 永远非空：空列表也是一种数据源，省掉 build 里的 null 分支。 */
  source: KeyDataSource = EMPTY_SOURCE;
  @Prop @Watch('onTotalChanged') total: number = 0;
  @Prop selectedKey: string = '';
  @Prop loading: boolean = false;
  @Prop demo: boolean = false;
  @Prop eof: boolean = false;
  /** 键名过滤：普通关键字本地过滤，通配符由外壳转成 SCAN MATCH 重扫。 */
  @Prop @Watch('onFilterChanged') filter: string = '';
  /** 只读连接下删除入口禁用，避免用户点了才收到出口拦截。 */
  @Prop readOnly: boolean = false;
  @Prop restoreIndex: number = 0;
  /** 悬浮导航遮住的底部高度；滚动到底时给末项留位，滚动中内容仍从玻璃后透上来。 */
  @Prop bottomInset: number = 0;
  @Prop treeMode: boolean = false;
  /** 展开的目录内部路径；放父组件里，进值详情再返回不会折叠回去。 */
  @Prop expandedPaths: string[] = [];
  @Prop emptyTitle: string = '这里还没有键';
  @Prop emptyDetail: string = '';
  /**
   * 加载失败的原文。有值时压过空态：扫描失败和「库真的是空的」在界面上
   * 都是零行，混在一起用户会跑去服务端白查一圈。
   */
  @Prop error: string = '';
  onSelect: (key: string) => void = () => {
  };
  onRefresh: () => void = () => {
  };
  onLoadMore: () => void = () => {
  };
  onScrollTop: (first: number) => void = () => {
  };
  onTreeModeChange: (enabled: boolean) => void = () => {
  };
  onExpandChange: (paths: string[]) => void = () => {
  };
  /** 左滑删除一个键（真实连接走 DEL，演示数据直接摘行）。 */
  onDeleteKey: (key: string) => void = () => {
  };
  onFilterChange: (text: string) => void = () => {
  };

  private treeDataSource: TreeDataSource = new TreeDataSource();
  /**
   * 列表是否被用户真正滚动过。
   *
   * `onReachEnd` 在内容不足一屏时也会立即触发：不设这道闸，打开 20 万键的库
   * 就会不停自动翻页（每页还要 TYPE/TTL 批量），主线程很快被喂到假死。
   * 首屏按需翻页交给页脚点击。
   */
  private scrollTouched: boolean = false;
  private treeStamp: string = '';
  /** 异步预计算的序号：快速连点目录时只接受最后一次结果。 */
  private treeSeq: number = 0;
  /** 过滤后的快照：只用于展示，原模型仍保留完整扫描游标。 */
  private filteredSource: KeyDataSource = EMPTY_SOURCE;
  /**
   * PC 右键菜单的目标行。
   *
   * 关键坑（实机验证）：受控 bindMenu/bindContextMenu 挂在 LazyForEach 的
   * ListItem 上时，isShow 不会随 @State 变化重求值——菜单永远弹不出来。
   * 手势版 ResponseType.RightClick 在 PC 模拟器上也不触发。
   * 唯一可靠的方案：菜单挂到 build 顶层（已验证顶层受控 bindMenu 正常），
   * 这里存目标行，onMouse 捕获右键后赋值，顶层的 bindMenu 据此渲染。
   */
  @State private ctxKeyRow: KeyRow | null = null;
  @State private ctxGroupRow: TreeRow | null = null;
  @State private ctxMenuShow: boolean = false;
  /**
   * 菜单锚点（相对本面板左上角，vp）。受控 bindMenu 挂在 build 外框，默认
   * placement=BottomLeft 会把菜单压到面板左下；右键时记下鼠标在本面板内的
   * 坐标，用 anchorPosition 让菜单精确落在鼠标处。
   */
  @State private ctxAnchorX: number = 0;
  @State private ctxAnchorY: number = 0;
  /** 右键菜单与库下拉/刷新菜单共用一把锁，避免两类菜单叠在一起。 */
  @StorageLink(ACTIVE_OVERLAY_KEY) @Watch('onActiveOverlayChanged')
  private activeOverlay: string = OVERLAY_NONE;
  /** 键鼠悬停/键盘焦点共用的行高亮：触控点按不会写这个状态。 */
  @State private hoveredKey: string = '';

  /**
   * 键总数变化（左滑删除等）后重建树的投影。
   *
   * LazyForEach 不会因为 @Prop 更新就重新求值数据源表达式，必须显式
   * 调 applyTree（与展开路径变化时的处理一致），否则被删的键行会
   * 以残影留在树上。
   */
  private onTotalChanged(): void {
    this.rebuildFiltered();
    this.treeStamp = '';
    this.applyTree(this.expandedPaths);
  }

  /** 过滤条件变化只重建本地快照，不发任何命令。 */
  private onFilterChanged(): void {
    this.rebuildFiltered();
    this.treeStamp = '';
    this.applyTree(this.expandedPaths);
  }

  private rebuildFiltered(): void {
    if (this.filter.length === 0) {
      this.filteredSource = this.source;
    } else {
      this.filteredSource = new KeyDataSource(this.source.model.filteredBy(this.filter));
    }
  }

  private visibleSource(): KeyDataSource {
    return this.filter.length > 0 ? this.filteredSource : this.source;
  }

  /**
   * 当前可见行数。
   *
   * 直接调 `model.totalCount()` 在界面上是读不到更新的：它是普通对象的方法，
   * ArkUI 不会把它登记成依赖，模型重置后表头会一直停在旧数字上（实例：断线
   * 重扫失败后表头还写着 5，列表下方却已经是「键列表没加载出来」）。走 @Prop
   * `total` 与 `filter` 这两个观察得到的状态，表头才会跟着模型一起动。
   */
  private visibleCount(): number {
    return this.filter.length > 0 ? this.filteredSource.model.totalCount() : this.total;
  }

  /**
   * 树的投影只在「数据量或展开状态变了」时重算。
   *
   * 不能用 @State 存这棵树的行数：10 万键时每帧重建会让滚动立刻卡住。
   * 这里在 LazyForEach 求值的那一刻按需重建一次，滚动过程 stamp 不变。
   */
  private treeSource(): TreeDataSource {
    this.applyTree(this.expandedPaths);
    return this.treeDataSource;
  }

  /**
   * 用给定的展开路径重建树行。
   *
   * 点击目录时必须自己调用一次：`@Prop expandedPaths` 更新后 ArkUI 不一定会
   * 重新求值 LazyForEach 的数据源表达式，只靠 build 里的 treeSource() 会
   * 出现「箭头已经朝下、子目录却还看不到」。通知必须延后，同步通知会重入 build。
   */
  private applyTree(paths: string[]): void {
    const stamp: string = this.filter + '|' + this.total.toString() + '|' +
      this.visibleSource().model.pages.toString() + '|' + paths.join('|');
    if (stamp === this.treeStamp && this.treeDataSource.totalCount() > 0) {
      return;
    }
    this.treeStamp = stamp;
    this.treeSeq += 1;
    const seq: number = this.treeSeq;
    const rows: KeyRow[] = this.visibleSource().model.all();
    KeyTreeEngine.flatten(rows, paths).then((flat: TreeRow[]) => {
      if (seq !== this.treeSeq) {
        return;
      }
      this.treeDataSource.replaceSilent(flat);
      setTimeout(() => this.treeDataSource.reload(), 0);
    }).catch((_err: Error): void => {
      // 计算失败保留旧树：筛选/刷新失败时列表不闪空
    });
  }

  /**
   * 顶层右键菜单：按当前目标渲染键行或目录行的操作。
   * 挂在 build 最外层（非 LazyForEach 内），isShow 由 @State 驱动，实机验证可靠。
   */
  @Builder
  topMenu() {
    Menu() {
      if (this.ctxGroupRow !== null) {
        MenuItem({ content: isExpanded(this.expandedPaths, this.ctxGroupRow!.path) ? '折叠目录' : '展开目录' })
          .onClick(() => {
            const row = this.ctxGroupRow!;
            this.closeCtxMenu();
            this.toggleGroup(row);
          })
        MenuItem({ content: '复制目录前缀' })
          .onClick(() => {
            const prefix = keyPrefixOf(this.ctxGroupRow!.path);
            this.closeCtxMenu();
            try {
              pasteboard.getSystemPasteboard().setDataSync(
                pasteboard.createData(pasteboard.MIMETYPE_TEXT_PLAIN, prefix));
              toastDone('已复制目录前缀');
            } catch (err) {
              Logger.warn('复制目录前缀失败：' + (err as Error).message, 'ui');
              toastFail('复制目录前缀失败：' + (err as Error).message);
            }
          })
        MenuItem({ content: '只看此目录' })
          .onClick(() => {
            const prefix = keyPrefixOf(this.ctxGroupRow!.path);
            this.closeCtxMenu();
            this.onFilterChange(prefix);
          })
      } else if (this.ctxKeyRow !== null) {
        MenuItem({ content: '打开' })
          .onClick(() => {
            const key = this.ctxKeyRow!.key;
            this.closeCtxMenu();
            this.onSelect(key);
          })
        MenuItem({ content: '复制键名' })
          .onClick(() => {
            const key = this.ctxKeyRow!.key;
            this.closeCtxMenu();
            try {
              pasteboard.getSystemPasteboard().setDataSync(
                pasteboard.createData(pasteboard.MIMETYPE_TEXT_PLAIN, key));
              toastDone('已复制键名');
            } catch (err) {
              Logger.warn('复制键名失败：' + (err as Error).message, 'ui');
              toastFail('复制键名失败：' + (err as Error).message);
            }
          })
        if (!this.readOnly) {
          MenuItem({ content: '删除键' })
            .contentFontColor($r('app.color.danger'))
            .onClick(() => {
              const key = this.ctxKeyRow!.key;
              this.closeCtxMenu();
              this.onDeleteKey(key);
            })
        }
      }
    }
    // Menu 默认 16fp，比界面文字（10-12.5fp）大一圈；统一到正文档并跟随全局字号
    .font({ size: scaledFont(11, this.fontScale) })
  }

  /** 库下拉或刷新菜单拿到锁时，右键菜单立即收起。 */
  private onActiveOverlayChanged(): void {
    if (this.activeOverlay !== OVERLAY_CONTEXT && this.ctxMenuShow) {
      this.closeCtxMenu();
    }
  }

  private closeCtxMenu(): void {
    this.ctxMenuShow = false;
    this.ctxKeyRow = null;
    this.ctxGroupRow = null;
    releaseOverlay(OVERLAY_CONTEXT);
  }

  /**
   * 行内 onMouse：右键（模拟器 button=2 / 真机 MouseButton.Right=1）时把目标行
   * 交给顶层受控菜单。只接受按下或松开，忽略 Move，避免右键按住拖动反复弹。
   */
  private onRowMouse(event: MouseEvent, keyRow: KeyRow | null, groupRow: TreeRow | null): void {
    const right: boolean = event.button === MouseButton.Right || event.button === 2;
    const click: boolean = event.action === MouseAction.Press || event.action === MouseAction.Release;
    if (right && click) {
      if (!claimOverlay(OVERLAY_CONTEXT)) {
        return;
      }
      this.ctxKeyRow = keyRow;
      this.ctxGroupRow = groupRow;
      this.updateAnchor(event);
      this.ctxMenuShow = true;
    }
  }

  /**
   * 记下鼠标相对本面板左上角的坐标，作为受控菜单的 anchorPosition。
   * windowX/Y 是相对窗口的坐标（vp），面板在窗口里的偏移用 getRectangleById
   * 取（px，需 px2vp）。相减得到面板内坐标；取不到时退回行内相对坐标。
   */
  private updateAnchor(event: MouseEvent): void {
    try {
      const rect: componentUtils.ComponentInfo = componentUtils.getRectangleById('key-pane-root');
      this.ctxAnchorX = Math.max(0, event.windowX - px2vp(rect.windowOffset.x));
      this.ctxAnchorY = Math.max(0, event.windowY - px2vp(rect.windowOffset.y));
    } catch (err) {
      this.ctxAnchorX = event.x;
      this.ctxAnchorY = event.y;
    }
  }

  /**
   * 键行右键/长按菜单。PC 鼠标没有左滑手势，删除键必须同时挂在菜单上，
   * 否则在电脑上除了键盘就没有任何入口能删。只读连接不显示删除项。
   */
  @Builder
  keyMenu(row: KeyRow) {
    Menu() {
      MenuItem({ content: '打开' })
        .onClick(() => this.onSelect(row.key))
      MenuItem({ content: '复制键名' })
        .onClick(() => {
          try {
            pasteboard.getSystemPasteboard().setDataSync(
              pasteboard.createData(pasteboard.MIMETYPE_TEXT_PLAIN, row.key));
            toastDone('已复制键名');
          } catch (err) {
            Logger.warn('复制键名失败：' + (err as Error).message, 'ui');
            toastFail('复制键名失败：' + (err as Error).message);
          }
        })
      if (!this.readOnly) {
        MenuItem({ content: '删除键' })
          .contentFontColor($r('app.color.danger'))
          .onClick(() => this.onDeleteKey(row.key))
      }
    }
  }

  /** 目录行右键/长按菜单：展开折叠、复制目录前缀、按目录过滤。 */
  @Builder
  groupMenu(row: TreeRow) {
    Menu() {
      MenuItem({ content: isExpanded(this.expandedPaths, row.path) ? '折叠目录' : '展开目录' })
        .onClick(() => this.toggleGroup(row))
      MenuItem({ content: '复制目录前缀' })
        .onClick(() => {
          try {
            pasteboard.getSystemPasteboard().setDataSync(
              pasteboard.createData(pasteboard.MIMETYPE_TEXT_PLAIN, keyPrefixOf(row.path)));
            toastDone('已复制目录前缀');
          } catch (err) {
            Logger.warn('复制目录前缀失败：' + (err as Error).message, 'ui');
            toastFail('复制目录前缀失败：' + (err as Error).message);
          }
        })
      MenuItem({ content: '只看此目录' })
        .onClick(() => this.onFilterChange(keyPrefixOf(row.path)))
    }
  }

  /** 目录开合：树是手风琴，点开一个收起同级；菜单与点击共用同一份逻辑。 */
  private toggleGroup(row: TreeRow): void {
    const next: string[] = accordionToggle(this.expandedPaths, row.path);
    animateTo({ duration: 200, curve: Curve.EaseInOut }, () => {
      this.onExpandChange(next);
      this.applyTree(next);
    });
  }

  @Builder
  rowOf(row: KeyRow, label: string = '') {
    Row({ space: 8 }) {
      // 图标固定占 16vp 槽位，类型色点只负责着色，不再靠自身宽度撑开行首。
      Column() {
        Circle()
          .width(6)
          .height(6)
          .fill(typeColor(row.type))
      }
      .width(ICON_SLOT_W)
      .justifyContent(FlexAlign.Center)
      Column({ space: 2 }) {
        Text(label.length > 0 ? label : row.key)
          .fontSize(scaledFont(12, this.fontScale))
          .fontFamily('HarmonyOS Sans Mono')
          .fontColor(this.selectedKey === row.key
            ? $r('app.color.accent') : $r('app.color.text_primary'))
          .maxLines(1)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
          .width('100%')
        Text(row.summary())
          .fontSize(scaledFont(10, this.fontScale))
          .fontColor($r('app.color.text_tertiary'))
          .maxLines(1)
          .width('100%')
      }
      .layoutWeight(1)
      .alignItems(HorizontalAlign.Start)

      if (row.ttl > 0) {
        Text('TTL')
          .fontSize(scaledFont(9, this.fontScale))
          .fontColor($r('app.color.warning'))
          .padding({ left: 4, right: 4, top: 1, bottom: 1 })
          .borderRadius(RADIUS_MICRO)
          .backgroundColor($r('app.color.warning_soft'))
      }
    }
    .width('100%')
    .height(ROW_H)
    .alignItems(VerticalAlign.Center)
    .padding({ left: 10, right: 10, top: 4, bottom: 4 })
    .borderRadius(RADIUS_CONTROL)
    .backgroundColor(this.selectedKey === row.key || this.hoveredKey === row.key
      ? $r('app.color.accent_soft') : Color.Transparent)
  }

  @Builder
  groupRow(row: TreeRow) {
    Row({ space: 8 }) {
      // 画出来的文件夹图标：展开时「纸片」转主题色表达状态，不叠辉光，
      // 与连接页共用同一份扁平实现
      FolderIcon({ expanded: isExpanded(this.expandedPaths, row.path) })
      Text(row.label)
        .fontSize(scaledFont(12, this.fontScale))
        .fontWeight(FontWeight.Medium)
        .fontColor($r('app.color.text_primary'))
        .layoutWeight(1)
        .maxLines(1)
        .textOverflow({ overflow: TextOverflow.Ellipsis })
      // 计数与箭头按文件夹标题栏的同一约定：计数纯文字占固定槽位、
      // 箭头用绘制折线，不挂实底胶囊、不用字符字形，两处看着是一家
      Text(row.count.toString())
        .fontSize(scaledFont(10, this.fontScale))
        .fontWeight(FontWeight.Medium)
        .fontColor(isExpanded(this.expandedPaths, row.path)
          ? GlassTokens.accent() : $r('app.color.text_secondary'))
        // 键树节点的子树计数可能是五位（10 万行压测下单目录 16667），
        // 不能照搬连接列表分组头的 18vp 个位数槽位，否则数字换行成两行
        .width(COUNT_SLOT_W)
        .textAlign(TextAlign.End)
        .maxLines(1)
      Chevron({
        open: isExpanded(this.expandedPaths, row.path),
        color: isExpanded(this.expandedPaths, row.path)
          ? GlassTokens.accent() : GlassTokens.inert()
      })
    }
    .width('100%')
    .height(ROW_H)
    .alignItems(VerticalAlign.Center)
    .padding({ left: 10 + row.depth * 14, right: 7 })
    .borderRadius(GlassTokens.radiusCard())
    // 扁平实底：展开时只换一层极淡主题色，不做渐变亮面，与连接页文件夹头一致
    .backgroundColor(isExpanded(this.expandedPaths, row.path)
      || this.hoveredKey === ('g:' + row.path)
      ? GlassTokens.washSoft() : Color.Transparent)
    .border({
      width: GlassTokens.stroke(),
      color: isExpanded(this.expandedPaths, row.path)
        ? GlassTokens.washRim() : GlassTokens.rim()
    })
    .animation({ duration: 180, curve: Curve.EaseInOut })
  }

  @Builder
  listFooter() {
    ListItem() {
      Row() {
        Text(this.eof ? '已到底' : (this.loading ? '加载中…' : '继续加载'))
          .fontSize(scaledFont(10.5, this.fontScale))
          .fontColor($r('app.color.text_tertiary'))
      }
      .width('100%')
      .height(ROW_H)
      .justifyContent(FlexAlign.Center)
      // 首屏不足一屏时不会触发 onReachEnd，翻页入口留给页脚点击
      .onClick(() => {
        if (!this.eof && !this.loading) {
          this.onLoadMore();
        }
      })
    }
  }

  /**
   * 玻璃导航让出的底部空间：必须是列表末尾的一行占位，而不是 List 的
   * padding——padding 会把视口裁短，内容永远到不了玻璃后面，透射效果
   * 就没了；占位行只在滚到底时才把末项托到玻璃上方。
   */
  @Builder
  glassSpacer() {
    ListItem() {
      Column()
    }
    .height(this.bottomInset)
  }

  /** 左滑露出的删除按钮：只读连接给出禁用态，不把拦截推迟到命令出口。 */
  @Builder
  deleteSwipe(key: string) {
    Row() {
      Text(this.readOnly ? '只读' : '删除')
        .fontSize(scaledFont(11, this.fontScale))
        .fontWeight(FontWeight.Medium)
        .fontColor(this.readOnly
          ? $r('app.color.text_tertiary') : $r('app.color.text_on_danger'))
    }
    .width(56)
    // 不能用 height('100%')：ListItem 高度由内容撑开时，swipe 组件参照
    // 父级量高度会拿到整个 List 的高度，渲染成贯穿全屏的红条
    .height(ROW_H)
    .justifyContent(FlexAlign.Center)
    .borderRadius(RADIUS_CONTROL)
    .backgroundColor(this.readOnly ? $r('app.color.bg_code') : $r('app.color.danger'))
    .onClick(() => {
      if (!this.readOnly) {
        this.onDeleteKey(key);
      }
    })
  }

  @Builder
  flatList() {
    List({ space: 0, initialIndex: this.restoreIndex }) {
      LazyForEach(this.visibleSource(), (row: KeyRow) => {
        ListItem() {
          this.rowOf(row)
        }
        .onClick(() => this.onSelect(row.key))
        .swipeAction({ end: this.deleteSwipe(row.key) })
        // 触屏长按与 PC 右键共用同一份操作入口，删除始终有第二条路。
        .bindContextMenu(() => {
          this.keyMenu(row);
        }, ResponseType.LongPress)
        // PC 右键：onMouse 捕获后交给顶层受控菜单。模拟器右键 button=2、真机=1，都认。
        .onMouse((event: MouseEvent) => this.onRowMouse(event, row, null))
        // 键鼠双态：hover 与键盘焦点共用同一行高亮；触控点按不走这两条回调。
        .onHover((isHover: boolean) => {
          this.hoveredKey = isHover ? row.key : '';
        })
        .focusable(true)
        .onFocus(() => {
          this.hoveredKey = row.key;
        })
        .onBlur(() => {
          this.hoveredKey = '';
        })
      }, (row: KeyRow) => row.key)
      this.listFooter()
      this.glassSpacer()
    }
    .cachedCount(10)
    .layoutWeight(1)
    .width('100%')
    .padding({ left: 6, right: 6 })
    .scrollBar(BarState.Auto)
    .onScrollIndex((first: number) => {
      if (first > 0) {
        this.scrollTouched = true;
      }
      this.onScrollTop(first);
    })
    .onReachEnd(() => {
      if (this.scrollTouched && !this.eof && !this.loading) {
        this.onLoadMore();
      }
    })
  }

  @Builder
  treeList() {
    List({ space: 0, initialIndex: this.restoreIndex }) {
      LazyForEach(this.treeSource(), (row: TreeRow) => {
        // 文件夹行与键行拆成两个分支：文件夹没有可删的键，干脆不挂
        // swipeAction——空 Builder 在树行的布局下会留下可见的残影。
        // 但 PC 鼠标右键菜单要有：展开折叠、复制前缀、按目录过滤都在这里。
        if (row.kind === TREE_ROW_GROUP) {
          ListItem() {
            this.groupRow(row)
          }
          .onClick(() => this.toggleGroup(row))
          .bindContextMenu(() => {
            this.groupMenu(row);
          }, ResponseType.LongPress)
          .onMouse((event: MouseEvent) => this.onRowMouse(event, null, row))
          .onHover((isHover: boolean) => {
            this.hoveredKey = isHover ? ('g:' + row.path) : '';
          })
          .focusable(true)
          .onFocus(() => {
            this.hoveredKey = 'g:' + row.path;
          })
          .onBlur(() => {
            this.hoveredKey = '';
          })
        } else if (row.row !== null) {
          ListItem() {
            this.rowOf(row.row!, row.label)
          }
          // 触屏上左滑删除要和点行进详情共存。9O.7 的单击被吞只在 PC 模拟器
          // 上复现过（PC 本来就不靠 swipe 删，删除走 onMouse 右键菜单），
          // 手机端实测两者可并存，因此把 swipe 加回来，传完整 key。
          .onClick(() => this.onSelect(row.fullKey))
          .swipeAction({ end: this.deleteSwipe(row.fullKey) })
          .bindContextMenu(() => {
            this.keyMenu(row.row!);
          }, ResponseType.LongPress)
          .onMouse((event: MouseEvent) => this.onRowMouse(event, row.row!, null))
          .onHover((isHover: boolean) => {
            this.hoveredKey = isHover ? row.fullKey : '';
          })
          .focusable(true)
          .onFocus(() => {
            this.hoveredKey = row.fullKey;
          })
          .onBlur(() => {
            this.hoveredKey = '';
          })
        }
      }, (row: TreeRow) => {
        // 计数进 key：分组行的子树计数随分页增长，key 不变时 LazyForEach
        // 会复用旧节点，行上的数字就停在首次渲染的值（实机复现：app 一直 401）。
        if (row.kind === TREE_ROW_GROUP) {
          return 'g:' + row.path + '#' + row.count.toString();
        }
        return 'k:' + row.fullKey;
      })
      this.listFooter()
      this.glassSpacer()
    }
    .cachedCount(10)
    .layoutWeight(1)
    .width('100%')
    .padding({ left: 6, right: 6 })
    .scrollBar(BarState.Auto)
    .onScrollIndex((first: number) => {
      if (first > 0) {
        this.scrollTouched = true;
      }
      this.onScrollTop(first);
    })
    .onReachEnd(() => {
      if (this.scrollTouched && !this.eof && !this.loading) {
        this.onLoadMore();
      }
    })
  }

  build() {
    Column() {
      Row({ space: 6 }) {
        Text('键')
          .fontSize(scaledFont(12.5, this.fontScale))
          .fontWeight(FontWeight.Medium)
          .fontColor($r('app.color.text_primary'))
        Text(this.visibleCount().toString())
          .fontSize(scaledFont(10.5, this.fontScale))
          .fontColor($r('app.color.text_tertiary'))
        if (this.demo) {
          Text('演示')
            .fontSize(scaledFont(9, this.fontScale))
            .fontColor($r('app.color.warning'))
            .padding({ left: 5, right: 5, top: 1, bottom: 1 })
            .borderRadius(RADIUS_MICRO)
            .backgroundColor($r('app.color.warning_soft'))
        }
        Blank()
        Text(this.treeMode ? '列表' : '树')
          .fontSize(scaledFont(11, this.fontScale))
          .fontColor($r('app.color.accent'))
          .padding({ left: 6, right: 6, top: 3, bottom: 3 })
          .onClick(() => {
            this.onTreeModeChange(!this.treeMode);
            this.applyTree(this.expandedPaths);
          })
        Text(this.loading ? '扫描中…' : '刷新')
          .fontSize(scaledFont(11, this.fontScale))
          .fontColor(this.loading ? $r('app.color.text_tertiary') : $r('app.color.accent'))
          .onClick(() => {
            if (!this.loading) {
              this.onRefresh();
            }
          })
      }
      .width('100%')
      .height(CONTROL_H)
      .padding({ left: 12, right: 12 })

      Row({ space: 8 }) {
        TextInput({ text: this.filter, placeholder: '过滤键名（含 * ? 走服务端 MATCH）' })
          .fontSize(scaledFont(11, this.fontScale))
          .placeholderFont({ size: 10, weight: FontWeight.Normal })
          .placeholderColor($r('app.color.text_tertiary'))
          .fontColor($r('app.color.text_primary'))
          .backgroundColor($r('app.color.bg_code'))
          .height(CONTROL_H)
          .layoutWeight(1)
          .onChange((value: string) => this.onFilterChange(value))
        if (this.filter.length > 0) {
          Text('清除')
            .fontSize(scaledFont(10.5, this.fontScale))
            .fontColor($r('app.color.accent'))
            .onClick(() => this.onFilterChange(''))
        }
      }
      .width('100%')
      .height(ROW_H)
      .padding({ left: 12, right: 12 })

      Divider().color($r('app.color.border_default')).strokeWidth(1)

      if (this.visibleSource().totalCount() === 0) {
        if (this.error.length > 0 && !this.loading) {
          EmptyState({
            glyph: '⚠',
            title: '键列表没加载出来',
            detail: this.error,
            actionText: '重试',
            onAction: () => this.onRefresh()
          })
        } else {
          EmptyState({
            glyph: '⌗',
            title: this.loading ? '正在扫描键…' : this.emptyTitle,
            detail: this.emptyDetail,
            actionText: ''
          })
        }
      } else if (this.treeMode) {
        this.treeList()
      } else {
        this.flatList()
      }
    }
    .width('100%')
    .height('100%')
    .id('key-pane-root')
    .backgroundColor($r('app.color.bg_surface'))
    .border({ width: { right: 1 }, color: $r('app.color.border_default') })
    // 顶层受控菜单：LazyForEach 行内的 bindMenu 不响应 @State，挂到这里才可靠。
    // anchorPosition 用右键时记下的鼠标坐标，让菜单落在鼠标处而非面板左下角。
    .bindMenu(this.ctxMenuShow, this.topMenu, {
      anchorPosition: { x: this.ctxAnchorX, y: this.ctxAnchorY },
      onDisappear: () => this.closeCtxMenu()
    })
  }
}
