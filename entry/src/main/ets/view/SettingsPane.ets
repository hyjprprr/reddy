import { FONT_SCALE_KEY, scaledFont } from '../format/FontScale';
import common from '@ohos.app.ability.common';
import { breakpointLabel } from '../shell/Breakpoints';
import { shortcutHint, ACT_BACK, ACT_REFRESH, ACT_SEARCH, ACT_TERMINAL } from '../shell/Shortcuts';
import { themeModes, themeModeLabel } from '../theme/ThemeMode';
import { Logger } from '../common/logger/Logger';
import { DiagPane } from './DiagPane';
import { LogView } from './LogView';
import { motion } from '@kit.MultimodalAwarenessKit';
import { curves } from '@kit.ArkUI';
import { notifyAction, toastDone, toastFail } from './ActionToast';
import { abilityAccessCtrl, Permissions } from '@kit.AbilityKit';
import { GripStore, GRIP_ENABLED_STORAGE_KEY } from '../storage/GripStore';
import { deviceInfo } from '@kit.BasicServicesKit';
import BuildProfile from '../../../../build/default/generated/profile/default/BuildProfile';
import { SettingsStore } from '../service/settings/SettingsStore';
import {
  KEY_MONO_FONT, KEY_TIME_DISPLAY, KEY_BINARY_DISPLAY, KEY_DANGER_CONFIRM,
  KEY_REFRESH_INTERVAL, KEY_PROBE_BYTES, KEY_VIEW_BYTES, KEY_HARD_BYTES,
  KEY_SESSION_EXEMPT, KEY_READ_ONLY, KEY_ENGINE, appearanceKeys
} from '../service/settings/SettingsModel';
import {
  REFRESH_MAX_SECONDS, parseRefreshSeconds, refreshLabel, isPreset
} from '../service/settings/RefreshInterval';
import { formatBytes } from '../format/Limits';
import { DANGEROUS_LABELS } from '../domain/policy/CommandPolicy';
import pasteboard from '@ohos.pasteboard';
import { connection } from '@kit.NetworkKit';
import { LogCenter, LogEntry } from '../common/logger/LogCenter';
import { buildDiagnostics, DiagnosticInput, stampOf } from '../format/Diagnostics';
import { IssueItem, IssueFeedResult, ISSUES_URL, formatIssueTime } from '../data/IssueFeed';
import { fetchIssues } from '../service/feedback/IssueService';
import { CONTROL_H, RADIUS_CONTROL, RADIUS_CARD } from './UiMetrics';

/** 反馈入口：GitHub Issues 页面。 */
const ISSUE_URL: string = ISSUES_URL;
/** 项目主页：关于页展示并可直接打开。 */
const REPO_URL: string = 'https://github.com/hyjprprr/reddy';
/** 授权：MIT License。 */
const LICENSE_LINE: string = 'MIT License';

/** 栏目滑块几何：栏目列宽 88、左右内边距 6，条目高 34、间距 4。 */
const SEC_NAV_W: number = 88;
const SEC_NAV_PAD: number = 6;
const SEC_ITEM_H: number = 34;
const SEC_GAP: number = 4;
const SEC_COUNT: number = 5;
/** 栏目列底部留白：条目贴底布局（拇指友好），滑块 y 由列高反推。 */
const SEC_BOTTOM_PAD: number = 130;

/**
 * 设置页。
 *
 * 设置收敛为四个子栏目：常规（外观/快捷键/窗口）、诊断（自检与压测，
 * 从导航栏收编进来）、反馈（跳 GitHub Issues）、关于（授权与依赖）。
 * 栏目切换是页内状态：设置页只有一个顶层标签，栏目不需要进导航栈。
 */
@Component
export struct SettingsPane {
  @StorageLink(FONT_SCALE_KEY) private fontScale: number = 1.0;
  @Prop themeMode: string = 'system';
  /** 当前连接：只读开关是连接级设置，按连接 id 覆盖。 */
  @Prop activeConnId: string = '';
  @Prop readOnly: boolean = false;
  @Prop engineCangjie: boolean = false;
  onReadOnly: (enabled: boolean) => void = () => {
  };
  onEngine: (enabled: boolean) => void = () => {
  };
  /** 当前连接信息：仅用于诊断信息里的「拓扑 / 打码后的地址」，不参与连接。 */
  @Prop activeHost: string = '';
  @Prop activePort: number = 6379;
  @Prop activeDb: number = 0;
  @Prop activeTopology: string = '';
  @Prop activeConnected: boolean = false;
  /** 已保存连接条数：诊断信息里说明「配置规模」，导入导出后同步。 */
  @Prop profileCount: number = 0;
  /** 导出 / 导入 / 清除凭据由外壳统一改动连接状态，设置页只负责触发。 */
  onExportConfig: () => void = () => {
  };
  /**
   * 导入文本由用户粘贴进输入框，而不是直接读系统剪贴板：
   * 读剪贴板在 API 12 之后需要 READ_PASTEBOARD 权限（system_basic，
   * 普通应用拿不到），而「粘贴到自己应用的输入框」是系统 UI 行为，
   * 不需要任何权限，也顺便让用户看清自己要导入什么。
   */
  onImportConfig: (text: string) => void = () => {
  };
  onClearCredentials: () => void = () => {
  };
  @Prop widthVp: number = 0;
  @Prop breakpoint: string = 'compact';
  @Prop deviceLabel: string = 'phone';
  onTheme: (mode: string) => void = () => {
  };
  /** 诊断栏目里的压测入口：产生的演示数据要跳回键列表展示。 */
  onStressDemo: () => void = () => {
  };
  /**
   * 当前子栏目：状态在外壳（Index）上——全局左右滑和设置内容边界竖滑
   * 都由外壳驱动，栏目列点击也通过 onSectionChange 上报后由外壳写回，
   * @Watch 触发滑块动画，保证两条路径只有一处动画入口。
   */
  @Prop @Watch('onSectionChanged') section: string = 'general';
  onSectionChange: (target: string) => void = () => {
  };
  /** 内容滚动边界状态上报：外壳据此决定竖滑切栏目还是控制 dock 显隐。 */
  onEdge: (atTop: boolean, atBottom: boolean) => void = () => {
  };

  /** 反馈栏目 GitHub Issue 列表：loading / ready / failed 三态。 */
  @State private issueItems: IssueItem[] = [];
  @State private issueLoading: boolean = false;
  @State private issueFailed: string = '';
  @State private issueSource: string = 'none';


  /** 滑动高亮指示器：切换栏目时从原位置滑到新位置（坐标相对栏目列）。 */
  @State private indX: number = 0;
  @State private indY: number = 0;
  @State private indScale: number = 1;
  @State private indVisible: boolean = false;
  /** 栏目列实际高度（onAreaChange 量得）：条目贴底布局，y 由列高反推。 */
  @State private navH: number = 0;
  /** 「先鼓后收」第二段动画的句柄；连点时先清旧的再起新的。 */
  private indTimer: number = -1;

  /** 栏目内容滚动状态：内联 Scroll 栏目（常规/反馈/关于）按需计算边界。 */
  private secY: number = 0;
  private secContentH: number = 0;
  private secViewH: number = 0;
  /** 诊断/日志栏目的边界由子组件（DiagPane/LogView）实时上报缓存到这里。 */
  private childEdgeTop: boolean = true;
  private childEdgeBottom: boolean = false;

  /** 智感握姿开关（应用级设置项）：开启时栏目列跟随握持手，关闭时固定右手布局。 */
  @StorageProp(GRIP_ENABLED_STORAGE_KEY) @Watch('onGripSettingChanged') smartGripEnabled: boolean = true;

  /** 设置中心的显示偏好与阈值：只从 SettingsStore 读，改值走统一校验。 */
  @State private monoFont: string = 'medium';
  @State private timeDisplay: string = 'relative';
  @State private binaryDisplay: string = 'hex';
  @State private dangerConfirm: string = 'always';
  @State private refreshInterval: string = '0';
  @State private probeBytes: number = 4096;
  @State private viewBytes: number = 65536;
  @State private hardBytes: number = 67108864;
  /** 反馈按分组归属：点击显示偏好时提示就留在显示偏好卡片里。 */
  @State private appearanceHint: string = '';
  @State private limitHint: string = '';
  @State private dangerHint: string = '';
  @State private refreshCustomOpen: boolean = false;
  @State private refreshCustomText: string = '';
  @State private refreshCustomHint: string = '';
  /** 导入面板：展开后由用户把导出的 JSON 粘贴进来。 */
  @State private importOpen: boolean = false;
  @State private importText: string = '';

  /** 握持手：右手握持时栏目列在左，左手握持时在右（栏目让到非握持侧）。 */
  @State private gripHand: string = 'right';
  /** 是否已成功订阅握持手事件（退订时用）。 */
  private gripSubscribed: boolean = false;

  /** 开关切换：开启时请求权限并订阅，关闭时退订并回到右手默认布局。 */
  private onGripSettingChanged(): void {
    if (this.smartGripEnabled) {
      this.requestGripPermission();
    } else {
      this.unsubscribeHoldingHand();
      this.gripHand = 'right';
    }
  }

  /**
   * 握持手回调：on/off 要求同一引用，所以存成成员属性。
   * 只有明确的左/右握持才驱动布局镜像，未握持、双手、未识别都保持现状。
   */
  private readonly holdingHandCallback: Callback<motion.HoldingHandStatus> =
    (status: motion.HoldingHandStatus) => {
      let hand: string = '';
      if (status === motion.HoldingHandStatus.LEFT_HAND_HELD) {
        hand = 'left';
      } else if (status === motion.HoldingHandStatus.RIGHT_HAND_HELD) {
        hand = 'right';
      }
      if (hand.length > 0 && hand !== this.gripHand) {
        // 弹簧动画：两列在 RelativeContainer 里按 alignRules 换位时平滑过渡
        this.getUIContext().animateTo({
          curve: curves.springMotion(0.25, 0.8)
        }, () => {
          this.gripHand = hand;
        });
      }
    };

  /** 订阅握持手变化；设备不支持（801）或未授权（201）时保持右手布局。 */
  private subscribeHoldingHand(): void {
    try {
      if (!canIUse('SystemCapability.MultimodalAwareness.Motion')) {
        Logger.info('设置页握姿感知：设备不支持，保持右手布局', 'ui');
        return;
      }
      motion.on('holdingHandChanged', this.holdingHandCallback);
      this.gripSubscribed = true;
      Logger.info('设置页握姿感知：订阅成功', 'ui');
    } catch (err) {
      Logger.warn('订阅握姿事件失败，保持右手布局：' + (err as Error).message, 'ui');
    }
  }

  private unsubscribeHoldingHand(): void {
    if (!this.gripSubscribed) {
      return;
    }
    try {
      motion.off('holdingHandChanged', this.holdingHandCallback);
    } catch (err) {
      Logger.warn('退订握姿事件失败：' + (err as Error).message, 'ui');
    }
    this.gripSubscribed = false;
  }

  /** 智感握姿需要 DETECT_GESTURE 动态权限：进入设置页时请求，授权后开始订阅。 */
  private requestGripPermission(): void {
    try {
      const context: common.UIAbilityContext = getContext(this) as common.UIAbilityContext;
      const atManager: abilityAccessCtrl.AtManager = abilityAccessCtrl.createAtManager();
      const wanted: Array<Permissions> = ['ohos.permission.DETECT_GESTURE'];
      atManager.requestPermissionsFromUser(context, wanted).then((result) => {
        const granted: boolean = result.authResults.some((code: number) => code === 0);
        if (granted) {
          this.subscribeHoldingHand();
        } else {
          Logger.info('设置页握姿感知：用户未授权 DETECT_GESTURE，保持右手布局', 'ui');
        }
      }).catch(() => this.subscribeHoldingHand());
    } catch (err) {
      this.subscribeHoldingHand();
    }
  }

  aboutToAppear(): void {
    // 先读持久化的开关再决定是否订阅；开关默认开
    const context: common.UIAbilityContext = getContext(this) as common.UIAbilityContext;
    GripStore.load(context).then((enabled: boolean) => {
      AppStorage.setOrCreate(GRIP_ENABLED_STORAGE_KEY, enabled);
      if (enabled) {
        this.requestGripPermission();
      }
    });
    this.syncSettings();
  }

  /** 从设置中心刷新本页可见的取值（唯一数据源，不直接读 preferences）。 */
  private syncSettings(): void {
    this.monoFont = SettingsStore.resolve(KEY_MONO_FONT);
    this.timeDisplay = SettingsStore.resolve(KEY_TIME_DISPLAY);
    this.binaryDisplay = SettingsStore.resolve(KEY_BINARY_DISPLAY);
    this.dangerConfirm = SettingsStore.resolve(KEY_DANGER_CONFIRM);
    this.refreshInterval = SettingsStore.resolve(KEY_REFRESH_INTERVAL);
    this.probeBytes = SettingsStore.resolveNumber(KEY_PROBE_BYTES);
    this.viewBytes = SettingsStore.resolveNumber(KEY_VIEW_BYTES);
    this.hardBytes = SettingsStore.resolveNumber(KEY_HARD_BYTES);
  }

  private setSetting(key: string, value: string, okHint: string): void {
    const outcome = SettingsStore.update(key, value);
    const hint: string = outcome.ok ? okHint : '设置失败：' + outcome.reason;
    notifyAction(outcome.ok, hint, hint);
    if (key === KEY_MONO_FONT || key === KEY_TIME_DISPLAY || key === KEY_BINARY_DISPLAY) {
      this.appearanceHint = hint;
    } else if (key === KEY_REFRESH_INTERVAL || key === KEY_PROBE_BYTES ||
      key === KEY_VIEW_BYTES || key === KEY_HARD_BYTES) {
      this.limitHint = hint;
    } else {
      this.dangerHint = hint;
    }
    this.syncSettings();
  }

  /** 自定义秒数落在预设档之外时，选中「自定义」片而不是任何档位。 */
  private refreshChipValue(): string {
    const seconds: number = Number(this.refreshInterval);
    return seconds > 0 && !isPreset(seconds) ? 'custom' : this.refreshInterval;
  }

  private pickRefresh(value: string): void {
    if (value === 'custom') {
      this.refreshCustomText = Number(this.refreshInterval) > 0 ? this.refreshInterval : '';
      this.refreshCustomHint = '';
      this.refreshCustomOpen = true;
      return;
    }
    this.refreshCustomOpen = false;
    this.setSetting(KEY_REFRESH_INTERVAL, value, '自动刷新频率已更新（即时生效）');
  }

  private commitCustomRefresh(): void {
    const seconds: number = parseRefreshSeconds(this.refreshCustomText);
    if (this.refreshCustomText.trim().length === 0 || seconds <= 0 ||
      this.refreshCustomText.trim() !== seconds.toString()) {
      this.refreshCustomHint = '请输入 1–' + REFRESH_MAX_SECONDS.toString() + ' 的整数秒';
      return;
    }
    this.setSetting(KEY_REFRESH_INTERVAL, seconds.toString(),
      '自动刷新频率已更新（即时生效 · ' + refreshLabel(seconds) + '）');
    this.refreshCustomOpen = false;
  }

  /** 阈值步进：探测/展示按 KB，硬上限按 MB；非法组合由 SettingsStore 拒绝。 */
  private stepLimit(key: string, dir: number): void {
    const step: number = key === KEY_HARD_BYTES ? 1024 * 1024 : 1024;
    const current: number = SettingsStore.resolveNumber(key);
    const next: number = Math.max(step, current + dir * step);
    this.setSetting(key, next.toString(), '阈值已更新（即时生效）');
  }

  /**
   * 当前网络类型。取不到就返回空串（展示为「未知」），
   * 不因为一个诊断字段拿不到而让整次复制失败。
   */
  private networkLabel(): string {
    try {
      const net: connection.NetHandle = connection.getDefaultNetSync();
      if (net === null || net.netId === 0) {
        return '无网络';
      }
      const caps: connection.NetCapabilities = connection.getNetCapabilitiesSync(net);
      const types: number[] = caps.bearerTypes;
      for (let i: number = 0; i < types.length; i++) {
        if (types[i] === connection.NetBearType.BEARER_WIFI) {
          return 'WiFi';
        }
        if (types[i] === connection.NetBearType.BEARER_CELLULAR) {
          return '移动网络';
        }
        if (types[i] === connection.NetBearType.BEARER_ETHERNET) {
          return '以太网';
        }
        if (types[i] === connection.NetBearType.BEARER_VPN) {
          return 'VPN';
        }
      }
      return '其他';
    } catch (err) {
      return '';
    }
  }

  /**
   * 组装并复制诊断信息。
   *
   * 主机打码与凭据替换都在 `buildDiagnostics` 里完成；这里只负责把内存日志
   * 摊平成文本行，然后交给剪贴板。失败时给出明确原因，不静默吞掉。
   */
  private copyDiagnostics(): void {
    try {
      const entries: LogEntry[] = LogCenter.entries();
      const logLines: string[] = [];
      for (let i: number = 0; i < entries.length; i++) {
        const entry: LogEntry = entries[i];
        logLines.push(stampOf(entry.time) + ' [' + entry.level + '/' + entry.category + '] ' +
          entry.message);
      }
      const input: DiagnosticInput = new DiagnosticInput();
      input.appVersion = BuildProfile.APP_VERSION;
      input.buildTime = BuildProfile.BUILD_TIME;
      input.buildId = BuildProfile.BUILD_ID;
      input.targetApi = BuildProfile.TARGET_API;
      input.deviceModel = deviceInfo.productModel;
      input.osVersion = deviceInfo.displayVersion;
      input.sdkApi = deviceInfo.sdkApiVersion.toString();
      // 网络类型只反映「复制这一刻」的链路，与 Redis 连接是否可用无关
      input.networkType = this.networkLabel();
      input.topology = this.activeTopology;
      input.host = this.activeHost;
      input.port = this.activePort;
      input.db = this.activeDb;
      input.connected = this.activeConnected;
      input.profileCount = this.profileCount;
      input.logLines = logLines;
      const text: string = buildDiagnostics(input, Date.now());
      pasteboard.getSystemPasteboard().setDataSync(
        pasteboard.createData(pasteboard.MIMETYPE_TEXT_PLAIN, text));
      toastDone('诊断信息已复制（主机已打码、凭据已替换）');
    } catch (err) {
      toastFail('诊断信息复制失败：' + (err as Error).message);
    }
  }

  aboutToDisappear(): void {
    this.unsubscribeHoldingHand();
    if (this.indTimer >= 0) {
      clearTimeout(this.indTimer);
      this.indTimer = -1;
    }
  }

  /** 栏目列的对齐规则：栏目让到非握持侧——右手握持贴左缘，左手贴右缘。 */
  private navRules(): AlignRuleOption {
    if (this.gripHand === 'left') {
      return {
        right: { anchor: '__container__', align: HorizontalAlign.End },
        top: { anchor: '__container__', align: VerticalAlign.Top },
        bottom: { anchor: '__container__', align: VerticalAlign.Bottom }
      };
    }
    return {
      left: { anchor: '__container__', align: HorizontalAlign.Start },
      top: { anchor: '__container__', align: VerticalAlign.Top },
      bottom: { anchor: '__container__', align: VerticalAlign.Bottom }
    };
  }

  /** 内容列的对齐规则：始终占栏目列以外的整片区域。 */
  private contentRules(): AlignRuleOption {
    if (this.gripHand === 'left') {
      return {
        left: { anchor: '__container__', align: HorizontalAlign.Start },
        right: { anchor: 'settings-nav', align: HorizontalAlign.Start },
        top: { anchor: '__container__', align: VerticalAlign.Top },
        bottom: { anchor: '__container__', align: VerticalAlign.Bottom }
      };
    }
    return {
      left: { anchor: 'settings-nav', align: HorizontalAlign.End },
      right: { anchor: '__container__', align: HorizontalAlign.End },
      top: { anchor: '__container__', align: VerticalAlign.Top },
      bottom: { anchor: '__container__', align: VerticalAlign.Bottom }
    };
  }

  /** 用系统浏览器打开外部链接；失败时静默——链接就在卡片上，用户可以复制。 */
  private openExternal(url: string): void {
    try {
      const context: common.UIAbilityContext = getContext(this) as common.UIAbilityContext;
      context.openLink(url);
    } catch (err) {
      Logger.warn('打开外部链接失败：' + (err as Error).message, 'ui');
    }
  }

  /** 选中栏目的下标（自上而下）：常规/诊断/日志/反馈/关于。 */
  private sectionIndex(): number {
    const order: string[] = ['general', 'diag', 'logs', 'feedback', 'about'];
    return order.indexOf(this.section);
  }

  /** 外壳驱动（滑动）或本页点击（经外壳写回）导致的栏目变化：滑块滑过去。 */
  private onSectionChanged(): void {
    this.syncIndicator(true);
    // 切栏目后旧滚动状态作废：内联量测归零，等新栏目布局时重新上报
    this.secY = 0;
    this.secContentH = 0;
    this.secViewH = 0;
    this.childEdgeTop = true;
    this.childEdgeBottom = false;
    this.reportEdge();
    if (this.section === 'feedback') {
      this.loadIssues(false);
    }
  }

  /** 拉取 Issue 列表：命中缓存不发请求，失败只显示提示、保留跳转链接。 */
  private async loadIssues(force: boolean): Promise<void> {
    if (this.issueLoading) {
      return;
    }
    this.issueLoading = true;
    this.issueFailed = '';
    try {
      const context: common.UIAbilityContext = getContext(this) as common.UIAbilityContext;
      const r: IssueFeedResult = await fetchIssues(context, force);
      if (r.ok) {
        this.issueItems = r.items;
        this.issueSource = r.source;
      } else {
        this.issueItems = [];
        this.issueFailed = r.reason.length > 0 ? r.reason : '数据暂时不可用';
        this.issueSource = 'none';
      }
    } catch (err) {
      this.issueItems = [];
      this.issueFailed = '数据暂时不可用';
      Logger.warn('反馈页 Issue 加载异常：' + (err as Error).message, 'ui');
    } finally {
      this.issueLoading = false;
    }
  }

  /**
   * 向外壳上报当前内容的滚动边界：
   * 诊断/日志用子组件上报的缓存值；其余栏目用内联 Scroll 的实测几何计算。
   */
  private reportEdge(): void {
    if (this.section === 'diag' || this.section === 'logs') {
      this.onEdge(this.childEdgeTop, this.childEdgeBottom);
      return;
    }
    const maxY: number = this.secContentH - this.secViewH;
    const atTop: boolean = this.secY <= 2;
    const atBottom: boolean = maxY <= 2 || this.secY >= maxY - 2;
    this.onEdge(atTop, atBottom);
  }

  /** DiagPane/LogView 的边界回调入口：缓存后转发给外壳。 */
  private onChildEdge(atTop: boolean, atBottom: boolean): void {
    this.childEdgeTop = atTop;
    this.childEdgeBottom = atBottom;
    if (this.section === 'diag' || this.section === 'logs') {
      this.onEdge(atTop, atBottom);
    }
  }

  /**
   * 把高亮滑块放到当前选中栏目的位置。
   *
   * 栏目条目贴底部布局（justifyContent End + 底部留白），滑块 y 由列高
   * 反推：y = 列高 - 底留白 - 行高 - (总行数 - 1 - 下标) × (行高 + 间距)。
   * animate 为真时滑块从当前位置滑过去，途中先放大到 1.22 再弹回 1
   * （放大镜手感）；首帧或容器尺寸变化时直接就位，不播动画。
   */
  private syncIndicator(animate: boolean): void {
    if (this.navH <= 0) {
      return;
    }
    const idx: number = this.sectionIndex();
    if (idx < 0) {
      return;
    }
    const y: number = this.navH - SEC_BOTTOM_PAD - SEC_ITEM_H -
      (SEC_COUNT - 1 - idx) * (SEC_ITEM_H + SEC_GAP);
    if (!animate || !this.indVisible) {
      this.indX = SEC_NAV_PAD;
      this.indY = y;
      this.indScale = 1;
      this.indVisible = true;
      return;
    }
    if (this.indTimer >= 0) {
      clearTimeout(this.indTimer);
      this.indTimer = -1;
    }
    this.getUIContext().animateTo({ curve: curves.springMotion(0.30, 0.62) }, () => {
      this.indY = y;
      this.indScale = 1.22;
    });
    this.indTimer = setTimeout(() => {
      this.getUIContext().animateTo({ curve: curves.springMotion(0.34, 0.68) }, () => {
        this.indScale = 1;
      });
      this.indTimer = -1;
    }, 170);
  }

  @Builder
  sectionTitle(text: string) {
    Text(text)
      .fontSize(scaledFont(11, this.fontScale))
      .fontColor($r('app.color.text_tertiary'))
      .width('100%')
      .padding({ left: 2, bottom: 6 })
  }

  /**
   * 栏目内容的进出场动效：淡入淡出叠一个极轻的缩放。
   * 用 TransitionEffect 自带的 animation 驱动，栏目切换时旧内容淡出、
   * 新内容淡入，不需要再包一层 animateTo；缩放而不是位移，是两列布局
   * 会随握持手镜像，位移方向没法固定。
   */
  private paneTransition(): TransitionEffect {
    return TransitionEffect.OPACITY
      .animation({ duration: 220, curve: Curve.Friction })
      .combine(TransitionEffect.scale({ x: 0.985, y: 0.985 })
        .animation({ duration: 220, curve: Curve.Friction }));
  }

  /**
   * 竖排栏目项：文字水平居中于自身容器；选中底色由栏目列里独立的
   * 滑动高亮滑块承载（切换时从原位置滑过来），条目本身只做文字色过渡。
   */
  @Builder
  sectionItem(label: string, target: string) {
    Text(label)
      .fontSize(scaledFont(12, this.fontScale))
      .fontColor(this.section === target
        ? $r('app.color.accent') : $r('app.color.text_secondary'))
      .width('100%')
      .height(SEC_ITEM_H)
      .textAlign(TextAlign.Center)
      .maxLines(1)
      .onClick(() => {
        if (this.section !== target) {
          // 栏目状态在外壳上：上报后由外壳写回，@Watch 统一驱动滑块动画
          this.onSectionChange(target);
        }
      })
      // 文字颜色随选中态平滑过渡
      .animation({ duration: 200, curve: Curve.Friction })
  }

  @Builder
  linkRow(title: string, url: string, hint: string) {
    Row({ space: 8 }) {
      Column({ space: 2 }) {
        Text(title)
          .fontSize(scaledFont(11.5, this.fontScale))
          .fontColor($r('app.color.text_primary'))
        Text(hint)
          .fontSize(scaledFont(10.5, this.fontScale))
          .fontColor($r('app.color.text_tertiary'))
      }
      .alignItems(HorizontalAlign.Start)
      .layoutWeight(1)

      Text('↗')
        .fontSize(scaledFont(13, this.fontScale))
        .fontColor($r('app.color.accent'))
    }
    .width('100%')
    .padding({ left: 10, right: 10, top: 8, bottom: 8 })
    .borderRadius(8)
    .backgroundColor($r('app.color.bg_surface_tertiary'))
    .onClick(() => this.openExternal(url))
  }

  /** 阈值步进按钮：固定命中尺寸，避免一个「−」字符只有几像素可点。 */
  @Builder
  stepButton(label: string, key: string, dir: number) {
    Button(label)
      .fontSize(scaledFont(14, this.fontScale))
      .fontWeight(FontWeight.Normal)
      .fontColor($r('app.color.accent'))
      .backgroundColor(Color.Transparent)
      .width(24)
      .height(CONTROL_H)
      .padding(0)
      .borderRadius(RADIUS_CONTROL)
      .onClick(() => this.stepLimit(key, dir))
  }

  @Builder
  generalSection() {
    Scroll() {
      Column({ space: 14 }) {
        Column({ space: 6 }) {
          this.sectionTitle('外观')
          Row({ space: 6 }) {
            ForEach(themeModes(), (mode: string) => {
              Text(themeModeLabel(mode))
                .fontSize(scaledFont(11.5, this.fontScale))
                .layoutWeight(1)
                .height(32)
                .textAlign(TextAlign.Center)
                .borderRadius(RADIUS_CONTROL)
                .fontColor(this.themeMode === mode
                  ? $r('app.color.accent') : $r('app.color.text_secondary'))
                .backgroundColor(this.themeMode === mode
                  ? $r('app.color.accent_soft') : $r('app.color.bg_surface_tertiary'))
                .border({
                  width: 1,
                  color: this.themeMode === mode
                    ? $r('app.color.accent_border') : Color.Transparent
                })
                .onClick(() => this.onTheme(mode))
                .animation({ duration: 200, curve: Curve.Friction })
            }, (mode: string) => mode)
          }
          .width('100%')
          Text('选择后立即生效；「跟随系统」会在系统切换深浅色时自动跟随。')
            .fontSize(scaledFont(10.5, this.fontScale))
            .fontColor($r('app.color.text_tertiary'))
            .width('100%')

          Row({ space: 8 }) {
            Column({ space: 2 }) {
              Text('智感握姿')
                .fontSize(scaledFont(11.5, this.fontScale))
                .fontColor($r('app.color.text_primary'))
              Text('根据握持手把栏目让到非握持侧：右手握栏目在左、左手握在右。关闭后固定右手布局。')
                .fontSize(scaledFont(10, this.fontScale))
                .fontColor($r('app.color.text_tertiary'))
                .lineHeight(14)
            }
            .alignItems(HorizontalAlign.Start)
            .layoutWeight(1)

            Toggle({ type: ToggleType.Switch, isOn: this.smartGripEnabled })
              .selectedColor($r('app.color.accent'))
              .onChange((on: boolean) => {
                AppStorage.setOrCreate(GRIP_ENABLED_STORAGE_KEY, on);
                const context: common.UIAbilityContext = getContext(this) as common.UIAbilityContext;
                GripStore.save(context, on);
              })
          }
          .width('100%')
          .padding({ top: 4 })
        }
        .width('100%')
        .padding(12)
        .backgroundColor($r('app.color.bg_surface'))
        .borderRadius(RADIUS_CARD)
        .border({ width: 1, color: $r('app.color.border_default') })

        Column({ space: 8 }) {
          this.sectionTitle('显示偏好 · 即时生效')
          Text('等宽字号')
            .fontSize(scaledFont(11, this.fontScale))
            .fontColor($r('app.color.text_secondary'))
          SegmentedPicker({
            options: ['small', 'medium', 'large'],
            labels: ['小', '中', '大'],
            selected: this.monoFont,
            onPick: (v: string) => this.setSetting(KEY_MONO_FONT, v, '等宽字号已更新（即时生效）')
          })
          Text('时间显示')
            .fontSize(scaledFont(11, this.fontScale))
            .fontColor($r('app.color.text_secondary'))
          SegmentedPicker({
            options: ['relative', 'local', 'utc'],
            labels: ['相对时间', '本地时间', 'UTC'],
            selected: this.timeDisplay,
            onPick: (v: string) => this.setSetting(KEY_TIME_DISPLAY, v, '时间显示已更新（即时生效）')
          })
          Text('二进制展示')
            .fontSize(scaledFont(11, this.fontScale))
            .fontColor($r('app.color.text_secondary'))
          SegmentedPicker({
            options: ['hex', 'printable'],
            labels: ['十六进制', '可打印字符'],
            selected: this.binaryDisplay,
            onPick: (v: string) => this.setSetting(KEY_BINARY_DISPLAY, v, '二进制展示已更新（即时生效）')
          })
          Row() {
            Button('恢复外观默认（仅本分组）')
              .fontSize(scaledFont(11, this.fontScale))
              .fontWeight(FontWeight.Normal)
              .fontColor($r('app.color.accent'))
              .backgroundColor(Color.Transparent)
              .padding({ left: 8, right: 0, top: 4, bottom: 4 })
              .onClick(() => {
                SettingsStore.resetGroup(appearanceKeys());
                this.themeMode = SettingsStore.resolve('theme.mode');
                this.onTheme(this.themeMode);
                this.syncSettings();
                this.appearanceHint = '外观已恢复默认（连接级覆盖不受影响）';
              })
          }
          .width('100%')
          .justifyContent(FlexAlign.End)
          if (this.appearanceHint.length > 0) {
            Text(this.appearanceHint)
              .fontSize(scaledFont(10.5, this.fontScale))
              .fontColor($r('app.color.text_tertiary'))
              .width('100%')
          }
        }
        .width('100%')
        .padding(12)
        .backgroundColor($r('app.color.bg_surface'))
        .borderRadius(RADIUS_CARD)
        .border({ width: 1, color: $r('app.color.border_default') })

        Column({ space: 8 }) {
          this.sectionTitle('阈值与刷新 · 即时生效')
          Row() {
            Text('探测上限')
              .fontSize(scaledFont(11, this.fontScale))
              .fontColor($r('app.color.text_secondary'))
              .layoutWeight(1)
            Text(formatBytes(this.probeBytes))
              .fontSize(scaledFont(11, this.fontScale))
              .fontColor($r('app.color.text_primary'))
            this.stepButton('−', KEY_PROBE_BYTES, -1)
            this.stepButton('+', KEY_PROBE_BYTES, 1)
          }
          .width('100%')
          Row() {
            Text('展示上限')
              .fontSize(scaledFont(11, this.fontScale))
              .fontColor($r('app.color.text_secondary'))
              .layoutWeight(1)
            Text(formatBytes(this.viewBytes))
              .fontSize(scaledFont(11, this.fontScale))
              .fontColor($r('app.color.text_primary'))
            this.stepButton('−', KEY_VIEW_BYTES, -1)
            this.stepButton('+', KEY_VIEW_BYTES, 1)
          }
          .width('100%')
          Row() {
            Text('硬上限')
              .fontSize(scaledFont(11, this.fontScale))
              .fontColor($r('app.color.text_secondary'))
              .layoutWeight(1)
            Text(formatBytes(this.hardBytes))
              .fontSize(scaledFont(11, this.fontScale))
              .fontColor($r('app.color.text_primary'))
            this.stepButton('−', KEY_HARD_BYTES, -1)
            this.stepButton('+', KEY_HARD_BYTES, 1)
          }
          .width('100%')
          Text('自动刷新频率（即时生效 · 与值页下拉同源）')
            .fontSize(scaledFont(11, this.fontScale))
            .fontColor($r('app.color.text_secondary'))
          SegmentedPicker({
            options: ['0', '1', '3', '5', '10', 'custom'],
            labels: ['关', '1s', '3s', '5s', '10s', '自定义'],
            selected: this.refreshChipValue(),
            onPick: (v: string) => this.pickRefresh(v)
          })
          if (this.refreshCustomOpen) {
            Row({ space: 8 }) {
              TextInput({
                placeholder: '1-' + REFRESH_MAX_SECONDS.toString() + ' 秒',
                text: this.refreshCustomText
              })
                .type(InputType.Number)
                .fontSize(scaledFont(11, this.fontScale))
                .placeholderFont({ size: 10, weight: FontWeight.Normal })
                .placeholderColor($r('app.color.text_tertiary'))
                .height(CONTROL_H)
                .layoutWeight(1)
                .onChange((v: string) => {
                  this.refreshCustomText = v;
                  this.refreshCustomHint = '';
                })
              Button('确定')
                .fontSize(scaledFont(11, this.fontScale))
                .fontWeight(FontWeight.Normal)
                .fontColor($r('app.color.accent'))
                .backgroundColor(Color.Transparent)
                .padding({ left: 8, right: 8, top: 4, bottom: 4 })
                .onClick(() => this.commitCustomRefresh())
              Button('取消')
                .fontSize(scaledFont(11, this.fontScale))
                .fontWeight(FontWeight.Normal)
                .fontColor($r('app.color.text_secondary'))
                .backgroundColor(Color.Transparent)
                .padding({ left: 8, right: 0, top: 4, bottom: 4 })
                .onClick(() => {
                  this.refreshCustomOpen = false;
                  this.refreshCustomHint = '';
                })
            }
            .width('100%')
            if (this.refreshCustomHint.length > 0) {
              Text(this.refreshCustomHint)
                .fontSize(scaledFont(10, this.fontScale))
                .fontColor($r('app.color.danger'))
                .width('100%')
            }
          }
          if (this.limitHint.length > 0) {
            Text(this.limitHint)
              .fontSize(scaledFont(10.5, this.fontScale))
              .fontColor($r('app.color.text_tertiary'))
              .width('100%')
          }
        }
        .width('100%')
        .padding(12)
        .backgroundColor($r('app.color.bg_surface'))
        .borderRadius(RADIUS_CARD)
        .border({ width: 1, color: $r('app.color.border_default') })

        Column({ space: 8 }) {
          this.sectionTitle('危险操作确认 · 即时生效')
          SegmentedPicker({
            options: ['always', 'high', 'off'],
            labels: ['每次确认', '仅高危', '关闭'],
            selected: this.dangerConfirm,
            onPick: (v: string) => this.setSetting(KEY_DANGER_CONFIRM, v, '确认策略已更新（即时生效）')
          })
          if (this.dangerConfirm === 'off') {
            Text('风险提示：关闭确认后，FLUSHDB 等不可逆命令将直接执行。')
              .fontSize(scaledFont(10.5, this.fontScale))
              .fontColor($r('app.color.danger'))
              .width('100%')
          }
          Text('内置高危命令（只读展示，不可移除）')
            .fontSize(scaledFont(10.5, this.fontScale))
            .fontColor($r('app.color.text_secondary'))
            .width('100%')
          Text(DANGEROUS_LABELS.join(' · '))
            .fontSize(scaledFont(10, this.fontScale))
            .fontColor($r('app.color.text_tertiary'))
            .lineHeight(14)
            .width('100%')
          Row() {
            Button('本会话不再提示（会话级，重启后恢复）')
              .fontSize(scaledFont(10.5, this.fontScale))
              .fontWeight(FontWeight.Normal)
              .fontColor($r('app.color.accent'))
              .backgroundColor(Color.Transparent)
              .padding({ left: 8, right: 0, top: 4, bottom: 4 })
              .onClick(() => {
                const outcome = SettingsStore.setSession(KEY_SESSION_EXEMPT, 'true');
                this.dangerHint = outcome.ok
                  ? '本会话不再提示已生效（重启后恢复）' : outcome.reason;
              })
          }
          .width('100%')
          .justifyContent(FlexAlign.Start)
          if (this.dangerHint.length > 0) {
            Text(this.dangerHint)
              .fontSize(scaledFont(10.5, this.fontScale))
              .fontColor($r('app.color.text_tertiary'))
              .width('100%')
          }
        }
        .width('100%')
        .padding(12)
        .backgroundColor($r('app.color.bg_surface'))
        .borderRadius(RADIUS_CARD)
        .border({ width: 1, color: $r('app.color.border_default') })

        Column({ space: 8 }) {
          this.sectionTitle('当前连接 · 即时生效')
          Row({ space: 8 }) {
            Column({ space: 2 }) {
              Text('只读模式')
                .fontSize(scaledFont(11.5, this.fontScale))
                .fontColor($r('app.color.text_primary'))
              Text(this.activeConnId.length === 0
                ? '先连接一个实例后才能设置；按连接单独生效。'
                : '拦截所有写命令，界面写入口同时禁用。仅当前连接受影响。')
                .fontSize(scaledFont(10, this.fontScale))
                .fontColor($r('app.color.text_tertiary'))
                .lineHeight(14)
            }
            .alignItems(HorizontalAlign.Start)
            .layoutWeight(1)
            Toggle({ type: ToggleType.Switch, isOn: this.readOnly })
              .selectedColor($r('app.color.warning'))
              .enabled(this.activeConnId.length > 0)
              .onChange((on: boolean) => {
                if (this.activeConnId.length > 0) {
                  SettingsStore.update(KEY_READ_ONLY, on ? 'true' : 'false', this.activeConnId);
                  this.onReadOnly(on);
                }
              })
          }
          .width('100%')
          Row({ space: 8 }) {
            Column({ space: 2 }) {
              Text('终端使用仓颉引擎')
                .fontSize(scaledFont(11.5, this.fontScale))
                .fontColor($r('app.color.text_primary'))
              Text(this.activeConnId.length === 0
                ? '先连接一个实例后才能切换；切换后终端命令走仓颉会话执行。'
                : '开启后终端命令由仓颉 redis-sdk 执行，关闭则用内置 ArkTS 协议层。仅当前连接生效。')
                .fontSize(scaledFont(10, this.fontScale))
                .fontColor($r('app.color.text_tertiary'))
                .lineHeight(14)
            }
            .alignItems(HorizontalAlign.Start)
            .layoutWeight(1)
            Toggle({ type: ToggleType.Switch, isOn: this.engineCangjie })
              .selectedColor($r('app.color.accent'))
              .enabled(this.activeConnId.length > 0)
              .onChange((on: boolean) => {
                if (this.activeConnId.length > 0) {
                  SettingsStore.update(KEY_ENGINE, on ? 'cangjie' : 'arkts', this.activeConnId);
                  this.onEngine(on);
                }
              })
          }
          .width('100%')
        }
        .width('100%')
        .padding(12)
        .backgroundColor($r('app.color.bg_surface'))
        .borderRadius(RADIUS_CARD)
        .border({ width: 1, color: $r('app.color.border_default') })

        Column({ space: 8 }) {
          this.sectionTitle('配置与凭据')
          Text('导出只包含地址、库号与文件夹结构，不含任何密码或 Token；'
            + '导入的连接会标记为「待补全凭据」，补全前不发起握手。')
            .fontSize(scaledFont(10.5, this.fontScale))
            .fontColor($r('app.color.text_tertiary'))
            .lineHeight(15)
            .width('100%')
          Row({ space: 8 }) {
            Button('导出配置')
              .height(CONTROL_H)
              .fontSize(scaledFont(11, this.fontScale))
              .layoutWeight(1)
              .backgroundColor($r('app.color.bg_surface_tertiary'))
              .fontColor($r('app.color.text_primary'))
              .onClick(() => this.onExportConfig())
            Button(this.importOpen ? '收起导入' : '粘贴导入')
              .height(CONTROL_H)
              .fontSize(scaledFont(11, this.fontScale))
              .layoutWeight(1)
              .backgroundColor($r('app.color.bg_surface_tertiary'))
              .fontColor($r('app.color.text_primary'))
              .onClick(() => {
                this.importOpen = !this.importOpen;
                if (!this.importOpen) {
                  this.importText = '';
                }
              })
          }
          .width('100%')
          if (this.importOpen) {
            TextArea({ text: this.importText, placeholder: '在这里粘贴导出的 JSON（长按输入框选择粘贴）' })
              .width('100%')
              .height(96)
              .fontSize(scaledFont(10.5, this.fontScale))
              .fontFamily('HarmonyOS Sans Mono')
              .placeholderFont({ size: 10.5 })
              .placeholderColor($r('app.color.text_secondary'))
              .backgroundColor($r('app.color.bg_code'))
              .borderRadius(RADIUS_CONTROL)
              .onChange((value: string) => this.importText = value)
            Row({ space: 8 }) {
              Button('取消')
                .height(CONTROL_H)
                .fontSize(scaledFont(11, this.fontScale))
                .layoutWeight(1)
                .backgroundColor($r('app.color.bg_surface_tertiary'))
                .fontColor($r('app.color.text_secondary'))
                .onClick(() => {
                  this.importOpen = false;
                  this.importText = '';
                })
              Button('确认导入')
                .height(CONTROL_H)
                .fontSize(scaledFont(11, this.fontScale))
                .layoutWeight(1)
                .enabled(this.importText.trim().length > 0)
                .backgroundColor($r('app.color.accent'))
                .fontColor($r('app.color.text_on_danger'))
                .onClick(() => {
                  this.onImportConfig(this.importText);
                  this.importOpen = false;
                  this.importText = '';
                })
            }
            .width('100%')
          }
          Text('清除全部凭据（连接保留，密码从密钥库删除）')
            .fontSize(scaledFont(10.5, this.fontScale))
            .fontColor($r('app.color.danger'))
            .onClick(() => this.onClearCredentials())
        }
        .width('100%')
        .padding(12)
        .backgroundColor($r('app.color.bg_surface'))
        .borderRadius(RADIUS_CARD)
        .border({ width: 1, color: $r('app.color.border_default') })

        Column({ space: 8 }) {
          this.sectionTitle('快捷键')
          ForEach([ACT_TERMINAL, ACT_SEARCH, ACT_REFRESH, ACT_BACK], (action: string) => {
            Row() {
              Text(action === ACT_TERMINAL ? '切换到终端'
                : (action === ACT_SEARCH ? '进入当前连接的键列表'
                  : (action === ACT_REFRESH ? '刷新键列表' : '返回 / 关闭浮层')))
                .fontSize(scaledFont(11.5, this.fontScale))
                .fontColor($r('app.color.text_primary'))
                .layoutWeight(1)
              Text(shortcutHint(action))
                .fontSize(scaledFont(10.5, this.fontScale))
                .fontFamily('HarmonyOS Sans Mono')
                .fontColor($r('app.color.text_secondary'))
                .padding({ left: 6, right: 6, top: 2, bottom: 2 })
                .borderRadius(4)
                .backgroundColor($r('app.color.bg_surface_tertiary'))
            }
            .width('100%')
          }, (action: string) => action)
        }
        .width('100%')
        .padding(12)
        .backgroundColor($r('app.color.bg_surface'))
        .borderRadius(RADIUS_CARD)
        .border({ width: 1, color: $r('app.color.border_default') })

        Column({ space: 6 }) {
          this.sectionTitle('当前窗口')
          Row() {
            Text('宽度').fontSize(scaledFont(11.5, this.fontScale)).fontColor($r('app.color.text_secondary')).layoutWeight(1)
            Text(this.widthVp.toFixed(0) + ' vp').fontSize(scaledFont(11.5, this.fontScale)).fontColor($r('app.color.text_primary'))
          }
          .width('100%')
          Row() {
            Text('布局').fontSize(scaledFont(11.5, this.fontScale)).fontColor($r('app.color.text_secondary')).layoutWeight(1)
            Text(breakpointLabel(this.breakpoint)).fontSize(scaledFont(11.5, this.fontScale)).fontColor($r('app.color.text_primary'))
          }
          .width('100%')
          Row() {
            Text('设备').fontSize(scaledFont(11.5, this.fontScale)).fontColor($r('app.color.text_secondary')).layoutWeight(1)
            Text(this.deviceLabel).fontSize(scaledFont(11.5, this.fontScale)).fontColor($r('app.color.text_primary'))
          }
          .width('100%')
        }
        .width('100%')
        .padding(12)
        .backgroundColor($r('app.color.bg_surface'))
        .borderRadius(RADIUS_CARD)
        .border({ width: 1, color: $r('app.color.border_default') })
      }
      .width('100%')
      .padding(12)
      .onAreaChange((_o: Area, nv: Area) => {
        // 内容实际高度：滚动边界 = 内容高 - 视口高
        this.secContentH = nv.height as number;
        this.reportEdge();
      })
    }
    .layoutWeight(1)
    .width('100%')
    .scrollBar(BarState.Auto)
    .onScroll((_x: number, y: number) => {
      this.secY = y;
      this.reportEdge();
    })
    .onAreaChange((_o: Area, nv: Area) => {
      this.secViewH = nv.height as number;
      this.reportEdge();
    })
  }

  /** 单条 Issue：状态点 + 标题 + 编号/时间 + 标签/评论数，点击跳浏览器。 */
  @Builder
  issueRow(item: IssueItem) {
    Column({ space: 3 }) {
      Row({ space: 6 }) {
        Text(item.state === 'closed' ? '●' : '○')
          .fontSize(scaledFont(10, this.fontScale))
          .fontColor(item.state === 'closed'
            ? $r('app.color.text_tertiary') : $r('app.color.accent'))
        Text(item.title)
          .fontSize(scaledFont(11.5, this.fontScale))
          .fontColor($r('app.color.text_primary'))
          .maxLines(2)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
          .layoutWeight(1)
      }
      .width('100%')
      Row() {
        Text('#' + item.number.toString())
          .fontSize(scaledFont(10, this.fontScale))
          .fontFamily('HarmonyOS Sans Mono')
          .fontColor($r('app.color.accent'))
        Text('  ·  ' + formatIssueTime(item.updatedAt))
          .fontSize(scaledFont(10, this.fontScale))
          .fontColor($r('app.color.text_tertiary'))
        if (item.comments > 0) {
          Text('  ·  ' + item.comments.toString() + ' 条评论')
            .fontSize(scaledFont(10, this.fontScale))
            .fontColor($r('app.color.text_tertiary'))
        }
      }
      .width('100%')
      if (item.labels.length > 0) {
        Row({ space: 4 }) {
          ForEach(item.labels.slice(0, 3), (label: string) => {
            Text(label)
              .fontSize(scaledFont(9, this.fontScale))
              .fontColor($r('app.color.text_secondary'))
              .padding({ left: 5, right: 5, top: 1, bottom: 1 })
              .borderRadius(4)
              .backgroundColor($r('app.color.bg_surface_tertiary'))
          }, (label: string) => label)
        }
        .width('100%')
      }
    }
    .width('100%')
    .padding({ left: 10, right: 10, top: 9, bottom: 9 })
    .borderRadius(RADIUS_CONTROL)
    .backgroundColor($r('app.color.bg_surface_tertiary'))
    .onClick(() => this.openExternal(item.url))
  }

  @Builder
  feedbackSection() {
    Scroll() {
      Column({ space: 14 }) {
        // Issue 列表在前：进反馈页先看到动态内容，再看静态的提交指引
        Column({ space: 8 }) {
          Row() {
            Text('最近问题')
              .fontSize(scaledFont(12, this.fontScale))
              .fontColor($r('app.color.text_primary'))
              .layoutWeight(1)
            if (this.issueSource === 'cache') {
              Text('缓存')
                .fontSize(scaledFont(9, this.fontScale))
                .fontColor($r('app.color.text_tertiary'))
            }
            Text('刷新')
              .fontSize(scaledFont(11, this.fontScale))
              .fontColor($r('app.color.accent'))
              .onClick(() => this.loadIssues(true))
          }
          .width('100%')
          if (this.issueLoading && this.issueItems.length === 0) {
            Text('正在获取 Issue 列表…')
              .fontSize(scaledFont(11, this.fontScale))
              .fontColor($r('app.color.text_secondary'))
              .width('100%')
              .padding(8)
          } else if (this.issueFailed.length > 0) {
            Text(this.issueFailed + '；可点下方链接直接访问 GitHub Issues。')
              .fontSize(scaledFont(11, this.fontScale))
              .fontColor($r('app.color.text_secondary'))
              .lineHeight(17)
              .width('100%')
              .padding(8)
          } else {
            ForEach(this.issueItems, (item: IssueItem) => {
              this.issueRow(item)
            }, (item: IssueItem) => 'issue-' + item.number.toString())
          }
        }
        .width('100%')
        .padding(12)
        .backgroundColor($r('app.color.bg_surface'))
        .borderRadius(RADIUS_CARD)
        .border({ width: 1, color: $r('app.color.border_default') })

        // 提交入口在后：失败/加载中也都保留这张卡片，不空白不报错
        Column({ space: 8 }) {
          this.sectionTitle('问题反馈')
          Text('遇到 Bug、缺功能或有使用建议，欢迎到 GitHub Issues 提交：描述清楚复现步骤、'
            + '期望行为与实际行为，附上连接的 Redis 版本会更快定位（密码不要贴）。')
            .fontSize(scaledFont(11.5, this.fontScale))
            .fontColor($r('app.color.text_secondary'))
            .lineHeight(18)
            .width('100%')
          this.linkRow('GitHub Issues', ISSUE_URL, 'github.com/hyjprprr/reddy/issues')
        }
        .width('100%')
        .padding(12)
        .backgroundColor($r('app.color.bg_surface'))
        .borderRadius(RADIUS_CARD)
        .border({ width: 1, color: $r('app.color.border_default') })
      }
      .width('100%')
      .padding(12)
      .onAreaChange((_o: Area, nv: Area) => {
        this.secContentH = nv.height as number;
        this.reportEdge();
      })
    }
    .layoutWeight(1)
    .width('100%')
    .scrollBar(BarState.Auto)
    .onScroll((_x: number, y: number) => {
      this.secY = y;
      this.reportEdge();
    })
    .onAreaChange((_o: Area, nv: Area) => {
      this.secViewH = nv.height as number;
      this.reportEdge();
    })
  }

  @Builder
  infoRow(label: string, value: string) {
    Row() {
      Text(label)
        .fontSize(scaledFont(11.5, this.fontScale))
        .fontColor($r('app.color.text_secondary'))
        .layoutWeight(1)
      Text(value)
        .fontSize(scaledFont(11.5, this.fontScale))
        .fontColor($r('app.color.text_primary'))
        .textAlign(TextAlign.End)
    }
    .width('100%')
  }

  @Builder
  aboutSection() {
    Scroll() {
      Column({ space: 14 }) {
        Column({ space: 6 }) {
          this.sectionTitle('应用')
          this.infoRow('名称', 'Reddy')
          this.infoRow('版本', BuildProfile.APP_VERSION.length > 0 ? BuildProfile.APP_VERSION : '未注入')
          this.infoRow('构建时间', BuildProfile.BUILD_TIME.length > 0 ? BuildProfile.BUILD_TIME : '未注入')
          this.infoRow('构建标识', BuildProfile.BUILD_ID.length > 0 ? BuildProfile.BUILD_ID : '未注入')
          this.infoRow('目标 API', BuildProfile.TARGET_API.length > 0 ? BuildProfile.TARGET_API : '未注入')
          this.infoRow('授权', LICENSE_LINE)
        }
        .width('100%')
        .padding(12)
        .backgroundColor($r('app.color.bg_surface'))
        .borderRadius(RADIUS_CARD)
        .border({ width: 1, color: $r('app.color.border_default') })

        Column({ space: 6 }) {
          this.sectionTitle('授权说明')
          Text('本项目以 MIT License 授权发布：可自由使用、修改与分发，'
            + '完整许可证文本见仓库根目录的 LICENSE 文件。')
            .fontSize(scaledFont(11.5, this.fontScale))
            .fontColor($r('app.color.text_secondary'))
            .lineHeight(18)
            .width('100%')
        }
        .width('100%')
        .padding(12)
        .backgroundColor($r('app.color.bg_surface'))
        .borderRadius(RADIUS_CARD)
        .border({ width: 1, color: $r('app.color.border_default') })

        Column({ space: 6 }) {
          this.sectionTitle('第三方依赖')
          this.infoRow('仓颉数据通道', 'redis-sdk 3.0.0 · hyperion 3.0.0 · stdx 1.2.0.1')
          this.infoRow('TLS', 'stdx.net.tls + OpenSSL 3.x')
          this.infoRow('运行时', 'yaml 1.10.2 · ISC')
          this.infoRow('测试框架', 'hypium 1.0.25 · hamock 1.0.0')
          this.infoRow('平台能力', 'HarmonyOS SDK（@kit.*）· Cangjie Runtime')
          Text('仓颉核心通过 redis-sdk 承担诊断自检、终端、键列表、值读写、概览与订阅（需在连接设置中开启）；'
            + 'TLS 由 stdx + OpenSSL 完成，未开启时仍使用 ArkTS 侧既有 RESP 与连接路由实现。'
            + '运行时其余第三方库为 yaml@1.10.2（ISC），仅用于将已解析的 JSON 序列化为 YAML，'
            + '不解析用户输入的 YAML。hypium 与 hamock 均为 Apache-2.0，仅用于开发期测试，不进入发布包；'
            + '@kit.* 与仓颉运行时属于平台能力，不属于第三方依赖。')
            .fontSize(scaledFont(10.5, this.fontScale))
            .fontColor($r('app.color.text_tertiary'))
            .lineHeight(16)
            .width('100%')
        }
        .width('100%')
        .padding(12)
        .backgroundColor($r('app.color.bg_surface'))
        .borderRadius(RADIUS_CARD)
        .border({ width: 1, color: $r('app.color.border_default') })

        Column({ space: 6 }) {
          this.sectionTitle('环境')
          this.infoRow('设备', deviceInfo.productModel.length > 0 ? deviceInfo.productModel : '未知设备')
          this.infoRow('系统版本', deviceInfo.displayVersion.length > 0 ? deviceInfo.displayVersion : '未知版本')
          this.infoRow('SDK API', deviceInfo.sdkApiVersion.toString())
          Button('复制诊断信息')
            .height(CONTROL_H)
            .fontSize(scaledFont(11, this.fontScale))
            .width('100%')
            .margin({ top: 4 })
            .backgroundColor($r('app.color.accent_soft'))
            .fontColor($r('app.color.accent'))
            .onClick(() => this.copyDiagnostics())
          Text('内容含版本、设备、拓扑与最近日志；主机按网段打码，密码与 Token 整体替换。')
            .fontSize(scaledFont(10, this.fontScale))
            .fontColor($r('app.color.text_tertiary'))
            .lineHeight(14)
            .width('100%')
        }
        .width('100%')
        .padding(12)
        .backgroundColor($r('app.color.bg_surface'))
        .borderRadius(RADIUS_CARD)
        .border({ width: 1, color: $r('app.color.border_default') })

        Column({ space: 6 }) {
          this.sectionTitle('隐私说明（离线可读）')
          Text('本应用不收集、不上传任何数据，没有遥测与后台网络请求；连接由本机直连目标 Redis，'
            + '凭据只写入系统密钥库，不进入配置文件或日志。隐私说明与许可清单均为应用内页面，'
            + '断网时同样可完整阅读。')
            .fontSize(scaledFont(10.5, this.fontScale))
            .fontColor($r('app.color.text_secondary'))
            .lineHeight(16)
            .width('100%')
        }
        .width('100%')
        .padding(12)
        .backgroundColor($r('app.color.bg_surface'))
        .borderRadius(RADIUS_CARD)
        .border({ width: 1, color: $r('app.color.border_default') })

        Column({ space: 6 }) {
          this.sectionTitle('支持范围与能力边界')
          this.infoRow('SSH 隧道', '不支持；请在网络层完成打通后直连')
          this.infoRow('在线地图底图', '不支持；geo 仅显示经纬度列表')
          this.infoRow('集群拓扑可视化编辑', '不支持；节点信息可在概览页查看')
          this.infoRow('事务模式', '不支持；控制台按单命令执行')
          Text('大值阈值（探测 4 KB / 展示 64 KB / 硬上限 64 MB）可在「设置 → 常规」调整，'
            + '并满足 探测上限 ≤ 展示上限 ≤ 硬上限；连接级覆盖可单独调整。')
            .fontSize(scaledFont(10.5, this.fontScale))
            .fontColor($r('app.color.text_tertiary'))
            .lineHeight(16)
            .width('100%')
        }
        .width('100%')
        .padding(12)
        .backgroundColor($r('app.color.bg_surface'))
        .borderRadius(RADIUS_CARD)
        .border({ width: 1, color: $r('app.color.border_default') })

        Column({ space: 8 }) {
          this.sectionTitle('项目主页')
          this.linkRow('GitHub 仓库', REPO_URL, 'github.com/hyjprprr/reddy')
        }
        .width('100%')
        .padding(12)
        .backgroundColor($r('app.color.bg_surface'))
        .borderRadius(RADIUS_CARD)
        .border({ width: 1, color: $r('app.color.border_default') })
      }
      .width('100%')
      .padding(12)
      .onAreaChange((_o: Area, nv: Area) => {
        this.secContentH = nv.height as number;
        this.reportEdge();
      })
    }
    .layoutWeight(1)
    .width('100%')
    .scrollBar(BarState.Auto)
    .onScroll((_x: number, y: number) => {
      this.secY = y;
      this.reportEdge();
    })
    .onAreaChange((_o: Area, nv: Area) => {
      this.secViewH = nv.height as number;
      this.reportEdge();
    })
  }

  build() {
    // 两列布局：右手握持时左列竖排栏目、右列内容；左手握持时栏目列翻到右侧，
    // 内容列移到左。窄屏上栏目列收窄到 88vp。换位用
    // RelativeContainer + alignRules 驱动，握持手变化时由 animateTo 弹簧动画过渡。
    RelativeContainer() {
      Stack() {
        // 滑动高亮：一枚绝对定位的胶囊底垫在文字下面，切栏目时从原位置
        // 滑到新位置，途中先鼓一下再收回（放大镜手感）。滑块不参与布局、
        // 不接收事件，点击仍落在文字上。
        if (this.indVisible) {
          Column()
            .width(SEC_NAV_W - SEC_NAV_PAD * 2)
            .height(SEC_ITEM_H)
            .borderRadius(8)
            .backgroundColor($r('app.color.accent_soft'))
            .border({ width: 1, color: $r('app.color.accent_border') })
            .position({ x: this.indX, y: this.indY })
            .scale({ x: this.indScale, y: this.indScale })
            .hitTestBehavior(HitTestMode.None)
        }

        // 栏目列上半区水印：兔子图标 + 竖排 REDDY，低透明度衬在空白处，
        // 在栏目列表之上的空白区里水平+垂直居中。
        // 不参与命中测试：点击全部落到下面的栏目文字上。
        Column({ space: 10 }) {
          Image($r('app.media.reddy_mark'))
            .width(28)
            .height(CONTROL_H)
            .fillColor($r('app.color.text_tertiary'))
            .opacity(0.34)
          ForEach(['R', 'E', 'D', 'D', 'Y'], (ch: string, idx: number) => {
            Text(ch)
              .fontSize(scaledFont(18, this.fontScale))
              .fontWeight(FontWeight.Bold)
              .fontColor($r('app.color.text_tertiary'))
              .opacity(0.42)
              .rotate({ angle: 90 })
          }, (ch: string, idx: number) => ch + '-' + idx.toString())
        }
        .width('100%')
        .height('100%')
        .alignItems(HorizontalAlign.Center)
        .justifyContent(FlexAlign.Center)
        .padding({ bottom: SEC_ITEM_H * 5 + SEC_GAP * 4 + SEC_BOTTOM_PAD })
        .hitTestBehavior(HitTestMode.None)

        Column({ space: SEC_GAP }) {
          this.sectionItem('常规', 'general')
          this.sectionItem('诊断', 'diag')
          this.sectionItem('日志', 'logs')
          this.sectionItem('反馈', 'feedback')
          this.sectionItem('关于', 'about')
        }
        .width('100%')
        .height('100%')
        .justifyContent(FlexAlign.End)
        .padding({ left: SEC_NAV_PAD, right: SEC_NAV_PAD, bottom: SEC_BOTTOM_PAD })
      }
      .id('settings-nav')
      .width(SEC_NAV_W)
      .backgroundColor($r('app.color.bg_surface'))
      .border({
        width: { right: this.gripHand === 'right' ? 1 : 0, left: this.gripHand === 'left' ? 1 : 0 },
        color: $r('app.color.border_default')
      })
      .alignRules(this.navRules())
      .onAreaChange((_o: Area, nv: Area) => {
        this.navH = nv.height as number;
        this.syncIndicator(false);
      })

      Column() {
        // 每个栏目包一层再挂 transition：切换时旧栏目淡出、新栏目淡入
        if (this.section === 'diag') {
          // 诊断面板自带滚动与全高布局，直接交给它
          Column() {
            DiagPane({
              onStressDemo: () => this.onStressDemo(),
              onEdge: (atTop: boolean, atBottom: boolean) => this.onChildEdge(atTop, atBottom)
            })
          }
          .layoutWeight(1)
          .width('100%')
          .transition(this.paneTransition())
        } else if (this.section === 'feedback') {
          Column() {
            this.feedbackSection()
          }
          .width('100%')
          .height('100%')
          .transition(this.paneTransition())
        } else if (this.section === 'logs') {
          Column() {
            LogView({
              onEdge: (atTop: boolean, atBottom: boolean) => this.onChildEdge(atTop, atBottom)
            })
          }
          .width('100%')
          .height('100%')
          .transition(this.paneTransition())
        } else if (this.section === 'about') {
          Column() {
            this.aboutSection()
          }
          .width('100%')
          .height('100%')
          .transition(this.paneTransition())
        } else {
          Column() {
            this.generalSection()
          }
          .width('100%')
          .height('100%')
          .transition(this.paneTransition())
        }
      }
      .id('settings-content')
      .alignRules(this.contentRules())
    }
    .width('100%')
    .height('100%')
    .backgroundColor($r('app.color.bg_page'))
  }
}

/**
 * 分段选择器。
 *
 * 不用 @Builder：ArkUI 的 @Builder 多参数按值传，`selected` 状态变了不会
 * 刷新内部 UI；做成子组件后 @Prop 会跟随父组件状态更新。Button 的整块
 * 区域都是命中区，避免给 Text 挂 onClick 时只有字上那一小块能点。
 */
@Component
struct SegmentedPicker {
  @StorageLink(FONT_SCALE_KEY) private fontScale: number = 1.0;
  @Prop options: string[] = [];
  @Prop labels: string[] = [];
  @Prop selected: string = '';
  onPick: (value: string) => void = () => {
  };

  build() {
    Row({ space: 6 }) {
      ForEach(this.options, (v: string, i: number) => {
        Button(this.labels[i])
          .fontSize(scaledFont(11, this.fontScale))
          .fontWeight(FontWeight.Normal)
          .layoutWeight(1)
          .height(32)
          .padding(0)
          .borderRadius(8)
          .fontColor(this.selected === v
            ? $r('app.color.accent') : $r('app.color.text_secondary'))
          .backgroundColor(this.selected === v
            ? $r('app.color.accent_soft') : $r('app.color.bg_surface_tertiary'))
          .border({
            width: 1,
            color: this.selected === v ? $r('app.color.accent_border') : Color.Transparent
          })
          .onClick(() => this.onPick(v))
          .animation({ duration: 200, curve: Curve.Friction })
      }, (_v: string, i: number) => i.toString())
    }
    .width('100%')
  }
}
