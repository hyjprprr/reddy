import { Transport, TcpTransport } from '../../protocol/transport/TcpTransport.ts';
import { TlsTransport } from '../../protocol/transport/TlsTransport.ts';
import {
  RespStreamParser, ParseResult, STATUS_VALUE, STATUS_NEED_MORE, STATUS_ERROR
} from '../../protocol/resp/RespParser.ts';
import {
  RespValue, RespErrorReply, RespSimple, RespBulk, RespInteger, RespNull,
  RespArray, RespSet, RespMap, RespPush, RespBoolean, RespDouble, RespBigNumber, RespVerbatim
} from '../../protocol/resp/RespValue.ts';
import { CommandQueue } from './CommandQueue.ts';
import { encodeCommand } from '../../protocol/resp/RespEncoder.ts';
import { ConnectionOptions, cloneOptions } from './ConnectionOptions.ts';
import { performHandshake, HandshakeResult } from './Handshake.ts';
import { CommandExecutor, CommandRouter, StandaloneRouter } from './Router.ts';
import {
  CONN_IDLE, CONN_CONNECTING, CONN_CONNECTED, CONN_RECONNECTING, CONN_CLOSED, CONN_FAILED,
  StateListener
} from './ConnectionState.ts';
import {
  ReconnectPolicy, ReconnectLoop, RECONNECT_BASE_MS, RECONNECT_MAX_MS,
  RE_SCHEDULED, RE_ATTEMPT, RE_SUCCEEDED, RE_GAVEUP, unavailableMessage
} from './Reconnect.ts';
import { RedisSession } from './Session.ts';
import { assertWritable, setReadOnlyGuard } from '../../domain/policy/CommandPolicy.ts';

/**
 * 推送帧监听器。订阅类连接用它接收 `message` / `pmessage`。
 */
export type PushListener = (value: RespValue) => void;

/**
 * 一条 Redis 连接。
 *
 * 把三样东西串起来：传输层负责字节、解析器负责边界、队列负责配对。
 * 这里只做编排与状态维护，任何一项逻辑都不在本类里重新实现一遍。
 *
 * 本类面向 Standalone；Cluster / Sentinel 的路由包在这一层外面（`SentinelRouter`），
 * 而不是塞进这里——否则一个类会同时承担「连接」和「拓扑」两种职责。
 *
 * 断线重连是唯一的例外：它必须知道「同一条连接该重连到哪里」，
 * 而这个信息只有连接对象自己持有（用户填的 host/port、当前库号）。
 * 退避算法本身仍放在 `Reconnect.ets` 里，这里只负责按它的节奏重新握手。
 */

export class RedisConnection implements CommandExecutor, RedisSession {
  private transport: Transport = new TcpTransport();
  /** 当前传输层是否为 TLS：重连时按同一个取值复用，不重复重建。 */
  private usingTls: boolean = false;
  private readonly parser: RespStreamParser = new RespStreamParser();
  private readonly queue: CommandQueue;
  private state: string = CONN_IDLE;
  private detail: string = '';
  private stateListener: StateListener | null = null;
  private handshakeInfo: HandshakeResult | null = null;
  private commandRouter: CommandRouter | null = null;

  /** 建立连接时的参数副本。重连靠它，用户之后改配置不会影响正在进行的重连。 */
  private options: ConnectionOptions | null = null;
  private policy: ReconnectPolicy = new ReconnectPolicy();
  private loop: ReconnectLoop | null = null;
  private attempt: number = 0;
  private delayMs: number = 0;
  private lastError: string = '';
  /** 只读模式：命令出口的客户端护栏，不依赖任何界面是否禁用了按钮。 */
  private readOnly: boolean = false;
  /** 用户主动断开时置位：否则 `close()` 触发的 close 事件会被当成意外断线并开始重连。 */
  private intentional: boolean = false;
  /** 本次重连由用户点「重连」触发，而不是断线后的自动退避。仅影响成功文案。 */
  private manualReconnect: boolean = false;
  /**
   * 发送串行化。
   *
   * 底层 socket 不允许两条 `send` 重叠，重叠时抛「Operation in progress」。
   * 并发在这个应用里是常态：服务端趋势每 2 秒问一次 INFO/DBSIZE，用户同时
   * 点刷新就会撞在一起，表现出来是「扫描键失败：Operation in progress」。
   */
  private sendChain: Promise<void> = Promise.resolve();

  constructor() {
    this.queue = new CommandQueue((bytes: Uint8Array): Promise<void> => this.sendBytes(bytes));
    this.bindTransport();
    this.queue.onFatal(() => {
      // 队列自己已经让所有等待者失败，这里只需要把连接判死
      this.onLost('命令超时，连接已断开');
    });
  }

  /** 排队发送：同一个连接上的字节永远一条接一条写出。 */
  private sendBytes(bytes: Uint8Array): Promise<void> {
    const send: () => Promise<void> = (): Promise<void> => this.transport.send(bytes);
    const current: Promise<void> = this.sendChain.then(send, send);
    // 链上只保留「已结束」的状态，单条失败不能卡死后续发送
    this.sendChain = current.then((): void => {}, (): void => {});
    return current;
  }

  /**
   * 把事件回调挂到当前传输层。
   *
   * 传输层会在明文/TLS 之间被替换，回调必须跟着换——旧实例上残留的监听
   * 会在它迟到的 close/error 时把新连接判死，重连就会一直循环。
   */
  private bindTransport(): void {
    this.transport.onData((chunk: Uint8Array) => this.onBytes(chunk));
    this.transport.onClose(() => this.onLost('连接已被服务端关闭'));
    this.transport.onFailure((message: string) => this.onLost(message));
  }

  /** 按连接参数选择传输层；取值没变时复用现有实例。 */
  private ensureTransport(tls: boolean): void {
    if (tls === this.usingTls) {
      return;
    }
    this.transport.close().catch(() => {
      // 换传输层时旧连接已经没用，关闭失败不影响新连接
    });
    this.transport = tls ? new TlsTransport() : new TcpTransport();
    this.usingTls = tls;
    this.bindTransport();
  }

  onState(listener: StateListener): void {
    this.stateListener = listener;
  }

  getState(): string {
    return this.state;
  }

  getDetail(): string {
    return this.detail;
  }

  isReconnecting(): boolean {
    return this.state === CONN_RECONNECTING;
  }

  /**
   * 建立连接并完成握手（协议协商 → 认证 → 选库）。
   *
   * 握手失败一律断开：留一条「TCP 通了但不可用」的连接，比直接报错更糟——
   * 用户会以为只是某个键读不出来，实际是整条连接没权限。
   *
   * 首次连接失败**不**自动重试：地址填错时后台静默重试只会让用户等更久才看到错误，
   * 而错误信息本身已经足够指导他改配置。自动重连只针对「曾经连上过」的连接。
   */
  async connectWith(options: ConnectionOptions): Promise<HandshakeResult> {
    this.intentional = false;
    this.manualReconnect = false;
    this.stopReconnect();
    this.options = cloneOptions(options);
    this.policy = new ReconnectPolicy(RECONNECT_BASE_MS, RECONNECT_MAX_MS, options.reconnectMaxAttempts);
    this.lastError = '';
    this.attempt = 0;
    this.setState(CONN_CONNECTING, '连接中…');

    try {
      const result: HandshakeResult = await this.openAndHandshake(options);
      this.handshakeInfo = result;
      this.commandRouter = new StandaloneRouter(this, result.db);
      this.setState(CONN_CONNECTED,
        options.host + ':' + options.port.toString() + ' · ' + result.describe());
      return result;
    } catch (err) {
      this.failNow((err as Error).message);
      throw err as Error;
    }
  }

  /** 便捷入口：不带认证与选库的直连。真正的连接参数走 `connectWith`。 */
  async connect(host: string, port: number, timeoutMs: number): Promise<void> {
    const options: ConnectionOptions = new ConnectionOptions(host, port);
    options.connectTimeoutMs = timeoutMs;
    await this.connectWith(options);
  }

  /** 握手结果。未连接时为 null。 */
  getHandshake(): HandshakeResult | null {
    return this.handshakeInfo;
  }

  /** 当前路由。上层只通过它下发命令，不直接碰连接对象。 */
  getRouter(): CommandRouter {
    const router: CommandRouter | null = this.commandRouter;
    if (router === null) {
      throw new Error('尚未连接');
    }
    return router;
  }

  /**
   * 下发一条命令，返回原始 RESP 值。错误回复也原样返回，由调用方决定如何呈现。
   *
   * 非「已连接」状态一律直接拒绝，而不是把命令排进队列等重连：排队看起来更贴心，
   * 但用户已经看到「连接不可用」却还在等一个结果，只会更困惑；而且
   * 一条 READONLY 或写命令在几十秒后突然生效，比失败更难解释。
   */
  async execute(args: string[], timeoutMs: number = 5000): Promise<RespValue> {
    if (this.state !== CONN_CONNECTED) {
      throw new Error(this.unavailableReason());
    }
    // 客户端拦截：命令绝不进入队列、不发到服务端（MONITOR 里也看不到）
    assertWritable(args);
    return this.queue.execute(args, timeoutMs);
  }

  /** 连接级只读开关：设置中心变更时即时同步到出口护栏。 */
  setReadOnly(enabled: boolean): void {
    this.readOnly = enabled;
    setReadOnlyGuard(enabled);
  }

  isReadOnly(): boolean {
    return this.readOnly;
  }

  /**
   * 流水线：一次写出多条命令，按顺序返回回复。
   *
   * 元信息读取一次要问 3～5 个属性，逐条 await 的往返开销会直接变成列表滚动时的卡顿。
   * 这里不做任何重试或容错：任何一条超时都意味着整条连接不可信，由队列统一判死。
   */
  async executeBatch(commands: string[][], timeoutMs: number = 5000): Promise<RespValue[]> {
    if (this.state !== CONN_CONNECTED) {
      throw new Error(this.unavailableReason());
    }
    for (let i = 0; i < commands.length; i++) {
      assertWritable(commands[i]);
    }
    return this.queue.executeBatch(commands, timeoutMs);
  }

  /**
   * 把到达的推送帧交给上层（订阅消息、`MONITOR` 行）。
   *
   * 普通连接不设置这个回调，推送会被静默丢弃——这是正确的：
   * 没有订阅就不该有消息，收到只说明服务端行为异常。
   */
  onPush(listener: PushListener): void {
    this.queue.onPush(listener);
  }

  /**
   * 发送一条「只收推送、不等待回复」的命令（`SUBSCRIBE` / `PSUBSCRIBE` / `MONITOR`）。
   *
   * 不用 `execute()`：RESP3 下订阅确认本身就是一个 `>` 推送帧，不会占用队列槽位，
   * 用 `execute()` 等它只会等到超时；RESP2 下它虽然是普通数组，但同样没有对应槽位。
   * 两条路径都要求「这条连接从此刻起把所有帧当推送」，所以先打开 tolerateStray 再发送。
   */
  async sendExclusive(args: string[]): Promise<void> {
    if (this.state !== CONN_CONNECTED) {
      throw new Error(this.unavailableReason());
    }
    this.queue.allowStrayReplies();
    await this.sendBytes(encodeCommand(args));
  }

  /** `PING`，用于连通性验证。成功返回 `PONG`，否则抛出可读错误。 */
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

  /** 手动重连。只在失败或正在重连时有意义；已连接时调用不会打断现有连接。 */
  reconnectNow(): void {
    if (this.options === null) {
      return;
    }
    if (this.state === CONN_CONNECTED || this.state === CONN_CLOSED) {
      return;
    }
    this.intentional = false;
    this.manualReconnect = true;
    this.startReconnect(this.lastError.length > 0 ? this.lastError : '手动重连');
  }

  async close(): Promise<void> {
    this.intentional = true;
    this.stopReconnect();
    await this.transport.close();
    this.queue.failAll('连接已关闭');
    this.handshakeInfo = null;
    this.commandRouter = null;
    this.setState(CONN_CLOSED, '已断开');
  }

  // ---- 内部 ----

  /** 传输层就绪 + 握手。初次连接与每次重连都走这里，保证两条路径完全一致。 */
  private async openAndHandshake(options: ConnectionOptions): Promise<HandshakeResult> {
    this.parser.reset();
    this.queue.revive();
    this.ensureTransport(options.tls);
    await this.transport.open(options.host, options.port, options.connectTimeoutMs);
    return performHandshake(options,
      (args: string[]): Promise<RespValue> => this.queue.execute(args, options.commandTimeoutMs));
  }

  private onBytes(chunk: Uint8Array): void {
    this.parser.push(chunk);
    for (;;) {
      const result: ParseResult = this.parser.next();
      if (result.status === STATUS_NEED_MORE) {
        return;
      }
      if (result.status === STATUS_ERROR) {
        // 字节流已错位，继续解析只会产出垃圾；让所有等待者失败并断开
        this.onLost('协议解析失败：' + result.message);
        return;
      }
      const value: RespValue | null = result.value;
      if (value !== null) {
        this.queue.accept(value);
      }
    }
  }

  /**
   * 连接意外失效。
   *
   * 与 `failNow` 的区别只有一点：这里会按配置决定「自动重连」还是「直接失败」。
   * 所有外部触发的断线（服务端关闭、网络错误、命令超时、协议错位）都必须走这里，
   * 否则就会出现「有的断线会自动恢复、有的不会」这种无法解释的行为差异。
   */
  private onLost(reason: string): void {
    if (this.intentional || this.state === CONN_CLOSED) {
      return;
    }
    const text: string = reasonText(reason);
    this.lastError = text;
    this.queue.failAll(text);
    this.transport.close().catch(() => {
      // 关一条已经不可用的连接失败没有后果，不能让它覆盖真正的断线原因
    });
    this.commandRouter = null;
    this.handshakeInfo = null;

    if (this.state === CONN_RECONNECTING) {
      // 这次事件来自某次失败的重连尝试自己，节奏交给循环，不要重置退避
      return;
    }

    const stored: ConnectionOptions | null = this.options;
    if (stored === null || !stored.autoReconnect) {
      this.setState(CONN_FAILED, text);
      return;
    }
    this.manualReconnect = false;
    this.startReconnect(text);
  }

  /** 不可恢复的失败：关掉 socket 并停在 failed，等用户决定下一步。 */
  private failNow(reason: string): void {
    this.lastError = reason;
    this.queue.failAll(reason);
    this.transport.close().catch(() => {
    });
    this.commandRouter = null;
    this.handshakeInfo = null;
    this.setState(CONN_FAILED, reason);
  }

  private startReconnect(reason: string): void {
    this.stopReconnect();
    const loop: ReconnectLoop = new ReconnectLoop(this.policy,
      (): Promise<void> => this.tryReconnect(),
      (event: string, attempt: number, delayMs: number): void => {
        this.onReconnectEvent(reason, event, attempt, delayMs);
      });
    this.loop = loop;
    this.attempt = 0;
    this.setState(CONN_RECONNECTING, reason + ' · ' + this.policy.describe());
    loop.start();
  }

  private stopReconnect(): void {
    const loop: ReconnectLoop | null = this.loop;
    this.loop = null;
    if (loop !== null) {
      loop.cancel();
    }
  }

  /**
   * 一次重连尝试：重新开 socket + 重新握手。
   *
   * 库号取「当前库」而不是配置里的库：用户已经在 db3 浏览了半天，
   * 断线重连后回到 db0，界面会显示一堆他没见过的键——这比断开更让人怀疑数据丢了。
   */
  private async tryReconnect(): Promise<void> {
    const stored: ConnectionOptions | null = this.options;
    if (stored === null) {
      throw new Error('缺少连接参数，无法重连');
    }
    const target: ConnectionOptions = cloneOptions(stored);
    target.db = this.currentDb();
    const result: HandshakeResult = await this.openAndHandshake(target);
    this.handshakeInfo = result;
    this.commandRouter = new StandaloneRouter(this, target.db);
    const loop: ReconnectLoop | null = this.loop;
    const used: number = loop === null ? 1 : loop.attempt();
    const how: string = this.manualReconnect ? '手动重连成功' : '自动重连成功';
    this.manualReconnect = false;
    this.setState(CONN_CONNECTED, target.host + ':' + target.port.toString() +
      ' · ' + how + '（第 ' + used.toString() + ' 次）· ' + result.describe());
  }

  private currentDb(): number {
    const router: CommandRouter | null = this.commandRouter;
    if (router !== null) {
      return router.currentDb();
    }
    const stored: ConnectionOptions | null = this.options;
    return stored === null ? 0 : stored.db;
  }

  private onReconnectEvent(reason: string, event: string, attempt: number, delayMs: number): void {
    if (event === RE_SCHEDULED) {
      this.attempt = attempt;
      this.delayMs = delayMs;
      this.setState(CONN_RECONNECTING, reason + ' · 第 ' + attempt.toString() + '/' +
        this.policy.maxAttempts.toString() + ' 次重连将于 ' +
        (delayMs / 1000).toFixed(1) + ' 秒后开始');
      return;
    }
    if (event === RE_ATTEMPT) {
      this.attempt = attempt;
      this.delayMs = 0;
      this.setState(CONN_RECONNECTING, reason + ' · 正在重连（第 ' + attempt.toString() + '/' +
        this.policy.maxAttempts.toString() + ' 次）…');
      return;
    }
    if (event === RE_SUCCEEDED) {
      this.delayMs = 0;
      // 状态已由 tryReconnect 置为 connected，这里只补一句「怎么恢复的」
      this.setDetail(this.detail + ' · 已恢复');
      return;
    }
    if (event === RE_GAVEUP) {
      this.setState(CONN_FAILED, reason + ' · 已重连 ' + this.policy.maxAttempts.toString() +
        ' 次仍未成功，可手动重连');
    }
  }

  private unavailableReason(): string {
    if (this.state === CONN_RECONNECTING) {
      return unavailableMessage(this.policy, this.attempt, this.delayMs);
    }
    if (this.state === CONN_CONNECTING) {
      return '连接尚未建立完成，请稍候';
    }
    if (this.state === CONN_CLOSED) {
      return '连接已断开，请重新连接';
    }
    return '连接不可用：' + (this.detail.length > 0 ? this.detail : '尚未连接');
  }

  private setState(state: string, detail: string): void {
    this.state = state;
    this.setDetail(detail);
  }

  private setDetail(detail: string): void {
    this.detail = detail;
    const listener: StateListener | null = this.stateListener;
    if (listener !== null) {
      listener(this.state, detail);
    }
  }
}

/**
 * 断线原因兜底。
 *
 * 传输层的错误回调来自系统 socket，个别平台不保证带 message；
 * 一旦把 undefined 拼进状态栏，用户看到的就是「undefined · 正在重连」。
 * 断线原因宁可粗一点（「连接已断开」），也不能是一串没人看得懂的东西。
 */
function reasonText(reason: string): string {
  if (reason === undefined || reason === null) {
    return '连接已断开';
  }
  return reason.length > 0 ? reason : '连接已断开';
}

/**
 * 供 UI 展示：把任意回复压成一行文本。
 *
 * 每种类型都必须给出**值**而不是类型名：一个数据库工具如果对 `DEL` 显示
 * 「integer」，用户就只能靠猜。数组只报长度，展开是界面的职责。
 */
export function replyText(value: RespValue): string {
  if (value instanceof RespSimple) {
    return value.text;
  }
  if (value instanceof RespErrorReply) {
    return 'ERR ' + value.message;
  }
  if (value instanceof RespBulk) {
    const text: string = value.text();
    return text.length > 120 ? text.substring(0, 120) + '…（共 ' + value.byteLength().toString() + ' 字节）' : text;
  }
  if (value instanceof RespInteger) {
    return value.raw;
  }
  if (value instanceof RespNull) {
    return '(nil)';
  }
  if (value instanceof RespArray) {
    return '数组[' + value.size().toString() + ']';
  }
  if (value instanceof RespSet) {
    return '集合[' + value.items.length.toString() + ']';
  }
  if (value instanceof RespMap) {
    return '映射[' + value.size().toString() + ']';
  }
  if (value instanceof RespPush) {
    return '推送[' + value.size().toString() + ']';
  }
  if (value instanceof RespBoolean) {
    return value.value ? 'true' : 'false';
  }
  if (value instanceof RespDouble) {
    return value.raw;
  }
  if (value instanceof RespBigNumber) {
    return value.digits;
  }
  if (value instanceof RespVerbatim) {
    return value.text;
  }
  return value.kind;
}
