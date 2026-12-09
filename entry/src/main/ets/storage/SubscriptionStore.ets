/**
 * 频道订阅意图的持久化。
 *
 * 单独一个 preferences 文档，按连接键分组：订阅是连接级状态，A 连接的订阅
 * 不该串到 B 连接；也不跟库绑定（连接键不含库号）。与视图偏好、连接配置分开，
 * 一处损坏不影响其它数据。
 *
 * 序列化/反序列化的纯逻辑在 shell/PubSubModel（可被无设备环境单测），这里只做 IO。
 */

import { preferences } from '@kit.ArkData';
import { common } from '@kit.AbilityKit';
import {
  Subscription, serializeSubscriptions, parseSubscriptions
} from '../shell/PubSubModel';
import { Logger } from '../common/logger/Logger';

const STORE_NAME: string = 'redis_easy_pubsub_subs';

export class SubscriptionStore {
  /**
   * 全应用共用同一实例：每次 getPreferences 可能拿到独立内存副本，
   * 一个实例写入磁盘后另一个实例缓存还是旧值，读回来就成了上一次的订阅。
   * 与 ProfileStore 保持同一处理。
   */
  private static instance: preferences.Preferences | null = null;

  private static async open(context: common.UIAbilityContext): Promise<preferences.Preferences> {
    if (SubscriptionStore.instance === null) {
      SubscriptionStore.instance = await preferences.getPreferences(context, STORE_NAME);
    }
    return SubscriptionStore.instance;
  }

  /** 读取某连接的订阅意图；损坏或读取失败回退为空，不阻断工作台打开。 */
  static async load(context: common.UIAbilityContext, key: string): Promise<Subscription[]> {
    if (key.length === 0) {
      return [];
    }
    try {
      const store: preferences.Preferences = await SubscriptionStore.open(context);
      const raw: string = store.getSync(key, '') as string;
      return parseSubscriptions(raw);
    } catch (err) {
      Logger.warn('订阅持久化读取失败：' + (err as Error).message, 'data');
      return [];
    }
  }

  /** 写入某连接的订阅意图；失败只记日志，不影响内存中的订阅继续工作。 */
  static async save(context: common.UIAbilityContext, key: string,
    subs: Subscription[]): Promise<void> {
    if (key.length === 0) {
      return;
    }
    const store: preferences.Preferences = await SubscriptionStore.open(context);
    store.putSync(key, serializeSubscriptions(subs));
    await store.flush();
  }
}
