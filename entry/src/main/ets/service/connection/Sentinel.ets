import {
  RespValue, RespErrorReply, RespSimple, RespBulk, RespInteger, RespNull, RespArray
} from '../../protocol/resp/RespValue';
import type { CommandExecutor, CommandRouter } from './Router';
import { TOPO_SENTINEL, nextDbAfter } from './Router';
import { assertWritable } from '../../domain/policy/CommandPolicy';

/**
 * Sentinel 解析与主节点切换。
 *
 * Sentinel 看起来像「自动发现的单机」，实现上却只有一条规则：**主节点地址是变量**。
 * 因此这一层不做槽位表、不做 MOVED（那是 Cluster），只做三件事：
 *
 * 1) 问 Sentinel 要当前主节点（`SENTINEL get-master-addr-by-name`）；
 * 2) 地址一变就丢掉旧连接、连新主节点；
 * 3) 写入被服务端以 `READONLY` 拒绝时，立刻重新解析并重试一次。
 *
 * 第 3 条是真正兜住故障切换的那一条：在主节点已经降级、而 Sentinel 还没被问到的
 * 那一小段时间里，读命令会**静默返回旧数据**——只靠轮询是发现不了的，
 * 只有写命令的 `READONLY` 会立刻戳破它。两条路径合起来覆盖「切换前」与「切换中」。
 *
 * 为什么用轮询而不是订阅 `+switch-master`：订阅需要一条长期独占的连接，
 * 还要处理 RESubscribe 与命令队列的交叉；对交互式客户端来说，1 秒一次的
 * 地址比对（只在有命令时发生）已经足够，且失败模式简单得多。
 */

export const SENTINEL_MASTER_UNKNOWN: string = 'sentinel_master_unknown';
export const SENTINEL_UNSUPPORTED: string = 'sentinel_unsupported';
export const SENTINEL_BAD_REPLY: string = 'sentinel_bad_reply';
export const SENTINEL_BAD_NAME: string = 'sentinel_bad_name';

/** 默认的地址缓存时间：1 秒内多条命令共用一次解析结果，避免每个命令都问一次 Sentinel。 */
export const SENTINEL_CACHE_MS: number = 1000;

export class SentinelError extends Error {
  readonly code: string;

  constructor(code: string, message: string) {
    super(message);
    this.code = code;
  }
}

/** 主节点地址。`describe()` 只给地址，不含任何凭据。 */
export class SentinelAddress {
  readonly host: string;
  readonly port: number;

  constructor(host: string, port: number) {
    this.host = host;
    this.port = port;
  }

  describe(): string {
    return this.host + ':' + this.port.toString();
  }

  sameAs(other: SentinelAddress): boolean {
    return this.host === other.host && this.port === other.port;
  }
}

/**
 * master 名称校验。
 *
 * Sentinel 的名称是配置里的一行字符串，不含空格；带空格或控制字符的名字
 * 必然解析不到，提前拒绝比让用户看到「No such master」再去猜要省事。
 */
export function isSentinelMasterName(name: string): boolean {
  if (name.length === 0 || name.length > 128) {
    return false;
  }
  for (let i: number = 0; i < name.length; i++) {
    const code: number = name.charCodeAt(i);
    if (code <= 0x20 || code === 0x7f) {
      return false;
    }
  }
  return true;
}

export function masterAddrArgs(masterName: string): string[] {
  return ['SENTINEL', 'get-master-addr-by-name', masterName];
}

/**
 * 把 `SENTINEL get-master-addr-by-name` 的回复解析成地址。
 *
 * 这个命令有三种「空」：`*-1`（老版本）、空数组、`nil`。三者都必须归到
 * 「找不到这个 master」，而不是解析失败——否则用户会拿着一条「格式错误」
 * 去查一个其实只是名字写错的配置。
 */
export function parseMasterAddress(reply: RespValue): SentinelAddress {
  if (reply instanceof RespErrorReply) {
    throw classifySentinelError(reply.message);
  }
  if (reply instanceof RespNull) {
    throw new SentinelError(SENTINEL_MASTER_UNKNOWN, 'Sentinel 上找不到该 master');
  }
  if (reply instanceof RespArray) {
    const items: RespValue[] = reply.items;
    if (items.length < 2) {
      throw new SentinelError(SENTINEL_MASTER_UNKNOWN, 'Sentinel 返回空地址（该 master 可能尚未被监控）');
    }
    const host: string = scalarText(items[0]);
    const portText: string = scalarText(items[1]);
    const port: number = Number(portText);
    if (host.length === 0 || !isFinite(port) || port <= 0 || port > 65535) {
      throw new SentinelError(SENTINEL_BAD_REPLY,
        'Sentinel 返回的地址不可用：' + host + ':' + portText);
    }
    return new SentinelAddress(host, port);
  }
  throw new SentinelError(SENTINEL_BAD_REPLY, 'Sentinel 回复不是地址数组：' + reply.kind);
}

function classifySentinelError(message: string): SentinelError {
  const text: string = message.toUpperCase();
  if (text.indexOf('NO SUCH MASTER') >= 0) {
    return new SentinelError(SENTINEL_MASTER_UNKNOWN,
      'Sentinel 上找不到该 master（请检查 master 名称）：' + message);
  }
  if (text.indexOf('UNKNOWN COMMAND') >= 0 || text.indexOf('WRONG NUMBER OF ARGS') >= 0) {
    return new SentinelError(SENTINEL_UNSUPPORTED,
      '该地址不是 Sentinel（不支持 SENTINEL 命令）：' + message);
  }
  if (text.indexOf('NOAUTH') >= 0 || text.indexOf('WRONGPASS') >= 0) {
    return new SentinelError(SENTINEL_UNSUPPORTED, 'Sentinel 要求认证：' + message);
  }
  return new SentinelError(SENTINEL_BAD_REPLY, message);
}

function scalarText(value: RespValue): string {
  if (value instanceof RespBulk) {
    return value.text();
  }
  if (value instanceof RespSimple) {
    return value.text;
  }
  if (value instanceof RespInteger) {
    return value.raw;
  }
  return '';
}

/** 旧主节点已降级：写命令会被这样拒绝，读命令则可能静默返回旧数据。 */
export function isStaleMasterReply(reply: RespValue): boolean {
  if (!(reply instanceof RespErrorReply)) {
    return false;
  }
  const text: string = reply.message.toUpperCase();
  return text.indexOf('READONLY') === 0 || text.indexOf('MASTERDOWN') === 0;
}

/**
 * 一条数据连接的最小接口。
 *
 * 刻意不暴露握手与状态：路由器只需要「发命令」和「扔掉它」。
 * 这样在 Node 里用一个返回固定回复的假链路就能验证切换逻辑，
 * 不必为了测路由而伪造一个 socket。
 */
export interface MasterLink {
  execute(args: string[], timeoutMs: number): Promise<RespValue>;
  close(): Promise<void>;
}

/**
 * 建立到主节点的连接。
 *
 * 调用处统一写成 `const opening: Promise<MasterLink> = factory(...); await opening;`：
 * 静态检查看不清函数类型别名的返回值，直接 `await factory(...)` 会被误判成
 * 「await 了非 Promise」。
 */
export type MasterLinkFactory = (host: string, port: number) => Promise<MasterLink>;

export type ClockFn = () => number;

/** 供界面展示的路由快照。 */
export class SentinelRoute {
  readonly masterName: string;
  readonly address: SentinelAddress | null;
  readonly switches: number;
  readonly note: string;

  constructor(masterName: string, address: SentinelAddress | null, switches: number, note: string) {
    this.masterName = masterName;
    this.address = address;
    this.switches = switches;
    this.note = note;
  }

  describe(): string {
    const addr: string = this.address === null ? '(未解析)' : this.address.describe();
    return 'master ' + this.masterName + ' → ' + addr + ' · 已切换 ' + this.switches.toString() + ' 次';
  }
}

export class SentinelRouter implements CommandRouter {
  private readonly sentinel: CommandExecutor;
  private readonly factory: MasterLinkFactory;
  private readonly masterName: string;
  private readonly cacheTtlMs: number;
  private readonly clock: ClockFn;

  private db: number;
  private link: MasterLink | null = null;
  private address: SentinelAddress | null = null;
  private checkedAt: number = 0;
  private switches: number = 0;
  private note: string = '';

  constructor(sentinel: CommandExecutor, factory: MasterLinkFactory, masterName: string,
    initialDb: number = 0, cacheTtlMs: number = SENTINEL_CACHE_MS, clock: ClockFn = defaultClock) {
    this.sentinel = sentinel;
    this.factory = factory;
    this.masterName = masterName;
    this.db = initialDb;
    this.cacheTtlMs = cacheTtlMs;
    this.clock = clock;
  }

  topology(): string {
    return TOPO_SENTINEL;
  }

  currentDb(): number {
    return this.db;
  }

  setCurrentDb(db: number): void {
    this.db = db;
  }

  /** 连接重建后清缓存：下一次命令必须重新问 Sentinel，而不是复用旧地址。 */
  reset(): void {
    this.checkedAt = 0;
    this.dropLink();
  }

  async execute(args: string[], timeoutMs: number): Promise<RespValue> {
    // 主节点重连路径不重放命令，护栏放在重连之前，告警一次即可
    assertWritable(args);
    await this.ensureLink();
    const link: MasterLink = this.requireLink();
    let reply: RespValue;
    try {
      reply = await link.execute(args, timeoutMs);
    } catch (err) {
      // 传输层断了：主节点可能已经切走。重建链路，但**不重放命令**——
      // 写命令也许已在旧主节点生效，重放会写两次（INCR 变 +2 是查不出来的）。
      await this.reconnect('连接中断');
      throw new Error('连接已中断，并已重新解析主节点（' + this.describeMaster() +
        '），请重试该命令');
    }
    if (isStaleMasterReply(reply)) {
      // READONLY / MASTERDOWN 意味着命令**确定没有生效**，重试是安全的
      await this.reconnect('主节点已降级');
      const retried: RespValue = await this.requireLink().execute(args, timeoutMs);
      this.db = nextDbAfter(this.db, args, retried);
      return retried;
    }
    this.db = nextDbAfter(this.db, args, reply);
    return reply;
  }

  /** 首次连接时调用：立刻解析并建链，把握手结果交给上层展示。 */
  async connectNow(): Promise<void> {
    this.checkedAt = 0;
    await this.ensureLink();
  }

  /** 强制重新解析一次（供界面「刷新拓扑」或定时巡检使用）。 */
  async refresh(): Promise<void> {
    this.checkedAt = 0;
    await this.ensureLink();
  }

  getMaster(): SentinelAddress | null {
    return this.address;
  }

  switchCount(): number {
    return this.switches;
  }

  lastNote(): string {
    return this.note;
  }

  route(): SentinelRoute {
    return new SentinelRoute(this.masterName, this.address, this.switches, this.note);
  }

  /** 关掉数据链路，但保留路由对象（会话层随后会关掉 Sentinel 连接）。 */
  async shutdown(): Promise<void> {
    const link: MasterLink | null = this.link;
    this.link = null;
    this.address = null;
    if (link !== null) {
      await link.close();
    }
  }

  private describeMaster(): string {
    const addr: SentinelAddress | null = this.address;
    return addr === null ? '(未知)' : addr.describe();
  }

  private requireLink(): MasterLink {
    const link: MasterLink | null = this.link;
    if (link === null) {
      throw new Error('主节点连接尚未建立');
    }
    return link;
  }

  /**
   * 保证链路可用。
   *
   * 缓存窗口内直接复用：键浏览一次会发几十条命令，若每条都问一次 Sentinel，
   * Sentinel 就成了瓶颈，而且这些请求对结果没有任何影响。
   */
  private async ensureLink(): Promise<void> {
    const fresh: boolean = this.link !== null && (this.clock() - this.checkedAt) < this.cacheTtlMs;
    if (fresh) {
      return;
    }
    const resolved: SentinelAddress = await this.resolve();
    const current: SentinelAddress | null = this.address;
    this.checkedAt = this.clock();
    if (current !== null && this.link !== null && current.sameAs(resolved)) {
      return;
    }
    const hadMaster: boolean = current !== null;
    if (hadMaster) {
      this.switches += 1;
      this.note = '主节点已切换到 ' + resolved.describe() + '（第 ' +
        this.switches.toString() + ' 次）';
    }
    // 先更新地址再建链：建链过程中数据连接会回调「已连接」，
    // 那一刻界面读到的必须是新地址，否则状态栏会一直停在旧主节点上
    this.address = resolved;
    await this.dropLink();
    await this.open(resolved);
  }

  private async resolve(): Promise<SentinelAddress> {
    const reply: RespValue = await this.sentinel.execute(masterAddrArgs(this.masterName), 5000);
    return parseMasterAddress(reply);
  }

  private async open(address: SentinelAddress): Promise<void> {
    let link: MasterLink;
    try {
      // 见 MasterLinkFactory 的说明：函数类型别名的返回值要靠显式标注才被静态检查认出来
      const opening: Promise<MasterLink> = this.factory(address.host, address.port);
      link = await opening;
    } catch (err) {
      throw new Error('无法连接主节点 ' + address.describe() + '：' + (err as Error).message);
    }
    this.link = link;
  }

  private async reconnect(reason: string): Promise<void> {
    this.checkedAt = 0;
    const before: number = this.switches;
    await this.dropLink();
    await this.ensureLink();
    if (this.switches === before) {
      // 地址没变（例如只是网络闪断），也要告诉上层为什么要重连，
      // 否则用户看到「已重连」却不知道刚才发生了什么
      this.note = reason + '，已重连 ' + this.describeMaster();
    }
  }

  private async dropLink(): Promise<void> {
    const link: MasterLink | null = this.link;
    this.link = null;
    if (link !== null) {
      try {
        await link.close();
      } catch (err) {
        // 关一条已经断掉的连接失败没有任何后果，不能让它盖住真正的错误
      }
    }
  }
}

function defaultClock(): number {
  return Date.now();
}
