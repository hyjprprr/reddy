import { RedisConnection, PushListener } from './RedisConnection';
import { ConnectionOptions, cloneOptions } from './ConnectionOptions';
import { RespValue } from '../../protocol/resp/RespValue';
import { isExclusiveCommand, parsePushFrame, PushMessage } from './ExclusiveCommand';
import {
  Subscription, SubscriptionSet, PubMessage, SUB_EXACT, SUB_PATTERN
} from '../../shell/PubSubModel';
import { Logger } from '../../common/logger/Logger';
import { systemDateTime } from '@kit.BasicServicesKit';
import { formatClockMs } from '../../format/TimeDisplay';

/**
 * 独占连接：订阅与阻塞命令专用。
 *
 * `SUBSCRIBE` 之后这条连接就不能再跑普通命令了——Redis 只允许它继续订阅/退订，
 * 其他命令会被服务端拒绝，而 `BLPOP` 这类阻塞命令则会把整条连接卡住几十秒。
 * 所以不能复用主连接：主界面还在浏览键、跑 `DBSIZE`，被一条订阅顶住队列，
 * 用户看到的就是「点了没反应，过一会儿集体返回」。
 *
 * 这里为订阅工作台开一条长生命周期连接，维护精确频道与模式两个集合，
 * 支持增量订阅/退订。连接参数沿用已解析的主节点、standalone、不自动重连——
 * 订阅静默失效比断线更糟，宁可显式报错让用户重新订阅。
 */

export type MessageListener = (channel: string, payload: string) => void;
/** 工作台用的富消息回调：带时间、模式标记与命中模式。 */
export type RichMessageListener = (message: PubMessage) => void;
/** 连接状态变化回调：connected / closed / failed。 */
export type SubStateListener = (state: string, detail: string) => void;

export class ExclusiveSession {
  private readonly conn: RedisConnection = new RedisConnection();
  private active: boolean = false;
  private channel: string = '';
  private readonly subs: SubscriptionSet = new SubscriptionSet();
  private richListener: RichMessageListener | null = null;
  private stateListener: SubStateListener | null = null;

  /**
   * 建立独占连接并订阅一个频道（DiagPane 的旧入口，保持兼容）。
   */
  async subscribe(base: ConnectionOptions, channel: string, onMessage: MessageListener): Promise<void> {
    await this.open(base);
    this.channel = channel;
    this.subs.add(SUB_EXACT, channel);
    await this.conn.sendExclusive(['SUBSCRIBE', channel]);
    this.conn.onPush((value: RespValue): void => {
      const message: PushMessage | null = parsePushFrame(value);
      if (message !== null) {
        onMessage(message.channel, message.payload);
      }
    });
    Logger.info('独占连接已订阅 ' + channel, 'conn');
  }

  /**
   * 工作台入口：建立连接（若尚未建立）并按集合订阅。
   * onMessage 收到带时间与模式标记的富消息。
   */
  async openWorkbench(base: ConnectionOptions, onMessage: RichMessageListener,
    onState: SubStateListener): Promise<void> {
    this.richListener = onMessage;
    this.stateListener = onState;
    if (!this.active) {
      await this.open(base);
    }
  }

  /** 增量订阅一个精确频道；已在集合中返回 false，不下发命令。 */
  async addChannel(name: string): Promise<boolean> {
    if (!this.subs.add(SUB_EXACT, name)) {
      return false;
    }
    await this.conn.sendExclusive(['SUBSCRIBE', name]);
    Logger.info('订阅频道 ' + name, 'conn');
    return true;
  }

  /** 增量订阅一个模式；已在集合中返回 false。 */
  async addPattern(name: string): Promise<boolean> {
    if (!this.subs.add(SUB_PATTERN, name)) {
      return false;
    }
    await this.conn.sendExclusive(['PSUBSCRIBE', name]);
    Logger.info('订阅模式 ' + name, 'conn');
    return true;
  }

  /** 退订一个精确频道；不存在返回 false。 */
  async removeChannel(name: string): Promise<boolean> {
    if (!this.subs.remove(SUB_EXACT, name)) {
      return false;
    }
    await this.conn.sendExclusive(['UNSUBSCRIBE', name]);
    return true;
  }

  /** 退订一个模式；不存在返回 false。 */
  async removePattern(name: string): Promise<boolean> {
    if (!this.subs.remove(SUB_PATTERN, name)) {
      return false;
    }
    await this.conn.sendExclusive(['PUNSUBSCRIBE', name]);
    return true;
  }

  /** 当前订阅快照（深拷贝，防止调用方改坏内部集合）。 */
  subscriptions(): Subscription[] {
    return this.subs.all();
  }

  hasSubscription(kind: string, name: string): boolean {
    return this.subs.has(kind, name);
  }

  /**
   * 通用入口：在独占连接上发送任意独占命令（`MONITOR`、`BLPOP`…）。
   */
  async run(base: ConnectionOptions, args: string[], onFrame: (message: PushMessage) => void): Promise<void> {
    if (!isExclusiveCommand(args)) {
      throw new Error('不是独占命令：' + (args.length > 0 ? args[0] : ''));
    }
    if (!this.active) {
      await this.open(base);
    }
    await this.conn.sendExclusive(args);
    this.conn.onPush((value: RespValue): void => {
      const message: PushMessage | null = parsePushFrame(value);
      if (message !== null) {
        onFrame(message);
      }
    });
  }

  getChannel(): string {
    return this.channel;
  }

  isActive(): boolean {
    return this.active;
  }

  async close(): Promise<void> {
    if (!this.active) {
      return;
    }
    this.active = false;
    this.subs.clear();
    await this.conn.close();
    if (this.stateListener !== null) {
      this.stateListener('closed', '订阅已关闭');
    }
  }

  private async open(base: ConnectionOptions): Promise<void> {
    const target: ConnectionOptions = cloneOptions(base);
    // Sentinel 的地址解析由主会话负责；独占连接直接连已经解析出的主节点
    target.topology = 'standalone';
    target.masterName = '';
    // 短生命周期连接不自动重连：断了就重新订阅，后台悄悄重连会让「订阅静默失效」很难发现
    target.autoReconnect = false;
    target.clientName = 'reddy-sub';

    this.conn.onState((state: string, detail: string): void => {
      if (this.stateListener !== null && this.active) {
        this.stateListener(state, detail);
      }
    });
    await this.conn.connectWith(target);
    this.active = true;

    const listener: PushListener = (value: RespValue): void => {
      const parsed: PushMessage | null = parsePushFrame(value);
      if (parsed === null || this.richListener === null) {
        return;
      }
      // 时间由系统时钟生成（不用 Date.now），仅在工作台模式下构造富消息
      const stamp: string = formatClockMs(
        systemDateTime.getTime(), new Date().getTimezoneOffset());
      const rich: PubMessage = new PubMessage(
        parsed.kind, parsed.channel, parsed.pattern, parsed.payload, stamp);
      this.richListener(rich);
    };
    this.conn.onPush(listener);
    if (this.stateListener !== null) {
      this.stateListener('connected', '订阅连接已建立');
    }
  }

}
