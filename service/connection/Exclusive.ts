import { RedisConnection, PushListener } from './RedisConnection.ts';
import { ConnectionOptions, cloneOptions } from './ConnectionOptions.ts';
import { RespValue } from '../../protocol/resp/RespValue.ts';
import { isExclusiveCommand, parsePushFrame, PushMessage } from './ExclusiveCommand.ts';
import { Logger } from '../../common/logger/Logger.ts';

/**
 * 独占连接：订阅与阻塞命令专用。
 *
 * `SUBSCRIBE` 之后这条连接就不能再跑普通命令了——Redis 只允许它继续订阅/退订，
 * 其他命令会被服务端拒绝，而 `BLPOP` 这类阻塞命令则会把整条连接卡住几十秒。
 * 所以不能复用主连接：主界面还在浏览键、跑 `DBSIZE`，被一条订阅顶住队列，
 * 用户看到的就是「点了没反应，过一会儿集体返回」。
 *
 * 这里为一次订阅单开一条短生命周期连接，用完即关。连接数是有成本的，
 * 但只在用户主动订阅时产生，且订阅结束就释放——比让主连接进入不可恢复的状态划算。
 */

export type MessageListener = (channel: string, payload: string) => void;

export class ExclusiveSession {
  private readonly conn: RedisConnection = new RedisConnection();
  private active: boolean = false;
  private channel: string = '';

  /** 建立独占连接并订阅一个频道。 */
  async subscribe(base: ConnectionOptions, channel: string, onMessage: MessageListener): Promise<void> {
    await this.open(base, (message: PushMessage): void => onMessage(message.channel, message.payload));
    this.channel = channel;
    await this.conn.sendExclusive(['SUBSCRIBE', channel]);
    Logger.info('独占连接已订阅 ' + channel, 'conn');
  }

  /**
   * 通用入口：在独占连接上发送任意独占命令（`MONITOR`、`BLPOP`…）。
   *
   * 先校验白名单，再复用同一条连接发送。控制台接入后直接走这里，
   * 不必为每种命令再写一遍建连逻辑。
   */
  async run(base: ConnectionOptions, args: string[], onFrame: (message: PushMessage) => void): Promise<void> {
    if (!isExclusiveCommand(args)) {
      throw new Error('不是独占命令：' + (args.length > 0 ? args[0] : ''));
    }
    if (!this.active) {
      await this.open(base, onFrame);
    }
    await this.conn.sendExclusive(args);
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
    await this.conn.close();
  }

  private async open(base: ConnectionOptions, onFrame: (message: PushMessage) => void): Promise<void> {
    const target: ConnectionOptions = cloneOptions(base);
    // Sentinel 的地址解析由主会话负责；独占连接直接连已经解析出的主节点
    target.topology = 'standalone';
    target.masterName = '';
    // 短生命周期连接不自动重连：断了就重订阅，后台悄悄重连会让「订阅静默失效」很难发现
    target.autoReconnect = false;
    target.clientName = 'reddy-sub';

    await this.conn.connectWith(target);
    this.active = true;
    const listener: PushListener = (value: RespValue): void => {
      const message: PushMessage | null = parsePushFrame(value);
      if (message !== null) {
        onFrame(message);
      }
    };
    this.conn.onPush(listener);
  }
}
