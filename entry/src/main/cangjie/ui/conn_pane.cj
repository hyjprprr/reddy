package ohos_app_cangjie_entry.ui

import kit.ArkUI.*
import ohos.arkui.state_macro_manage.*
import ohos.arkui.ui_context.{AnimatorDirection, AnimatorFill, AnimatorOptions, AnimatorResult}
import std.collection.ArrayList
import std.collection.HashMap
import std.time.DateTime
import reddy_logic.uicore.{CONN_UNGROUPED, ConnRow}
import reddy_engine.i18n.{tr, tf}

func optLenValue(v: ?Length): Float64 {
    match (v) {
        case Some(x) => x.value
        case None => 0.0
    }
}

func clampFloat(v: Float64, lo: Float64, hi: Float64): Float64 {
    if (hi < lo) {
        return lo
    }
    if (v < lo) {
        return lo
    }
    if (v > hi) {
        return hi
    }
    return v
}

/*
 * 逐段翻译自 docs/reference/arkts-source/ets/view/ConnPane.ets。
 *
 * 布局/字号/间距/圆角/配色与参考版一一对应：
 *   页头 Row(space 6) h? padding(12,12,10,8)
 *   EmptyState: glyph 28 / title 14 Medium / detail 11.5 lh18 maxW360 / button 32
 *   List(space:4) 内 folderHeader(40vp, padding l10+depth*16 r7, radius 12)
 *   与 entryCard(minH 40, padding 10/10/4/4, radius 12, space 3)
 *
 * 与参考版无法一比一的项（仓颉 ArkUI 绑定限制，均已实测）：
 *   - ListItem.swipeAction / bindContextMenu / draggable / bindPopup 的自定义 builder
 *     会在 ListItem deep render 时拿到失效 CustomView 并抛 NoneValueException，
 *     因此改用 Scroll > Column 自绘行：左滑、hover 概要卡、右键菜单、长按拖动排序
 *     均由 onTouch/onMouse + 根 Stack 浮层实现；文件夹改由「⋯」内联操作条
 *     触发 reference 的 folderMenu。
 *   - 参考版 rail 用 linearGradient，这里用 2.5vp 实色竖线。
 *   - GlassTokens 的 washSoft/rim 等毛玻璃色在本套 token 中退化为 accentWash/border。
 */

/** 连接状态种类：显示文本与语义判断共用的基准（渲染见 connStateText）。 */
public let KIND_CONN_DISCONNECTED: String = "disconnected"
public let KIND_CONN_INVALID_PORT: String = "invalidPort"
public let KIND_CONN_CONNECTING: String = "connecting"
public let KIND_CONN_CONNECTED: String = "connected"
public let KIND_CONN_FAILED: String = "failed"
public let KIND_CONN_RECONNECTING: String = "reconnecting"
public let KIND_CONN_RECONNECT_FAILED: String = "reconnectFailed"
public let KIND_CONN_DISCONNECTED_IDLE: String = "disconnectedIdle"
public let KIND_CONN_INVALID_DB: String = "invalidDb"
public let KIND_CONN_SWITCH_FAILED: String = "switchFailed"
public let KIND_CONN_READONLY: String = "readOnly"
public let KIND_CONN_WRITABLE: String = "writable"
public let KIND_CONN_PENDING_CREDENTIALS: String = "pendingCredentials"
public let KIND_CONN_CONFIG_CORRUPTED: String = "configCorrupted"

/** 由状态种类渲染显示文本；connected/failed/switchFailed 用 arg 补参数，语言切换后可整体重渲染。 */
public func connStateText(kind: String, arg: String): String {
    if (kind == KIND_CONN_CONNECTED) {
        return tf("conn.state.connected", [arg])
    }
    if (kind == KIND_CONN_FAILED) {
        return tf("conn.state.failed", [arg])
    }
    if (kind == KIND_CONN_SWITCH_FAILED) {
        return tf("conn.state.switchFailed", [arg])
    }
    if (kind == KIND_CONN_INVALID_PORT) {
        return tr("conn.state.invalidPort")
    }
    if (kind == KIND_CONN_CONNECTING) {
        return tr("conn.state.connecting")
    }
    if (kind == KIND_CONN_RECONNECTING) {
        return tr("conn.state.reconnecting")
    }
    if (kind == KIND_CONN_RECONNECT_FAILED) {
        return tr("conn.state.reconnectFailed")
    }
    if (kind == KIND_CONN_DISCONNECTED_IDLE) {
        return tr("conn.state.disconnectedIdle")
    }
    if (kind == KIND_CONN_INVALID_DB) {
        return tr("conn.state.invalidDb")
    }
    if (kind == KIND_CONN_READONLY) {
        return tr("conn.state.readOnly")
    }
    if (kind == KIND_CONN_WRITABLE) {
        return tr("conn.state.writable")
    }
    if (kind == KIND_CONN_PENDING_CREDENTIALS) {
        return tr("conn.state.pendingCredentials")
    }
    if (kind == KIND_CONN_CONFIG_CORRUPTED) {
        return tr("conn.state.configCorrupted")
    }
    return tr("conn.state.disconnected")
}

/** 连接状态着色（顶栏圆点，按状态种类）：connected 绿、失败系黄、其余灰。 */
public func connStatusColor(kind: String): Int64 {
    if (kind == KIND_CONN_CONNECTED) {
        return UI_TOKENS.success
    }
    if (kind == KIND_CONN_FAILED || kind == KIND_CONN_INVALID_PORT) {
        return UI_TOKENS.warn
    }
    return UI_TOKENS.textTertiary
}

func connTopoLabel(topology: String): String {
    if (topology == "sentinel") {
        return "Sentinel"
    }
    if (topology == "cluster") {
        return tr("conn.topo.cluster")
    }
    if (topology == "standalone") {
        return tr("conn.topo.standalone")
    }
    return ""
}

func connTopoColor(topology: String): Int64 {
    if (topology == "sentinel") {
        return UI_TOKENS.warn
    }
    if (topology == "cluster") {
        return UI_TOKENS.accent
    }
    return UI_TOKENS.textSecondary
}

/** 参考版 statusLabel()：只有当前承载会话的行才有运行态。 */
public func connRowState(kind: String): String {
    if (kind == KIND_CONN_CONNECTED) {
        return "connected"
    }
    if (kind == KIND_CONN_CONNECTING) {
        return "connecting"
    }
    if (kind == KIND_CONN_RECONNECTING || kind == KIND_CONN_RECONNECT_FAILED || kind == KIND_CONN_DISCONNECTED_IDLE) {
        return "reconnecting"
    }
    if (kind == KIND_CONN_FAILED || kind == KIND_CONN_INVALID_PORT) {
        return "failed"
    }
    return ""
}

/** 参考版状态点配色：ok=success / reconnecting=warning / failed=danger / 其它=tertiary。 */
public func connRowStateColor(state: String): Int64 {
    if (state == "connected") {
        return UI_TOKENS.success
    }
    if (state == "connecting" || state == "reconnecting") {
        return UI_TOKENS.warn
    }
    if (state == "failed") {
        return UI_TOKENS.danger
    }
    return UI_TOKENS.textTertiary
}

@Component
public class ConnPane {
    @Prop
    var themeVersion: Int64
    @Prop
    var stateKind: String
    @Prop
    var detailText: String
    @Prop
    var notice: String
    /** 当前承载会话的档案下标（-1 = 无）；只有这一行显示运行态。 */
    @Prop
    var activeIndex: Int64
    @Prop
    var rows: ArrayList<ConnRow>
    @Prop
    var profileTotal: Int64
    @Prop
    var folderTotal: Int64
    @Prop
    var onCompose: () -> Unit
    @Prop
    var onCreateFolder: () -> Unit
    @Prop
    var onCreateSubFolder: (String) -> Unit
    @Prop
    var onToggleFolder: (String) -> Unit
    @Prop
    var onBeginRename: (String) -> Unit
    @Prop
    var onDeleteFolder: (String) -> Unit
    @Prop
    var onConnectEntry: (Int64) -> Unit
    @Prop
    var onRetryEntry: (Int64) -> Unit
    @Prop
    var onEditEntry: (Int64) -> Unit
    @Prop
    var onDeleteEntry: (Int64) -> Unit
    @Prop
    var onCopyEntry: (Int64) -> Unit
    @Prop
    var onMoveEntry: (Int64) -> Unit
    @Prop
    var onCopyFolder: (String) -> Unit
    @Prop
    var onDropEntryOnEntry: (Int64, Int64, String) -> Unit
    @Prop
    var onDropEntryOnFolder: (Int64, String) -> Unit
    @Prop
    var onDropEntryToEdge: (Int64, Bool) -> Unit
    @Prop
    var onDropFolderOnFolder: (String, String) -> Unit
    @Prop
    var onDropFolderToEdge: (String, Bool) -> Unit
    @Prop
    var onRowSwipeActive: (Bool) -> Unit
    @Prop
    var entryInfo: (Int64) -> String

    /** 参考版 menuFor：正在展开内联操作条的文件夹 id；空串表示没有。 */
    @State
    var menuFor: String = ""

    /** 统一动作条（左滑/长按/右键触发）。 */
    @State
    var actionKind: String = ""
    @State
    var actionKey: String = ""
    @State
    var actionIndex: Int64 = -1
    @State
    var actionGroup: String = ""

    /** PC hover 的入口行下标（-1 表示无）。 */
    @State
    var hoverIndex: Int64 = -1
    @State
    var hoverTip: String = ""
    @State
    var hoverX: Float64 = 0.0
    @State
    var hoverY: Float64 = 0.0

    /** 自绘右键菜单：目标、显隐与锚点（相对 ConnPane 左上角，vp）。 */
    @State
    var ctxShow: Bool = false
    @State
    var ctxKind: String = ""
    @State
    var ctxKey: String = ""
    @State
    var ctxIndex: Int64 = -1
    @State
    var ctxGroup: String = ""
    @State
    var ctxX: Float64 = 0.0
    @State
    var ctxY: Float64 = 0.0
    /** 右键菜单当前 hover 的项（空串表示无），用于项高光。 */
    @State
    var ctxHoverItem: String = ""

    /** 每行实测 global 几何 [gx, gy, w, h]，用于定位自绘浮层。 */
    private var rowGeom: HashMap<String, Array<Float64>> = HashMap<String, Array<Float64>>()
    private var paneGX: Float64 = 0.0
    private var paneGY: Float64 = 0.0
    private var paneW: Float64 = 216.0
    private var paneH: Float64 = 800.0

    /** 跟手左滑：展开行 key 与当前位移。 */
    @State
    var swipeKey: String = ""
    @State
    var swipeDx: Float64 = 0.0

    /** 手绘拖拽：拖动源、跟随浮层与落点高亮。 */
    @State
    var dragActive: Bool = false
    /** 长按满 400ms 即进入“可拖拽”高亮预备态（还没开始移动）。 */
    @State
    var dragArmed: Bool = false
    @State
    var dragKind: String = ""
    @State
    var dragKey: String = ""
    @State
    var dragIndex: Int64 = -1
    @State
    var dragGroup: String = ""
    @State
    var dragLabel: String = ""
    @State
    var dragDesc: String = ""
    @State
    var dragX: Float64 = 0.0
    @State
    var dragY: Float64 = 0.0
    @State
    var dragW: Float64 = 200.0
    @State
    var dragH: Float64 = 44.0
    @State
    var dragTargetKey: String = ""
    @State
    var dragTargetKind: String = ""
    @State
    var dragTargetIndex: Int64 = -1
    @State
    var dragTargetGroup: String = ""
    @State
    var dragEdge: String = ""
    private var dragGrabDy: Float64 = 0.0

    private var touchKey: String = ""
    private var touchKind: String = ""
    private var touchIndex: Int64 = -1
    private var touchGroup: String = ""
    private var touchX0: Float64 = 0.0
    private var touchY0: Float64 = 0.0
    private var touchMs0: Int64 = 0
    private var touchHorizontal: Bool = false
    private var touchVerticalScroll: Bool = false
    private var touchDown: Bool = false
    private var touchLabel: String = ""
    private var touchDesc: String = ""
    private var suppressClick: Bool = false
    private var holdAnimator: ?AnimatorResult = None

    private func entryKey(index: Int64): String {
        return "e:" + index.toString()
    }

    private func folderKey(group: String): String {
        return "f:" + group
    }

    /** 右侧动作簇宽度：3 个 64 宽按钮 + 间距。 */
    private func swipeCluster(): Float64 {
        return 210.0
    }

    private func rowFrontX(key: String): Float64 {
        if (this.swipeKey == key) {
            return this.swipeDx
        }
        return 0.0
    }

    private func closeSwipeNow(): Unit {
        this.swipeKey = ""
        this.swipeDx = 0.0
        this.onRowSwipeActive(false)
    }

    private func openMenu(kind: String, key: String, index: Int64, group: String): Unit {
        this.actionKind = kind
        this.actionKey = key
        this.actionIndex = index
        this.actionGroup = group
    }

    private func closeMenu(): Unit {
        this.actionKind = ""
        this.actionKey = ""
    }

    /** 行触摸：左滑判定 + 长按(>400ms 几乎不动)打开动作面板 + 长按后纵向拖动手绘拖拽。 */
    private func stopHoldTimer(): Unit {
        match (this.holdAnimator) {
            case Some(anim) =>
                try {
                    anim.cancel()
                } catch (err: Exception) {
                    ()
                }
                this.holdAnimator = None
            case None => ()
        }
    }

    /** 按下即启动 400ms 定时：满 400ms 立刻高亮被按行（无需等到开始移动）。 */
    private func startHoldTimer(): Unit {
        this.stopHoldTimer()
        try {
            let opts = AnimatorOptions(duration: 400, easing: "linear", delay: 0,
                fill: AnimatorFill.Forwards, direction: AnimatorDirection.Normal, iterations: 1,
                begin: 0.0, end: 1.0)
            let anim = getUIContext().createAnimator(opts)
            anim.onFinish = { => this.onHoldTimer() }
            anim.play()
            this.holdAnimator = Some(anim)
        } catch (err: Exception) {
            this.holdAnimator = None
        }
    }

    /** 400ms 长按激活：先进入高亮预备态（浮层高亮原行），继续移动再接管为拖动。 */
    private func onHoldTimer(): Unit {
        this.holdAnimator = None
        if (!this.touchDown || this.dragActive || this.dragArmed || this.touchHorizontal
            || this.touchVerticalScroll || this.touchKey.size == 0) {
            return
        }
        let g = this.rowGeomOf(this.touchKey)
        let maxX = if (this.paneW - g[2] > 0.0) { this.paneW - g[2] } else { 0.0 }
        this.dragX = clampFloat(g[0] - this.paneGX, 0.0, maxX)
        this.dragY = g[1] - this.paneGY
        this.dragW = g[2]
        this.dragH = g[3]
        this.dragGrabDy = this.touchY0 - g[1]
        this.dragKind = this.touchKind
        this.dragKey = this.touchKey
        this.dragIndex = this.touchIndex
        this.dragGroup = this.touchGroup
        this.dragLabel = this.touchLabel
        this.dragDesc = this.touchDesc
        this.dragTargetKey = ""
        this.dragTargetKind = ""
        this.dragTargetIndex = -1
        this.dragTargetGroup = ""
        this.dragEdge = ""
        this.hoverIndex = -1
        this.hoverTip = ""
        this.closeCtxMenu()
        this.closeMenu()
        this.swipeKey = ""
        this.swipeDx = 0.0
        this.dragArmed = true
        this.suppressClick = true
    }

    private func clearArmed(): Unit {
        if (this.dragActive) {
            return
        }
        this.dragArmed = false
        this.dragKey = ""
        this.dragKind = ""
        this.dragIndex = -1
        this.dragGroup = ""
        this.dragLabel = ""
        this.dragDesc = ""
        this.dragTargetKey = ""
        this.dragTargetKind = ""
        this.dragTargetIndex = -1
        this.dragTargetGroup = ""
        this.dragEdge = ""
    }

    private func rowTouch(kind: String, key: String, index: Int64, group: String, label: String, desc: String,
        event: TouchEvent): Unit {
        if (event.touches.size == 0) {
            return
        }
        let touch = event.touches[0]
        if (touch.touchType == TouchType.Down) {
            this.stopHoldTimer()
            this.clearArmed()
            this.touchKey = key
            this.touchKind = kind
            this.touchIndex = index
            this.touchGroup = group
            this.touchLabel = label
            this.touchDesc = desc
            this.touchX0 = touch.screenX
            this.touchY0 = touch.screenY
            this.touchMs0 = DateTime.now().toUnixTimeStamp().toNanoseconds() / 1000000
            this.touchHorizontal = false
            this.touchVerticalScroll = false
            this.touchDown = true
            this.suppressClick = false
            // 新一轮手势开始：解除横滑拦截；若本手势判定为行左滑，Move 时再置真，
            // 且一直保持到下一次按下，避免同一次 Up 被页面横滑切页抢走。
            this.onRowSwipeActive(false)
            this.startHoldTimer()
            return
        }
        if (this.touchKey != key) {
            return
        }
        let dx = touch.screenX - this.touchX0
        let dy = touch.screenY - this.touchY0
        let adx = if (dx < 0.0) { -dx } else { dx }
        let ady = if (dy < 0.0) { -dy } else { dy }
        if (touch.touchType == TouchType.Move) {
            if (this.dragActive) {
                this.moveDrag(touch.screenY)
                return
            }
            let elapsed = DateTime.now().toUnixTimeStamp().toNanoseconds() / 1000000 - this.touchMs0
            if (!this.touchHorizontal && !this.touchVerticalScroll && ady >= adx && ady > 8.0) {
                if (elapsed >= 400 || this.dragArmed) {
                    this.beginDrag(kind, key, index, group, label, desc, touch.screenY)
                    this.suppressClick = true
                    return
                }
                // 400ms 内先竖向移动视为滚动，之后不再升级成拖拽。
                this.touchVerticalScroll = true
                this.stopHoldTimer()
            }
            if (adx > 12.0 && adx > ady) {
                this.stopHoldTimer()
                this.clearArmed()
                if (!this.touchHorizontal) {
                    this.touchHorizontal = true
                }
                this.onRowSwipeActive(true)
                if (this.swipeKey != key) {
                    this.swipeKey = key
                }
                let cluster = this.swipeCluster()
                let next = if (dx < -cluster) { -cluster } else if (dx > 0.0) { 0.0 } else { dx }
                this.swipeDx = next
            }
            return
        }
        if (touch.touchType == TouchType.Up) {
            this.stopHoldTimer()
            this.touchDown = false
            if (this.dragActive) {
                this.finishDrag()
                this.suppressClick = true
                return
            }
            this.clearArmed()
            if (this.touchHorizontal) {
                // 吞掉滑动结束后的合成 click，避免刚滑出就被自我收起。
                this.suppressClick = true
            }
            let elapsed = DateTime.now().toUnixTimeStamp().toNanoseconds() / 1000000 - this.touchMs0
            if (!this.touchHorizontal && !this.touchVerticalScroll && adx < 12.0 && ady < 12.0 && elapsed > 400) {
                this.suppressClick = true
                this.openMenu(kind, key, index, group)
                return
            }
            if (this.swipeKey == key) {
                let cluster = this.swipeCluster()
                let keepOpen = this.swipeDx < -(cluster / 2.0)
                let target = if (keepOpen) { -cluster } else { 0.0 }
                getUIContext().animateTo(AnimateParam(duration: 220, curve: Curve.Friction), { =>
                    this.swipeDx = target
                })
                if (!keepOpen) {
                    this.swipeKey = ""
                }
            }
            return
        }
        if (touch.touchType == TouchType.Cancel) {
            this.stopHoldTimer()
            this.touchDown = false
            if (this.dragActive) {
                this.finishDrag()
                this.suppressClick = true
            } else {
                this.clearArmed()
            }
            return
        }
    }

    private func rowGeomOf(key: String): Array<Float64> {
        match (this.rowGeom.get(key)) {
            case Some(g) => return g
            case None => return [0.0, 0.0, 200.0, 44.0]
        }
    }

    private func beginDrag(kind: String, key: String, index: Int64, group: String, label: String, desc: String,
        screenY: Float64): Unit {
        this.stopHoldTimer()
        if (this.dragArmed && this.dragKey == key) {
            this.dragArmed = false
            this.dragActive = true
            this.onRowSwipeActive(true)
            return
        }
        let g = this.rowGeomOf(key)
        let maxX = if (this.paneW - g[2] > 0.0) { this.paneW - g[2] } else { 0.0 }
        this.dragX = clampFloat(g[0] - this.paneGX, 0.0, maxX)
        this.dragY = g[1] - this.paneGY
        this.dragW = g[2]
        this.dragH = g[3]
        this.dragGrabDy = screenY - g[1]
        this.dragKind = kind
        this.dragKey = key
        this.dragIndex = index
        this.dragGroup = group
        this.dragLabel = label
        this.dragDesc = desc
        this.dragTargetKey = ""
        this.dragTargetKind = ""
        this.dragTargetIndex = -1
        this.dragTargetGroup = ""
        this.dragEdge = ""
        this.hoverIndex = -1
        this.hoverTip = ""
        this.closeCtxMenu()
        this.closeMenu()
        this.swipeKey = ""
        this.swipeDx = 0.0
        this.dragActive = true
        this.onRowSwipeActive(true)
    }

    private func updateDragTarget(screenY: Float64): Unit {
        for (item in this.rows) {
            let key = if (item.kind == "folder") { this.folderKey(item.group) } else { this.entryKey(item.entryIndex) }
            if (key == this.dragKey) {
                continue
            }
            // 文件夹只接受文件夹行作为落点；连接可落任意行。
            if (this.dragKind == "folder" && item.kind != "folder") {
                continue
            }
            let g = this.rowGeomOf(key)
            if (screenY >= g[1] && screenY <= g[1] + g[3]) {
                this.dragTargetKey = key
                this.dragTargetKind = item.kind
                this.dragTargetIndex = item.entryIndex
                this.dragTargetGroup = item.group
                this.dragEdge = ""
                return
            }
        }
        this.dragTargetKey = ""
        this.dragTargetKind = ""
        this.dragTargetIndex = -1
        this.dragTargetGroup = ""
        this.dragEdge = this.resolveDragEdge(screenY)
    }

    /** 指针不在任何行上时，判定是否在可见列表顶部/底部空白区。 */
    private func resolveDragEdge(screenY: Float64): String {
        var top = 0.0
        var bottom = 0.0
        var found = false
        for (item in this.rows) {
            let key = if (item.kind == "folder") { this.folderKey(item.group) } else { this.entryKey(item.entryIndex) }
            match (this.rowGeom.get(key)) {
                case Some(g) =>
                    if (!found) {
                        top = g[1]
                        bottom = g[1] + g[3]
                        found = true
                    } else {
                        if (g[1] < top) {
                            top = g[1]
                        }
                        if (g[1] + g[3] > bottom) {
                            bottom = g[1] + g[3]
                        }
                    }
                case None => ()
            }
        }
        if (!found || screenY < this.paneGY || screenY > this.paneGY + this.paneH) {
            return ""
        }
        if (screenY < top) {
            return "top"
        }
        if (screenY > bottom) {
            return "bottom"
        }
        return ""
    }

    private func moveDrag(screenY: Float64): Unit {
        let maxY = if (this.paneH - this.dragH > 0.0) { this.paneH - this.dragH } else { 0.0 }
        this.dragY = clampFloat(screenY - this.dragGrabDy - this.paneGY, 0.0, maxY)
        this.updateDragTarget(screenY)
    }

    private func clearDragState(): Unit {
        this.stopHoldTimer()
        this.dragActive = false
        this.dragArmed = false
        this.dragKey = ""
        this.dragKind = ""
        this.dragIndex = -1
        this.dragGroup = ""
        this.dragLabel = ""
        this.dragDesc = ""
        this.dragTargetKey = ""
        this.dragTargetKind = ""
        this.dragTargetIndex = -1
        this.dragTargetGroup = ""
        this.dragEdge = ""
    }

    private func finishDrag(): Unit {
        let kind = this.dragKind
        let index = this.dragIndex
        let group = this.dragGroup
        let targetKind = this.dragTargetKind
        let targetIndex = this.dragTargetIndex
        let targetGroup = this.dragTargetGroup
        let edge = this.dragEdge
        this.clearDragState()
        this.suppressClick = true
        this.onRowSwipeActive(false)
        if (kind == "entry" && index >= 0) {
            if (targetKind == "entry") {
                if (targetIndex != index) {
                    this.onDropEntryOnEntry(index, targetIndex, targetGroup)
                }
            } else if (targetKind == "folder") {
                if (targetGroup != group) {
                    this.onDropEntryOnFolder(index, targetGroup)
                }
            } else if (edge == "top") {
                this.onDropEntryToEdge(index, true)
            } else if (edge == "bottom") {
                this.onDropEntryToEdge(index, false)
            }
        } else if (kind == "folder" && group.size > 0) {
            if (targetKind == "folder") {
                if (targetGroup != group) {
                    this.onDropFolderOnFolder(group, targetGroup)
                }
            } else if (edge == "top") {
                this.onDropFolderToEdge(group, true)
            } else if (edge == "bottom") {
                this.onDropFolderToEdge(group, false)
            }
        }
    }

    /** 右键：PC 模式下在鼠标处打开自绘上下文菜单。 */
    private func rowMouse(kind: String, key: String, index: Int64, group: String, event: MouseEvent): Unit {
        if (this.dragActive) {
            return
        }
        if (event.button == MouseButton.Right && event.action == MouseAction.Press) {
            this.openCtxMenu(kind, key, index, group, event)
        }
    }

    private func recordRowGeom(key: String, now: Area): Unit {
        let gx = optLenValue(now.globalPosition.x)
        let gy = optLenValue(now.globalPosition.y)
        let w = now.width.value
        let h = now.height.value
        this.rowGeom[key] = [gx, gy, w, h]
    }

    private func placeHover(key: String): Unit {
        let cardW = 246.0
        let cardH = 116.0
        var rx = 0.0
        var ry = 0.0
        var rw = 200.0
        match (this.rowGeom.get(key)) {
            case Some(g) =>
                rx = g[0] - this.paneGX
                ry = g[1] - this.paneGY
                rw = g[2]
            case None => ()
        }
        var x = rx + rw + 10.0
        if (this.paneW > 300.0) {
            x = clampFloat(x, 4.0, this.paneW - cardW - 4.0)
        } else {
            // 三栏窄面板：卡片落到面板右侧的空白区，由根层级 zIndex 越过右栏。
            x = this.paneW + 8.0
        }
        let maxY = this.paneH - cardH - 4.0
        this.hoverX = x
        this.hoverY = clampFloat(ry, 4.0, maxY)
    }

    private func updateHover(key: String, index: Int64, on: Bool): Unit {
        if (this.ctxShow || this.dragActive) {
            return
        }
        if (on) {
            let tip = this.entryInfo(index)
            if (tip.size == 0) {
                return
            }
            this.hoverIndex = index
            this.hoverTip = tip
            this.placeHover(key)
        } else if (this.hoverIndex == index) {
            this.hoverIndex = -1
            this.hoverTip = ""
        }
    }

    private func openCtxMenu(kind: String, key: String, index: Int64, group: String, event: MouseEvent): Unit {
        this.hoverIndex = -1
        this.hoverTip = ""
        this.ctxKind = kind
        this.ctxKey = key
        this.ctxIndex = index
        this.ctxGroup = group
        this.ctxHoverItem = ""
        let menuW = 150.0
        let menuH = 190.0
        var rx = 0.0
        var ry = 0.0
        match (this.rowGeom.get(key)) {
            case Some(g) =>
                rx = g[0] - this.paneGX
                ry = g[1] - this.paneGY
            case None => ()
        }
        let mx = rx + event.x
        let my = ry + event.y
        this.ctxX = clampFloat(mx, 4.0, this.paneW - menuW - 4.0)
        this.ctxY = clampFloat(my, 4.0, this.paneH - menuH - 4.0)
        this.ctxShow = true
    }

    private func closeCtxMenu(): Unit {
        this.ctxShow = false
        this.ctxKind = ""
        this.ctxKey = ""
        this.ctxIndex = -1
        this.ctxGroup = ""
        this.ctxHoverItem = ""
    }

    private func setCtxHover(label: String, on: Bool): Unit {
        if (on) {
            if (this.ctxHoverItem != label) {
                this.ctxHoverItem = label
            }
        } else if (this.ctxHoverItem == label) {
            this.ctxHoverItem = ""
        }
    }

    @Builder
    func barBtn(label: String, color: Int64, action: () -> Unit) {
        Text(label)
            .fontSize(fsz(10.5))
            .fontColor(color)
            .onClick({ _ => action() })
    }

    /** 左滑露出的右侧动作按钮：紧贴矩形、无圆角。 */
    @Builder
    func swipeBtn(label: String, bg: Int64, action: () -> Unit) {
        Column() {
            Text(label)
                .fontSize(fsz(11))
                .fontColor(0xFFFFFFFF)
        }
        .width(64)
        .height(44)
        .justifyContent(FlexAlign.Center)
        .backgroundColor(bg)
        .onClick({ _ => action() })
    }

    /** 统一动作条：左滑 / 长按 / 右键打开，连接与文件夹共用。 */
    @Builder
    func actionBar(kind: String, index: Int64, group: String) {
        Row(space: 12) {
            if (kind == "entry") {
                this.barBtn(tr("conn.action.connect"), UI_TOKENS.accent, { =>
                    this.closeMenu()
                    this.onConnectEntry(index)
                })
                this.barBtn(tr("conn.action.edit"), UI_TOKENS.accent, { =>
                    this.closeMenu()
                    this.onEditEntry(index)
                })
                this.barBtn(tr("conn.action.copy"), UI_TOKENS.accent, { =>
                    this.closeMenu()
                    this.onCopyEntry(index)
                })
                this.barBtn(tr("conn.action.moveTo"), UI_TOKENS.accent, { =>
                    this.closeMenu()
                    this.onMoveEntry(index)
                })
                this.barBtn(tr("conn.action.delete"), UI_TOKENS.danger, { =>
                    this.closeMenu()
                    this.onDeleteEntry(index)
                })
            } else {
                this.barBtn(tr("conn.action.toggle"), UI_TOKENS.accent, { =>
                    this.closeMenu()
                    this.onToggleFolder(group)
                })
                this.barBtn(tr("conn.action.rename"), UI_TOKENS.accent, { =>
                    this.closeMenu()
                    this.onBeginRename(group)
                })
                this.barBtn(tr("conn.action.copy"), UI_TOKENS.accent, { =>
                    this.closeMenu()
                    this.onCopyFolder(group)
                })
                this.barBtn(tr("conn.action.delete"), UI_TOKENS.danger, { =>
                    this.closeMenu()
                    this.onDeleteFolder(group)
                })
            }
        }
        .width(100.percent)
        .justifyContent(FlexAlign.End)
        .padding(right: 10, top: 3, bottom: 1)
    }

    @Builder
    func ctxMenuItem(label: String, color: Int64, action: () -> Unit) {
        Text(label)
            .fontSize(fsz(12))
            .fontColor(color)
            .width(100.percent)
            .padding(left: 12, right: 12, top: 8, bottom: 8)
            .borderRadius(8)
            .backgroundColor(if (this.ctxHoverItem == label) { UI_TOKENS.accentWashSoft } else { Color.Transparent })
            .onHover({ h => this.setCtxHover(label, h) })
            .onClick({ _ => action() })
    }

    /** 自绘右键菜单卡片：锚点由 openCtxMenu 在面板内 clamp。 */
    @Builder
    func ctxMenuCard() {
        Column(space: 0) {
            if (this.ctxKind == "entry") {
                this.ctxMenuItem(tr("conn.action.connect"), UI_TOKENS.textPrimary, { =>
                    let index = this.ctxIndex
                    this.closeCtxMenu()
                    this.onConnectEntry(index)
                })
                this.ctxMenuItem(tr("conn.action.editEntry"), UI_TOKENS.textPrimary, { =>
                    let index = this.ctxIndex
                    this.closeCtxMenu()
                    this.onEditEntry(index)
                })
                this.ctxMenuItem(tr("conn.action.copyEntry"), UI_TOKENS.textPrimary, { =>
                    let index = this.ctxIndex
                    this.closeCtxMenu()
                    this.onCopyEntry(index)
                })
                this.ctxMenuItem(tr("conn.action.moveToFolder"), UI_TOKENS.textPrimary, { =>
                    let index = this.ctxIndex
                    this.closeCtxMenu()
                    this.onMoveEntry(index)
                })
                this.ctxMenuItem(tr("conn.action.deleteEntry"), UI_TOKENS.danger, { =>
                    let index = this.ctxIndex
                    this.closeCtxMenu()
                    this.onDeleteEntry(index)
                })
            } else {
                this.ctxMenuItem(tr("conn.action.toggle"), UI_TOKENS.textPrimary, { =>
                    let group = this.ctxGroup
                    this.closeCtxMenu()
                    this.onToggleFolder(group)
                })
                this.ctxMenuItem(tr("conn.action.newSubgroup"), UI_TOKENS.textPrimary, { =>
                    let group = this.ctxGroup
                    this.closeCtxMenu()
                    this.onCreateSubFolder(group)
                })
                this.ctxMenuItem(tr("conn.action.rename"), UI_TOKENS.textPrimary, { =>
                    let group = this.ctxGroup
                    this.closeCtxMenu()
                    this.onBeginRename(group)
                })
                this.ctxMenuItem(tr("conn.action.copyFolder"), UI_TOKENS.textPrimary, { =>
                    let group = this.ctxGroup
                    this.closeCtxMenu()
                    this.onCopyFolder(group)
                })
                this.ctxMenuItem(tr("conn.action.deleteFolder"), UI_TOKENS.danger, { =>
                    let group = this.ctxGroup
                    this.closeCtxMenu()
                    this.onDeleteFolder(group)
                })
            }
        }
        .width(150)
        .padding(left: 6, right: 6, top: 6, bottom: 6)
        .backgroundColor(UI_TOKENS.bgSurfaceTertiary)
        .borderRadius(12)
        .border(width: 1, color: UI_TOKENS.border)
        .shadow(radius: 12.0, color: 0x33000000, offsetX: 0.0, offsetY: 5.0)
        .position(x: this.ctxX, y: this.ctxY)
        .zIndex(30)
    }

    /** PC hover 概要卡片：代替 bindPopup，避免悬停显示/隐藏回环。 */
    @Builder
    func hoverCard() {
        Column(space: 5) {
            ForEach(this.hoverTip.split("\n"),
                itemGenerator: { line: String, index: Int64 =>
                    Text(line)
                        .fontSize(fsz(10.5))
                        .fontColor(if (index == 0) { UI_TOKENS.textPrimary } else { UI_TOKENS.textSecondary })
                        .width(100.percent)
                        .maxLines(2)
                        .textOverflow(TextOverflow.Ellipsis)
                },
                keyGenerator: { line: String, index: Int64 => index.toString() + ":" + line })
        }
        .width(246)
        .padding(left: 12, right: 12, top: 11, bottom: 11)
        .backgroundColor(UI_TOKENS.bgSurface)
        .borderRadius(12)
        .border(width: 1, color: UI_TOKENS.border)
        .shadow(radius: 12.0, color: 0x33000000, offsetX: 0.0, offsetY: 5.0)
        .position(x: this.hoverX, y: this.hoverY)
        .zIndex(28)
    }

    private func targetGeom(index: Int64): Float64 {
        let g = this.rowGeomOf(this.dragTargetKey)
        if (index == 0) {
            return g[0] - this.paneGX
        }
        if (index == 1) {
            return g[1] - this.paneGY
        }
        if (index == 2) {
            return g[2]
        }
        return g[3]
    }

    /** 拖动落点高亮：压在跟随卡片上方的目标行外圈高亮描边。 */
    @Builder
    func dragTargetHighlight() {
        Column()
            .width(this.targetGeom(2) + 4.0)
            .height(this.targetGeom(3) + 4.0)
            .position(x: this.targetGeom(0) - 2.0, y: this.targetGeom(1) - 2.0)
            .borderRadius(13)
            .backgroundColor(Color.Transparent)
            .border(width: 2, color: UI_TOKENS.accent)
            .zIndex(41)
    }

    private func contentEdgeY(atTop: Bool): Float64 {
        var top = 0.0
        var bottom = 0.0
        var found = false
        for (item in this.rows) {
            let key = if (item.kind == "folder") { this.folderKey(item.group) } else { this.entryKey(item.entryIndex) }
            match (this.rowGeom.get(key)) {
                case Some(g) =>
                    if (!found) {
                        top = g[1]
                        bottom = g[1] + g[3]
                        found = true
                    } else {
                        if (g[1] < top) {
                            top = g[1]
                        }
                        if (g[1] + g[3] > bottom) {
                            bottom = g[1] + g[3]
                        }
                    }
                case None => ()
            }
        }
        if (!found) {
            return if (atTop) { 16.0 } else { this.paneH - 16.0 }
        }
        let gy = if (atTop) { top } else { bottom }
        return clampFloat(gy - this.paneGY, 10.0, this.paneH - 10.0)
    }

    /** 顶部/底部空白落点：列表插入线。 */
    @Builder
    func dragEdgeIndicator(atTop: Bool) {
        Column()
            .width(this.paneW - 16.0)
            .height(3)
            .position(x: 8.0, y: this.contentEdgeY(atTop) - 1.5)
            .borderRadius(2)
            .backgroundColor(UI_TOKENS.accent)
            .zIndex(41)
    }

    /** 拖动跟随浮层：长按后跟手移动的行卡片（抬高阴影）。 */
    @Builder
    func dragGhost() {
        Column(space: 2) {
            Text(this.dragLabel)
                .fontSize(fsz(12.5))
                .fontWeight(FontWeight.Medium)
                .fontColor(UI_TOKENS.textPrimary)
                .maxLines(1)
                .textOverflow(TextOverflow.Ellipsis)
                .width(100.percent)
            if (this.dragDesc.size > 0) {
                Text(this.dragDesc)
                    .fontSize(fsz(10.5))
                    .fontColor(UI_TOKENS.textSecondary)
                    .maxLines(1)
                    .textOverflow(TextOverflow.Ellipsis)
                    .width(100.percent)
            }
        }
        .width(this.dragW)
        .height(this.dragH)
        .justifyContent(FlexAlign.Center)
        .padding(left: 10, right: 10)
        // 拖动激活即高亮被拖行：不透明 accentSoft 底色 + 加粗描边 + 轻微放大 + 抬高阴影。
        .backgroundColor(UI_TOKENS.accentSoft)
        .borderRadius(12)
        .border(width: 2, color: UI_TOKENS.accent)
        .scale(x: 1.02, y: 1.02)
        .shadow(radius: 18.0, color: 0x44000000, offsetX: 0.0, offsetY: 8.0)
        .position(x: this.dragX, y: this.dragY)
        .zIndex(40)
    }

    /** 行状态：仅当前承载会话的档案行显示（对应参考版 entry.status）。 */
    private func rowState(item: ConnRow): String {
        if (item.kind != "entry") {
            return ""
        }
        if (this.activeIndex < 0 || item.entryIndex != this.activeIndex) {
            return ""
        }
        return connRowState(this.stateKind)
    }

    /** 行状态显示词：按行状态词取当前语言文案（空状态返回空串）。 */
    private func rowStateText(item: ConnRow): String {
        let state = this.rowState(item)
        if (state.size == 0) {
            return ""
        }
        return tr("conn.row." + state)
    }

    /** EmptyState（ShellParts.ets:1072）：space 8 / glyph 28 / title 14 Medium / detail 11.5 lh18。 */
    @Builder
    func emptyState() {
        Column(space: 8) {
            Text("⇄")
                .fontSize(fsz(28))
                .fontColor(UI_TOKENS.textTertiary)
            Text(tr("conn.list.emptyTitle"))
                .fontSize(fsz(14))
                .fontWeight(FontWeight.Medium)
                .fontColor(UI_TOKENS.textPrimary)
                .textAlign(TextAlign.Center)
            Text(tr("conn.list.emptyHint"))
                .fontSize(fsz(11.5))
                .fontColor(UI_TOKENS.textSecondary)
                .textAlign(TextAlign.Center)
                .maxLines(4)
                .lineHeight(18)
                .constraintSize(maxWidth: 360)
            Row(space: 8) {
                Button(tr("conn.list.create"))
                    .height(32)
                    .fontSize(fsz(12))
                    .backgroundColor(UI_TOKENS.accent)
                    .fontColor(0xFFFFFFFF)
                    .borderRadius(16)
                    .onClick({ _ => this.onCompose() })
            }
            .margin(top: 4)
        }
        .width(100.percent)
        .height(100.percent)
        .justifyContent(FlexAlign.Center)
        .padding(16)
    }

    /** 页头（ConnPane.ets:1379）：连接 + 数量 + 两个 11vp 文字入口。 */
    @Builder
    func header() {
        Row(space: 6) {
            Text(tr("conn.list.title"))
                .fontSize(fsz(12.5))
                .fontWeight(FontWeight.Medium)
                .fontColor(UI_TOKENS.textPrimary)
            Text(this.profileTotal.toString())
                .fontSize(fsz(10.5))
                .fontColor(UI_TOKENS.textTertiary)
            Blank()
            Text(tr("conn.list.addConn"))
                .fontSize(fsz(11))
                .fontColor(UI_TOKENS.accent)
                .padding(left: 6, right: 6, top: 3, bottom: 3)
                .onClick({ _ => this.onCompose() })
            Text(tr("conn.list.addFolder"))
                .fontSize(fsz(11))
                .fontColor(UI_TOKENS.accent)
                .padding(left: 6, right: 6, top: 3, bottom: 3)
                .onClick({ _ => this.onCreateFolder() })
        }
        .width(100.percent)
        .padding(left: 12, right: 12, top: 10, bottom: 8)
        .alignItems(VerticalAlign.Center)
    }

    func build() {
        Stack(alignContent: Alignment.TopStart) {
        Column() {
            this.header()

            if (this.notice.size > 0) {
                Text(this.notice)
                    .fontSize(fsz(11))
                    .fontColor(UI_TOKENS.warn)
                    .width(100.percent)
                    .padding(left: 12, right: 12, bottom: 6)
            }

            // 参考版：没有连接也没有文件夹才是真的空。
            if (this.rows.size == 0 && this.folderTotal == 0) {
                this.emptyState()
            } else {
                // 参考版是 List(space:4)；本仓颉绑定的 ListItem 会在 deep render 时
                // 用失效 CustomView 重放内容并抛 NoneValueException（真机已复现），
                // 故用 Scroll + Column(space:4) 承载同一份行，视觉等价。
                Scroll() {
                    Column(space: 4) {
                        ForEach(this.rows,
                        itemGenerator: { item: ConnRow, index: Int64 =>
                                Column() {
                                    if (item.kind == "folder") {
                                        // ---- FolderHeader（ShellParts.ets:1001）----
                                        Column() {
                                            Row() {
                                                Row(space: 8) {
                                            // FolderIcon（ShellParts.ets:937）：19x15 三层同色剪影
                                            // 参考版用 Rect 绘制；本工程 `Rect` 与 ohos.display.Rect 同名歧义，
                                            // 退化为 Column + backgroundColor，几何与配色保持一致。
                                            Stack(alignContent: Alignment.TopStart) {
                                                Column()
                                                    .width(9)
                                                    .height(4)
                                                    .borderRadius(1)
                                                    .backgroundColor(UI_TOKENS.folderBody)
                                                    .offset(x: 0, y: 2)
                                                if (item.expanded) {
                                                    Column()
                                                        .width(15)
                                                        .height(4)
                                                        .borderRadius(1)
                                                        .backgroundColor(UI_TOKENS.folderInner)
                                                        .offset(x: 2, y: 5)
                                                }
                                                Column()
                                                    .width(19)
                                                    .height(if (item.expanded) { 6 } else { 10 })
                                                    .borderRadius(1.5)
                                                    .backgroundColor(UI_TOKENS.folderBody)
                                                    .offset(x: 0, y: if (item.expanded) { 9 } else { 5 })
                                            }
                                            .width(19)
                                            .height(15)
                                            .clip(true)

                                            Text(item.label)
                                                .fontSize(fsz(12.5))
                                                .fontWeight(FontWeight.Medium)
                                                .fontColor(UI_TOKENS.textPrimary)
                                                .layoutWeight(1)
                                                .maxLines(1)
                                                .textOverflow(TextOverflow.Ellipsis)

                                            Row(space: 10) {
                                                Text(item.count.toString())
                                                    .fontSize(fsz(10))
                                                    .fontWeight(FontWeight.Medium)
                                                    .fontColor(if (item.expanded) { UI_TOKENS.accent } else { UI_TOKENS.textSecondary })
                                                    .width(44)
                                                    .textAlign(TextAlign.End)
                                                // Chevron（ShellParts.ets:889）：两条折线，开合换端点
                                                // ShellParts.ets:881 Chevron：始终画指向右的折线，
                                                // 展开时绕中心旋转 +90°（向下），收起时转回 0°；
                                                // 状态变化包在 animateTo 里，旋转随开合动画过渡。
                                                Stack() {
                                                    Line(width: 10, height: 10)
                                                        .startPoint((1.0, 1.0))
                                                        .endPoint((9.0, 5.0))
                                                        .stroke(if (item.expanded) { UI_TOKENS.accent } else { UI_TOKENS.textTertiary })
                                                        .strokeWidth(1.6)
                                                        .strokeLineCap(LineCapStyle.Round)
                                                    Line(width: 10, height: 10)
                                                        .startPoint((9.0, 5.0))
                                                        .endPoint((1.0, 9.0))
                                                        .stroke(if (item.expanded) { UI_TOKENS.accent } else { UI_TOKENS.textTertiary })
                                                        .strokeWidth(1.6)
                                                        .strokeLineCap(LineCapStyle.Round)
                                                }
                                                .width(10)
                                                .height(10)
                                                .rotate(angle: if (item.expanded) { 90.0 } else { 0.0 }, centerX: 5.0, centerY: 5.0)
                                                // 参考版 ⋯ 只有顶层与命名文件夹才给菜单；未分组不提供改名/删除
                                                if (item.group != CONN_UNGROUPED) {
                                                    Text("⋯")
                                                        .fontSize(fsz(13))
                                                        .fontWeight(FontWeight.Bold)
                                                        .width(18)
                                                        .height(18)
                                                        .textAlign(TextAlign.Center)
                                                        .fontColor(if (item.expanded) {
                                                            UI_TOKENS.accent
                                                        } else {
                                                            UI_TOKENS.textTertiary
                                                        })
                                                        .onClick({ _ =>
                                                            if (this.menuFor == item.group) {
                                                                this.menuFor = ""
                                                            } else {
                                                                this.menuFor = item.group
                                                            }
                                                        })
                                                }
                                            }
                                            .alignItems(VerticalAlign.Center)
                                        }
                                        .width(100.percent)
                                        .height(40)
                                        .alignItems(VerticalAlign.Center)
                                        .padding(left: 10 + item.depth * 16, right: 7)
                                        .borderRadius(12)
                                        .backgroundColor(if (item.expanded) {
                                            UI_TOKENS.accentWashSoft
                                        } else {
                                            UI_TOKENS.bgSurface
                                        })
                                        .border(width: 1, color: if (item.expanded) {
                                            UI_TOKENS.border
                                        } else {
                                            Color.Transparent
                                        })
                                        .onTouch({ e => this.rowTouch("folder", this.folderKey(item.group), -1, item.group, item.label, "", e) })
                                        .onMouse({ e => this.rowMouse("folder", this.folderKey(item.group), -1, item.group, e) })
                                        .onAreaChange({ _, now => this.recordRowGeom(this.folderKey(item.group), now) })
                                        .onClick({ _ =>
                                            if (this.suppressClick) {
                                                this.suppressClick = false
                                            } else if (this.swipeKey == this.folderKey(item.group)) {
                                                this.closeSwipeNow()
                                            } else {
                                                this.onToggleFolder(item.group)
                                            }
                                        })
                                        Row(space: 0) {
                                            this.swipeBtn(tr("conn.action.rename"), UI_TOKENS.accent, { =>
                                                this.closeSwipeNow()
                                                this.onBeginRename(item.group)
                                            })
                                            this.swipeBtn(tr("conn.action.copy"), UI_TOKENS.success, { =>
                                                this.closeSwipeNow()
                                                this.onCopyFolder(item.group)
                                            })
                                            this.swipeBtn(tr("conn.action.delete"), UI_TOKENS.danger, { =>
                                                this.closeSwipeNow()
                                                this.onDeleteFolder(item.group)
                                            })
                                        }
                                        .height(44)
                                        }
                                        .width(100.percent)
                                        .offset(x: this.rowFrontX(this.folderKey(item.group)), y: 0.0)
                                        }
                                        .width(100.percent)
                                        .clip(true)

                                        if (this.actionKind == "folder" && this.actionKey == this.folderKey(item.group)) {
                                            this.actionBar("folder", -1, item.group)
                                        }

                                        // folderMenu（ConnPane.ets:684）：⋯ 展开的内联操作条
                                        if (this.menuFor == item.group) {
                                            Row(space: 14) {
                                                Text(tr("conn.action.newSubgroup"))
                                                    .fontSize(fsz(10.5))
                                                    .fontColor(UI_TOKENS.accent)
                                                    .onClick({ _ =>
                                                        this.menuFor = ""
                                                        this.onCreateSubFolder(item.group)
                                                    })
                                                Text(tr("conn.action.rename"))
                                                    .fontSize(fsz(10.5))
                                                    .fontColor(UI_TOKENS.accent)
                                                    .onClick({ _ =>
                                                        this.menuFor = ""
                                                        this.onBeginRename(item.group)
                                                    })
                                                Text(tr("conn.action.deleteFolder"))
                                                    .fontSize(fsz(10.5))
                                                    .fontColor(UI_TOKENS.danger)
                                                    .onClick({ _ =>
                                                        this.menuFor = ""
                                                        this.onDeleteFolder(item.group)
                                                    })
                                            }
                                            .width(100.percent)
                                            .justifyContent(FlexAlign.End)
                                            .padding(right: 10, top: 3, bottom: 1)
                                        }
                                    } else {
                                        // ---- entryRow（ConnPane.ets:944）----
                                        Column() {
                                            Row() {
                                                Row(space: 6) {
                                            if (item.indent) {
                                                Column()
                                                    .width(2.5)
                                                    .height(40)
                                                    .borderRadius(2)
                                                    .backgroundColor(UI_TOKENS.border)
                                                    .margin(right: 0)
                                            }
                                            // ---- entryCard（ConnPane.ets:795）----
                                            Column(space: 3) {
                                                Row(space: 6) {
                                                    Text(item.label)
                                                        .fontSize(fsz(12.5))
                                                        .fontWeight(FontWeight.Medium)
                                                        .fontColor(UI_TOKENS.textPrimary)
                                                        .maxLines(1)
                                                        .textOverflow(TextOverflow.Ellipsis)
                                                        .layoutWeight(1)
                                                    if (item.topology.size > 0) {
                                                        Text(connTopoLabel(item.topology))
                                                            .fontSize(fsz(9))
                                                            .fontColor(connTopoColor(item.topology))
                                                            .padding(left: 4, right: 4, top: 1, bottom: 1)
                                                            .backgroundColor(UI_TOKENS.bgSurfaceTertiary)
                                                            .borderRadius(4)
                                                            .margin(left: 4)
                                                    }
                                                    if (item.tls) {
                                                        Text("TLS")
                                                            .fontSize(fsz(9))
                                                            .fontColor(UI_TOKENS.success)
                                                            .padding(left: 4, right: 4, top: 1, bottom: 1)
                                                            .backgroundColor(UI_TOKENS.bgSurfaceTertiary)
                                                            .borderRadius(4)
                                                            .margin(left: 2)
                                                    }
                                                    if (item.pending) {
                                                        Text(tr("conn.list.pending"))
                                                            .fontSize(fsz(9))
                                                            .fontColor(UI_TOKENS.warn)
                                                            .padding(left: 4, right: 4, top: 1, bottom: 1)
                                                            .backgroundColor(UI_TOKENS.bgSurfaceTertiary)
                                                            .borderRadius(4)
                                                            .margin(left: 2)
                                                    }
                                                    Row(space: 4) {
                                                        Circle()
                                                            .width(6)
                                                            .height(6)
                                                            .fill(connRowStateColor(this.rowState(item)))
                                                        Text(this.rowStateText(item))
                                                            .fontSize(fsz(10))
                                                            .fontColor(connRowStateColor(this.rowState(item)))
                                                    }
                                                    .alignItems(VerticalAlign.Center)
                                                }
                                                .width(100.percent)
                                                .alignItems(VerticalAlign.Center)

                                                Text(item.desc)
                                                    .fontSize(fsz(10.5))
                                                    .fontColor(UI_TOKENS.textSecondary)
                                                    .maxLines(1)
                                                    .textOverflow(TextOverflow.Ellipsis)
                                                    .width(100.percent)

                                                if (this.rowState(item) == "failed" && this.detailText.size > 0) {
                                                    Row(space: 6) {
                                                        Text(this.detailText)
                                                            .fontSize(fsz(10))
                                                            .fontColor(UI_TOKENS.danger)
                                                            .layoutWeight(1)
                                                            .maxLines(2)
                                                            .textOverflow(TextOverflow.Ellipsis)
                                                        Text(tr("conn.list.retry"))
                                                            .fontSize(fsz(10))
                                                            .fontWeight(FontWeight.Medium)
                                                            .fontColor(UI_TOKENS.accent)
                                                            .onClick({ _ => this.onRetryEntry(item.entryIndex) })
                                                    }
                                                    .width(100.percent)
                                                    .padding(top: 2)
                                                    .alignItems(VerticalAlign.Center)
                                                }
                                            }
                                            .width(100.percent)
                                            .constraintSize(minHeight: 40)
                                            .alignItems(HorizontalAlign.Start)
                                            .padding(left: 10, right: 10, top: 4, bottom: 4)
                                            .borderRadius(12)
                                            .backgroundColor(if (this.rowState(item).size > 0) {
                                                UI_TOKENS.accentWash
                                            } else {
                                                Color.Transparent
                                            })
                                            .border(width: 1, color: if (this.rowState(item).size > 0) {
                                                UI_TOKENS.border
                                            } else {
                                                Color.Transparent
                                            })
                                            .onTouch({ e => this.rowTouch("entry", this.entryKey(item.entryIndex), item.entryIndex, item.group, item.label, item.desc, e) })
                                            .onMouse({ e => this.rowMouse("entry", this.entryKey(item.entryIndex), item.entryIndex, item.group, e) })
                                            .onAreaChange({ _, now => this.recordRowGeom(this.entryKey(item.entryIndex), now) })
                                            .onHover({ h => this.updateHover(this.entryKey(item.entryIndex), item.entryIndex, h) })
                                            .onClick({ _ =>
                                                if (this.suppressClick) {
                                                    this.suppressClick = false
                                                } else if (this.swipeKey == this.entryKey(item.entryIndex)) {
                                                    this.closeSwipeNow()
                                                } else {
                                                    this.onConnectEntry(item.entryIndex)
                                                }
                                            })
                                        }
                                        .width(100.percent)
                                        .padding(left: 4 + item.depth * 16, right: 3)
                                        .alignItems(VerticalAlign.Center)
                                        .backgroundColor(UI_TOKENS.bgSurface)
                                        Row(space: 0) {
                                            this.swipeBtn(tr("conn.action.edit"), UI_TOKENS.accent, { =>
                                                this.closeSwipeNow()
                                                this.onEditEntry(item.entryIndex)
                                            })
                                            this.swipeBtn(tr("conn.action.copy"), UI_TOKENS.success, { =>
                                                this.closeSwipeNow()
                                                this.onCopyEntry(item.entryIndex)
                                            })
                                            this.swipeBtn(tr("conn.action.delete"), UI_TOKENS.danger, { =>
                                                this.closeSwipeNow()
                                                this.onDeleteEntry(item.entryIndex)
                                            })
                                        }
                                        .height(44)
                                        }
                                        .width(100.percent)
                                        .offset(x: this.rowFrontX(this.entryKey(item.entryIndex)), y: 0.0)
                                        }
                                        .width(100.percent)
                                        .clip(true)

                                        if (this.actionKind == "entry" && this.actionKey == this.entryKey(item.entryIndex)) {
                                            this.actionBar("entry", item.entryIndex, item.group)
                                        }
                                    }
                                }
                                .width(100.percent)
                                .alignItems(HorizontalAlign.Start)
                        },
                        keyGenerator: { item: ConnRow, index: Int64 =>
                            // expanded/count 必须进 key：ForEach 只在 key 变化时重建节点，
                            // 否则折叠后箭头与子行都停在旧状态（真机实测）。
                            "${item.kind}:${item.entryIndex}:${item.group}:${item.label}:${item.depth}:${item.expanded}:${item.count}:${item.pending}:${this.rowState(item)}:${this.detailText}"
                        })
                    }
                    .width(100.percent)
                }
                .width(100.percent)
                .layoutWeight(1)
                .padding(left: 8, right: 8, bottom: 24)
                .align(Alignment.TopStart)
                .scrollBar(BarState.Off)
                // 拖动态下禁用列表自身滚动，避免与跟手拖动抢 Move。
                .enableScrollInteraction(!this.dragActive)
            }
        }
        .width(100.percent)
        .height(100.percent)
        .alignItems(HorizontalAlign.Start)
        // 参考版 ConnPane 根节点：surface 底 + 右发丝线，三栏时与右侧面板区分开。
        .backgroundColor(UI_TOKENS.bgSurface)

        if (this.dragActive || this.dragArmed) {
            if (this.dragActive) {
                if (this.dragTargetKey.size > 0 && this.dragTargetKey != this.dragKey) {
                    this.dragTargetHighlight()
                }
                if (this.dragTargetKey.size == 0 && this.dragEdge == "top") {
                    this.dragEdgeIndicator(true)
                }
                if (this.dragTargetKey.size == 0 && this.dragEdge == "bottom") {
                    this.dragEdgeIndicator(false)
                }
            }
            this.dragGhost()
        }
        if (this.hoverIndex >= 0 && this.hoverTip.size > 0 && !this.ctxShow) {
            this.hoverCard()
        }
        if (this.ctxShow) {
            Column()
                .width(100.percent)
                .height(100.percent)
                .backgroundColor(0x01000000)
                .onClick({ _ => this.closeCtxMenu() })
                .zIndex(29)
            this.ctxMenuCard()
        }
        }
        .width(100.percent)
        .height(100.percent)
        .onAreaChange({ _, now =>
            this.paneGX = optLenValue(now.globalPosition.x)
            this.paneGY = optLenValue(now.globalPosition.y)
            this.paneW = now.width.value
            this.paneH = now.height.value
        })
        .zIndex(20)
    }
}
