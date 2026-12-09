/**
 * 发布/订阅工作台的纯逻辑：订阅集合、去重、消息过滤与送达回执。
 *
 * 刻意放在 shell 层且不依赖 socket：DiagPane 用的 ExclusiveSession 绑定
 * @ohos.net.socket 只能在真机跑，而这些「看起来对但行为不对」的集合与过滤
 * 逻辑必须能在 Node 里单测钉死。连接编排仍由 ExclusiveSession 负责。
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

  command(): string[] {
    return this.kind === SUB_PATTERN
      ? ['PSUBSCRIBE', this.name]
      : ['SUBSCRIBE', this.name];
  }

  uncommand(): string[] {
    return this.kind === SUB_PATTERN
      ? ['PUNSUBSCRIBE', this.name]
      : ['UNSUBSCRIBE', this.name];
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
    const candidate: Subscription = new Subscription(kind, name);
    if (this.has(kind, name)) {
      return false;
    }
    this.items.push(candidate);
    return true;
  }

  /** 退订；不存在返回 false。 */
  remove(kind: string, name: string): boolean {
    const key: string = kind + ':' + name;
    const at: number = this.items.findIndex((s: Subscription) => s.key() === key);
    if (at < 0) {
      return false;
    }
    this.items.splice(at, 1);
    return true;
  }

  has(kind: string, name: string): boolean {
    const key: string = kind + ':' + name;
    return this.items.some((s: Subscription) => s.key() === key);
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
    return this.items.map((s: Subscription) => s.command());
  }
}

/**
 * 消息过滤：频道子串 + 内容子串，两者同时满足。
 * 过滤只作用于派生视图，不改原始数组。
 */
export function filterMessages(msgs: PubMessage[], channel: string, keyword: string): PubMessage[] {
  const ch: string = channel.trim().toLowerCase();
  const kw: string = keyword.trim().toLowerCase();
  if (ch.length === 0 && kw.length === 0) {
    return msgs.slice();
  }
  return msgs.filter((m: PubMessage): boolean => {
    const channelHit: boolean = ch.length === 0 || m.channel.toLowerCase().includes(ch);
    const keywordHit: boolean = kw.length === 0 || m.payload.toLowerCase().includes(kw);
    return channelHit && keywordHit;
  });
}

/**
 * 从 RESP 推送帧的文字数组构造 PubMessage，返回 null 表示这不是消息：
 * `subscribe` / `psubscribe` 确认、`unsubscribe`、`pong` 等都要被忽略，
 * 否则消息列表里会混进协议噪音。
 *
 * RESP2: ['message', channel, payload] / ['pmessage', pattern, channel, payload]
 * RESP3 的 Push 帧在 ExclusiveCommand.parsePushFrame 里已被摊平成同样数组。
 */
export function messageFromFrame(items: string[], time: string): PubMessage | null {
  if (items.length === 0) {
    return null;
  }
  const kind: string = items[0];
  if (kind === 'message' && items.length >= 3) {
    return new PubMessage(kind, items[1], '', items[2], time);
  }
  if (kind === 'pmessage' && items.length >= 4) {
    // items[1] 是模式，items[2] 才是实际频道——取错会把 `sensor:*` 显示成频道名
    return new PubMessage(kind, items[2], items[1], items[3], time);
  }
  return null;
}

/** 确认帧判定：订阅/退订回执不进入消息流。 */
export function isAcknowledgement(items: string[]): boolean {
  if (items.length === 0) {
    return false;
  }
  const kind: string = items[0].toLowerCase();
  return kind === 'subscribe' || kind === 'psubscribe' ||
    kind === 'unsubscribe' || kind === 'punsubscribe' || kind === 'pong';
}

/** 待发布内容校验：返回空串表示合法，否则返回给用户的提示。 */
export function validatePublish(channel: string, payload: string): string {
  if (channel.trim().length === 0) {
    return '请填写目标频道';
  }
  if (payload.length === 0) {
    return '请填写消息内容';
  }
  return '';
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
  const limit: number = max > 0 ? max : 5;
  return [item].concat(list).slice(0, limit);
}

// ---------------------------------------------------------------- 未读角标

/** 频道模式的「消息」分段标识；与 PubSubPane 的 channelPane 取值一致。 */
export const CHANNEL_PANE_MESSAGES: string = 'messages';
/** 工作台的频道模式标识；与 PubSubPane 的 mode 取值一致。 */
export const WORKBENCH_MODE_CHANNEL: string = 'channel';

/**
 * 一条新消息是否该计入未读。
 *
 * 消息列对用户可见时不计：PC 三栏消息列常驻（columns === 3），或用户正停在
 * 「消息」分段。Stream 模式下消息列不可见，频道消息继续累加，等切回频道消息
 * 分段再清零。纯函数、只吃标量，便于在 Node 里对布局/分段/模式组合逐条断言。
 */
export function shouldCountUnread(columns: number, channelPane: string,
  mode: string): boolean {
  if (columns === 3) {
    return false;
  }
  if (mode === WORKBENCH_MODE_CHANNEL && channelPane === CHANNEL_PANE_MESSAGES) {
    return false;
  }
  return true;
}

/** 「消息」分段文案：未读大于零才带数字，与「已发布 (n)」同构。 */
export function unreadTabLabel(unread: number): string {
  return unread > 0 ? '消息 (' + unread.toString() + ')' : '消息';
}

// ---------------------------------------------------------------- 工作台刷新边界

/** 抽屉浮层顶部留白（vp）：状态栏与锚点之间的呼吸空间。 */
export const DRAWER_TOP_INSET: number = 24;

/**
 * 抽屉浮层的高度上限：视口高减去 dock 让位与顶部留白，不小于 0。
 *
 * bottomInset 由 Index.consoleInset() 提供，已包含 dock 显隐与键盘弹起的分支：
 * dock 隐藏时为触控条高、键盘弹起时为 0。这里只做减法，浮层底边靠同一值抬升，
 * 于是 dock 显隐时高度与底边一起变，不用在组件里另写分支。
 */
export function capDrawerHeight(viewportHeight: number, bottomInset: number): number {
  const available: number = viewportHeight - Math.max(0, bottomInset) - DRAWER_TOP_INSET;
  return available > 0 ? available : 0;
}

/**
 * 当前库是否真的变化。首次构造或库号相同时不重扫，避免把普通命令执行后的
 * 重复同步当成切库，丢掉 Stream 的滚动位置和已加载条目。
 */
export function shouldRescanStream(oldDb: number, newDb: number): boolean {
  return oldDb !== newDb;
}

/**
 * 当前连接是否真的变化。库号不参与——订阅是实例级语义，切库不重建会话。
 * 连接键为空视为尚未初始化，不做重建。
 */
export function shouldRebuildSession(oldKey: string, newKey: string): boolean {
  if (oldKey.length === 0 || newKey.length === 0) {
    return false;
  }
  return oldKey !== newKey;
}

// ---------------------------------------------------------------- 订阅持久化

/** 订阅持久化格式版本；结构变化时才递增，旧数据按版本回退为空。 */
export const SUB_STORE_VERSION: number = 1;

interface SubStoreItem {
  kind: string;
  name: string;
}

interface SubStoreDoc {
  version: number;
  items: SubStoreItem[];
}

/**
 * 订阅意图 → 可持久化字符串。
 *
 * 用 JSON.stringify 保证频道名/模式里含引号、反斜杠、冒号等任意字符都能正确转义，
 * 不手写分隔符（频道名是用户自由输入，没有「不含分隔符」的前提）。
 * 逐条规整：kind 只保留两类合法值、去掉空名与重复项，坏项不影响其余订阅。
 */
export function serializeSubscriptions(subs: Subscription[]): string {
  const items: SubStoreItem[] = [];
  const seen: Set<string> = new Set<string>();
  for (let i: number = 0; i < subs.length; i++) {
    const s: Subscription = subs[i];
    if (s === null || s.name.length === 0) {
      continue;
    }
    if (s.kind !== SUB_EXACT && s.kind !== SUB_PATTERN) {
      continue;
    }
    const key: string = s.kind + ':' + s.name;
    if (seen.has(key)) {
      continue;
    }
    seen.add(key);
    items.push({ kind: s.kind, name: s.name });
  }
  const doc: SubStoreDoc = { version: SUB_STORE_VERSION, items: items };
  return JSON.stringify(doc);
}

/**
 * 持久化字符串 → 订阅意图。空串、坏 JSON、版本不符、字段缺失一律回退为空集合，
 * 单条坏项跳过而不丢整份——与 ViewPreferences 的容错口径一致。
 */
export function parseSubscriptions(text: string): Subscription[] {
  if (text.length === 0) {
    return [];
  }
  let parsed: Object;
  try {
    parsed = JSON.parse(text) as Object;
  } catch (_) {
    return [];
  }
  const doc: SubStoreDoc = parsed as SubStoreDoc;
  if (doc.version !== SUB_STORE_VERSION || !Array.isArray(doc.items)) {
    return [];
  }
  const out: Subscription[] = [];
  const seen: Set<string> = new Set<string>();
  for (let i: number = 0; i < doc.items.length; i++) {
    const item: SubStoreItem = doc.items[i];
    if (item === null || typeof item.kind !== 'string' || typeof item.name !== 'string') {
      continue;
    }
    if (item.name.length === 0 ||
      (item.kind !== SUB_EXACT && item.kind !== SUB_PATTERN)) {
      continue;
    }
    const key: string = item.kind + ':' + item.name;
    if (seen.has(key)) {
      continue;
    }
    seen.add(key);
    out.push(new Subscription(item.kind, item.name));
  }
  return out;
}
