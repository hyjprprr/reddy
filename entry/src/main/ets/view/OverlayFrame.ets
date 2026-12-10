/**
 * 轻量浮层与下拉的统一外壳。
 *
 * 顶栏库、终端库、刷新菜单过去各写一套：宽度 190/100%/154、行高 26/27、
 * cap 266/220/无、阴影色三处硬编码。这里的 DropdownPanel 只负责几何、
 * 主题和生命周期（点外部关闭），业务内容通过 @BuilderParam 注入，
 * 三处入口共用同一套度量，避免"同一份库数据两种长相"。
 *
 * 互斥用 AppStorage 的一个 key 表达：任意时刻最多一个轻量浮层。
 * 右键菜单（系统 bindMenu）也接入这个 key，所以库下拉不会和右键叠开。
 * 模态浮层（P2 的 ModalCard）属于更高层级，不参与这里的仲裁。
 */
import {
  BOTTOM_INSET_KEY,
  GAP_TIGHT,
  MODAL_FOOT_H,
  MODAL_HEAD_H,
  MODAL_MAX_H,
  PAD_MODAL,
  PAD_TIGHT,
  RADIUS_CARD,
  RADIUS_PANEL,
  VIEWPORT_INSET_V,
  W_DROPDOWN_DB,
  W_DIALOG_XLARGE,
  Z_DROPDOWN,
  Z_MODAL,
  capMenuHeight,
  capCenteredOverlayHeight,
  centeredOverlayBottomMargin
} from './UiMetrics';
import { GlassTokens } from './GlassTokens';
import { KEY_ESCAPE } from '../shell/Shortcuts';
import { componentUtils } from '@kit.ArkUI';
import { FONT_SCALE_KEY, scaledFont } from '../format/FontScale';

/** AppStorage 中当前持有的轻量浮层种类。 */
export const ACTIVE_OVERLAY_KEY: string = 'ui.activeOverlay';
export const OVERLAY_NONE: string = 'none';
export const OVERLAY_DB: string = 'db';
export const OVERLAY_REFRESH: string = 'refresh';
export const OVERLAY_CONTEXT: string = 'context';

/**
 * 抢注浮层：已有别的种类占用时返回 false，调用方必须放弃展开。
 * 同一种类重复抢注视为成功（幂等），便于反复点同一个胶囊。
 */
export function claimOverlay(kind: string): boolean {
  const current: string | undefined = AppStorage.get<string>(ACTIVE_OVERLAY_KEY);
  if (current !== undefined && current !== OVERLAY_NONE && current !== kind) {
    return false;
  }
  AppStorage.setOrCreate<string>(ACTIVE_OVERLAY_KEY, kind);
  return true;
}

/** 释放浮层：只清自己持有的锁，避免关掉别人刚抢到的浮层。 */
export function releaseOverlay(kind: string): void {
  const current: string | undefined = AppStorage.get<string>(ACTIVE_OVERLAY_KEY);
  if (current === kind) {
    AppStorage.setOrCreate<string>(ACTIVE_OVERLAY_KEY, OVERLAY_NONE);
  }
}

/**
 * 透明点击层（L0）。不遮暗背景——下拉是轻量操作，压暗会让列表内容
 * 在旁边变得不可读，也和模态遮罩（L1）的语义混淆。
 */
@Component
export struct MaskLayer {
  /** L0 透明（下拉）/ L1 半透明（模态）——同一点击语义，不同层级。 */
  @Prop dim: boolean = false;
  onDismiss: () => void = () => {
  };

  build() {
    Column()
      .width('100%')
      .height('100%')
      .backgroundColor(this.dim ? GlassTokens.overlayMask() : Color.Transparent)
      .onClick(() => this.onDismiss())
  }
}

// ---------------------------------------------------------------- 模态退出栈
//
// Esc 由根页面统一分发，但模态卡可能挂在根页、设置页或连接面板里。用模块级
// 栈登记每张卡的 dismiss 回调，按「后开先关」退出，避免多个浮层同时响应。
// 栈只放回调，不放组件引用——卡片消失时自身出栈，不会留下悬空引用。
const modalDismissStack: (() => void)[] = [];

export function pushModalDismiss(dismiss: () => void): void {
  modalDismissStack.push(dismiss);
}

export function popModalDismiss(dismiss: () => void): void {
  const at: number = modalDismissStack.indexOf(dismiss);
  if (at >= 0) {
    modalDismissStack.splice(at, 1);
  }
}

/** 有模态卡就退模态；返回 false 表示本层没有可退的，交给下一层。 */
export function dismissTopModal(): boolean {
  if (modalDismissStack.length <= 0) {
    return false;
  }
  const dismiss: () => void = modalDismissStack[modalDismissStack.length - 1];
  dismiss();
  return true;
}

export function hasOpenModal(): boolean {
  return modalDismissStack.length > 0;
}

/**
 * 下拉面板：透明点击层 + 锚点定位的卡片。
 *
 * 调用方负责把 panelWidth/panelHeight 按 UiMetrics 夹好（窄屏 cap、
 * 视口 92%），这里只保证度量与关闭行为一致。内容自带 Scroll 时，
 * 卡片固定高度 + clip(true) 会把滚动交给内部列表，不会撑破容器。
 */
@Component
export struct DropdownPanel {
  /** 面板宽度（vp），由调用方按视口夹好。 */
  @Prop panelWidth: number = W_DROPDOWN_DB;
  /** 面板高度（vp），由调用方按条目数封顶。 */
  @Prop panelHeight: number = capMenuHeight(0);
  /** 相对父容器的左上角坐标（vp）。 */
  @Prop anchorX: number = 8;
  @Prop anchorY: number = 0;
  /** 刷新菜单用 CARD 级圆角，库选择器同样收口到 12。 */
  @Prop radius: number = RADIUS_CARD;
  @BuilderParam content: () => void = this.emptyContent;
  onDismiss: () => void = () => {
  };

  /** @BuilderParam 的默认值必须是 @Builder 方法，普通箭头函数过不了编译。 */
  @Builder
  emptyContent() {
  }

  build() {
    Stack({ alignContent: Alignment.TopStart }) {
      MaskLayer({ onDismiss: () => this.onDismiss() })
      Column() {
        this.content()
      }
      .width(this.panelWidth)
      .height(this.panelHeight)
      // 上下 12 + 左右 8：垂直合计与 UiMetrics.MENU_PAD_V 一致，
      // capMenuHeight 的封顶计算才和实际内容高度对得上。
      .padding({ top: PAD_TIGHT + 4, bottom: PAD_TIGHT + 4, left: PAD_TIGHT, right: PAD_TIGHT })
      .backgroundColor($r('app.color.bg_surface'))
      .border({ width: 1, color: $r('app.color.border_strong') })
      .borderRadius(this.radius)
      .shadow({ radius: 12, color: GlassTokens.overlayShadow(), offsetY: 4 })
      .clip(true)
      .position({ x: this.anchorX, y: this.anchorY })
    }
    .width('100%')
    .height('100%')
    .zIndex(Z_DROPDOWN)
  }
}

/** 下拉列表行距：与 UiMetrics.capMenuHeight 的计算式保持一致。 */
export const DROPDOWN_ROW_SPACE: number = GAP_TIGHT;

/**
 * 模态卡：L1 半透明遮罩 + 居中卡片 + 统一头尾 + 内容区封顶滚动。
 *
 * 与 CustomDialogController 的分工：值查看/编辑、日志详情、连接信息这类
 * 「只读或自管理生命周期」的浮层走这里；带持久化与返回栈的表单仍留在
 * CustomDialogController，只统一几何与遮罩色（设计决策 3）。
 *
 * 卡片本体不接 onClick、不加 HitTestMode.Block：点外部关闭交给兄弟遮罩层，
 * 内部输入与按钮照常命中（9O.6 的坑）。
 */
@Component
export struct ModalCard {
  @StorageLink(FONT_SCALE_KEY) private fontScale: number = 1.0;
  @StorageProp(BOTTOM_INSET_KEY) private bottomInset: number = 0;
  @Prop title: string = '';
  /** 期望宽度；窄屏由 constraintSize 压到 92%。 */
  @Prop desiredWidth: number = W_DIALOG_XLARGE;
  /** 关闭按钮 id，同时是打开时的初始焦点。 */
  @Prop closeButtonId: string = 'modal-close-button';
  /** 关闭后归还焦点的控件 id；空串表示不归还。 */
  @Prop restoreFocusId: string = '';
  /** 编辑卡不允许点遮罩丢失草稿；查看类浮层可关。 */
  @Prop dismissible: boolean = true;
  /** 查看类卡片没有尾栏，别为它留 44vp 空带。 */
  @Prop showFooter: boolean = false;
  @BuilderParam content: () => void = this.emptyContent;
  @BuilderParam footer: () => void = this.emptyFooter;
  onDismiss: () => void = () => {
  };

  @State private viewportH: number = MODAL_MAX_H;
  /** 稳定引用：进出栈必须用同一个函数对象，否则 pop 找不到。 */
  private dismissSelf: () => void = () => this.onDismiss();

  @Builder
  emptyContent() {
  }

  @Builder
  emptyFooter() {
  }

  aboutToAppear(): void {
    try {
      const root: componentUtils.ComponentInfo = componentUtils.getRectangleById('app-root');
      const measured: number = px2vp(root.size.height as number);
      if (measured > VIEWPORT_INSET_V) {
        this.viewportH = measured;
      }
    } catch (err) {
      this.viewportH = MODAL_MAX_H;
    }
    // 模态抢占：先收掉轻量下拉，避免「下拉盖在模态卡下面还占着锁」。
    const light: string = AppStorage.get<string>(ACTIVE_OVERLAY_KEY) ?? OVERLAY_NONE;
    releaseOverlay(light);
    pushModalDismiss(this.dismissSelf);
    // 焦点要等卡片进树后再要，和终端输入框同理（ConsolePane.requestFocus）
    setTimeout(() => {
      focusControl.requestFocus(this.closeButtonId);
    }, 0);
  }

  aboutToDisappear(): void {
    popModalDismiss(this.dismissSelf);
    // 调用方没给触发控件 id 时退回根容器：它 focusable，能保证键盘快捷键
    // 在关窗后立刻恢复可用，不会把焦点丢进已消失的子树。
    const target: string = this.restoreFocusId.length > 0 ? this.restoreFocusId : 'app-root';
    focusControl.requestFocus(target);
  }

  /** 内容区上限 = 卡片总高上限 − 头 − 尾 − 上下内边距。 */
  private contentMaxH(): number {
    const total: number = capCenteredOverlayHeight(this.viewportH, this.bottomInset);
    return Math.max(80, total - MODAL_HEAD_H - MODAL_FOOT_H - PAD_MODAL * 2);
  }

  build() {
    Stack({ alignContent: Alignment.Center }) {
      MaskLayer({
        dim: true,
        onDismiss: () => {
          if (this.dismissible) {
            this.onDismiss();
          }
        }
      })
      Column() {
        Row({ space: 8 }) {
          Text(this.title)
            .fontSize(scaledFont(13, this.fontScale))
            .fontWeight(FontWeight.Medium)
            .fontColor($r('app.color.text_primary'))
            .layoutWeight(1)
            .maxLines(1)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
          SymbolGlyph($r('sys.symbol.xmark'))
            .fontSize(scaledFont(14, this.fontScale))
            .fontColor([$r('app.color.text_secondary')])
            .width(32)
            .height(32)
            .id(this.closeButtonId)
            .focusable(true)
            .accessibilityText('关闭')
            .onClick(() => this.onDismiss())
        }
        .width('100%')
        .height(MODAL_HEAD_H)
        .alignItems(VerticalAlign.Center)

        Scroll() {
          Column() {
            this.content()
          }
          .width('100%')
        }
        .width('100%')
        .constraintSize({ maxHeight: this.contentMaxH() })
        .scrollBar(BarState.Auto)
        .edgeEffect(EdgeEffect.Spring)

        if (this.showFooter) {
          Row() {
            this.footer()
          }
          .width('100%')
          .constraintSize({ minHeight: MODAL_FOOT_H })
          .alignItems(VerticalAlign.Center)
        }
      }
      .width(this.desiredWidth)
      .constraintSize({
        maxWidth: '92%',
        maxHeight: capCenteredOverlayHeight(this.viewportH, this.bottomInset)
      })
      // 居中是默认；这段上移只把卡片中心挪到「顶部留白…dock 顶部」的中点，
      // dock 隐藏时归零，绝不是为了贴着 dock 把弹窗往下放。
      .margin({ bottom: centeredOverlayBottomMargin(this.bottomInset) })
      .padding(PAD_MODAL)
      .backgroundColor($r('app.color.bg_surface'))
      .border({ width: 1, color: $r('app.color.border_default') })
      .borderRadius(RADIUS_PANEL)
      .shadow({ radius: 24, color: GlassTokens.overlayShadow(), offsetY: 8 })
      .onKeyEvent((event: KeyEvent) => {
        if (event.type === KeyType.Down && event.keyCode === KEY_ESCAPE) {
          this.onDismiss();
          return true;
        }
        return false;
      })
    }
    .width('100%')
    .height('100%')
    .zIndex(Z_MODAL)
  }
}
