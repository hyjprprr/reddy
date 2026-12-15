import { RedisConnection } from './RedisConnection';
import { ConnectionOptions, cloneOptions } from './ConnectionOptions';
import { HandshakeResult, HandshakeError } from './Handshake';
import type { CommandExecutor, CommandRouter } from './Router';
import { ClusterRouter, CloseableExecutor } from './ClusterRouter';
import type { ClusterNodeConnector } from './ClusterRouter';
import { RespValue, RespSimple, RespBulk, RespErrorReply } from '../../protocol/resp/RespValue';
import {
  StateListener, CONN_IDLE, CONN_CONNECTING, CONN_CONNECTED, CONN_RECONNECTING, CONN_CLOSED, CONN_FAILED
} from './ConnectionState';
import { RedisSession } from './Session';

/**
 * 集群会话。
 *
 * 由「入口连接 + 若干按需节点连接」组成：入口连接只用来读一次槽位表，
 * 之后真正跑命令的是各主节点自己的连接。节点连接全部关掉自动重连——
 * 主从切换后旧地址可能变成从节点，让连接自己重连回去会静默读到旧数据，
 * 重新解析拓扑才是唯一正确的恢复方式。
 */
class NodeLink extends CloseableExecutor {
  private readonly conn: RedisConnection;

  constructor(conn: RedisConnection) {
    super();
    this.conn = conn;
  }

  execute(args: string[], timeoutMs: number): Promise<RespValue> {
    return this.conn.execute(args, timeoutMs);
  }

  close(): Promise<void> {
    return this.conn.close();
  }

  /** 节点连接不开自动重连，断了就是断了：让路由丢掉缓存重建一条。 */
  isAlive(): boolean {
    return this.conn.getState() === CONN_CONNECTED;
  }
}

export class ClusterSession implements RedisSession, ClusterNodeConnector {
  private readonly seedConn: RedisConnection = new RedisConnection();
  private router: ClusterRouter | null = null;
  private base: ConnectionOptions | null = null;
  private listener: StateListener | null = null;
  private state: string = CONN_IDLE;
  private detail: string = '';
  private nodeCount: number = 0;

  constructor() {
    // 入口连接承载无键命令（PING / SCAN / INFO / DBSIZE）：它断了而会话还报
    // 「已连接」，界面上每个操作都失败却找不到原因。节点连接不转发——单个
    // 节点掉线时其它节点仍可用，把它升级成整个会话失败属于过度反应。
    this.seedConn.onState((state: string, detail: string): void => {
      if (state === CONN_CONNECTED) {
        this.setState(CONN_CONNECTED, this.describeConnected());
        return;
      }
      if (state === CONN_CONNECTING || state === CONN_RECONNECTING ||
        state === CONN_FAILED || state === CONN_CLOSED) {
        this.setState(state, '集群入口 ' + detail);
      }
    });
  }

  onState(listener: StateListener): void {
    this.listener = listener;
  }

  getState(): string {
    return this.state;
  }

  getDetail(): string {
    return this.detail;
  }

  async connectWith(options: ConnectionOptions): Promise<HandshakeResult> {
    this.base = cloneOptions(options);
    this.setState(CONN_CONNECTING, '正在连接集群入口 ' + options.host + ':' + options.port.toString());

    const seedOptions: ConnectionOptions = cloneOptions(options);
    // 集群只支持 db0：带库号会让握手前的 SELECT 直接失败
    seedOptions.db = 0;
    seedOptions.topology = 'cluster';
    seedOptions.autoReconnect = true;

    try {
      await this.seedConn.connectWith(seedOptions);
    } catch (err) {
      const code: string = err instanceof HandshakeError ? (err as HandshakeError).code : 'network';
      const message: string = '集群入口连接失败：' + (err as Error).message;
      this.setState(CONN_FAILED, message);
      throw new HandshakeError(code, message);
    }

    const router: ClusterRouter = new ClusterRouter(this.seedConn, this, options.host);
    try {
      await router.open();
    } catch (err) {
      this.setState(CONN_FAILED, (err as Error).message);
      throw err as Error;
    }
    this.router = router;
    this.nodeCount = router.slotRangeCount();

    const result: HandshakeResult = this.summarize(options);
    this.setState(CONN_CONNECTED, this.describeConnected());
    return result;
  }

  /** 按需建立到某个主节点的连接（ClusterNodeConnector 实现）。 */
  async connect(host: string, port: number): Promise<CommandExecutor> {
    const base: ConnectionOptions | null = this.base;
    if (base === null) {
      throw new Error('缺少连接参数');
    }
    const target: ConnectionOptions = cloneOptions(base);
    target.host = host;
    target.port = port;
    target.db = 0;
    target.topology = 'standalone';
    target.masterName = '';
    target.autoReconnect = false;
    const conn: RedisConnection = new RedisConnection();
    try {
      await conn.connectWith(target);
    } catch (err) {
      // 节点连不上要说清是哪个节点：CLUSTER SLOTS 里的地址可能写的是集群内网 IP，
      // 客户端按它去连必然失败，只报一句底层错误用户根本不知道该改什么
      throw new Error('无法连接集群节点 ' + host + ':' + port.toString() + '：' + (err as Error).message);
    }
    return new NodeLink(conn);
  }

  getRouter(): CommandRouter {
    const router: ClusterRouter | null = this.router;
    if (router === null) {
      throw new Error('尚未连接');
    }
    return router;
  }

  async execute(args: string[], timeoutMs: number = 5000): Promise<RespValue> {
    const router: ClusterRouter | null = this.router;
    if (router === null) {
      throw new Error('尚未连接');
    }
    return router.execute(args, timeoutMs);
  }

  /** 集群全量扫键：逐个主节点 SCAN 后合并，入口节点单扫会漏键。 */
  async scanAllKeys(match: string, timeoutMs: number = 5000): Promise<string[]> {
    const router: ClusterRouter | null = this.router;
    if (router === null) {
      throw new Error('尚未连接');
    }
    return router.scanAll(match, timeoutMs);
  }

  /**
   * 流水线逐条走路由。
   *
   * 集群里不同键可能落在不同节点，真正的批量化需要按节点分组再合并，
   * 而元信息读取只要「少几次等待」；逐条执行已经能复用每条连接的队列，
   * 且某条失败时能准确告诉调用方是哪一条。
   */
  async executeBatch(commands: string[][], timeoutMs: number = 5000): Promise<RespValue[]> {
    const out: RespValue[] = [];
    for (let i: number = 0; i < commands.length; i++) {
      out.push(await this.execute(commands[i], timeoutMs));
    }
    return out;
  }

  async ping(timeoutMs: number = 5000): Promise<string> {
    const value: RespValue = await this.execute(['PING'], timeoutMs);
    if (value instanceof RespErrorReply) {
      throw new Error(value.message);
    }
    if (value instanceof RespSimple) {
      return value.text;
    }
    if (value instanceof RespBulk) {
      return (value as RespBulk).text();
    }
    return '非预期回复：' + value.kind;
  }

  /** 供状态栏展示：槽位区间数 + 已连接节点数。 */
  routeText(): string {
    const router: ClusterRouter | null = this.router;
    if (router === null) {
      return '未解析';
    }
    return '集群 ' + router.slotRangeCount().toString() + ' 段槽位 · ' +
      (router.nodeCount() + 1).toString() + ' 条节点连接';
  }

  reconnectNow(): void {
    const router: ClusterRouter | null = this.router;
    if (router === null) {
      return;
    }
    this.setState(CONN_RECONNECTING, '正在重新读取集群槽位表…');
    router.refresh().then(() => {
      this.setState(CONN_CONNECTED, this.describeConnected());
    }).catch((err: Error) => {
      this.setState(CONN_FAILED, '重新解析集群拓扑失败：' + err.message);
    });
  }

  async close(): Promise<void> {
    const router: ClusterRouter | null = this.router;
    this.router = null;
    if (router !== null) {
      await router.shutdown();
    }
    await this.seedConn.close();
    this.setState(CONN_CLOSED, '已断开');
  }

  private summarize(options: ConnectionOptions): HandshakeResult {
    const notes: string[] = [];
    const router: ClusterRouter | null = this.router;
    if (router !== null) {
      notes.push(router.slotRangeCount().toString() + ' 段槽位');
    }
    const handshake: HandshakeResult | null = this.seedConn.getHandshake();
    let protocol: string = '2';
    let version: string = '';
    let authenticated: boolean = false;
    if (handshake !== null) {
      protocol = handshake.protocol;
      version = handshake.serverVersion;
      authenticated = handshake.authenticated;
      for (let i: number = 0; i < handshake.notes.length; i++) {
        notes.push(handshake.notes[i]);
      }
    }
    return new HandshakeResult(protocol, version, authenticated, 0, notes);
  }

  private describeConnected(): string {
    const parts: string[] = [];
    const base: ConnectionOptions | null = this.base;
    if (base !== null) {
      parts.push('集群 ' + base.host + ':' + base.port.toString());
    }
    const router: ClusterRouter | null = this.router;
    if (router !== null) {
      parts.push(router.slotRangeCount().toString() + ' 段槽位 · ' +
        (router.nodeCount() + 1).toString() + ' 条连接');
    }
    return parts.join(' · ');
  }

  private setState(state: string, detail: string): void {
    this.state = state;
    this.detail = detail;
    const listener: StateListener | null = this.listener;
    if (listener !== null) {
      listener(state, detail);
    }
  }
}
