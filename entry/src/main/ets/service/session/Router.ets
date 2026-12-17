import { CangjieWireNode } from '../../cj/CangjieBridge';
import { isError } from '../../data/RespRead';

/**
 * 路由接口：Standalone / Sentinel / Cluster 对上层暴露同一组能力，
 * 区别只在「一条命令该发到哪个连接」。界面只持有 `CommandRouter`。
 */

export const TOPO_STANDALONE: string = 'standalone';
export const TOPO_SENTINEL: string = 'sentinel';
export const TOPO_CLUSTER: string = 'cluster';

export interface CommandExecutor {
  execute(args: string[], timeoutMs: number): Promise<CangjieWireNode>;
}

export interface CommandRouter {
  topology(): string;
  execute(args: string[], timeoutMs: number): Promise<CangjieWireNode>;
  /** 当前生效的库号。集群下恒为 0，因为集群只支持 db0。 */
  currentDb(): number;
  /** 显式推进当前库号；切库入口在 SELECT 成功后调用。 */
  setCurrentDb(db: number): void;
  /** 连接重建后清掉路由缓存（槽位表、主节点地址等）。 */
  reset(): void;
}

/** 跟踪 `SELECT` 的结果，返回执行之后的库号；失败不跟随。 */
export function nextDbAfter(currentDb: number, args: string[], reply: CangjieWireNode): number {
  if (isError(reply)) {
    return currentDb;
  }
  if (args.length !== 2) {
    return currentDb;
  }
  if (args[0].toUpperCase() !== 'SELECT') {
    return currentDb;
  }
  const target: number = parseDbIndex(args[1]);
  return target >= 0 ? target : currentDb;
}

/** 只接受纯十进制数字：`SELECT -1` / `SELECT 1.0` / `SELECT 0x10` 都判为非法。 */
export function parseDbIndex(text: string): number {
  if (text.length === 0) {
    return -1;
  }
  for (let i: number = 0; i < text.length; i++) {
    const code: number = text.charCodeAt(i);
    if (code < 0x30 || code > 0x39) {
      return -1;
    }
  }
  const value: number = Number(text);
  return isFinite(value) ? value : -1;
}
