/**
 * 发布/订阅工作台。
 *
 * 频道（Pub/Sub 无痕广播）与 Stream（持久账本）两种机制同页切换，共用导航与
 * 三栏框架，但面板各自独立。订阅连接由本组件持有，与 Index 的主会话分离——
 * SUBSCRIBE 会让连接进入独占模式，绝不能复用主连接去浏览键或跑终端命令。
 *
 * 纯逻辑（订阅集合、消息过滤、命令生成）在 shell/PubSubModel；这里只做编排
 * 与 ArkUI 呈现。时间码由 systemDateTime.getTime() + formatClockMs 生成。
 */
import { common } from '@kit.AbilityKit';
import { ConnectionOptions } from '../service/connection/ConnectionOptions';
import {
  ExclusiveSession, RichMessageListener, SubStateListener
} from '../service/connection/ExclusiveSession';
import { SubscriptionStore } from '../storage/SubscriptionStore';
import { Logger } from '../common/logger/Logger';
import {
  Subscription, PubMessage, SubscriptionSet, SUB_EXACT, SUB_PATTERN,
  filterMessages, messageFromFrame, isAcknowledgement, validatePublish,
  PublishReceipt, rememberPublish, shouldCountUnread, unreadTabLabel,
  CHANNEL_PANE_MESSAGES, capDrawerHeight, shouldRescanStream, shouldRebuildSession
} from '../shell/PubSubModel';
import { CONTROL_H, RADIUS_CONTROL, centeredOverlayBottomMargin } from './UiMetrics';
import { toastDone, toastFail } from './ActionToast';
import { FloatingInput } from './FloatingInput';
import { systemDateTime } from '@kit.BasicServicesKit';
import {
  cjSubCloseValue, cjSubCreateTlsValue, cjSubCreateValue, cjSubSubscribeValue, cjSubUnsubscribeValue,
  CangjieSessionState
} from '../cj/CangjieBridge';
import { componentUtils } from '@kit.ArkUI';
import { formatClockMs } from '../format/TimeDisplay';
import { PubSubDetail, DetailTarget } from './PubSubDetail';
import { FONT_SCALE_KEY, scaledFont } from '../format/FontScale';
import {
  StreamKeyInfo, StreamEntry, PendingEntry, ConsumerGroup, countEntries,
  xaddCommand, xackCommand, validateXadd, groupFromPairs, ackPending,
  STREAM_POLL_MS, xgroupCreateCommand, xgroupDestroyCommand, xreadGroupCommand,
  xclaimCommand, validateConsumerName, mergeNewEntries, claimPending, FieldPair
} from '../shell/StreamModel';
import { XaddSheet } from './XaddSheet';

import { RespValue, RespMap } from '../protocol/resp/RespValue';
import {
  itemsOf, pairsOf, textOf, intOf, isError, errorText, mapEntriesOf
} from '../data/RespRead';

/** 主会话命令执行器：PUBLISH 等走它，与订阅连接隔离。 */
export type PubSubExecutor = (args: string[]) => Promise<string>;
/** 结构化回复执行器：Stream 需要解析数组/字段对，不能只拿文本。 */
export type PubSubRawExecutor = (args: string[]) => Promise<RespValue>;

const MODE_CHANNEL: string = 'channel';
const MODE_STREAM: string = 'stream';

@Component
export struct PubSubPane {
  @StorageLink(FONT_SCALE_KEY) private fontScale: number = 1.0;
  // ---- 连接参数由 Index 提供：密码存在 CredentialStore，本组件不持有 ----
  optionsProvider: () => Promise<ConnectionOptions> = async (): Promise<ConnectionOptions> =>
    new ConnectionOptions('', 6379);
  @Prop @Watch('onConnectedChanged') private connected: boolean = false;
  @Prop columns: number = 3;
  /** 悬浮 dock 占掉的底部高度：手机端发布/追加条要落在胶囊之上。 */
  @Prop bottomInset: number = 0;
  execute: PubSubExecutor = async (): Promise<string> => '';
  executeRaw: PubSubRawExecutor = async (): Promise<RespValue> => {
    throw new Error('未接入执行器');
  };

  // ---- 模式与订阅状态 ----
  @State private mode: string = MODE_CHANNEL;
  @State private subs: Subscription[] = [];
  @State private msgs: PubMessage[] = [];
  @State private filterChannel: string = '';
  @State private filterKeyword: string = '';
  @State private follow: boolean = true;
  @State private subChannelInput: string = '';
  @State private subKind: string = SUB_EXACT;
  @State private pubChannel: string = '';
  @State private pubPayload: string = '';
  @State private receipt: string = '';
  @State private recentPublishes: PublishReceipt[] = [];
  @State private subStatus: string = '未连接订阅';
  @State private channelPane: string = 'subs';
  /** 频道消息未读数：消息列不可见时累加，用户查看消息后清零。 */
  @State private unreadCount: number = 0;
  @State private streamPane: string = 'timeline';
  @State private busy: boolean = false;

  // ---- Stream 模式状态 ----
  @State private streamKeys: StreamKeyInfo[] = [];
  @State private currentKey: string = '';
  @State private entries: StreamEntry[] = [];
  @State private groups: ConsumerGroup[] = [];
  @State private pending: PendingEntry[] = [];
  @State private selectedGroup: string = '';
  @State private xaddKey: string = '';
  /** XADD 弹层开合：三端统一的追加入口。 */
  @State private xaddSheetOpen: boolean = false;
  @State private streamLive: boolean = true;
  @State private streamStatus: string = '';
  // ---- 消费侧状态 ----
  @State private newGroup: string = '';
  @State private consumerName: string = 'reddy-ui';
  @State private consumeStatus: string = '';
  // ---- 方案 C 布局状态 ----
  /** key 总览弹层：顶部选择器点开，列出全部 stream key。 */
  @State private keyPickerOpen: boolean = false;
  /** 管理面板：建组/读新/读pending 收进这里，默认收起。 */
  @State private manageOpen: boolean = false;

  @Prop @Watch('onEngineChanged') private engineCangjie: boolean = false;
  private session: ExclusiveSession | null = null;
  private cjSubId: string = '';
  private engineSubs: SubscriptionSet = new SubscriptionSet();
  private messageScroller: Scroller = new Scroller();
  private messageSeq: number = 0;
  /** 定时跟随的定时器；-1 表示未启动。回放、离开页面或断连时必须停。 */
  private pollTimer: number = -1;

  // ---- 详情浮层 ----
  @State private detailOpen: boolean = false;
  @State private detailTarget: DetailTarget | null = null;
  /** 视口高实测值：key 选择浮层按它减 dock 让位算封顶高度。 */
  @State private viewportH: number = 640;
  /** 当前库与连接键的镜像：由 Index 经 @Watch 驱动刷新与重建。 */
  @Prop @Watch('onDbChanged') private currentDb: number = 0;
  @Prop @Watch('onConnectionChanged') private connectionKey: string = '';
  /** 已应用的库/连接键：@Watch 拿不到 old 值，用它判重。 */
  private appliedDb: number = 0;
  private appliedConn: string = '';
  /** 换连接窗口期挡住在途推送，避免写进刚清空的新列表。 */
  private listening: boolean = true;
  /** 已为哪个连接键完成订阅恢复；防止 connected / connectionKey 双重触发重复订阅。 */
  private restoredForConn: string = '';
  /** 正在执行的恢复任务序号：丢弃在途旧任务的结果，避免换连接后旧恢复写回新列表。 */
  private restoreSeq: number = 0;
  /** 恢复任务进行中：挡住 connected / connectionKey 回调的重入。 */
  private restoring: boolean = false;

  private onRichMessage = (m: PubMessage): void => {
    if (!this.listening) {
      return;
    }
    // 追加到原始数组头部（时间倒序）。follow 暂停时消息仍进入列表，只是不移动视口。
    this.msgs = [m].concat(this.msgs);
    this.messageSeq += 1;
    if (shouldCountUnread(this.columns, this.channelPane, this.mode)) {
      this.unreadCount += 1;
    }
    if (this.follow) {
      this.messageScroller.scrollToIndex(0, false);
    }
  };

  private onState: SubStateListener = (state: string, detail: string): void => {
    this.subStatus = state + ' · ' + detail;
  };

  private async ensureSession(): Promise<void> {
    if (this.engineCangjie) {
      await this.ensureEngineSession();
      return;
    }
    if (this.session !== null && this.session.isActive()) {
      return;
    }
    this.session = new ExclusiveSession();
    const opts: ConnectionOptions = await this.optionsProvider();
    await this.session.openWorkbench(opts, this.onRichMessage, this.onState);
    this.subStatus = '订阅连接已建立';
  }

  /** 仓颉引擎订阅会话：一次创建、增量订阅/退订，消息经主线程回调推送。 */
  private async ensureEngineSession(): Promise<void> {
    if (this.cjSubId.length > 0) {
      return;
    }
    const opts: ConnectionOptions = await this.optionsProvider();
    const id: string = 'pubsub-' + this.connectionKey + '-' + Date.now().toString();
    const callback: (kind: string, channel: string, message: string) => void =
      (kind: string, channel: string, message: string): void =>
      this.onEngineMessage(kind, channel, message);
    const state: CangjieSessionState = opts.tls
      ? cjSubCreateTlsValue(id, opts.host, opts.port, opts.host, opts.caPem, opts.password, callback)
      : cjSubCreateValue(id, opts.host, opts.port, opts.password, callback);
    if (!state.ok) {
      throw new Error(state.errorCode + ': ' + state.errorMessage);
    }
    this.cjSubId = id;
    this.engineSubs = new SubscriptionSet();
    this.subStatus = '订阅连接已建立（仓颉引擎）';
  }

  private onEngineMessage(kind: string, channel: string, message: string): void {
    if (!this.listening) {
      return;
    }
    const stamp: string = formatClockMs(systemDateTime.getTime(), new Date().getTimezoneOffset());
    this.onRichMessage(new PubMessage(kind, channel, '', message, stamp));
  }

  private closeEngineSession(): void {
    if (this.cjSubId.length > 0) {
      cjSubCloseValue(this.cjSubId);
      this.cjSubId = '';
    }
    this.engineSubs = new SubscriptionSet();
  }

  /**
   * 订阅意图变更即落盘（按当前连接键）。写失败只记日志，不影响内存订阅继续工作。
   */
  private persistSubs(): void {
    if (this.connectionKey.length === 0) {
      return;
    }
    const context: common.UIAbilityContext = getContext(this) as common.UIAbilityContext;
    SubscriptionStore.save(context, this.connectionKey, this.subs)
      .catch((err: Error): void => {
        Logger.warn('订阅持久化写入失败：' + err.message, 'data');
      });
  }

  private async addSubscription(): Promise<void> {
    const name: string = this.subChannelInput.trim();
    if (name.length === 0) {
      this.subStatus = '请填写频道或模式';
      toastFail(this.subStatus);
      return;
    }
    this.busy = true;
    try {
      await this.ensureSession();
      let added: boolean = false;
      if (this.engineCangjie) {
        added = this.engineSubs.add(this.subKind, name);
        if (added) {
          const state: CangjieSessionState = cjSubSubscribeValue(this.cjSubId,
            this.subKind === SUB_PATTERN ? 'pattern' : 'exact', name);
          if (!state.ok) {
            this.engineSubs.remove(this.subKind, name);
            throw new Error(state.errorCode + ': ' + state.errorMessage);
          }
        }
        this.subs = this.engineSubs.all();
      } else {
        added = this.subKind === SUB_PATTERN
          ? await this.session!.addPattern(name)
          : await this.session!.addChannel(name);
        this.subs = this.session!.subscriptions();
      }
      this.subStatus = added ? '已订阅 ' + name : '已在订阅列表中';
      toastDone(this.subStatus);
      if (added) {
        this.persistSubs();
      }
      this.subChannelInput = '';
    } catch (err) {
      this.subStatus = '订阅失败：' + (err as Error).message;
      toastFail(this.subStatus);
    }
    this.busy = false;
  }

  private async removeSubscription(s: Subscription): Promise<void> {
    this.busy = true;
    try {
      if (this.engineCangjie && this.cjSubId.length > 0) {
        this.engineSubs.remove(s.kind, s.name);
        cjSubUnsubscribeValue(this.cjSubId, s.kind === SUB_PATTERN ? 'pattern' : 'exact', s.name);
        this.subs = this.engineSubs.all();
        this.persistSubs();
      } else if (this.session !== null) {
        if (s.kind === SUB_PATTERN) {
          await this.session.removePattern(s.name);
        } else {
          await this.session.removeChannel(s.name);
        }
        this.subs = this.session.subscriptions();
        this.persistSubs();
      }
      this.subStatus = '已退订 ' + s.name;
      toastDone(this.subStatus);
    } catch (err) {
      this.subStatus = '退订失败：' + (err as Error).message;
      toastFail(this.subStatus);
    }
    this.busy = false;
  }

  private async publish(): Promise<void> {
    const hint: string = validatePublish(this.pubChannel, this.pubPayload);
    if (hint.length > 0) {
      this.receipt = hint;
      toastFail(hint);
      return;
    }
    this.busy = true;
    try {
      const reply: string = await this.execute(
        ['PUBLISH', this.pubChannel.trim(), this.pubPayload]);
      const time: string = formatClockMs(
        systemDateTime.getTime(), new Date().getTimezoneOffset());
      const item: PublishReceipt = new PublishReceipt(
        this.pubChannel.trim(), this.pubPayload, parseInt(reply, 10) || 0, time);
      this.receipt = item.detail();
      toastDone(this.receipt);
      this.recentPublishes = rememberPublish(this.recentPublishes, item, 5);
      this.pubPayload = '';
    } catch (err) {
      this.receipt = '发布失败：' + (err as Error).message;
      toastFail(this.receipt);
    }
    this.busy = false;
  }

  private visibleMessages(): PubMessage[] {
    return filterMessages(this.msgs, this.filterChannel, this.filterKeyword);
  }

  private openMessage(m: PubMessage): void {
    // 按原始数组下标定位：过滤状态下打开也能对上原消息，不用过滤视图的下标。
    const index: number = this.msgs.indexOf(m);
    this.detailTarget = DetailTarget.forMessage(m, index);
    this.detailOpen = true;
  }

  /** 切到「消息」分段：用户已查看，未读清零。 */
  private openMessages(): void {
    this.channelPane = CHANNEL_PANE_MESSAGES;
    this.unreadCount = 0;
  }

  private clearMessages(): void {
    // 只清展示列表，不销毁订阅与连接；消息丢弃，未读同时归零。
    this.msgs = [];
    this.unreadCount = 0;
    toastDone('已清空消息');
  }

  private resumeFollow(): void {
    this.follow = true;
    this.messageScroller.scrollToIndex(0, false);
  }

  // ---------------------------------------------------------------- Stream

  /** XREVRANGE 回复 → entry 数组；RESP2 字段对与 RESP3 map 都由 RespRead 摊平。 */
  private parseEntries(reply: RespValue): StreamEntry[] {
    const rows: RespValue[] = itemsOf(reply);
    const result: StreamEntry[] = [];
    for (const row of rows) {
      const pair: RespValue[] = itemsOf(row);
      if (pair.length < 2) {
        continue;
      }
      const id: string = textOf(pair[0]);
      const fieldVals: RespValue[] = itemsOf(pair[1]);
      const fields: string[][] = [];
      for (let i: number = 0; i + 1 < fieldVals.length; i += 2) {
        fields.push([textOf(fieldVals[i]), textOf(fieldVals[i + 1])]);
      }
      result.push(new StreamEntry(id, fields));
    }
    return result;
  }

  /**
   * XREADGROUP 在 RESP2 返回 `[[key, [[id, fields]...]]]`，RESP3 返回 map。
   * 统一摊平成 `[key, entries]` 对，避免 RESP3 下静默读成零条。
   */
  private streamReadPairs(reply: RespValue): RespValue[][] {
    const flat: RespValue[] = reply instanceof RespMap ? mapEntriesOf(reply) : itemsOf(reply);
    return pairsOf(flat);
  }

  /** XINFO GROUPS 的一行可能是 RESP2 扁平数组，也可能是 RESP3 map。 */
  private groupPairs(row: RespValue): string[][] {
    const flat: RespValue[] = row instanceof RespMap ? mapEntriesOf(row) : itemsOf(row);
    const raw: RespValue[][] = pairsOf(flat);
    const pairs: string[][] = [];
    for (const pair of raw) {
      if (pair.length > 1) {
        pairs.push([textOf(pair[0]), textOf(pair[1])]);
      }
    }
    return pairs;
  }

  /** key 列表与顶部时间线共用同一份已加载 entry 计数。 */
  private syncKeyInfo(name: string, count: number, groups: number): void {
    this.streamKeys = this.streamKeys.map((info: StreamKeyInfo): StreamKeyInfo => {
      if (info.name !== name) {
        return info;
      }
      return new StreamKeyInfo(info.name, count, groups);
    });
  }

  /** 扫描当前库的 stream key，并补 XLEN / XINFO GROUPS 摘要。 */
  private async loadStreamKeys(): Promise<void> {
    this.busy = true;
    try {
      const scan: RespValue = await this.executeRaw(['SCAN', '0', 'COUNT', '200']);
      const parts: RespValue[] = itemsOf(scan);
      const names: RespValue[] = parts.length > 1 ? itemsOf(parts[1]) : [];
      const keys: string[] = [];
      for (const cell of names) {
        const name: string = textOf(cell);
        if (name.length === 0) {
          continue;
        }
        const type: RespValue = await this.executeRaw(['TYPE', name]);
        if (textOf(type) === 'stream') {
          keys.push(name);
        }
      }
      const infos: StreamKeyInfo[] = [];
      for (const name of keys) {
        const lenReply: RespValue = await this.executeRaw(['XLEN', name]);
        const groupReply: RespValue = await this.executeRaw(['XINFO', 'GROUPS', name]);
        const groupRows: RespValue[] = isError(groupReply) ? [] : itemsOf(groupReply);
        infos.push(new StreamKeyInfo(name, isError(lenReply) ? 0 : intOf(lenReply), groupRows.length));
      }
      this.streamKeys = infos;
      this.streamStatus = '发现 ' + infos.length.toString() + ' 个 stream key';
      if (this.currentKey.length === 0 && infos.length > 0) {
        await this.loadStream(infos[0].name);
      }
    } catch (err) {
      this.streamStatus = '读取 stream key 失败：' + (err as Error).message;
    }
    this.busy = false;
  }

  /** 进入 Stream 模式时拉一次 key 列表；已进过就只刷新。 */
  private enterStreamMode(): void {
    this.mode = MODE_STREAM;
    this.loadStreamKeys();
    this.startPolling();
  }

  // ---- 定时跟随 ----
  /**
   * 实时跟随用定时轮询而不是手动点一下重载。只补最新条目，不覆盖历史回放
   * 已加载的条目；busy 时跳过本轮，避免和 XADD/XACK/手动读取抢主会话。
   */
  private startPolling(): void {
    if (this.pollTimer >= 0) {
      return;
    }
    this.pollTimer = setInterval((): void => {
      if (this.mode !== MODE_STREAM || !this.streamLive || this.busy ||
        this.currentKey.length === 0) {
        return;
      }
      this.pollNewEntries();
    }, STREAM_POLL_MS);
  }

  private stopPolling(): void {
    if (this.pollTimer >= 0) {
      clearInterval(this.pollTimer);
      this.pollTimer = -1;
    }
  }

  /** 单轮轮询：只取最新一页并按 ID 合并，不动消费组/pending 状态。 */
  private async pollNewEntries(): Promise<void> {
    this.busy = true;
    try {
      const reply: RespValue = await this.executeRaw(
        ['XREVRANGE', this.currentKey, '+', '-', 'COUNT', '100']);
      if (isError(reply)) {
        return;
      }
      const incoming: StreamEntry[] = this.parseEntries(reply);
      const merged: StreamEntry[] = mergeNewEntries(this.entries, incoming);
      if (merged.length > this.entries.length) {
        this.entries = merged;
        this.syncKeyInfo(this.currentKey, countEntries(merged), this.groups.length);
      }
    } catch (err) {
      // 轮询失败不打断界面：保留上一次成功的数据，下一轮再试。
    } finally {
      this.busy = false;
    }
  }

  /** 实时/回放切换：开启即启动轮询并补一次，关闭立即停表。 */
  private toggleStreamLive(): void {
    this.streamLive = !this.streamLive;
    if (this.streamLive) {
      if (this.currentKey.length > 0) {
        this.loadStream(this.currentKey);
      }
      this.startPolling();
    } else {
      this.stopPolling();
      this.streamStatus = '已暂停跟随 · 可加载更早条目';
    }
  }

  /** 加载选中 stream：XREVRANGE 倒序时间线 + XINFO GROUPS 消费组。 */
  private async loadStream(key: string): Promise<void> {
    const name: string = key.trim();
    if (name.length === 0) {
      this.streamStatus = '请填写 stream key';
      return;
    }
    this.busy = true;
    try {
      const range: RespValue = await this.executeRaw(['XREVRANGE', name, '+', '-', 'COUNT', '100']);
      if (isError(range)) {
        this.streamStatus = '读取失败：' + errorText(range);
        this.busy = false;
        return;
      }
      const loaded: StreamEntry[] = this.parseEntries(range);

      const groupReply: RespValue = await this.executeRaw(['XINFO', 'GROUPS', name]);
      const groupRows: RespValue[] = isError(groupReply) ? [] : itemsOf(groupReply);
      const groups: ConsumerGroup[] = [];
      for (const gRow of groupRows) {
        groups.push(groupFromPairs(this.groupPairs(gRow)));
      }
      this.entries = loaded;
      this.groups = groups;
      this.currentKey = name;
      this.xaddKey = name;
      this.syncKeyInfo(name, countEntries(loaded), groups.length);
      const stillSelected: boolean = groups.some(
        (g: ConsumerGroup): boolean => g.name === this.selectedGroup);
      this.selectedGroup = stillSelected
        ? this.selectedGroup
        : (groups.length > 0 ? groups[0].name : '');
      if (this.selectedGroup.length === 0) {
        this.pending = [];
      }
      this.streamStatus = '已加载 ' + countEntries(loaded) + ' 条 · ' +
        groups.length.toString() + ' 个消费组';
    } catch (err) {
      this.streamStatus = '读取失败：' + (err as Error).message;
    }
    this.busy = false;
  }

  /** 历史回放：从最后一条 entry ID 往前再取一页，已展示条目不丢。 */
  private async loadOlder(): Promise<void> {
    if (this.currentKey.length === 0 || this.entries.length === 0) {
      return;
    }
    const lastId: string = this.entries[this.entries.length - 1].id;
    this.busy = true;
    try {
      const reply: RespValue = await this.executeRaw(
        ['XREVRANGE', this.currentKey, '(' + lastId, '-', 'COUNT', '100']);
      if (isError(reply)) {
        this.streamStatus = '回放失败：' + errorText(reply);
      } else {
        const older: StreamEntry[] = this.parseEntries(reply);
        this.entries = this.entries.concat(older);
        this.streamStatus = older.length > 0
          ? '已回放 ' + older.length.toString() + ' 条更早条目'
          : '没有更早条目';
      }
    } catch (err) {
      this.streamStatus = '回放失败：' + (err as Error).message;
    }
    this.busy = false;
  }

  /** XADD 弹层提交：key + 多对字段，用服务端生成 ID。 */
  private async xadd(key: string, fields: string[][]): Promise<void> {
    const hint: string = validateXadd(key, fields);
    if (hint.length > 0) {
      this.streamStatus = hint;
      toastFail(hint);
      return;
    }
    this.busy = true;
    try {
      const reply: RespValue = await this.executeRaw(xaddCommand(key.trim(), fields));
      if (isError(reply)) {
        this.streamStatus = '追加失败：' + errorText(reply);
        toastFail(this.streamStatus);
      } else {
        const newId: string = textOf(reply);
        this.xaddKey = key;
        this.xaddSheetOpen = false;
        await this.loadStream(key.trim());
        this.streamStatus = '已追加 ' + newId + ' · ' + fields.length.toString() +
          ' 对字段';
        toastDone(this.streamStatus);
      }
    } catch (err) {
      this.streamStatus = '追加失败：' + (err as Error).message;
      toastFail(this.streamStatus);
    }
    this.busy = false;
  }

  /** 打开追加弹层：把当前选中的 key 预填进去。 */
  private openXaddSheet(): void {
    this.xaddSheetOpen = true;
  }

  /** 读取某消费组的 pending 列表：ID、消费者、空闲时长与投递次数。 */
  private async loadPending(group: ConsumerGroup): Promise<void> {
    this.selectedGroup = group.name;
    try {
      const reply: RespValue = await this.executeRaw(
        ['XPENDING', this.currentKey, group.name, '-', '+', '10']);
      if (isError(reply)) {
        this.streamStatus = '读取 pending 失败：' + errorText(reply);
        return;
      }
      const rows: RespValue[] = itemsOf(reply);
      const pending: PendingEntry[] = [];
      for (const row of rows) {
        const cells: RespValue[] = itemsOf(row);
        if (cells.length >= 4) {
          pending.push(new PendingEntry(textOf(cells[0]), textOf(cells[1]),
            intOf(cells[2]), intOf(cells[3])));
        } else if (cells.length > 0) {
          pending.push(new PendingEntry(textOf(cells[0]), '', -1, 0));
        }
      }
      this.pending = pending;
    } catch (err) {
      this.streamStatus = '读取 pending 失败：' + (err as Error).message;
    }
  }

  /** XACK：确认后从 pending 移除并减计数。 */
  private async xack(id: string): Promise<void> {
    const group: ConsumerGroup | undefined = this.groups.find(
      (g: ConsumerGroup) => g.name === this.selectedGroup);
    if (group === undefined) {
      return;
    }
    this.busy = true;
    try {
      const reply: RespValue = await this.executeRaw(
        xackCommand(this.currentKey, group.name, id));
      if (isError(reply)) {
        this.streamStatus = '确认失败：' + errorText(reply);
        toastFail(this.streamStatus);
      } else if (ackPending(this.pending, group, id)) {
        // ackPending 改的是对象字段；浅拷贝数组不会让 ArkUI 重渲染嵌套字段，
        // 必须把该消费组换成新对象，再把数组整体替换一次。
        const groupIndex: number = this.groups.findIndex(
          (item: ConsumerGroup) => item.name === group.name);
        if (groupIndex >= 0) {
          this.groups[groupIndex] = new ConsumerGroup(
            group.name, group.consumers, group.pending, group.lag);
        }
        this.pending = this.pending.slice();
        this.groups = this.groups.slice();
        this.streamStatus = '已确认 ' + id;
        toastDone(this.streamStatus);
      }
    } catch (err) {
      this.streamStatus = '确认失败：' + (err as Error).message;
      toastFail(this.streamStatus);
    }
    this.busy = false;
  }

  // ---- 消费侧 ----

  /** 创建消费组：从 0 开始读，key 不存在时 MKSTREAM 顺带建。 */
  private async createGroup(): Promise<void> {
    const name: string = this.newGroup.trim();
    if (name.length === 0) {
      this.consumeStatus = '请填写消费组名';
      toastFail(this.consumeStatus);
      return;
    }
    if (this.currentKey.length === 0) {
      this.consumeStatus = '请先读取一个 stream key';
      toastFail(this.consumeStatus);
      return;
    }
    this.busy = true;
    try {
      const reply: RespValue = await this.executeRaw(
        xgroupCreateCommand(this.currentKey, name));
      if (isError(reply)) {
        this.consumeStatus = '创建失败：' + errorText(reply);
        toastFail(this.consumeStatus);
      } else {
        this.newGroup = '';
        this.consumeStatus = '已创建消费组 ' + name;
        toastDone(this.consumeStatus);
        this.selectedGroup = name;
        await this.loadStream(this.currentKey);
      }
    } catch (err) {
      this.consumeStatus = '创建失败：' + (err as Error).message;
      toastFail(this.consumeStatus);
    }
    this.busy = false;
  }

  /** 删除消费组：确认后刷新时间线与消费组卡。 */
  private async destroyGroup(g: ConsumerGroup): Promise<void> {
    this.busy = true;
    try {
      const reply: RespValue = await this.executeRaw(
        xgroupDestroyCommand(this.currentKey, g.name));
      if (isError(reply)) {
        this.consumeStatus = '删除失败：' + errorText(reply);
        toastFail(this.consumeStatus);
      } else {
        this.consumeStatus = '已删除消费组 ' + g.name;
        toastDone(this.consumeStatus);
        this.pending = [];
        this.selectedGroup = '';
        await this.loadStream(this.currentKey);
      }
    } catch (err) {
      this.consumeStatus = '删除失败：' + (err as Error).message;
      toastFail(this.consumeStatus);
    }
    this.busy = false;
  }

  /**
   * 以消费者身份读消息：XREADGROUP 返回 [[key, [[id, fields]...]]]。
   * `>` 读从未投递的新消息，会自动进入该消费者的 pending；`0` 读自己已读未确认的。
   */
  private async consume(newMessages: boolean): Promise<void> {
    const hint: string = validateConsumerName(this.consumerName);
    if (hint.length > 0) {
      this.consumeStatus = hint;
      return;
    }
    if (this.currentKey.length === 0 || this.selectedGroup.length === 0) {
      this.consumeStatus = '请先选择 stream key 与消费组';
      return;
    }
    this.busy = true;
    try {
      const reply: RespValue = await this.executeRaw(
        xreadGroupCommand(this.currentKey, this.selectedGroup,
          this.consumerName.trim(), 0, newMessages));
      if (isError(reply)) {
        this.consumeStatus = '读取失败：' + errorText(reply);
      } else {
        const streams: RespValue[][] = this.streamReadPairs(reply);
        let read: StreamEntry[] = [];
        for (const pair of streams) {
          if (pair.length > 1) {
            read = read.concat(this.parseEntries(pair[1]));
          }
        }
        if (read.length > 0) {
          this.entries = mergeNewEntries(this.entries, read);
          this.syncKeyInfo(this.currentKey, countEntries(this.entries), this.groups.length);
        }
        this.consumeStatus = read.length > 0
          ? '已读取 ' + read.length.toString() + ' 条' + (newMessages ? '新消息' : '自身 pending')
          : '没有可读取的消息';
        await this.loadPendingSummary();
      }
    } catch (err) {
      this.consumeStatus = '读取失败：' + (err as Error).message;
    }
    this.busy = false;
  }

  /** 只读地刷新当前消费组的 pending 计数，不改动列表选中项。 */
  private async loadPendingSummary(): Promise<void> {
    const groupReply: RespValue = await this.executeRaw(['XINFO', 'GROUPS', this.currentKey]);
    if (isError(groupReply)) {
      return;
    }
    const rows: RespValue[] = itemsOf(groupReply);
    const groups: ConsumerGroup[] = [];
    for (const gRow of rows) {
      groups.push(groupFromPairs(this.groupPairs(gRow)));
    }
    this.groups = groups;
  }

  /** XCLAIM：把超时 pending 认领到当前消费者名下。 */
  private async claim(p: PendingEntry): Promise<void> {
    const hint: string = validateConsumerName(this.consumerName);
    if (hint.length > 0) {
      this.consumeStatus = hint;
      toastFail(hint);
      return;
    }
    if (this.selectedGroup.length === 0) {
      this.consumeStatus = '请先选择消费组';
      toastFail(this.consumeStatus);
      return;
    }
    this.busy = true;
    try {
      const reply: RespValue = await this.executeRaw(
        xclaimCommand(this.currentKey, this.selectedGroup,
          this.consumerName.trim(), 10000, [p.id]));
      if (isError(reply)) {
        this.consumeStatus = '认领失败：' + errorText(reply);
        toastFail(this.consumeStatus);
      } else if (claimPending(this.pending, p.id, this.consumerName.trim())) {
        this.pending = this.pending.slice();
        this.consumeStatus = '已认领 ' + p.id + ' → ' + this.consumerName.trim();
        toastDone(this.consumeStatus);
      } else {
        this.consumeStatus = '认领完成，条目已不在 pending 列表';
        toastDone(this.consumeStatus);
      }
    } catch (err) {
      this.consumeStatus = '认领失败：' + (err as Error).message;
      toastFail(this.consumeStatus);
    }
    this.busy = false;
  }

  private openEntry(e: StreamEntry): void {
    this.detailTarget = DetailTarget.forEntry(e.id, this.currentKey, e.fields);
    this.detailOpen = true;
  }

  aboutToAppear(): void {
    this.measureViewport();
    // 记住初值：@Watch 拿不到 old 值，首次构造不触发重置
    this.appliedDb = this.currentDb;
    this.appliedConn = this.connectionKey;
    // 连接可能已就绪（从连接页进工作台），此时立即恢复订阅；
    // 未就绪则等 onConnectedChanged 在连接建立后触发。
    this.maybeRestore();
  }

  /** 主连接就绪回调：连接从 false 变 true 时尝试恢复订阅。 */
  private onEngineChanged(): void {
    this.restoreSeq += 1;
    this.restoring = false;
    this.restoredForConn = '';
    this.closeEngineSession();
    if (this.session !== null) {
      this.session.close();
      this.session = null;
    }
    this.subs = [];
    this.maybeRestore();
  }

  private onConnectedChanged(): void {
    if (this.connected) {
      this.maybeRestore();
    }
  }

  /**
   * 恢复订阅的统一入口，由 aboutToAppear 与 onConnectedChanged 共用。
   * 三个前提缺一不可：已连接、有连接键、该键尚未恢复。restoredForConn 保证
   * 两个入口都触发时也只实际恢复一次。
   */
  private maybeRestore(): void {
    if (!this.connected || this.connectionKey.length === 0) {
      return;
    }
    if (this.restoredForConn === this.connectionKey || this.restoring) {
      return;
    }
    this.restoreSubscriptions();
  }

  /**
   * 按当前连接键读取持久化订阅意图，重建会话并逐条重发订阅命令。
   * 顺序固定：读意图 → 建会话 → 批量订阅 → 刷新列表 → 置状态。
   * 恢复期间 listening=false 挡住在途推送；restoreSeq 让换连接前的在途任务作废。
   */
  private async restoreSubscriptions(): Promise<void> {
    const key: string = this.connectionKey;
    const seq: number = ++this.restoreSeq;
    this.restoring = true;
    const context: common.UIAbilityContext = getContext(this) as common.UIAbilityContext;
    try {
      const saved: Subscription[] = await SubscriptionStore.load(context, key);
      if (seq !== this.restoreSeq) {
        return;
      }
      // 空订阅也标记已恢复：避免每次连接变化都重复走一遍空恢复
      if (saved.length === 0) {
        this.restoredForConn = key;
        this.subs = [];
        return;
      }
      this.listening = false;
      this.subStatus = '正在恢复订阅…';
      await this.ensureSession();
      for (let i: number = 0; i < saved.length; i++) {
        const s: Subscription = saved[i];
        if (this.engineCangjie) {
          if (this.engineSubs.add(s.kind, s.name)) {
            const state: CangjieSessionState = cjSubSubscribeValue(this.cjSubId,
              s.kind === SUB_PATTERN ? 'pattern' : 'exact', s.name);
            if (!state.ok) {
              throw new Error(state.errorCode + ': ' + state.errorMessage);
            }
          }
        } else if (s.kind === SUB_PATTERN) {
          await this.session!.addPattern(s.name);
        } else {
          await this.session!.addChannel(s.name);
        }
      }
      if (seq !== this.restoreSeq) {
        // 期间换了连接：本次结果作废，交给新连接的恢复任务收尾
        return;
      }
      this.subs = this.engineCangjie ? this.engineSubs.all() : this.session!.subscriptions();
      this.restoredForConn = key;
      this.subStatus = '已恢复 ' + saved.length.toString() + ' 条订阅';
    } catch (err) {
      if (seq !== this.restoreSeq) {
        return;
      }
      // 失败不置 restoredForConn、不清持久化集合，下次连接就绪或再进入可重试
      this.subStatus = '订阅恢复失败：' + (err as Error).message;
      Logger.warn('订阅恢复失败：' + (err as Error).message, 'conn');
    } finally {
      if (seq === this.restoreSeq) {
        this.listening = true;
        this.restoring = false;
      }
    }
  }

  /** 实测根容器高度，与 PubSubDetail / ModalCard 同源。 */
  private measureViewport(): void {
    try {
      const root: componentUtils.ComponentInfo = componentUtils.getRectangleById('app-root');
      const measured: number = px2vp(root.size.height as number);
      if (measured > 0) {
        this.viewportH = measured;
      }
    } catch (_) {
      // 根容器尚未进树时保留默认值
    }
  }

  /** key 选择浮层的卡片高度上限。 */
  private drawerMaxH(): number {
    return capDrawerHeight(this.viewportH, this.bottomInset);
  }

  /**
   * 切库回调：只重扫 Stream，不碰频道消息与未读。
   * Pub/Sub 是实例级语义，切库不影响消息路由，订阅会话保持不动。
   */
  private onDbChanged(): void {
    if (!shouldRescanStream(this.appliedDb, this.currentDb)) {
      return;
    }
    this.appliedDb = this.currentDb;
    this.stopPolling();
    this.detailOpen = false;
    this.detailTarget = null;
    this.streamKeys = [];
    this.entries = [];
    this.groups = [];
    this.pending = [];
    this.currentKey = '';
    this.selectedGroup = '';
    if (this.mode === MODE_STREAM) {
      this.loadStreamKeys();
      this.startPolling();
    }
  }

  /**
   * 换连接回调：停轮询 → 摘监听器 → 关旧会话 → 清数据 → 重建。
   * 顺序固定，避免旧会话在途推送写进已清空的新列表。
   */
  private onConnectionChanged(): void {
    if (!shouldRebuildSession(this.appliedConn, this.connectionKey)) {
      // 首次构造时 appliedConn 为空：Index 的 connectionKey 晚于 aboutToAppear 到达，
      // 这时不该重建会话，但要把键记住并触发一次订阅恢复，否则首次进入永远不恢复。
      if (this.appliedConn.length === 0 && this.connectionKey.length > 0) {
        this.appliedConn = this.connectionKey;
        this.maybeRestore();
      }
      return;
    }
    this.appliedConn = this.connectionKey;
    // 作废在途恢复任务，并允许对新连接键重新触发恢复
    this.restoreSeq += 1;
    this.restoring = false;
    this.restoredForConn = '';
    this.stopPolling();
    this.listening = false;
    this.closeEngineSession();
    if (this.session !== null) {
      this.session.close();
      this.session = null;
    }
    this.msgs = [];
    this.subs = [];
    this.unreadCount = 0;
    this.streamKeys = [];
    this.entries = [];
    this.groups = [];
    this.pending = [];
    this.currentKey = '';
    this.selectedGroup = '';
    this.detailOpen = false;
    this.detailTarget = null;
    this.subStatus = '未连接订阅';
    this.listening = true;
    if (this.connected) {
      // 用新连接键读取持久化意图并恢复；没有持久化订阅时不建订阅会话
      this.maybeRestore();
      if (this.mode === MODE_STREAM) {
        this.loadStreamKeys();
        this.startPolling();
      }
    }
  }

  aboutToDisappear(): void {
    this.stopPolling();
    this.closeEngineSession();
    if (this.session !== null) {
      this.session.close();
      this.session = null;
    }
  }

  build() {
    Stack({ alignContent: Alignment.Bottom }) {
      Column() {
        // 模式切换条：频道 / Stream。选中态是方形 surface step + 发丝描边，
        // 与其他界面的分段控件同一套语言，不用发光胶囊。
        Row() {
          Text('频道')
            .fontSize(scaledFont(12, this.fontScale))
            .fontColor(this.mode === MODE_CHANNEL ? $r('app.color.text_primary') : $r('app.color.text_secondary'))
            .padding({ left: 16, right: 16, top: 4, bottom: 4 })
            .borderRadius(RADIUS_CONTROL)
            .backgroundColor(this.mode === MODE_CHANNEL ? $r('app.color.bg_surface') : Color.Transparent)
            .border({ width: this.mode === MODE_CHANNEL ? 1 : 0,
              color: $r('app.color.border_default') })
            .onClick(() => {
              this.mode = MODE_CHANNEL;
              this.stopPolling();
            })
          Text('Stream')
            .fontSize(scaledFont(12, this.fontScale))
            .fontColor(this.mode === MODE_STREAM ? $r('app.color.text_primary') : $r('app.color.text_secondary'))
            .padding({ left: 16, right: 16, top: 4, bottom: 4 })
            .borderRadius(RADIUS_CONTROL)
            .backgroundColor(this.mode === MODE_STREAM ? $r('app.color.bg_surface') : Color.Transparent)
            .border({ width: this.mode === MODE_STREAM ? 1 : 0,
              color: $r('app.color.border_default') })
            .margin({ left: 4 })
            .onClick(() => this.enterStreamMode())
        }
        .width('100%')
        .padding({ left: 12, right: 12, top: 8, bottom: 8 })
        .backgroundColor($r('app.color.bg_surface_tertiary'))

        if (this.mode === MODE_CHANNEL) {
          this.channelMode()
        } else {
          this.streamMode()
        }
      }
      .width('100%')
      .height('100%')
      .backgroundColor($r('app.color.bg_page'))

      // 全文详情浮层：挂在工作台最外层，不受分栏裁切
      // key 总览浮层：挂在工作台最外层，不与分栏共用裁切
      PubSubDetail({
        target: this.detailTarget,
        open: $detailOpen,
        columns: this.columns,
        bottomInset: this.bottomInset
      })
      // build 直接读取开合状态，保证 keyPickerOpen 变化时整棵浮层重建
      if (this.keyPickerOpen) {
        this.keyPickerOverlay()
      }
      // XADD 追加弹层：三端统一的多对字段表单，包在最外层不受分栏裁切
      XaddSheet({
        open: $xaddSheetOpen,
        keyText: $xaddKey,
        onSubmit: (key: string, fields: string[][]): void => {
          this.xadd(key, fields);
        }
      })
    }
    .width('100%')
    .height('100%')
  }

  @Builder
  channelMode() {
    if (this.columns === 3) {
      Row() {
        this.subscriptionColumn('24%')
        this.messageColumn('46%')
        this.publishPanel()
      }
      .width('100%')
      .layoutWeight(1)
    } else if (this.columns === 2) {
      Row() {
        this.subscriptionColumn('38%')
        Column() {
          Row() {
            Text(unreadTabLabel(this.unreadCount))
              .fontSize(scaledFont(11, this.fontScale))
              .fontColor(this.channelPane === 'published'
                ? $r('app.color.text_secondary') : $r('app.color.accent'))
              .onClick(() => this.openMessages())
            Text('已发布 (' + this.recentPublishes.length + ')')
              .fontSize(scaledFont(11, this.fontScale))
              .fontColor(this.channelPane === 'published'
                ? $r('app.color.accent') : $r('app.color.text_secondary'))
              .margin({ left: 16 })
              .onClick(() => this.channelPane = 'published')
          }
          .width('100%')
          .padding({ left: 12, top: 6, bottom: 6 })
          if (this.channelPane === 'published') {
            Column() {
              this.publishedColumn('100%')
            }
            .layoutWeight(1)
          } else {
            Column() {
              this.messageColumn('100%')
            }
            .layoutWeight(1)
          }
          this.compactPublishBar()
        }
        .width('62%')
        .height('100%')
      }
      .width('100%')
      .layoutWeight(1)
    } else {
      Column() {
        Row() {
          Text('订阅')
            .fontSize(scaledFont(11, this.fontScale))
            .fontColor(this.channelPane === 'subs' ? $r('app.color.accent') : $r('app.color.text_secondary'))
            .padding({ left: 10, right: 10, top: 5, bottom: 5 })
            .onClick(() => this.channelPane = 'subs')
          Text(unreadTabLabel(this.unreadCount))
            .fontSize(scaledFont(11, this.fontScale))
            .fontColor(this.channelPane === 'messages' ? $r('app.color.accent') : $r('app.color.text_secondary'))
            .padding({ left: 10, right: 10, top: 5, bottom: 5 })
            .onClick(() => this.openMessages())
          Text('已发布 (' + this.recentPublishes.length + ')')
            .fontSize(scaledFont(11, this.fontScale))
            .fontColor(this.channelPane === 'published' ? $r('app.color.accent') : $r('app.color.text_secondary'))
            .padding({ left: 10, right: 10, top: 5, bottom: 5 })
            .onClick(() => this.channelPane = 'published')
        }
        .width('100%')
        .padding({ left: 12, top: 6, bottom: 6 })

        if (this.channelPane === 'subs') {
          Column() {
            this.subscriptionColumn('100%')
          }
          .layoutWeight(1)
        } else if (this.channelPane === 'published') {
          Column() {
            this.publishedColumn('100%')
          }
          .layoutWeight(1)
        } else {
          Column() {
            this.messageColumn('100%')
          }
          .layoutWeight(1)
        }
        this.compactPublishBar()
      }
      .width('100%')
      .layoutWeight(1)
    }
  }

  @Builder
  subscriptionColumn(width: string) {
    Column() {
      Text('订阅 (' + this.subs.length + ')')
        .fontSize(scaledFont(12, this.fontScale))
        .fontColor($r('app.color.text_secondary'))
        .width('100%')
        .padding({ left: 12, top: 10, bottom: 6 })

      Row() {
        Text(this.subKind === SUB_EXACT ? '精确' : '模式')
          .fontSize(scaledFont(11, this.fontScale))
          .fontColor($r('app.color.accent'))
          .padding({ left: 8, right: 8, top: 4, bottom: 4 })
          .backgroundColor($r('app.color.bg_code'))
          .borderRadius(RADIUS_CONTROL)
          .border({ width: 1, color: $r('app.color.accent_border') })
          .onClick(() => {
            this.subKind = this.subKind === SUB_EXACT ? SUB_PATTERN : SUB_EXACT;
          })
        Column() {
          FloatingInput({
            value: $subChannelInput,
            label: this.subKind === SUB_EXACT ? '频道名' : '模式 sensor:*'
          })
        }
        .layoutWeight(1)
        .margin({ left: 8 })
        Text('+')
          .fontSize(scaledFont(16, this.fontScale))
          .fontColor($r('app.color.accent'))
          .padding({ left: 8 })
          .onClick(() => this.addSubscription())
      }
      .width('100%')
      .padding({ left: 12, right: 12, bottom: 8 })
      // 浮动标签上移会越过输入框顶边，留 4vp 防止被父容器裁掉
      .margin({ top: 4 })

      Text(this.subStatus)
        .fontSize(scaledFont(10, this.fontScale))
        .fontColor($r('app.color.text_secondary'))
        .width('100%')
        .padding({ left: 12, right: 12, bottom: 6 })
        .maxLines(2)

      List() {
        ForEach(this.subs, (s: Subscription) => {
          ListItem() {
            Row() {
              Column() {
                Text(s.name)
                  .fontSize(scaledFont(12, this.fontScale))
                  .fontColor($r('app.color.text_primary'))
                Text(s.kind === SUB_PATTERN ? '模式订阅' : '精确频道')
                  .fontSize(scaledFont(10, this.fontScale))
                  .fontColor($r('app.color.text_tertiary'))
              }
              .layoutWeight(1)
              .alignItems(HorizontalAlign.Start)
              Text('✕')
                .fontSize(scaledFont(12, this.fontScale))
                .fontColor($r('app.color.text_tertiary'))
                .padding(8)
                .onClick(() => this.removeSubscription(s))
            }
            .width('100%')
            .padding({ left: 12, right: 8, top: 8, bottom: 8 })
          }
        }, (s: Subscription) => s.key())
      }
      .width('100%')
      .layoutWeight(1)
    }
    .width(width)
    .height('100%')
    .backgroundColor($r('app.color.bg_surface'))
    .border({ width: { right: 1 }, color: $r('app.color.border_default') })
  }

  @Builder
  messageColumn(width: string) {
    Column() {
      Row() {
        Text('消息流 (' + this.visibleMessages().length + ')')
          .fontSize(scaledFont(12, this.fontScale))
          .fontColor($r('app.color.text_secondary'))
          .layoutWeight(1)
        Text(this.follow ? '跟随中' : '已暂停')
          .fontSize(scaledFont(11, this.fontScale))
          .fontColor(this.follow ? $r('app.color.success') : $r('app.color.warn'))
          .onClick(() => {
            if (this.follow) {
              this.follow = false;
            } else {
              this.resumeFollow();
            }
          })
        Text('清空')
          .fontSize(scaledFont(11, this.fontScale))
          .fontColor($r('app.color.text_secondary'))
          .margin({ left: 12 })
          .onClick(() => this.clearMessages())
      }
      .width('100%')
      .padding({ left: 12, right: 12, top: 10, bottom: 6 })

      Row() {
        Column() {
          FloatingInput({ value: $filterChannel, label: '频道过滤' })
        }
        .layoutWeight(1)
        Column() {
          FloatingInput({ value: $filterKeyword, label: '内容过滤' })
        }
        .layoutWeight(1)
        .margin({ left: 8 })
      }
      .width('100%')
      .padding({ left: 12, right: 12, bottom: 8 })
      .margin({ top: 4 })

      List({ scroller: this.messageScroller }) {
        ForEach(this.visibleMessages(), (m: PubMessage) => {
          ListItem() {
            Column() {
              Row() {
                Text(m.time)
                  .fontSize(scaledFont(10, this.fontScale))
                  .fontFamily('monospace')
                  .fontColor($r('app.color.text_tertiary'))
                Text(m.displayChannel())
                  .fontSize(scaledFont(11, this.fontScale))
                  .fontColor($r('app.color.accent'))
                  .margin({ left: 8 })
                if (m.isPatternHit()) {
                  Text('模式')
                    .fontSize(scaledFont(9, this.fontScale))
                    .fontColor($r('app.color.type_hash'))
                    .margin({ left: 6 })
                }
              }
              Stack({ alignContent: Alignment.BottomEnd }) {
                Text(m.payload)
                  .fontSize(scaledFont(12, this.fontScale))
                  .fontFamily('monospace')
                  .fontColor($r('app.color.text_primary'))
                  .maxLines(3)
                  .textOverflow({ overflow: TextOverflow.Ellipsis })
                  .width('100%')
                  .onClick(() => this.openMessage(m))
                if (m.payload.length > 120) {
                  Text('展开')
                    .fontSize(scaledFont(10, this.fontScale))
                    .fontColor($r('app.color.accent'))
                    .backgroundColor($r('app.color.bg_surface'))
                    .padding({ left: 6, right: 2, top: 2, bottom: 2 })
                    .onClick(() => this.openMessage(m))
                }
              }
              .width('100%')
            }
            .width('100%')
            .alignItems(HorizontalAlign.Start)
            .padding({ left: 12, right: 12, top: 8, bottom: 8 })
            .border({ width: { bottom: 1 }, color: $r('app.color.border_default') })
          }
        }, (m: PubMessage) => m.time + m.channel + this.messageSeq)
      }
      .width('100%')
      .layoutWeight(1)
    }
    .width(width)
    .height('100%')
  }

  @Builder
  publishedColumn(width: string) {
    Column() {
      Text('近期发布')
        .fontSize(scaledFont(12, this.fontScale))
        .fontColor($r('app.color.text_secondary'))
        .width('100%')
        .padding({ left: 12, top: 10, bottom: 6 })
      List() {
        ForEach(this.recentPublishes, (r: PublishReceipt) => {
          ListItem() {
            Column() {
              Text(r.summary())
                .fontSize(scaledFont(11, this.fontScale))
                .fontFamily('monospace')
                .fontColor($r('app.color.text_primary'))
                .maxLines(2)
                .textOverflow({ overflow: TextOverflow.Ellipsis })
              Text(r.detail())
                .fontSize(scaledFont(10, this.fontScale))
                .fontColor($r('app.color.text_tertiary'))
            }
            .width('100%')
            .alignItems(HorizontalAlign.Start)
            .padding({ left: 12, right: 12, top: 8, bottom: 8 })
            .border({ width: { bottom: 1 }, color: $r('app.color.border_default') })
          }
        }, (r: PublishReceipt) => r.time + r.channel)
      }
      .width('100%')
      .layoutWeight(1)
    }
    .width(width)
    .height('100%')
  }

  @Builder
  publishContent() {
    Column() {
      FloatingInput({ value: $pubChannel, label: '目标频道' })
        .margin({ left: 12, right: 12 })
      FloatingInput({ value: $pubPayload, label: '消息内容', multiline: true })
        .margin({ left: 12, right: 12, top: 8 })
      Button('发布')
        .fontSize(scaledFont(12, this.fontScale))
        .fontColor(Color.White)
        .backgroundColor($r('app.color.accent'))
        .height(CONTROL_H)
        .width('calc(100% - 24vp)')
        .margin({ left: 12, right: 12, top: 12 })
        .borderRadius(RADIUS_CONTROL)
        .onClick(() => this.publish())
      Text(this.receipt)
        .fontSize(scaledFont(11, this.fontScale))
        .fontColor($r('app.color.success'))
        .width('100%')
        .padding({ left: 12, right: 12, top: 8 })
    }
    .width('100%')
    .padding({ top: 4 })
  }

  @Builder
  publishPanel() {
    Column() {
      Text('发布')
        .fontSize(scaledFont(12, this.fontScale))
        .fontColor($r('app.color.text_secondary'))
        .width('100%')
        .padding({ left: 12, top: 10, bottom: 6 })
      this.publishContent()
    }
    .width('30%')
    .height('100%')
    .backgroundColor($r('app.color.bg_surface'))
    .border({ width: { left: 1 }, color: $r('app.color.border_default') })
  }

  @Builder
  compactPublishBar() {
    Row() {
      Column() {
        FloatingInput({ value: $pubChannel, label: '频道' })
      }
      .width('26%')
      Column() {
        FloatingInput({ value: $pubPayload, label: '消息内容' })
      }
      .layoutWeight(1)
      .margin({ left: 8 })
      Button('发布')
        .fontSize(scaledFont(11, this.fontScale))
        .fontColor(Color.White)
        .backgroundColor($r('app.color.accent'))
        .height(CONTROL_H)
        .margin({ left: 8 })
        .borderRadius(RADIUS_CONTROL)
        .onClick(() => this.publish())
    }
    .width('100%')
    .alignItems(VerticalAlign.Center)
    .padding({ left: 12, right: 12, top: 12, bottom: 8 + this.bottomInset })
    .backgroundColor($r('app.color.bg_surface'))
    .border({ width: { top: 1 }, color: $r('app.color.border_default') })
  }

  /**
   * 方案 C：key 总览收进顶部选择器，选中后下面直接是工作区。
   * PC 时间线与消费组并排；手机/平板切 时间线/消费组 分段；XADD 统一底部紧凑条。
   */
  @Builder
  streamMode() {
    Column() {
      this.keySelectorBar()
      if (this.columns === 3) {
        Row() {
          Column() {
            this.timelineColumn('100%')
          }
          .layoutWeight(1)
          Column() {
            this.consumerGroupsColumn('100%')
          }
          .width('38%')
        }
        .width('100%')
        .layoutWeight(1)
      } else {
        Row() {
          Text('时间线')
            .fontSize(scaledFont(11, this.fontScale))
            .fontColor(this.streamPane === 'timeline'
              ? $r('app.color.accent') : $r('app.color.text_secondary'))
            .padding({ left: 10, right: 10, top: 5, bottom: 5 })
            .onClick(() => this.streamPane = 'timeline')
          Text('消费组')
            .fontSize(scaledFont(11, this.fontScale))
            .fontColor(this.streamPane === 'groups'
              ? $r('app.color.accent') : $r('app.color.text_secondary'))
            .padding({ left: 10, right: 10, top: 5, bottom: 5 })
            .onClick(() => this.streamPane = 'groups')
        }
        .width('100%')
        .padding({ left: 12, top: 6, bottom: 6 })
        if (this.streamPane === 'groups') {
          Column() {
            this.consumerGroupsColumn('100%')
          }
          .layoutWeight(1)
        } else {
          Column() {
            this.timelineColumn('100%')
          }
          .layoutWeight(1)
        }
      }
      this.compactXaddBar()
    }
    .width('100%')
    .layoutWeight(1)
  }

  /** 顶部 key 选择器：当前 key 与组数摘要，点击打开总览弹层。 */
  @Builder
  keySelectorBar() {
    Column() {
      Row() {
        Column() {
          Text(this.currentKey.length > 0 ? this.currentKey : '选择 stream key')
            .fontSize(scaledFont(13, this.fontScale))
            .fontFamily('monospace')
            .fontColor($r('app.color.text_primary'))
            .maxLines(1)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
          Text(this.currentKey.length > 0
            ? countEntries(this.entries).toString() + ' 条 · ' +
              this.groups.length.toString() + ' 组'
            : this.streamKeys.length.toString() + ' 个 key')
            .fontSize(scaledFont(10, this.fontScale))
            .fontColor($r('app.color.text_tertiary'))
        }
        .layoutWeight(1)
        .alignItems(HorizontalAlign.Start)
        Text('切换')
          .fontSize(scaledFont(11, this.fontScale))
          .fontColor($r('app.color.accent'))
          .padding({ left: 12 })
      }
      .width('100%')
      .padding({ left: 12, right: 12, top: 8, bottom: 8 })
      Text(this.streamStatus)
        .fontSize(scaledFont(10, this.fontScale))
        .fontColor($r('app.color.text_secondary'))
        .width('100%')
        .padding({ left: 12, right: 12, bottom: 6 })
        .maxLines(1)
        .textOverflow({ overflow: TextOverflow.Ellipsis })
    }
    .width('100%')
    .backgroundColor($r('app.color.bg_surface'))
    .border({ width: { bottom: 1 }, color: $r('app.color.border_default') })
    .onClick(() => {
      this.keyPickerOpen = true;
      this.loadStreamKeys();
    })
  }

  /**
   * 方案 C 的消费组工作区：管理动作收进可展开面板，默认只呈现组卡与 pending。
   * 组卡点击展开该组 pending，认领/XACK 就近操作，不再和 key 列表挤在一列。
   */
  @Builder
  consumerGroupsColumn(width: string) {
    Column() {
      Row() {
        Text('消费组 (' + this.groups.length + ')')
          .fontSize(scaledFont(12, this.fontScale))
          .fontColor($r('app.color.text_secondary'))
          .layoutWeight(1)
        Text(this.manageOpen ? '收起' : '管理')
          .fontSize(scaledFont(11, this.fontScale))
          .fontColor($r('app.color.accent'))
          .padding({ left: 12 })
          .onClick(() => this.manageOpen = !this.manageOpen)
      }
      .width('100%')
      .padding({ left: 12, right: 12, top: 10, bottom: 6 })

      if (this.manageOpen) {
        Column() {
          Row() {
            Column() {
              FloatingInput({ value: $newGroup, label: '新消费组名' })
            }
            .layoutWeight(1)
            Button('建组')
              .fontSize(scaledFont(11, this.fontScale))
              .height(CONTROL_H)
              .margin({ left: 8 })
              .borderRadius(RADIUS_CONTROL)
              .onClick(() => this.createGroup())
          }
          .width('100%')
          .padding({ left: 12, right: 12, bottom: 4 })
          .margin({ top: 4 })
          // 消费者名 + 读新消息 / 读自身 pending：消费侧入口
          Row() {
            Column() {
              FloatingInput({ value: $consumerName, label: '消费者' })
            }
            .layoutWeight(1)
            Text('读新')
              .fontSize(scaledFont(11, this.fontScale))
              .fontColor($r('app.color.accent'))
              .padding({ left: 8 })
              .onClick(() => this.consume(true))
            Text('读pending')
              .fontSize(scaledFont(11, this.fontScale))
              .fontColor($r('app.color.accent'))
              .padding({ left: 8 })
              .onClick(() => this.consume(false))
          }
          .width('100%')
          .padding({ left: 12, right: 12, bottom: 4 })
          .margin({ top: 4 })
          if (this.consumeStatus.length > 0) {
            Text(this.consumeStatus)
              .fontSize(scaledFont(10, this.fontScale))
              .fontColor($r('app.color.text_secondary'))
              .width('100%')
              .padding({ left: 12, right: 12, bottom: 6 })
              .maxLines(2)
          }
        }
        .width('100%')
        .backgroundColor($r('app.color.bg_surface_tertiary'))
      }

      List() {
        ForEach(this.groups, (g: ConsumerGroup) => {
          ListItem() {
            Column() {
              Row() {
                Text(g.name)
                  .fontSize(scaledFont(12, this.fontScale))
                  .fontFamily('monospace')
                  .fontColor(this.selectedGroup === g.name
                    ? $r('app.color.accent') : $r('app.color.text_primary'))
                Blank()
                Text('lag ' + g.lagText())
                  .fontSize(scaledFont(10, this.fontScale))
                  .fontColor($r('app.color.text_secondary'))
              }
              .width('100%')
              Row() {
                Text('消费者 ' + g.consumers.toString() + ' · pending ' + g.pending.toString())
                  .fontSize(scaledFont(10, this.fontScale))
                  .fontColor($r('app.color.text_tertiary'))
                  .layoutWeight(1)
                Text('删除')
                  .fontSize(scaledFont(10, this.fontScale))
                  .fontColor($r('app.color.danger'))
                  .padding({ left: 8 })
                  .onClick(() => this.destroyGroup(g))
              }
              .width('100%')
              if (this.selectedGroup === g.name && this.pending.length > 0) {
                Column() {
                  ForEach(this.pending, (p: PendingEntry) => {
                    Row() {
                      Column() {
                        Text(p.id)
                          .fontSize(scaledFont(11, this.fontScale))
                          .fontFamily('monospace')
                        Text(p.consumer + ' · ' + p.idleText() + ' · ' + p.deliveries.toString() + ' 次')
                          .fontSize(scaledFont(9, this.fontScale))
                          .fontColor($r('app.color.text_tertiary'))
                      }
                      .layoutWeight(1)
                      .alignItems(HorizontalAlign.Start)
                      Text('认领')
                        .fontSize(scaledFont(11, this.fontScale))
                        .fontColor($r('app.color.type_stream'))
                        .padding({ left: 8 })
                        .onClick(() => this.claim(p))
                      Text('XACK')
                        .fontSize(scaledFont(11, this.fontScale))
                        .fontColor($r('app.color.accent'))
                        .padding({ left: 8 })
                        .onClick(() => this.xack(p.id))
                    }
                    .width('100%')
                    .padding({ top: 6, bottom: 6 })
                  }, (p: PendingEntry) => p.id)
                }
                .width('100%')
                .padding({ left: 8, right: 8, top: 4, bottom: 4 })
                .backgroundColor($r('app.color.bg_code'))
              }
            }
            .width('100%')
            .padding({ left: 12, right: 12, top: 8, bottom: 8 })
            .border({ width: { bottom: 1 }, color: $r('app.color.border_default') })
            .onClick(() => this.loadPending(g))
          }
        }, (g: ConsumerGroup) => g.name + ':' + g.consumers.toString() + ':' +
          g.pending.toString() + ':' + g.lag.toString())
      }
      .width('100%')
      .layoutWeight(1)
    }
    .width(width)
    .height('100%')
    .backgroundColor($r('app.color.bg_surface'))
    .border({ width: { right: 1 }, color: $r('app.color.border_default') })
  }

  /** 方案 C 的 key 总览弹层：全部 stream key 集中在此挑选，避免常驻占列。 */
  @Builder
  keyPickerOverlay() {
    Stack({ alignContent: Alignment.Center }) {
      Column()
        .width('100%')
        .height('100%')
        .backgroundColor($r('app.color.overlay_mask'))
        .onClick(() => this.keyPickerOpen = false)

      Column() {
        Row() {
          Column() {
            Text('Stream Key (' + this.streamKeys.length + ')')
              .fontSize(scaledFont(14, this.fontScale))
              .fontColor($r('app.color.text_primary'))
            Text(this.streamStatus)
              .fontSize(scaledFont(10, this.fontScale))
              .fontColor($r('app.color.text_tertiary'))
              .maxLines(1)
          }
          .layoutWeight(1)
          .alignItems(HorizontalAlign.Start)
          Text('✕')
            .fontSize(16)
            .fontColor($r('app.color.text_secondary'))
            .padding(8)
            .onClick(() => this.keyPickerOpen = false)
        }
        .width('100%')
        .padding({ left: 16, right: 16, top: 12, bottom: 12 })
        .border({ width: { bottom: 1 }, color: $r('app.color.border_default') })

        Row() {
          Column() {
            FloatingInput({ value: $xaddKey, label: 'stream key' })
          }
          .layoutWeight(1)
          Text('读取')
            .fontSize(scaledFont(12, this.fontScale))
            .fontColor($r('app.color.accent'))
            .padding({ left: 12 })
            .onClick(() => {
              this.loadStream(this.xaddKey);
              this.keyPickerOpen = false;
            })
        }
        .width('100%')
        .padding({ left: 16, right: 16, top: 10, bottom: 8 })
        .margin({ top: 4 })

        List() {
          ForEach(this.streamKeys, (info: StreamKeyInfo) => {
            ListItem() {
              Row() {
                Column() {
                  Text(info.name)
                    .fontSize(scaledFont(12, this.fontScale))
                    .fontFamily('monospace')
                    .fontColor(info.name === this.currentKey
                      ? $r('app.color.accent') : $r('app.color.text_primary'))
                  Text((info.name === this.currentKey
                    ? countEntries(this.entries) : info.len).toString() + ' 条 · ' +
                    info.groups.toString() + ' 组')
                    .fontSize(scaledFont(10, this.fontScale))
                    .fontColor($r('app.color.text_tertiary'))
                }
                .layoutWeight(1)
                .alignItems(HorizontalAlign.Start)
              }
              .width('100%')
              .padding({ left: 16, right: 16, top: 10, bottom: 10 })
              .border({ width: { bottom: 1 }, color: $r('app.color.border_default') })
              .onClick(() => {
                this.xaddKey = info.name;
                this.loadStream(info.name);
                this.keyPickerOpen = false;
              })
            }
          }, (info: StreamKeyInfo) => info.name)
        }
        .width('100%')
        // 内容少时按列表实际高度、多时封顶滚，不再 layoutWeight 撑满
        .constraintSize({ maxHeight: Math.max(80, this.drawerMaxH() - 160) })
        .scrollBar(BarState.Auto)
      }
      .width(this.columns === 1 ? '100%' : 520)
      .constraintSize({ maxWidth: 'calc(100% - 32vp)', maxHeight: this.drawerMaxH() })
      .margin({ bottom: centeredOverlayBottomMargin(this.bottomInset) })
      .backgroundColor($r('app.color.bg_surface'))
      .borderRadius(12)
      .shadow({ radius: 24, color: $r('app.color.overlay_shadow'), offsetY: 8 })
    }
    .width('100%')
    .height('100%')
    .hitTestBehavior(HitTestMode.Transparent)
  }

  @Builder
  timelineColumn(width: string) {
    Column() {
      Row() {
        Text('时间线 (' + countEntries(this.entries) + ')')
          .fontSize(scaledFont(12, this.fontScale))
          .fontColor($r('app.color.text_secondary'))
          .layoutWeight(1)
        Text(this.streamLive ? '定时跟随' : '回放')
          .fontSize(scaledFont(11, this.fontScale))
          .fontColor($r('app.color.type_stream'))
          .onClick(() => this.toggleStreamLive())
        if (!this.streamLive) {
          Text('加载更早')
            .fontSize(scaledFont(11, this.fontScale))
            .fontColor($r('app.color.accent'))
            .margin({ left: 12 })
            .onClick(() => this.loadOlder())
        }
      }
      .width('100%')
      .padding({ left: 12, right: 12, top: 10, bottom: 8 })

      List() {
        ForEach(this.entries, (e: StreamEntry) => {
          ListItem() {
            Column() {
              Text(e.id)
                .fontSize(scaledFont(11, this.fontScale))
                .fontFamily('monospace')
                .fontColor($r('app.color.type_stream'))
              ForEach(e.fields, (f: string[]) => {
                Row() {
                  Text(f[0])
                    .fontSize(scaledFont(11, this.fontScale))
                    .fontFamily('monospace')
                    .fontColor($r('app.color.code_key'))
                  Text('=' + f[1])
                    .fontSize(scaledFont(11, this.fontScale))
                    .fontFamily('monospace')
                    .fontColor($r('app.color.text_primary'))
                    .maxLines(2)
                    .textOverflow({ overflow: TextOverflow.Ellipsis })
                }
                .width('100%')
              }, (f: string[]) => f[0])
            }
            .width('100%')
            .alignItems(HorizontalAlign.Start)
            .padding({ left: 12, right: 12, top: 8, bottom: 8 })
            .border({ width: { bottom: 1 }, color: $r('app.color.border_default') })
            .onClick(() => this.openEntry(e))
          }
        }, (e: StreamEntry) => e.id)
      }
      .width('100%')
      .layoutWeight(1)
    }
    .width(width)
    .height('100%')
  }

  @Builder
  compactXaddBar() {
    Row() {
      Column() {
        FloatingInput({ value: $xaddKey, label: 'stream key' })
      }
      .layoutWeight(1)
      Button('追加')
        .fontSize(scaledFont(11, this.fontScale))
        .fontColor(Color.White)
        .backgroundColor($r('app.color.accent'))
        .height(CONTROL_H)
        .margin({ left: 8 })
        .padding({ left: 12, right: 12 })
        .borderRadius(RADIUS_CONTROL)
        .onClick(() => this.openXaddSheet())
    }
    .width('100%')
    .alignItems(VerticalAlign.Center)
    .padding({ left: 12, right: 12, top: 12, bottom: 8 + this.bottomInset })
    .backgroundColor($r('app.color.bg_surface'))
    .border({ width: { top: 1 }, color: $r('app.color.border_default') })
  }
}
