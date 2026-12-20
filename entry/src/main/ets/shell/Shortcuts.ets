import {
  cjShortcutBackValue, cjShortcutHintValue, cjShortcutOfValue
} from '../cj/CangjieBridge';

/**
 * 键盘快捷键。
 *
 * 按键判定与层级回退规则在仓颉引擎的 `console_model.cj` 中实现；这里只保留
 * 动作名常量与薄适配。
 */

export const ACT_NONE: string = '';
export const ACT_TERMINAL: string = 'terminal';
export const ACT_SEARCH: string = 'search';
export const ACT_REFRESH: string = 'refresh';
export const ACT_BACK: string = 'back';

/** Esc 退出的层级：模态浮层 → 轻量浮层 → 抽屉 → 页面返回。 */
export const LAYER_NONE: string = 'none';
export const LAYER_MODAL: string = 'modal';
export const LAYER_OVERLAY: string = 'overlay';
export const LAYER_DRAWER: string = 'drawer';
export const LAYER_PAGE: string = 'page';

/**
 * 纯函数：给定当前层级状态，决定 Esc 应该退哪一层。
 * 页面只负责执行，不在多个组件里各自监听 Esc（否则叠加时跳级关闭）。
 */
export function backTarget(hasModal: boolean, overlayKind: string, drawerOpen: boolean): string {
  return cjShortcutBackValue(hasModal, overlayKind, drawerOpen);
}

/** KeyCode 常量：引用数值而不是枚举，避免把 ArkUI 的枚举拖进纯逻辑层。 */
export const KEY_K: number = 2027;
export const KEY_F: number = 2022;
export const KEY_R: number = 2034;
export const KEY_ESCAPE: number = 2070;
export const KEY_SLASH: number = 2064;

/**
 * 判定一个按键。
 *
 * PC 上 Ctrl 与 Cmd 都接受（同一份代码要同时跑在 Windows 与 2in1 的
 * 键盘上）；Esc 与 `/` 不需要修饰键，但它们只在没有输入焦点时才是
 * 快捷键，这一层不做焦点判断，由调用方在 onKeyEvent 里决定是否吞掉。
 */
export function shortcutOf(keyCode: number, ctrl: boolean, meta: boolean, shift: boolean): string {
  return cjShortcutOfValue(keyCode, ctrl, meta, shift);
}

/** 界面上展示的按键提示。 */
export function shortcutHint(action: string): string {
  return cjShortcutHintValue(action);
}
