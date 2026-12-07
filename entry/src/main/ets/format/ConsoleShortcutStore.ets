/**
 * 终端快捷指令频次的持久化。
 *
 * 单独一个 preferences 文档，与连接配置、视图偏好都分开：
 * 清空配置不该顺手抹掉「常用指令」，统计损坏也不该影响终端能不能执行命令。
 * 纯逻辑（归一 / 排序 / 序列化）在 shell/ConsoleShortcuts，这里只管落盘。
 */

import { preferences } from '@kit.ArkData';
import { common } from '@kit.AbilityKit';
import { ConsoleShortcuts } from '../shell/ConsoleShortcuts';
import { Logger } from '../common/logger/Logger';

const STORE_NAME: string = 'redis_easy_console_shortcuts';
const KEY_SHORTCUTS: string = 'console_shortcuts.v1';

export class ConsoleShortcutStore {
  private static async open(context: common.UIAbilityContext): Promise<preferences.Preferences> {
    return await preferences.getPreferences(context, STORE_NAME);
  }

  /** 读取统计。损坏时返回空统计，不阻断终端。 */
  static async load(context: common.UIAbilityContext): Promise<ConsoleShortcuts> {
    try {
      const store: preferences.Preferences = await ConsoleShortcutStore.open(context);
      const raw: string = store.getSync(KEY_SHORTCUTS, '') as string;
      return ConsoleShortcuts.fromJson(raw);
    } catch (err) {
      Logger.warn('快捷指令统计读取失败：' + (err as Error).message, 'data');
      return new ConsoleShortcuts();
    }
  }

  static async save(context: common.UIAbilityContext, stats: ConsoleShortcuts): Promise<void> {
    const store: preferences.Preferences = await ConsoleShortcutStore.open(context);
    store.putSync(KEY_SHORTCUTS, stats.toJson());
    await store.flush();
  }
}
