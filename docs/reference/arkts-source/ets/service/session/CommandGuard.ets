import {
  cjCmdConfirmScopeValue, cjCmdDangerousLabelsValue, cjCmdIsWriteValue, cjCmdNeedsConfirmValue
} from '../../cj/CangjieBridge';

/**
 * 命令策略的 ArkTS 适配层。
 * 事实源在仓颉 `command_policy.cj`：只读拦截、高危识别与确认文案都在引擎内，
 * 这里只负责把结果转给界面，不再维护第二份命令表。
 */

export const CONFIRM_ALWAYS: string = 'always';
export const CONFIRM_HIGH: string = 'high';
export const CONFIRM_OFF: string = 'off';

export const DANGEROUS_LABELS: string[] = cjCmdDangerousLabelsValue();

export function commandName(args: string[]): string {
  if (args.length === 0) {
    return '';
  }
  return args[0].trim().toUpperCase();
}

export function isWriteCommand(args: string[]): boolean {
  return cjCmdIsWriteValue(args);
}

export function needsConfirm(args: string[], strategy: string, sessionExempt: boolean): boolean {
  return cjCmdNeedsConfirmValue(args, strategy, sessionExempt);
}

export function confirmScope(args: string[], db: number, keyCount: number): string {
  return cjCmdConfirmScopeValue(args, db, keyCount);
}
