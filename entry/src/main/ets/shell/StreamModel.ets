/**
 * Stream 工作台的纯逻辑：key 列表、entry 时间线、消费组计数与写入命令生成。
 *
 * 与 PubSubModel 同理，不依赖 socket，可在 Node 单测里钉死「计数同源」「lag
 * 缺失不显示零」「XADD 用服务端 ID」这些看代码对、跑起来错的行为。真正的
 * RESP 解析仍复用 data/handlers/StreamHandler。
 */

/** 一条 stream key 摘要。 */
export class StreamKeyInfo {
  name: string;
  len: number;
  groups: number;

  constructor(name: string, len: number, groups: number) {
    this.name = name;
    this.len = len;
    this.groups = groups;
  }
}

/** 一条 entry：ID + 字段对。 */
export class StreamEntry {
  id: string;
  fields: string[][];

  constructor(id: string, fields: string[][]) {
    this.id = id;
    this.fields = fields;
  }

  fieldCount(): number {
    return this.fields.length;
  }
}

/** XPENDING 返回的一条待确认条目：ID 之外还要显示消费者与空闲时长。 */
export class PendingEntry extends StreamEntry {
  consumer: string;
  idleMs: number;
  deliveries: number;

  constructor(id: string, consumer: string, idleMs: number, deliveries: number) {
    super(id, []);
    this.consumer = consumer;
    this.idleMs = idleMs;
    this.deliveries = deliveries;
  }

  idleText(): string {
    if (this.idleMs < 0) {
      return '未知';
    }
    if (this.idleMs < 1000) {
      return this.idleMs.toString() + 'ms';
    }
    if (this.idleMs < 60000) {
      return (this.idleMs / 1000).toFixed(1) + 's';
    }
    if (this.idleMs < 3600000) {
      return Math.floor(this.idleMs / 60000).toString() + 'm';
    }
    return Math.floor(this.idleMs / 3600000).toString() + 'h';
  }
}

/** 一个消费组摘要。lag 为 -1 表示服务端未返回，展示时不能用零代替。 */
export class ConsumerGroup {
  name: string;
  consumers: number;
  pending: number;
  lag: number;

  constructor(name: string, consumers: number, pending: number, lag: number) {
    this.name = name;
    this.consumers = consumers;
    this.pending = pending;
    this.lag = lag;
  }

  lagText(): string {
    return this.lag < 0 ? '未知' : this.lag.toString();
  }
}

/**
 * 按 entry 计算 key 的条目数——key 列表与时间线顶部必须用同一个来源，
 * 否则 XADD 后两处数字会打架（原型阶段踩过：写死 len=5 但实有 10 条）。
 */
export function countEntries(entries: StreamEntry[]): number {
  return entries.length;
}

/** XADD 命令：`*` 让服务端生成 ID，避免客户端时钟回拨产生乱序。 */
export function xaddCommand(key: string, fields: string[][]): string[] {
  const args: string[] = ['XADD', key, '*'];
  for (const pair of fields) {
    args.push(pair[0]);
    args.push(pair[1]);
  }
  return args;
}

/** XADD 输入校验：key 为空或字段不完整时不能下发。 */
export function validateXadd(key: string, fields: string[][]): string {
  if (key.trim().length === 0) {
    return '请填写 stream key';
  }
  if (fields.length === 0) {
    return '请填写至少一个字段';
  }
  for (const pair of fields) {
    if (pair[0].trim().length === 0) {
      return '字段名不能为空';
    }
    if (pair[1].length === 0) {
      return '字段值不能为空';
    }
  }
  return '';
}

/** XADD 表单里的一对字段/值（ArkTS 禁对象字面量当类型，用具名接口）。 */
export interface FieldPair {
  field: string;
  value: string;
}

/** 新增一行空字段对。 */
export function nextFieldPair(): FieldPair {
  return { field: '', value: '' };
}

/**
 * 把表单的字段对组装成 XADD 需要的 string[][]，保持输入顺序。
 * 字段名与值都为空的整行视为未使用的空行，直接过滤掉；
 * 只有一边为空的行保留，交给 validateXadd 给出明确提示。
 */
export function fieldPairsToArgs(pairs: FieldPair[]): string[][] {
  const out: string[][] = [];
  for (const p of pairs) {
    if (p.field.trim().length === 0 && p.value.length === 0) {
      continue;
    }
    out.push([p.field, p.value]);
  }
  return out;
}

/** 删除指定下标的字段对，返回新数组；下标越界时原样返回。 */
export function filterFieldPairs(pairs: FieldPair[], index: number): FieldPair[] {
  if (index < 0 || index >= pairs.length) {
    return pairs.slice();
  }
  const out: FieldPair[] = [];
  for (let i: number = 0; i < pairs.length; i++) {
    if (i !== index) {
      out.push({ field: pairs[i].field, value: pairs[i].value });
    }
  }
  return out;
}

/** XACK 命令。 */
export function xackCommand(key: string, group: string, id: string): string[] {
  return ['XACK', key, group, id];
}

/**
 * 从 XINFO GROUPS 的扁平字段解析消费组（RESP3 map 由调用方先摊平成 pairs）。
 * 缺字段的消费者/pending 记 0，lag 缺失记 -1（展示为「未知」）。
 */
export function groupFromPairs(pairs: string[][]): ConsumerGroup {
  let name: string = '';
  let consumers: number = 0;
  let pending: number = 0;
  let lag: number = -1;
  let hasLag: boolean = false;
  for (const pair of pairs) {
    const field: string = pair[0];
    const value: string = pair.length > 1 ? pair[1] : '';
    if (field === 'name') {
      name = value;
    } else if (field === 'consumers') {
      consumers = parseInt(value, 10) || 0;
    } else if (field === 'pending') {
      pending = parseInt(value, 10) || 0;
    } else if (field === 'lag') {
      lag = parseInt(value, 10);
      hasLag = !isNaN(lag);
    }
  }
  return new ConsumerGroup(name, consumers, pending, hasLag ? lag : -1);
}

/** 确认成功后从 pending 列表移除该 entry，并把计数减一。 */
export function ackPending(pending: StreamEntry[], group: ConsumerGroup, id: string): boolean {
  const at: number = pending.findIndex((e: StreamEntry) => e.id === id);
  if (at < 0) {
    return false;
  }
  pending.splice(at, 1);
  group.pending = Math.max(0, group.pending - 1);
  return true;
}

// ---------------------------------------------------------------- 消费侧

/** 定时跟随轮询间隔：与日志页一致用 2s，够快又不会让列表频繁跳动。 */
export const STREAM_POLL_MS: number = 2000;

/** 一次 XREADGROUP 最多取几条，避免长消息把工作台刷满。 */
export const STREAM_CONSUME_COUNT: number = 10;

/** XCLAIM 的最小空闲时间：默认 10 秒，避免抢走别人刚读的 pending。 */
export const STREAM_CLAIM_IDLE_MS: number = 10000;

/** XGROUP CREATE key group 0 MKSTREAM：从新消息开始消费，key 不存在时顺带建。 */
export function xgroupCreateCommand(key: string, group: string): string[] {
  return ['XGROUP', 'CREATE', key, group, '0', 'MKSTREAM'];
}

/** XGROUP DESTROY key group。 */
export function xgroupDestroyCommand(key: string, group: string): string[] {
  return ['XGROUP', 'DESTROY', key, group];
}

/**
 * XREADGROUP：读新消息用 `>`，读自己的 pending 用 `0`。
 * 工作台用定时轮询而非 BLOCK——长阻塞会占住主会话，且 UI 无法中途取消。
 */
export function xreadGroupCommand(key: string, group: string, consumer: string,
  count: number, newMessages: boolean): string[] {
  const n: number = count > 0 ? count : STREAM_CONSUME_COUNT;
  return ['XREADGROUP', 'GROUP', group, consumer, 'COUNT', n.toString(),
    'STREAMS', key, newMessages ? '>' : '0'];
}

/** XCLAIM key group consumer min-idle-time id...：认领超时未确认的消息。 */
export function xclaimCommand(key: string, group: string, consumer: string,
  minIdleMs: number, ids: string[]): string[] {
  const args: string[] = ['XCLAIM', key, group, consumer, Math.max(0, minIdleMs).toString()];
  for (const id of ids) {
    args.push(id);
  }
  return args;
}

/** 消费组/消费者名校验：只挡空名，名字本身允许含冒号等业务字符。 */
export function validateConsumerName(name: string): string {
  return name.trim().length === 0 ? '请填写消费者名称' : '';
}

/**
 * 定时轮询拉回的新条目合并进时间线：按 ID 去重，新条目在最前。
 * 不覆盖历史回放已加载的条目——这是「跟随」与「回放」共存的唯一安全做法。
 */
export function mergeNewEntries(existing: StreamEntry[], incoming: StreamEntry[]): StreamEntry[] {
  const seen: Set<string> = new Set<string>();
  for (const e of existing) {
    seen.add(e.id);
  }
  const fresh: StreamEntry[] = [];
  for (const e of incoming) {
    if (!seen.has(e.id)) {
      fresh.push(e);
      seen.add(e.id);
    }
  }
  if (fresh.length === 0) {
    return existing;
  }
  // incoming 来自 XREVRANGE，本就是新→旧；直接拼在最前，整体仍是 ID 倒序。
  return fresh.concat(existing);
}

/** XCLAIM 成功后更新 pending 行的消费者、投递次数与空闲时长。 */
export function claimPending(pending: PendingEntry[], id: string, newConsumer: string): boolean {
  const item: PendingEntry | undefined = pending.find(
    (p: PendingEntry): boolean => p.id === id);
  if (item === undefined) {
    return false;
  }
  item.consumer = newConsumer;
  item.deliveries += 1;
  item.idleMs = 0;
  return true;
}
