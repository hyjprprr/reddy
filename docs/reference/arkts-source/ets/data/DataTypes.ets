/**
 * 数据层的公共模型。
 *
 * 这一层刻意不依赖任何 UI 与 @ohos 能力：输入是 `string[]` 命令与 `RespValue` 回复，
 * 输出是「视图模型 + 写入结果」。这样同一份逻辑既能在设备上跑，
 * 也能在 Node 里用 `--experimental-strip-types` 直接跑单测——
 * 十类结构的命令拼装与回复解码如果只能靠真机点一遍来验，成本高到不会有人去验。
 */

import { CangjieWireNode } from '../cj/CangjieBridge';

/** 只暴露数据层需要的批量执行能力，便于用假执行器做单测。 */
export interface BatchExecutor {
  executeBatch(commands: string[][], timeoutMs?: number): Promise<CangjieWireNode[]>;
}

/** 逻辑类型：界面用于选择呈现方式。 */
export const T_STRING: string = 'string';
export const T_HASH: string = 'hash';
export const T_LIST: string = 'list';
export const T_SET: string = 'set';
export const T_ZSET: string = 'zset';
export const T_STREAM: string = 'stream';
export const T_BITMAP: string = 'bitmap';
export const T_HLL: string = 'hll';
export const T_GEO: string = 'geo';
export const T_JSON: string = 'json';
export const T_UNKNOWN: string = 'unknown';

/** 体积估算的两种含义：字节数，或元素个数。混为一谈会让用户误判容量。 */
export const SIZE_BYTES: string = 'bytes';
export const SIZE_COUNT: string = 'count';
export const SIZE_UNKNOWN: string = 'unknown';

/** 写入操作种类。 */
export const W_SET: string = 'set';
export const W_ADD: string = 'add';
export const W_UPDATE: string = 'update';
export const W_REMOVE: string = 'remove';
export const W_TRIM: string = 'trim';
export const W_INCR: string = 'incr';
export const W_TTL: string = 'ttl';

/** 集合类结构的排序维度。 */
export const ORDER_SCORE: string = 'score';
export const ORDER_MEMBER: string = 'member';

/**
 * 一页数据请求。
 *
 * `cursor` 用于 SCAN 族（哈希/集合）与 list 的起始下标，两者语义不同但在调用侧都表现为
 * 「上一页给我的继续位置」，因此合并成一个字段，避免界面为不同结构写两套翻页逻辑。
 */
export class PageRequest {
  cursor: string = '0';
  /** 列表起始偏移（list 用索引区间分页）。 */
  offset: number = 0;
  /** 单页上限。集合类作为 SCAN 的 COUNT 提示，list 作为区间长度。 */
  limit: number = 100;
  /** 服务端 MATCH 模式，空串表示不限。 */
  match: string = '';
  /** zset 排序维度，其余类型忽略。 */
  order: string = ORDER_SCORE;
  desc: boolean = false;

  static first(limit: number): PageRequest {
    const page: PageRequest = new PageRequest();
    page.limit = limit;
    return page;
  }

  /** 下一页：游标沿用它自己返回的值，offset 累加已读条数。 */
  next(cursor: string, consumed: number): PageRequest {
    const page: PageRequest = new PageRequest();
    page.cursor = cursor;
    page.offset = this.offset + consumed;
    page.limit = this.limit;
    page.match = this.match;
    page.order = this.order;
    page.desc = this.desc;
    return page;
  }

  /** 模式变化（MATCH / 排序）必须从头开始，否则会用旧游标跳过一批数据。 */
  reset(): PageRequest {
    const page: PageRequest = new PageRequest();
    page.limit = this.limit;
    page.match = this.match;
    page.order = this.order;
    page.desc = this.desc;
    return page;
  }
}

/** 视图中的一行。`id` 是行身份，写入与刷新都按它定位，不依赖行号（行号会被重排打乱）。 */
export class ValueRow {
  id: string;
  cells: string[];
  editable: boolean;

  constructor(id: string, cells: string[], editable: boolean) {
    this.id = id;
    this.cells = cells;
    this.editable = editable;
  }
}

/** 一次读取的结果。所有类型共用同一形状，界面据此渲染，不必按类型分支。 */
export class ValueView {
  type: string = T_UNKNOWN;
  label: string = '';
  columns: string[] = [];
  rows: ValueRow[] = [];
  /** 单值类型（string / json）的正文。 */
  text: string = '';
  /** 继续翻页用的位置；`hasMore` 为 false 时无意义。 */
  cursor: string = '';
  hasMore: boolean = false;
  /** 元素总数；-1 表示无法低成本获知。 */
  total: number = -1;
  /** 是否因单页上限而截断。 */
  truncated: boolean = false;
  /** 需要额外说明的事（如 HLL 不可逐项读取、消费组 lag）。 */
  note: string = '';

  static empty(type: string): ValueView {
    const view: ValueView = new ValueView();
    view.type = type;
    return view;
  }
}

/** 键的元信息。`rawType` 是 TYPE 的原话，`type` 是逻辑类型。 */
export class KeyMeta {
  key: string = '';
  rawType: string = T_UNKNOWN;
  type: string = T_UNKNOWN;
  encoding: string = '';
  /** 秒；-1 永久，-2 键不存在。 */
  ttl: number = -1;
  /** 按 `sizeKind` 解释。 */
  size: number = -1;
  sizeKind: string = SIZE_UNKNOWN;
  /** 体积的来源命令，界面可据此说明「为什么是估算」。 */
  sizeSource: string = '';
  exists: boolean = true;
  /** zset 的分值样本看起来像 geohash；仅用于提示「可按 geo 查看」，不自动切换。 */
  suggestGeo: boolean = false;
}

/** 写入请求。字段偏多是有意的：每类结构只用自己的几个，胜过让调用方拼裸参数数组。 */
export class WriteOp {
  kind: string;
  key: string;
  /** hash 字段 / set 成员 / zset 成员 / stream 字段名 / geo 成员。 */
  field: string = '';
  /** 值 / zset 分值 / 增量 / geo 经度文本。 */
  value: string = '';
  /** list 下标（-1 表示不适用）。 */
  index: number = -1;
  /** zset 分值；用字符串保留 `1e400` 之类原样输入，避免被 double 改写。 */
  score: string = '';
  /** geo 纬度。 */
  lat: string = '';
  /** TTL 秒数；0 表示持久化。 */
  ttlSeconds: number = 0;

  constructor(kind: string, key: string) {
    this.kind = kind;
    this.key = key;
  }
}

/** 写入结果。失败时必须带上服务端原文，界面不能自己编一句「保存失败」。 */
export class WriteOutcome {
  ok: boolean = false;
  /** 被只读模式拦下，未发送任何命令。 */
  blocked: boolean = false;
  /** 该类型不支持此操作，同样未发送命令。 */
  unsupported: boolean = false;
  message: string = '';
  /** 需要界面就地更新的提示，如「分值已更新，行已重排」。 */
  effect: string = '';

  static fail(message: string): WriteOutcome {
    const outcome: WriteOutcome = new WriteOutcome();
    outcome.message = message;
    return outcome;
  }

  static done(effect: string): WriteOutcome {
    const outcome: WriteOutcome = new WriteOutcome();
    outcome.ok = true;
    outcome.effect = effect;
    return outcome;
  }
}
