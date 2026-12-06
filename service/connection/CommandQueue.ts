import { RespValue, RespPush } from '../../protocol/resp/RespValue.ts';
import { encodeCommand } from '../../protocol/resp/RespEncoder.ts';

/**
 * 命令队列：把「发出一条命令」和「收到一个回复」配对起来。
 *
 * Redis 的回复严格按请求顺序返回（RESP2/RESP3 都如此），所以这里就是一个 FIFO：
 * 发一条就挂一个槽位，收到一个回复就弹出最早的槽位。
 *
 * 三个必须处理好的边界：
 * 1) 推送消息（`>`）不属于任何命令，不能占用槽位，否则整条队列会错位一格；
 * 2) 超时不能只丢弃当前槽位——迟到的回复会被下一条命令认领，造成更隐蔽的错配，
 *    因此超时即视为连接不可用，让上层关闭重连；
 * 3) 收到回复但队列为空，说明协议已经错位，同样必须失败而非忽略。
 */

export type ResolveFn = (value: RespValue) => void;
export type RejectFn = (error: Error) => void;
export type PushFn = (value: RespValue) => void;
export type FatalFn = (reason: string) => void;
// 发送字节。调用处写成 `const sent: Promise<void> = sender(...); await sent;`：
// 静态检查看不清函数类型别名的返回值，直接 `await sender(...)` 会被判成
// 「await 了非 Promise」。
export type SenderFn = (bytes: Uint8Array) => Promise<void>;

class Slot {
  readonly args: string[];
  readonly resolveFn: ResolveFn;
  readonly rejectFn: RejectFn;
  timerId: number = -1;
  settled: boolean = false;

  constructor(args: string[], resolveFn: ResolveFn, rejectFn: RejectFn) {
    this.args = args;
    this.resolveFn = resolveFn;
    this.rejectFn = rejectFn;
  }
}

export class CommandQueue {
  private slots: Slot[] = [];
  private readonly sender: SenderFn;
  private pushFn: PushFn | null = null;
  private fatalFn: FatalFn | null = null;
  private broken: boolean = false;
  /**
   * 是否把「没有对应请求的回复」当作推送交给上层，而不是判定协议错位。
   *
   * 只有订阅/监视这类独占连接才允许打开：它们先发 `SUBSCRIBE` 就不再发普通命令，
   * 后续所有帧（RESP2 的数组、RESP3 的 `>` 帧）都没有槽位可配对。
   * 普通连接必须保持关闭——空队列收到回复就是真的错位了，掩盖它会让
   * 下一条命令拿到别人的结果。
   */
  private tolerateStray: boolean = false;

  constructor(sender: SenderFn) {
    this.sender = sender;
  }

  onPush(fn: PushFn): void {
    this.pushFn = fn;
  }

  onFatal(fn: FatalFn): void {
    this.fatalFn = fn;
  }

  size(): number {
    return this.slots.length;
  }

  /**
   * 下发一条命令并等待其回复。
   *
   * 先入队再发送：发送是异步的，若先发后入队，极快的回复可能在槽位建立前到达。
   */
  async execute(args: string[], timeoutMs: number): Promise<RespValue> {
    if (this.broken) {
      throw new Error('连接已失效，请重新连接');
    }
    const bytes: Uint8Array = encodeCommand(args);
    const promise: Promise<RespValue> = new Promise<RespValue>((resolve: ResolveFn, reject: RejectFn) => {
      const slot: Slot = new Slot(args, resolve, reject);
      slot.timerId = setTimeout(() => {
        this.onTimeout(slot, timeoutMs);
      }, timeoutMs);
      this.slots.push(slot);
    });
    try {
      const sent: Promise<void> = this.sender(bytes);
      await sent;
    } catch (err) {
      this.failAll('发送失败：' + errorText(err));
      throw err as Error;
    }
    return promise;
  }

  /** 独占连接专用：允许没有槽位的回复走推送通道。 */
  allowStrayReplies(): void {
    this.tolerateStray = true;
  }

  /**
   * 一次写出多条命令，按顺序拿回多个回复（流水线）。
   *
   * 键元信息这种「一行要问四五个属性」的场景，逐条 await 就是四五个 RTT；
   * 10 个键的列表会变成 40 次往返，滚动时肉眼可见地卡。合并成一次写出后，
   * 总代价接近 1 个 RTT。
   *
   * 必须先全部入队再发送：槽位与命令一一对应，任何一条漏建槽位都会让后续回复整体错位。
   */
  async executeBatch(commands: string[][], timeoutMs: number): Promise<RespValue[]> {
    if (this.broken) {
      throw new Error('连接已失效，请重新连接');
    }
    if (commands.length === 0) {
      return [];
    }
    const promises: Promise<RespValue>[] = [];
    for (let i: number = 0; i < commands.length; i++) {
      const args: string[] = commands[i];
      promises.push(new Promise<RespValue>((resolve: ResolveFn, reject: RejectFn) => {
        const slot: Slot = new Slot(args, resolve, reject);
        slot.timerId = setTimeout(() => {
          this.onTimeout(slot, timeoutMs);
        }, timeoutMs);
        this.slots.push(slot);
      }));
    }
    let payload: Uint8Array = new Uint8Array(0);
    for (let i: number = 0; i < commands.length; i++) {
      payload = concatBytes(payload, encodeCommand(commands[i]));
    }
    try {
      const sent: Promise<void> = this.sender(payload);
      await sent;
    } catch (err) {
      this.failAll('发送失败：' + errorText(err));
      throw err as Error;
    }
    return Promise.all(promises);
  }

  /** 收到一个完整的顶层值。推送消息走旁路，其余按 FIFO 配对。 */
  accept(value: RespValue): void {
    if (value instanceof RespPush) {
      const fn: PushFn | null = this.pushFn;
      if (fn !== null) {
        fn(value);
      }
      return;
    }
    const slot: Slot | undefined = this.slots.shift();
    if (slot === undefined) {
      if (this.tolerateStray) {
        // 订阅确认与消息在 RESP2 下就是普通数组，没有槽位可配；
        // 这条连接上不存在「别的命令的回复」，交给上层比判死更准确
        const fn: PushFn | null = this.pushFn;
        if (fn !== null) {
          fn(value);
        }
        return;
      }
      this.failAll('收到未预期的回复，协议已错位');
      return;
    }
    this.settle(slot);
    slot.resolveFn(value);
  }

  /** 连接断开或协议出错时调用：所有等待中的命令立即失败，不留下永远 pending 的 Promise。 */
  failAll(reason: string): void {
    this.broken = true;
    const pending: Slot[] = this.slots;
    this.slots = [];
    for (let i: number = 0; i < pending.length; i++) {
      this.settle(pending[i]);
      pending[i].rejectFn(new Error(reason));
    }
  }

  /** 允许在同一条连接上复用（重连成功后清掉失败标记）。 */
  revive(): void {
    this.broken = false;
  }

  private onTimeout(slot: Slot, timeoutMs: number): void {
    if (slot.settled) {
      return;
    }
    // 超时即连接不可信：迟到回复会污染后续配对，直接整条作废
    this.failAll('命令超时（' + timeoutMs.toString() + ' ms）：' + slot.args.join(' '));
    const fn: FatalFn | null = this.fatalFn;
    if (fn !== null) {
      fn('命令超时');
    }
  }

  private settle(slot: Slot): void {
    slot.settled = true;
    if (slot.timerId !== -1) {
      clearTimeout(slot.timerId);
      slot.timerId = -1;
    }
  }
}

function errorText(err: Error): string {
  const message: string = err.message;
  return message.length > 0 ? message : '未知错误';
}

function concatBytes(left: Uint8Array, right: Uint8Array): Uint8Array {
  if (left.length === 0) {
    return right;
  }
  const out: Uint8Array = new Uint8Array(left.length + right.length);
  out.set(left, 0);
  out.set(right, left.length);
  return out;
}
