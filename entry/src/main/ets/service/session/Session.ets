import { CangjieWireNode } from '../../cj/CangjieBridge';
import { ConnectionOptions } from './ConnectionOptions';
import { HandshakeResult } from './Handshake';
import { CommandRouter } from './Router';
import { StateListener } from './ConnectionState';

/**
 * 会话接口。
 *
 * Standalone 与 Sentinel 对界面暴露同一组能力，界面因此不需要判断「这次连的是哪种拓扑」。
 * 接口只包含界面真正会用到的方法：多一个 `getTransport()` 之类，
 * 界面就会开始依赖连接内部结构，之后再换实现就得改页面。
 */
export interface RedisSession {
  /** 建立连接并完成握手。失败时抛出带分类的 `HandshakeError`。 */
  connectWith(options: ConnectionOptions): Promise<HandshakeResult>;
  getRouter(): CommandRouter;
  /** 仓颉引擎内的会话标识；写回等桥接调用据此定位会话。 */
  engineId(): string;
  execute(args: string[], timeoutMs?: number): Promise<CangjieWireNode>;
  /** 流水线：一次写出多条命令并按顺序返回回复；用于键元信息这类批量读取。 */
  executeBatch(commands: string[][], timeoutMs?: number): Promise<CangjieWireNode[]>;
  ping(timeoutMs?: number): Promise<string>;
  onState(listener: StateListener): void;
  getState(): string;
  getDetail(): string;
  /** 手动重连：只在「失败」或「重连中」两个状态下有效。 */
  reconnectNow(): void;
  close(): Promise<void>;
}
