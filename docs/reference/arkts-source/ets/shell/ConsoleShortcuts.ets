import {
  cjConsoleNormalizeNameValue, cjConsoleShortcutRecordValue, cjConsoleShortcutSanitizeValue,
  cjConsoleShortcutTopValue
} from '../cj/CangjieBridge';

/**
 * 终端快捷指令的纯逻辑：命令名归一、频次累计、Top N 排序。
 *
 * 统计对象是**指令**，不是键值参数：`get user:1` 与 `GET user:2` 算同一条。
 * 归一/累计/排序与序列化规则在仓颉引擎的 `console_model.cj` 中实现；这里只
 * 持有持久化字符串并转发调用。
 */

export class ConsoleShortcutEntry {
  name: string = '';
  count: number = 0;
  lastUsed: number = 0;

  constructor(name: string, count: number, lastUsed: number) {
    this.name = name;
    this.count = count;
    this.lastUsed = lastUsed;
  }
}

/** 取第一个 token 大写归一；空输入返回空串。 */
export function normalizeCommandName(text: string): string {
  return cjConsoleNormalizeNameValue(text);
}

export class ConsoleShortcuts {
  private raw: string = 'v1|';

  /** 记录一次真实下发；`nowMs` 由调用方给，逻辑层不碰系统时钟。 */
  record(text: string, nowMs: number): void {
    this.raw = cjConsoleShortcutRecordValue(this.raw, text, nowMs);
  }

  /** 次数降序；次数相同按最近使用降序。 */
  top(limit: number): string[] {
    return cjConsoleShortcutTopValue(this.raw, limit);
  }

  toJson(): string {
    return this.raw;
  }

  /** 损坏数据回退为空统计：一个坏字节不该让终端打不开。 */
  static fromJson(text: string): ConsoleShortcuts {
    const stats: ConsoleShortcuts = new ConsoleShortcuts();
    stats.raw = cjConsoleShortcutSanitizeValue(text);
    return stats;
  }
}
