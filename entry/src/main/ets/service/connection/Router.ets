import { RespValue, RespErrorReply } from '../../protocol/resp/RespValue';
import { assertWritable } from '../../domain/policy/CommandPolicy';

/**
 * 路由层。
 *
 * 三种拓扑（Standalone / Sentinel / Cluster）对上层暴露同一个接口，
 * 区别只在于「一条命令该发到哪个连接」。上层视图与 ViewModel 永远只持有
 * `CommandRouter`，因此从单机切到集群不需要改任何界面代码。
 *
 * `CommandExecutor` 是刻意收窄的接口：路由器只需要「发一条命令拿一个回复」，
 * 不应该拿到连接的开关、事件、握手状态。依赖越窄，就越容易在 Node 里用假对象验。
 */

export const TOPO_STANDALONE: string = 'standalone';
export const TOPO_SENTINEL: string = 'sentinel';
export const TOPO_CLUSTER: string = 'cluster';

export interface CommandExecutor {
  execute(args: string[], timeoutMs: number): Promise<RespValue>;
}

export interface CommandRouter {
  topology(): string;
  execute(args: string[], timeoutMs: number): Promise<RespValue>;
  /** 当前生效的库号。集群下恒为 0，因为集群只支持 db0。 */
  currentDb(): number;
  /**
   * 显式推进当前库号。切库入口在 SELECT 成功后调用：
   * execute 内部的隐式 observe 在部分会话包装下不会回写到界面持有的 Router，
   * 显式 setter 让事实源的更新不依赖包装链。
   */
  setCurrentDb(db: number): void;
  /** 连接重建后清掉路由缓存（槽位表、主节点地址等）。 */
  reset(): void;
}

/**
 * 单机路由：只有一条连接，没有第二条路可走。
 *
 * 它唯一需要维护的状态是「库号」——用户在控制台敲了 `SELECT 3` 之后，
 * 界面上的当前库必须跟着变，否则后续操作说明与实际数据不在同一个库里。
 * 这个状态只能由路由层记录：`SELECT` 是连接级副作用，不影响回复内容。
 */
export class StandaloneRouter implements CommandRouter {
  private readonly conn: CommandExecutor;
  private db: number;

  constructor(conn: CommandExecutor, initialDb: number = 0) {
    this.conn = conn;
    this.db = initialDb;
  }

  topology(): string {
    return TOPO_STANDALONE;
  }

  currentDb(): number {
    return this.db;
  }

  setCurrentDb(db: number): void {
    this.db = db;
  }

  async execute(args: string[], timeoutMs: number): Promise<RespValue> {
    // 控制台等调用方直接走 router：护栏也必须在这一层，不能只靠连接对象
    assertWritable(args);
    const reply: RespValue = await this.conn.execute(args, timeoutMs);
    this.observe(args, reply);
    return reply;
  }

  /** 单机路由没有缓存可清；保留方法是为了让上层不必判断拓扑类型。 */
  reset(): void {
  }

  private observe(args: string[], reply: RespValue): void {
    this.db = nextDbAfter(this.db, args, reply);
  }
}

/**
 * 跟踪 `SELECT` 的结果，返回执行之后的库号。
 *
 * 抽成函数而不是各路由自己写一遍：Sentinel 路由在切换主节点后也要继续跟库，
 * 两份实现只要有一处忘了「失败时不要跟随」，用户就会在界面上看到 db3、
 * 而命令实际落在 db0——这是最危险的一类界面错误。
 *
 * 只在成功时更新：失败的 `SELECT` 并没有切换库。
 */
export function nextDbAfter(currentDb: number, args: string[], reply: RespValue): number {
  if (reply instanceof RespErrorReply) {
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

/**
 * 解析库号参数。
 *
 * 只接受纯十进制数字：`SELECT -1`、`SELECT 1.0`、`SELECT 0x10` 在服务端都会被拒，
 * 这里提前判为「不是合法库号」，从而不去污染当前库号。
 */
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
