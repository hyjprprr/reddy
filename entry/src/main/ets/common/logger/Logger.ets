import { hilog } from '@kit.PerformanceAnalysisKit';
import { redactArgs, redactLine } from './Redact';
import { LogCenter } from './LogCenter';

const DOMAIN: number = 0x0A01;
const TAG: string = 'reddy';

/**
 * 统一日志出口。
 *
 * 全应用只允许通过本类输出日志：一是保证格式统一，二是保证脱敏不被绕过——
 * 任何直接调用 hilog 的地方都可能把 `AUTH` 的参数原样写进设备日志。
 * 消息格式使用 `%{public}s`，避免系统隐私过滤把排查信息替换成占位符。
 *
 * 每条日志同时进 LogCenter（内存缓冲 + 可持久化文件），供设置页「日志」栏目查看。
 * category 标记日志来源（app/conn/data/ui），缺省为 app；脱敏先于一切出口执行。
 */
export class Logger {
  static debug(message: string, category: string = 'app'): void {
    hilog.debug(DOMAIN, TAG, '%{public}s', redactLine(message));
    LogCenter.record('D', category, redactLine(message));
  }

  static info(message: string, category: string = 'app'): void {
    hilog.info(DOMAIN, TAG, '%{public}s', redactLine(message));
    LogCenter.record('I', category, redactLine(message));
  }

  static warn(message: string, category: string = 'app'): void {
    hilog.warn(DOMAIN, TAG, '%{public}s', redactLine(message));
    LogCenter.record('W', category, redactLine(message));
  }

  static error(message: string, category: string = 'app'): void {
    hilog.error(DOMAIN, TAG, '%{public}s', redactLine(message));
    LogCenter.record('E', category, redactLine(message));
  }

  /** 记录发出的命令，参数经脱敏后输出。 */
  static command(args: string[]): void {
    const safe: string[] = redactArgs(args);
    hilog.debug(DOMAIN, TAG, '%{public}s', 'cmd ' + safe.join(' '));
    LogCenter.record('D', 'conn', 'cmd ' + safe.join(' '));
  }

  /** 记录响应摘要。响应内容可能很大，由调用方负责截断。 */
  static reply(summary: string): void {
    hilog.debug(DOMAIN, TAG, '%{public}s', 'reply ' + redactLine(summary));
    LogCenter.record('D', 'conn', 'reply ' + redactLine(summary));
  }
}
