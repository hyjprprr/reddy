import { ConnectionOptions } from './ConnectionOptions.ts';
import { HandshakeResult } from './Handshake.ts';
import { CommandRouter } from './Router.ts';
import { StateListener } from './ConnectionState.ts';
import { RespValue } from '../../protocol/resp/RespValue.ts';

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
  execute(args: string[], timeoutMs?: number): Promise<RespValue>;
  /** 流水线：一次写出多条命令并按顺序返回回复；用于键元信息这类批量读取。 */
  executeBatch(commands: string[][], timeoutMs?: number): Promise<RespValue[]>;
  ping(timeoutMs?: number): Promise<string>;
  onState(listener: StateListener): void;
  getState(): string;
  getDetail(): string;
  /** 手动重连：只在「失败」或「重连中」两个状态下有效。 */
  reconnectNow(): void;
  close(): Promise<void>;
}
