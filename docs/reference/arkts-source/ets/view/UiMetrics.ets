/**
 * 界面度量的唯一来源。
 *
 * 历史上同类几何量散在十几个视图里：下拉宽 154/190/100%、圆角 3~14、
 * 弹窗高 216/340、遮罩色直接写 hex。结果就是同一份库数据在顶栏和终端
 * 长得不一样，360vp 手机上 380vp 的弹窗直接越界。这里把语义量收成
 * 常量与纯函数：组件只引用本文件，静态校验（verify-shell）也拿同一组
 * 数字做断言，避免"测试全绿但实际没验"。
 *
 * 约定（与 Breakpoints 一致）：顶层 export const + 显式类型标注，不藏进
 * class 静态字段；封顶/夹边是纯函数，便于单测直接覆盖 360/600/840 三档。
 * 本文件只放度量，不放颜色——颜色归 base/dark 的 color.json。
 */

// ---------------------------------------------------------------- 高度
/** 通用控件高：输入、按钮、胶囊、chip。小控件内部允许 2vp nudge。 */
export const CONTROL_H: number = 32;
/** 列表行高：键行、连接行、分组头、footer 统一。 */
export const ROW_H: number = 40;
/** 下拉/右键菜单单项高。 */
export const MENU_ROW_H: number = 32;
/** 模态卡头高。 */
export const MODAL_HEAD_H: number = 48;
/** 模态卡尾高。 */
export const MODAL_FOOT_H: number = 44;
/** 弹窗内容区最小高（RichEditor 等）。 */
export const CONTENT_MIN_H: number = 180;
/** 弹窗内容区最大高，超过交给外层 Scroll。 */
export const CONTENT_MAX_H: number = 280;
/** 弹窗整体高度上限。 */
export const MODAL_MAX_H: number = 640;
/** 视口到弹窗的垂直留白（上下合计）。 */
export const VIEWPORT_INSET_V: number = 48;
/** 居中弹窗的顶部留白：与底部 dock 让位共同限定可用区域。 */
export const OVERLAY_TOP_INSET: number = 24;

// ---------------------------------------------------------------- 间距
/** 组内间距：徽章与文字、图标与标题。 */
export const GAP_TIGHT: number = 4;
/** 组间/列表两侧间距。 */
export const GAP_BASE: number = 8;
/** 卡片内间距。 */
export const PAD_CARD: number = 12;
/** 弹窗内间距。 */
export const PAD_MODAL: number = 16;
/** 紧凑卡片内间距。 */
export const PAD_TIGHT: number = 8;

// ---------------------------------------------------------------- 圆角（四级）
export const RADIUS_MICRO: number = 4;
export const RADIUS_CONTROL: number = 8;
export const RADIUS_CARD: number = 12;
export const RADIUS_PANEL: number = 16;
/** dock 胶囊是 60vp 高的半圆，单独保留，不并入四级。 */
export const RADIUS_PILL: number = 30;

// ---------------------------------------------------------------- 宽度阶
export const W_DROPDOWN_SHORT: number = 160;
export const W_DROPDOWN_DB: number = 200;
export const W_FLOATING_CARD: number = 280;
export const W_DIALOG_SMALL: number = 320;
export const W_DIALOG_MEDIUM: number = 400;
export const W_DIALOG_LARGE: number = 520;
export const W_DIALOG_XLARGE: number = 720;
/** 日志详情卡走浮动卡宽度阶。 */
export const W_LOG_DETAIL: number = 420;
/** 悬浮卡标签列宽。 */
export const LABEL_COL_W: number = 72;
/** 分组计数槽位：容纳五位数字不换行。 */
export const COUNT_SLOT_W: number = 44;
/** 图标列槽位。 */
export const ICON_SLOT_W: number = 16;
/** 浮层最大宽度占视口比例。 */
export const OVERLAY_MAX_RATIO: number = 0.92;
/** 根页面写入的视口宽度（vp）：弹窗在打开前据此夹宽度。 */
export const VIEWPORT_WIDTH_KEY: string = 'ui.viewportWidth';
/** 根页面写入的底部让位（vp）：dock 显隐、键盘与安全区由此统一传给弹窗。 */
export const BOTTOM_INSET_KEY: string = 'ui.bottomInset';

// ---------------------------------------------------------------- 层级
export const Z_INLINE_MENU: number = 10;
export const Z_TOPBAR: number = 30;
export const Z_DROPDOWN: number = 40;
export const Z_MODAL: number = 100;

// ---------------------------------------------------------------- 封顶

/**
 * 浮层/弹窗宽度：取期望宽度与视口 92% 的较小值。
 * 窄屏（如 360vp）下 400vp 弹窗会被压到 331vp，左右各留 14vp。
 */
export function capOverlayWidth(desired: number, viewportWidth: number): number {
  if (viewportWidth <= 0) {
    return desired;
  }
  const capped: number = Math.floor(viewportWidth * OVERLAY_MAX_RATIO);
  return Math.min(desired, capped);
}

/**
 * 弹窗整体高度上限：视口高减留白，再压到全局上限 640vp。
 */
export function capOverlayHeight(viewportHeight: number): number {
  if (viewportHeight <= VIEWPORT_INSET_V) {
    return 0;
  }
  return Math.min(viewportHeight - VIEWPORT_INSET_V, MODAL_MAX_H);
}

/**
 * 居中弹窗的高度上限：视口减底部让位与顶部留白，再压到全局上限。
 *
 * bottomInset 已包含 dock、安全区与键盘分支；弹窗只在可用区域内居中，
 * 不因为 dock 出现而下移贴底。
 */
export function capCenteredOverlayHeight(viewportHeight: number, bottomInset: number): number {
  const available: number = viewportHeight - Math.max(0, bottomInset) - OVERLAY_TOP_INSET;
  return available > 0 ? Math.min(available, MODAL_MAX_H) : 0;
}

/**
 * 居中弹窗的上移边距：把卡片中心从视口中心挪到可用区域中心。
 *
 * 结果 = bottomInset − 顶部留白；dock 隐藏时为 0，卡片回到视口正中。
 */
export function centeredOverlayBottomMargin(bottomInset: number): number {
  return Math.max(0, bottomInset - OVERLAY_TOP_INSET);
}

/**
 * 下拉高度：状态行 + n 项 * 行高 + (n-1) * 间距 + 上下留白，封顶 288vp。
 * 顶栏与终端过去各写一套 cap（266/220），同一份库数据两种高度。
 */
export const MENU_CAP_H: number = 288;
export const MENU_PAD_V: number = 24;

export function capMenuHeight(itemCount: number): number {
  if (itemCount <= 0) {
    return MENU_PAD_V;
  }
  const raw: number = MENU_ROW_H + itemCount * MENU_ROW_H
    + (itemCount - 1) * GAP_TIGHT + MENU_PAD_V;
  return Math.min(raw, MENU_CAP_H);
}

/**
 * 嵌套圆角约束：内层半径不超过外层减内边距，且不小于 4vp。
 * 弹窗 16 + padding 16 时内层最多 8vp（即 RADIUS_CONTROL）。
 */
export function innerRadius(outer: number, padding: number): number {
  return Math.max(RADIUS_MICRO, Math.min(outer - padding, outer));
}
