/**
 * 终端快捷指令的纯逻辑：命令名归一、频次累计、Top N 排序。
 *
 * 统计对象是**指令**，不是键值参数：`get user:1` 与 `GET user:2` 算同一条。
 * 归一规则取输入第一个 token 并大写，参数一律忽略。放在 shell 目录是为了
 * 让 verify-shell 能直接跑断言——这块的 bug 不会报错，只会「排序看着不对」。
 */

/** 上限 50：这是「顺手记住」的功能，不该无限增长吃掉存储。 */
const MAX_ENTRIES: number = 50;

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
  const trimmed: string = text.trim();
  if (trimmed.length === 0) {
    return '';
  }
  const parts: string[] = trimmed.split(/\s+/);
  return parts.length > 0 ? parts[0].toUpperCase() : '';
}

export class ConsoleShortcuts {
  private entries: Map<string, ConsoleShortcutEntry> = new Map<string, ConsoleShortcutEntry>();

  /** 记录一次真实下发；`nowMs` 由调用方给，逻辑层不碰系统时钟。 */
  record(text: string, nowMs: number): void {
    const name: string = normalizeCommandName(text);
    if (name.length === 0) {
      return;
    }
    const existing: ConsoleShortcutEntry | undefined = this.entries.get(name);
    if (existing !== undefined) {
      existing.count += 1;
      existing.lastUsed = nowMs;
    } else {
      this.entries.set(name, new ConsoleShortcutEntry(name, 1, nowMs));
    }
    if (this.entries.size > MAX_ENTRIES) {
      let oldestName: string = '';
      let oldest: number = Number.MAX_SAFE_INTEGER;
      this.entries.forEach((entry: ConsoleShortcutEntry, key: string): void => {
        if (entry.lastUsed < oldest) {
          oldest = entry.lastUsed;
          oldestName = key;
        }
      });
      if (oldestName.length > 0) {
        this.entries.delete(oldestName);
      }
    }
  }

  /** 次数降序；次数相同按最近使用降序。 */
  top(limit: number): string[] {
    const list: ConsoleShortcutEntry[] = [];
    this.entries.forEach((entry: ConsoleShortcutEntry): void => {
      list.push(entry);
    });
    list.sort((a: ConsoleShortcutEntry, b: ConsoleShortcutEntry): number => {
      if (a.count !== b.count) {
        return b.count - a.count;
      }
      return b.lastUsed - a.lastUsed;
    });
    const out: string[] = [];
    for (let i: number = 0; i < list.length && i < limit; i++) {
      out.push(list[i].name);
    }
    return out;
  }

  /**
   * 手写序列化而非 JSON.stringify：ArkTS 禁用 any，Object 遍历会踩类型约束。
   * 指令名是大写字母数字（Redis 命令不含 : , |），用分隔符格式最省事。
   */
  toJson(): string {
    const parts: string[] = [];
    this.entries.forEach((entry: ConsoleShortcutEntry): void => {
      parts.push(entry.name + ':' + entry.count.toString() + ':' + entry.lastUsed.toString());
    });
    return 'v1|' + parts.join(',');
  }

  /** 损坏数据回退为空统计：一个坏字节不该让终端打不开。 */
  static fromJson(text: string): ConsoleShortcuts {
    const stats: ConsoleShortcuts = new ConsoleShortcuts();
    if (!text.startsWith('v1|')) {
      return stats;
    }
    const body: string = text.substring(3);
    if (body.length === 0) {
      return stats;
    }
    const parts: string[] = body.split(',');
    for (let i: number = 0; i < parts.length; i++) {
      const fields: string[] = parts[i].split(':');
      if (fields.length !== 3 || fields[0].length === 0) {
        continue;
      }
      const count: number = Number.parseInt(fields[1], 10);
      const lastUsed: number = Number.parseInt(fields[2], 10);
      if (!Number.isFinite(count) || count <= 0 || !Number.isFinite(lastUsed)) {
        continue;
      }
      stats.entries.set(fields[0], new ConsoleShortcutEntry(fields[0], count, lastUsed));
    }
    return stats;
  }
}
