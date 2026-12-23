import {
  CangjieStreamClaimRaw, CangjieStreamGroupRaw, cjStreamAckValue, cjStreamClaimValue,
  cjStreamCountValue, cjStreamFilterPairsValue, cjStreamGroupFromPairsValue, cjStreamMergeValue,
  cjStreamPairsToArgsValue, cjStreamValidateConsumerValue, cjStreamValidateXaddValue,
  cjStreamXackValue, cjStreamXaddValue, cjStreamXclaimValue, cjStreamXgroupCreateValue,
  cjStreamXgroupDestroyValue, cjStreamXreadGroupValue
} from '../cj/CangjieBridge';

/**
 * Stream 工作台的纯逻辑：key 列表、entry 时间线、消费组计数与写入命令生成。
 *
 * 命令编排、字段校验、合并去重与消费组解析在仓颉引擎的 `stream_model.cj`
 * 中实现；这里只保留 DTO、展示文案与对象映射。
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

/** 按 entry 计算 key 的条目数——key 列表与时间线顶部必须用同一个来源。 */
export function countEntries(entries: StreamEntry[]): number {
  const ids: string[] = [];
  for (let i: number = 0; i < entries.length; i++) {
    ids.push(entries[i].id);
  }
  return cjStreamCountValue(ids);
}

function flatFields(fields: string[][]): string[] {
  const out: string[] = [];
  for (let i: number = 0; i < fields.length; i++) {
    if (fields[i].length > 0) {
      out.push(fields[i][0]);
      out.push(fields[i].length > 1 ? fields[i][1] : '');
    }
  }
  return out;
}

/** XADD 命令：`*` 让服务端生成 ID，避免客户端时钟回拨产生乱序。 */
export function xaddCommand(key: string, fields: string[][]): string[] {
  return cjStreamXaddValue(key, flatFields(fields));
}

/** XADD 输入校验：key 为空或字段不完整时不能下发。 */
export function validateXadd(key: string, fields: string[][]): string {
  return cjStreamValidateXaddValue(key, flatFields(fields));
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
  const flat: string[] = [];
  for (let i: number = 0; i < pairs.length; i++) {
    flat.push(pairs[i].field);
    flat.push(pairs[i].value);
  }
  return cjStreamPairsToArgsValue(flat);
}

/** 删除指定下标的字段对，返回新数组；下标越界时原样返回。 */
export function filterFieldPairs(pairs: FieldPair[], index: number): FieldPair[] {
  const flat: string[] = [];
  for (let i: number = 0; i < pairs.length; i++) {
    flat.push(pairs[i].field);
    flat.push(pairs[i].value);
  }
  const kept: string[] = cjStreamFilterPairsValue(flat, index);
  const out: FieldPair[] = [];
  for (let i: number = 0; i + 1 < kept.length; i += 2) {
    out.push({ field: kept[i], value: kept[i + 1] });
  }
  return out;
}

/** XACK 命令。 */
export function xackCommand(key: string, group: string, id: string): string[] {
  return cjStreamXackValue(key, group, id);
}

/**
 * 从 XINFO GROUPS 的扁平字段解析消费组（RESP3 map 由调用方先摊平成 pairs）。
 * 缺字段的消费者/pending 记 0，lag 缺失记 -1（展示为「未知」）。
 */
export function groupFromPairs(pairs: string[][]): ConsumerGroup {
  const raw: CangjieStreamGroupRaw = cjStreamGroupFromPairsValue(flatFields(pairs));
  return new ConsumerGroup(raw.name, raw.consumers, raw.pending, raw.lag);
}

/** 确认成功后从 pending 列表移除该 entry，并把计数减一。 */
export function ackPending(pending: StreamEntry[], group: ConsumerGroup, id: string): boolean {
  const ids: string[] = [];
  for (let i: number = 0; i < pending.length; i++) {
    ids.push(pending[i].id);
  }
  const raw = cjStreamAckValue(ids, group.pending, id);
  if (!raw.found) {
    return false;
  }
  const at: number = pending.findIndex((e: StreamEntry) => e.id === id);
  if (at >= 0) {
    pending.splice(at, 1);
  }
  group.pending = raw.pending;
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
  return cjStreamXgroupCreateValue(key, group);
}

/** XGROUP DESTROY key group。 */
export function xgroupDestroyCommand(key: string, group: string): string[] {
  return cjStreamXgroupDestroyValue(key, group);
}

/**
 * XREADGROUP：读新消息用 `>`，读自己的 pending 用 `0`。
 * 工作台用定时轮询而非 BLOCK——长阻塞会占住主会话，且 UI 无法中途取消。
 */
export function xreadGroupCommand(key: string, group: string, consumer: string,
  count: number, newMessages: boolean): string[] {
  return cjStreamXreadGroupValue(key, group, consumer, count, newMessages);
}

/** XCLAIM key group consumer min-idle-time id...：认领超时未确认的消息。 */
export function xclaimCommand(key: string, group: string, consumer: string,
  minIdleMs: number, ids: string[]): string[] {
  return cjStreamXclaimValue(key, group, consumer, minIdleMs, ids);
}

/** 消费组/消费者名校验：只挡空名，名字本身允许含冒号等业务字符。 */
export function validateConsumerName(name: string): string {
  return cjStreamValidateConsumerValue(name);
}

/**
 * 定时轮询拉回的新条目合并进时间线：按 ID 去重，新条目在最前。
 * 不覆盖历史回放已加载的条目——这是「跟随」与「回放」共存的唯一安全做法。
 */
export function mergeNewEntries(existing: StreamEntry[], incoming: StreamEntry[]): StreamEntry[] {
  const existingIds: string[] = [];
  const incomingIds: string[] = [];
  const byId: Map<string, StreamEntry> = new Map<string, StreamEntry>();
  for (let i: number = 0; i < existing.length; i++) {
    existingIds.push(existing[i].id);
    byId.set(existing[i].id, existing[i]);
  }
  for (let i: number = 0; i < incoming.length; i++) {
    incomingIds.push(incoming[i].id);
    byId.set(incoming[i].id, incoming[i]);
  }
  const merged: string[] = cjStreamMergeValue(existingIds, incomingIds);
  let unchanged: boolean = merged.length === existing.length;
  if (unchanged) {
    for (let i: number = 0; i < merged.length; i++) {
      if (merged[i] !== existingIds[i]) {
        unchanged = false;
        break;
      }
    }
  }
  if (unchanged) {
    return existing;
  }
  const out: StreamEntry[] = [];
  for (let i: number = 0; i < merged.length; i++) {
    const entry: StreamEntry | undefined = byId.get(merged[i]);
    if (entry !== undefined) {
      out.push(entry);
    }
  }
  return out;
}

/** XCLAIM 成功后更新 pending 行的消费者、投递次数与空闲时长。 */
export function claimPending(pending: PendingEntry[], id: string, newConsumer: string): boolean {
  const ids: string[] = [];
  const consumers: string[] = [];
  const deliveries: string[] = [];
  const idle: string[] = [];
  for (let i: number = 0; i < pending.length; i++) {
    ids.push(pending[i].id);
    consumers.push(pending[i].consumer);
    deliveries.push(pending[i].deliveries.toString());
    idle.push(pending[i].idleMs.toString());
  }
  const raw: CangjieStreamClaimRaw = cjStreamClaimValue(ids, consumers, deliveries, idle, id,
    newConsumer);
  if (!raw.found) {
    return false;
  }
  for (let i: number = 0; i < pending.length; i++) {
    if (i < raw.consumers.length) {
      pending[i].consumer = raw.consumers[i];
      pending[i].deliveries = Number(raw.deliveries[i]);
      pending[i].idleMs = Number(raw.idle[i]);
    }
  }
  return true;
}
