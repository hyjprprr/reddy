import { preferences } from '@kit.ArkData';
import { common } from '@kit.AbilityKit';
import { Logger } from '../common/logger/Logger';

/**
 * 智感握姿开关的持久化。
 *
 * 与主题共用 `redis_easy_ui` 这个应用级 preferences 文件：握姿自适应和主题
 * 一样是应用级偏好，与连接配置无关，删光连接也不该丢。开关值同时写进
 * AppStorage（key `smartGripEnabled`），供后续其他页面按同一设置消费。
 */
const STORE_NAME: string = 'redis_easy_ui';
const KEY_GRIP: string = 'grip.enabled';
/** AppStorage 里跨页面共享的 key。 */
export const GRIP_ENABLED_STORAGE_KEY: string = 'smartGripEnabled';

export class GripStore {
  private static async open(context: common.UIAbilityContext): Promise<preferences.Preferences> {
    return await preferences.getPreferences(context, STORE_NAME);
  }

  static async load(context: common.UIAbilityContext): Promise<boolean> {
    try {
      const pref: preferences.Preferences = await GripStore.open(context);
      return pref.getSync(KEY_GRIP, true) as boolean;
    } catch (err) {
      Logger.warn('握姿偏好读取失败：' + (err as Error).message, 'data');
      return true;
    }
  }

  static async save(context: common.UIAbilityContext, enabled: boolean): Promise<void> {
    try {
      const pref: preferences.Preferences = await GripStore.open(context);
      await pref.put(KEY_GRIP, enabled);
      await pref.flush();
    } catch (err) {
      Logger.warn('握姿偏好写入失败：' + (err as Error).message, 'data');
    }
  }
}
