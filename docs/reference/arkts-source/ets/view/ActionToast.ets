/**
 * 全局操作反馈出口。
 *
 * 复制、新增、删除、编辑这类操作必须给出可见结果：行内状态会被滚动、弹层
 * 关闭或页面切换带走，日志更是只有开发者看得见。所有非终端入口统一走这里，
 * 终端的命令结果仍只回显在终端输出区。
 */
import { promptAction } from '@kit.ArkUI';

/** 成功提示停留时间：够看清，又不挡下一次操作。 */
const DONE_MS: number = 2200;
/** 失败提示停留时间：失败原因需要更长阅读时间。 */
const FAIL_MS: number = 3200;

/** 成功反馈：文案要带动作与对象，例如「已复制键名」。 */
export function toastDone(message: string): void {
  promptAction.showToast({ message: message, duration: DONE_MS });
}

/** 失败反馈：文案要带原因，例如「复制键名失败：…」。 */
export function toastFail(message: string): void {
  promptAction.showToast({ message: message, duration: FAIL_MS });
}

/** 二选一反馈：调用方先算出文案，再交给这里统一弹出。 */
export function notifyAction(ok: boolean, doneText: string, failText: string): void {
  if (ok) {
    toastDone(doneText);
  } else {
    toastFail(failText);
  }
}
