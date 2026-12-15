import { TOPO_CLUSTER } from './Router';
import type { CommandExecutor, CommandRouter } from './Router';
import { assertWritable } from '../../domain/policy/CommandPolicy';
import { RespValue } from '../../protocol/resp/RespValue';
import { itemsOf, textOf } from '../../data/RespRead';
import {
  ClusterTable, NodeAddress, Redirect, parseClusterSlots, parseRedirect, routeKey, slotOf
} from './ClusterTopology';

/**
 * 集群路由。
 *
 * 一条命令的旅程：算出槽位 → 查表找到主节点 → 发过去。
 * 没命中表、或者表过期时，服务端会回 `-MOVED`（槽已迁走）或 `-ASK`（正在迁），
 * 两者的区别必须严格对待：
 *
 * - `MOVED`：这个槽永久改判，更新表后重试——不更新表的话，同一个键会一直多一跳。
 * - `ASK`：只是一次性改道，**不能**更新表，而且要在这条临时连接上先发 `ASKING`，
 *   否则目标节点会因为「槽不归我」而拒绝。
 *
 * 连接按需建立并缓存：集群里真正被访问到的主节点通常只有几个，
 * 连接时就把 3 主 3 从全部连上是纯粹的启动延迟。
 */

export interface ClusterNodeConnector {
  connect(host: string, port: number): Promise<CommandExecutor>;
}

export class ClusterRouter implements CommandRouter {
  private readonly seed: CommandExecutor;
  private readonly connector: ClusterNodeConnector;
  private readonly table: ClusterTable = new ClusterTable();
  private readonly nodes: Map<string, CommandExecutor> = new Map();
  private loaded: boolean = false;
  /** 入口地址：`CLUSTER SLOTS` 里 host 为空串时用它兜底（NAT 场景常见）。 */
  private readonly seedHost: string;

  constructor(seed: CommandExecutor, connector: ClusterNodeConnector, seedHost: string) {
    this.seed = seed;
    this.connector = connector;
    this.seedHost = seedHost;
  }

  topology(): string {
    return TOPO_CLUSTER;
  }

  /** 集群只支持 db0；界面上显示其它库号只会误导。 */
  currentDb(): number {
    return 0;
  }

  /** 集群库号恒 0，显式 setter 空实现，保持接口一致。 */
  setCurrentDb(_db: number): void {
  }

  /** 连接重建后清缓存：旧节点可能已经不再是主节点。 */
  reset(): void {
    this.loaded = false;
    this.table.clear();
  }

  /** 拉一次槽位表。连上之后必须先成功调用一次，否则所有带键命令都要多一跳 MOVED。 */
  async open(): Promise<void> {
    await this.refresh();
    if (this.table.size() === 0) {
      throw new Error('CLUSTER SLOTS 没有返回槽位：目标可能不是集群模式，或当前用户无权读取集群信息');
    }
  }

  async refresh(): Promise<void> {
    const reply: RespValue = await this.seed.execute(['CLUSTER', 'SLOTS'], 5000);
    const ranges = parseClusterSlots(reply);
    for (let i: number = 0; i < ranges.length; i++) {
      if (ranges[i].host.length === 0) {
        ranges[i].host = this.seedHost;
      }
    }
    if (ranges.length > 0) {
      this.table.replace(ranges);
      this.loaded = true;
    }
  }

  /** 已加载的槽位区间数；0 表示还没拿到表。 */
  slotRangeCount(): number {
    return this.table.size();
  }

  /** 已建立的节点连接数（含入口节点之外的所有按需连接）。 */
  nodeCount(): number {
    return this.nodes.size;
  }

  /** 槽位表里出现过的全部主节点，按 host:port 去重。 */
  masterAddresses(): NodeAddress[] {
    const list: NodeAddress[] = [];
    const seen: Set<string> = new Set<string>();
    const ranges = this.table.all();
    for (let i: number = 0; i < ranges.length; i++) {
      const id: string = ranges[i].host + ':' + ranges[i].port.toString();
      if (seen.has(id)) {
        continue;
      }
      seen.add(id);
      const node: NodeAddress = new NodeAddress();
      node.host = ranges[i].host;
      node.port = ranges[i].port;
      list.push(node);
    }
    return list;
  }

  /**
   * 集群全量扫键：SCAN 是「节点本地」命令，必须逐个主节点扫完再合并，
   * 只发给入口节点会漏掉其它分片上的键。
   */
  async scanAll(match: string, timeoutMs: number): Promise<string[]> {
    if (!this.loaded) {
      await this.refresh();
    }
    const targets: NodeAddress[] = this.masterAddresses();
    const out: string[] = [];
    if (targets.length === 0) {
      const reply: RespValue = await this.seed.execute(['SCAN', '0', 'COUNT', '500'], timeoutMs);
      this.collectScanKeys(reply, out);
      return out;
    }
    for (let i: number = 0; i < targets.length; i++) {
      const exec: CommandExecutor = await this.nodeFor(targets[i].host, targets[i].port);
      let cursor: string = '0';
      // 每个分片最多 200 轮，避免异常拓扑下无限扫
      for (let round: number = 0; round < 200; round++) {
        const args: string[] = ['SCAN', cursor, 'COUNT', '500'];
        if (match.length > 0) {
          args.push('MATCH', match);
        }
        const reply: RespValue = await exec.execute(args, timeoutMs);
        const next: string = this.collectScanKeys(reply, out);
        if (next === '0' || next.length === 0) {
          break;
        }
        cursor = next;
      }
    }
    return out;
  }

  /** 取出 SCAN 回复里的键名，返回下一轮游标。 */
  private collectScanKeys(reply: RespValue, out: string[]): string {
    const parts: RespValue[] = itemsOf(reply);
    if (parts.length < 2) {
      return '0';
    }
    const names: RespValue[] = itemsOf(parts[1]);
    for (let i: number = 0; i < names.length; i++) {
      const key: string = textOf(names[i]);
      if (key.length > 0) {
        out.push(key);
      }
    }
    return textOf(parts[0]);
  }

  async execute(args: string[], timeoutMs: number): Promise<RespValue> {
    assertWritable(args);
    if (!this.loaded) {
      await this.refresh();
    }
    const key: string | null = routeKey(args);
    const slot: number = key === null ? -1 : slotOf(key);
    const target: CommandExecutor = slot < 0 ? this.seed : await this.nodeForSlot(slot);

    let reply: RespValue = await target.execute(args, timeoutMs);
    // 最多两次改道：MOVED 之后又 ASK（迁移动态中）是合法序列，
    // 但无限跟随意味着拓扑在两个节点之间来回抖，得让调用方看到错误。
    for (let hop: number = 0; hop < 2; hop++) {
      const redirect: Redirect | null = parseRedirect(reply);
      if (redirect === null) {
        return reply;
      }
      if (redirect.kind === 'MOVED') {
        this.table.applyMoved(redirect.slot, redirect.host, redirect.port);
        reply = await (await this.nodeFor(redirect.host, redirect.port)).execute(args, timeoutMs);
      } else {
        const askNode: CommandExecutor = await this.nodeFor(redirect.host, redirect.port);
        // ASKING 只对紧随其后的一条命令生效，且不改表
        await askNode.execute(['ASKING'], timeoutMs);
        reply = await askNode.execute(args, timeoutMs);
      }
    }
    return reply;
  }

  /** 关闭所有按需建立的节点连接；入口连接由会话负责。 */
  async shutdown(): Promise<void> {
    const keys: string[] = [];
    this.nodes.forEach((_exec: CommandExecutor, key: string) => {
      keys.push(key);
    });
    for (let i: number = 0; i < keys.length; i++) {
      const exec: CommandExecutor | undefined = this.nodes.get(keys[i]);
      if (exec !== undefined && exec instanceof CloseableExecutor) {
        await (exec as CloseableExecutor).close();
      }
    }
    this.nodes.clear();
    this.loaded = false;
    this.table.clear();
  }

  private async nodeForSlot(slot: number): Promise<CommandExecutor> {
    const node: NodeAddress | null = this.table.masterFor(slot);
    if (node === null) {
      return this.seed;
    }
    return await this.nodeFor(node.host, node.port);
  }

  private async nodeFor(host: string, port: number): Promise<CommandExecutor> {
    const key: string = host + ':' + port.toString();
    const cached: CommandExecutor | undefined = this.nodes.get(key);
    if (cached !== undefined) {
      // 节点连接不开自动重连（主从切换后可能已经变成从节点），断了就是断了。
      // 但缓存不能跟着烂：不在这里丢掉它，这个槽位上的每条命令都会一直失败，
      // 而入口连接明明是好的——用户只会看到「键列表加载失败」。
      if (cached instanceof CloseableExecutor && !(cached as CloseableExecutor).isAlive()) {
        this.nodes.delete(key);
        (cached as CloseableExecutor).close().catch(() => {
          // 已经断了的连接关不关都无所谓
        });
      } else {
        return cached;
      }
    }
    const exec: CommandExecutor = await this.connector.connect(host, port);
    this.nodes.set(key, exec);
    return exec;
  }
}

/**
 * 可关闭的执行器。
 *
 * 路由只依赖 `CommandExecutor`（发命令），但关闭节点连接需要 `close()`。
 * 用这个窄接口而不是直接依赖 `RedisConnection`，路由层仍然能在 Node 里用假对象测。
 */
export abstract class CloseableExecutor implements CommandExecutor {
  abstract execute(args: string[], timeoutMs: number): Promise<RespValue>;

  abstract close(): Promise<void>;

  /** 底层连接是否还能用；路由据此决定是复用缓存还是重建。 */
  abstract isAlive(): boolean;
}
