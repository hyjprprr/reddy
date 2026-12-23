import { preferences } from '@kit.ArkData';
import { common } from '@kit.AbilityKit';
import { Logger } from '../../common/logger/Logger';
import {
  SETTINGS_DOC_KEY, SETTINGS_BAK_KEY, SettingsDocument, SettingValue, UpdateOutcome,
  emptyDocument, parseDocument, serializeDocument, resolveValue, applyUpdate,
  clearOverride as clearOverrideInDoc, resetGroup as resetGroupInDoc, validate
} from './SettingsModel';

/**
 * 设置中心的唯一持久化出口。
 *
 * 全部设置放在 preferences 的单个文档键 settings.v1 中，内存里只有一份
 * 只读语义的快照；任何能力都通过 resolve/update 取值，不得直接读
 * preferences，否则默认值散落在各处最终互相矛盾。
 */
// 存储名沿用改名前的 `redis_easy_settings`：app 改名只换了 bundle 里的展示与代码，
// 这里一动用户已保存的设置就全丢了，属于数据兼容标识，不是品牌文案。
const STORE_NAME: string = 'redis_easy_settings';

export type SettingsListener = (key: string, value: string) => void;

export class SettingsStore {
  private static doc: SettingsDocument = emptyDocument();
  private static session: SettingValue[] = [];
  private static listeners: SettingsListener[] = [];
  private static context: common.UIAbilityContext | undefined = undefined;

  /** 启动时同步调用，之后所有读取都命中内存快照。 */
  static init(context: common.UIAbilityContext): void {
    SettingsStore.context = context;
    try {
      const pref: preferences.Preferences = preferences.getPreferencesSync(context, { name: STORE_NAME });
      const text: string = pref.getSync(SETTINGS_DOC_KEY, '') as string;
      const parsed = parseDocument(text);
      SettingsStore.doc = parsed.doc;
      if (parsed.damaged) {
        // 损坏数据先备份再回落默认，绝不让应用打不开
        pref.putSync(SETTINGS_BAK_KEY, text);
        pref.flush();
        Logger.warn('设置数据损坏，已备份并回落默认值', 'data');
      }
    } catch (err) {
      SettingsStore.doc = emptyDocument();
      Logger.warn('设置读取失败，使用默认值：' + (err as Error).message, 'data');
    }
  }

  static resolve(key: string, connId: string = ''): string {
    return resolveValue(SettingsStore.doc, key, connId, SettingsStore.session);
  }

  static resolveBoolean(key: string, connId: string = ''): boolean {
    return SettingsStore.resolve(key, connId) === 'true';
  }

  static resolveNumber(key: string, connId: string = ''): number {
    return Number(SettingsStore.resolve(key, connId));
  }

  /** 校验通过后写内存 + 落盘 + 广播；拒绝时保留原值。 */
  static update(key: string, value: string, connId: string = ''): UpdateOutcome {
    const outcome: UpdateOutcome = validate(SettingsStore.doc, key, value, connId, SettingsStore.session);
    if (!outcome.ok) {
      Logger.warn('设置未保存：' + outcome.reason, 'data');
      return outcome;
    }
    if (!applyUpdate(SettingsStore.doc, key, value, connId, SettingsStore.session)) {
      return { ok: false, reason: '写入失败', value: value };
    }
    SettingsStore.flush();
    const effective: string = SettingsStore.resolve(key, connId);
    for (let i = 0; i < SettingsStore.listeners.length; i++) {
      SettingsStore.listeners[i](key, effective);
    }
    Logger.info('设置已更新：' + key + '=' + effective, 'data');
    return { ok: true, reason: '', value: effective };
  }

  static clearOverride(key: string, connId: string): void {
    clearOverrideInDoc(SettingsStore.doc, key, connId);
    SettingsStore.flush();
    const effective: string = SettingsStore.resolve(key, connId);
    for (let i = 0; i < SettingsStore.listeners.length; i++) {
      SettingsStore.listeners[i](key, effective);
    }
  }

  static resetGroup(keys: string[]): void {
    resetGroupInDoc(SettingsStore.doc, keys);
    SettingsStore.flush();
    for (let i = 0; i < keys.length; i++) {
      const effective: string = SettingsStore.resolve(keys[i]);
      for (let j = 0; j < SettingsStore.listeners.length; j++) {
        SettingsStore.listeners[j](keys[i], effective);
      }
    }
  }

  /** 会话级设置（如本会话不再提示）：只在进程内有效，不落盘。 */
  static setSession(key: string, value: string): UpdateOutcome {
    return SettingsStore.update(key, value, '');
  }

  static clearSession(): void {
    SettingsStore.session = [];
  }

  static subscribe(listener: SettingsListener): () => void {
    SettingsStore.listeners.push(listener);
    return () => {
      const idx: number = SettingsStore.listeners.indexOf(listener);
      if (idx >= 0) {
        SettingsStore.listeners.splice(idx, 1);
      }
    };
  }

  /** 导出设置快照（不含任何凭据）。 */
  static exportText(): string {
    return serializeDocument(SettingsStore.doc);
  }

  static snapshot(): SettingsDocument {
    return SettingsStore.doc;
  }

  private static flush(): void {
    if (SettingsStore.context === undefined) {
      return;
    }
    try {
      const pref: preferences.Preferences = preferences.getPreferencesSync(
        SettingsStore.context, { name: STORE_NAME });
      pref.putSync(SETTINGS_DOC_KEY, serializeDocument(SettingsStore.doc));
      pref.flush();
    } catch (err) {
      Logger.warn('设置落盘失败：' + (err as Error).message, 'data');
    }
  }
}
