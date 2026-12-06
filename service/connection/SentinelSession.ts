import { RedisConnection } from './RedisConnection.ts';
import { ConnectionOptions, cloneOptions } from './ConnectionOptions.ts';
import { HandshakeResult, HandshakeError } from './Handshake.ts';
import { CommandRouter } from './Router.ts';
import { RespValue, RespSimple, RespBulk, RespErrorReply } from '../../protocol/resp/RespValue.ts';
import {
  StateListener, CONN_IDLE, CONN_CONNECTING, CONN_CONNECTED, CONN_RECONNECTING, CONN_CLOSED, CONN_FAILED
} from './ConnectionState.ts';
import { RedisSession } from './Session.ts';
import {
  SentinelRouter, SentinelAddress, MasterLink, MasterLinkFactory,
  isSentinelMasterName, masterAddrArgs, parseMasterAddress
} from './Sentinel.ts';

/**
 * Sentinel 会话。
 *
 * 它由两条连接组成：一条长期停在 Sentinel 上（只用来问「主节点是谁」），
 * 另一条指向当前主节点（真正跑业务命令）。两者职责不同，因此不能合并——
 * 主节点切走时，问路的那条必须还活着，否则切换之后就再也没有人告诉我们新地址。
 *
 * 数据连接刻意**关闭**自动重连：主节点变更时若由数据连接自己重连回旧地址，
 * 就会连到一台已经降级的副本上，读命令静默返回旧数据。主节点地址只有一个权威来源，
 * 就是这里——`SentinelRouter` 解析到新地址后再建一条新连接。
 */

/** 把 `RedisConnection` 收窄成路由需要的「发命令 / 关闭」两件事。 */
class DataLink implements MasterLink {
  private readonly conn: RedisConnection;

  constructor(conn: RedisConnection) {
    this.conn = conn;
  }

  execute(args: string[], timeoutMs: number): Promise<RespValue> {
    // 走路由而不是队列：`SELECT` 的库号由路由器记录，界面读到的当前库才和命令一致
    return this.conn.getRouter().execute(args, timeoutMs);
  }

  close(): Promise<void> {
    return this.conn.close();
  }
}

export class SentinelSession implements RedisSession {
  private readonly sentinelConn: RedisConnection = new RedisConnection();
  private router: SentinelRouter | null = null;
  private dataConn: RedisConnection | null = null;
  private base: ConnectionOptions | null = null;
  private listener: StateListener | null = null;
  private state: string = CONN_IDLE;
  private detail: string = '';

  constructor() {
    // 哨兵连接承载「主节点在哪」这件事：它断了，会话就再也解析不出主节点，
    // 而界面若还停在「已连接」，用户的每条命令都只会收到一句没头没尾的失败。
    this.sentinelConn.onState((state: string, detail: string): void => {
      if (state === CONN_CONNECTED) {
        this.setState(CONN_CONNECTED, this.describeConnected());
        return;
      }
      if (state === CONN_CONNECTING || state === CONN_RECONNECTING ||
        state === CONN_FAILED || state === CONN_CLOSED) {
        this.setState(state, '哨兵 ' + detail);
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
    if (!isSentinelMasterName(options.masterName)) {
      const message: string = 'Sentinel 连接必须填写 master 名称（例如 mymaster）';
      this.setState(CONN_FAILED, message);
      throw new Error(message);
    }
    this.setState(CONN_CONNECTING, '正在连接 Sentinel ' + options.host + ':' + options.port.toString());

    const sentinelOptions: ConnectionOptions = cloneOptions(options);
    // Sentinel 不支持 SELECT：带上库号会让握手直接失败
    sentinelOptions.db = 0;
    sentinelOptions.topology = 'sentinel';
    sentinelOptions.autoReconnect = true;

    try {
      await this.sentinelConn.connectWith(sentinelOptions);
    } catch (err) {
      const code: string = err instanceof HandshakeError ? (err as HandshakeError).code : 'network';
      const message: string = 'Sentinel 连接失败：' + (err as Error).message;
      this.setState(CONN_FAILED, message);
      throw new HandshakeError(code, message);
    }

    const factory: MasterLinkFactory = (host: string, port: number): Promise<MasterLink> =>
      this.openMaster(host, port);
    const router: SentinelRouter = new SentinelRouter(this.sentinelConn, factory,
      options.masterName, options.db);
    this.router = router;

    try {
      await router.connectNow();
    } catch (err) {
      this.setState(CONN_FAILED, (err as Error).message);
      throw err as Error;
    }

    const result: HandshakeResult = this.summarize(options);
    this.setState(CONN_CONNECTED, this.describeConnected());
    return result;
  }

  getRouter(): CommandRouter {
    const router: SentinelRouter | null = this.router;
    if (router === null) {
      throw new Error('尚未连接');
    }
    return router;
  }

  /**
   * 下发命令。
   *
   * 不按会话状态在这里拦截：主节点切换后的第一次命令必须真的发出去，
   * 才能拿到那条 `READONLY` 并触发改道。若在这里按「状态不是 connected」拦掉，
   * 切换之后就永远恢复不了。
   */
  async execute(args: string[], timeoutMs: number = 5000): Promise<RespValue> {
    const router: SentinelRouter | null = this.router;
    if (router === null) {
      throw new Error('尚未连接');
    }
    return router.execute(args, timeoutMs);
  }

  /**
   * 流水线。
   *
   * 逐条走 `execute` 而不是在路由层也开一条批量通道：主节点可能刚好在批次中间被切换，
   * 逐条执行至少能让前半批正常返回、后半批给出明确错误；强行批量化会把
   * 「这批里哪几条已经成功」这个问题变得无法回答，而元信息读取恰恰需要这个信息。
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
      return value.text();
    }
    return '非预期回复：' + value.kind;
  }

  /** 当前主节点地址；未连上时为 null。 */
  getMaster(): SentinelAddress | null {
    const router: SentinelRouter | null = this.router;
    return router === null ? null : router.getMaster();
  }

  /** 供状态栏展示的一行拓扑描述。 */
  routeText(): string {
    const router: SentinelRouter | null = this.router;
    return router === null ? '未解析' : router.route().describe();
  }

  reconnectNow(): void {
    const router: SentinelRouter | null = this.router;
    if (router === null) {
      return;
    }
    this.setState(CONN_RECONNECTING, '正在重新解析 Sentinel 主节点…');
    router.refresh().then(() => {
      this.setState(CONN_CONNECTED, this.describeConnected());
    }).catch((err: Error) => {
      this.setState(CONN_FAILED, '重新解析失败：' + err.message);
    });
  }

  async close(): Promise<void> {
    const router: SentinelRouter | null = this.router;
    this.router = null;
    if (router !== null) {
      await router.shutdown();
    }
    const data: RedisConnection | null = this.dataConn;
    this.dataConn = null;
    if (data !== null) {
      await data.close();
    }
    await this.sentinelConn.close();
    this.setState(CONN_CLOSED, '已断开');
  }

  // ---- 内部 ----

  /**
   * 建一条到主节点的数据连接。每次主节点变更都会新建一条，
   * 因为旧连接上的库号、会话状态、被服务端记住的客户端名都已经过时。
   */
  private async openMaster(host: string, port: number): Promise<MasterLink> {
    const base: ConnectionOptions | null = this.base;
    if (base === null) {
      throw new Error('缺少连接参数');
    }
    await this.closeData();
    const target: ConnectionOptions = cloneOptions(base);
    target.host = host;
    target.port = port;
    target.topology = 'standalone';
    target.masterName = '';
    // 主节点切换后仍停在用户原来的库，而不是回到配置里的默认库
    const router: SentinelRouter | null = this.router;
    target.db = router === null ? base.db : router.currentDb();
    // 数据连接的重连由 SentinelRouter 负责：它知道新主节点是谁
    target.autoReconnect = false;

    const conn: RedisConnection = new RedisConnection();
    conn.onState((state: string, detail: string) => this.onDataState(state, detail));
    // 先挂上再握手：握手成功那一刻会回调「已连接」，此时界面需要能读到
    // 这条连接的握手结果（协议版本、服务端版本），否则状态栏只显示地址
    this.dataConn = conn;
    try {
      await conn.connectWith(target);
    } catch (err) {
      this.dataConn = null;
      throw err as Error;
    }
    return new DataLink(conn);
  }

  private async closeData(): Promise<void> {
    const conn: RedisConnection | null = this.dataConn;
    this.dataConn = null;
    if (conn !== null) {
      await conn.close();
    }
  }

  private onDataState(state: string, detail: string): void {
    if (state === CONN_CONNECTED) {
      this.setState(CONN_CONNECTED, this.describeConnected());
      return;
    }
    if (state === CONN_FAILED) {
      this.setState(CONN_FAILED, '主节点连接失败：' + detail);
    }
  }

  /** 把 Sentinel 侧与主节点侧的握手结果合成一条 `HandshakeResult`，界面无需区分拓扑。 */
  private summarize(options: ConnectionOptions): HandshakeResult {
    const notes: string[] = [];
    const router: SentinelRouter | null = this.router;
    if (router !== null) {
      notes.push(router.route().describe());
    }
    const data: RedisConnection | null = this.dataConn;
    const dataHandshake: HandshakeResult | null = data === null ? null : data.getHandshake();
    let protocol: string = '2';
    let version: string = '';
    let authenticated: boolean = false;
    if (dataHandshake !== null) {
      protocol = dataHandshake.protocol;
      version = dataHandshake.serverVersion;
      authenticated = dataHandshake.authenticated;
      for (let i: number = 0; i < dataHandshake.notes.length; i++) {
        notes.push(dataHandshake.notes[i]);
      }
    }
    return new HandshakeResult(protocol, version, authenticated, options.db, notes);
  }

  private describeConnected(): string {
    const parts: string[] = [];
    const base: ConnectionOptions | null = this.base;
    if (base !== null) {
      parts.push('Sentinel ' + base.host + ':' + base.port.toString());
    }
    const router: SentinelRouter | null = this.router;
    if (router !== null) {
      parts.push(router.route().describe());
    }
    const data: RedisConnection | null = this.dataConn;
    const handshake: HandshakeResult | null = data === null ? null : data.getHandshake();
    if (handshake !== null) {
      parts.push(handshake.describe());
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

/**
 * 只问「主节点是谁」，不建数据连接。
 *
 * 设置页的「测试连接」需要它：用户可能只想确认 Sentinel 地址与 master 名称对不对，
 * 此时去连主节点、走一次完整握手是多余的，而且会掩盖「Sentinel 通但主节点不通」这种
 * 更值得单独提示的情况。
 */
export async function resolveSentinelMasterOptions(options: ConnectionOptions): Promise<SentinelAddress> {
  const probeOptions: ConnectionOptions = cloneOptions(options);
  probeOptions.db = 0;
  probeOptions.topology = 'sentinel';
  probeOptions.autoReconnect = false;
  const conn: RedisConnection = new RedisConnection();
  try {
    await conn.connectWith(probeOptions);
    const reply: RespValue = await conn.execute(masterAddrArgs(options.masterName), 5000);
    return parseMasterAddress(reply);
  } finally {
    await conn.close();
  }
}
