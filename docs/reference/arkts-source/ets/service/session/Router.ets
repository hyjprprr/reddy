import { CangjieWireNode } from '../../cj/CangjieBridge';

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

