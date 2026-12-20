import {
  CangjieLayoutPlanRaw, cjBreakpointLabelValue, cjBreakpointOfValue, cjClampConnsWidthValue,
  cjClampKeysWidthValue, cjLayoutPlanValue, cjScreenAfterResizeValue
} from '../cj/CangjieBridge';

/**
 * 断点与布局形态。
 *
 * 宽高判定、栏位决策与拖拽夹紧规则在仓颉引擎的 `breakpoints.cj` 中实现；
 * 这里只保留常量与布局 DTO。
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
  return cjBreakpointOfValue(widthVp);
}

/** 断点的中文说明，用于自检与调试面板展示。 */
export function breakpointLabel(breakpoint: string): string {
  return cjBreakpointLabelValue(breakpoint);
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
 * 走抽屉，三栏全展示。
 */
export function planFor(widthVp: number, screen: string): LayoutPlan {
  const raw: CangjieLayoutPlanRaw = cjLayoutPlanValue(widthVp, screen);
  const plan: LayoutPlan = new LayoutPlan(raw.breakpoint);
  plan.columns = raw.columns;
  plan.showConns = raw.showConns;
  plan.showKeys = raw.showKeys;
  plan.showValue = raw.showValue;
  plan.connsAsDrawer = raw.connsAsDrawer;
  plan.splittable = raw.splittable;
  plan.railLabels = raw.railLabels;
  return plan;
}

/** 从窄变宽时，栈里已有的层级不该丢：能一起展示就一起展示。 */
export function screenAfterResize(widthVp: number, screen: string): string {
  return cjScreenAfterResizeValue(widthVp, screen);
}

/** 拖拽后把栏宽夹回可用区间，同时保证值栏不被挤没。 */
export function clampConnsWidth(width: number, totalWidth: number, keysWidth: number): number {
  return cjClampConnsWidthValue(width, totalWidth, keysWidth);
}

export function clampKeysWidth(width: number, totalWidth: number, connsWidth: number): number {
  return cjClampKeysWidthValue(width, totalWidth, connsWidth);
}
