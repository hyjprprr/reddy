import { preferences } from '@kit.ArkData';
import common from '@ohos.app.ability.common';
import { hilog } from '@kit.PerformanceAnalysisKit';

const DOMAIN: number = 0x0A01;
const TAG: string = 'redis_easy';
/** 与主题、握姿开关共用的 UI 偏好仓库名。 */
const PREF_NAME: string = 'redis_easy_ui';
const KEY_PERSIST: string = 'log.persist';

/**
 * 日志持久化开关的存取。
 *
 * 默认开启：日志落盘是排查「应用上次为什么坏掉」的唯一线索，
 * 用户没有明确表态前不替他关掉。开关变化由 LogCenter.setPersist 统一写入。
 * 这里直接用 hilog 而不走 Logger——Logger 依赖 LogCenter、LogCenter 又依赖本类，
 * 打破循环引用。
 */
export class LogStore {
  static load(context: common.UIAbilityContext): boolean {
    try {
      const pref: preferences.Preferences =
        preferences.getPreferencesSync(context, { name: PREF_NAME });
      return pref.getSync(KEY_PERSIST, true) as boolean;
    } catch (err) {
      hilog.warn(DOMAIN, TAG, '%{public}s', '读取日志持久化开关失败，使用默认开启：' + (err as Error).message);
      return true;
    }
  }

  static save(context: common.UIAbilityContext, enabled: boolean): void {
    try {
      const pref: preferences.Preferences =
        preferences.getPreferencesSync(context, { name: PREF_NAME });
      pref.putSync(KEY_PERSIST, enabled);
      pref.flush();
    } catch (err) {
      hilog.warn(DOMAIN, TAG, '%{public}s', '保存日志持久化开关失败：' + (err as Error).message);
    }
  }
}
