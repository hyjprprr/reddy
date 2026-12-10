/**
 * 视图偏好的持久化。
 *
 * 单独一个 preferences 文档（`view_prefs.v1`），与连接配置分开：
 * 清空连接配置不该顺手抹掉「哪个键习惯看十六进制」这种偏好，
 * 反过来偏好数据损坏也不该影响能不能连上。
 */

import { preferences } from '@kit.ArkData';
import { common } from '@kit.AbilityKit';
import { ViewPreferences } from './ViewPreferences';
import { Logger } from '../common/logger/Logger';

const STORE_NAME: string = 'redis_easy_view_prefs';
const KEY_PREFS: string = 'view_prefs.v1';

export class ViewPreferenceStore {
  private static async open(context: common.UIAbilityContext): Promise<preferences.Preferences> {
    return await preferences.getPreferences(context, STORE_NAME);
  }

  /** 读取偏好。损坏时返回空偏好，不阻断打开键详情。 */
  static async load(context: common.UIAbilityContext): Promise<ViewPreferences> {
    try {
      const store: preferences.Preferences = await ViewPreferenceStore.open(context);
      const raw: string = store.getSync(KEY_PREFS, '') as string;
      return ViewPreferences.fromJson(raw);
    } catch (err) {
      Logger.warn('视图偏好读取失败：' + (err as Error).message, 'data');
      return new ViewPreferences();
    }
  }

  static async save(context: common.UIAbilityContext, prefs: ViewPreferences): Promise<void> {
    const store: preferences.Preferences = await ViewPreferenceStore.open(context);
    store.putSync(KEY_PREFS, prefs.toJson());
    await store.flush();
  }

  static async clear(context: common.UIAbilityContext): Promise<void> {
    const store: preferences.Preferences = await ViewPreferenceStore.open(context);
    store.deleteSync(KEY_PREFS);
    await store.flush();
  }
}
