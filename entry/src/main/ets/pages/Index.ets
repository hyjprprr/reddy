import display from '@ohos.display';
import deviceInfo from '@ohos.deviceInfo';
import common from '@ohos.app.ability.common';
import ConfigurationConstant from '@ohos.app.ability.ConfigurationConstant';
import { ConnectionOptions, normalizePem } from '../service/session/ConnectionOptions';
import { HandshakeError, HandshakeResult } from '../service/session/Handshake';
import { TOPO_CLUSTER, TOPO_SENTINEL } from '../service/session/Router';
import { DbEntry, buildDbEntries, normalizeDbAliases, parseKeyspaceLine,
  selectSucceeded } from '../service/session/DbSwitch';
import { RedisSession } from '../service/session/Session';
import { CangjieSession } from '../service/session/CangjieSession';
import { SessionBatchExecutor, SessionCommandExecutor } from '../service/session/SessionExecutor';
import {
  stateLabel, CONN_CLOSED, CONN_CONNECTED, CONN_FAILED, CONN_IDLE, CONN_RECONNECTING
} from '../service/session/ConnectionState';
import { ConnectionProfile } from '../storage/ConnectionProfile';
import { FolderRec, TreeNodeRef, newFolderId } from '../storage/ConnectionProfile';
import { ProfileStore, profileId } from '../storage/ProfileStore';
import { removePassword, savePassword } from '../storage/CredentialStore';
import { connectionDisplayName } from '../storage/ConnectionProfile';
import { defaultExpanded } from '../shell/KeyTree';
import {
  toggleExpanded, moveNode, addFolder, renameFolder, deleteFolder, folderSubtreeIds
} from '../shell/ConnGroup';
import { RespValue, RespInteger, RespErrorReply } from '../domain/resp/RespValue';
import { Logger } from '../common/logger/Logger';
import { curves, componentUtils, KeyboardAvoidMode } from '@kit.ArkUI';
import { fileIo as fs } from '@kit.CoreFileKit';
import pasteboard from '@ohos.pasteboard';
import BuildProfile from '../../../../build/default/generated/profile/default/BuildProfile';
import {
  exportProfiles, importProfiles, ImportResult, exportSummary
} from '../storage/ProfileTransfer';

import {
  BP_COMPACT,
  LayoutPlan,
  planFor,
  breakpointOf,
  breakpointLabel,
  clampConnsWidth,
  clampKeysWidth,
  SCREEN_CONNS,
  SCREEN_KEYS,
  SCREEN_VALUE,
  SCREEN_PUBSUB
} from '../shell/Breakpoints';
import { ShellNav } from '../shell/ShellNav';
import { KeyListModel, KeyRow } from '../shell/KeyListModel';
import { KeyDataSource } from '../shell/KeyDataSource';
import { ConnEntry, CS_IDLE, CS_CONNECTING, CS_FAILED, CS_OK, CS_RECONNECTING } from '../shell/ConnEntry';
import {
  shortcutOf, backTarget, ACT_BACK, ACT_NONE, ACT_REFRESH, ACT_SEARCH, ACT_TERMINAL,
  LAYER_MODAL, LAYER_OVERLAY, LAYER_DRAWER
} from '../shell/Shortcuts';
import { splitCommand, completeInput, SplitResult } from '../shell/ConsoleCommand';
import { ConsoleLine, replyLines, textLine } from '../shell/ConsoleLine';
import { ConsoleShortcuts } from '../shell/ConsoleShortcuts';
import { ConsoleShortcutStore } from '../format/ConsoleShortcutStore';
import { THEME_SYSTEM, resolveDark, themeModeLabel, THEME_DARK, THEME_LIGHT, normalizeThemeMode } from '../theme/ThemeMode';
import { ThemeStore, applyTheme } from '../theme/ThemeStore';
import { SettingsStore } from '../service/settings/SettingsStore';
import {
  KEY_THEME, KEY_READ_ONLY, KEY_DANGER_CONFIRM, KEY_SESSION_EXEMPT,
  KEY_REFRESH_INTERVAL, KEY_MONO_FONT, KEY_TIME_DISPLAY, KEY_BINARY_DISPLAY,
  KEY_PROBE_BYTES, KEY_VIEW_BYTES, KEY_HARD_BYTES, KEY_ENGINE
} from '../service/settings/SettingsModel';
import { parseRefreshSeconds } from '../service/settings/RefreshInterval';
import { FONT_SCALE_KEY, fontScaleFor, scaledFont } from '../format/FontScale';
import {
  setReadOnlyGuard, needsConfirm, commandName, confirmScope, isWriteCommand
} from '../domain/policy/CommandPolicy';
import { window } from '@kit.ArkUI';
import { systemDateTime } from '@kit.BasicServicesKit';
import { itemsOf, textOf, intOf } from '../data/RespRead';
import { KeyMetaReader } from '../data/KeyMetaReader';
import { HandlerRegistry, TypeSample } from '../data/HandlerRegistry';
import { ValueHandler } from '../data/Handler';
import { BatchExecutor, ValueReader } from '../data/ValueReader';
import { CangjieBatchExecutor, CangjieCommandExecutor } from '../cj/CangjieExecutor';
import { CommandExecutor, ValueWriter } from '../data/ValueWriter';
import {
  KeyMeta, ValueView, PageRequest, WriteOp, W_SET, W_UPDATE, W_ADD, W_REMOVE,
  T_STRING, T_JSON, T_HASH, T_LIST, T_SET, T_ZSET, T_STREAM, T_BITMAP, T_HLL, T_GEO
} from '../data/DataTypes';
import { applyWriteToView } from '../data/ValueEdit';
import { addLabel, canSwitchView } from '../data/ValueActions';
import { FormatController } from '../format/Formatter';
import { FormatState, KNOWN_FORMATS } from '../format/FormatTypes';
import { FormatLimits } from '../format/Limits';
import { LoadProgress } from '../format/SourceReader';
import {
  ServerSnapshot, ClusterNodeView, parseInfo, infoBlockReason, parseClusterNodes,
  numeric as numericOf
} from '../data/ServerInfo';
import { ServerTrend, TrendSample } from '../data/ServerTrend';
import { ViewPreferences } from '../format/ViewPreferences';
import { ViewPreferenceStore } from '../format/ViewPreferenceStore';
import { formatTtl, TIME_RELATIVE } from '../format/TimeDisplay';
import { scanMatch } from '../shell/KeyFilter';

import { AppRail, AppTabBar, EmptyState, ErrorBanner, RailItem, SplitHandle, TopBar } from '../view/ShellParts';
import { PubSubPane } from '../view/PubSubPane';
import { ConnPane } from '../view/ConnPane';
import { KeyPane } from '../view/KeyPane';
import { ValuePane } from '../view/ValuePane';
import { ValueOverlay } from '../view/ValueOverlay';
import { ValueEditRequest, ValueOverlayModel } from '../view/ValueOverlayModel';
import { ServerPane } from '../view/ServerPane';
import { SettingsPane } from '../view/SettingsPane';
import { ConsolePane } from '../view/ConsolePane';
import {
  cjSessionCloseValue, cjSessionDrainStatesValue, cjSessionExecuteValue, cjSessionKeyMetaValue,
  cjSessionOpenModeTlsValue, cjSessionOpenModeValue, cjSessionOpenTlsValue, cjSessionOpenValue,
  cjSessionScanPageValue, cjSessionSetReadOnlyValue, CangjieKeyMetaItem,
  CangjieKeyMetaReply, CangjieScanReply, CangjieSessionEventItem, CangjieSessionState
} from '../cj/CangjieBridge';
import {
  DropdownPanel, ModalCard, ACTIVE_OVERLAY_KEY, OVERLAY_NONE, OVERLAY_DB, OVERLAY_CONTEXT,
  claimOverlay, releaseOverlay, hasOpenModal, dismissTopModal
} from '../view/OverlayFrame';
import {
  CONTROL_H, GAP_TIGHT, MENU_ROW_H, MENU_CAP_H, MENU_PAD_V, W_DROPDOWN_DB,
  capOverlayWidth, RADIUS_CARD, RADIUS_CONTROL, RADIUS_MICRO, VIEWPORT_WIDTH_KEY,
  BOTTOM_INSET_KEY, W_DIALOG_SMALL, LABEL_COL_W
} from '../view/UiMetrics';
import { toastDone, toastFail } from '../view/ActionToast';
import { ConnTipRow } from '../shell/ConnEntry';

/** 压测行数：足够暴露虚拟化问题，又不至于在模拟器上分配几百 MB。 */
const STRESS_ROWS: number = 100000;

/**
 * 悬浮导航胶囊占掉的底部高度（vp）：胶囊 60 + 下边距 10 + 6 的呼吸间隙。
 *
 * 列表末项、终端输入框都要停在它之上，否则会被玻璃胶囊盖住；数值必须与
 * AppTabBar 的实测尺寸一致，改 dock 外观时两处一起改。
 */
const DOCK_INSET: number = 76;

/** 控制台只保留最近 2000 行，超出按先进先出淘汰。 */
const MAX_CONSOLE_LINES: number = 2000;
const MAX_CONSOLE_HISTORY: number = 200;
const CONSOLE_COMMANDS: string[] = [
  'PING', 'ECHO', 'GET', 'SET', 'DEL', 'EXISTS', 'TYPE', 'TTL', 'KEYS', 'SCAN', 'DBSIZE', 'INFO',
  'CONFIG', 'SELECT', 'HSET', 'HGET', 'HGETALL', 'HSCAN', 'LPUSH', 'RPUSH', 'LRANGE', 'SADD',
  'SMEMBERS', 'SSCAN', 'ZADD', 'ZRANGE', 'ZSCORE', 'XADD', 'XREVRANGE', 'XINFO', 'PFADD',
  'PFCOUNT', 'GEOADD', 'GEOSEARCH', 'BITCOUNT', 'SETBIT', 'FLUSHDB', 'FLUSHALL', 'CLIENT',
  'COMMAND', 'MONITOR', 'SUBSCRIBE', 'UNSUBSCRIBE'
];

/** 主题按钮的字形：跟随系统用半圆，浅色用空心圆，深色用实心圆。 */
function themeGlyph(mode: string): string {
  if (mode === 'light') {
    return '○';
  }
  if (mode === 'dark') {
    return '●';
  }
  return '◐';
}

/**
 * avoidAreaChange 回调的事件结构。
 *
 * 不直接引用 `window.AvoidAreaOptions`：该类型名在不同 SDK 版本里存在性
 * 不一致（与 `Rule` 同类坑），自己声明等价结构最稳。
 */
interface AvoidAreaEvent {
  type: window.AvoidAreaType;
  area: window.AvoidArea;
}

/**
 * 取修饰键状态。
 *
 * 参数名在不同实现上出现过大小写差异，名字不合法时 `getModifierKeyState`
 * 会抛 401；逐个试而不是只用一个写法，否则在真键盘上快捷键会静默失效。
 */
function modifierPressed(event: KeyEvent, names: string[]): boolean {
  const read: ((keys: Array<string>) => boolean) | undefined = event.getModifierKeyState;
  if (read === undefined) {
    return false;
  }
  for (let i: number = 0; i < names.length; i++) {
    try {
      if (read([names[i]])) {
        return true;
      }
    } catch (err) {
      // 名字不被接受：继续试下一个写法
    }
  }
  return false;
}

/** 连接失败的原因要能指导下一步：错误码来自握手层，缺省归到网络。 */
function failureText(err: Error): string {
  if (err instanceof HandshakeError) {
    const handshake: HandshakeError = err as HandshakeError;
    return '[' + handshake.code + '] ' + handshake.message;
  }
  return err.message;
}

/**
 * 设备时区偏移（分钟）。
 *
 * 放在组件外是为了让「创建 Date 只为取一个常量」这件事只发生一次：
 * 时区偏移在每次渲染时间戳时都会被问到，组件方法里反复 new Date 会被
 * 静态检查判成高频创建的隐患。
 */
function deviceTzOffset(): number {
  try {
    return new Date().getTimezoneOffset();
  } catch (err) {
    return 0;
  }
}

/**
 * 设置页子栏目顺序：全局滑动切换栏目时按此遍历（与设置页栏目列一致）。
 */
const SETTINGS_ORDER: string[] = ['general', 'diag', 'logs', 'feedback', 'about'];
/** 键|服务器子页签顺序：全局滑动切换时按此遍历。 */
/** 连接工作区子页面的顺序：服务器概览在第一位，连接成功后默认落在它上面。 */
const CONN_TAB_ORDER: string[] = ['server', 'keys'];

/**
 * 应用外壳。
 *
 * 布局由 `planFor` 决定，导航由 `ShellNav` 决定，这个页面只负责把两者
 * 连起来：宽度变化重算布局，选中变化推进导航，连接变化清空旧数据。
 * 所有状态都在这里集中，是因为「切连接清空键列表」这类约束跨三个面板，
 * 分散到子组件里就只能靠事件互相通知，最后一定会漏掉一条路径。
 */
@Entry
@Component
struct Index {
  @State widthVp: number = 0;
  @State plan: LayoutPlan = planFor(0, SCREEN_CONNS);
  @State screen: string = SCREEN_CONNS;
  @State canBack: boolean = false;
  /**
   * 导航只认三个工作区：连接（含键/服务器子页）、终端、设置。
   *
   * 键与服务器不再是顶层标签——它们是「连接」的子页面，进入哪条连接、
   * 看键还是看服务器，由 connTab 决定；诊断收进设置页的子栏目。
   */
  @State tab: string = 'conns';
  /** 连接工作区的子页面：默认落在服务器概览，键列表由用户主动进入。 */
  @State connTab: string = 'server';
  /**
   * 底部导航胶囊的隐藏态：内容区上滑隐藏、下滑唤出。
   * 全局手势，给单手浏览键列表时让出屏幕底部。
   */
  @State dockHidden: boolean = false;
  /**
   * 沉浸式系统栏的避让高度（vp）：窗口全屏布局后，应用背景铺到系统状态栏
   * 和底部智能触控条底下，内容区从这些区域里缩进来。
   */
  @State avoidTop: number = 0;
  @State avoidBottom: number = 0;
  /** 软键盘高度（vp）：全屏布局会关掉键盘自动避让，改由应用自己补偿。 */
  @State kbPad: number = 0;
  /**
   * 键盘弹起前的 dock 显隐，键盘收起时按它还原。
   *
   * 不能无条件恢复成「显示」：用户先上滑把胶囊收走、再点输入框，收键盘时
   * 胶囊会跳出来，等于把手势的结果悄悄改掉。
   */
  private dockBeforeKeyboard: boolean = false;
  /**
   * 设置页当前子栏目上提到外壳：全局左右滑优先切栏目，设置页内容竖滑
   * 到滚动边界后继续滑也要切栏目——这些手势都由外壳统一处理。
   */
  @State settingsSection: string = 'general';
  /** 设置页内容滚动边界状态（SettingsPane 实时上报）：at 边界继续滑则切栏目。 */
  private settingsAtTop: boolean = true;
  private settingsAtBottom: boolean = true;
  @State deviceKind: string = 'phone';

  @State entries: ConnEntry[] = [];
  @State activeId: string = '';
  /** 已展开的文件夹 id；空列表表示所有文件夹折叠，各文件夹独立开合。 */
  @State expandedFolders: string[] = [];
  /** 文件夹实体（id + 名字）；层级与顺序在 nodes 上。 */
  @State folders: FolderRec[] = [];
  /**
   * 节点全序表：文件夹与连接的父指针 + 全局顺序。
   *
   * 拖拽排序、嵌套、回顶层都只改这张表，连接配置本身不动——
   * 这也是为什么搬移后必须整表写盘（数组相对顺序就是展示顺序）。
   */
  @State nodes: TreeNodeRef[] = [];
  @State connected: boolean = false;
  /**
   * 会话的真实阶段（`ConnectionState` 里的常量）。
   *
   * `connected` 只表示「握手成功过」：断线重连期间它仍是 true，只看它会把
   * 「重连中 / 已断开」一律报成「已连接」，用户以为还能用，实际每条命令都失败。
   */
  @State connPhase: string = CONN_IDLE;
  @State connStatus: string = '未连接';
  @State loadError: string = '';
  /**
   * 键列表加载失败的原文。
   *
   * 与「这个实例还没有键」必须分开：扫描失败时列表也是空的，若共用空态文案，
   * 用户会以为库真的空了，转头去服务端一侧查，白绕一圈。
   */
  @State keysError: string = '';

  @State selectedKey: string = '';
  @State keyType: string = '';
  /** 探测出的逻辑类型：只做 string 标签后的徽章（如 string + JSON），不覆盖底层类型。 */
  @State detectedType: string = '';
  @State ttlText: string = '';
  @State keysTotal: number = 0;
  @State keysLoading: boolean = false;
  @State demo: boolean = false;
  @State eof: boolean = false;
  /** 树/列表是用户偏好，切连接不清；展开到哪一层跟着键集合走。 */
  /** 键列表默认用树模式展示（按分隔符分组），列表模式由用户切换。 */
  @State treeMode: boolean = true;
  @State expandedPaths: string[] = [];
  @State stressNote: string = '';
  /**
   * 键列表的首行下标。故意不是 @State：滚动时每帧都写一次会把整个外壳
   * （顶栏、侧栏、另外两栏）一起重渲染，10 万行的列表就是这样卡起来的。
   * 它只在重建 KeyPane 时作为 initialIndex 用一次，不需要驱动界面。
   */
  private keyScrollIndex: number = 0;

  /** 键名过滤：普通关键字本地过滤，通配符由 SCAN MATCH 重扫。 */
  @State keyFilter: string = '';
  /** 键详情：元信息、结构化值页与字符串格式探测链路三份状态互不覆盖。 */
  @State keyMeta: KeyMeta = new KeyMeta();
  @State valueView: ValueView = ValueView.empty('');
  /** 值视图版本号：ValueView 非 @Observed，@Prop 深拷贝后 ForEach 靠它重建行节点。 */
  @State valueEpoch: number = 0;

  /**
   * 值视图唯一赋值口：所有写入都必须递增 epoch，否则 ValuePane 的 @Prop
   * 深拷贝 + ForEach 固定 key 会让表格停在旧内容。首次加载、刷新、分页、
   * 搜索重读、演示数据、清空全部走这里，保证每种类型的行更新都能被看见。
   */
  private assignValueView(view: ValueView): void {
    this.valueView = view;
    this.valueEpoch++;
  }
  @State formatState: FormatState = new FormatState();
  @State valueStatus: string = '';
  @State valueLoading: boolean = false;
  @State editing: boolean = false;
  @State editField: string = '';
  @State editValue: string = '';
  @State editKind: string = '';
  @State editIndex: number = -1;
  @State editRowId: string = '';
  @State editLat: string = '';
  /** 全局值浮层：查看结构与所有类型的编辑统一由根页面持有。 */
  @State valueOverlay: ValueOverlayModel = new ValueOverlayModel();
  /** 连接信息卡：必须挂在根 Stack，遮罩才能盖住三栏与顶栏，不留焦点穿透。 */
  @State connInfoEntry: ConnEntry | null = null;
  /** 触发连接信息卡的行内按钮 id：关闭后 ModalCard 据此归还焦点。 */
  @State connInfoRestoreId: string = '';
  @StorageLink(FONT_SCALE_KEY) private infoFontScale: number = 1.0;
  /** 用户在详情页手动选的视图；空串表示按元信息自动判定。 */
  @State valueOverride: string = '';
  /**
   * 单值格式视图的手动选择。切换视图只改本地渲染，但自动刷新会重建
   * FormatController；这里记住用户选过 JSON，刷新后才不会偷偷退回文本。
   * 换键时清空，避免把上一个键的格式套到新键上。
   */
  @State formatOverride: string = '';
  @State nowMs: number = 0;

  @State themeMode: string = THEME_SYSTEM;
  /** 当前连接的只读标识（顶栏徽章）；实际拦截由命令出口的护栏负责。 */
  @State currentReadOnly: boolean = false;
  @State engineCangjie: boolean = false;
  private cjConsoleId: string = '';
  @State connsWidth: number = 216;
  @State keysWidth: number = 320;
  @State drawerOpen: boolean = false;

  @State consoleLines: ConsoleLine[] = [];
  /** 本次会话的命令历史：上/下键翻页，不落盘。 */
  private consoleHistory: string[] = [];
  @State consoleBusy: boolean = false;
  /** 快捷指令：按执行频次统计，跨会话持久化，只存指令名不存参数。 */
  @State consoleShortcuts: string[] = [];
  private shortcutStats: ConsoleShortcuts = new ConsoleShortcuts();

  private nav: ShellNav = new ShellNav();
  private pathStack: NavPathStack = new NavPathStack();
  private source: KeyDataSource = new KeyDataSource();
  private session: RedisSession | null = null;
  private sessionId: string = '';
  /** 会话序号：旧会话迟到的状态回调不能覆盖新会话的状态。 */
  private sessionSeq: number = 0;
  /** 键空间扫描：seq 用来丢弃切连接后迟到的回复，busy 防止重复翻页。 */
  private scanSeq: number = 0;
  private scanBusy: boolean = false;
  /**
   * 正在跑的那一批扫描对应的 seq。
   *
   * 光用布尔不行：批次被 seq 作废（切连接、重新扫描）后，它的 finally 若还
   * 无条件复位，会把新批次的「忙」清掉；若按 seq 判断复位，旧批次又永远
   * 不清——标志一卡住，之后每次刷新都只是排队，列表永远停在旧数据上。
   */
  private scanBusySeq: number = -1;
  /** 扫描进行中又来了新的扫描请求（重连恢复 / 用户点刷新），当前批次结束后补跑一次。 */
  private pendingRescan: boolean = false;
  private filterTimer: number = -1;
  /** 值详情的读取序号：快速连点不同键时只认最后打开的那一个。 */
  private valueSeq: number = 0;
  private registry: HandlerRegistry = new HandlerRegistry(true);
  private formatController: FormatController | null = null;
  private viewPrefs: ViewPreferences = new ViewPreferences();
  private prefsReady: boolean = false;
  private valuePage: PageRequest = PageRequest.first(100);
  /**
   * 自动刷新：1 秒心跳同时驱动倒计时与到期刷新。唯一事实源是设置中心的
   * KEY_REFRESH_INTERVAL；值页下拉和设置页改动都走 SettingsStore 广播到这里。
   */
  private refreshTickTimer: number = -1;
  private settingsUnsub: (() => void) | null = null;
  @State refreshSeconds: number = 0;
  @State refreshLeft: number = 0;
  @State refreshPaused: boolean = false;
  /**
   * 显示偏好的响应式镜像。设置中心的写入会广播到这里；没有这几个
   * @State，值页拿到的只是方法调用时现读的静态值，改完设置不会重渲染。
   */
  @State monoFontPref: string = 'medium';
  /**
   * 字号派生值。@Builder 只能追踪它直接读取的 @State：之前传 monoSize()
   * 方法调用，编译器不会把 monoFontPref 登记为依赖，切字号时值页不重绘。
   */
  @State activeMonoSize: number = 11.5;
  @State timeDisplayPref: string = 'relative';
  @State binaryDisplayPref: string = 'hex';
  /** 阈值镜像：更新时整个对象替换，值页重读会拿到新上限。 */
  @State activeLimits: FormatLimits = FormatLimits.defaults();
  /** 自动刷新到点的动画脉冲：只递增，让值页图标转一圈，不参与倒计时逻辑。 */
  @State refreshPulse: number = 0;
  private pageVisible: boolean = true;
  /** 服务器视图：快照与趋势都在外壳持有，组件只渲染。 */
  @State serverSnapshot: ServerSnapshot = new ServerSnapshot();
  @State serverTrend: ServerTrend = new ServerTrend();
  @State serverNodes: ClusterNodeView[] = [];
  @State serverStatus: string = '';
  @State serverLoading: boolean = false;
  @State dbSize: number = -1;
  /** 概览 Keyspace 表格高亮用：采样时从会话 router 读当前实际库号。 */
  @State serverActiveDb: number = 0;
  /**
   * 会话当前库的 UI 镜像。事实源是 Router.currentDb()，但 ArkUI 只有 @State
   * 才能驱动刷新；每次执行完命令/切库都从 Router 同步一次，四处视图只读这里。
   */
  @State currentDb: number = 0;
  /** 库选择器条目：别名 + 键数由概览快照组装。 */
  @State dbEntries: DbEntry[] = [];
  /** 顶栏全局选择器的展开状态。 */
  @State dbPickerOpen: boolean = false;
  /** 终端提示符胶囊的展开状态：与顶栏分开，否则点一个两处同时弹出。 */
  @State consoleDbPickerOpen: boolean = false;
  @State dbSwitchStatus: string = '';
  /** 轻量浮层互斥：刷新菜单或右键菜单展开时，库下拉必须自动收起。 */
  @StorageLink(ACTIVE_OVERLAY_KEY) @Watch('onActiveOverlayChanged')
  private activeOverlay: string = OVERLAY_NONE;
  /** 库面板锚点与夹边结果（vp）：点开时实测，窄屏收进视口。 */
  @State private dbMenuX: number = 8;
  @State private dbMenuY: number = 0;
  @State private dbMenuW: number = W_DROPDOWN_DB;
  private serverTimer: number = -1;
  private infoSeq: number = 0;

  aboutToAppear(): void {
    this.deviceKind = deviceInfo.deviceType;
    try {
      const screen: display.Display = display.getDefaultDisplaySync();
      this.widthVp = px2vp(screen.width);
    } catch (err) {
      this.widthVp = 0;
    }
    this.setupAvoidAreas();
    this.setupKeyboardMode();
    this.refreshPlan();
    this.syncSettingsPrefs();
    // 全局字号倍率：所有视图通过 @StorageLink 订阅，改一次设置全应用同帧重绘。
    AppStorage.setOrCreate<number>(FONT_SCALE_KEY,
      fontScaleFor(SettingsStore.resolve(KEY_MONO_FONT)));
    this.settingsUnsub = SettingsStore.subscribe((key: string, value: string) => {
      this.onSettingsChanged(key, value);
    });
    this.applyRefreshInterval(SettingsStore.resolve(KEY_REFRESH_INTERVAL));
    this.initTheme();
    this.loadProfiles();
    this.loadViewPrefs();
    this.loadShortcuts();
    this.nowMs = systemDateTime.getTime();
  }

  onPageShow(): void {
    this.pageVisible = true;
    if (this.selectedKey.length > 0 && !this.editing) {
      this.refreshValue(true);
    }
    if (this.connTab === 'server') {
      this.startServerTrend();
    }
  }

  onPageHide(): void {
    this.pageVisible = false;
    this.stopServerTrend();
  }

  /**
   * 读取系统栏避让区并持续跟踪变化。
   *
   * 窗口全屏布局（ThemeStore.syncSystemBars 开启）之后，状态栏/智能触控条
   * 的高度通过避让区拿；键盘避让被全屏布局关闭，改由 keyboardHeightChange
   * 事件补偿，输入框弹起时内容整体上收，跟系统默认行为一致。
   */
  private setupAvoidAreas(): void {
    try {
      window.getLastWindow(getContext(this)).then((win: window.Window) => {
        this.applyAvoidAreas(win);
        win.on('avoidAreaChange', (data: AvoidAreaEvent) => {
          if (data.type === window.AvoidAreaType.TYPE_SYSTEM) {
            this.avoidTop = px2vp(data.area.topRect.height);
          } else if (data.type === window.AvoidAreaType.TYPE_NAVIGATION_INDICATOR) {
            this.avoidBottom = Math.max(this.avoidBottom, px2vp(data.area.bottomRect.height));
            this.syncOverlayBottomInset();
          }
        });
        win.on('keyboardHeightChange', (heightPx: number) => {
          this.applyKeyboardHeight(px2vp(heightPx));
        });
      }).catch((err: Error) => {
        Logger.warn('避让区读取失败：' + err.message, 'ui');
      });
    } catch (err) {
      Logger.warn('避让区初始化异常：' + (err as Error).message, 'ui');
    }
  }

  /**
   * 关掉系统自带的键盘避让，改由应用按 keyboardHeightChange 自己补。
   *
   * 默认（RESIZE）会让窗口在键盘弹起时按键盘高度缩一次，我们在内容层又补
   * 一次 kbPad，同样一段高度被扣两遍：内容被压成一条缝、顶栏塌成 0 高，
   * 终端输入框还浮在半空。NONE 之后窗口尺寸不再随键盘变化，kbPad 是唯一的
   * 补偿来源，页面在三种状态下（无键盘 / 键盘弹起 / 键盘收起）都可预期。
   */
  private setupKeyboardMode(): void {
    try {
      this.getUIContext().setKeyboardAvoidMode(KeyboardAvoidMode.NONE);
    } catch (err) {
      Logger.warn('键盘避让模式设置失败：' + (err as Error).message, 'ui');
    }
  }

  private applyAvoidAreas(win: window.Window): void {
    try {
      const sys: window.AvoidArea = win.getWindowAvoidArea(window.AvoidAreaType.TYPE_SYSTEM);
      this.avoidTop = px2vp(sys.topRect.height);
      // 手势导航设备的「智能触控条」高度；三键导航设备上此区域高度为 0，
      // 系统导航栏区域此时计入 TYPE_SYSTEM 避让
      const ind: window.AvoidArea = win.getWindowAvoidArea(window.AvoidAreaType.TYPE_NAVIGATION_INDICATOR);
      this.avoidBottom = px2vp(ind.bottomRect.height);
      this.syncOverlayBottomInset();
    } catch (err) {
      Logger.warn('避让区计算失败：' + (err as Error).message, 'ui');
    }
  }

  aboutToDisappear(): void {
    if (this.settingsUnsub !== null) {
      this.settingsUnsub();
      this.settingsUnsub = null;
    }
    this.stopAutoRefresh();
    this.stopServerTrend();
    if (this.filterTimer >= 0) {
      clearTimeout(this.filterTimer);
      this.filterTimer = -1;
    }
    const session: RedisSession | null = this.session;
    if (session !== null) {
      session.close();
    }
  }

  // ---------------------------------------------------------------- 布局

  private refreshPlan(): void {
    this.plan = planFor(this.widthVp, this.screen);
    this.canBack = this.plan.columns === 1 && this.nav.depth() > 1;
    this.syncOverlayBottomInset();
  }

  private dragConns(width: number): void {
    this.connsWidth = clampConnsWidth(width, this.widthVp, this.keysWidth);
  }

  private dragKeys(width: number): void {
    this.keysWidth = clampKeysWidth(width, this.widthVp, this.connsWidth);
  }

  // ---------------------------------------------------------------- 导航

  private pushScreen(target: string): void {
    const now: string = this.nav.push(target);
    this.screen = now;
    if (this.plan.columns === 1) {
      this.pathStack.pushPathByName(target, null);
    }
    this.refreshPlan();
  }

  private goBack(): void {
    // 逐层退出：后开的先关，绝不跳级。轻量浮层把锁改回 none，各入口的
    // @Watch 会同步收起自己的面板；模态卡由 OverlayFrame 的退出栈处理。
    const layer: string = backTarget(hasOpenModal(), this.activeOverlay, this.drawerOpen);
    if (layer === LAYER_MODAL) {
      dismissTopModal();
      return;
    }
    if (layer === LAYER_OVERLAY) {
      releaseOverlay(this.activeOverlay);
      return;
    }
    if (layer === LAYER_DRAWER) {
      this.drawerOpen = false;
      return;
    }
    const target: string = this.nav.pop();
    if (target.length === 0) {
      return;
    }
    this.screen = target;
    // 从窄屏消息工作台返回时落回连接工作区；工作台不用 NavPathStack，
    // 这里只清自己压进去的那层导航，不能把连接栈里已有的键/值层误退掉。
    if (target === SCREEN_CONNS && this.tab === 'pubsub') {
      this.tab = 'conns';
      this.pathStack.clear();
    }
    if (this.plan.columns === 1 && this.pathStack.size() > 0 && this.tab === 'conns') {
      this.pathStack.pop();
    }
    this.refreshPlan();
  }

  /**
   * 栏目/子页面内容的进出场动效：淡入淡出叠一个极轻的缩放。
   * TransitionEffect 自带 animation，插入/移除时自动驱动，切换处不用包 animateTo。
   */
  private paneTransition(): TransitionEffect {
    return TransitionEffect.OPACITY
      .animation({ duration: 220, curve: Curve.Friction })
      .combine(TransitionEffect.scale({ x: 0.985, y: 0.985 })
        .animation({ duration: 220, curve: Curve.Friction }));
  }

  /**
   * dock 显隐的唯一写入点：任何来源都通过函数调用控制显隐，不各自改
   * @State。幂等——目标状态与当前一致时无操作，避免重复触发过渡动画。
   * 表现层（translate/opacity/hitTestBehavior）全部由 dockHidden 派生，
   * 写状态即生效，调用方无需关心布局细节。
   */
  setDockHidden(hidden: boolean): void {
    if (this.dockHidden === hidden) {
      return;
    }
    Logger.info('setDockHidden hidden=' + hidden, 'ui');
    this.dockHidden = hidden;
    this.syncOverlayBottomInset();
  }

  /**
   * 键盘高度变化：内容层整体上收，同时让 dock 让位。
   *
   * dock 的落点是「触控条 + 键盘」之上（它自己补了 kbPad），键盘一弹起，
   * 70 vp 高的玻璃胶囊就正好压在终端输入框上——不藏起来，用户是隔着一层
   * 模糊玻璃打字。收起键盘时还原到弹起前的显隐状态，不覆盖上滑手势的结果。
   */
  private applyKeyboardHeight(kb: number): void {
    const wasUp: boolean = this.kbPad > 0;
    const isUp: boolean = kb > 0;
    this.kbPad = kb;
    if (isUp && !wasUp) {
      this.dockBeforeKeyboard = this.dockHidden;
      this.setDockHidden(true);
    } else if (!isUp && wasUp) {
      this.setDockHidden(this.dockBeforeKeyboard);
    }
    this.syncOverlayBottomInset();
  }

  /**
   * 终端输入框下方的让位高度（vp）。
   *
   * 键盘弹起时内容层已经由 kbPad 上收，输入框天然贴住键盘上沿，再补一段
   * 反而会在键盘上留一条空隙；键盘收起时要把 dock 与触控条的位置让出来，
   * 让输入条停在胶囊之上——dock 被用户滑走时只留触控条，输入框可以落低。
   */
  private consoleInset(): number {
    if (this.kbPad > 0) {
      return 0;
    }
    return this.dockHidden ? this.avoidBottom : DOCK_INSET + this.avoidBottom;
  }

  /**
   * 把所有弹窗共用的底部让位写进 AppStorage。
   *
   * dock/键盘/安全区任一变化都走这里，弹窗外壳只读一个值：既不会各处
   * 重复判断 dock 显隐，也不会出现「高度按有 dock 算、位置按无 dock 摆」。
   * 多栏布局是左侧 AppRail，没有底部 dock，只保留触控条。
   */
  private syncOverlayBottomInset(): void {
    let inset: number = this.avoidBottom;
    if (this.plan.columns === 1 && !this.dockHidden && this.kbPad === 0) {
      inset += DOCK_INSET;
    }
    AppStorage.setOrCreate<number>(BOTTOM_INSET_KEY, inset);
  }

  /**
   * 内容区竖向滑动的统一判定入口：up=true 手指上滑（隐藏 dock）、
   * false 下滑（唤出）。设置页例外——内容滚到顶/底边界后继续滑不再
   * 控制 dock，改为切换子栏目（上滑过底边界进下一栏目、下滑过顶
   * 边界回上一栏目）。
   *
   * 判定与动作分离：本函数只做「这次滑动归谁」的策略判断（知道设置页
   * 边界状态），动作一律落到 setDockHidden——未来任何新来源（键盘
   * 聚焦、外部组件、回归测试钩子）想控制 dock，直接调 setDockHidden
   * 即可，不必复用这条滑动策略。
   *
   * 全局只有触摸这一个事件源（onTouch → globalTouch），在同一个触摸
   * 序列里按条件决定动作，不再并行监听手势/滚动事件，规避冲突。
   */
  private applyVerticalSwipe(up: boolean): void {
    Logger.info('applySwipe up=' + up + ' tab=' + this.tab +
      ' atT=' + this.settingsAtTop + ' atB=' + this.settingsAtBottom, 'ui');
    // 键盘弹起期间 dock 归键盘管：下滑把它唤回来会正好压在终端输入条 /
    // 编辑框上，等于一边打字一边有块玻璃挡住。收起键盘时 applyKeyboardHeight
    // 会按弹起前的状态还原，这里的滑动不参与。
    if (this.kbPad > 0 && !up) {
      return;
    }
    // 设置页边界越界切栏目只是附加效果，不抢占 dock 显隐——显隐无条件
    // 跟随滑动方向（任何上下滑都必须触发 dock 动作）。端点栏目（general
    // 顶 / about 底）越界时 stepSettingsSection 为空操作，只剩显隐。
    if (this.tab === 'settings' && ((up && this.settingsAtBottom) || (!up && this.settingsAtTop))) {
      this.stepSettingsSection(up ? 1 : -1);
    }
    this.setDockHidden(up);
  }

  /**
   * 竖向滑动检测挂在内容层 onTouch 上，而不是 PanGesture。
   *
   * 原因：竖直 pan 与滚动容器的 scrollable 是同方向手势竞争——实测
   * pan 一旦识别成功（哪怕 parallelGesture），scrollable 会被取消，
   * 列表完全滚不动，所有滚动事件也随之停发；把识别距离调大又回到
   * 「容器里轻拂不生效」的老问题。触摸事件不参与手势竞争：列表照常
   * 滚动，方向在位移过阈值的那一帧就已判定，回弹（手指已抬、无
   * Move）与惯性 fling（无触摸）都不会反向改写。
   */
  private touchStartY: number = 0;
  /** 本轮触摸是否已处理（或明确不处理，如起点在 dock 上）。 */
  private touchDone: boolean = false;

  private globalTouch(event: TouchEvent): void {
    if (event.type === TouchType.Down) {
      if (event.touches.length === 0) {
        return;
      }
      const point: TouchObject = event.touches[0];
      this.touchStartY = point.windowY;
      // dock 显示时起点落在玻璃胶囊上：这次触摸归 dock 自己（滑动选
      // tab），不再判显隐；dock 隐藏时胶囊在屏幕外，底部区域的滑动
      // 要照常唤醒 dock，不做排除
      this.touchDone = !this.dockHidden && this.inDockArea(point.windowX, point.windowY);
      return;
    }
    if (this.touchDone || (event.type !== TouchType.Move && event.type !== TouchType.Up)) {
      return;
    }
    let wy: number = this.touchStartY;
    if (event.type === TouchType.Move) {
      if (event.touches.length === 0) {
        return;
      }
      wy = event.touches[0].windowY;
    } else if (event.changedTouches.length > 0) {
      wy = event.changedTouches[0].windowY;
    }
    const dy: number = wy - this.touchStartY;
    if (Math.abs(dy) < 30) {
      return;
    }
    this.touchDone = true;
    Logger.info('touchSwipe dy=' + dy.toFixed(0), 'ui');
    this.applyVerticalSwipe(dy < 0);
  }

  /** 起点是否落在玻璃导航胶囊上（布局坐标；dock 隐藏时不会被调到）。 */
  private inDockArea(windowX: number, windowY: number): boolean {
    try {
      const rect: componentUtils.ComponentInfo = componentUtils.getRectangleById('glassDock');
      const x: number = px2vp(rect.windowOffset.x);
      const y: number = px2vp(rect.windowOffset.y);
      const w: number = px2vp(rect.size.width);
      const h: number = px2vp(rect.size.height);
      return windowX >= x && windowX <= x + w && windowY >= y - 10 && windowY <= y + h + 10;
    } catch (err) {
      return false;
    }
  }

  /**
   * 内容区左右滑动（并行手势）：连接工作区优先切「键|服务器」子页签，
   * 该方向上没有子页签了才降级为切换顶层 tab。左滑进下一项，右滑回上一项。
   * 设置页例外：竖排栏目页的栏目切换由竖滑边界负责，横滑不切栏目、
   * 直接切 tab（左滑到设置已是最后一个 tab 则不动，右滑回终端）。
   */
  private handleHorizontalSwipe(offsetX: number, offsetY: number): void {
    if (Math.abs(offsetX) < 40 || Math.abs(offsetX) < Math.abs(offsetY)) {
      return;
    }
    const dir: number = offsetX < 0 ? 1 : -1;
    Logger.info('hSwipe dx=' + offsetX.toFixed(0) + ' dir=' + dir + ' tab=' + this.tab +
      ' screen=' + this.screen + ' connTab=' + this.connTab + ' cols=' + this.plan.columns, 'ui');
    if (this.tab !== 'settings' && this.stepSection(dir)) {
      return;
    }
    this.stepTab(dir);
  }

  /** 切换连接工作区的键|服务器子页签；切不动（无工作区或已到边界）返回 false。 */
  private stepSection(dir: number): boolean {
    if (this.tab !== 'conns' || !this.inConnWorkspace()) {
      Logger.info('stepSection skip: tab=' + this.tab + ' inWs=' + this.inConnWorkspace(), 'ui');
      return false;
    }
    const idx: number = CONN_TAB_ORDER.indexOf(this.connTab);
    const next: number = idx + dir;
    if (idx >= 0 && next >= 0 && next < CONN_TAB_ORDER.length) {
      this.connTab = CONN_TAB_ORDER[next];
      return true;
    }
    return false;
  }

  /** 设置页子栏目步进：边界处不动。 */
  /** 按方向步进设置页栏目；已在端点（general 顶 / about 底）再越界为空操作。 */
  private stepSettingsSection(dir: number): void {
    const idx: number = SETTINGS_ORDER.indexOf(this.settingsSection);
    const next: number = idx + dir;
    if (idx >= 0 && next >= 0 && next < SETTINGS_ORDER.length) {
      this.settingsSection = SETTINGS_ORDER[next];
    }
  }

  /** 是否在连接工作区里（键|服务器子页签可见），决定左右滑有没有栏目可切。 */
  private inConnWorkspace(): boolean {
    if (this.plan.columns === 1) {
      return this.screen === SCREEN_KEYS;
    }
    return this.activeId.length > 0 || this.demo;
  }

  /** 栏目切不动时降级切换顶层 tab（连接 → 终端 → 设置），边界处不动。 */
  private stepTab(dir: number): void {
    const items: RailItem[] = this.railItems();
    const ids: string[] = [];
    for (let i: number = 0; i < items.length; i++) {
      ids.push(items[i].id);
    }
    const idx: number = ids.indexOf(this.tab);
    const next: number = idx + dir;
    Logger.info('stepTab from=' + this.tab + ' dir=' + dir + ' next=' +
      (next >= 0 && next < ids.length ? ids[next] : '(none)'), 'ui');
    if (idx >= 0 && next >= 0 && next < ids.length) {
      this.pickTab(ids[next]);
    }
  }

  private pickTab(id: string): void {
    if (id === 'conns') {
      // 从设置/终端点「连接」必须把 tab 切回去，否则内容区永远停在旧页；
      // 单栏模式下再顺手把导航栈清回连接列表
      this.tab = 'conns';
      if (this.plan.columns === 1) {
        // 回到连接列表：把栈清回根，键/值层级一并丢弃
        this.nav.reset(SCREEN_CONNS);
        this.screen = SCREEN_CONNS;
        this.pathStack.clear();
        this.refreshPlan();
      } else if (this.plan.connsAsDrawer) {
        this.drawerOpen = true;
      }
      return;
    }
    // 离开工作台时收掉它的导航层：从终端/设置再进来不会叠出多层，
    // 也不让顶栏的返回按钮指向一个已经不存在的页面。
    if (this.tab === 'pubsub' && id !== 'pubsub' && this.plan.columns === 1) {
      this.nav.closeWorkbench();
      this.screen = SCREEN_CONNS;
      this.pathStack.clear();
    }
    if (id === 'pubsub') {
      this.tab = 'pubsub';
      if (this.plan.columns === 1) {
        this.nav.openWorkbench();
        this.screen = SCREEN_PUBSUB;
      } else {
        this.nav.closeWorkbench();
        this.screen = SCREEN_CONNS;
      }
      // 工作台不复用连接页的 NavPathStack：它不进 NavDestination，
      // 复用会让返回一次退两层。
      this.pathStack.clear();
      this.refreshPlan();
      return;
    }
    // 切到终端不抢焦点：抢焦点就会立刻弹起软键盘，把输出区压掉大半，
    // 也让「输入条停在导航之上」的默认态永远看不到。用户点输入框再弹。
    this.tab = id;
    this.refreshPlan();
  }

  // ---------------------------------------------------------------- 主题

  private async initTheme(): Promise<void> {
    const context: common.UIAbilityContext = getContext(this) as common.UIAbilityContext;
    // EntryAbility.onCreate 已同步把设置中心的取值写进 AppStorage，首帧
    // 直接用它，不再等 preferences 的异步 promise（深色冷启动闪白的根因）。
    const cached: string | undefined = AppStorage.get<string>('appThemeMode');
    let mode: string = cached === undefined ? '' : normalizeThemeMode(cached);
    if (mode.length === 0) {
      // 老版本只有 ThemeStore 的偏好文件：读一次并迁入设置中心
      mode = await ThemeStore.load(context);
      SettingsStore.update(KEY_THEME, mode);
    }
    this.themeMode = mode;
    applyTheme(context, mode, this.systemDark());
  }

  /**
   * 当前系统是否深色。
   *
   * 优先取 EntryAbility.onConfigurationUpdate 缓存的广播真值——
   * UIAbility 的 config.colorMode 在应用 setColorMode(NOT_SET)（跟随
   * 系统）之后仍保留着上一次显式设置的档位，读它会把深色误判成仍在
   * 深色；广播里的 newConfig 才是系统解析后的实际深浅。
   */
  private systemDark(): boolean {
    const cached: boolean | undefined = AppStorage.get<boolean>('systemColorDark');
    if (cached !== undefined) {
      return cached;
    }
    try {
      const context: common.UIAbilityContext = getContext(this) as common.UIAbilityContext;
      return context.config.colorMode === ConfigurationConstant.ColorMode.COLOR_MODE_DARK;
    } catch (err) {
      return false;
    }
  }

  /** 顶栏按钮显示的是「当前实际生效档位」：跟随系统时按系统深浅落到浅/深。 */
  private activeThemeMode(): string {
    return resolveDark(this.themeMode, this.systemDark()) ? THEME_DARK : THEME_LIGHT;
  }

  private cycleTheme(): void {
    // 顶栏只在浅/深两档间翻转，不再经过「跟随系统」档——跟随系统如需
    // 恢复，去设置页「外观」里选。这样顶栏按钮的语义就是「切换深浅」，
    // 点一下必定换色，不会出现点了没变化的观感。
    const current: string = this.activeThemeMode();
    const next: string = current === THEME_DARK ? THEME_LIGHT : THEME_DARK;
    this.themeMode = next;
    const context: common.UIAbilityContext = getContext(this) as common.UIAbilityContext;
    // 两档都是显式档位，立即同步状态栏/导航栏；不再有跟随系统档的
    // systemDark 滞后问题（那个坑只在 NOT_SET 下出现过）。
    applyTheme(context, next, this.systemDark(), true);
    AppStorage.setOrCreate('appThemeMode', next);
    // 设置中心是唯一数据源；ThemeStore.save 保留作旧偏好兼容
    SettingsStore.update(KEY_THEME, next);
    ThemeStore.save(context, next);
  }

  // ---------------------------------------------------------------- 连接

  private async loadProfiles(): Promise<void> {
    const context: common.UIAbilityContext = getContext(this) as common.UIAbilityContext;
    const parsed = await ProfileStore.list(context);
    const next: ConnEntry[] = [];
    for (let i: number = 0; i < parsed.profiles.length; i++) {
      next.push(new ConnEntry(parsed.profiles[i]));
    }
    this.entries = next;
    this.expandedFolders = parsed.expandedFolders;
    this.folders = parsed.folders;
    this.nodes = parsed.nodes;
    this.loadError = parsed.problem;
  }

  /** 文件夹展开状态既要立刻生效，也要落盘；只改内存下次启动就又折叠了。 */
  private async toggleFolder(id: string): Promise<void> {
    const next: string[] = toggleExpanded(this.expandedFolders, id);
    // 展开收起用显式动画包住状态更新，列表行的增删才会平滑过渡而不是瞬间跳出来
    animateTo({ duration: 200, curve: Curve.EaseInOut }, () => {
      this.expandedFolders = next;
    });
    const context: common.UIAbilityContext = getContext(this) as common.UIAbilityContext;
    await ProfileStore.setExpandedFolders(context, next);
  }

  /**
   * 拖动落点：在树上搬移节点并整表写回。
   *
   * 搬移只改 nodes（父指针 + 顺序），连接配置本身不动；用 animateTo 包住
   * nodes 的替换，ForEach 的行会带着位移动画重排。非法落点（搬文件夹进
   * 自己的后代等）moveNode 会原样返回，此时不写盘也不动画。
   */
  private async reorderNode(fromId: string, toParentId: string, beforeId: string): Promise<void> {
    if (fromId.length === 0 || fromId === beforeId) {
      return;
    }
    const next: TreeNodeRef[] = moveNode(this.nodes, fromId, toParentId, beforeId);
    if (next === this.nodes) {
      // 非法落点（搬进自己的后代等）：moveNode 原样返回同一个引用
      return;
    }
    animateTo({ duration: 220, curve: Curve.EaseInOut }, () => {
      this.nodes = next;
    });
    const context: common.UIAbilityContext = getContext(this) as common.UIAbilityContext;
    try {
      await ProfileStore.saveAll(context, this.profilesOf(this.entries),
        this.expandedFolders, this.folders, next);
      toastDone('已调整排列顺序');
    } catch (err) {
      this.valueStatus = '调整顺序失败：' + (err as Error).message;
      toastFail(this.valueStatus);
    }
  }

  /** 把连接列表摊成配置数组。顺序原样保留——展示顺序在 nodes 上。 */
  private profilesOf(entries: ConnEntry[]): ConnectionProfile[] {
    const profiles: ConnectionProfile[] = [];
    for (let i: number = 0; i < entries.length; i++) {
      profiles.push(entries[i].profile);
    }
    return profiles;
  }

  // ---------------------------------------------------------------- 文件夹

  /**
   * 新建文件夹：默认顶层，子分组由菜单入口或拖拽产生。
   *
   * 文件夹实体与树结构一起落盘：它是独立实体，不依附于任何一条连接。
   */
  private async createFolder(name: string, parentId: string): Promise<void> {
    const id: string = newFolderId();
    const mutation = addFolder(this.nodes, this.folders, parentId, name, id);
    if (!mutation.changed) {
      // 重名或空名，建构函数只管忽略
      this.valueStatus = '新建文件夹失败：名称为空或重复';
      toastFail(this.valueStatus);
      return;
    }
    animateTo({ duration: 200, curve: Curve.EaseInOut }, () => {
      this.nodes = mutation.nodes;
      this.folders = mutation.folders;
    });
    const context: common.UIAbilityContext = getContext(this) as common.UIAbilityContext;
    try {
      await ProfileStore.setTree(context, mutation.folders, mutation.nodes);
      toastDone('已新建文件夹 ' + name);
    } catch (err) {
      this.valueStatus = '新建文件夹失败：' + (err as Error).message;
      toastFail(this.valueStatus);
    }
  }

  /**
   * 重命名文件夹。
   *
   * 连接与子文件夹记的都是 id，改名不用动任何引用——这正是用 id 而不是
   * 名字做归属键换来的好处：改名的副作用从「同步 N 处引用」缩到零。
   */
  private async renameFolderById(id: string, name: string): Promise<void> {
    const mutation = renameFolder(this.folders, id, name);
    if (!mutation.changed) {
      this.valueStatus = '重命名失败：名称为空或重复';
      toastFail(this.valueStatus);
      return;
    }
    this.folders = mutation.folders;
    const context: common.UIAbilityContext = getContext(this) as common.UIAbilityContext;
    try {
      await ProfileStore.setTree(context, mutation.folders, this.nodes);
      toastDone('已重命名为 ' + name);
    } catch (err) {
      this.valueStatus = '重命名失败：' + (err as Error).message;
      toastFail(this.valueStatus);
    }
  }

  /**
   * 删除文件夹。
   *
   * withChildren=false：子树里的连接释放到被删文件夹的同级目录，连接实体不动；
   * withChildren=true：子树里的连接一并删除（配置、凭据、活跃会话全部清理）。
   */
  private async deleteFolderById(id: string, withChildren: boolean): Promise<void> {
    const mutation = deleteFolder(this.nodes, this.folders, id, withChildren);
    if (!mutation.changed) {
      this.valueStatus = '删除文件夹失败：目标不存在';
      toastFail(this.valueStatus);
      return;
    }
    // 展开状态里属于这棵子树的 id 一并清掉，否则下次重建同名文件夹会意外展开
    const doomed: string[] = folderSubtreeIds(this.nodes, id);
    const expanded: string[] = [];
    for (let i: number = 0; i < this.expandedFolders.length; i++) {
      if (doomed.indexOf(this.expandedFolders[i]) < 0) {
        expanded.push(this.expandedFolders[i]);
      }
    }
    // 连同链接删除：清配置与凭据，并把被删条目从内存里过滤掉——
    // saveAll 是覆盖写，不过滤会把已删的 profile 又写回盘上
    const context: common.UIAbilityContext = getContext(this) as common.UIAbilityContext;
    if (withChildren && mutation.removedEntries.length > 0) {
      for (let i: number = 0; i < mutation.removedEntries.length; i++) {
        await ProfileStore.remove(context, mutation.removedEntries[i]);
      }
      const alive: ConnEntry[] = [];
      for (let i: number = 0; i < this.entries.length; i++) {
        if (mutation.removedEntries.indexOf(this.entries[i].profile.id) < 0) {
          alive.push(this.entries[i]);
        }
      }
      this.entries = alive;
      if (this.activeId.length > 0 && mutation.removedEntries.indexOf(this.activeId) >= 0) {
        const session: RedisSession | null = this.session;
        if (session !== null) {
          session.close();
        }
        this.closeCjConsole();
        this.session = null;
        this.sessionId = '';
        this.activeId = '';
        this.connected = false;
        this.connPhase = CONN_IDLE;
        this.connStatus = '未连接';
        this.resetKeys();
      }
    }
    animateTo({ duration: 200, curve: Curve.EaseInOut }, () => {
      this.nodes = mutation.nodes;
      this.folders = mutation.folders;
      this.expandedFolders = expanded;
    });
    try {
      await ProfileStore.saveAll(context, this.profilesOf(this.entries),
        expanded, mutation.folders, mutation.nodes);
      toastDone(withChildren ? '已删除文件夹及其中的连接' : '已删除文件夹，链接已保留');
    } catch (err) {
      this.valueStatus = '删除文件夹失败：' + (err as Error).message;
      toastFail(this.valueStatus);
    }
  }

  private syncEntries(): void {
    this.entries = this.entries.slice();
  }

  private entryOf(id: string): ConnEntry | null {
    for (let i: number = 0; i < this.entries.length; i++) {
      if (this.entries[i].profile.id === id) {
        return this.entries[i];
      }
    }
    return null;
  }

  private activeProfile(): ConnectionProfile | null {
    const entry: ConnEntry | null = this.entryOf(this.activeId);
    return entry === null ? null : entry.profile;
  }

  private selectConnection(id: string): void {
    const entry: ConnEntry | null = this.entryOf(id);
    if (entry === null) {
      return;
    }
    const switching: boolean = id !== this.activeId;
    this.activeId = id;
    if (switching) {
      this.selectedKey = '';
      this.keyType = '';
      this.detectedType = '';
      this.formatOverride = '';
      this.ttlText = '';
      this.resetKeys();
      // 先复位再按新连接的设置重设；未连接时不能沿用上一条的只读护栏
      this.currentReadOnly = false;
      setReadOnlyGuard(false);
      this.engineCangjie = false;
      this.closeCjConsole();
    }
    // 只有「会话确实还是这一条」才直接跳键列表：列表里的 ok 只是上次成功的
    // 镜像，切走过再切回来时它可能还挂着 ok，而会话早被关掉——那种情况下必须
    // 重连，否则进到键列表一条命令都发不出去，顶栏与列表还会显示两种状态。
    // 连接失败时留在连接列表，失败原因与重试入口就在那一行上。
    if (entry.isOk() && this.sessionId === id && this.session !== null && this.connected) {
      this.enterKeys(id, 'server');
    } else if (entry.status !== CS_CONNECTING) {
      this.openSession(entry);
    }
  }

  /** 进入连接工作区：sub 缺省为服务器概览；键列表要用 Ctrl+F 或点分段控件。 */
  private enterKeys(id: string, sub: string): void {
    this.connTab = sub;
    this.nav.connectionId = id;
    this.drawerOpen = false;
    if (this.plan.columns === 1) {
      this.nav.reset(SCREEN_CONNS);
      this.pathStack.clear();
      this.screen = SCREEN_KEYS;
      this.nav.push(SCREEN_KEYS);
      this.pathStack.pushPathByName(SCREEN_KEYS, null);
      this.refreshPlan();
    }
    if (sub === 'keys' && this.connected && !this.demo &&
      this.source.model.totalCount() === 0 && !this.scanning()) {
      this.scanKeys(true);
    }
    if (sub === 'server') {
      this.startServerTrend();
      this.loadServerInfo(false);
    } else {
      this.stopServerTrend();
    }
  }

  private async openSession(entry: ConnEntry): Promise<void> {
    const context: common.UIAbilityContext = getContext(this) as common.UIAbilityContext;
    const profile: ConnectionProfile = entry.profile;
    // 待补全凭据：导入或清除凭据后连接配置还在，但没有密码。这里直接拦下，
    // 不让它走到握手——握手失败只会报「认证失败」，看不出真正原因是「还没填密码」
    if (!profile.readyToConnect()) {
      entry.status = CS_FAILED;
      entry.detail = '待补全凭据：请在编辑中重新填写密码后保存';
      this.connStatus = '待补全凭据';
      this.syncEntries();
      toastFail('该连接缺少凭据：请在编辑中补全密码后再连接');
      return;
    }
    // 同一 profile 重新连接也必须关掉旧会话：否则旧 TCP 连接一直挂在服务端
    // （CLIENT LIST 里多出一条），而外壳只认新会话，旧连接收不到任何命令
    if (this.session !== null) {
      this.session.close();
      this.closeCjConsole();
      this.session = null;
      // 旧会话已经关掉，它那行就不能再挂着「已连接」。否则切到新连接失败后，
      // 顶栏说「连接失败」、列表却留一个假的「已连接」，两处打架；再点回那行
      // 时也会被假状态骗到，直接进键列表却一条命令都发不出去。
      const stale: ConnEntry | null = this.entryOf(this.sessionId);
      if (stale !== null && (stale.status === CS_OK || stale.status === CS_RECONNECTING)) {
        stale.status = CS_IDLE;
        stale.detail = '';
      }
      this.sessionId = '';
    }
    // 外壳状态跟列表一起复位：握手没完成之前不能再挂着上一次的「已连接」，
    // 否则列表写「连接中…」、顶栏写「已连接」，又是一处两处不一致。
    this.connected = false;
    this.connPhase = CONN_IDLE;
    this.connStatus = '连接中…';
    entry.status = CS_CONNECTING;
    entry.detail = '';
    entry.clearServerInfo();
    this.syncEntries();

    const options: ConnectionOptions = new ConnectionOptions(profile.host, profile.port);
    profile.applyTo(options);
    options.connectTimeoutMs = 5000;
    // 唯一连接实现：三种拓扑都由仓颉引擎承担，ArkTS 只保留展示镜像。
    const session: RedisSession = new CangjieSession(profile.topology);
    const seq: number = this.sessionSeq + 1;
    this.sessionSeq = seq;
    // 先把这个会话挂成「当前会话」，再注册状态监听：握手期间就会发出
    // connecting / connected，若等 connectWith 返回后才赋值，这些事件全部
    // 会被「不是当前会话」挡掉——界面于是永远停在 idle，断线重连也跟不上
    this.session = session;
    session.onState((state: string, detail: string) => {
      // 只认「当前生效的会话」：连接失败的那条会话马上会被关掉，它迟到的
      // 「已断开」会把刚写上的失败原因覆盖成一句没有信息量的状态
      if (seq !== this.sessionSeq || this.session !== session) {
        return;
      }
      this.connStatus = stateLabel(state);
      this.connPhase = state;
      // 连接列表里的那一行也要跟着走：它才是用户判断「这条连接还能不能用」
      // 的地方，只在顶栏改而列表停在「已连接」，等于两处说法不一致
      const live: ConnEntry | null = this.entryOf(this.activeId);
      if (state === CONN_RECONNECTING) {
        if (live !== null) {
          live.status = CS_RECONNECTING;
          live.detail = detail;
        }
        this.syncEntries();
      } else if (state === CONN_CLOSED || state === CONN_FAILED) {
        this.connected = false;
        // 终端侧仓颉会话是独立连接，外层断了它也不再可用；先关掉，
        // 等外层重连成功再按同一份参数重建，否则终端会一直报「连接已失效」
        this.closeCjConsole();
        if (live !== null) {
          live.status = CS_FAILED;
          live.detail = detail;
          live.clearServerInfo();
        }
        this.syncEntries();
      } else if (state === CONN_CONNECTED) {
        // 自动重连成功也要把布尔抬回来：它一旦被 failed 置成 false 就不会
        // 自己恢复，键列表与终端会一直按「未连接」处理，明明已经通了
        this.connected = true;
        if (live !== null) {
          live.status = CS_OK;
          live.detail = detail;
        }
        this.syncEntries();
        // 重连恢复后把上次失败的列表补回来；初次连接时 keysError 是空的，
        // 由 openSession 自己走首次扫描，这里不会重复发 SCAN
        if (this.keysError.length > 0 && this.session !== null && !this.demo) {
          this.scanKeys(true);
        }
        // 自动重连成功：外层恢复不代表终端会话还在，按同一份参数补建一次
        if (this.engineCangjie && this.cjConsoleId.length === 0) {
          this.openCjConsole(options);
        }
      }
    });

    try {
      options.password = await ProfileStore.password(profile);
      const result: HandshakeResult = await session.connectWith(options);
      entry.status = CS_OK;
      entry.detail = result.describe();
      // HELLO 已经带回服务端版本，悬浮卡片不用等用户切到概览页才有版本号
      entry.applyServerInfo(result.serverVersion, '', '');
      this.syncEntries();
      // 角色 / 模式只能在 INFO 里拿到；异步补一次，失败也不影响连接主流程
      this.refreshEntryInfo(entry, session, seq);
      this.sessionId = profile.id;
      this.connected = true;
      this.connPhase = CONN_CONNECTED;
      // 连接级只读：命令出口按当前连接取值，切换连接时即时覆盖
      this.currentReadOnly = SettingsStore.resolveBoolean(KEY_READ_ONLY, profile.id);
      setReadOnlyGuard(this.currentReadOnly);
      this.connStatus = '已连接 ' + profile.describe();
      this.syncEntries();
      this.resetKeys();
      this.enterKeys(profile.id, 'server');
      // 新连接的库号以 Router 为准（集群恒 0），别再读 profile.db 的初始值
      this.currentDb = session.getRouter().currentDb();
      this.serverActiveDb = this.currentDb;
      this.engineCangjie = SettingsStore.resolve(KEY_ENGINE, profile.id) === 'cangjie';
      this.openCjConsole(options);
      this.rebuildDbEntries();
      this.scanKeys(true);
      this.applyRefreshInterval(SettingsStore.resolve(KEY_REFRESH_INTERVAL));
    } catch (err) {
      session.close();
      // 提前挂上的会话要摘掉：留着它会让后续状态回调以为「当前还有一条
      // 会话」，而它其实已经关掉了
      if (this.session === session) {
        this.closeCjConsole();
        this.session = null;
      }
      entry.status = CS_FAILED;
      entry.detail = failureText(err as Error);
      this.connected = false;
      this.connPhase = CONN_FAILED;
      this.connStatus = '连接失败';
      this.syncEntries();
      // 失败后把详情摊在列表里；宽屏右侧的值栏也会跟着显示「未连接」
      this.selectedKey = '';
      this.keyType = '';
      this.detectedType = '';
      this.formatOverride = '';
      this.ttlText = '';
    }
  }

  /**
   * 为连接列表的悬浮卡片补角色 / 模式。
   *
   * 只发一条 INFO，命中过期会话就丢弃结果；INFO 被禁用时保留 HELLO 拿到的
   * 版本并用配置拓扑兜底，不让一个提示卡片把连接流程拖住。
   */
  private async refreshEntryInfo(entry: ConnEntry, session: RedisSession, seq: number): Promise<void> {
    try {
      const reply: RespValue = await session.execute(['INFO'], 3000);
      if (seq !== this.sessionSeq || this.session !== session || entry.status !== CS_OK) {
        return;
      }
      const info: ServerSnapshot = parseInfo(textOf(reply));
      if (entry.applyServerInfo(info.version, info.role, info.mode)) {
        this.syncEntries();
      }
    } catch (err) {
      Logger.debug('连接悬浮信息读取跳过：' + (err as Error).message, 'conn');
    }
  }

  private retryConnection(id: string): void {
    const entry: ConnEntry | null = this.entryOf(id);
    if (entry !== null) {
      this.openSession(entry);
    }
  }

  private async removeConnection(id: string): Promise<void> {
    const context: common.UIAbilityContext = getContext(this) as common.UIAbilityContext;
    const target: ConnEntry | null = this.entryOf(id);
    const label: string = target === null ? id : target.profile.name;
    try {
      await ProfileStore.remove(context, id);
    } catch (err) {
      this.valueStatus = '删除连接失败：' + (err as Error).message;
      toastFail(this.valueStatus);
      return;
    }
    if (this.activeId === id) {
      const session: RedisSession | null = this.session;
      if (session !== null) {
        session.close();
      }
      this.closeCjConsole();
      this.session = null;
      this.sessionId = '';
      this.activeId = '';
      this.connected = false;
      this.connPhase = CONN_IDLE;
      this.connStatus = '未连接';
      this.currentReadOnly = false;
      setReadOnlyGuard(false);
      this.resetKeys();
    }
    await this.loadProfiles();
    toastDone('已删除连接 ' + label);
  }

  /**
   * 新建连接：一律落在顶层。
   *
   * 分组不在这里选：分组是独立实体，连接建好之后拖进哪个文件夹由用户决定。
   */
  private async createConnection(host: string, port: number, db: number, topology: string,
    masterName: string, password: string, name: string, tls: boolean, caPem: string): Promise<void> {
    const context: common.UIAbilityContext = getContext(this) as common.UIAbilityContext;
    const options: ConnectionOptions = new ConnectionOptions(host, port);
    options.db = db;
    options.topology = topology;
    options.masterName = masterName;
    options.password = password;
    options.tls = tls;
    options.caPem = normalizePem(caPem);
    const id: string = profileId(topology, host, port, db, '');
    const profile: ConnectionProfile = ConnectionProfile.fromOptions(options, id);
    // 名称只影响展示，不参与 id：改名后仍然是同一条连接，凭据也能直接复用
    profile.name = connectionDisplayName(name, host, port);
    profile.group = '';
    try {
      await ProfileStore.save(context, profile, password);
      await this.loadProfiles();
      toastDone('已新建连接 ' + profile.name);
    } catch (err) {
      this.valueStatus = '新建连接失败：' + (err as Error).message;
      toastFail(this.valueStatus);
      return;
    }
    const entry: ConnEntry | null = this.entryOf(id);
    if (entry !== null) {
      this.selectConnection(id);
    }
  }

  /**
   * 编辑连接：地址、拓扑、密码、名称都能改。
   *
   * 密码留空表示沿用原密码，所以先把安全存储里的原文取出来再原样写回。
   *
   * 地址改了以后稳定标识会跟着变（标识本来就是地址的函数）。这时密码必须
   * 迁到新标识下，旧标识下的凭据条目一并清掉；不迁的话那条连接会留下一条
   * 指向空凭据的引用，用户看到的就是「改了地址就连不上了」。
   */
  private async updateConnection(id: string, host: string, port: number, db: number,
    topology: string, masterName: string, password: string, name: string, tls: boolean,
    caPem: string): Promise<void> {
    const target: ConnEntry | null = this.entryOf(id);
    if (target === null) {
      toastFail('编辑连接失败：目标不存在');
      return;
    }
    const label: string = connectionDisplayName(name, host, port);
    try {
      await this.updateConnectionInner(id, host, port, db, topology, masterName, password, name, tls, caPem);
      toastDone('已保存连接 ' + label);
    } catch (err) {
      this.valueStatus = '编辑连接失败：' + (err as Error).message;
      toastFail(this.valueStatus);
    }
  }

  private async updateConnectionInner(id: string, host: string, port: number, db: number,
    topology: string, masterName: string, password: string, name: string, tls: boolean,
    caPem: string): Promise<void> {
    const entry: ConnEntry | null = this.entryOf(id);
    if (entry === null) {
      return;
    }
    const profile: ConnectionProfile = entry.profile;
    const oldId: string = profile.id;
    const newId: string = profileId(topology, host, port, db, profile.username);
    const context: common.UIAbilityContext = getContext(this) as common.UIAbilityContext;
    const stored: string = password.length > 0 ? password : await ProfileStore.password(profile);
    profile.host = host;
    profile.port = port;
    profile.db = db;
    profile.topology = topology;
    profile.masterName = masterName;
    profile.name = connectionDisplayName(name, host, port);
    profile.tls = tls;
    profile.caPem = normalizePem(caPem);
    profile.updatedAt = Date.now();

    if (newId === oldId) {
      await ProfileStore.save(context, profile, stored);
    } else {
      // 标识变了：先写密码再写配置。顺序反过来的话中途被杀会留下
      // 「配置里已有凭据引用、密码却还没落盘」的记录
      profile.id = newId;
      // 树节点记的是连接 id，标识迁移要同步换，否则这条连接会在树上消失
      for (let i: number = 0; i < this.nodes.length; i++) {
        if (this.nodes[i].id === oldId) {
          const moved: TreeNodeRef = new TreeNodeRef();
          moved.kind = this.nodes[i].kind;
          moved.id = newId;
          moved.parentId = this.nodes[i].parentId;
          this.nodes[i] = moved;
        }
      }
      if (stored.length > 0) {
        profile.credentialRef = newId;
        await savePassword(newId, stored);
      } else {
        profile.credentialRef = '';
      }
      await ProfileStore.saveAll(context, this.profilesOf(this.entries),
        this.expandedFolders, this.folders, this.nodes);
      // 清理旧标识下的凭据：这一步失败不该挡住后面的界面刷新
      try {
        await removePassword(oldId);
      } catch (err) {
        Logger.warn('清理旧凭据失败：' + (err as Error).message, 'ui');
      }
      if (this.activeId === oldId) {
        this.activeId = newId;
      }
      if (this.sessionId === oldId) {
        this.sessionId = newId;
      }
    }
    await this.loadProfiles();
  }

  // ---------------------------------------------------------------- 配置与凭据

  /** 导出目录：应用沙箱 filesDir，卸载即随应用一起删除。 */
  private exportDir(context: common.UIAbilityContext): string {
    return context.filesDir;
  }

  /**
   * 导出连接配置。
   *
   * 同时写文件和复制到剪贴板：手机上没有方便的文件管理器，
   * 剪贴板是更现实的中转方式；文件则留给需要留档的场景。
   */
  private async exportConfig(): Promise<void> {
    try {
      const profiles: ConnectionProfile[] = [];
      for (let i: number = 0; i < this.entries.length; i++) {
        profiles.push(this.entries[i].profile);
      }
      const text: string = exportProfiles(profiles, this.folders, this.nodes,
        BuildProfile.APP_VERSION, Date.now());
      const context: common.UIAbilityContext = getContext(this) as common.UIAbilityContext;
      const path: string = this.exportDir(context) + '/reddy-connections-' +
        Date.now().toString() + '.json';
      const file = fs.openSync(path, fs.OpenMode.CREATE | fs.OpenMode.WRITE_ONLY | fs.OpenMode.TRUNC);
      fs.writeSync(file.fd, text);
      fs.closeSync(file);
      pasteboard.getSystemPasteboard().setDataSync(
        pasteboard.createData(pasteboard.MIMETYPE_TEXT_PLAIN, text));
      Logger.info('已导出连接配置 ' + exportSummary(profiles.length, this.folders.length) +
        ' → ' + path, 'data');
      toastDone('已导出 ' + exportSummary(profiles.length, this.folders.length) +
        '（不含凭据），并复制到剪贴板');
    } catch (err) {
      Logger.warn('导出连接配置失败：' + (err as Error).message, 'data');
      toastFail('导出失败：' + (err as Error).message);
    }
  }

  /**
   * 导入连接配置。
   *
   * 文本来自设置页的粘贴框，而不是直接读系统剪贴板——读剪贴板需要
   * READ_PASTEBOARD 权限，普通应用申请不到；粘贴到自己的输入框不需要权限。
   *
   * 合并策略是「按 id 去重」：同一个 id 视为同一条连接，保留本地那份
   * （本地可能已经补过密码），导入的只补进新条目。
   */
  private async importConfig(text: string): Promise<void> {
    try {
      const result: ImportResult = importProfiles(text);
      if (!result.ok) {
        toastFail('导入失败：' + result.reason);
        return;
      }
      const context: common.UIAbilityContext = getContext(this) as common.UIAbilityContext;
      const profiles: ConnectionProfile[] = [];
      const existingIds: string[] = [];
      for (let i: number = 0; i < this.entries.length; i++) {
        profiles.push(this.entries[i].profile);
        existingIds.push(this.entries[i].profile.id);
      }
      let added: number = 0;
      let duplicated: number = 0;
      let pending: number = 0;
      for (let i: number = 0; i < result.profiles.length; i++) {
        const incoming: ConnectionProfile = result.profiles[i];
        if (existingIds.indexOf(incoming.id) >= 0) {
          duplicated += 1;
          continue;
        }
        profiles.push(incoming);
        existingIds.push(incoming.id);
        added += 1;
        if (incoming.credentialPending) {
          pending += 1;
        }
      }

      const folders: FolderRec[] = this.folders.slice();
      const folderIds: string[] = [];
      for (let i: number = 0; i < folders.length; i++) {
        folderIds.push(folders[i].id);
      }
      for (let i: number = 0; i < result.folders.length; i++) {
        if (folderIds.indexOf(result.folders[i].id) >= 0) {
          continue;
        }
        folders.push(result.folders[i]);
        folderIds.push(result.folders[i].id);
      }

      const nodes: TreeNodeRef[] = this.nodes.slice();
      const nodeIds: string[] = [];
      for (let i: number = 0; i < nodes.length; i++) {
        nodeIds.push(nodes[i].id);
      }
      for (let i: number = 0; i < result.nodes.length; i++) {
        const node: TreeNodeRef = result.nodes[i];
        if (nodeIds.indexOf(node.id) >= 0) {
          continue;
        }
        // 父文件夹没被导入（id 冲突被跳过）时挂回顶层，否则节点会从树上消失
        if (node.parentId.length > 0 && folderIds.indexOf(node.parentId) < 0) {
          node.parentId = '';
        }
        nodes.push(node);
        nodeIds.push(node.id);
      }

      await ProfileStore.saveAll(context, profiles, this.expandedFolders, folders, nodes);
      await this.loadProfiles();
      Logger.info('导入连接配置：新增 ' + added.toString() + ' 条，重复跳过 ' +
        duplicated.toString() + ' 条', 'data');
      let message: string = '已导入 ' + added.toString() + ' 条连接';
      if (duplicated > 0) {
        message += '（' + duplicated.toString() + ' 条已存在跳过）';
      }
      if (pending > 0) {
        message += '，' + pending.toString() + ' 条待补全凭据';
      }
      toastDone(message);
    } catch (err) {
      Logger.warn('导入连接配置失败：' + (err as Error).message, 'data');
      toastFail('导入失败：' + (err as Error).message);
    }
  }

  /** 清除全部凭据：密钥库条目删除，连接保留但进入「待补全」状态。 */
  private clearCredentials(): void {
    AlertDialog.show({
      title: '清除全部凭据',
      message: '将删除密钥库中所有 Redis 密码，' + this.entries.length.toString() +
        ' 条连接保留在列表中但标记为「待补全凭据」，补全前不会发起连接。此操作不可撤销。',
      autoCancel: true,
      primaryButton: {
        value: '取消',
        action: () => {
        }
      },
      secondaryButton: {
        value: '清除',
        fontColor: $r('app.color.danger'),
        action: () => {
          this.doClearCredentials();
        }
      }
    });
  }

  private async doClearCredentials(): Promise<void> {
    try {
      const context: common.UIAbilityContext = getContext(this) as common.UIAbilityContext;
      const profiles: ConnectionProfile[] = [];
      let cleared: number = 0;
      for (let i: number = 0; i < this.entries.length; i++) {
        const profile: ConnectionProfile = this.entries[i].profile;
        await removePassword(profile.id);
        profile.credentialRef = '';
        profile.credentialPending = true;
        profiles.push(profile);
        cleared += 1;
      }
      await ProfileStore.saveAll(context, profiles, this.expandedFolders, this.folders, this.nodes);
      await this.loadProfiles();
      Logger.info('已清除全部凭据：' + cleared.toString() + ' 条连接进入待补全状态', 'data');
      toastDone('已清除全部凭据，连接保留但需补全密码');
    } catch (err) {
      toastFail('清除凭据失败：' + (err as Error).message);
    }
  }

  // ---------------------------------------------------------------- 键与值

  private resetKeys(): void {
    this.scanSeq += 1;
    this.scanBusy = false;
    this.scanBusySeq = -1;
    this.pendingRescan = false;
    this.keysLoading = false;
    this.keyFilter = '';
    this.source.model.reset();
    this.source.notifyReload();
    this.keysTotal = 0;
    this.demo = false;
    this.eof = false;
    this.stressNote = '';
    this.keysError = '';
    this.keyScrollIndex = 0;
    this.expandedPaths = [];
    this.keyMeta = new KeyMeta();
    this.assignValueView(ValueView.empty(''));
    this.formatState = new FormatState();
    this.formatController = null;
    this.valueStatus = '';
    this.editing = false;
    this.editField = '';
    this.editValue = '';
    this.valueOverride = '';
    this.formatOverride = '';
    this.stopAutoRefresh();
  }

  private rowOf(key: string): KeyRow | null {
    const index: number = this.source.model.indexOfKey(key);
    return index < 0 ? null : this.source.model.get(index);
  }

  private selectKey(key: string): void {
    const row: KeyRow | null = this.rowOf(key);
    this.selectedKey = key;
    this.valueOverride = '';
    this.formatOverride = '';
    if (row !== null) {
      this.keyType = row.type;
    }
    // 新键还没探测完，先收走上一枚徽章，避免切键瞬间挂着旧类型
    this.detectedType = '';
    this.nowMs = systemDateTime.getTime();
    this.openValue(key);
    if (this.plan.columns === 1) {
      this.pushScreen(SCREEN_VALUE);
    }
  }

  private runStress(): void {
    const started: number = Date.now();
    this.source.model.reset();
    this.source.model.generateDemo(STRESS_ROWS);
    this.source.notifyReload();
    const cost: number = Date.now() - started;
    this.keysTotal = STRESS_ROWS;
    this.demo = true;
    this.eof = true;
    this.selectedKey = '';
    this.tab = 'conns';
    this.connTab = 'keys';
    this.stressNote = '演示 ' + (STRESS_ROWS / 10000).toString() + ' 万行 · ' + cost.toString() + 'ms';
    this.maybeExpandTree();
    if (this.plan.columns === 1) {
      this.nav.reset(SCREEN_CONNS);
      this.screen = SCREEN_KEYS;
      this.nav.push(SCREEN_KEYS);
      this.pathStack.clear();
      this.pathStack.pushPathByName(SCREEN_KEYS, null);
    }
    this.refreshPlan();
  }

  /** 树模式下键数据就位但还没有展开路径时，给第一层目录一个默认展开。 */
  private maybeExpandTree(): void {
    if (this.treeMode && this.expandedPaths.length === 0 && this.source.model.totalCount() > 0) {
      this.expandedPaths = defaultExpanded(this.source.model.all());
    }
  }

  /**
   * 删除键的确认层：取消时绝不调用 deleteKey，因此服务端收不到 DEL。
   * 策略取设置中心：默认「每次确认」，仅高危/关闭时按配置直接删除。
   */
  private confirmDeleteKey(key: string): void {
    if (this.currentReadOnly) {
      this.valueStatus = '只读模式：删除未发送';
      return;
    }
    if (!needsConfirm(['DEL', key], SettingsStore.resolve(KEY_DANGER_CONFIRM),
      SettingsStore.resolveBoolean(KEY_SESSION_EXEMPT))) {
      this.deleteKey(key);
      return;
    }
    AlertDialog.show({
      title: '删除键',
      message: '确认删除 ' + key + '？该操作不可撤销。',
      primaryButton: {
        value: '取消',
        action: () => {
          Logger.info('已取消：删除键命令未发送', 'ui');
          this.valueStatus = '已取消：删除键命令未发送';
        }
      },
      secondaryButton: {
        value: '删除',
        fontColor: $r('app.color.danger'),
        action: () => this.deleteKey(key)
      }
    });
  }

  /**
   * 删除一个键：真实连接走 DEL，演示数据直接从模型里摘掉。
   * DEL 失败时行保留——列表显示着一条实际已不存在的键比「删了却没删掉」更糟。
   */
  private async deleteKey(key: string): Promise<void> {
    const index: number = this.source.model.indexOfKey(key);
    if (index < 0) {
      return;
    }
    if (!this.demo && this.session !== null && this.connected) {
      try {
        await this.session.getRouter().execute(['DEL', key], 5000);
      } catch (err) {
        Logger.warn('删除键失败：' + (err as Error).message, 'conn');
        this.valueStatus = '删除键失败：' + (err as Error).message;
        toastFail(this.valueStatus);
        return;
      }
    }
    this.source.model.removeKey(key);
    toastDone('已删除 ' + key);
    this.source.notifyRemove(index);
    this.keysTotal = Math.max(0, this.keysTotal - 1);
    this.viewPrefs.forgetKey(key);
    if (this.selectedKey === key) {
      this.selectedKey = '';
      this.keyType = '';
      this.detectedType = '';
      this.formatOverride = '';
      this.ttlText = '';
      this.keyMeta = new KeyMeta();
      this.assignValueView(ValueView.empty(''));
      this.formatState = new FormatState();
      this.valueStatus = '已删除 ' + key;
    }
  }

  // ---------------------------------------------------------------- 键空间扫描与值详情

  /** 打开连接时加载首批键，避免用户切到「键」页还要等一次冷扫描。 */
  private async loadViewPrefs(): Promise<void> {
    if (this.prefsReady) {
      return;
    }
    try {
      const context: common.UIAbilityContext = getContext(this) as common.UIAbilityContext;
      this.viewPrefs = await ViewPreferenceStore.load(context);
      this.prefsReady = true;
    } catch (err) {
      Logger.warn('视图偏好加载失败：' + (err as Error).message, 'data');
    }
  }

  /**
   * SCAN 增量加载：一次只取一页，类型与 TTL 用同一批流水线补齐。
   * 切连接后旧请求的 seq 不再匹配，回复直接丢弃，不会污染新连接的列表。
   */
  /** 当前是否有一批仍然有效的扫描在跑。 */
  private scanning(): boolean {
    return this.scanBusy && this.scanBusySeq === this.scanSeq;
  }

  private async scanKeys(reset: boolean): Promise<void> {
    const session: RedisSession | null = this.session;
    if (this.demo) {
      return;
    }
    // 连接不可用时必须明说：直接 return 会让「刷新」看起来毫无反应，
    // 而列表停在旧内容上，比报错更难判断
    if (session === null || !this.connected) {
      this.keysError = this.connStatus.length > 0 && this.connStatus !== '已连接'
        ? '连接不可用：' + this.connStatus
        : '连接不可用：请先连接实例再浏览键';
      return;
    }
    if (this.scanning()) {
      // 上一批还没回来时不能静默丢掉这次请求：重连恢复就发生在这一瞬间，
      // 丢掉之后列表会一直停在旧数据上，而界面上看不出任何「没扫」的痕迹
      this.pendingRescan = true;
      return;
    }
    if (reset) {
      this.scanSeq += 1;
      // 旧列表留到新数据读齐后再换：reset + notifyReload 会让 LazyForEach
      // 当场清空所有行，SCAN 往返期间只剩空状态，刷新一次闪一次。
      this.keysError = '';
    }
    const seq: number = this.scanSeq;
    this.scanBusy = true;
    this.scanBusySeq = seq;
    this.keysLoading = true;
    try {
      // reset 从 0 号游标重扫；旧模型仍持有上次游标，不能在此时复用
      const cursor: string = reset ? '0' : this.source.model.cursor;
      const match: string = scanMatch(this.keyFilter);
      const rows: KeyRow[] = [];
      let nextCursor: string = '0';
      if (session instanceof CangjieSession && session.topology() === TOPO_CLUSTER && reset) {
        // 集群 SCAN 是节点本地命令：引擎按 CLUSTER NODES 逐个主节点扫完再合并
        const names: string[] = await session.scanAllKeys(match, 5000);
        nextCursor = '0';
        if (names.length > 0) {
          const metaCommands: string[][] = [];
          for (let i: number = 0; i < names.length; i++) {
            metaCommands.push(['TYPE', names[i]]);
            metaCommands.push(['TTL', names[i]]);
          }
          const metaReplies: RespValue[] = await session.executeBatch(metaCommands, 5000);
          for (let i: number = 0; i < names.length; i++) {
            const type: string = textOf(metaReplies[i * 2]);
            const ttl: number = intOf(metaReplies[i * 2 + 1]);
            rows.push(new KeyRow(names[i], type.length > 0 ? type : 'string', ttl, 0));
          }
        }
      } else if (this.engineCangjie && this.cjConsoleId.length > 0) {
        // 仓颉引擎一次跨界带回整页键名，再一次带回整页 TYPE/TTL，避免逐键往返
        const page: CangjieScanReply =
          cjSessionScanPageValue(this.cjConsoleId, cursor, 200, match, 5000);
        if (!page.ok) {
          throw new Error('仓颉 SCAN 失败[' + page.errorCode + '] ' + page.errorMessage);
        }
        nextCursor = page.cursor;
        const metas: CangjieKeyMetaReply = cjSessionKeyMetaValue(this.cjConsoleId, page.keys, 5000);
        if (!metas.ok) {
          throw new Error('仓颉 TYPE/TTL 失败[' + metas.errorCode + '] ' + metas.errorMessage);
        }
        for (let i: number = 0; i < metas.items.length; i++) {
          const item: CangjieKeyMetaItem = metas.items[i];
          rows.push(new KeyRow(item.key, item.type, item.ttl, 0));
        }
      } else {
        const args: string[] = ['SCAN', cursor, 'COUNT', '200'];
        if (match.length > 0) {
          args.push('MATCH', match);
        }
        const reply: RespValue = await session.execute(args, 5000);
        const parts: RespValue[] = itemsOf(reply);
        if (parts.length < 2) {
          throw new Error('SCAN 回复格式异常');
        }
        nextCursor = textOf(parts[0]);
        const names: RespValue[] = itemsOf(parts[1]);
        if (names.length > 0) {
          const metaCommands: string[][] = [];
          const keys: string[] = [];
          for (let i: number = 0; i < names.length; i++) {
            const key: string = textOf(names[i]);
            if (key.length === 0) {
              continue;
            }
            keys.push(key);
            metaCommands.push(['TYPE', key]);
            metaCommands.push(['TTL', key]);
          }
          const metaReplies: RespValue[] = await session.executeBatch(metaCommands, 5000);
          for (let i: number = 0; i < keys.length; i++) {
            const type: string = textOf(metaReplies[i * 2]);
            const ttl: number = intOf(metaReplies[i * 2 + 1]);
            rows.push(new KeyRow(keys[i], type.length > 0 ? type : 'string', ttl, 0));
          }
        }
      }
      if (seq !== this.scanSeq) {
        return;
      }
      if (reset) {
        // 暂存模型攒齐第一批，成功后整体替换；整个过程中可见列表始终是旧的
        // 完整数据，只有一次 notifyReload，不再出现「清空 → 逐行长出」。
        const staged: KeyListModel = new KeyListModel();
        staged.append(rows, nextCursor, nextCursor === '0');
        this.keyScrollIndex = this.source.model.replaceWith(staged);
        this.source.notifyReload();
        this.keysTotal = this.source.model.totalCount();
        this.eof = this.source.model.done;
        this.expandedPaths = [];
        this.maybeExpandTree();
      } else {
        const start: number = this.source.model.totalCount();
        const added: number = this.source.model.append(rows, nextCursor, nextCursor === '0');
        if (added > 0) {
          this.source.notifyAdd(start, added);
        }
        this.keysTotal = this.source.model.totalCount();
        this.eof = this.source.model.done;
      }
      this.keysError = '';
    } catch (err) {
      if (seq === this.scanSeq) {
        const text: string = (err as Error).message;
        Logger.warn('扫描键失败：' + text, 'conn');
        this.stressNote = '扫描失败：' + text;
        // 空列表 + 「这个实例还没有键」会把网络故障伪装成空库，必须分开说
        this.keysError = text.length > 0 ? text : '扫描失败：未知原因';
      }
    } finally {
      // 只复位自己那一批：旧批次迟到时新批次可能正在跑，清掉它就等于
      // 允许同一时刻发两批 SCAN
      if (this.scanBusySeq === seq) {
        this.scanBusy = false;
        this.scanBusySeq = -1;
        this.keysLoading = false;
        if (this.pendingRescan) {
          this.pendingRescan = false;
          this.scanKeys(true);
        }
      }
    }
  }

  /** 过滤器变化：普通关键字只改本地快照，通配符才触发服务端重扫。 */
  private onKeyFilterChange(text: string): void {
    const oldPattern: string = scanMatch(this.keyFilter);
    this.keyFilter = text;
    if (this.filterTimer >= 0) {
      clearTimeout(this.filterTimer);
    }
    this.filterTimer = setTimeout(() => {
      this.filterTimer = -1;
      const nextPattern: string = scanMatch(this.keyFilter);
      if (nextPattern !== oldPattern && this.connected && !this.demo) {
        this.scanKeys(true);
      }
    }, 250);
  }

  /** 元信息两轮读取：先 TYPE/ENCODING/TTL，再按类型取低成本体积与判定样本。 */
  private async readMeta(key: string, seq: number): Promise<KeyMeta> {
    const executor: BatchExecutor = this.valueExecutor();
    const first = KeyMetaReader.phaseOnePlan([key]);
    const metas: KeyMeta[] = KeyMetaReader.decodePhaseOne(
      first, await executor.executeBatch(first.commands(), 5000), [key]);
    let meta: KeyMeta = metas[0];
    if (meta.exists) {
      const second = KeyMetaReader.phaseTwoPlan(metas, this.registry);
      if (second.steps.length > 0) {
        meta = KeyMetaReader.decodePhaseTwo(
          second, await executor.executeBatch(second.commands(), 5000), metas, this.registry)[0];
      }
    }
    if (seq !== this.valueSeq) {
      throw new Error('STALE');
    }
    return meta;
  }

  private limits(): FormatLimits {
    return this.activeLimits;
  }

  /**
   * 打开键详情：演示数据走本地文本，真实连接才下发只读命令。
   *
   * `preserve` 用于刷新与切换视图：旧正文一直留在屏幕上，新的 meta 与正文
   * 全部读齐后才一次性提交。刷新中途清空 valueView / formatState 会让
   * 每次自动刷新都闪一下空白，1 秒档位下就是持续的呼吸灯。
   */
  private async openValue(key: string, preserve: boolean = false): Promise<void> {
    const seq: number = this.valueSeq + 1;
    this.valueSeq = seq;
    this.editing = false;
    this.editKind = '';
    if (!preserve) {
      this.valueStatus = '';
      const prevMatch: string = this.valuePage.match;
      this.valuePage = PageRequest.first(100);
      this.valuePage.match = prevMatch;
      this.formatController = null;
      this.formatState = new FormatState();
      this.assignValueView(ValueView.empty(''));
      this.nowMs = systemDateTime.getTime();
    }
    if (this.demo) {
      const row: KeyRow | null = this.rowOf(key);
      const demoView: ValueView = ValueView.empty(row === null ? 'string' : row.type);
      demoView.text = '演示数据：' + key + '\n（本地生成，不访问服务端）';
      this.assignValueView(demoView);
      this.keyMeta = new KeyMeta();
      this.keyMeta.key = key;
      this.keyMeta.type = row === null ? 'string' : row.type;
      this.keyMeta.rawType = this.keyMeta.type;
      this.keyMeta.size = row === null ? 0 : row.size;
      this.ttlText = row !== null && row.ttl > 0
        ? formatTtl(row.ttl, this.nowMs, this.timeMode(), this.timezoneOffset())
        : '永久';
      return;
    }
    const session: RedisSession | null = this.session;
    if (session === null || !this.connected) {
      this.valueStatus = '连接不可用';
      return;
    }
    if (!preserve) {
      this.valueLoading = true;
    }
    try {
      await this.loadViewPrefs();
      const meta: KeyMeta = await this.readMeta(key, seq);
      if (!meta.exists) {
        this.valueStatus = '键已不存在，可能已被其他客户端删除';
        return;
      }
      const stamp: number = systemDateTime.getTime();
      const ttl: string = formatTtl(meta.ttl, stamp, this.timeMode(), this.timezoneOffset());
      // bitmap / HLL 的底层也是 string，但逻辑类型已经判定出来，必须交给 ValueReader
      // 走 BITCOUNT / PFCOUNT；只看 rawType 会把它们当成普通字符串显示一屏 HYLL 字节。
      const viewType: string = this.viewOverride().length > 0 ? this.viewOverride() : meta.type;
      if (viewType === T_STRING || viewType === T_JSON) {
        const controller: FormatController = new FormatController(
          this.valueExecutor(), this.limits(), this.viewPrefs);
        const next: FormatState = await controller.open(key, this.formatOverride);
        if (seq !== this.valueSeq) {
          return;
        }
        // 先落 formatState，commitValue 才能据此算出顶部 chip 的逻辑类型
        this.formatController = controller;
        this.formatState = next;
        // 格式化分支不走 ValueReader，valueView 必须同步成当前有效类型：
        // 否则从 bitmap 切到 string 后它仍是 bitmap，切回去会被「已是该视图」早退拦住。
        this.assignValueView(ValueView.empty(viewType));
        this.commitValue(meta, ttl, stamp);
      } else {
        const reader: ValueReader = new ValueReader(
          this.valueExecutor(), this.registry);
        const view: ValueView = await reader.read(meta, this.valuePage, this.viewOverride());
        if (seq !== this.valueSeq) {
          return;
        }
        this.commitValue(meta, ttl, stamp);
        this.assignValueView(view);
        // note 已经在值页正文里出现一次，不要再写进顶部状态栏复读一遍。
      }
    } catch (err) {
      if (seq === this.valueSeq && (err as Error).message !== 'STALE') {
        this.valueStatus = '读取值失败：' + (err as Error).message;
      }
    } finally {
      // 只有序号最新的那次加载才有权复位：进值页的 !preserve 加载可能被随后
      // 的 preserve 刷新抢占序号，若只在 !preserve 分支复位，「读取中…」会永久卡住。
      if (seq === this.valueSeq) {
        this.valueLoading = false;
      }
    }
  }

  /** meta / TTL / 正文就绪后的原子提交：刷新期间界面始终持有上一帧完整数据。 */
  private commitValue(meta: KeyMeta, ttl: string, stamp: number): void {
    this.keyMeta = meta;
    this.keyType = meta.type;
    // 底层类型照常显示（string），探测结论只作为后面的小徽章（JSON）。
    // 只有单值键、且结论与底层类型不同时才挂徽章；集合键一律不挂。
    this.detectedType = (meta.type === T_STRING || meta.type === T_JSON)
      && this.formatState.detectedType.length > 0
      && this.formatState.detectedType !== meta.type
      ? this.formatState.detectedType : '';
    this.ttlText = ttl;
    this.nowMs = stamp;
  }

  /** 时区偏移只取一次（见 timezoneOffset）。 */
  private tzOffsetKnown: boolean = false;
  private tzOffsetValue: number = 0;

  private timeMode(): string {
    return this.timeDisplayPref;
  }

  /**
   * 设备时区偏移（分钟）。
   *
   * `new Date()` 只为拿这个值，而它在一台设备上不会变；时区偏移在每次渲染
   * 时间戳时都被问一次，缓存下来避免反复创建 Date 对象。
   */
  private timezoneOffset(): number {
    if (this.tzOffsetKnown) {
      return this.tzOffsetValue;
    }
    this.tzOffsetValue = deviceTzOffset();
    this.tzOffsetKnown = true;
    return this.tzOffsetValue;
  }

  /**
   * 值页正文基准字号（固定值）。小/中/大的档位差异不再靠这里切档，
   * 而是统一由全局 fontScale 倍率承担——否则值页会被缩放两次。
   */
  private monoSize(): number {
    return 11.5;
  }

  private viewOverride(): string {
    return this.valueOverride;
  }

  private async switchValueView(id: string): Promise<void> {
    if (KNOWN_FORMATS.indexOf(id) >= 0 && this.formatController !== null) {
      this.formatOverride = id;
      this.formatState = this.formatController.switchTo(id);
      return;
    }
    // 基础类型视图必须和底层 TYPE 兼容。TYPE 是强证据，hash/list/set/stream
    // 的关键字不能套到 string 的命令上——服务端回 WRONGTYPE，解码层拆错误
    // 回复时还会越界。这里再拦一道，防止 UI 之外的入口（记忆偏好等）绕过。
    if (!canSwitchView(this.keyMeta.rawType, id)) {
      this.valueStatus = '该键底层是 ' + this.keyMeta.rawType + '，不能按 ' + id + ' 查看';
      return;
    }
    if (id === this.valueView.type) {
      return;
    }
    // 基础类型视图必须清掉格式化链路：正文按 formatState.steps 决定渲染
    // formatContent 还是 valueContent，残留的链路会让 bitmap/hll「切过去了却还在看文本」。
    this.formatController = null;
    this.formatState = new FormatState();
    this.valueOverride = id;
    // 切视图同样属于重载：旧视图留到新格式就绪，避免中间闪一下空白。
    await this.openValue(this.selectedKey, true);
  }

  private selectLayer(layer: number): void {
    if (this.formatController === null) {
      return;
    }
    this.formatState = this.formatController.selectLayer(layer);
  }

  private rememberView(scope: string): void {
    if (this.formatController === null) {
      this.valueStatus = '当前类型不支持格式记忆';
      return;
    }
    this.valueStatus = this.formatController.remember(scope);
    const context: common.UIAbilityContext = getContext(this) as common.UIAbilityContext;
    ViewPreferenceStore.save(context, this.viewPrefs).catch((err: Error) => {
      Logger.warn('视图偏好保存失败：' + err.message, 'data');
    });
  }

  private appendView(current: ValueView, next: ValueView): ValueView {
    const merged: ValueView = new ValueView();
    merged.type = next.type;
    merged.label = next.label;
    merged.columns = next.columns;
    merged.rows = current.rows.concat(next.rows);
    merged.text = next.text;
    merged.cursor = next.cursor;
    merged.hasMore = next.hasMore;
    merged.total = next.total;
    merged.truncated = next.truncated;
    merged.note = next.note;
    return merged;
  }

  private async loadMoreValue(): Promise<void> {
    const session: RedisSession | null = this.session;
    if (session === null || !this.connected || !this.valueView.hasMore) {
      return;
    }
    this.valuePage = this.valuePage.next(this.valueView.cursor, this.valueView.rows.length);
    const reader: ValueReader = new ValueReader(this.valueExecutor(), this.registry);
    try {
      const next: ValueView = await reader.read(this.keyMeta, this.valuePage, this.viewOverride());
      this.assignValueView(this.appendView(this.valueView, next));
    } catch (err) {
      this.valueStatus = '加载更多失败：' + (err as Error).message;
    }
  }

  private async loadAllValue(): Promise<void> {
    if (this.formatController === null) {
      return;
    }
    const progress: LoadProgress = new LoadProgress();
    progress.total = this.formatState.total;
    try {
      this.formatState = await this.formatController.loadAll(progress);
    } catch (err) {
      this.valueStatus = '加载全部失败：' + (err as Error).message;
    }
  }

  /** 只重读当前页；搜索与区间跳转不能走 openValue，否则页码会被重置。 */
  private async reloadValuePage(): Promise<void> {
    const session: RedisSession | null = this.session;
    if (session === null || !this.connected || this.selectedKey.length === 0) {
      return;
    }
    const reader: ValueReader = new ValueReader(this.valueExecutor(), this.registry);
    try {
      const view: ValueView = await reader.read(this.keyMeta, this.valuePage, this.viewOverride());
      this.assignValueView(view);
    } catch (err) {
      this.valueStatus = '读取失败：' + (err as Error).message;
    }
  }

  /** hash 搜索：glob 交给 HSCAN MATCH，模式变化必须从头翻页。 */
  private async valueQuery(match: string): Promise<void> {
    this.valuePage.match = match.length > 0 ? '*' + match + '*' : '';
    this.valuePage = this.valuePage.reset();
    await this.reloadValuePage();
  }

  /** list 区间跳转：offset 直接进 LRANGE，界面索引与写命令下标共用 row.id。 */
  private async valuePageTo(offset: number): Promise<void> {
    this.valuePage.offset = Math.max(0, offset);
    await this.reloadValuePage();
  }

  /** 单条命令出口：开启仓颉引擎时走引擎批量通道，否则用 ArkTS 会话。 */
  private async serverCommand(args: string[], timeoutMs: number, session: RedisSession): Promise<RespValue> {
    if (this.engineCangjie && this.cjConsoleId.length > 0) {
      const executor: CangjieBatchExecutor = new CangjieBatchExecutor(this.cjConsoleId);
      const replies: RespValue[] = await executor.executeBatch([args], timeoutMs);
      if (replies.length === 0) {
        throw new Error('仓颉命令无返回');
      }
      return replies[0];
    }
    return session.execute(args, timeoutMs);
  }

  /** 值读取/格式化的批量通道：开启仓颉引擎时走专用会话，否则用 ArkTS 会话。 */
  private valueExecutor(): BatchExecutor {
    if (this.engineCangjie && this.cjConsoleId.length > 0) {
      return new CangjieBatchExecutor(this.cjConsoleId);
    }
    return new SessionBatchExecutor(this.session as RedisSession);
  }

  private refreshValue(silent: boolean): Promise<void> {
    if (this.selectedKey.length === 0 || this.editing) {
      return Promise.resolve();
    }
    if (!silent) {
      this.valueStatus = '';
    }
    // 刷新走保留模式：新正文读齐前，旧正文一直留在屏幕上。
    return this.openValue(this.selectedKey, true);
  }

  /** 启动时把设置中心的显示偏好抄进 @State，之后所有读取都走镜像。 */
  private syncSettingsPrefs(): void {
    this.monoFontPref = SettingsStore.resolve(KEY_MONO_FONT);
    this.activeMonoSize = this.monoSize();
    this.timeDisplayPref = SettingsStore.resolve(KEY_TIME_DISPLAY);
    this.binaryDisplayPref = SettingsStore.resolve(KEY_BINARY_DISPLAY);
    this.refreshLimits();
  }

  /** 从设置中心重建阈值镜像；非法组合由 SettingsStore 拦住，这里仍留兜底。 */
  private refreshLimits(): void {
    const limits: FormatLimits = FormatLimits.defaults();
    limits.probeBytes = SettingsStore.resolveNumber(KEY_PROBE_BYTES);
    limits.viewBytes = SettingsStore.resolveNumber(KEY_VIEW_BYTES);
    limits.hardBytes = SettingsStore.resolveNumber(KEY_HARD_BYTES);
    this.activeLimits = limits.valid() ? limits : FormatLimits.defaults();
  }

  /**
   * 设置中心的统一广播入口。只改对应的响应式镜像，避免一处设置改动
   * 把整个外壳的所有状态重建一遍。
   */
  private onSettingsChanged(key: string, value: string): void {
    if (key === KEY_REFRESH_INTERVAL) {
      this.applyRefreshInterval(value);
    } else if (key === KEY_MONO_FONT) {
      this.monoFontPref = value;
      this.activeMonoSize = this.monoSize();
      // 倍率写进 AppStorage，所有 @StorageLink 视图立即重绘（含当前开着的值页）。
      AppStorage.setOrCreate<number>(FONT_SCALE_KEY, fontScaleFor(value));
    } else if (key === KEY_TIME_DISPLAY) {
      this.timeDisplayPref = value;
      this.recomputeTtl();
    } else if (key === KEY_BINARY_DISPLAY) {
      this.binaryDisplayPref = value;
    } else if (key === KEY_PROBE_BYTES || key === KEY_VIEW_BYTES ||
      key === KEY_HARD_BYTES) {
      // 阈值参与格式化控制器的构造，必须带着新上限重读当前值
      this.refreshLimits();
      this.refreshValue(true);
    }
  }

  /** 时间显示档位变化后，用同一份元信息重算 TTL，不必重新访问 Redis。 */
  private recomputeTtl(): void {
    if (this.keyMeta.key.length === 0) {
      return;
    }
    this.nowMs = systemDateTime.getTime();
    this.ttlText = this.keyMeta.ttl > 0
      ? formatTtl(this.keyMeta.ttl, this.nowMs, this.timeMode(), this.timezoneOffset())
      : '永久';
  }

  /** 应用刷新间隔：停旧心跳、重置倒计时，再按新档位起 1 秒心跳。 */
  private applyRefreshInterval(raw: string): void {
    this.stopAutoRefresh();
    const seconds: number = parseRefreshSeconds(raw);
    this.refreshSeconds = seconds;
    this.refreshLeft = seconds;
    this.refreshPaused = this.refreshPausedNow();
    if (seconds <= 0) {
      return;
    }
    this.refreshTickTimer = setInterval(() => {
      if (this.refreshPausedNow()) {
        this.refreshPaused = true;
        return;
      }
      this.refreshPaused = false;
      this.refreshLeft -= 1;
      if (this.refreshLeft <= 0) {
        this.refreshLeft = this.refreshSeconds;
        this.refreshPulse = this.refreshPulse + 1;
        this.refreshValue(true);
      }
    }, 1000);
  }

  private refreshPausedNow(): boolean {
    return this.editing || !this.pageVisible || this.selectedKey.length === 0;
  }

  /** 值页下拉改档：写入统一设置源，由订阅回调立即生效，设置页同步可见。 */
  private setRefreshInterval(seconds: number): void {
    const outcome = SettingsStore.update(KEY_REFRESH_INTERVAL, seconds.toString());
    if (!outcome.ok) {
      this.valueStatus = '刷新频率未保存：' + outcome.reason;
      toastFail(this.valueStatus);
    } else {
      toastDone('自动刷新频率已更新');
    }
  }

  private stopAutoRefresh(): void {
    if (this.refreshTickTimer >= 0) {
      clearInterval(this.refreshTickTimer);
      this.refreshTickTimer = -1;
    }
    this.refreshPaused = true;
  }

  private currentHandler(): ValueHandler | null {
    const chosen: string = this.viewOverride();
    const manual: ValueHandler | null = this.registry.byId(chosen);
    if (manual !== null) {
      return manual;
    }
    return this.registry.resolve(this.keyMeta.rawType, this.keyMeta.encoding,
      new TypeSample(), chosen);
  }

  private beginEdit(field: string, value: string): void {
    this.editKind = '';
    this.editField = field;
    this.editValue = value;
    this.editIndex = -1;
    this.editRowId = '';
    this.editLat = '';
    this.editing = true;
  }

  /** 行增删改入口：下标来自 row.id，与写命令共用同一个来源。 */
  private beginOp(kind: string, field: string, value: string, index: number, rowId: string): void {
    this.editKind = kind;
    this.editField = field;
    this.editValue = value;
    this.editIndex = index;
    this.editRowId = rowId;
    this.editLat = '';
    this.editing = true;
  }

  /** 整值覆盖仍然只有 string / json 有意义，但入口同样走全局浮层。 */
  private openWholeEdit(raw: string): void {
    this.beginEdit('', raw);
    const req: ValueEditRequest = new ValueEditRequest();
    req.title = '编辑键值';
    req.key = this.selectedKey;
    req.value = raw;
    req.structured = true;
    this.valueOverlay.openEdit(req);
  }

  /**
   * 所有类型的行增删改都发同一个请求对象给全局浮层。具体需要哪些输入框由类型
   * 决定：zset 收分值、geo 收经纬度、bitmap 收位偏移、集合收成员名/值。
   */
  private openRowEdit(kind: string, field: string, value: string,
    index: number, rowId: string): void {
    this.beginOp(kind, field, value, index, rowId);
    const type: string = this.valueView.type;
    const req: ValueEditRequest = new ValueEditRequest();
    req.kind = kind;
    req.key = this.selectedKey;
    req.field = field;
    req.value = value;
    req.index = index;
    req.rowId = rowId;
    req.remove = kind === W_REMOVE;
    req.needsField = kind === W_ADD &&
      (type === T_HASH || type === T_STREAM || type === T_SET || type === T_ZSET || type === T_GEO);
    req.needsIndex = type === T_BITMAP && !req.remove;
    req.needsLat = type === T_GEO && !req.remove;
    req.structured = !req.remove && type !== T_ZSET && type !== T_GEO && type !== T_BITMAP;
    req.title = kind === W_ADD
      ? '新增' + addLabel(type)
      : req.remove ? '删除确认' : '编辑 ' + field;
    if (type === T_ZSET && !req.remove) {
      req.hint = '分值：ZADD 使用字符串原样提交，避免浮点精度改写。';
    }
    if (type === T_GEO && !req.remove) {
      req.hint = '经纬度：GEOADD 依次为 经度、纬度、成员；成员用 geohash 存储。';
    }
    if (type === T_BITMAP && !req.remove) {
      req.hint = '位偏移与值（0/1）：SETBIT 写入单个位，位偏移从 0 起。';
    }
    if (type === T_SET && kind === W_UPDATE) {
      req.hint = '新成员：保存时先 SREM 旧成员再 SADD 新成员。';
    }
    if (type === T_STREAM && kind === W_ADD) {
      req.hint = '消息字段名与值：消息 ID 由服务端生成。';
    }
    this.valueOverlay.openEdit(req);
  }

  private async commitEdit(): Promise<void> {
    const session: RedisSession | null = this.session;
    const handler: ValueHandler | null = this.currentHandler();
    if (session === null || handler === null || this.demo) {
      this.valueStatus = '当前状态不支持写入';
      toastFail(this.valueStatus);
      return;
    }
    const wasOp: boolean = this.editKind.length > 0;
    const kind: string = wasOp ? this.editKind : (this.editField.length > 0 ? W_UPDATE : W_SET);
    const op: WriteOp = new WriteOp(kind, this.selectedKey);
    op.field = this.editField;
    op.value = this.editValue;
    op.index = this.editIndex;
    // zset 分值必须是字符串原样；geo 的 value 是经度、lat 是纬度。
    if (this.valueView.type === T_ZSET && (kind === W_UPDATE || kind === W_ADD)) {
      op.score = this.editValue;
    }
    if (this.valueView.type === T_GEO && (kind === W_UPDATE || kind === W_ADD)) {
      op.value = this.editValue;
      op.lat = this.editLat;
    }
    const executor: CommandExecutor = (this.engineCangjie && this.cjConsoleId.length > 0)
      ? new CangjieCommandExecutor(this.cjConsoleId)
      : new SessionCommandExecutor(session);
    const writer: ValueWriter = new ValueWriter(executor, this.currentReadOnly);
    try {
      const outcome = await writer.apply(handler, op);
      const feedback: string = outcome.ok
        ? (outcome.effect.length > 0 ? outcome.effect : '已保存')
        : outcome.message;
      this.valueStatus = feedback;
      if (outcome.ok) {
        toastDone(feedback);
        this.editing = false;
        if (wasOp) {
          // 行编辑成功后统一重读：ValueView/ValueRow 不是 @Observed，就地改
          // cells 再赋回 @State，ValuePane 的 @Prop 深拷贝与 ForEach 节点复用
          // 都不会重建行文本，界面停在旧值（写入其实已成功）。重读拿到全新
          // 数组最稳，set/geo/bitmap 这些会改写行身份的类型更是必须重读。
          await this.refreshValue(true);
          this.editKind = '';
          this.valueStatus = outcome.effect.length > 0 ? outcome.effect : '已更新';
        } else {
          await this.refreshValue(true);
        }
      } else {
        toastFail(feedback);
      }
    } catch (err) {
      this.valueStatus = '写入失败：' + (err as Error).message;
      toastFail(this.valueStatus);
    }
  }

  // ---------------------------------------------------------------- 终端

  /** 统一出口：FIFO 淘汰并在顶部提示被截断的行数。 */
  private pushConsole(lines: ConsoleLine[]): void {
    let all: ConsoleLine[] = this.consoleLines.concat(lines);
    if (all.length > MAX_CONSOLE_LINES) {
      const dropped: number = all.length - MAX_CONSOLE_LINES;
      all = [new ConsoleLine('… 已截断 ' + dropped.toString() +
        ' 行，仅保留最近 ' + MAX_CONSOLE_LINES.toString() + ' 行', 'note')]
        .concat(all.slice(dropped));
    }
    this.consoleLines = all;
  }

  /** 命令名补命令、参数位补当前已加载键名。 */
  private completeConsole(text: string): string[] {
    const keys: string[] = [];
    const rows = this.source.model.all();
    for (let i: number = 0; i < rows.length; i++) {
      keys.push(rows[i].key);
    }
    return completeInput(text, CONSOLE_COMMANDS, keys);
  }

  /** 关掉终端侧仓颉会话；连接切换、断开、重连都会调用。 */
  private closeCjConsole(): void {
    if (this.cjConsoleId.length > 0) {
      cjSessionCloseValue(this.cjConsoleId);
      this.cjConsoleId = '';
    }
  }

  /** 按当前连接参数建立终端专用仓颉会话；失败时静默回退 ArkTS 协议层。 */
  private openCjConsole(options: ConnectionOptions): void {
    this.closeCjConsole();
    if (SettingsStore.resolve(KEY_ENGINE, this.sessionId) !== 'cangjie') {
      return;
    }
    const id: string = 'term-' + this.sessionId + '-' + Date.now().toString();
    let status: CangjieSessionState;
    const modeTopology: boolean =
      options.topology === 'sentinel' || options.topology === 'cluster';
    // 状态机唯一事实源在仓颉侧：回调在建连前随 open 传入，只做渲染镜像。
    // 回调由仓颉侧中转至主线程，无需轮询。
    const onState = (state: string, code: string, message: string): void => {
      this.onCjSessionState(id, state, code, message);
    };
    if (options.tls && modeTopology) {
      status = cjSessionOpenModeTlsValue(id, options.topology, options.host, options.port,
        options.masterName, options.host, options.caPem, options.password, this.currentDb, 8000, onState);
    } else if (options.tls) {
      status = cjSessionOpenTlsValue(id, options.host, options.port, options.host, options.caPem,
        options.password, this.currentDb, 8000, onState);
    } else if (modeTopology) {
      status = cjSessionOpenModeValue(id, options.topology, options.host, options.port,
        options.masterName, options.password, this.currentDb, 8000, onState);
    } else {
      status = cjSessionOpenValue(id, options.host, options.port, options.password, this.currentDb, 8000, onState);
    }
    if (!status.ok) {
      Logger.warn('仓颉终端会话建立失败：' + status.errorCode + ' ' + status.errorMessage, 'data');
      return;
    }
    this.cjConsoleId = id;
    // 拉取兜底：事件回调是异步投递，这一轮可能还在队列里。
    const pending: CangjieSessionEventItem[] = cjSessionDrainStatesValue(id);
    for (let index: number = 0; index < pending.length; index++) {
      const item: CangjieSessionEventItem = pending[index];
      this.onCjSessionState(id, item.state, item.errorCode, item.errorMessage);
    }
    if (this.currentReadOnly) {
      cjSessionSetReadOnlyValue(id, true);
    }
    Logger.info('仓颉终端会话已建立：' + id, 'data');
  }

  /** 仓颉会话状态镜像：失败即摘掉终端会话，后续命令自动回退 ArkTS 通道。 */
  private onCjSessionState(id: string, state: string, code: string, message: string): void {
    const suffix: string = code.length > 0 ? ' [' + code + '] ' + message : '';
    Logger.info('仓颉终端会话状态：' + state + suffix, 'data');
    if (state === 'failed' && this.cjConsoleId === id) {
      this.cjConsoleId = '';
    }
  }

  /** 终端命令走仓颉会话；返回 false 表示未启用，调用方回退原 ArkTS 通道。 */
  private async runCjConsole(text: string, args: string[]): Promise<boolean> {
    if (this.cjConsoleId.length === 0) {
      return false;
    }
    this.consoleBusy = true;
    try {
      const executor: CangjieBatchExecutor = new CangjieBatchExecutor(this.cjConsoleId);
      const replies: RespValue[] = await executor.executeBatch([args], 8000);
      if (replies.length === 0) {
        throw new Error('仓颉命令无返回');
      }
      const head: ConsoleLine[] = [textLine(this.consoleDbTag() + text, 'cmd')];
      this.pushConsole(head.concat(replyLines(replies[0])));
      this.recordShortcut(text);
      const name: string = args[0].toUpperCase();
      const session: RedisSession | null = this.session;
      // 仓颉会话是独立连接，切库命令要同步回 ArkTS Router，提示符与键列表才跟着走
      if ((name === 'SELECT' || name === 'SWAPDB') && session !== null) {
        try {
          await session.getRouter().execute(args, 5000);
        } catch (err) {
          // 镜像切库失败不影响终端已执行的结果，仅提示库号未同步
          Logger.warn('终端切库镜像失败：' + (err as Error).message, 'data');
        }
      }
      const dbBefore: number = this.currentDb;
      this.syncCurrentDb();
      if (isWriteCommand(args) && this.currentDb === dbBefore) {
        this.scanKeys(true);
      }
      return true;
    } catch (err) {
      this.pushConsole([textLine(this.consoleDbTag() + text, 'cmd'),
        textLine('ERR ' + (err as Error).message, 'err')]);
      return true;
    } finally {
      this.consoleBusy = false;
    }
  }

  private async runConsole(text: string): Promise<void> {
    const split: SplitResult = splitCommand(text);
    if (split.error.length > 0) {
      this.pushConsole([textLine(this.consoleDbTag() + text, 'cmd'),
        textLine('ERR ' + split.error, 'err')]);
      return;
    }
    if (split.args.length === 0) {
      return;
    }
    if (this.consoleHistory[this.consoleHistory.length - 1] !== text) {
      this.consoleHistory = this.consoleHistory.concat([text]);
      if (this.consoleHistory.length > MAX_CONSOLE_HISTORY) {
        this.consoleHistory = this.consoleHistory.slice(this.consoleHistory.length - MAX_CONSOLE_HISTORY);
      }
    }
    const session: RedisSession | null = this.session;
    if (session === null || !this.connected) {
      this.pushConsole([textLine(this.consoleDbTag() + text, 'cmd'),
        textLine('ERR 未连接：先在连接列表里连上一个实例', 'err')]);
      return;
    }
    // 只读连接：写命令连确认框都不弹——弹了再拒绝，用户会以为确认一下就能执行。
    // 协议层出口还有一道 assertWritable，这里是第一道也是体验更好的一道。
    if (this.currentReadOnly && isWriteCommand(split.args)) {
      this.pushConsole([textLine(this.consoleDbTag() + text, 'cmd'),
        textLine('已拦截：当前连接处于只读模式，写命令未发送', 'err')]);
      return;
    }
    // 危险命令二次确认：策略来自设置中心，会话豁免优先级最高。
    // 确认只挡下发，不修改输入框内容；取消时控制台留一条记录。
    if (needsConfirm(split.args, SettingsStore.resolve(KEY_DANGER_CONFIRM),
      SettingsStore.resolveBoolean(KEY_SESSION_EXEMPT))) {
      const name: string = commandName(split.args);
      let count: number = 0;
      if (name === 'FLUSHDB' || name === 'FLUSHALL') {
        try {
          const probe: RespValue = await session.execute(['DBSIZE'], 3000);
          if (probe instanceof RespInteger) {
            count = probe.value;
          }
        } catch (err) {
          // DBSIZE 不可用（权限/禁用）时仍可确认，只是不显示键数
        }
      }
      const scope: string = confirmScope(split.args, session.getRouter().currentDb(), count);
      AlertDialog.show({
        title: '危险命令确认',
        message: '即将执行 ' + name + '：' + scope + '。确认后不可撤销。',
        primaryButton: {
          value: '取消',
          action: () => {
            this.pushConsole([textLine(this.consoleDbTag() + text, 'cmd'),
              textLine('已取消：命令未发送', 'note')]);
          }
        },
        secondaryButton: {
          value: '确认执行',
          fontColor: $r('app.color.danger'),
          action: () => this.executeConsole(text, split.args)
        }
      });
      return;
    }
    this.executeConsole(text, split.args);
  }

  /** 实际下发控制台命令；确认路径与直接路径共用同一段执行逻辑。 */
  private async executeConsole(text: string, args: string[]): Promise<void> {
    const session: RedisSession | null = this.session;
    if (session === null || !this.connected) {
      return;
    }
    if (await this.runCjConsole(text, args)) {
      return;
    }
    this.consoleBusy = true;
    try {
      const reply: RespValue = await session.getRouter().execute(args, 8000);
      this.pushConsole([textLine(this.consoleDbTag() + text, 'cmd')].concat(replyLines(reply)));
      // 走到这里说明命令确实下发到连接了，才计入快捷指令；解析失败、
      // 未连接、取消确认、只读拦截都在更早的分支返回，不会执行到这一行。
      this.recordShortcut(text);
      // Router 已在 execute 内部跟踪 SELECT 的库号；这里把它同步到 UI 事实源，
      // 提示符/键列表/概览/选择器才会跟着变。
      const dbBefore: number = this.currentDb;
      this.syncCurrentDb();
      // 写命令会改变键集合（SET 新增、DEL 删除、FLUSHDB 清空），若只靠库号变化
      // 判断重扫就会漏掉这一路：用户在终端写完键，键列表停在写之前的快照，
      // 非要退出重进才看得见。库号已变时 syncCurrentDb 已经扫过一趟（SELECT/
      // SWAPDB），这里跳过，避免同一条命令发两遍 SCAN。
      if (isWriteCommand(args) && this.currentDb === dbBefore) {
        this.scanKeys(true);
      }
    } catch (err) {
      this.pushConsole([textLine(this.consoleDbTag() + text, 'cmd'),
        textLine('ERR ' + (err as Error).message, 'err')]);
    }
    this.consoleBusy = false;
  }

  /**
   * 给订阅工作台构造连接参数（含从安全存储读出的密码）。
   * 密码不进 ConnectionProfile，也不进任何 UI 组件属性，只在建立独占连接时临时读取。
   */
  private async pubsubOptions(): Promise<ConnectionOptions> {
    const profile: ConnectionProfile | null = this.activeProfile();
    if (profile === null) {
      throw new Error('请先选择连接');
    }
    const options: ConnectionOptions = new ConnectionOptions(profile.host, profile.port);
    profile.applyTo(options);
    options.password = await ProfileStore.password(profile);
    options.clientName = 'reddy-sub';
    return options;
  }

  /**
   * 订阅会话绑定的连接标识：拓扑 + host + port，库号不参与。
   * 切库只换 Stream 的数据范围，不该重建实例级的 Pub/Sub 订阅连接。
   */
  private pubsubConnectionKey(): string {
    const profile: ConnectionProfile | null = this.activeProfile();
    if (profile === null) {
      return '';
    }
    return profile.topology + '|' + profile.host + '|' + profile.port.toString();
  }

  /**
   * 发布/订阅工作台的命令执行器：PUBLISH / XADD / XACK / XINFO 等走主会话，
   * 与订阅独占连接严格隔离。只读模式下拒绝写命令，避免绕过护栏。
   */
  private async pubsubExecute(args: string[]): Promise<string> {
    return textOf(await this.pubsubExecuteRaw(args));
  }

  /** 结构化回复版本：Stream 时间线与消费组要解析数组/字段对。 */
  private async pubsubExecuteRaw(args: string[]): Promise<RespValue> {
    const session: RedisSession | null = this.session;
    if (session === null || !this.connected) {
      throw new Error('未连接');
    }
    if (this.currentReadOnly && isWriteCommand(args)) {
      throw new Error('只读模式已开启');
    }
    const reply: RespValue = await this.serverCommand(args, 8000, session);
    if (reply instanceof RespErrorReply) {
      throw new Error(reply.message);
    }
    return reply;
  }

  // ---------------------------------------------------------------- 库切换

  /**
   * 从 Router 同步当前库到 UI，并据此刷新四处视图。
   *
   * 只在库号真的变化时才重扫键列表——切库要重扫，但普通命令执行后库号没变，
   * 重扫一次会把滚动位置丢掉。概览高亮与选择器选中态靠 @State 自动刷新。
   */
  private syncCurrentDb(force: boolean = false, explicitDb: number = -1): void {
    const session: RedisSession | null = this.session;
    if (session === null || !this.connected) {
      return;
    }
    // 切库路径以显式结果为准：命令已返回 OK，UI 不该再回头问 Router
    // （部分会话包装下 Router 的读取值与刚写入的值不一致）
    const actual: number = explicitDb >= 0 ? explicitDb : session.getRouter().currentDb();
    const changed: boolean = actual !== this.currentDb || force;
    this.currentDb = actual;
    this.serverActiveDb = actual;
    this.rebuildDbEntries();
    if (changed) {
      this.scanKeys(true);
      this.loadServerInfo(false);
    }
  }

  /** 用当前别名配置 + 概览快照重建选择器列表；键数未知时用 -1。 */
  private rebuildDbEntries(): void {
    const profile: ConnectionProfile | null = this.activeProfile();
    const aliases = normalizeDbAliases(profile === null ? undefined : profile.dbAliases);
    const counts = new Map<number, number>();
    const keyspaces = this.serverSnapshot.keyspaces;
    for (let i: number = 0; i < keyspaces.length; i++) {
      const entry: DbEntry | null = parseKeyspaceLine(keyspaces[i].db + ':' +
        'keys=' + keyspaces[i].keys.toString());
      if (entry !== null) {
        counts.set(entry.db, entry.keys);
      }
    }
    const session: RedisSession | null = this.session;
    const cluster: boolean = session !== null && session.getRouter().topology() === TOPO_CLUSTER;
    // 集群只有一个逻辑库：选择器里连 db1..db15 都不该出现，
    // 否则用户点完才发现「支持」是假的（Router 的 setCurrentDb 在集群下是空实现）。
    const maxDb: number = cluster ? 0 : 15;
    let entries: DbEntry[] = buildDbEntries(aliases, counts, this.currentDb, maxDb);
    if (cluster) {
      entries = entries.filter((entry: DbEntry) => entry.db === 0);
    }
    this.dbEntries = entries;
  }

  /** 别人抢到轻量浮层锁时收起库下拉（刷新菜单、右键菜单都走同一把锁）。 */
  private onActiveOverlayChanged(): void {
    if (this.activeOverlay !== OVERLAY_DB) {
      this.dbPickerOpen = false;
      this.consoleDbPickerOpen = false;
    }
  }

  /**
   * 量触发胶囊相对根页面的位置，把面板夹进视口。
   * 顶栏与终端共用同一份几何：锚点来源不同，宽度/高度/圆角完全一致。
   */
  private locateDbMenu(fromTop: boolean): void {
    let x: number = 8;
    let y: number = 42;
    try {
      const root: componentUtils.ComponentInfo = componentUtils.getRectangleById('app-root');
      const triggerId: string = fromTop ? 'topbar-db-trigger' : 'console-db-trigger';
      const trigger: componentUtils.ComponentInfo = componentUtils.getRectangleById(triggerId);
      x = px2vp(trigger.windowOffset.x - root.windowOffset.x);
      y = px2vp(trigger.windowOffset.y - root.windowOffset.y)
        + px2vp(trigger.size.height) + 4;
    } catch (err) {
      // 量不到就退回顶栏默认锚点，面板仍在视口内
    }
    this.dbMenuW = capOverlayWidth(W_DROPDOWN_DB, this.widthVp);
    const maxX: number = Math.max(8, this.widthVp - this.dbMenuW - 8);
    this.dbMenuX = Math.min(Math.max(8, x), maxX);
    this.dbMenuY = Math.max(0, y);
  }

  /** 顶栏与终端入口的统一开合：抢锁成功才展开，两处永不叠开。 */
  private toggleDbMenu(fromTop: boolean): void {
    const willOpen: boolean = fromTop ? !this.dbPickerOpen : !this.consoleDbPickerOpen;
    if (!willOpen) {
      this.dismissDbMenu();
      return;
    }
    if (!claimOverlay(OVERLAY_DB)) {
      return;
    }
    this.locateDbMenu(fromTop);
    this.dbPickerOpen = fromTop;
    this.consoleDbPickerOpen = !fromTop;
    this.rebuildDbEntries();
  }

  private dismissDbMenu(): void {
    this.dbPickerOpen = false;
    this.consoleDbPickerOpen = false;
    releaseOverlay(OVERLAY_DB);
  }

  /** 库面板高度：状态行可选，行高/间距/封顶全部引用 UiMetrics。 */
  private dbMenuHeight(): number {
    const rows: number = this.dbEntries.length + (this.dbSwitchStatus.length > 0 ? 1 : 0);
    if (rows <= 0) {
      return MENU_PAD_V;
    }
    return Math.min(rows * MENU_ROW_H + (rows - 1) * GAP_TIGHT + MENU_PAD_V, MENU_CAP_H);
  }

  /** 库面板内容：行高与间距由 UiMetrics 给定，16 库在面板内部滚动。 */
  @Builder
  dbDropdownContent() {
    Column({ space: GAP_TIGHT }) {
      if (this.dbSwitchStatus.length > 0) {
        Text(this.dbSwitchStatus)
          .fontSize(10)
          .fontColor($r('app.color.danger'))
          .width('100%')
          .height(MENU_ROW_H)
          .padding({ left: 8, right: 8 })
      }
      Scroll() {
        Column({ space: GAP_TIGHT }) {
          ForEach(this.dbEntries, (entry: DbEntry) => {
            Row({ space: 6 }) {
              Circle()
                .width(5)
                .height(5)
                .fill(entry.active
                  ? $r('app.color.accent') : $r('app.color.text_tertiary'))
              Text(entry.label())
                .fontSize(10)
                .fontColor(entry.active
                  ? $r('app.color.accent') : $r('app.color.text_primary'))
                .layoutWeight(1)
                .maxLines(1)
                .textOverflow({ overflow: TextOverflow.Ellipsis })
              if (entry.keys >= 0) {
                Text(entry.keys.toString())
                  .fontSize(9)
                  .fontColor($r('app.color.text_tertiary'))
              }
            }
            .width('100%')
            .height(MENU_ROW_H)
            .padding({ left: 8, right: 8 })
            .backgroundColor(entry.active
              ? $r('app.color.accent_soft') : Color.Transparent)
            .borderRadius(RADIUS_CONTROL)
            .onClick(() => this.switchDatabase(entry.db))
          }, (entry: DbEntry) => 'dbpick-' + entry.db.toString())
        }
        .width('100%')
      }
      .width('100%')
      .layoutWeight(1)
      .scrollBar(BarState.Auto)
    }
    .width('100%')
    .height('100%')
  }

  /**
   * 收敛的切库入口：提示符胶囊与顶栏选择器都必须走这里。
   * `SELECT` 失败时保持原状——提示符、键列表、概览一律不动，只显示错误。
   */
  private async switchDatabase(db: number): Promise<void> {
    const session: RedisSession | null = this.session;
    this.dismissDbMenu();
    if (session === null || !this.connected) {
      this.dbSwitchStatus = '未连接：无法切换库';
      return;
    }
    const router = session.getRouter();
    if (router.topology() === TOPO_CLUSTER && db !== 0) {
      this.dbSwitchStatus = '集群仅支持 db0，无法切换到 db' + db.toString();
      return;
    }
    if (db === router.currentDb()) {
      return;
    }
    this.dbSwitchStatus = '';
    try {
      // 必须走 Router：standalone 的 session.execute 直达连接队列，会绕过
      // nextDbAfter 的 SELECT 跟踪，Router 的库号就永远停在旧值
      const reply: RespValue = await session.getRouter().execute(['SELECT', db.toString()], 5000);
      if (!selectSucceeded(textOf(reply), reply instanceof RespErrorReply)) {
        this.dbSwitchStatus = '切换失败：服务端未确认 SELECT ' + db.toString();
        return;
      }
      // 回显提示符取切换前的库（命令是在旧库下发的），先抓再推进事实源
      const fromTag: string = this.consoleDbTag();
      // 显式推进事实源：不依赖 execute 内部的隐式 observe（会话包装会吃掉它）
      session.getRouter().setCurrentDb(db);
      // 终端/浏览切到仓颉引擎时，引擎会话是独立连接，切库必须同步过去
      if (this.cjConsoleId.length > 0) {
        cjSessionExecuteValue(this.cjConsoleId, 'SELECT', [db.toString()], 5000);
      }
      this.syncCurrentDb(true, db);
      this.pushConsole([textLine(fromTag + 'SELECT ' + db.toString(), 'cmd'),
        textLine('已切换到 db' + this.currentDb.toString(), 'note')]);
    } catch (err) {
      this.dbSwitchStatus = '切换失败：' + (err as Error).message;
    }
  }

  // ---------------------------------------------------------------- 文案

  /**
   * 终端回显与输入胶囊专用的提示符：固定 `dbN>`，不受连接别名影响。
   * consolePrompt() 保留给顶栏库选择器——那里别名能帮用户认出是哪个库。
   * 两处语义不同，不要合并。
   */
  private consoleDbTag(): string {
    return 'db' + this.currentDb.toString() + '>';
  }

  /** 启动加载快捷指令频次；失败不影响终端可用。 */
  private async loadShortcuts(): Promise<void> {
    try {
      const context: common.UIAbilityContext = getContext(this) as common.UIAbilityContext;
      this.shortcutStats = await ConsoleShortcutStore.load(context);
      this.consoleShortcuts = this.shortcutStats.top(5);
    } catch (err) {
      Logger.warn('快捷指令统计加载失败：' + (err as Error).message, 'data');
    }
  }

  /** 命令真正下发后累计频次；只记指令名，参数由模块内部归一丢弃。 */
  private recordShortcut(text: string): void {
    this.shortcutStats.record(text, systemDateTime.getTime());
    this.consoleShortcuts = this.shortcutStats.top(5);
    const context: common.UIAbilityContext = getContext(this) as common.UIAbilityContext;
    ConsoleShortcutStore.save(context, this.shortcutStats).catch((err: Error) => {
      Logger.warn('快捷指令统计保存失败：' + err.message, 'data');
    });
  }

  private consolePrompt(): string {
    if (!this.connected) {
      return 'redis';
    }
    const profile: ConnectionProfile | null = this.activeProfile();
    const aliases = normalizeDbAliases(profile === null ? undefined : profile.dbAliases);
    const alias: string | undefined = aliases.get(this.currentDb);
    if (alias !== undefined && alias.length > 0) {
      return alias + '（db' + this.currentDb.toString() + '）';
    }
    return 'db' + this.currentDb.toString();
  }

  private crumbText(): string {
    if (this.tab === 'settings') {
      return '设置';
    }
    if (this.tab === 'terminal') {
      return '终端';
    }
    if (this.tab === 'pubsub') {
      return '订阅 / 发布';
    }
    if (this.plan.columns === 1) {
      if (this.screen === SCREEN_CONNS) {
        return '连接';
      }
      // 值页顶栏保持显示连接名，而不是切成当前键名：键名在下方标题行已完整给出，
      // 顶栏的职责是回答「连的是谁」；两处都摆同一个长键名只会重复又挤爆顶栏。
    }
    if (this.connTab === 'server') {
      return '概览';
    }
    const profile: ConnectionProfile | null = this.activeProfile();
    // 顶栏跟着用户改过的名字走；地址仍保留在连接列表的摘要行里
    let text: string = profile === null ? '键'
      : connectionDisplayName(profile.name, profile.host, profile.port) + ' · ' +
        breakpointLabel(this.plan.breakpoint);
    if (this.demo) {
      text = text + ' · 演示';
    }
    return text;
  }

  private statusText(): string {
    if (this.stressNote.length > 0 && this.demo) {
      return this.stressNote;
    }
    // 阶段先于布尔：重连中 / 已断开的 connected 都还是 true，先看它就把
    // 「已经连不上了」报成「已连接」，用户会照着这个绿点继续敲命令
    if (this.connPhase === CONN_RECONNECTING) {
      return '重连中';
    }
    if (this.connPhase === CONN_CLOSED) {
      return '已断开';
    }
    if (this.connected) {
      return '已连接';
    }
    if (this.entries.length === 0) {
      return '无连接';
    }
    return this.connStatus;
  }

  private railItems(): RailItem[] {
    return [
      new RailItem('conns', '⇄', '连接'),
      new RailItem('terminal', '›_', '终端'),
      // 订阅图标由 ShellParts.navIcon 用 BroadcastIcon 自绘：对称广播信号
      new RailItem('pubsub', '◎', '订阅'),
      // 设置的齿轮由 ShellParts.navGlyph 用 sys.symbol.gearshape 渲染：
      // Unicode ⚙ 加 U+FE0E 也压不住系统 emoji 字体（会渲染成彩色/实心
      // 字形），SymbolGlyph 才能与 ⇄ ›_ 保持同一套单色细线风格
      new RailItem('settings', '⚙', '设置')
    ];
  }

  // ---------------------------------------------------------------- 视图

  @Builder
  connPane() {
    ConnPane({
      entries: this.entries,
      activeId: this.activeId,
      expandedFolders: this.expandedFolders,
      folders: this.folders,
      nodes: this.nodes,
      compact: this.plan.columns === 1,
      bottomInset: this.plan.columns === 1 ? DOCK_INSET + this.avoidBottom : 0,
      onSelect: (id: string) => this.selectConnection(id),
      onRetry: (id: string) => this.retryConnection(id),
      onRemove: (id: string) => {
        this.removeConnection(id);
      },
      onCreate: (host: string, port: number, db: number, topology: string, masterName: string,
        password: string, name: string, tls: boolean, caPem: string) => {
        this.createConnection(host, port, db, topology, masterName, password, name, tls, caPem);
      },
      onUpdate: (id: string, host: string, port: number, db: number, topology: string,
        masterName: string, password: string, name: string, tls: boolean, caPem: string) => {
        this.updateConnection(id, host, port, db, topology, masterName, password, name, tls, caPem);
      },
      onToggleFolder: (id: string) => {
        this.toggleFolder(id);
      },
      onCreateFolder: (name: string, parentId: string) => {
        this.createFolder(name, parentId);
      },
      onRenameFolder: (id: string, name: string) => {
        this.renameFolderById(id, name);
      },
      onDeleteFolder: (id: string, withChildren: boolean) => {
        this.deleteFolderById(id, withChildren);
      },
      onMoveNode: (fromId: string, toParentId: string, beforeId: string) => {
        this.reorderNode(fromId, toParentId, beforeId);
      },
      onOpenConnInfo: (entry: ConnEntry, triggerId: string) => {
        this.connInfoEntry = entry;
        this.connInfoRestoreId = triggerId;
      }
    })
  }

  @Builder
  connInfoContent(entry: ConnEntry) {
    Column({ space: 8 }) {
      ForEach(entry.tooltipRows(), (row: ConnTipRow) => {
        Row({ space: 8 }) {
          Text(row.label)
            .fontSize(scaledFont(10.5, this.infoFontScale))
            .fontColor($r('app.color.text_secondary'))
            .width(LABEL_COL_W)
          Text(row.value)
            .fontSize(scaledFont(10.5, this.infoFontScale))
            .fontColor($r('app.color.text_primary'))
            .layoutWeight(1)
            .copyOption(CopyOptions.LocalDevice)
        }
        .width('100%')
        .alignItems(VerticalAlign.Top)
      }, (row: ConnTipRow) => row.label)
    }
    .width('100%')
  }

  /**
   * 连接信息卡挂在根 Stack 最后一层：ModalCard 的遮罩相对父容器 100%，
   * 原先挂在 ConnPane 内只盖一栏，三栏下另外两栏仍能点，是焦点穿透。
   */
  @Builder
  connInfoOverlayPane() {
    if (this.connInfoEntry !== null) {
      ModalCard({
        title: '连接信息',
        desiredWidth: W_DIALOG_SMALL,
        closeButtonId: 'conn-info-close',
        restoreFocusId: this.connInfoRestoreId,
        content: () => {
          this.connInfoContent(this.connInfoEntry!)
        },
        onDismiss: () => {
          this.connInfoEntry = null;
        }
      })
    }
  }

  @Builder
  keyPane() {
    KeyPane({
      source: this.source,
      total: this.keysTotal,
      selectedKey: this.selectedKey,
      loading: this.keysLoading,
      demo: this.demo,
      eof: this.eof,
      filter: this.keyFilter,
      readOnly: this.currentReadOnly,
      restoreIndex: this.keyScrollIndex,
      bottomInset: this.plan.columns === 1 ? DOCK_INSET + this.avoidBottom : 0,
      treeMode: this.treeMode,
      expandedPaths: this.expandedPaths,
      error: this.keysError,
      emptyTitle: this.connected ? '这个实例还没有键' : '还没有可浏览的键',
      emptyDetail: this.connected
        ? '当前库为空。写入键后刷新即可看到；也可以到「设置 › 诊断」里用 10 万行演示数据检查长列表。'
        : '连接一个 Redis 实例后，键列表会显示在这里。',
      onSelect: (key: string) => this.selectKey(key),
      onRefresh: () => {
        if (this.demo) {
          return;
        }
        // 连接断了时「重试」的意义是重连，而不是对着一条死连接再发一次 SCAN
        if (!this.connected && this.activeId.length > 0) {
          this.retryConnection(this.activeId);
          return;
        }
        this.scanKeys(true);
      },
      onLoadMore: () => {
        this.scanKeys(false);
      },
      onScrollTop: (first: number) => {
        this.keyScrollIndex = first;
        this.source.model.rememberAnchor(first);
      },
      onTreeModeChange: (enabled: boolean) => {
        this.treeMode = enabled;
        if (enabled && this.expandedPaths.length === 0) {
          this.expandedPaths = defaultExpanded(this.source.model.all());
        }
      },
      onExpandChange: (paths: string[]) => {
        this.expandedPaths = paths;
      },
      onDeleteKey: (key: string) => {
        this.confirmDeleteKey(key);
      },
      onFilterChange: (text: string) => {
        this.onKeyFilterChange(text);
      }
    })
  }

  @Builder
  valuePane() {
    ValuePane({
      keyName: this.selectedKey,
      keyType: this.keyType,
      detectedType: this.detectedType,
      ttlText: this.ttlText,
      connected: this.connected,
      demo: this.demo,
      readOnly: this.currentReadOnly,
      refreshSeconds: this.refreshSeconds,
      refreshLeft: this.refreshLeft,
      refreshPaused: this.refreshPaused,
      refreshPulse: this.refreshPulse,
      meta: this.keyMeta,
      valueView: this.valueView,
      valueEpoch: this.valueEpoch,
      formatState: this.formatState,
      status: this.valueLoading ? '读取中…' : this.valueStatus,
      monoSize: this.activeMonoSize,
      timeMode: this.timeDisplayPref,
      binaryDisplay: this.binaryDisplayPref,
      nowMs: this.nowMs,
      valuePage: this.valuePage,
      onSwitchView: (id: string) => {
        this.switchValueView(id);
      },
      onSelectLayer: (layer: number) => {
        this.selectLayer(layer);
      },
      onRemember: (scope: string) => {
        this.rememberView(scope);
      },
      onLoadMore: () => {
        this.loadMoreValue();
      },
      onLoadAll: () => {
        this.loadAllValue();
      },
      onRefresh: () => {
        // 手动刷新顺手重置倒计时，避免刚点完就立刻又自动刷一次。
        this.refreshLeft = this.refreshSeconds > 0 ? this.refreshSeconds : 0;
        this.refreshValue(false);
      },
      onSetRefresh: (seconds: number) => {
        this.setRefreshInterval(seconds);
      },
      onDeleteKey: () => {
        this.confirmDeleteKey(this.selectedKey);
      },
      onValueQuery: (match: string) => {
        this.valueQuery(match);
      },
      onValuePage: (offset: number) => {
        this.valuePageTo(offset);
      },
      onInspectValue: (title: string, raw: string) => {
        this.valueOverlay.openInspect(title, raw);
        this.setDockHidden(true);
      },
      onOpenWholeEdit: (raw: string) => {
        this.openWholeEdit(raw);
      },
      onOpenRowEdit: (kind: string, field: string, value: string,
        index: number, rowId: string) => {
        this.openRowEdit(kind, field, value, index, rowId);
      }
    })
  }

  /**
   * 全局值浮层：挂在根 Stack 最后一层，覆盖三栏、顶栏与 dock。
   * 值页只发请求，浮层状态和写命令回传都收在这里。
   */
  @Builder
  valueOverlayPane() {
    ValueOverlay({
      model: this.valueOverlay,
      monoSize: this.activeMonoSize,
      onSaveEdit: (text: string) => {
        this.valueOverlay.close();
        this.editValue = text;
        this.commitEdit();
      },
      onCancelEdit: () => {
        this.valueOverlay.close();
        this.editing = false;
        this.editKind = '';
        this.editRowId = '';
        this.valueStatus = '已取消：未提交修改';
      },
      onFieldChange: (value: string) => {
        this.editField = value;
        this.valueOverlay.editField = value;
      },
      onLatChange: (value: string) => {
        this.editLat = value;
        this.valueOverlay.editLat = value;
      },
      onIndexChange: (index: number) => {
        this.editIndex = index;
        this.valueOverlay.editIndex = index;
      },
      onPlainValueChange: (value: string) => {
        this.editValue = value;
        this.valueOverlay.editDraft = value;
      },
      onInspectClose: () => {
        this.setDockHidden(false);
      }
    })
  }

  /**
   * 连接工作区的子页面切换：键 | 服务器。
   *
   * 键与服务器都是「连接」的子页面，不占导航栏；进入哪条连接由
   * selectConnection/enterKeys 决定，这里只负责在两个子页面之间切换。
   */
  /**
   * 连接工作区子页签：与订阅页「频道 / Stream」同一套铺满双 pill 语言。
   * 选中态用实色 surface step + 发丝描边，不再用 200vp 轨道 + 滑动垫。
   */
  @Builder
  connSubTab(label: string, target: string) {
    Text(label)
      .fontSize(scaledFont(12, this.infoFontScale))
      .fontColor(this.connTab === target
        ? $r('app.color.text_primary') : $r('app.color.text_secondary'))
      .padding({ left: 16, right: 16, top: 4, bottom: 4 })
      .borderRadius(RADIUS_CONTROL)
      .backgroundColor(this.connTab === target
        ? $r('app.color.bg_surface') : Color.Transparent)
      .border({ width: this.connTab === target ? 1 : 0,
        color: $r('app.color.border_default') })
      .onClick(() => {
        this.connTab = target;
      })
  }

  @Builder
  connSubTabs() {
    Row({ space: 4 }) {
      this.connSubTab('概览', 'server')
      this.connSubTab('键', 'keys')
    }
    .width('100%')
    .padding({ left: 12, right: 12, top: 8, bottom: 8 })
    .backgroundColor($r('app.color.bg_surface_tertiary'))
  }

  /**
   * 服务器数据采集：一条 INFO 覆盖身份/内存/统计/Keyspace/复制/持久化，
   * 2 秒周期只多取 DBSIZE（INFO 不可用时作为降级数据）；命令数与键数无关。
   */
  private async loadServerInfo(sample: boolean): Promise<void> {
    const session: RedisSession | null = this.session;
    if (session === null || !this.connected) {
      this.serverStatus = '未连接：先连上一个实例再查看概览信息';
      return;
    }
    const seq: number = this.infoSeq + 1;
    this.infoSeq = seq;
    this.serverLoading = true;
    try {
      const reply: RespValue = await this.serverCommand(['INFO'], 5000, session);
      if (seq !== this.infoSeq) {
        return;
      }
      const text: string = textOf(reply);
      this.serverSnapshot = parseInfo(text);
      // 概览页本来就要取 INFO，顺手把连接列表悬浮卡片的信息刷新掉
      const active: ConnEntry | null = this.entryOf(this.sessionId);
      if (active !== null &&
        active.applyServerInfo(this.serverSnapshot.version,
          this.serverSnapshot.role, this.serverSnapshot.mode)) {
        this.syncEntries();
      }
      // 概览高亮读 UI 事实源，别再问 Router：切库已成功时 Router 的隐式
      // 跟踪可能仍停在旧库，周期刷新会把刚高亮的新库又改回去
      this.serverActiveDb = this.currentDb;
      this.rebuildDbEntries();
      this.serverStatus = '';
      if (sample) {
        const trend: ServerTrend = new ServerTrend(30);
        for (let i: number = 0; i < this.serverTrend.size(); i++) {
          trend.push(this.serverTrend.all()[i]);
        }
        trend.push(new TrendSample(this.serverSnapshot.usedMemory,
          numericOf(this.serverSnapshot.value('Stats', 'instantaneous_ops_per_sec')),
          systemDateTime.getTime()));
        this.serverTrend = trend;
      }
    } catch (err) {
      if (seq !== this.infoSeq) {
        return;
      }
      const reason: string = infoBlockReason((err as Error).message);
      this.serverStatus = reason.length > 0 ? reason : 'INFO 读取失败：' + (err as Error).message;
    }
    try {
      const size: RespValue = await this.serverCommand(['DBSIZE'], 3000, session);
      if (seq === this.infoSeq && size instanceof RespInteger) {
        this.dbSize = size.value;
      }
    } catch (err) {
      if (seq === this.infoSeq) {
        this.dbSize = -1;
      }
    }
    const profile: ConnectionProfile | null = this.activeProfile();
    if (profile !== null && profile.topology === TOPO_CLUSTER) {
      try {
        const nodes: RespValue = await this.serverCommand(['CLUSTER', 'NODES'], 5000, session);
        if (seq === this.infoSeq) {
          this.serverNodes = parseClusterNodes(textOf(nodes));
        }
      } catch (err) {
        if (seq === this.infoSeq) {
          this.serverNodes = [];
        }
      }
    } else if (seq === this.infoSeq) {
      this.serverNodes = [];
    }
    if (seq === this.infoSeq) {
      this.serverLoading = false;
    }
  }

  private startServerTrend(): void {
    this.stopServerTrend();
    if (!this.connected || !this.pageVisible) {
      return;
    }
    this.serverTimer = setInterval(() => {
      if (this.connTab === 'server' && this.pageVisible) {
        this.loadServerInfo(true);
      }
    }, 2000);
  }

  private stopServerTrend(): void {
    if (this.serverTimer >= 0) {
      clearInterval(this.serverTimer);
      this.serverTimer = -1;
    }
  }

  /** 服务器子页面：仪表盘 + Keyspace + 复制/持久化 + Cluster 节点。 */
  @Builder
  serverPane() {
    ServerPane({
      connected: this.connected,
      snapshot: this.serverSnapshot,
      trend: this.serverTrend,
      status: this.serverStatus,
      dbSize: this.dbSize,
      activeDb: this.serverActiveDb,
      clusterNodes: this.serverNodes,
      loading: this.serverLoading,
      onRefresh: () => this.loadServerInfo(false)
    })
  }

  @Builder
  destBuilder(name: string) {
    NavDestination() {
      if (name === SCREEN_KEYS) {
        Column() {
          this.connSubTabs()
          Column() {
            if (this.connTab === 'keys') {
              Column() {
                this.keyPane()
              }
              .width('100%')
              .height('100%')
              .transition(this.paneTransition())
            } else {
              Column() {
                this.serverPane()
              }
              .width('100%')
              .height('100%')
              .transition(this.paneTransition())
            }
          }
          .width('100%')
          .layoutWeight(1)
        }
        .width('100%')
        .height('100%')
      } else {
        Column() {
          this.valuePane()
        }
        .width('100%')
        .height('100%')
      }
    }
    .hideTitleBar(true)
    .onBackPressed(() => {
      this.goBack();
      return true;
    })
  }

  @Builder
  keysWorkspace() {
    if (this.plan.columns === 1) {
      Navigation(this.pathStack) {
        Column() {
          this.connPane()
        }
        .width('100%')
        .height('100%')
      }
      .navDestination(this.destBuilder)
      .mode(NavigationMode.Stack)
      .hideTitleBar(true)
      .layoutWeight(1)
      .width('100%')
    } else {
      Stack({ alignContent: Alignment.TopStart }) {
        Row() {
          if (this.plan.showConns) {
            Column() {
              this.connPane()
            }
            .width(this.connsWidth)
            .height('100%')
            if (this.plan.splittable) {
              SplitHandle({
                handleId: 'split-conns',
                paneWidth: this.connsWidth,
                onResize: (width: number) => this.dragConns(width)
              })
            }
          }
          if (this.connTab === 'server') {
            // 服务器子页面：独占连接列表右侧的全部空间，不需要键/值两栏
            Column() {
              this.connSubTabs()
              Column() {
                this.serverPane()
              }
              .width('100%')
              .layoutWeight(1)
            }
            .layoutWeight(1)
            .height('100%')
            .transition(this.paneTransition())
          } else {
            if (this.plan.showKeys) {
              Column() {
                this.connSubTabs()
                Column() {
                  this.keyPane()
                }
                .width('100%')
                .layoutWeight(1)
              }
              .width(this.keysWidth)
              .height('100%')
              .transition(this.paneTransition())
              if (this.plan.splittable) {
                SplitHandle({
                  handleId: 'split-keys',
                  paneWidth: this.keysWidth,
                  onResize: (width: number) => this.dragKeys(width)
                })
              }
            }
            if (this.plan.showValue) {
              Column() {
                this.valuePane()
              }
              .layoutWeight(1)
              .height('100%')
              .transition(this.paneTransition())
            }
          }
        }
        .width('100%')
        .height('100%')

        if (this.drawerOpen) {
          Row() {
            Column() {
              this.connPane()
            }
            .width(300)
            .height('100%')
            .shadow({ radius: 16, color: '#33000000', offsetX: 4 })

            Column()
              .layoutWeight(1)
              .height('100%')
              .backgroundColor('#44000000')
              .onClick(() => this.drawerOpen = false)
          }
          .width('100%')
          .height('100%')
        }
      }
      .width('100%')
      .height('100%')
    }
  }

  @Builder
  otherWorkspace() {
    if (this.tab === 'settings') {
      Column() {
        SettingsPane({
          themeMode: this.themeMode,
          activeConnId: this.sessionId,
          readOnly: this.currentReadOnly,
          engineCangjie: this.engineCangjie,
          onEngine: (enabled: boolean) => {
            this.engineCangjie = enabled;
            this.closeCjConsole();
            if (!enabled || !this.connected) {
              return;
            }
            const entry: ConnEntry | null = this.entryOf(this.activeId);
            if (entry === null) {
              return;
            }
            const options: ConnectionOptions = new ConnectionOptions(entry.profile.host, entry.profile.port);
            entry.profile.applyTo(options);
            ProfileStore.password(entry.profile).then((credential: string) => {
              options.password = credential;
              this.openCjConsole(options);
            }).catch(() => {
            });
          },
          onReadOnly: (enabled: boolean) => {
            if (enabled) {
              AlertDialog.show({
                title: '开启只读模式',
                message: '开启后未提交的内容将失效，本连接的全部写命令会被拦截。是否继续？',
                primaryButton: {
                  value: '取消',
                  action: () => {
                    if (this.sessionId.length > 0) {
                      SettingsStore.update(KEY_READ_ONLY, 'false', this.sessionId);
                    }
                  }
                },
                secondaryButton: {
                  value: '确认开启',
                  action: () => {
                    this.currentReadOnly = true;
                    setReadOnlyGuard(true);
                    if (this.cjConsoleId.length > 0) {
                      cjSessionSetReadOnlyValue(this.cjConsoleId, true);
                    }
                    this.editing = false;
                    this.refreshValue(true);
                  }
                }
              });
            } else {
              this.currentReadOnly = false;
              setReadOnlyGuard(false);
              if (this.cjConsoleId.length > 0) {
                cjSessionSetReadOnlyValue(this.cjConsoleId, false);
              }
              this.refreshValue(true);
            }
          },
          widthVp: this.widthVp,
          breakpoint: this.plan.breakpoint,
          deviceLabel: this.deviceKind,
          section: this.settingsSection,
          onSectionChange: (target: string) => {
            this.settingsSection = target;
          },
          onEdge: (atTop: boolean, atBottom: boolean) => {
            this.settingsAtTop = atTop;
            this.settingsAtBottom = atBottom;
          },
          onTheme: (mode: string) => {
            this.themeMode = mode;
            const context: common.UIAbilityContext = getContext(this) as common.UIAbilityContext;
            // 跟随系统档跳过立即同步：此刻 systemDark 是滞后旧值，等
            // onConfigurationUpdate 广播按真值同步（同 cycleTheme）
            applyTheme(context, mode, this.systemDark(), mode !== THEME_SYSTEM);
            AppStorage.setOrCreate('appThemeMode', mode);
            SettingsStore.update(KEY_THEME, mode);
            ThemeStore.save(context, mode);
          },
          onStressDemo: () => this.runStress(),
          activeHost: this.activeProfile() === null ? '' : (this.activeProfile() as ConnectionProfile).host,
          activePort: this.activeProfile() === null ? 6379 : (this.activeProfile() as ConnectionProfile).port,
          activeDb: this.currentDb,
          activeTopology: this.activeProfile() === null
            ? '' : (this.activeProfile() as ConnectionProfile).topology,
          activeConnected: this.connected,
          profileCount: this.entries.length,
          onExportConfig: () => {
            this.exportConfig();
          },
          onImportConfig: (text: string) => {
            this.importConfig(text);
          },
          onClearCredentials: () => this.clearCredentials()
        })
      }
      .width('100%')
      .height('100%')
      .transition(this.paneTransition())
    } else if (this.tab === 'pubsub') {
      Column() {
        PubSubPane({
          optionsProvider: (): Promise<ConnectionOptions> => this.pubsubOptions(),
          connected: this.connected && this.connPhase === CONN_CONNECTED,
          columns: this.plan.columns,
          bottomInset: this.consoleInset(),
          currentDb: this.currentDb,
          connectionKey: this.pubsubConnectionKey(),
          engineCangjie: this.engineCangjie,
          execute: (args: string[]): Promise<string> => this.pubsubExecute(args),
          executeRaw: (args: string[]): Promise<RespValue> => this.pubsubExecuteRaw(args)
        })
      }
      .width('100%')
      .height('100%')
      .transition(this.paneTransition())
    } else {
      Column() {
        ConsolePane({
          lines: this.consoleLines,
          connected: this.connected,
          prompt: this.consoleDbTag(),
          shortcuts: this.consoleShortcuts,
          busy: this.consoleBusy,
          history: this.consoleHistory,
          bottomInset: this.consoleInset(),
          dbEntries: this.dbEntries,
          dbPickerOpen: this.consoleDbPickerOpen,
          dbSwitchStatus: this.dbSwitchStatus,
          onPickDb: (db: number) => this.switchDatabase(db),
          onToggleDbPicker: () => this.toggleDbMenu(false),
          onComplete: (text: string) => this.completeConsole(text),
          onSubmit: (text: string) => {
            this.runConsole(text);
          }
        })
      }
      .width('100%')
      .height('100%')
      .transition(this.paneTransition())
    }
  }

  build() {
    Stack({ alignContent: Alignment.TopStart }) {
      // 状态栏区域与顶栏同色：全屏布局下避让区透出的是根背景 bg_page（灰），
      // 与紧贴其下的白色顶栏之间会形成一条明显色带；垫一层 bg_surface 让
      // 状态栏和标题栏连成一体。深色主题同理（#0E1014 vs #171A20）。
      Column()
        .width('100%')
        .height(this.avoidTop)
        .backgroundColor($r('app.color.bg_surface'))
        .hitTestBehavior(HitTestMode.None)

      Column() {
        // 顶栏单独提层级：库选择器的下拉面板会溢出 48vp 顶栏，
        // 若不抬升就会被下面的内容区盖住（zIndex 只在同父兄弟间生效）
        Stack() {
          TopBar({
          crumb: this.crumbText(),
          status: this.statusText(),
          statusOk: this.connected && this.connPhase === CONN_CONNECTED,
          themeGlyph: themeGlyph(this.activeThemeMode()),
          themeLabel: this.plan.columns === 1 ? '' : themeModeLabel(this.activeThemeMode()),
          readOnly: this.currentReadOnly,
          canBack: this.canBack,
          connected: this.connected,
          dbLabel: this.consolePrompt(),
          dbEntries: this.dbEntries,
          dbPickerOpen: this.dbPickerOpen,
          dbSwitchStatus: this.dbSwitchStatus,
          onPickDb: (db: number) => this.switchDatabase(db),
          onToggleDbPicker: () => this.toggleDbMenu(true),
          onBack: () => this.goBack(),
          onTheme: () => this.cycleTheme()
          })
        }
        .width('100%')
        .zIndex(30)

      if (this.loadError.length > 0) {
        ErrorBanner({
          text: this.loadError,
          actionText: '重新读取',
          onAction: () => {
            this.loadProfiles();
          }
        })
      }

      Row() {
        if (this.plan.columns > 1) {
          AppRail({
            items: this.railItems(),
            active: this.tab,
            labels: this.plan.railLabels,
            onPick: (id: string) => this.pickTab(id)
          })
        }

        Column() {
          if (this.tab === 'conns') {
            Column() {
              this.keysWorkspace()
            }
            .width('100%')
            .height('100%')
            .transition(this.paneTransition())
          } else {
            Column() {
              this.otherWorkspace()
            }
            .width('100%')
            .height('100%')
            .transition(this.paneTransition())
          }
        }
        .layoutWeight(1)
        .height('100%')
      }
      .width('100%')
      .layoutWeight(1)
      // 全局竖滑检测挂触摸事件而不是 PanGesture：触摸不参与手势竞争，
      // 列表滚动不被打断；方向判定见 globalTouch（30vp 过阈值即生效，
      // 一次触摸只判一次）。这是竖滑唯一的判定入口，不再并行监听
      // 手势或滚动事件——多个事件源对同一个动作各自表态只会互相冲突。
      .onTouch((event: TouchEvent) => this.globalTouch(event))
      // 横滑用默认排他识别：列表行内的左滑删除（swipeAction）优先消费，
      // 空白区域或非列表区的横滑才切栏目/tab
      .gesture(PanGesture({ fingers: 1, direction: PanDirection.Horizontal, distance: 24 })
        .onActionEnd((event: GestureEvent) => this.handleHorizontalSwipe(event.offsetX, event.offsetY)))

    }
    .width('100%')
    .height('100%')
    // 沉浸式避让放在这一层（而不是根 Stack）：根 Stack 不能有 padding，
    // 否则顶部同色条会被一起推下去，状态栏区域就又露出 bg_page 了。
    // 底部只补偿键盘、不补偿触控条——页面本身的背景要一直铺到物理底边，
    // 触控条区域才和页面主体同色（补偿触控条会露出一截根背景，形成色带）；
    // dock 与列表末项的间隙由 bottomInset(+avoidBottom) 负责。
    //
    // 键盘避让已在 setupKeyboardMode 里关掉系统的自动补偿：窗口不再随键盘
    // 缩放，这里补的 kbPad 是唯一的一份，输入框才会正好停在键盘上沿。
    .padding({ top: this.avoidTop, bottom: this.kbPad })

    // 悬浮导航叠在内容之上：内容从半透明玻璃后面透上来，才是沉浸光感。
    // 外层 Column 铺满并用 End 对齐把胶囊推到底部；hitTest 透明让空白区域
    // 的触摸落到下面的列表上，只有胶囊本身接收点击。
    // 上滑隐藏 / 下滑唤出：位移 + 透明度一起用弹簧曲线过渡，Q 弹进出。
    if (this.plan.columns === 1) {
      Column() {
        AppTabBar({
          items: this.railItems(),
          active: this.tab,
          onPick: (id: string) => this.pickTab(id)
        })
      }
      .width('100%')
      .height('100%')
      .justifyContent(FlexAlign.End)
      // 只补触控条时的落点是胶囊下沿；键盘弹起时窗口不再缩，dock 需要自己
      // 抬到键盘之上（它此刻由 setDockHidden 整个收走，保留这一项是为了
      // 键盘收起动画那一帧不出现「胶囊从键盘后面滑出」的错位）。
      .padding({ bottom: this.avoidBottom + this.kbPad })
      // 隐藏态退出命中：translate/opacity 只是视觉位移，胶囊滑出动画途中
      // 仍悬在屏幕底部边缘，落点碰上半隐的胶囊会被 glassDock 的 onTouch
      // 捕获，松手时 selectAt 按落点误切 tab。None 让隐藏层的滑动直接
      // 穿透到内容层，显隐手势在底部区域也照常工作。
      .hitTestBehavior(this.dockHidden ? HitTestMode.None : HitTestMode.Transparent)
      .translate({ y: this.dockHidden ? 180 : 0 })
      .opacity(this.dockHidden ? 0 : 1)
      .animation({ curve: curves.springMotion(0.30, 0.62) })
    }

    // 库下拉挂根页面：透明点击层覆盖整窗，点外部即关；顶栏与终端共用
    // 同一个面板实例，几何和互斥因此天然一致，不会一处 190 一处 100%。
    if (this.dbPickerOpen || this.consoleDbPickerOpen) {
      DropdownPanel({
        panelWidth: this.dbMenuW,
        panelHeight: this.dbMenuHeight(),
        anchorX: this.dbMenuX,
        anchorY: this.dbMenuY,
        radius: RADIUS_CARD,
        content: () => {
          this.dbDropdownContent()
        },
        onDismiss: () => this.dismissDbMenu()
      })
    }

    // 全局浮层放在根 Stack 最后：不受第三栏边界、Scroll 裁剪或 dock 层级影响。
    this.valueOverlayPane()
    this.connInfoOverlayPane()
  }
  .width('100%')
  .height('100%')
  .id('app-root')
  .backgroundColor($r('app.color.bg_page'))
    // 背景铺满整屏（含系统状态栏与智能触控条区域）；避让 padding 在内容
    // 层上，根节点不加——顶部同色条要贴到物理屏幕最上沿
    // 没有焦点就拿不到任何按键：页面根节点必须显式要焦点，
    // 否则 Ctrl+K 这类全局快捷键在「没点过任何控件」时完全无效
    .focusable(true)
    .defaultFocus(true)
    .onKeyEvent((event: KeyEvent) => {
      if (event.type !== KeyType.Down) {
        return;
      }
      const ctrl: boolean = modifierPressed(event, ['Ctrl', 'CTRL']);
      const meta: boolean = modifierPressed(event, ['Meta', 'META', 'Cmd']);
      const shift: boolean = modifierPressed(event, ['Shift', 'SHIFT']);
      const action: string = shortcutOf(event.keyCode, ctrl, meta, shift);
      if (action === ACT_NONE) {
        return;
      }
      // 浮层打开时 Ctrl+K/F/R 会切走底层页面，关掉浮层后上下文全错；
      // 只留 Esc 走逐层退出（卡片内的 Esc 由 ModalCard 自己吞掉）。
      if (hasOpenModal() || this.activeOverlay !== OVERLAY_NONE) {
        if (action !== ACT_BACK) {
          return;
        }
      }
      if (action === ACT_TERMINAL) {
        this.pickTab('terminal');
      } else if (action === ACT_BACK) {
        this.goBack();
      } else if (action === ACT_REFRESH) {
        if (this.tab === 'conns' && this.connTab === 'keys') {
          this.resetKeys();
        }
      } else if (action === ACT_SEARCH) {
        // Ctrl+K / Ctrl+F 语义是「进入当前连接的键列表」；没有连接就不动
        if (this.activeId.length > 0) {
          this.enterKeys(this.activeId, 'keys');
        }
      }
    })
    .onAreaChange((oldArea: Area, newArea: Area) => {
      const width: number = Number(newArea.width);
      if (isFinite(width) && width > 0 && Math.abs(width - this.widthVp) > 0.5) {
        this.widthVp = width;
        // 弹窗在打开前据此夹宽度；CustomDialogController 的 width 构造后不可改
        AppStorage.setOrCreate<number>(VIEWPORT_WIDTH_KEY, width);
        if (this.plan.columns === 1 && breakpointOf(width) !== BP_COMPACT) {
          // 变宽后多栏同时可见，栈里的层级不再需要，但选中项要留着
          this.pathStack.clear();
        }
        this.refreshPlan();
      }
    })
  }
}
