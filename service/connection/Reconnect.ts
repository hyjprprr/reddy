/**
 * 退避重连。
 *
 * 断线重连最容易写错的地方不是「连不上」，而是「连得太急」：网络刚断时立刻重试，
 * 一秒内打十几次，既费电又会在服务端恢复的瞬间制造一小波雪崩。所以这里做两件事：
 *
 * 1) **指数退避**：300 ms 起步，每次翻倍，15 s 封顶；加 ±20% 抖动，
 *    避免同一台设备上的多条连接（Sentinel 通道 + 数据通道）同时重连。
 * 2) **次数上限**：重试 10 次（约 50 s）后停下并转为「失败」，把决定权交回用户。
 *    无限重试看起来更友好，实际上会让一个填错端口的配置在后台默默重连一整夜。
 *
 * 策略与循环分开，是为了让「第几次该等多久」成为纯函数——这段判断最适合单测，
 * 而真正的连接动作必须留给连接对象。
 */

/** 重连期间命令被拒绝时使用的错误前缀，界面据此区分「网络问题」与「服务端拒绝」。 */
export const ERR_CONN_UNAVAILABLE: string = 'connection_unavailable';

export const RECONNECT_BASE_MS: number = 300;
export const RECONNECT_MAX_MS: number = 15000;
export const RECONNECT_MAX_ATTEMPTS: number = 10;

/** 事件名：界面按事件切换文案，而不是自己算第几次、还剩几秒。 */
export const RE_SCHEDULED: string = 'scheduled';
export const RE_ATTEMPT: string = 'attempt';
export const RE_SUCCEEDED: string = 'succeeded';
export const RE_GAVEUP: string = 'gaveup';
export const RE_CANCELLED: string = 'cancelled';

export type ReconnectListener = (event: string, attempt: number, delayMs: number) => void;
export type AttemptFn = () => Promise<void>;
export type SetTimerFn = (callback: () => void, delayMs: number) => number;
export type ClearTimerFn = (timerId: number) => void;

function defaultRandom(): number {
  return Math.random();
}

function defaultSetTimer(callback: () => void, delayMs: number): number {
  return setTimeout(callback, delayMs);
}

function defaultClearTimer(timerId: number): void {
  clearTimeout(timerId);
}

export class ReconnectPolicy {
  readonly baseDelayMs: number;
  readonly maxDelayMs: number;
  readonly maxAttempts: number;
  readonly jitterRatio: number;
  private readonly random: () => number;

  /**
   * `random` 可注入：单测要断言「第 3 次正好等 1200 ms」，
   * 而真实环境要抖动。把随机源作为构造参数，两边都不用为对方让步。
   */
  constructor(baseDelayMs: number = RECONNECT_BASE_MS, maxDelayMs: number = RECONNECT_MAX_MS,
    maxAttempts: number = RECONNECT_MAX_ATTEMPTS, jitterRatio: number = 0.2,
    random: () => number = defaultRandom) {
    this.baseDelayMs = baseDelayMs > 0 ? baseDelayMs : RECONNECT_BASE_MS;
    this.maxDelayMs = maxDelayMs >= this.baseDelayMs ? maxDelayMs : this.baseDelayMs;
    this.maxAttempts = maxAttempts > 0 ? maxAttempts : 1;
    this.jitterRatio = jitterRatio >= 0 && jitterRatio < 1 ? jitterRatio : 0;
    this.random = random;
  }

  /** 第 `attempt` 次重连（从 1 开始）之前应等待的毫秒数。 */
  delayFor(attempt: number): number {
    if (attempt < 1) {
      return 0;
    }
    const exponential: number = Math.min(this.maxDelayMs, this.baseDelayMs * Math.pow(2, attempt - 1));
    const factor: number = 1 + (this.random() * 2 - 1) * this.jitterRatio;
    const jittered: number = Math.round(exponential * factor);
    // 抖动可能把结果推过上限，也可能因取整变成 0；两端都要夹住
    return Math.max(1, Math.min(this.maxDelayMs, jittered));
  }

  /** 是否还允许第 `attempt` 次尝试。 */
  shouldRetry(attempt: number): boolean {
    return attempt >= 1 && attempt <= this.maxAttempts;
  }

  describe(): string {
    return '每 ' + this.maxAttempts.toString() + ' 次内自动重连，间隔 ' +
      (this.baseDelayMs / 1000).toFixed(1) + 's 起、' +
      (this.maxDelayMs / 1000).toFixed(0) + 's 封顶';
  }
}

/**
 * 重连循环：按策略排期调用 `attemptFn`。
 *
 * 它不碰 socket、不碰握手，只负责「什么时候再试一次」与「什么时候放弃」。
 * 因此可以在 Node 里用假定时器把 10 次重连压缩到毫秒级验证完。
 */
export class ReconnectLoop {
  private readonly policy: ReconnectPolicy;
  private readonly attemptFn: AttemptFn;
  private readonly listener: ReconnectListener | null;
  private readonly setTimer: SetTimerFn;
  private readonly clearTimer: ClearTimerFn;

  private running: boolean = false;
  private attemptNo: number = 0;
  private lastDelayMs: number = 0;
  private lastError: string = '';
  private timerId: number = -1;
  /** 每次 start/cancel 递增，用来丢弃「取消之后才回来的」那次尝试结果。 */
  private generation: number = 0;

  constructor(policy: ReconnectPolicy, attemptFn: AttemptFn, listener: ReconnectListener | null = null,
    setTimer: SetTimerFn = defaultSetTimer, clearTimer: ClearTimerFn = defaultClearTimer) {
    this.policy = policy;
    this.attemptFn = attemptFn;
    this.listener = listener;
    this.setTimer = setTimer;
    this.clearTimer = clearTimer;
  }

  isRunning(): boolean {
    return this.running;
  }

  attempt(): number {
    return this.attemptNo;
  }

  lastDelay(): number {
    return this.lastDelayMs;
  }

  lastErrorText(): string {
    return this.lastError;
  }

  /** 启动。重复调用无副作用：已经在跑就什么都不做。 */
  start(): void {
    if (this.running) {
      return;
    }
    this.running = true;
    this.attemptNo = 0;
    this.generation += 1;
    this.scheduleNext();
  }

  /** 停止（用户手动断开、或连上了）。在飞的尝试结果会被丢弃。 */
  cancel(): void {
    if (!this.running && this.timerId === -1) {
      return;
    }
    this.running = false;
    this.generation += 1;
    this.clearPending();
    this.emit(RE_CANCELLED, this.attemptNo, 0);
  }

  private scheduleNext(): void {
    const next: number = this.attemptNo + 1;
    if (!this.policy.shouldRetry(next)) {
      this.running = false;
      this.emit(RE_GAVEUP, this.attemptNo, 0);
      return;
    }
    this.attemptNo = next;
    this.lastDelayMs = this.policy.delayFor(next);
    this.emit(RE_SCHEDULED, next, this.lastDelayMs);
    const generation: number = this.generation;
    this.timerId = this.setTimer(() => {
      this.timerId = -1;
      if (generation !== this.generation) {
        return;
      }
      this.fire(generation);
    }, this.lastDelayMs);
  }

  private fire(generation: number): void {
    this.emit(RE_ATTEMPT, this.attemptNo, 0);
    this.attemptFn().then(() => {
      if (generation !== this.generation) {
        return;
      }
      this.running = false;
      this.emit(RE_SUCCEEDED, this.attemptNo, 0);
    }).catch((err: Error) => {
      if (generation !== this.generation) {
        return;
      }
      this.lastError = err.message;
      this.scheduleNext();
    });
  }

  private clearPending(): void {
    if (this.timerId !== -1) {
      this.clearTimer(this.timerId);
      this.timerId = -1;
    }
  }

  private emit(event: string, attempt: number, delayMs: number): void {
    const fn: ReconnectListener | null = this.listener;
    if (fn !== null) {
      fn(event, attempt, delayMs);
    }
  }
}

/** 重连期间命令被拒绝时的提示：必须说明「在重连」和「还要等多久」。 */
export function unavailableMessage(policy: ReconnectPolicy, attempt: number, delayMs: number): string {
  const head: string = '连接不可用：正在自动重连（第 ' + attempt.toString() + '/' +
    policy.maxAttempts.toString() + ' 次';
  if (delayMs <= 0) {
    return head + '，正在尝试）';
  }
  return head + '，约 ' + (delayMs / 1000).toFixed(1) + ' 秒后重试）';
}
