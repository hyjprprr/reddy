/**
 * 断点与布局形态。
 *
 * 只做纯计算：给定窗口宽度与当前处于单栏栈的第几层，返回该显示哪几栏。
 * 界面组件拿结果直接条件渲染，判断逻辑全部在 `planFor` 里，单测能覆盖
 * 600/840 两个边界而不用起模拟器。
 */

export const BP_COMPACT: string = 'compact';
export const BP_MEDIUM: string = 'medium';
export const BP_EXPANDED: string = 'expanded';

/** 双栏起点：600vp 是平板竖屏的典型宽度。 */
export const BP_MEDIUM_MIN: number = 600;
/** 三栏起点：840vp 之后三栏每栏仍有可用宽度。 */
export const BP_EXPANDED_MIN: number = 840;

/** 三栏时两条分隔线的宽度范围，防止用户把某一栏拖到不可用。 */
export const PANE_CONNS_MIN: number = 168;
export const PANE_CONNS_MAX: number = 320;
export const PANE_KEYS_MIN: number = 220;
export const PANE_KEYS_MAX: number = 480;
export const PANE_VALUE_MIN: number = 320;

/** 窄屏时连接列表以抽屉形式出现。 */
export const SCREEN_CONNS: string = 'conns';
export const SCREEN_KEYS: string = 'keys';
export const SCREEN_VALUE: string = 'value';
/** 消息工作台：窄屏导航栈里占一层，返回时落回连接列表。 */
export const SCREEN_PUBSUB: string = 'pubsub';
/** 窄屏工作台分段标识：与工作台内部的频道/Stream 模式一一对应。 */
export const PUBSUB_SEG_CHANNEL: string = 'channel';
export const PUBSUB_SEG_STREAM: string = 'stream';

export function breakpointOf(widthVp: number): string {
  if (widthVp < BP_MEDIUM_MIN) {
    return BP_COMPACT;
  }
  if (widthVp < BP_EXPANDED_MIN) {
    return BP_MEDIUM;
  }
  return BP_EXPANDED;
}

/** 断点的中文说明，用于自检与调试面板展示。 */
export function breakpointLabel(breakpoint: string): string {
  if (breakpoint === BP_COMPACT) {
    return '单栏';
  }
  if (breakpoint === BP_MEDIUM) {
    return '双栏';
  }
  return '三栏';
}

export class LayoutPlan {
  breakpoint: string = BP_COMPACT;
  /** 可见栏数，单栏时恒为 1。 */
  columns: number = 1;
  showConns: boolean = false;
  showKeys: boolean = false;
  showValue: boolean = false;
  /** 连接列表是否只能以抽屉形式打开（双栏）。 */
  connsAsDrawer: boolean = false;
  /** 分隔条是否可拖拽（仅三栏）。 */
  splittable: boolean = false;
  /** 侧边轨是否带文字标签；窄屏下轨变底部标签栏。 */
  railLabels: boolean = false;

  constructor(breakpoint: string) {
    this.breakpoint = breakpoint;
  }
}

/**
 * 布局决策。
 *
 * 单栏只看 `screen`（由 `ShellNav` 决定当前栈顶），双栏固定「键 + 值」而连接
 * 走抽屉，三栏全展示。双栏不放连接列表是有意的：600–840vp 塞三列每列都不足
 * 300vp，键名稍长就全变省略号，用户看到的是三列都不可用。
 */
export function planFor(widthVp: number, screen: string): LayoutPlan {
  const breakpoint: string = breakpointOf(widthVp);
  const plan: LayoutPlan = new LayoutPlan(breakpoint);
  if (breakpoint === BP_COMPACT) {
    plan.columns = 1;
    plan.showConns = screen === SCREEN_CONNS;
    plan.showKeys = screen === SCREEN_KEYS;
    plan.showValue = screen === SCREEN_VALUE;
    plan.connsAsDrawer = false;
    plan.splittable = false;
    plan.railLabels = false;
    return plan;
  }
  if (breakpoint === BP_MEDIUM) {
    plan.columns = 2;
    plan.showConns = false;
    plan.showKeys = true;
    plan.showValue = true;
    plan.connsAsDrawer = true;
    plan.splittable = false;
    plan.railLabels = false;
    return plan;
  }
  plan.columns = 3;
  plan.showConns = true;
  plan.showKeys = true;
  plan.showValue = true;
  plan.connsAsDrawer = false;
  plan.splittable = true;
  plan.railLabels = true;
  return plan;
}

/** 从窄变宽时，栈里已有的层级不该丢：能一起展示就一起展示。 */
export function screenAfterResize(widthVp: number, screen: string): string {
  const plan: LayoutPlan = planFor(widthVp, screen);
  if (plan.columns === 1) {
    return screen;
  }
  return screen;
}

/**
 * 拖拽后把栏宽夹回可用区间。
 *
 * 同时保证「值栏不被挤没」：窗口只有 900vp 时用户把连接栏拖到 320、
 * 键栏拖到 480，值栏就只剩 100，所以键栏上限要按剩余宽度再算一次。
 */
export function clampConnsWidth(width: number, totalWidth: number, keysWidth: number): number {
  let max: number = PANE_CONNS_MAX;
  const byTotal: number = totalWidth - keysWidth - PANE_VALUE_MIN;
  if (byTotal < max) {
    max = byTotal;
  }
  if (max < PANE_CONNS_MIN) {
    max = PANE_CONNS_MIN;
  }
  if (width < PANE_CONNS_MIN) {
    return PANE_CONNS_MIN;
  }
  return width > max ? max : width;
}

export function clampKeysWidth(width: number, totalWidth: number, connsWidth: number): number {
  let max: number = PANE_KEYS_MAX;
  const byTotal: number = totalWidth - connsWidth - PANE_VALUE_MIN;
  if (byTotal < max) {
    max = byTotal;
  }
  if (max < PANE_KEYS_MIN) {
    max = PANE_KEYS_MIN;
  }
  if (width < PANE_KEYS_MIN) {
    return PANE_KEYS_MIN;
  }
  return width > max ? max : width;
}
