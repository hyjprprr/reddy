import { FONT_SCALE_KEY, scaledFont } from '../format/FontScale';
import pasteboard from '@ohos.pasteboard';
import { unifiedDataChannel } from '@kit.ArkData';
import { componentUtils } from '@kit.ArkUI';
import { ConnEntry, ConnTipRow, CS_CONNECTING, CS_FAILED, CS_OK } from '../shell/ConnEntry';
import {
  TREE_FOLDER, TreeRow, folderNameOf, folderSubtreeIds, nameOf, treeRows
} from '../shell/ConnGroup';
import { FolderRec, TreeNodeRef } from '../storage/ConnectionProfile';
import { EmptyState, FolderHeader } from './ShellParts';
import { FloatingInput } from './FloatingInput';
import { TOPO_CLUSTER, TOPO_SENTINEL, TOPO_STANDALONE } from '../service/session/Router';
import { Logger } from '../common/logger/Logger';
import { SettingsStore } from '../service/settings/SettingsStore';
import { KEY_READ_ONLY, KEY_DANGER_CONFIRM } from '../service/settings/SettingsModel';
import {
  ACTIVE_OVERLAY_KEY, OVERLAY_NONE, OVERLAY_CONTEXT, ModalCard,
  claimOverlay, releaseOverlay
} from './OverlayFrame';
import {
  W_FLOATING_CARD, LABEL_COL_W, RADIUS_CARD, RADIUS_PANEL, RADIUS_CONTROL,
  ROW_H, CONTROL_H,
  W_DIALOG_MEDIUM, W_DIALOG_SMALL, VIEWPORT_WIDTH_KEY, capOverlayWidth
} from './UiMetrics';
import { GlassTokens } from './GlassTokens';
import { toastDone, toastFail } from './ActionToast';

/**
 * 连接列表：树形手风琴。
 *
 * 文件夹可以多层嵌套，文件夹与连接都能自由拖动：放到文件夹标题上 = 移入
 * 它的末尾；放到行与行之间的落点上 = 插到那行前面（同级排序）；列表底部
 * 的落点 = 回到顶层。渲染不递归：treeRows 把树摊成带 depth 的平铺行，
 * 一个 ForEach 画完，拖拽与展开状态都按行 id 记。
 */
@Component
export struct ConnPane {
  @StorageLink(FONT_SCALE_KEY) private fontScale: number = 1.0;
  @Prop entries: ConnEntry[] = [];
  @Prop activeId: string = '';
  @Prop compact: boolean = false;
  /** 悬浮导航遮住的底部高度；滚动到底时给末项留位。 */
  @Prop bottomInset: number = 0;
  /** 处于展开状态的文件夹 id；不在列表里的默认折叠，各文件夹独立开合。 */
  @Prop expandedFolders: string[] = [];
  /** 文件夹实体（id + 名字）。 */
  @Prop folders: FolderRec[] = [];
  /** 节点全序表：层级与顺序都来自这里。 */
  @Prop nodes: TreeNodeRef[] = [];
  onSelect: (id: string) => void = () => {
  };
  onRetry: (id: string) => void = () => {
  };
  onRemove: (id: string) => void = () => {
  };
  onCreate: (host: string, port: number, db: number, topology: string, masterName: string,
    password: string, name: string, tls: boolean, caPem: string) => void = () => {
  };
  onUpdate: (id: string, host: string, port: number, db: number, topology: string,
    masterName: string, password: string, name: string, tls: boolean, caPem: string) => void = () => {
  };
  onToggleFolder: (id: string) => void = () => {
  };
  /** 新建文件夹：parentId 为空 = 顶层，子分组由菜单入口或拖拽产生。 */
  onCreateFolder: (name: string, parentId: string) => void = () => {
  };
  onRenameFolder: (id: string, name: string) => void = () => {
  };
  /**
   * 删除文件夹。withChildren=false 时子树里的连接释放到被删文件夹的同级
   * 目录；true 时连同连接一起删除（配置与凭据由外壳清理）。
   */
  onDeleteFolder: (id: string, withChildren: boolean) => void = () => {
  };
  /** 拖动落点：fromId 为被拖节点，toParentId 为目标父，beforeId 为空表示放到末尾。 */
  onMoveNode: (fromId: string, toParentId: string, beforeId: string) => void = () => {
  };
  /**
   * 连接信息卡交给根级渲染：ModalCard 的遮罩是相对父容器 100%，
   * 挂在 ConnPane 内只覆盖当前栏，三栏下另两栏仍可点，形成焦点穿透。
   * 这里只发请求，卡片本体放根 Stack 最后一层。
   */
  onOpenConnInfo: (entry: ConnEntry, triggerId: string) => void = () => {
  };
  /** 当前正被拖动的节点 id 与种类；只用于高亮与预览，数据不放在 drag data 里。 */
  @State private dragId: string = '';
  @State private dragKind: string = '';
  @State private dragOverId: string = '';
  /** true = 悬停在文件夹标题上（移入）；false = 悬停在插入落点上（排到它前面）。 */
  @State private dragOverInto: boolean = false;
  /** 表单当前处于「新建」还是「编辑」；两者共用同一套表单外观。 */
  @State private creating: boolean = false;
  @State private editing: boolean = false;
  /** 连接表单的提示文案（地址不合法等）。 */
  @State private formHint: string = '';
  @State private host: string = '10.0.2.2';
  @State private port: string = '6379';
  @State private db: string = '0';
  @State private password: string = '';
  @State private topology: string = TOPO_STANDALONE;
  /** TLS 加密（rediss）。证书按系统信任链校验，不提供「忽略证书」开关。 */
  @State private tls: boolean = false;
  /** 自定义 CA（PEM）；仅 TLS 生效，留空走系统 CA。 */
  @State private caPem: string = '';
  @State private masterName: string = 'mymaster';
  @State private name: string = '';
  /** 正在编辑的连接 id；空串表示不在编辑态。 */
  @State private editorId: string = '';
  /** 文件夹表单的名字输入。 */
  @State private folderName: string = '';
  /** 正在重命名的文件夹 id；空串表示新建。 */
  @State private folderEditingId: string = '';
  /** 新建子分组时的目标父；空串表示顶层。 */
  @State private folderParent: string = '';
  /** 文件夹表单是否打开。文件夹表单与连接表单互斥，不会同时出现。 */
  @State private folderOpen: boolean = false;
  /** 打开表单时的字段快照：点遮罩离开时用来判断是否需要脏数据确认。 */
  private formSnapshot: string = '';
  private folderSnapshot: string = '';
  @StorageLink(VIEWPORT_WIDTH_KEY) @Watch('resizeForms') private viewportWidth: number = 0;

  /**
   * CustomDialogControllerOptions 没有 maxWidth（写了编译不过）。窗口宽度由
   * 根页写进 AppStorage，这里把 dialog 宽度夹到视口 92%；
   * 360vp 上 400vp 表单会收成 331vp，左右各留 14vp。
   */
  aboutToAppear(): void {
    this.resizeForms();
  }

  private resizeForms(): void {
    const viewport: number = this.viewportWidth;
    if (viewport <= 0 || this.creating || this.editing || this.folderOpen) {
      return;
    }
    this.connDialog = new CustomDialogController({
      builder: this.connForm,
      alignment: DialogAlignment.Center,
      autoCancel: false,
      customStyle: false,
      width: capOverlayWidth(W_DIALOG_MEDIUM, viewport),
      cornerRadius: RADIUS_PANEL,
      backgroundColor: $r('app.color.bg_surface'),
      backgroundBlurStyle: BlurStyle.NONE,
      maskColor: GlassTokens.overlayMask(),
      keyboardAvoidMode: KeyboardAvoidMode.DEFAULT,
      cancel: () => this.onFormCancel()
    });
    this.folderDialog = new CustomDialogController({
      builder: this.folderForm,
      alignment: DialogAlignment.Center,
      autoCancel: false,
      customStyle: false,
      width: capOverlayWidth(W_DIALOG_SMALL, viewport),
      cornerRadius: RADIUS_PANEL,
      backgroundColor: $r('app.color.bg_surface'),
      backgroundBlurStyle: BlurStyle.NONE,
      maskColor: GlassTokens.overlayMask(),
      keyboardAvoidMode: KeyboardAvoidMode.DEFAULT,
      cancel: () => this.onFolderCancel()
    });
  }
  /**
   * 表单从列表内联展开改为窗口居中弹窗：连接表单（新建/编辑共用）与
   * 文件夹表单（新建/子分组/重命名共用）各一个 controller。
   *
   * builder 传 @Builder 方法引用而非调用结果，this 仍指向本面板，
   * $host 等双向绑定、@State 刷新与 scaledFont 都照常工作。
   */
  private connDialog: CustomDialogController = new CustomDialogController({
    builder: this.connForm,
    alignment: DialogAlignment.Center,
    autoCancel: false,
    customStyle: false,
    width: W_DIALOG_MEDIUM,
    cornerRadius: RADIUS_PANEL,
    backgroundColor: $r('app.color.bg_surface'),
    backgroundBlurStyle: BlurStyle.NONE,
    maskColor: GlassTokens.overlayMask(),
    keyboardAvoidMode: KeyboardAvoidMode.DEFAULT,
    cancel: () => this.onFormCancel()
  });
  private folderDialog: CustomDialogController = new CustomDialogController({
    builder: this.folderForm,
    alignment: DialogAlignment.Center,
    autoCancel: false,
    customStyle: false,
    width: W_DIALOG_SMALL,
    cornerRadius: RADIUS_PANEL,
    backgroundColor: $r('app.color.bg_surface'),
    backgroundBlurStyle: BlurStyle.NONE,
    maskColor: GlassTokens.overlayMask(),
    keyboardAvoidMode: KeyboardAvoidMode.DEFAULT,
    cancel: () => this.onFolderCancel()
  });
  /** 正在展开操作条（重命名/删除/子分组）的文件夹 id；空串表示没有。 */
  @State private menuFor: string = '';
  /** 文件夹表单的提示文案（重名等）。 */
  @State private folderHint: string = '';
  /** 编辑按钮与条目共用点击区域：子控件先收到点击，用这个标记挡住父级连接动作。 */
  private suppressSelect: boolean = false;
  /** 鼠标悬浮中的连接 id；空串表示没有悬浮卡片。触屏不会改这个值。 */
  @State private hoveredId: string = '';
  /** 键盘焦点行：与 hover 分开存，焦点不弹 tooltip，只给可见的边框高亮。 */
  @State private focusId: string = '';
  /**
   * PC 右键菜单的目标（连接或文件夹）。
   *
   * 实机验证：受控菜单挂在 ForEach/LazyForEach 的 ListItem 上不会随 @State
   * 重求值，手势版 RightClick 在 PC 模拟器也不触发。唯一可靠方案是把菜单挂到
   * build 顶层（已验证顶层受控 bindMenu 正常），这里存目标对象，onMouse 捕获
   * 右键后赋值驱动顶层菜单。
   */
  @State private ctxEntry: ConnEntry | null = null;
  @State private ctxFolder: TreeRow | null = null;
  @State private ctxMenuShow: boolean = false;
  /**
   * 菜单锚点（相对本面板左上角，vp）。受控 bindMenu 挂在 build 外框，默认
   * placement=BottomLeft 会把菜单压到面板左下；右键时记下鼠标在本面板内的
   * 坐标，用 anchorPosition 让菜单精确落在鼠标处。取不到面板原点时退回行内
   * 相对坐标 event.x/y，至少仍贴近所点的行。
   */
  @State private ctxAnchorX: number = 0;
  @State private ctxAnchorY: number = 0;
  /** 右键菜单与库下拉/刷新菜单共用一把锁。 */
  @StorageLink(ACTIVE_OVERLAY_KEY) @Watch('onActiveOverlayChanged')
  private activeOverlay: string = OVERLAY_NONE;

  // ---------------------------------------------------------------- 左滑删除

  /** 子树（含嵌套子文件夹）里是否有连接：空文件夹删除不用弹窗确认。 */
  private hasEntriesIn(folderId: string): boolean {
    const doomed: string[] = folderSubtreeIds(this.nodes, folderId);
    for (let i: number = 0; i < this.nodes.length; i++) {
      const node: TreeNodeRef = this.nodes[i];
      if (node.kind === TREE_FOLDER) {
        continue;
      }
      if (doomed.indexOf(node.parentId) >= 0) {
        return true;
      }
    }
    return false;
  }

  /** 左滑露出的删除按钮：整块 danger 底色。连接直接删，文件夹走确认弹窗。 */
  @Builder
  deleteSwipe(row: TreeRow) {
    Row() {
      Text('删除')
        .fontSize(scaledFont(11, this.fontScale))
        .fontWeight(FontWeight.Medium)
        .fontColor($r('app.color.text_on_danger'))
    }
    .width(56)
    .height('100%')
    .justifyContent(FlexAlign.Center)
    .borderRadius(RADIUS_CONTROL)
    .backgroundColor($r('app.color.danger'))
    .onClick(() => {
      if (row.kind === TREE_FOLDER) {
        this.confirmDeleteFolder(row);
      } else if (row.entry !== null) {
        this.onRemove(row.entry.profile.id);
      }
    })
  }

  /**
   * 文件夹删除的确认弹窗：问用户子树里的链接要不要一起删。
   * 「保留」把链接释放到被删文件夹的同级目录；「一并删除」连配置凭据清掉。
   */
  private confirmDeleteFolder(row: TreeRow): void {
    if (!this.hasEntriesIn(row.id)) {
      this.onDeleteFolder(row.id, false);
      return;
    }
    AlertDialog.show({
      title: '删除文件夹',
      message: '「' + row.name + '」里还有链接。是否将它们一并删除？\n选择保留时，这些链接会移动到被删文件夹所在的位置。',
      primaryButton: {
        value: '保留链接',
        action: () => this.onDeleteFolder(row.id, false)
      },
      secondaryButton: {
        value: '一并删除',
        fontColor: $r('app.color.danger'),
        action: () => this.onDeleteFolder(row.id, true)
      }
    });
  }

  private submit(): void {
    const port: number = Number(this.port);
    const db: number = Number(this.db);
    if (this.host.trim().length === 0) {
      this.formHint = '主机不能为空';
      return;
    }
    if (!isFinite(port) || port <= 0 || port > 65535) {
      this.formHint = '端口需要在 1 到 65535 之间';
      return;
    }
    this.formHint = '';
    if (this.editing && this.editorId.length > 0) {
      // 编辑：地址也可以改。密码留空表示沿用原密码，不清空
      this.onUpdate(this.editorId, this.host.trim(), port, isFinite(db) ? db : 0,
        this.topology, this.masterName.trim(), this.password, this.name.trim(), this.tls,
        this.tls ? this.caPem.trim() : '');
      this.editorId = '';
    } else {
      // 新建：连接一律进顶层，放进哪个文件夹由用户事后拖进去
      this.onCreate(this.host.trim(), port, isFinite(db) ? db : 0, this.topology,
        this.masterName.trim(), this.password, this.name.trim(), this.tls,
        this.tls ? this.caPem.trim() : '');
    }
    this.creating = false;
    this.editing = false;
    this.password = '';
    this.name = '';
    this.connDialog.close();
  }

  private openEditor(entry: ConnEntry): void {
    this.editorId = entry.profile.id;
    this.hoveredId = '';
    this.creating = false;
    this.editing = true;
    this.formHint = '';
    this.folderOpen = false;
    // 回填成与新建时一样的字段，编辑页与新建页长得完全一致
    this.host = entry.profile.host;
    this.port = entry.profile.port.toString();
    this.db = entry.profile.db.toString();
    this.topology = entry.profile.topology === TOPO_SENTINEL ? TOPO_SENTINEL
      : (entry.profile.topology === TOPO_CLUSTER ? TOPO_CLUSTER : TOPO_STANDALONE);
    this.masterName = entry.profile.masterName;
    this.name = entry.profile.name;
    this.tls = entry.profile.tls;
    this.caPem = entry.profile.caPem;
    // 密码不回显（安全存储里的原文不往界面搬），留空表示不改
    this.password = '';
    this.formSnapshot = this.formSignature();
    this.connDialog.open();
  }

  /** 打开新建连接表单：清掉编辑态的残留字段。 */
  private openCreate(): void {
    this.creating = true;
    this.editing = false;
    this.editorId = '';
    this.formHint = '';
    // 文件夹表单与连接表单互斥：两个都开着的话「保存」指向哪个就不明确了
    this.closeFolderForm();
    this.host = '10.0.2.2';
    this.port = '6379';
    this.db = '0';
    this.topology = TOPO_STANDALONE;
    this.masterName = 'mymaster';
    this.name = '';
    this.password = '';
    this.tls = false;
    this.caPem = '';
    this.formSnapshot = this.formSignature();
    this.connDialog.open();
  }

  private closeFolderForm(): void {
    this.folderOpen = false;
    this.folderName = '';
    this.folderEditingId = '';
    this.folderParent = '';
    this.folderHint = '';
    this.folderSnapshot = '';
    this.folderDialog.close();
  }

  /** 打开新建文件夹表单。parentId 为空 = 顶层。 */
  private openFolderCreate(parentId: string): void {
    this.folderOpen = true;
    this.folderName = '';
    this.folderEditingId = '';
    this.folderParent = parentId;
    this.folderHint = '';
    this.creating = false;
    this.editing = false;
    this.editorId = '';
    this.formHint = '';
    this.folderSnapshot = this.folderSignature();
    this.connDialog.close();
    this.folderDialog.open();
  }

  /** 打开重命名文件夹表单：把原名带进去，让用户知道在改哪一个。 */
  private openFolderRename(id: string, name: string): void {
    this.folderOpen = true;
    this.folderName = name;
    this.folderEditingId = id;
    this.folderParent = '';
    this.folderHint = '';
    this.menuFor = '';
    this.creating = false;
    this.editing = false;
    this.editorId = '';
    this.formHint = '';
    this.folderSnapshot = this.folderSignature();
    this.connDialog.close();
    this.folderDialog.open();
  }

  /** 表单字段的扁平签名：只用于对比「开窗后有没有改过」，不参与业务。 */
  private formSignature(): string {
    return [this.host, this.port, this.db, this.topology, this.masterName,
      this.password, this.name, this.tls ? '1' : '0', this.caPem].join('\u001f');
  }

  private folderSignature(): string {
    return [this.folderName, this.folderParent, this.folderEditingId].join('\u001f');
  }

  /** 表单 autoCancel=false：点遮罩会进 cancel，但已有输入时先问一句再丢。 */
  private onFormCancel(): void {
    if (this.formSignature() !== this.formSnapshot) {
      AlertDialog.show({
        title: '放弃修改',
        message: '表单内容已修改，关闭后不会保存。确认放弃吗？',
        primaryButton: {
          value: '继续编辑',
          action: () => {
          }
        },
        secondaryButton: {
          value: '放弃修改',
          fontColor: $r('app.color.danger'),
          action: () => this.closeForms()
        }
      });
      return;
    }
    this.closeForms();
  }

  private onFolderCancel(): void {
    if (this.folderSignature() !== this.folderSnapshot) {
      AlertDialog.show({
        title: '放弃修改',
        message: '文件夹名称已修改，关闭后不会保存。确认放弃吗？',
        primaryButton: {
          value: '继续编辑',
          action: () => {
          }
        },
        secondaryButton: {
          value: '放弃修改',
          fontColor: $r('app.color.danger'),
          action: () => this.closeFolderForm()
        }
      });
      return;
    }
    this.closeFolderForm();
  }

  private closeForms(): void {
    this.creating = false;
    this.editing = false;
    this.editorId = '';
    this.formHint = '';
    this.formSnapshot = '';
    this.connDialog.close();
    this.closeFolderForm();
  }

  /** 同父文件夹的名字列表，重名检查用。 */
  private siblingFolderNames(parentId: string): string[] {
    const out: string[] = [];
    for (let i: number = 0; i < this.nodes.length; i++) {
      const node: TreeNodeRef = this.nodes[i];
      if (node.kind !== TREE_FOLDER || node.parentId !== parentId) {
        continue;
      }
      const name: string = folderNameOf(this.folders, node.id);
      if (name.length > 0) {
        out.push(name);
      }
    }
    return out;
  }

  private submitFolder(): void {
    const name: string = this.folderName.trim();
    if (name.length === 0) {
      this.folderHint = '名称不能为空';
      return;
    }
    // 重名检查放在界面层：创建函数只管静默忽略重名，用户会看不到任何反馈
    const siblings: string[] = this.siblingFolderNames(this.folderParent);
    if (siblings.indexOf(name) >= 0 && name !== folderNameOf(this.folders, this.folderEditingId)) {
      this.folderHint = '同级已经有同名文件夹了';
      return;
    }
    if (this.folderEditingId.length > 0) {
      this.onRenameFolder(this.folderEditingId, name);
    } else {
      this.onCreateFolder(name, this.folderParent);
    }
    this.closeFolderForm();
  }

  // ---------------------------------------------------------------- 拖拽

  /** 拖动预览：只显示名字，不显示地址，避免拖影里塞进一整块文字。 */
  @Builder
  dragGhost(name: string) {
    Text(name)
      .fontSize(scaledFont(12, this.fontScale))
      .fontWeight(FontWeight.Medium)
      .fontColor($r('app.color.text_primary'))
      .padding({ left: 12, right: 12, top: 7, bottom: 7 })
      .backgroundColor($r('app.color.glass_bg'))
      .borderRadius(8)
      .shadow({ radius: 16, color: $r('app.color.glass_shadow'), offsetX: 0, offsetY: 4 })
  }

  private beginDrag(id: string, kind: string, name: string, event: DragEvent): DragItemInfo {
    this.dragId = id;
    this.dragKind = kind;
    // 拖动与悬浮卡片同时出现会挡住落点，开始拖动就先收掉卡片
    this.hoveredId = '';
    const data = new unifiedDataChannel.UnifiedData();
    const text = new unifiedDataChannel.PlainText();
    text.textContent = id;
    data.addRecord(text);
    event.setData(data);
    return { builder: () => {
      this.dragGhost(name)
    } };
  }

  private finishDrag(): void {
    this.dragId = '';
    this.dragKind = '';
    this.dragOverId = '';
    this.dragOverInto = false;
  }

  private dropAt(toParentId: string, beforeId: string): void {
    const from: string = this.dragId;
    this.finishDrag();
    if (from.length === 0) {
      return;
    }
    this.onMoveNode(from, toParentId, beforeId);
  }

  /**
   * 行与行之间的插入落点：拖到上面 = 排到这一行前面（进入它的父级）。
   *
   * 悬停时显示一条主题色指示线；文件夹标题栏另有一个「移入」落点，
   * 两类落点覆盖了排序与嵌套两种动作。
   */
  @Builder
  dropGap(row: TreeRow) {
    Column() {
      Column()
        .width('100%')
        .height(2.5)
        .borderRadius(1.5)
        .backgroundColor($r('app.color.accent'))
        .margin({ left: 6 + row.depth * 16 })
        .opacity(this.dragOverId === row.id && !this.dragOverInto ? 1 : 0)
        .animation({ duration: 120, curve: Curve.EaseInOut })
    }
    .width('100%')
    .height(14)
    .justifyContent(FlexAlign.Center)
    .onDragEnter(() => {
      if (this.dragId.length > 0 && this.dragId !== row.id) {
        this.dragOverId = row.id;
        this.dragOverInto = false;
      }
    })
    .onDragLeave(() => {
      if (this.dragOverId === row.id && !this.dragOverInto) {
        this.dragOverId = '';
      }
    })
    .onDrop(() => {
      if (this.dragId.length === 0 || this.dragId === row.id) {
        this.finishDrag();
        return;
      }
      this.dropAt(row.parentId, row.id);
    })
  }

  /**
   * 文件夹行：标题栏是「移入」落点，顶部 14vp 的横带是「排到它前面」落点。
   *
   * 两块落点叠在同一行上（Stack）：横带盖住标题栏上沿，拖拽悬停在那里时
   * 事件只落横带、不落标题栏；横带平时透明，点击它也转给开合动作，
   * 不拖拽的时候手感与整条标题栏无异。
   */
  @Builder
  folderRow(row: TreeRow) {
    Stack({ alignContent: Alignment.TopStart }) {
      Column() {
        FolderHeader({
          title: row.name,
          count: row.count,
          expanded: row.expanded,
          depth: row.depth,
          dragOver: this.dragOverId === row.id && this.dragOverInto,
          onToggle: () => this.onToggleFolder(row.id),
          onMenu: () => {
            this.menuFor = this.menuFor === row.id ? '' : row.id;
          }
        })
      }
      .width('100%')
      .onDragEnter(() => {
        if (this.dragId.length > 0 && this.dragId !== row.id) {
          this.dragOverId = row.id;
          this.dragOverInto = true;
        }
      })
      .onDragLeave(() => {
        if (this.dragOverId === row.id && this.dragOverInto) {
          this.dragOverId = '';
        }
      })
      .onDrop(() => {
        if (this.dragId.length === 0) {
          this.finishDrag();
          return;
        }
        // 拖到自己头上 = 原地不动；其余整棵搬进这个文件夹的末尾
        if (this.dragId === row.id) {
          this.finishDrag();
          return;
        }
        this.dropAt(row.id, '');
      })

      // 顶部横带：插到这个文件夹前面。盖在标题栏上沿，点击转给开合
      Row()
        .width('100%')
        .height(14)
        .onDragEnter(() => {
          if (this.dragId.length > 0 && this.dragId !== row.id) {
            this.dragOverId = row.id;
            this.dragOverInto = false;
          }
        })
        .onDragLeave(() => {
          if (this.dragOverId === row.id && !this.dragOverInto) {
            this.dragOverId = '';
          }
        })
        .onDrop(() => {
          if (this.dragId.length === 0 || this.dragId === row.id) {
            this.finishDrag();
            return;
          }
          this.dropAt(row.parentId, row.id);
        })
        .onClick(() => this.onToggleFolder(row.id))
    }
    .width('100%')
    .draggable(true)
    // 注意：源上不要挂 onDragEnd。松手时它可能先于落点的 onDrop 触发，
    // 把 dragId 清空后 onDrop 拿到空 id 直接返回——拖拽看起来就「没反应」。
    // dragId 的清理交给各个 onDrop（dropAt 里统一收口）
    .onDragStart((event: DragEvent) => this.beginDrag(row.id, TREE_FOLDER, row.name, event))
    // PC 右键：onMouse 捕获后交给顶层受控菜单（行内菜单在模拟器不响应）。
    // 触屏长按仍走手势版；标题上的 ⋯ 内联条继续保留，多入口并存。
    .onMouse((event: MouseEvent) => this.onRowMouse(event, null, row))
    .bindContextMenu(() => {
      this.folderContextMenu(row)
    }, ResponseType.LongPress)
  }

  /** 文件夹操作条：新建子分组、重命名、删除。文件夹是独立实体，这些事从这里发起。 */
  @Builder
  folderMenu(row: TreeRow) {
    Row({ space: 14 }) {
      Text('新建子分组')
        .fontSize(scaledFont(10.5, this.fontScale))
        .fontColor($r('app.color.accent'))
        .onClick(() => this.openFolderCreate(row.id))
      Text('重命名')
        .fontSize(scaledFont(10.5, this.fontScale))
        .fontColor($r('app.color.accent'))
        .onClick(() => this.openFolderRename(row.id, row.name))
      Text('删除文件夹')
        .fontSize(scaledFont(10.5, this.fontScale))
        .fontColor($r('app.color.danger'))
        .onClick(() => {
          this.menuFor = '';
          this.confirmDeleteFolder(row);
        })
    }
    .width('100%')
    .justifyContent(FlexAlign.End)
    .padding({ right: 10, top: 3, bottom: 1 })
  }

  /**
   * 文件夹右键/长按菜单。PC 鼠标没有左滑手势，删除与全部基础操作都必须在
   * 菜单上再挂一份；这里与内联操作条共用同一批 action，行为完全一致。
   */
  @Builder
  folderContextMenu(row: TreeRow) {
    Menu() {
      MenuItem({ content: row.expanded ? '折叠文件夹' : '展开文件夹' })
        .onClick(() => this.onToggleFolder(row.id))
      MenuItem({ content: '新建子分组' })
        .onClick(() => this.openFolderCreate(row.id))
      MenuItem({ content: '重命名' })
        .onClick(() => this.openFolderRename(row.id, row.name))
      MenuItem({ content: '复制文件夹名' })
        .onClick(() => {
          try {
            pasteboard.getSystemPasteboard().setDataSync(
              pasteboard.createData(pasteboard.MIMETYPE_TEXT_PLAIN, row.name));
            toastDone('已复制文件夹名');
          } catch (err) {
            Logger.warn('复制文件夹名失败：' + (err as Error).message, 'ui');
            toastFail('复制文件夹名失败：' + (err as Error).message);
          }
        })
      MenuItem({ content: '删除文件夹' })
        .contentFontColor($r('app.color.danger'))
        .onClick(() => this.confirmDeleteFolder(row))
    }
  }

  /**
   * 连接悬浮卡片：名称 / URL / 角色或模式 / 服务端版本。
   *
   * URL 已经带上主机和端口，不再单列两项；值全部来自 ConnEntry 的会话缓存，
   * 未连接或 INFO 不可用时用配置里的拓扑兜底，不为了一个 tooltip 去新开连接。
   */
  /**
   * 连接卡的稳定 id：ModalCard 关闭后据此归还焦点。
   * 行内「信息」文字按钮已去掉，连接信息只走右键/长按菜单；
   * MenuItem 关窗后已不在树里，统一归还到同一条连接卡（本身 focusable）。
   */
  private infoTriggerId(entry: ConnEntry): string {
    return 'conn-info-trigger-' + entry.profile.id;
  }

  /** 触屏/键盘共用的连接信息入口：不依赖 hover，因此纯触屏也能读到详情。 */
  private openConnInfo(entry: ConnEntry): void {
    this.suppressSelect = true;
    this.hoveredId = '';
    this.onOpenConnInfo(entry, this.infoTriggerId(entry));
    setTimeout(() => {
      this.suppressSelect = false;
    }, 120);
  }

  @Builder
  connTooltip(entry: ConnEntry) {
    Column({ space: 7 }) {
      ForEach(entry.tooltipRows(), (row: ConnTipRow) => {
        Row({ space: 8 }) {
          Text(row.label)
            .fontSize(scaledFont(10.5, this.fontScale))
            .fontColor($r('app.color.text_secondary'))
            .width(LABEL_COL_W)
          Text(row.value)
            .fontSize(scaledFont(10.5, this.fontScale))
            .fontColor($r('app.color.text_primary'))
            .layoutWeight(1)
            .maxLines(2)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
        }
        .width('100%')
        .alignItems(VerticalAlign.Center)
      }, (row: ConnTipRow) => row.label)
    }
    .width(W_FLOATING_CARD)
    .padding({ left: 12, right: 12, top: 11, bottom: 11 })
    .backgroundColor($r('app.color.bg_surface_secondary'))
    .borderRadius(RADIUS_CARD)
    .border({ width: 1, color: $r('app.color.border_default') })
    .shadow({ radius: 12, color: GlassTokens.overlayShadow(), offsetX: 0, offsetY: 5 })
  }

  /**
   * 单条连接卡片：顶层与任意层级共用同一份实现，深度缩进在外层控制。
   * 所有手势（选择/拖动/右键菜单）都挂在卡片上，与所在容器无关。
   */
  @Builder
  entryCard(entry: ConnEntry, parentId: string) {
    Column({ space: 3 }) {
      Row({ space: 6 }) {
        Text(nameOf(entry))
          .fontSize(scaledFont(12.5, this.fontScale))
          .fontWeight(FontWeight.Medium)
          .fontColor($r('app.color.text_primary'))
          .maxLines(1)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
          .layoutWeight(1)
        Row({ space: 4 }) {
          if (entry.profile.credentialPending) {
            Text('待补全')
              .fontSize(scaledFont(9, this.fontScale))
              .fontColor($r('app.color.danger'))
          }
          if (SettingsStore.resolveBoolean(KEY_READ_ONLY, entry.profile.id)) {
            Text('只读')
              .fontSize(scaledFont(9, this.fontScale))
              .fontColor($r('app.color.warning'))
          }
          if (SettingsStore.resolve(KEY_DANGER_CONFIRM) === 'off') {
            Text('危险')
              .fontSize(scaledFont(10, this.fontScale))
              .fontColor($r('app.color.danger'))
          }
          Circle()
            .width(6)
            .height(6)
            .fill(entry.isOk() ? $r('app.color.success')
              : (entry.isReconnecting() ? $r('app.color.warning')
                : (entry.isFailed() ? $r('app.color.danger') : $r('app.color.text_tertiary'))))
          Text(entry.statusLabel())
            .fontSize(scaledFont(10, this.fontScale))
            .fontColor(entry.isOk() ? $r('app.color.success')
              : (entry.isReconnecting() ? $r('app.color.warning')
                : (entry.isFailed() ? $r('app.color.danger') : $r('app.color.text_tertiary'))))
        }
        // 长按在真机可用，但模拟器注入会先触发 onClick 直接连上；
        // 显式的编辑入口让触屏与键鼠都能稳定到达同一表单
        Text('编辑')
          .fontSize(scaledFont(9, this.fontScale))
          .fontColor($r('app.color.accent'))
          .padding({ left: 4, right: 4, top: 2, bottom: 2 })
          .onClick(() => {
            this.suppressSelect = true;
            this.openEditor(entry);
            // 子控件点击未必会冒泡到父级（不同实现不一样）；兜底定时清除，
            // 否则下一次点连接会被上一次的标记误吞掉
            setTimeout(() => {
              this.suppressSelect = false;
            }, 120);
          })
      }

      Text(entry.profile.describe())
        .fontSize(scaledFont(10.5, this.fontScale))
        .fontColor($r('app.color.text_secondary'))
        .maxLines(1)
        .textOverflow({ overflow: TextOverflow.Ellipsis })
        .width('100%')

      if ((entry.isFailed() || entry.isReconnecting()) && entry.detail.length > 0) {
        Row({ space: 6 }) {
          Text(entry.detail)
            .fontSize(scaledFont(10, this.fontScale))
            .fontColor(entry.isReconnecting() ? $r('app.color.warning') : $r('app.color.danger'))
            .layoutWeight(1)
            .maxLines(2)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
          Text('重试')
            .fontSize(scaledFont(10, this.fontScale))
            .fontWeight(FontWeight.Medium)
            .fontColor($r('app.color.accent'))
            .onClick(() => this.onRetry(entry.profile.id))
        }
        .width('100%')
        .padding({ top: 2 })
      }
    }
    .width('100%')
    // 常规两行内容正好 40vp；失败详情多一行时由内容撑开，不硬裁切。
    .constraintSize({ minHeight: ROW_H })
    .alignItems(HorizontalAlign.Start)
    .padding({ left: 10, right: 10, top: 4, bottom: 4 })
    .borderRadius(RADIUS_CARD)
    .backgroundColor(this.activeId === entry.profile.id
      || this.hoveredId === entry.profile.id || this.focusId === entry.profile.id
      ? $r('app.color.accent_soft') : Color.Transparent)
    .border({
      width: 1,
      color: this.activeId === entry.profile.id || this.focusId === entry.profile.id
        ? $r('app.color.accent_border') : Color.Transparent
    })
    .onClick(() => {
      if (this.suppressSelect) {
        this.suppressSelect = false;
        return;
      }
      this.onSelect(entry.profile.id);
    })
    // 连接本身可拖动；拖到另一条连接上 = 排到它前面（进入它所在的父级）
    .draggable(true)
    .onDragStart((event: DragEvent) => this.beginDrag(entry.profile.id, 'entry',
      nameOf(entry), event))
    .onDrop(() => {
      if (this.dragId.length === 0 || this.dragId === entry.profile.id) {
        this.finishDrag();
        return;
      }
      this.dropAt(parentId, entry.profile.id);
    })
    // PC 右键：onMouse 捕获后交给顶层受控菜单；触屏长按仍走手势版。
    .onMouse((event: MouseEvent) => this.onRowMouse(event, entry, null))
    .bindContextMenu(() => {
      this.entryMenu(entry)
    }, ResponseType.LongPress)
    // 鼠标悬浮显示服务摘要；onHover 是鼠标事件，触屏点按不会误弹卡片
    .onHover((isHover: boolean) => {
      if (isHover) {
        this.hoveredId = entry.profile.id;
      } else if (this.hoveredId === entry.profile.id) {
        this.hoveredId = '';
      }
    })
    .focusable(true)
    .id(this.infoTriggerId(entry))
    .onFocus(() => {
      this.focusId = entry.profile.id;
    })
    .onBlur(() => {
      this.focusId = '';
    })
    .bindPopup(this.hoveredId === entry.profile.id, {
      builder: () => {
        this.connTooltip(entry)
      },
      placement: Placement.Right,
      enableArrow: true,
      autoCancel: false,
      mask: false,
      backgroundBlurStyle: BlurStyle.NONE,
      popupColor: $r('app.color.bg_surface_secondary'),
      targetSpace: 10
    })
  }

  /** 连接行：按深度缩进；嵌套层画一条上实下虚的渐变引导轨归拢视觉。 */
  @Builder
  entryRow(row: TreeRow) {
    Row({ space: 6 }) {
      if (row.depth > 0) {
        Column()
          .width(2.5)
          .borderRadius(2)
          .alignSelf(ItemAlign.Stretch)
          .linearGradient({
            angle: 180,
            colors: [
              [$r('app.color.rail_line'), 0],
              [$r('app.color.rail_line'), 0.55],
              [Color.Transparent, 1]
            ]
          })
      }
      this.entryCard(row.entry!, row.parentId)
    }
    .width('100%')
    .padding({ left: 4 + row.depth * 16, right: 3 })
    .alignItems(VerticalAlign.Center)
  }

  private entryById(id: string): ConnEntry | null {
    for (let i: number = 0; i < this.entries.length; i++) {
      if (this.entries[i].profile.id === id) {
        return this.entries[i];
      }
    }
    return null;
  }

  /**
   * 条目的身份串：改名、改地址、状态变化都会让它变。
   *
   * ForEach 只在 key 变化时重建节点，所以凡是「显示内容会变」的东西
   * 都得进 key，否则改动落在盘上、界面却停在旧样子。
   */
  private entryKey(entry: ConnEntry): string {
    return entry.profile.id + ':' + entry.status + ':' + nameOf(entry) + ':' + entry.tooltipKey();
  }

  @Builder
  entryMenu(entry: ConnEntry) {
    Menu() {
      MenuItem({ content: entry.isOk() ? '重新连接' : '连接' })
        .onClick(() => this.onSelect(entry.profile.id))
      MenuItem({ content: '编辑连接' })
        .onClick(() => this.openEditor(entry))
      MenuItem({ content: '复制地址' })
        .onClick(() => {
          // 复制走剪贴板，结果由 toast 明示，不再让用户靠粘贴猜成没成
          try {
            pasteboard.getSystemPasteboard().setDataSync(
              pasteboard.createData(pasteboard.MIMETYPE_TEXT_PLAIN, entry.profile.describe()));
            toastDone('已复制连接地址');
          } catch (err) {
            Logger.warn('复制地址失败：' + (err as Error).message, 'ui');
            toastFail('复制地址失败：' + (err as Error).message);
          }
        })
      MenuItem({ content: '删除连接' })
        .onClick(() => this.onRemove(entry.profile.id))
    }
  }

  /**
   * 顶层右键菜单：按当前目标渲染连接或文件夹的操作。
   * 挂在 build 最外层（非 ForEach 行内），isShow 由 @State 驱动，实机验证可靠。
   */
  @Builder
  topMenu() {
    Menu() {
      if (this.ctxFolder !== null) {
        MenuItem({ content: this.ctxFolder!.expanded ? '折叠文件夹' : '展开文件夹' })
          .onClick(() => {
            const row = this.ctxFolder!;
            this.closeCtxMenu();
            this.onToggleFolder(row.id);
          })
        MenuItem({ content: '新建子分组' })
          .onClick(() => {
            const id = this.ctxFolder!.id;
            this.closeCtxMenu();
            this.openFolderCreate(id);
          })
        MenuItem({ content: '重命名' })
          .onClick(() => {
            const row = this.ctxFolder!;
            this.closeCtxMenu();
            this.openFolderRename(row.id, row.name);
          })
        MenuItem({ content: '复制文件夹名' })
          .onClick(() => {
            const name = this.ctxFolder!.name;
            this.closeCtxMenu();
            try {
            pasteboard.getSystemPasteboard().setDataSync(
              pasteboard.createData(pasteboard.MIMETYPE_TEXT_PLAIN, name));
            toastDone('已复制文件夹名');
          } catch (err) {
            Logger.warn('复制文件夹名失败：' + (err as Error).message, 'ui');
            toastFail('复制文件夹名失败：' + (err as Error).message);
          }
          })
        MenuItem({ content: '删除文件夹' })
          .contentFontColor($r('app.color.danger'))
          .onClick(() => {
            const row = this.ctxFolder!;
            this.closeCtxMenu();
            this.confirmDeleteFolder(row);
          })
      } else if (this.ctxEntry !== null) {
        MenuItem({ content: this.ctxEntry!.isOk() ? '重新连接' : '连接' })
          .onClick(() => {
            const id = this.ctxEntry!.profile.id;
            this.closeCtxMenu();
            this.onSelect(id);
          })
        MenuItem({ content: '编辑连接' })
          .onClick(() => {
            const entry = this.ctxEntry!;
            this.closeCtxMenu();
            this.openEditor(entry);
          })
        MenuItem({ content: '连接信息' })
          .onClick(() => {
            const entry = this.ctxEntry!;
            this.closeCtxMenu();
            this.openConnInfo(entry);
          })
        MenuItem({ content: '复制地址' })
          .onClick(() => {
            const desc = this.ctxEntry!.profile.describe();
            this.closeCtxMenu();
            try {
              pasteboard.getSystemPasteboard().setDataSync(
                pasteboard.createData(pasteboard.MIMETYPE_TEXT_PLAIN, desc));
              toastDone('已复制连接地址');
            } catch (err) {
              Logger.warn('复制地址失败：' + (err as Error).message, 'ui');
              toastFail('复制地址失败：' + (err as Error).message);
            }
          })
        MenuItem({ content: '删除连接' })
          .contentFontColor($r('app.color.danger'))
          .onClick(() => {
            const id = this.ctxEntry!.profile.id;
            this.closeCtxMenu();
            this.onRemove(id);
          })
      }
    }
    // Menu 默认 16fp，比界面文字（10-12.5fp）大一圈；统一到正文档并跟随全局字号
    .font({ size: scaledFont(11, this.fontScale) })
  }

  /** 库下拉或刷新菜单拿到锁时，右键菜单立即收起。 */
  private onActiveOverlayChanged(): void {
    if (this.activeOverlay !== OVERLAY_CONTEXT && this.ctxMenuShow) {
      this.closeCtxMenu();
    }
  }

  private closeCtxMenu(): void {
    this.ctxMenuShow = false;
    this.ctxEntry = null;
    this.ctxFolder = null;
    releaseOverlay(OVERLAY_CONTEXT);
  }

  /** 行内 onMouse：右键时把目标交给顶层受控菜单。模拟器 button=2 / 真机=1，都认。 */
  private onRowMouse(event: MouseEvent, entry: ConnEntry | null, folder: TreeRow | null): void {
    const right: boolean = event.button === MouseButton.Right || event.button === 2;
    const click: boolean = event.action === MouseAction.Press || event.action === MouseAction.Release;
    if (right && click) {
      if (!claimOverlay(OVERLAY_CONTEXT)) {
        return;
      }
      // 右键与悬浮卡片会同时触发：收掉卡片，免得菜单和数据摘要叠在一起
      this.hoveredId = '';
      this.ctxEntry = entry;
      this.ctxFolder = folder;
      this.updateAnchor(event);
      this.ctxMenuShow = true;
    }
  }

  /**
   * 记下鼠标相对本面板左上角的坐标，作为受控菜单的 anchorPosition。
   *
   * windowX/Y 是相对应用窗口的坐标（vp），面板自身在窗口里的偏移用
   * getRectangleById 取（返回 px，需 px2vp）。相减即得到面板内坐标。
   * 取不到面板 id 时退回行内相对坐标，菜单仍贴近所点的行。
   */
  private updateAnchor(event: MouseEvent): void {
    try {
      const rect: componentUtils.ComponentInfo = componentUtils.getRectangleById('conn-pane-root');
      this.ctxAnchorX = Math.max(0, event.windowX - px2vp(rect.windowOffset.x));
      this.ctxAnchorY = Math.max(0, event.windowY - px2vp(rect.windowOffset.y));
    } catch (err) {
      this.ctxAnchorX = event.x;
      this.ctxAnchorY = event.y;
    }
  }

  /**
   * 连接表单：新建与编辑共用同一份实现。
   *
   * 两个入口长得一模一样，只有标题和主按钮文案不同。表单里刻意没有
   * 文件夹字段：文件夹是独立实体，连接建好之后拖进去。
   */
  @Builder
  connForm() {
    Column({ space: 6 }) {
      Text(this.editing ? '编辑连接' : '新建连接')
        .fontSize(scaledFont(13, this.fontScale))
        .fontWeight(FontWeight.Medium)
        .fontColor($r('app.color.text_primary'))
        // 占满整行让文字左对齐，与下面的字段行共用一条左边缘
        .width('100%')
      // 拓扑与传输是两个正交维度，拆成两行：三栏窄栏（PANE_CONNS_MIN=168）
      // 下各自 wrap，不再把四枚 chip 挤成一条越界的 Row。间距放在 chip 的
      // margin 上，绕开 FlexOptions.space 在不同 SDK 版本的类型差异。
      Flex({ wrap: FlexWrap.Wrap }) {
        Text('单机')
          .fontSize(scaledFont(11, this.fontScale))
          // 与输入框同高 30vp，整张表单只有一种控件高度
          .height(CONTROL_H)
          .padding({ left: 11, right: 11 })
          .margin({ right: 6, bottom: 6 })
          .borderRadius(8)
          .fontColor(this.topology === TOPO_STANDALONE ? $r('app.color.accent') : $r('app.color.text_secondary'))
          .backgroundColor(this.topology === TOPO_STANDALONE
            ? $r('app.color.accent_soft') : $r('app.color.bg_code'))
          .border({
            width: 1,
            color: this.topology === TOPO_STANDALONE ? $r('app.color.accent_border') : Color.Transparent
          })
          .onClick(() => this.topology = TOPO_STANDALONE)
        Text('Sentinel')
          .fontSize(scaledFont(11, this.fontScale))
          // 与输入框同高 30vp，整张表单只有一种控件高度
          .height(CONTROL_H)
          .padding({ left: 11, right: 11 })
          .margin({ right: 6, bottom: 6 })
          .borderRadius(8)
          .fontColor(this.topology === TOPO_SENTINEL ? $r('app.color.accent') : $r('app.color.text_secondary'))
          .backgroundColor(this.topology === TOPO_SENTINEL
            ? $r('app.color.accent_soft') : $r('app.color.bg_code'))
          .border({
            width: 1,
            color: this.topology === TOPO_SENTINEL ? $r('app.color.accent_border') : Color.Transparent
          })
          .onClick(() => this.topology = TOPO_SENTINEL)
        Text('Cluster')
          .fontSize(scaledFont(11, this.fontScale))
          // 与输入框同高 30vp，整张表单只有一种控件高度
          .height(CONTROL_H)
          .padding({ left: 11, right: 11 })
          .margin({ right: 6, bottom: 6 })
          .borderRadius(8)
          .fontColor(this.topology === TOPO_CLUSTER
            ? $r('app.color.accent') : $r('app.color.text_secondary'))
          .backgroundColor(this.topology === TOPO_CLUSTER
            ? $r('app.color.accent_soft') : $r('app.color.bg_code'))
          .border({
            width: 1,
            color: this.topology === TOPO_CLUSTER ? $r('app.color.accent_border') : Color.Transparent
          })
          .onClick(() => this.topology = TOPO_CLUSTER)
      }
      .width('100%')

      // 传输方式与拓扑正交：单机、Sentinel、Cluster 都可能走加密端口。
      // 一个滑动开关即可表达开/关，比「明文 / TLS」两枚胶囊更省地方；
      // 文字区 layoutWeight(1) 吸收窄栏收缩，Toggle 固定宽不越界。
      // 默认走系统信任链；私有 CA / 自签名场景可在此粘贴 PEM（不做「跳过校验」）。
      Row() {
        Column() {
          Text('TLS 加密连接')
            .fontSize(scaledFont(11, this.fontScale))
            .fontColor($r('app.color.text_primary'))
          Text('启用后走 rediss://，按系统信任链校验；自签名证书会被拒绝。')
            .fontSize(scaledFont(10, this.fontScale))
            .fontColor($r('app.color.text_secondary'))
            .margin({ top: 2 })
        }
        .alignItems(HorizontalAlign.Start)
        .layoutWeight(1)

        Toggle({ type: ToggleType.Switch, isOn: this.tls })
          .selectedColor($r('app.color.accent'))
          .onChange((on: boolean) => {
            this.tls = on;
          })
      }
      // 与输入框共用同一套字段底色/圆角/描边，TLS 不再是无底色的"裸露"一行
      .width('100%')
      .padding({ left: 10, right: 10, top: 5, bottom: 5 })
      .backgroundColor($r('app.color.bg_code'))
      .borderRadius(RADIUS_CONTROL)
      .alignItems(VerticalAlign.Center)

      if (this.tls) {
        TextArea({ text: this.caPem, placeholder: '自定义 CA（PEM，可留空使用系统 CA）' })
          .width('100%')
          .height(88)
          .fontSize(scaledFont(10, this.fontScale))
          .fontFamily('HarmonyOS Sans Mono')
          .placeholderFont({ size: 10 })
          .placeholderColor($r('app.color.text_secondary'))
          .backgroundColor($r('app.color.bg_code'))
          .borderRadius(RADIUS_CONTROL)
          .onChange((value: string) => {
            this.caPem = value;
          })
        Text('支持多行 PEM；单行粘贴会自动折行。留空表示按系统信任链校验。')
          .fontSize(scaledFont(9.5, this.fontScale))
          .fontColor($r('app.color.text_tertiary'))
          .width('100%')
      }

      Row({ space: 6 }) {
        // 主机框吸收剩余宽度；FloatingInput 自身固定 30vp 高，与整张表单同一网格
        Column() {
          // IPv4 满长 255.255.255.255 正是 15 字符，再多输入没有意义
          FloatingInput({ value: this.host, label: '主机', maxLength: 15 })
        }
        .layoutWeight(1)
        // 端口上限 65535 是五位数，限五位即可挡住误触连打
        FloatingInput({ value: this.port, label: '端口', inputType: InputType.Number,
          fieldWidth: 80, maxLength: 5 })
      }

      if (this.topology === TOPO_SENTINEL) {
        FloatingInput({ value: this.masterName, label: 'master 名称' })
      }

      Row({ space: 6 }) {
        Column() {
          FloatingInput({ value: this.password, label: '密码（无密码留空）', inputType: InputType.Password })
        }
        .layoutWeight(1)
        FloatingInput({ value: this.db, label: '库', inputType: InputType.Number, fieldWidth: 80 })
      }

      // 名称独占一行：文件夹不再在这里填。文件夹是独立实体，连接建好后拖进去
      FloatingInput({ value: this.name, label: '名称（默认 主机:端口）' })

      // 地址不合法时把原因摊在表单里：按了「保存」却什么都没发生，
      // 用户只能猜是哪一项不对
      if (this.formHint.length > 0) {
        Text(this.formHint)
          .fontSize(scaledFont(10, this.fontScale))
          .fontColor($r('app.color.danger'))
          .width('100%')
      }

      Row({ space: 6 }) {
        Button('取消')
          .height(CONTROL_H)
          .fontSize(scaledFont(11.5, this.fontScale))
          .layoutWeight(1)
          .backgroundColor($r('app.color.bg_surface_tertiary'))
          .fontColor($r('app.color.text_primary'))
          .onClick(() => this.closeForms())
        Button(this.editing ? '保存' : '保存并连接')
          .height(CONTROL_H)
          .fontSize(scaledFont(11.5, this.fontScale))
          .layoutWeight(1.6)
          .onClick(() => this.submit())
      }
      .margin({ top: 2 })
    }
    .width('100%')
    .padding({ left: 16, right: 16, top: 14, bottom: 14 })
  }

  /**
   * 文件夹表单：只填名字。
   *
   * 同一个表单服务三种意图：新建顶层文件夹、在某文件夹里新建子分组、
   * 重命名。标题与按钮文案随意图变化。
   */
  @Builder
  folderForm() {
    Column({ space: 6 }) {
      Text(this.folderEditingId.length > 0 ? '重命名文件夹'
        : (this.folderParent.length > 0 ? '新建子分组' : '新建文件夹'))
        .fontSize(scaledFont(13, this.fontScale))
        .fontWeight(FontWeight.Medium)
        .fontColor($r('app.color.text_primary'))
        .width('100%')
      TextInput({ text: this.folderName, placeholder: '文件夹名称' })
        .width('100%')
        .height(CONTROL_H)
        .fontSize(scaledFont(11.5, this.fontScale))
        .placeholderFont({ size: 10.5 })
        .placeholderColor($r('app.color.text_secondary'))
        .backgroundColor($r('app.color.bg_code'))
        .borderRadius(RADIUS_CONTROL)
        .onChange((value: string) => {
          this.folderName = value;
          this.folderHint = '';
        })
      if (this.folderHint.length > 0) {
        Text(this.folderHint)
          .fontSize(scaledFont(10, this.fontScale))
          .fontColor($r('app.color.danger'))
          .width('100%')
      }
      Row({ space: 6 }) {
        Button('取消')
          .height(CONTROL_H)
          .fontSize(scaledFont(11.5, this.fontScale))
          .layoutWeight(1)
          .backgroundColor($r('app.color.bg_surface_tertiary'))
          .fontColor($r('app.color.text_primary'))
          .onClick(() => this.closeForms())
        Button(this.folderEditingId.length > 0 ? '重命名' : '创建')
          .height(CONTROL_H)
          .fontSize(scaledFont(11.5, this.fontScale))
          .layoutWeight(1.6)
          .onClick(() => this.submitFolder())
      }
      .margin({ top: 2 })
    }
    .width('100%')
    .padding({ left: 16, right: 16, top: 14, bottom: 14 })
  }

  build() {
    Column() {
      Row({ space: 6 }) {
        Text('连接')
          .fontSize(scaledFont(12.5, this.fontScale))
          .fontWeight(FontWeight.Medium)
          .fontColor($r('app.color.text_primary'))
        Text(this.entries.length.toString())
          .fontSize(scaledFont(10.5, this.fontScale))
          .fontColor($r('app.color.text_tertiary'))
        Blank()
        // 两个入口分开：建连接与建文件夹是两件事，合并成一个「新建」会让用户
        // 每次都得再选一次
        Text('+ 连接')
          .fontSize(scaledFont(11, this.fontScale))
          .fontColor($r('app.color.accent'))
          .padding({ left: 6, right: 6, top: 3, bottom: 3 })
          .onClick(() => this.openCreate())
        Text('+ 文件夹')
          .fontSize(scaledFont(11, this.fontScale))
          .fontColor($r('app.color.accent'))
          .padding({ left: 6, right: 6, top: 3, bottom: 3 })
          .onClick(() => this.openFolderCreate(''))
      }
      .width('100%')
      .padding({ left: 12, right: 12, top: 10, bottom: 8 })

      // 表单已改为 CustomDialogController 弹窗，不再内联挤占列表空间。

      // 没有连接也没有文件夹才真的是空的：有文件夹时列表仍要出标题行，
      // 用户建好文件夹正要往里拖东西，这时候给一个「还没有任何连接」的
      // 空状态会把整个树遮掉
      if (this.entries.length === 0 && this.folders.length === 0) {
        EmptyState({
          glyph: '⇄',
          title: '还没有任何连接',
          detail: '添加一个 Redis 连接后即可浏览键与值。地址支持单机、Sentinel 与 Cluster 三种拓扑。',
          actionText: '新建连接',
          onAction: () => this.openCreate()
        })
      } else {
        List({ space: 4 }) {
          ForEach(treeRows(this.nodes, this.folders, this.entries, this.expandedFolders),
            (row: TreeRow) => {
              ListItem() {
                Column() {
                  // 拖拽时每行上方出现「排到它前面」的插入落点
                  if (this.dragId.length > 0 && this.dragId !== row.id) {
                    this.dropGap(row)
                  }
                  if (row.kind === TREE_FOLDER) {
                    this.folderRow(row)
                    // 文件夹操作条：子分组/重命名/删除从文件夹本身发起
                    if (this.menuFor === row.id) {
                      this.folderMenu(row)
                    }
                  } else {
                    this.entryRow(row)
                  }
                }
                .width('100%')
              }
              // 左滑删除：连接直接删；文件夹先弹窗决定子链接的去留
              .swipeAction({ end: this.deleteSwipe(row) })
            }, (row: TreeRow) => {
              // key 里带上会变的一切：深度变了缩进要跟着变，展开态/名字/计数
              // 变了标题行要刷新，连接的任何显示内容变了卡片要重建
              if (row.kind === TREE_FOLDER) {
                return 'f:' + row.id + ':' + row.depth + ':' + row.expanded + ':' +
                  row.name + ':' + row.count + ':' + (this.menuFor === row.id ? 'm' : '');
              }
              return 'e:' + this.entryKey(row.entry!) + ':' + row.depth;
            })

          // 拖动时浮出的「放到顶层」落点。ForEach 已铺完所有行，这里固定垫底
          if (this.dragId.length > 0) {
            ListItem() {
              Row() {
                Text('拖到此处放到顶层')
                  .fontSize(scaledFont(11, this.fontScale))
                  .fontColor($r('app.color.accent'))
              }
              .width('100%')
              .height(44)
              .justifyContent(FlexAlign.Center)
              .borderRadius(RADIUS_CARD)
              .border({ width: 1.2, color: $r('app.color.accent_border'), style: BorderStyle.Dashed })
              .backgroundColor($r('app.color.accent_soft'))
              .onDrop(() => this.dropAt('', ''))
            }
          }

          // 玻璃导航让出的底部占位行（同键列表：不能用 padding 裁视口，
          // 否则内容到不了玻璃后面，透射效果失效）
          ListItem() {
            Column()
          }
          .height(6 + this.bottomInset)
        }
        .layoutWeight(1)
        .width('100%')
        .padding({ left: 6, right: 6 })
        .scrollBar(BarState.Auto)
      }

    }
    .width('100%')
    .height('100%')
    .id('conn-pane-root')
    .backgroundColor($r('app.color.bg_surface_secondary'))
    .border({ width: { right: this.compact ? 0 : 1 }, color: $r('app.color.border_default') })
    // 顶层受控菜单：ForEach 行内的 bindMenu 不响应 @State，挂到这里才可靠。
    // anchorPosition 用右键时记下的鼠标坐标，让菜单落在鼠标处而非面板左下角。
    .bindMenu(this.ctxMenuShow, this.topMenu, {
      anchorPosition: { x: this.ctxAnchorX, y: this.ctxAnchorY },
      onDisappear: () => this.closeCtxMenu()
    })
  }
}
