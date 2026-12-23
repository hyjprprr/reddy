import {
  CangjieSubFrameRaw, CangjieSubscriptionRaw, CangjieSubSetRaw,
  cjSubCapDrawerValue, cjSubFilterValue, cjSubIsAckValue, cjSubMessageFromFrameValue,
  cjSubParseValue, cjSubRememberValue, cjSubSerializeValue, cjSubSetApplyValue,
  cjSubSetCommandsValue, cjSubSetHasValue, cjSubShouldCountUnreadValue,
  cjSubShouldRebuildValue, cjSubShouldRescanValue, cjSubUnreadLabelValue,
  cjSubValidatePublishValue
} from '../cj/CangjieBridge';

/**
 * 发布/订阅工作台的纯逻辑：订阅集合、去重、消息过滤与送达回执。
 *
 * 集合去重、匹配过滤、未读判定与持久化规则在仓颉引擎的 `pubsub_model.cj`
 * 中实现；这里只保留 DTO 与 UI 状态容器。
 */

/** 订阅来源：精确频道或模式。 */
export const SUB_EXACT: string = 'exact';
export const SUB_PATTERN: string = 'pattern';

/** 一条订阅：kind 为 SUB_EXACT / SUB_PATTERN。 */
export class Subscription {
  kind: string;
  name: string;

  constructor(kind: string, name: string) {
    this.kind = kind;
    this.name = name;
  }

  /** 去重键：带上 kind，允许同名频道与模式共存。 */
  key(): string {
    return this.kind + ':' + this.name;
  }
}

/** 一条收到的消息。pattern 为空表示精确频道命中。 */
export class PubMessage {
  kind: string;
  channel: string;
  pattern: string;
  payload: string;
  time: string;

  constructor(kind: string, channel: string, pattern: string, payload: string, time: string) {
    this.kind = kind;
    this.channel = channel;
    this.pattern = pattern;
    this.payload = payload;
    this.time = time;
  }

  /** 该消息展示时用的频道名：模式命中展示真实来源频道，不展示模式文本。 */
  displayChannel(): string {
    return this.channel;
  }

  isPatternHit(): boolean {
    return this.kind === 'pmessage';
  }
}

function subscriptionKinds(items: Subscription[]): string[] {
  const out: string[] = [];
  for (let i: number = 0; i < items.length; i++) {
    out.push(items[i].kind);
  }
  return out;
}

function subscriptionNames(items: Subscription[]): string[] {
  const out: string[] = [];
  for (let i: number = 0; i < items.length; i++) {
    out.push(items[i].name);
  }
  return out;
}

function toSubscriptions(raw: CangjieSubscriptionRaw[]): Subscription[] {
  const out: Subscription[] = [];
  for (let i: number = 0; i < raw.length; i++) {
    out.push(new Subscription(raw[i].kind, raw[i].name));
  }
  return out;
}

/**
 * 订阅集合管理。
 *
 * 重复订阅同一频道不产生重复条目（Redis 会对同一连接重复 SUBSCRIBE 幂等，
 * 但界面列表不能出现两条，否则退订一次永远退不干净）。
 */
export class SubscriptionSet {
  private items: Subscription[] = [];

  /** 新增订阅；已存在返回 false，不改动集合。 */
  add(kind: string, name: string): boolean {
    const raw: CangjieSubSetRaw = cjSubSetApplyValue(subscriptionKinds(this.items),
      subscriptionNames(this.items), 'add', kind, name);
    this.items = toSubscriptions(raw.items);
    return raw.ok;
  }

  /** 退订；不存在返回 false。 */
  remove(kind: string, name: string): boolean {
    const raw: CangjieSubSetRaw = cjSubSetApplyValue(subscriptionKinds(this.items),
      subscriptionNames(this.items), 'remove', kind, name);
    this.items = toSubscriptions(raw.items);
    return raw.ok;
  }

  has(kind: string, name: string): boolean {
    return cjSubSetHasValue(subscriptionKinds(this.items), subscriptionNames(this.items), kind, name);
  }

  all(): Subscription[] {
    return this.items.slice();
  }

  size(): number {
    return this.items.length;
  }

  clear(): void {
    this.items = [];
  }

  /** 首次订阅命令：全部 SUBSCRIBE / PSUBSCRIBE。 */
  subscribeCommands(): string[][] {
    return cjSubSetCommandsValue(subscriptionKinds(this.items), subscriptionNames(this.items));
  }
}

/**
 * 消息过滤：频道子串 + 内容子串，两者同时满足。
 * 过滤只作用于派生视图，不改原始数组。
 */
export function filterMessages(msgs: PubMessage[], channel: string, keyword: string): PubMessage[] {
  const channels: string[] = [];
  const payloads: string[] = [];
  for (let i: number = 0; i < msgs.length; i++) {
    channels.push(msgs[i].channel);
    payloads.push(msgs[i].payload);
  }
  const indices: number[] = cjSubFilterValue(channels, payloads, channel, keyword);
  const out: PubMessage[] = [];
  for (let i: number = 0; i < indices.length; i++) {
    const at: number = indices[i];
    if (at >= 0 && at < msgs.length) {
      out.push(msgs[at]);
    }
  }
  return out;
}

/**
 * 从 RESP 推送帧的文字数组构造 PubMessage，返回 null 表示这不是消息：
 * `subscribe` / `psubscribe` 确认、`unsubscribe`、`pong` 等都要被忽略，
 * 否则消息列表里会混进协议噪音。
 */
export function messageFromFrame(items: string[], time: string): PubMessage | null {
  const raw: CangjieSubFrameRaw = cjSubMessageFromFrameValue(items, time);
  if (raw.hit !== true || raw.message === undefined) {
    return null;
  }
  return new PubMessage(raw.message.kind, raw.message.channel, raw.message.pattern,
    raw.message.payload, time);
}

/** 确认帧判定：订阅/退订回执不进入消息流。 */
export function isAcknowledgement(items: string[]): boolean {
  return cjSubIsAckValue(items);
}

/** 待发布内容校验：返回空串表示合法，否则返回给用户的提示。 */
export function validatePublish(channel: string, payload: string): string {
  return cjSubValidatePublishValue(channel, payload);
}

/** 一次发布回执：频道、原文、送达订阅端数与时间码。 */
export class PublishReceipt {
  channel: string;
  payload: string;
  receivers: number;
  time: string;

  constructor(channel: string, payload: string, receivers: number, time: string) {
    this.channel = channel;
    this.payload = payload;
    this.receivers = receivers;
    this.time = time;
  }

  /** 近期发布列表里的紧凑摘要。 */
  summary(): string {
    const text: string = this.payload.length > 80
      ? this.payload.substring(0, 80) + '…'
      : this.payload;
    return this.channel + ' · ' + text;
  }

  /** 回执条：送达端数与发布时间。 */
  detail(): string {
    return '已送达 ' + this.receivers.toString() + ' 个订阅端 · ' + this.time;
  }
}

/**
 * 记录一次发布：新回执插到最前，超出上限的旧回执淘汰。
 * 返回新数组，不改调用方持有的原列表——ArkUI 的 @State 依赖整体替换。
 */
export function rememberPublish(list: PublishReceipt[], item: PublishReceipt,
  max: number): PublishReceipt[] {
  const channels: string[] = [];
  const payloads: string[] = [];
  const receivers: string[] = [];
  for (let i: number = 0; i < list.length; i++) {
    channels.push(list[i].channel);
    payloads.push(list[i].payload);
    receivers.push(list[i].receivers.toString());
  }
  const markers: number[] = cjSubRememberValue(channels, payloads, receivers, item.channel,
    item.payload, item.receivers, max);
  const out: PublishReceipt[] = [];
  for (let i: number = 0; i < markers.length; i++) {
    if (markers[i] < 0) {
      out.push(item);
    } else if (markers[i] < list.length) {
      out.push(list[markers[i]]);
    }
  }
  return out;
}

// ---------------------------------------------------------------- 未读角标

/** 频道模式的「消息」分段标识；与 PubSubPane 的 channelPane 取值一致。 */
export const CHANNEL_PANE_MESSAGES: string = 'messages';
/** 工作台的频道模式标识；与 PubSubPane 的 mode 取值一致。 */
export const WORKBENCH_MODE_CHANNEL: string = 'channel';

/** 一条新消息是否该计入未读；规则在引擎内统一。 */
export function shouldCountUnread(columns: number, channelPane: string,
  mode: string): boolean {
  return cjSubShouldCountUnreadValue(columns, channelPane, mode);
}

/** 「消息」分段文案：未读大于零才带数字，与「已发布 (n)」同构。 */
export function unreadTabLabel(unread: number): string {
  return cjSubUnreadLabelValue(unread);
}

// ---------------------------------------------------------------- 工作台刷新边界

/** 抽屉浮层顶部留白（vp）：状态栏与锚点之间的呼吸空间。 */
export const DRAWER_TOP_INSET: number = 24;

/** 抽屉浮层的高度上限：规则在引擎内统一。 */
export function capDrawerHeight(viewportHeight: number, bottomInset: number): number {
  return cjSubCapDrawerValue(viewportHeight, bottomInset);
}

/** 当前库是否真的变化。首次构造或库号相同时不重扫。 */
export function shouldRescanStream(oldDb: number, newDb: number): boolean {
  return cjSubShouldRescanValue(oldDb, newDb);
}

/** 当前连接是否真的变化。库号不参与，空连接键视为尚未初始化。 */
export function shouldRebuildSession(oldKey: string, newKey: string): boolean {
  return cjSubShouldRebuildValue(oldKey, newKey);
}

// ---------------------------------------------------------------- 订阅持久化

/** 订阅持久化格式版本；结构变化时才递增，旧数据按版本回退为空。 */
export const SUB_STORE_VERSION: number = 1;

interface LegacySubStoreItem {
  kind: string;
  name: string;
}

interface LegacySubStoreDoc {
  version: number;
  items: LegacySubStoreItem[];
}

/** 旧版 JSON 持久化格式的兼容读取；新格式由引擎负责。 */
function parseLegacySubscriptions(text: string): Subscription[] {
  if (text.length === 0 || text.charAt(0) !== '{') {
    return [];
  }
  let parsed: Object;
  try {
    parsed = JSON.parse(text) as Object;
  } catch (err) {
    return [];
  }
  const doc: LegacySubStoreDoc = parsed as LegacySubStoreDoc;
  if (doc.version !== SUB_STORE_VERSION || !Array.isArray(doc.items)) {
    return [];
  }
  const out: Subscription[] = [];
  for (let i: number = 0; i < doc.items.length; i++) {
    const item: LegacySubStoreItem = doc.items[i];
    if (item === null || typeof item.kind !== 'string' || typeof item.name !== 'string') {
      continue;
    }
    if (item.name.length === 0 || (item.kind !== SUB_EXACT && item.kind !== SUB_PATTERN)) {
      continue;
    }
    out.push(new Subscription(item.kind, item.name));
  }
  return out;
}

/** 订阅意图 → 可持久化字符串。 */
export function serializeSubscriptions(subs: Subscription[]): string {
  return cjSubSerializeValue(subscriptionKinds(subs), subscriptionNames(subs));
}

/** 持久化字符串 → 订阅意图；旧 JSON 格式仍可读。 */
export function parseSubscriptions(text: string): Subscription[] {
  const parsed: Subscription[] = toSubscriptions(cjSubParseValue(text));
  if (parsed.length > 0) {
    return parsed;
  }
  return parseLegacySubscriptions(text);
}
