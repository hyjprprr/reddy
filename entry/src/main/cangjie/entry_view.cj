package ohos_app_cangjie_entry

import std.math.{cos, sin, sqrt}
import kit.ArkUI.*
import kit.AbilityKit.Want
import kit.PerformanceAnalysisKit.Hilog
import ohos.arkui.state_macro_manage.*
import ohos.arkui.state_management.AppStorage
import ohos.arkui.ui_context.{AnimatorDirection, AnimatorFill, AnimatorOptions, AnimatorResult}
import ohos.arkui.component_utils.ComponentUtils
import ohos.multimedia.image.{AlphaType, InitializationOptions, PixelMapFormat, PositionArea, Region, createPixelMap}
import ohos.multimedia.image.Size as ImgSize
import ohos_app_cangjie_entry.ui.ConnPane
import ohos_app_cangjie_entry.ui.connStateText
import ohos_app_cangjie_entry.ui.{KIND_CONN_CONFIG_CORRUPTED, KIND_CONN_CONNECTED, KIND_CONN_CONNECTING, KIND_CONN_DISCONNECTED, KIND_CONN_DISCONNECTED_IDLE, KIND_CONN_FAILED, KIND_CONN_INVALID_DB, KIND_CONN_INVALID_PORT, KIND_CONN_PENDING_CREDENTIALS, KIND_CONN_READONLY, KIND_CONN_RECONNECT_FAILED, KIND_CONN_RECONNECTING, KIND_CONN_SWITCH_FAILED, KIND_CONN_WRITABLE}
import ohos_app_cangjie_entry.ui.FloatField
import ohos_app_cangjie_entry.ui.ConnSidebar
import ohos_app_cangjie_entry.ui.ConsolePane
import ohos_app_cangjie_entry.ui.KeyPane
import ohos_app_cangjie_entry.ui.NavItem
import ohos_app_cangjie_entry.ui.NavGlyph
import ohos_app_cangjie_entry.ui.ActionGlyph
import ohos_app_cangjie_entry.ui.NavRail
import ohos_app_cangjie_entry.ui.PlaceholderPane
import ohos_app_cangjie_entry.ui.PubSubPane
import ohos_app_cangjie_entry.ui.SettingsPane
import ohos_app_cangjie_entry.ui.LogRow
import ohos_app_cangjie_entry.ui.IssueRow
import ohos_app_cangjie_entry.ui.ServerPane
import ohos_app_cangjie_entry.ui.UiTaskRunner
import ohos_app_cangjie_entry.ui.UI_TOKENS
import ohos_app_cangjie_entry.ui.applyFontScale
import ohos_app_cangjie_entry.ui.applyThemeMode
import ohos_app_cangjie_entry.ui.connStatusColor
import ohos_app_cangjie_entry.ui.fsz
import ohos_app_cangjie_entry.ui.BRAND_MARK_URI
import reddy_engine.*
import reddy_engine.i18n.*
import reddy_engine.format.{formatBytes, F_TEXT, FormatState, RichLine, civilFromDays, padNumber, floorDiv, hexDump, base64Encode}
import reddy_engine.text.utf8Encode
import ohos_app_cangjie_entry.ffi.copyPlainText
import ohos_app_cangjie_entry.host.StreamKeyStat
import reddy_logic.uicore.TaskToken
import reddy_logic.uicore.{CONN_UNGROUPED, ConnRow, buildConnRows, moveToGroup, reorderFolder, reorderProfile}
import std.collection.ArrayList
import std.collection.HashMap
import std.convert.Parsable
import std.sort.sort
import std.time.DateTime

/**
 * 应用外壳：导航 + 连接页已经是可用的会话面板。
 *
 * 连接页：建连/断开、DB 切换、实例概览、最近连接（preferences 持久化）。
 * 其余面板按里程碑逐个替换。
 */

let NAV_CONN: String = "conn"
let NAV_KEYS: String = "keys"
let NAV_CONSOLE: String = "console"
let NAV_PUBSUB: String = "pubsub"
let NAV_SETTINGS: String = "settings"

/** 概览页固定轮询节拍：不跟随全局自动刷新设置，始终 3 秒一次。 */
let SERVER_REFRESH_MS: Int64 = 3000

/** 品牌兔子标：resources/base/media/reddy_mark.svg 的 base64，用 fillColor 随主题着色。 */


func navTitle(nav: String): String {
    if (nav == NAV_CONN || nav == NAV_KEYS) {
        return tr("nav.conn")
    }
    if (nav == NAV_CONSOLE) {
        return tr("nav.console")
    }
    if (nav == NAV_PUBSUB) {
        return tr("nav.pubsubFull")
    }
    return tr("nav.settings")
}

func navHint(nav: String): String {
    if (nav == NAV_KEYS) {
        return tr("nav.hint.keys")
    }
    if (nav == NAV_CONSOLE) {
        return tr("nav.hint.console")
    }
    if (nav == NAV_PUBSUB) {
        return tr("nav.hint.pubsub")
    }
    if (nav == NAV_SETTINGS) {
        return tr("nav.hint.settings")
    }
    return tr("nav.hint.conn")
}

/** 主导航切换过渡：200ms 淡入淡出，避免整页硬切白闪。 */
func paneTransition(): TransitionEffect {
    return TransitionEffect.opacity(0.0).animation(AnimateParam(duration: 200, curve: Curve.Friction))
}

/** dock 玻璃透镜渐变：上亮下暗模拟玻璃曲面，配合 backdropBlur 透出身后内容。 */
func dockGlassColors(): Array<(ResourceColor, Float64)> {
    return [
        (UI_TOKENS.glassLume, 0.0),
        (UI_TOKENS.glassBody, 0.28),
        (UI_TOKENS.glassBody, 0.66),
        (UI_TOKENS.glassShade, 1.0)
    ]
}

let DOCK_LENS_ZOOM: Float64 = 1.3
let DOCK_LENS_DIAMETER: Float64 = 114.0
let DOCK_LENS_HALF: Float64 = DOCK_LENS_DIAMETER / 2.0
let DOCK_LENS_CANVAS: Float64 = 144.0

/** 镜片折射画布与胶囊高光共享上下文，便于高光流动时同步叠加进镜头。 */
var dockLensRefractCtx: CanvasRenderingContext2D =
    CanvasRenderingContext2D(RenderingContextSettings(antialias: true))

/**
 * 真窗口像素缓存：Down 瞬间抓一次 window.snapshot()，裁出 dock 及周边区域，
 * 此时镜片尚未显示，绝不会截到镜片自身；Move 全程只做 CPU 重映射，零截屏。
 */
var dockSnapPixels: Array<UInt8> = Array<UInt8>()
var dockSnapW: Int64 = 0
var dockSnapH: Int64 = 0
var dockSnapStridePx: Int64 = 0
var dockSnapBgra: Bool = false
var dockSnapOriginX: Float64 = 0.0
var dockSnapOriginY: Float64 = 0.0
var dockSnapDensity: Float64 = 1.0
var dockSnapVersion: Int64 = 0

func captureDockSnapshot(dockPxX: Float64, dockPxY: Float64,
    dockPxW: Float64, dockPxH: Float64, density: Float64): Unit {
    match (windowRef) {
        case Some(win) =>
            try {
                let pm = win.snapshot()
                try {
                    let info = pm.getImageInfo()
                    // 实测 window.snapshot 虽报 Rgba8888，readPixels 字节按 BGRA 排列
                    // （首像素 31,25,22 对应底色 0xFF171A20 的 R/B 反转），必须交换 R/B
                    dockSnapBgra = true
                    // 横向取整屏宽度：dock 左右外侧仅约 48vp 屏幕余量，若按 pad 裁切，
                    // 触点贴左右端时边缘折射采样会越界 clamp，把胶囊圆角拉直成矩形边。
                    // 纵向 44vp 平衡采样余量与缓冲大小（全宽 × 约 500px ≈ 2.6MB，避免分配失败降级）。
                    let pad = 44.0 * density
                    let fullW = Float64(info.size.width)
                    let fullH = Float64(info.size.height)
                    let rx = Int32(0)
                    let ry = Int32(if (dockPxY - pad < 0.0) { 0.0 } else { dockPxY - pad })
                    let endX = fullW
                    let endY = if (dockPxY + dockPxH + pad > fullH) { fullH } else { dockPxY + dockPxH + pad }
                    let rw = Int64(endX) - Int64(rx)
                    let rh = Int64(endY) - Int64(ry)
                    if (rw <= 0 || rh <= 0) {
                        return
                    }
                    let buf = Array<UInt8>(rw * rh * 4, { _ => 0 })
                    // 必须构造带目标尺寸的 Size：Size 的 init 顺序是 (height, width)
                    let region = Region(ImgSize(Int32(rh), Int32(rw)), rx, ry)
                    let area = PositionArea(buf, 0, UInt32(rw * 4), region)
                    pm.readPixels(area)
                    dockSnapPixels = area.pixels
                    dockSnapW = rw
                    dockSnapH = rh
                        dockSnapStridePx = rw
                    dockSnapOriginX = dockPxX - Float64(rx)
                    dockSnapOriginY = dockPxY - Float64(ry)
                    dockSnapDensity = density
                    dockSnapVersion += 1
                } finally {
                    // 立即释放 native PixelMap，避免连续按下时图形内存堆积
                    pm.release()
                }
            } catch (err: Exception) {
                dockSnapPixels = Array<UInt8>()
            }
        case None =>
            dockSnapPixels = Array<UInt8>()
    }
}

/**
 * 真光学放大镜：镜片直径 114vp 作为胶囊兄弟浮层盖在 dock 上。
 * 镜内像素来自 Down 瞬间抓取的真实窗口快照（含 dock 胶囊边缘、页面内容与下方手势区），
 * 中心 1.3x 原样清晰，仅外缘 8vp 做径向压缩折射 + RGB 色散；
 * 快照不可用时降级为同源声明式 dock 镜像（真 NavGlyph）。
 */
@Component
class DockLens {
    @Prop
    @Watch[onLensChanged]
    var touchX: Float64
    @Prop
    @Watch[onLensChanged]
    var touchY: Float64
    @Prop
    var dockLeft: Float64
    @Prop
    var dockWidth: Float64
    @Prop
    var dockHeight: Float64
    @Prop
    @Watch[onLensChanged]
    var activeKey: String
    @Prop
    @Watch[onLensChanged]
    var active: Bool

    private let refractCtx: CanvasRenderingContext2D = dockLensRefractCtx
    private let haloCtx: CanvasRenderingContext2D = CanvasRenderingContext2D(RenderingContextSettings(antialias: true))

    /** @Prop 变化时重绘同一 Canvas，不销毁重建组件节点。 */
    private func onLensChanged(): Unit {
        if (!this.active) {
            return
        }
        this.paintRefract()
        this.paintHalo()
    }

    /** 双线性采样单通道；rs 为源缓冲行跨距（像素），ch 0=R 1=G 2=B。 */
    private func sampleChannel(src: Array<UInt8>, sw: Int64, sh: Int64, rs: Int64,
        fx: Float64, fy: Float64, ch: Int64): UInt8 {
        let cx = if (fx < 0.0) { 0.0 } else if (fx > Float64(sw - 1)) { Float64(sw - 1) } else { fx }
        let cy = if (fy < 0.0) { 0.0 } else if (fy > Float64(sh - 1)) { Float64(sh - 1) } else { fy }
        let x0 = Int64(cx)
        let y0 = Int64(cy)
        let x1 = if (x0 + 1 < sw) { x0 + 1 } else { x0 }
        let y1 = if (y0 + 1 < sh) { y0 + 1 } else { y0 }
        let tx = cx - Float64(x0)
        let ty = cy - Float64(y0)
        let rb = if (dockSnapBgra) { 2 - ch } else { ch }
        let v00 = Float64(src[(y0 * rs + x0) * 4 + rb])
        let v10 = Float64(src[(y0 * rs + x1) * 4 + rb])
        let v01 = Float64(src[(y1 * rs + x0) * 4 + rb])
        let v11 = Float64(src[(y1 * rs + x1) * 4 + rb])
        let top = v00 * (1.0 - tx) + v10 * tx
        let bot = v01 * (1.0 - tx) + v11 * tx
        return UInt8(top * (1.0 - ty) + bot * ty + 0.5)
    }

    /**
     * 真实窗口像素折射：中心 1.3x 原样；q > 0.61（外缘约 8vp）起按 R/G/B
     * 不同系数把采样点往外拉，将更多外围画面压缩进环带并自然色散。
     */
    private func paintRefract(): Unit {
        let src = dockSnapPixels
        let sw = dockSnapW
        let sh = dockSnapH
        let cw = Int64(this.refractCtx.width)
        let ch = Int64(this.refractCtx.height)
        if (sw <= 0 || sh <= 0 || src.size < sw * sh * 4 || cw <= 0 || ch <= 0) {
            return
        }
        let out = Array<UInt8>(cw * ch * 4, { _ => 0 })
        let scale = Float64(cw) / DOCK_LENS_CANVAS
        let c = Float64(cw) / 2.0
        let rPx = DOCK_LENS_HALF * scale
        let r2Px = rPx * rPx
        // Canvas 缓冲 px 与源图 px 的换算：1vp = scale 个 Canvas px = density 个源图 px
        let toSrcPx = dockSnapDensity / scale
        let focusX = dockSnapOriginX + this.touchX * dockSnapDensity
        let focusY = dockSnapOriginY + this.touchY * dockSnapDensity
        let base = 1.0 / DOCK_LENS_ZOOM
        var y = 0
        while (y < ch) {
            let dy = Float64(y) - c
            var x = 0
            while (x < cw) {
                let dx = Float64(x) - c
                let o = (y * cw + x) * 4
                let q = (dx * dx + dy * dy) / r2Px
                if (q > 1.0) {
                    out[o + 3] = 0
                    x += 1
                    continue
                }
                // q=0.61 ≈ 半径 0.78R，仅最外约 8vp 起效，中心原样不畸变
                let e = if (q > 0.61) { (q - 0.61) / 0.39 } else { 0.0 }
                let e2 = e * e
                let sR = base * (1.0 + 0.10 * e2)
                let sG = base * (1.0 + 0.14 * e2)
                let sB = base * (1.0 + 0.19 * e2)
                out[o] = this.sampleChannel(src, sw, sh, dockSnapStridePx,
                    focusX + dx * toSrcPx * sR, focusY + dy * toSrcPx * sR, 0)
                out[o + 1] = this.sampleChannel(src, sw, sh, dockSnapStridePx,
                    focusX + dx * toSrcPx * sG, focusY + dy * toSrcPx * sG, 1)
                out[o + 2] = this.sampleChannel(src, sw, sh, dockSnapStridePx,
                    focusX + dx * toSrcPx * sB, focusY + dy * toSrcPx * sB, 2)
                out[o + 3] = 255
                x += 1
            }
            y += 1
        }
        // 仓颉 putImageData / PixelMap.writePixels 复用均不可靠（后者实测触发 native 崩溃），
        // 走每帧 createPixelMap + drawImage + finally release，实测连续滑动稳定。
        let sz = ImgSize(Int32(ch), Int32(cw))
        let opts = InitializationOptions(sz, alphaType: AlphaType.UnPremul,
            srcPixelFormat: PixelMapFormat.Rgba8888, pixelFormat: PixelMapFormat.Rgba8888)
        let pm = createPixelMap(out, opts)
        try {
            this.refractCtx.clearRect(0.0, 0.0, Float64(cw), Float64(ch))
            this.refractCtx.drawImage(pm, 0.0, 0.0, Float64(cw), Float64(ch))
        } finally {
            pm.release()
        }
    }

    private func glyphKind(key: String): String {
        if (key == NAV_CONN) { return "connect" }
        if (key == NAV_CONSOLE) { return "terminal" }
        if (key == NAV_PUBSUB) { return "pubsub" }
        return "settings"
    }

    private func labelColor(key: String): Int64 {
        if (key == this.activeKey) { return UI_TOKENS.accent }
        if (key == NAV_PUBSUB) { return UI_TOKENS.textSecondary }
        return UI_TOKENS.textTertiary
    }

    @Builder
    func lensTab(key: String, label: String, z: Float64) {
        Column() {
            NavGlyph(kind: this.glyphKind(key), size: Int64(18.0 * z + 0.5), color: this.labelColor(key))
            Text(label)
                .fontSize(fsz(10.0 * z))
                .fontColor(this.labelColor(key))
                .margin(top: 2.0 * z)
        }
        .layoutWeight(1)
        .height(100.percent)
        .justifyContent(FlexAlign.Center)
        .alignItems(HorizontalAlign.Center)
    }

    /** 同源真实镜像：以触点为不动点按 z 缩放，圆形裁剪半径 radius。 */
    @Builder
    func mirrorLayer(z: Float64, radius: Float64) {
        Stack(alignContent: Alignment.TopStart) {
            // 窗口底色：让镜片同时看到 dock 胶囊上下边缘之外的真实窗口区域
            Column()
                .width(100.percent)
                .height(100.percent)
                .backgroundColor(UI_TOKENS.bgPage)
            Stack() {
                Row() {
                    this.lensTab(NAV_CONN, tr("nav.conn"), z)
                    this.lensTab(NAV_CONSOLE, tr("nav.console"), z)
                    this.lensTab(NAV_PUBSUB, tr("nav.pubsub"), z)
                    this.lensTab(NAV_SETTINGS, tr("nav.settings"), z)
                }
                .width(100.percent)
                .height(100.percent)
                .padding(left: 6.0 * z, right: 6.0 * z)
            }
            .width(this.dockWidth * z)
            .height(this.dockHeight * z)
            .borderRadius(30.0 * z)
            // 降级镜像用纯色底：仓颉 borderRadius 配 linearGradient/border 会裁切失效画成方块
            .backgroundColor(UI_TOKENS.glassBody)
            .clip(true)
            // 镜心 (radius,radius) 精确对准触点：胶囊左上角 = radius - touch * z
            .offset(x: radius - this.touchX * z, y: radius - this.touchY * z)
        }
        .width(radius * 2.0)
        .height(radius * 2.0)
        .borderRadius(radius)
        .opacity(if (this.active) { 1.0 } else { 0.0 })
        .clip(true)
        .offset(x: this.dockLeft + this.touchX - radius, y: this.touchY - radius)
    }

    /** vp 半径/线宽按 Canvas 实际像素缓冲换算，避免前景弧缩在左上角。 */
    private func strokeArc(radius: Float64, width: Float64, color: Int64,
        alpha: Float64, from: Float64, to: Float64): Unit {
        let cw = this.haloCtx.width
        if (cw <= 0.0) {
            return
        }
        let scale = cw / DOCK_LENS_CANVAS
        let c = cw / 2.0
        this.haloCtx.strokeStyle = color
        this.haloCtx.lineWidth = width * scale
        this.haloCtx.globalAlpha = alpha
        this.haloCtx.beginPath()
        this.haloCtx.arc(c, c, radius * scale, from, to)
        this.haloCtx.stroke()
    }

    /**
     * 轻前景光学层：外缘羽化、细镜边、上沿高光弧与仅作用于外缘 12vp 的微弱色散，
     * 不遮挡镜心真实内容；折射压缩本身由外两圈同源镜像完成。
     */
    private func paintHalo(): Unit {
        let cw = this.haloCtx.width
        if (cw <= 0.0) {
            return
        }
        let scale = cw / DOCK_LENS_CANVAS
        let c = cw / 2.0
        let full = 6.283185307179586
        let r = DOCK_LENS_HALF
        this.haloCtx.clearRect(0.0, 0.0, cw, this.haloCtx.height)
        // 1) 外部羽化：克制的外缘过渡，避免变成光圈
        let radii: Array<Float64> = [71.0, 69.0, 67.0, 65.0, 63.0, 61.0, 59.0, 57.0]
        let alphas: Array<Float64> = [0.008, 0.014, 0.022, 0.032, 0.044, 0.058, 0.072, 0.09]
        var i = 0
        while (i < radii.size) {
            this.haloCtx.fillStyle = UI_TOKENS.lensHalo
            this.haloCtx.globalAlpha = alphas[i]
            this.haloCtx.beginPath()
            this.haloCtx.arc(c, c, radii[i] * scale, 0.0, full)
            this.haloCtx.fill()
            i += 1
        }
        // 2) 折射环色散：仅在外缘 2~8vp 叠冷暖细弧，配合两级镜像压缩
        this.strokeArc(r - 2.0, 1.0, 0xFF6B9BFF, 0.18, 3.55, 5.85)
        this.strokeArc(r - 3.0, 0.8, 0xFFF5A623, 0.14, 3.65, 5.75)
        this.strokeArc(r - 2.4, 0.9, 0xFF6B9BFF, 0.10, 0.45, 2.70)
        this.strokeArc(r - 3.4, 0.8, 0xFFF5A623, 0.09, 0.55, 2.60)
        // 3) 细镜边 + 上沿高光弧
        this.strokeArc(r, 1.0, UI_TOKENS.lensRim, 0.45, 0.0, full)
        this.strokeArc(r - 4.0, 2.4, UI_TOKENS.lensLume, 0.28, 3.70, 5.70)
        this.strokeArc(r - 3.0, 1.0, UI_TOKENS.lensLume, 0.10, 0.60, 2.50)
        this.haloCtx.globalAlpha = 1.0
    }

    func build() {
        Stack(alignContent: Alignment.TopStart) {
            // 降级镜像必须放最底层且仅在快照为空时存在：它带不透明圆底，
            // 若盖在 Canvas 之上会把真像素折射与实时流动高光全部遮住。
            if (dockSnapPixels.size == 0) {
                this.mirrorLayer(DOCK_LENS_ZOOM, DOCK_LENS_HALF)
            }
            // 常驻节点：绝不在 Down/Up 用 if 条件创建销毁 Canvas，也绝不用动态 ForEach key；
            // 否则 RS 会出现 "Node destroyed / uiContext ptr is nullptr" 与 DMA 内存耗尽崩溃。
            // @Prop 变化由 @Watch 重绘同一 Canvas，显隐仅用 opacity。
            Canvas(this.refractCtx)
                .width(DOCK_LENS_CANVAS)
                .height(DOCK_LENS_CANVAS)
                .opacity(if (this.active) { 1.0 } else { 0.0 })
                .onReady({ => this.paintRefract() })
                .offset(x: this.dockLeft + this.touchX - DOCK_LENS_CANVAS / 2.0,
                    y: this.touchY - DOCK_LENS_CANVAS / 2.0)
            Canvas(this.haloCtx)
                .width(DOCK_LENS_CANVAS)
                .height(DOCK_LENS_CANVAS)
                .opacity(if (this.active) { 1.0 } else { 0.0 })
                .onReady({ => this.paintHalo() })
                .offset(x: this.dockLeft + this.touchX - DOCK_LENS_CANVAS / 2.0,
                    y: this.touchY - DOCK_LENS_CANVAS / 2.0)
        }
        .width(100.percent)
        .height(100.percent)
    }
}

/** header 玻璃渐变：从状态栏实色平滑过渡，避免系统状态栏与顶栏出现色带断层。 */
func headerGlassColors(): Array<(ResourceColor, Float64)> {
    return [
        (UI_TOKENS.bgSurface, 0.0),
        (UI_TOKENS.glassHeader, 0.35),
        (UI_TOKENS.glassHeader, 0.75),
        (UI_TOKENS.glassShade, 1.0)
    ]
}

func consoleLineColor(line: String): Int64 {
    if (line.startsWith(">")) {
        return UI_TOKENS.accent
    }
    if (line.startsWith("ERR")) {
        return UI_TOKENS.danger
    }
    return UI_TOKENS.textPrimary
}

/** stream 条目 ID（`毫秒-序号`）拆成可比较的数值对；解析失败按 0 处理。 */
func streamIdParts(id: String): (Int64, Int64) {
    let parts = id.split("-")
    var ms: Int64 = 0
    var seq: Int64 = 0
    if (parts.size > 0) {
        try {
            ms = Int64.parse(parts[0].trimAscii())
        } catch (err: Exception) {
            ms = 0
        }
    }
    if (parts.size > 1) {
        try {
            seq = Int64.parse(parts[1].trimAscii())
        } catch (err: Exception) {
            seq = 0
        }
    }
    return (ms, seq)
}

/** stream 条目按 ID 从新到旧排序（时间线最新一条固定在顶部）。 */
func streamEntryNewerFirst(a: StreamEntry, b: StreamEntry): Ordering {
    let (ams, aseq) = streamIdParts(a.id)
    let (bms, bseq) = streamIdParts(b.id)
    if (ams != bms) {
        return if (ams > bms) { Ordering.LT } else { Ordering.GT }
    }
    if (aseq != bseq) {
        return if (aseq > bseq) { Ordering.LT } else { Ordering.GT }
    }
    return Ordering.EQ
}

@Entry
@Component
class EntryView {
    @State
    @Watch[onNavChanged]
    var nav: String = NAV_CONN

    /** 宽屏导航轨滑动胶囊位置/高度（弹簧切换）。 */
    @State
    var navPillY: Float64 = 0.0
    @State
    var navPillH: Float64 = 40.0

    /** 宽屏三栏下连接列表的宽度（参考版 connsWidth 默认 216vp）。 */
    @State
    var connsWidth: Float64 = 216.0

    @State
    var host: String = "127.0.0.1"

    @State
    var port: String = "16379"

    @State
    var password: String = ""

    @State
    var connMode: String = "standalone"

    @State
    var masterName: String = "mymaster"

    @State
    var tlsEnabled: Bool = false

    @State
    var tlsVerifyName: String = ""

    @State
    var tlsCa: String = ""

    @State
    var caStatus: String = ""

    /** 最近一次 CA 证书解析是否成功（驱动 CA 状态文本颜色，语言切换时随 caStatus 清空）。 */
    @State
    var caOk: Bool = false

    @State
    var dbText: String = "0"

    @State
    var stateText: String = ""

    /** 连接状态种类（判断用）与参数（重渲染用）；显示文本 stateText 由 connStateText 渲染。 */
    var stateKind: String = KIND_CONN_DISCONNECTED
    var stateArg: String = ""

    /** 会话是否存活；终端空态与输入条显隐跟随它，不直接读非响应式的 conn。 */
    @State
    var connAlive: Bool = false

    @State
    var detailText: String = ""

    /** 连接配置降级提示（profiles.v1 损坏等）；空串表示正常。 */
    @State
    var connNotice: String = ""

    @State
    var profiles: ArrayList<ConnProfile> = ArrayList<ConnProfile>()

    @State
    var profileLabels: ArrayList<String> = ArrayList<String>()

    @State
    var folders: ArrayList<String> = ArrayList<String>()

    @State
    var collapsedGroups: ArrayList<String> = ArrayList<String>()

    @State
    var connSwipeActive: Bool = false

    /** 每连接上次成功 INFO 缓存（key = profile.label()，值 = version\u0001os）。 */
    private var infoCache: HashMap<String, String> = HashMap<String, String>()
    @State
    var confirmOpen: Bool = false
    @State
    var confirmText: String = ""
    private var pendingConfirm: Option<() -> Unit> = None
    @State
    var movePickerOpen: Bool = false
    @State
    var movePickerIndex: Int64 = -1

    @State
    var connRowsList: ArrayList<ConnRow> = ArrayList<ConnRow>()

    @State
    var connProfileTotal: Int64 = 0

    @State
    var renamingFolder: String = ""

    @State
    var renameText: String = ""

    @State
    var widthVp: Float64 = 390.0

    @State
    var wideFlag: Bool = false

    @State
    var threeCol: Bool = false

    @State
    var tick: Int64 = 0

    private var animator: ?AnimatorResult = None

    @State
    var keys: ArrayList<String> = ArrayList<String>()

    @State
    var keyTypes: ArrayList<String> = ArrayList<String>()

    @State
    var keyMode: String = "tree"

    @State
    var treeItems: ArrayList<KeyTreeRow> = ArrayList<KeyTreeRow>()

    @State
    var scanCursor: String = "0"
    /**
     * 是否还有下一页键。单独存成 @State：组件参数里直接写 `scanCursor != "0"`
     * 这类表达式在仓颉这套 @Prop 里只在首次创建时求值，后续不会跟着状态刷新。
     */
    @State
    var hasMoreKeys: Bool = false

    /** 10 万键压测：演示模式用分页渲染（非懒加载列表一次铺满会卡死）。 */
    private var stressActive: Bool = false
    private var stressOffset: Int64 = 0
    private var stressRows: Array<KeyRow> = Array<KeyRow>()

    @State
    var scanPattern: String = ""

    /** SCAN 正在执行：页头显示「扫描中…」并禁用刷新。 */
    @State
    var scanLoading: Bool = false

    /** SCAN 失败原因：非空时键列表切到可重试的错误态。 */
    @State
    var scanError: String = ""

    @State
    var selectedKey: String = ""

    @State
    var previewType: String = ""

    @State
    var previewSize: String = ""

    @State
    var previewBody: String = ""

    /** 当前视图的富文本行：值页正文按行号 + 语义分色渲染。 */
    @State
    var previewLines: ArrayList<RichLine> = ArrayList<RichLine>()

    @State
    var previewNote: String = ""

    @State
    var previewFormat: String = ""

    @State
    var previewFormatIds: ArrayList<String> = ArrayList<String>()

    @State
    var previewFormatLabels: ArrayList<String> = ArrayList<String>()

    @State
    var previewCanLoadAll: Bool = false

    @State
    var previewEditable: Bool = false

    @State
    var previewRawType: String = ""

    /** 值页元信息：TTL 文案（永久 / 剩余秒数）与 OBJECT ENCODING。 */
    @State
    var previewTtl: String = ""

    @State
    var previewEncoding: String = ""

    /** 值页：是否为集合类型的结构化表格（hash/list/set/zset/stream）。 */
    @State
    var valueStructured: Bool = false

    /** 结构化值的逻辑类型与列/行；string 等走 previewBody 文本。 */
    @State
    var valueTypeId: String = ""

    /** 用户手选的同族视图（空串=按 TYPE 自动判定）：string→bitmap/hll、zset→geo。 */
    @State
    var valueViewTypeId: String = ""

    /** 值页当前高亮的基础视图类型（用于类型片选中态）。 */
    @State
    var valueViewCurrent: String = ""

    /** 值视图版本号：ValueView 非响应式，换视图/重载时递增以强制重建行节点。 */
    @State
    var valueEpoch: Int64 = 0

    @State
    var valueColumns: ArrayList<String> = ArrayList<String>()

    @State
    var valueRows: ArrayList<ArrayList<String>> = ArrayList<ArrayList<String>>()

    @State
    var valueRowIds: ArrayList<String> = ArrayList<String>()

    @State
    var valueText: String = ""

    @State
    var valueNoteText: String = ""

    @State
    var valueTotal: Int64 = -1

    @State
    var valueHasMore: Bool = false

    /** 值页工具栏：服务端 MATCH 子串查询（hash/set 生效）与 list 分页偏移。 */
    @State
    var valueQuery: String = ""

    @State
    var valuePageOffset: Int64 = 0

    /** 系统返回键/边缘手势递增：让 KeyPane 逐层关闭值页浮层。 */
    @State
    var closeOverlaySignal: Int64 = 0

    /** 终端输入框是否聚焦：键盘弹起时隐藏 dock，并给输入条让出键盘高度。 */
    @State
    var consoleInputFocused: Bool = false

    /** 订阅页输入框是否聚焦：同样隐藏 dock 并把底部发布条/追加栏抬到键盘上方。 */
    @State
    var pubInputFocused: Bool = false

    /** 订阅页 Stream 滚轮选择器是否打开：打开期间隐藏 dock。 */
    @State
    var pubPickerOpen: Bool = false

    /** Esc 关闭 PubSubPane 内部滚轮选择器的信号（子组件 @Watch 监听）。 */
    @State
    var pubPickerCloseSignal: Int64 = 0

    /** 全局快捷键修饰键兜底状态（部分设备 metaKey 位不全时按 Ctrl/Meta/Shift 键事件跟踪）。 */
    private var heldCtrl: Bool = false
    private var heldMeta: Bool = false
    private var heldShift: Bool = false

    /** 键盘高度（vp）；聚焦期间按帧轮询，绕开「窗口回调写不进可观察状态」。 */
    @State
    var keyboardInset: Int64 = 0

    private var keyboardPollFrames: Int64 = 0

    @State
    var shellDockInset: Int64 = 0

    var rootBaseHeight: Float64 = 0.0
    var rootCurHeight: Float64 = 0.0

    @State
    var consoleBottomState: Int64 = 0

    @State
    var pubBottomState: Int64 = 0

    @State
    var editText: String = ""

    @State
    var readOnly: Bool = false

    @State
    var cmdText: String = ""

    @State
    var consoleLines: ArrayList<ConsoleLine> = ArrayList<ConsoleLine>()

    @State
    var consoleBufferText: String = "1000"

    var consoleBufferLimit: Int64 = 1000

    @State
    var history: ArrayList<String> = ArrayList<String>()

    @State
    var suggestions: ArrayList<String> = ArrayList<String>()

    @State
    var shortcutHints: ArrayList<String> = ArrayList<String>()

    @State
    var subLabels: ArrayList<String> = ArrayList<String>()

    @State
    var subMessages: ArrayList<String> = ArrayList<String>()

    @State
    var subInput: String = ""

    @State
    var subFilter: String = ""

    @State
    var subPatternMode: Bool = false

    @State
    var subPaused: Bool = false

    @State
    var subPausedCount: Int64 = 0

    @State
    var subStatus: String = ""

    /** 消息页签未读数：消息流不可见时累加，切到消息视图后清零。 */
    @State
    var subUnread: Int64 = 0

    @State
    var subDetailOpen: Bool = false

    @State
    var subDetailTitle: String = ""

    @State
    var subDetailMeta: String = ""

    @State
    var subDetailBody: String = ""

    /** 详情视图：text / hex / base64。 */
    @State
    var subDetailView: String = "text"

    @State
    var pubTab: String = "sub"

    @State
    var streamKeyLabels: ArrayList<String> = ArrayList<String>()

    @State
    var streamKeyInput: String = ""

    @State
    var streamSelected: String = ""

    @State
    var streamEntries: ArrayList<String> = ArrayList<String>()

    @State
    var streamFields: String = ""

    @State
    var streamStatus: String = ""

    @State
    var streamCanMore: Bool = false

    /** Stream 视图：时间线 / 消费组。 */
    @State
    var streamView: String = "timeline"

    @State
    var streamGroupInput: String = ""

    @State
    var streamConsumerInput: String = "default"

    @State
    var streamGroupStatus: String = ""

    @State
    var streamGroups: ArrayList<ConsumerGroup> = ArrayList<ConsumerGroup>()

    @State
    var streamPending: ArrayList<PendingEntry> = ArrayList<PendingEntry>()

    @State
    var streamSelectedGroup: String = ""

    @State
    var pubChannel: String = ""

    @State
    var pubPayload: String = ""

    @State
    var pubReceipts: ArrayList<String> = ArrayList<String>()

    @State
    var serverLines: ArrayList<String> = ArrayList<String>()

    @State
    var serverTrend: String = ""

    /** 连接工作区子页签：`server` = 概览，`keys` = 键列表（对应参考版 connTab）。 */
    @State
    var connTab: String = "server"

    /** 子页签滑块的左边界与宽度（vp）：切页时先拉开再收缩到目标位。 */
    @State
    var tabPillX: Float64 = 0.0

    @State
    var tabPillW: Float64 = 64.0

    @State
    var srvVersion: String = ""

    @State
    var srvMode: String = ""

    @State
    var srvRole: String = ""

    @State
    var srvPort: String = ""

    @State
    var srvOs: String = ""

    @State
    var srvUptime: Int64 = -1

    @State
    var srvUsedMemory: Int64 = -1

    @State
    var srvMaxMemory: Int64 = -1

    @State
    var srvFragmentation: Float64 = -1.0

    @State
    var srvHits: Int64 = -1

    @State
    var srvMisses: Int64 = -1

    @State
    var srvHitRate: Float64 = -1.0

    @State
    var srvReplicas: Int64 = -1

    @State
    var srvRdbLastSave: Int64 = -1

    @State
    var srvRdbChanges: Int64 = -1

    @State
    var srvAofEnabled: Bool = false

    @State
    var srvDbSize: Int64 = -1

    @State
    var srvActiveDb: Int64 = 0

    @State
    var srvKeyspaces: ArrayList<KeyspaceStat> = ArrayList<KeyspaceStat>()

    @State
    var srvNodes: ArrayList<ClusterNodeView> = ArrayList<ClusterNodeView>()

    @State
    var srvMemRatios: ArrayList<Float64> = ArrayList<Float64>()

    @State
    var srvOpsRatios: ArrayList<Float64> = ArrayList<Float64>()

    @State
    var srvLoading: Bool = false

    @State
    var srvStatus: String = ""

    @State
    var themeMode: String = "system"

    /** 语言设置值（system | zh-Hans | zh-Hant | ja | ko | en）。 */
    @State
    var languageSetting: String = "system"

    /** 当前生效语言，用于设置卡「跟随系统」提示与切换触发。 */
    @State
    var effectiveLanguage: String = "zh-Hans"

    /** 语言版本 key：与主题版本一起参与整树重建。 */
    @State
    var langVersion: Int64 = 0

    @State
    var monoFont: String = "medium"

    @State
    var timeDisplay: String = "relative"

    @State
    var binaryDisplay: String = "hex"

    @State
    var dangerConfirm: String = "always"

    @State
    var refreshIntervalText: String = "0"

    @State
    var settingsStatus: String = ""

    /** 配置与凭据操作结果（导出/导入/清除），卡片内常驻可见。 */
    @State
    var configStatus: String = ""

    /** 设置页滚动位置：普通字段，仅用于主题重建后恢复，不触发重绘。 */
    private var settingsScrollPos: Float64 = 0.0

    @State
    var themeVersion: Int64 = 0

    /** 系统深浅色（@StorageProp 订阅 Environment 绑定），用于「跟随系统」。 */
    @StorageProp["colorMode"]
    @Watch[onSystemColorChange]
    let systemColorMode: ColorMode = ColorMode.Light

    /** 系统语言（宿主在启动与回到前台时读取并写入 AppStorage）。 */
    @StorageProp["systemLocale"]
    @Watch[onSystemLocaleChange]
    let systemLocale: String = ""

    /** 底部手势条高度（vp）：底部胶囊与列表用它让出手势区。 */
    private let insetBottom: Int64 = currentInsetBottom()

    /** 窄屏隐藏侧栏、改用底部导航胶囊。 */
    @State
    var phoneDock: Bool = true

    /** dock 边缘逆时针流动的高光：Canvas 上下文与 0~1 相位。 */
    private let dockFlowCtx: CanvasRenderingContext2D =
        CanvasRenderingContext2D(RenderingContextSettings(antialias: true))
    private var dockFlowPhase: Float64 = 0.0
    private var dockFlowLastMs: Int64 = 0

    /** 真光学放大镜：触点相对 dock 胶囊左上角的局部坐标（vp），可在可见区域内四向移动。 */
    @State
    var dockLensTouchX: Float64 = 0.0
    @State
    var dockLensTouchY: Float64 = 30.0
    @State
    var dockLensActive: Bool = false

    /** 胶囊屏幕几何缓存（vp）：ComponentUtils 给 px，换算后与 TouchObject.screenX/Y（vp）同口径。 */
    private var dockScreenX: Float64 = 0.0
    private var dockScreenY: Float64 = 0.0
    private var dockScreenW: Float64 = 0.0
    private var dockScreenH: Float64 = 60.0

    /** dock 是否被上滑手势隐藏；隐藏时内容铺满整屏。 */
    @State
    var dockHidden: Bool = false

    private var dockStartX: Float64 = 0.0
    private var dockStartY: Float64 = 0.0
    private var dockTracking: Bool = false

    /** 连接页「新建/编辑连接」弹窗是否打开（对应原版 CustomDialog）。 */
    @State
    var composingForm: Bool = false

    /** 连接表单「名称」字段；留空时按 主机:端口 生成。 */
    @State
    var connName: String = ""

    /** 正在编辑的连接下标；-1 表示新建。 */
    @State
    var connEditingIndex: Int64 = -1

    /** 弹窗内「测试连接」的运行/结果状态。 */
    @State
    var connTestRunning: Bool = false
    @State
    var connTestOk: Bool = false
    @State
    var connTestState: String = ""
    private var connTestSeq: Int64 = 0

    /** 文件夹弹窗是否打开。 */
    @State
    var folderDialogOpen: Bool = false

    /** 终端 `dbN>` 胶囊触发的切库下拉（也供顶栏库胶囊复用）。 */
    @State
    var dbPickerOpen: Bool = false

    /** 切库下拉的行：dbN / 当前标记 / 键数，与值一一对应。 */
    @State
    var dbOptionLabels: ArrayList<String> = ArrayList<String>()

    @State
    var dbOptionValues: ArrayList<Int64> = ArrayList<Int64>()

    /** 单栏底部滚轮选择器当前待选 db 下标。 */
    @State
    var dbPickerIndex: Int64 = 0

    /** 文件夹弹窗名称输入。 */
    @State
    var folderDialogName: String = ""

    /** 新建子分组的目标父；空串表示顶层。 */
    @State
    var folderDialogParent: String = ""

    /** 正在重命名的文件夹；空串表示新建。 */
    @State
    var folderEditingName: String = ""

    @State
    var diagLines: ArrayList<String> = ArrayList<String>()

    @State
    var diagStatus: String = ""

    @State
    var logRows: ArrayList<LogRow> = ArrayList<LogRow>()

    @State
    var logCount: Int64 = 0

    @State
    var logFileKb: String = "0.0"

    @State
    var logPersistOn: Bool = true

    private var logLoaded: Bool = false

    @State
    var logLimitText: String = "400"

    @State
    var feedbackLoading: Bool = false

    @State
    var feedbackError: String = ""

    @State
    var feedbackRows: ArrayList<IssueRow> = ArrayList<IssueRow>()

    /** Issue 列表来源：network / cache / none（仅 cache 时显示「缓存」标记）。 */
    @State
    var feedbackSource: String = "none"

    @State
    var alertText: String = ""

    private let conn: RedisConn = RedisConn()
    private let tasks: UiTaskRunner = UiTaskRunner()
    private let viewer: ValueViewer = ValueViewer()
    private let buildInfo = loadBuildInfo()
    private var shortcuts: ConsoleShortcuts = ConsoleShortcuts()
    private let pubsub: PubSubController = PubSubController()
    private let subscriptions: SubscriptionSet = SubscriptionSet()
    private var subLog: ArrayList<PubMessage> = ArrayList<PubMessage>()
    private var subKeys: ArrayList<String> = ArrayList<String>()
    private var subKinds: ArrayList<String> = ArrayList<String>()
    private var subNames: ArrayList<String> = ArrayList<String>()
    /** 当前连接对应的订阅持久化 key；空串表示未连接。 */
    private var subscriptionKey: String = ""
    /** 连接切换后订阅集合已重载，等 UI 线程排空时再刷新列表。 */
    private var pendingSubReset: Bool = false
    /** 与 subMessages 同下标的完整消息内容/元信息，供详情浮层使用。 */
    private var subMessageTitles: ArrayList<String> = ArrayList<String>()
    private var subMessageMetas: ArrayList<String> = ArrayList<String>()
    private var subMessageBodies: ArrayList<String> = ArrayList<String>()
    /** PubSubPane 当前频道视图（subs/messages/published），用于未读判定。 */
    private var subChannelView: String = "subs"
    private var pendingSubStatus: String = ""
    private var streamRaw: ArrayList<StreamEntry> = ArrayList<StreamEntry>()
    private var streamLastId: String = ""
    private var streamNames: ArrayList<String> = ArrayList<String>()
    private var pendingStreamStats: Array<StreamKeyStat> = Array<StreamKeyStat>()
    private var pendingStreamGroupCount: Int64 = 0
    private var pendingStreamEntries: Array<StreamEntry> = Array<StreamEntry>()
    private var pendingStreamMore: Bool = false
    private var pendingStreamStatus: String = ""
    private var pendingDeletedKey: String = ""
    private var pendingGroupAction: String = ""
    private var pendingGroupTarget: String = ""
    private var pendingGroupConsumer: String = ""
    private var pendingGroupErr: String = ""
    private var pendingGroupCount: Int64 = 0
    private var pendingReadNew: Bool = false
    private var pendingGroupsOut: ArrayList<ConsumerGroup> = ArrayList<ConsumerGroup>()
    private var pendingPendingOut: ArrayList<PendingEntry> = ArrayList<PendingEntry>()
    private var pendingReadOut: Array<StreamEntry> = Array<StreamEntry>()
    private var followPendingAfterGroups: String = ""
    private var pendingPublishChannel: String = ""
    private var pendingPublishPayload: String = ""
    private var publishLog: ArrayList<PublishReceipt> = ArrayList<PublishReceipt>()
    private let serverTrendModel: ServerTrend = ServerTrend(24)
    private var pendingSnapshot: ?ServerSnapshot = None
    private var pendingClusterNodes: Array<ClusterNodeView> = Array<ClusterNodeView>()
    private var settingsDoc: SettingsDocument = SettingsDocument()
    /** 自动刷新间隔（来自设置中心 refresh.interval）；值页与概览共用。 */
    @State
    var refreshSeconds: Int64 = 0
    /** 值页倒计时剩余秒数；暂停时冻结在剩余值上。 */
    @State
    var refreshLeft: Int64 = 0
    @State
    var refreshPaused: Bool = false
    private var lastRefreshMs: Int64 = 0
    /** 值页自动刷新的 1 秒节拍基准（毫秒）。 */
    private var lastValueTickMs: Int64 = 0
    /** 编辑/查看浮层打开时暂停自动刷新，避免刷新把草稿顶掉。 */
    private var valueOverlayOpen: Bool = false
    /** 真正持有草稿的浮层（编辑/查看）：仅这类浮层暂停值页自动刷新，刷新菜单本身不暂停。 */
    private var valueDraftOpen: Bool = false
    /** 自动刷新静默标记：为真时不清空正文，且内容签名未变则跳过重渲染。 */
    private var previewSilent: Bool = false
    /** 当前值内容签名，用于判断自动刷新读回数据是否变化。 */
    private var valueSignature: String = ""
    private var pendingSignature: String = ""
    /** 每次倒计时归零递增，驱动刷新胶囊箭头转一圈。 */
    @State
    var refreshSpinAt: Int64 = 0
    private var pendingDiagLines: ArrayList<String> = ArrayList<String>()
    private var pendingDiagTitle: String = tr("diag.title.selfCheck")
    private let logBuffer: LogBuffer = LogBuffer()
    private var feedbackAll: ArrayList<IssueItem> = ArrayList<IssueItem>()
    private var pendingFeedbackItems: ArrayList<IssueItem> = ArrayList<IssueItem>()
    private var pendingFeedbackError: String = ""
    private var pendingFeedbackSource: String = "none"
    private let keyModel: KeyListModel = KeyListModel()
    private var expandedPaths: Array<String> = Array<String>()
    /** 展开路径的 @State 镜像：@Prop 参数只支持成员表达式，写 expandedList() 只在首帧求值。 */
    @State
    var expandedKeys: ArrayList<String> = ArrayList<String>()

    // 后台 SCAN 结果暂存（工作线程写、vsync 排空后在 UI 线程读取）。
    private var pendingKind: String = ""
    private var pendingExact: String = ""
    private var pendingCursor: String = ""
    private var pendingKeys: ArrayList<String> = ArrayList<String>()
    private var pendingKeyTypes: ArrayList<String> = ArrayList<String>()
    private var pendingScanError: String = ""
    private var pendingPreviewType: String = ""
    private var pendingPreviewSize: String = ""
    private var pendingPreviewBody: String = ""
    private var pendingState: ?FormatState = None
    private var pendingRawType: String = ""
    private var pendingTtl: String = ""
    private var pendingEncoding: String = ""
    private var pendingStructured: Bool = false
    private var pendingColumns: ArrayList<String> = ArrayList<String>()
    private var pendingRows: ArrayList<ArrayList<String>> = ArrayList<ArrayList<String>>()
    private var pendingRowIds: ArrayList<String> = ArrayList<String>()
    private var pendingValueText: String = ""
    private var pendingValueNote: String = ""
    private var pendingValueTotal: Int64 = -1
    private var pendingValueHasMore: Bool = false
    private var pendingValueTypeId: String = ""
    private var pendingConsole: ?ConsoleExecution = None
    private var pendingConsoleLine: String = ""
    /** 危险命令二次确认：记住上一次待确认的原文，再执行一次才真正下发。 */
    private var pendingDangerCommand: String = ""
    private var reconnectInFlight: Bool = false
    /** 用户建连代际：新点击建连会作废在途的自动重连，避免旧结果覆盖新连接。 */
    private var connAttemptSeq: Int64 = 0
    private var autoReconnectAttempt: Int64 = 0

    private func applyProfile(profile: ConnProfile): Unit {
        this.host = profile.host
        this.port = profile.port.toString()
        this.dbText = profile.db.toString()
        if (profile.topology.size > 0) {
            this.connMode = profile.topology
        }
        this.tlsEnabled = profile.tlsEnabled
        this.tlsCa = profile.caPem
        if (profile.masterName.size > 0) {
            this.masterName = profile.masterName
        }
        if (profile.password.size > 0) {
            this.password = profile.password
        } else {
            this.password = loadCredential(credentialRef(profile))
        }
    }

    private func updateTlsCa(value: String): Unit {
        if (value == this.tlsCa) {
            return
        }
        this.resetConnTest()
        this.tlsCa = value
        if (value.trimAscii().size == 0) {
            this.caStatus = ""
            return
        }
        let info = inspectCertificatePem(value)
        if (info.ok) {
            this.caStatus = tf("conn.ca.recognized", [info.certCount.toString(), info.derBytes.toString(), info.sha256[0..16]])
            this.caOk = true
        } else {
            this.caStatus = tf("conn.ca.invalid", [info.error])
            this.caOk = false
        }
    }

    private func pickCaFile(): Unit {
        this.caStatus = tr("conn.ca.picking")
        this.caOk = false
        pickCertificateFile(
            { text => this.updateTlsCa(text) },
            { message => this.caStatus = message }
        )
    }

    private func doConnect(): Unit {
        let port = parsePortText(this.port)
        if (port == 0) {
            this.setConnState(KIND_CONN_INVALID_PORT, "")
            this.detailText = ""
            return
        }
        let profile = ConnProfile(this.resolvedConnName(), this.host.trimAscii(), port, parseCount(this.dbText), this.password,
            topology: this.connMode, tlsEnabled: this.tlsEnabled, masterName: this.masterName, caPem: this.tlsCa)
        if (this.tlsEnabled && this.tlsCa.trimAscii().size > 0) {
            let info = inspectCertificatePem(this.tlsCa)
            if (!info.ok) {
                this.caStatus = tf("conn.ca.invalid", [info.error])
            this.caOk = false
                this.setConnState(KIND_CONN_FAILED, tr("conn.state.failedCert"))
                this.detailText = info.error
                return
            }
        }
        this.setConnState(KIND_CONN_CONNECTING, "")
        this.detailText = ""
        this.connAttemptSeq += 1
        let attemptSeq = this.connAttemptSeq
        this.conn.lostConnection = false
        this.reconnectInFlight = false
        // 连接 + INFO + DBSIZE 放到后台线程，UI 线程只负责提交与展示。
        this.submitTask("conn:open", { =>
            if (attemptSeq != this.connAttemptSeq) {
                return "CANCELLED"
            }
            let failure = this.conn.connect(profile, this.connMode, this.masterName, this.tlsEnabled, this.tlsVerifyName, this.tlsCa)
            if (failure.size > 0) {
                return "ERR|" + failure
            }
            this.conn.setReadOnly(this.readOnly)
            saveCredential(credentialRef(profile), profile.password)
            this.openSubscriptions(profile)
            let summary = this.conn.serverSummary()
            let keys = this.conn.dbsize()
            return "OK|" + profile.label() + "|" + summary + "|" + keys.toString()
        })
    }

    /** 后台任务结果回主线程后的应用（由 vsync 滴答驱动）。 */
    private func drainTasks(): Unit {
        // 聚焦期间按帧读取键盘高度：窗口回调写不进 @State，只能靠这里搬到 UI 线程。
        if (this.keyboardPollFrames > 0) {
            let inset = currentKeyboardInset()
            // 键盘高度尚未就绪时不要用 0 覆盖聚焦时的占位高度，否则输入条会沉到键盘后面。
            let lifted = if (inset > 0) { inset + 24 } else { 0 }
            if (lifted > 0 && this.keyboardInset != lifted) {
                this.keyboardInset = lifted
                this.refreshShellInsets()
            }
            this.keyboardPollFrames -= 1
        }
        this.tasks.drain({ token, value =>
            if (token.scope == "conn:open") {
                if (value != "CANCELLED") {
                    this.applyConnResult(value)
                }
            } else if (token.scope == "keys:scan:first") {
                this.applyScanFirst()
            } else if (token.scope == "keys:scan:more") {
                this.applyScanMore()
            } else if (token.scope == "keys:preview") {
                this.applyPreview()
            } else if (token.scope == "keys:preview:loadall") {
                this.applyPreview()
            } else if (token.scope == "keys:delete") {
                this.applyDeleteKey(value)
            } else if (token.scope == "keys:deletePrefix") {
                this.applyDeletePrefix(value)
            } else if (token.scope == "keys:preview:save") {
                if (value == "OK") {
                    this.previewNote = tf("ui.note.written", [this.selectedKey])
                    this.selectKey(this.selectedKey)
                } else {
                    this.previewNote = value
                }
            } else if (token.scope == "keys:value:write") {
                if (value.size == 0) {
                    this.selectKey(this.selectedKey)
                    this.previewNote = tr("ui.note.savedRefreshed")
                    this.notify(tr("ui.notify.saved"))
                } else {
                    this.previewNote = tf("ui.note.writeFailed", [value])
                    this.notify(tr("ui.notify.writeFailed"))
                }
            } else if (token.scope == "console:run") {
                this.applyConsoleRun()
            } else if (token.scope == "stream:keys") {
                this.applyStreamKeys()
            } else if (token.scope == "stream:entries") {
                this.applyStreamEntries()
            } else if (token.scope == "stream:xadd") {
                this.applyStreamXadd()
            } else if (token.scope == "stream:groups") {
                this.applyGroupReply()
            } else if (token.scope == "pubsub:publish") {
                this.applyPublish(value)
            } else if (token.scope == "server:info") {
                this.applyServerInfo(value)
            } else if (token.scope == "diag:run") {
                this.applySelfCheck()
            } else if (token.scope == "diag:probe") {
                this.applySelfCheck()
            } else if (token.scope == "diag:data") {
                this.applySelfCheck()
            } else if (token.scope == "diag:format") {
                this.applySelfCheck()
            } else if (token.scope == "diag:subscribe") {
                this.applySelfCheck()
            } else if (token.scope == "feedback:load") {
                this.applyFeedback()
            } else if (token.scope == "conn:auto") {
                this.reconnectInFlight = false
                if (value == "CANCELLED") {
                    ()
                } else if (this.autoReconnectAttempt != this.connAttemptSeq) {
                    ()
                } else if (value.startsWith("OK|")) {
                    this.applyReconnectResult(value)
                } else {
                    this.setConnState(KIND_CONN_RECONNECT_FAILED, "")
                }
            } else if (token.scope.startsWith("conn:test")) {
                if (token.scope == "conn:test:" + this.connTestSeq.toString()) {
                    this.applyConnTestResult(value)
                }
            }
        })
        this.drainSubscriptions()
        this.maybeRefreshServer()
        this.tickValueAutoRefresh()
        if (this.conn.lostConnection) {
            this.conn.lostConnection = false
            this.conn.connected = false
            this.connAlive = false
            this.setConnState(KIND_CONN_RECONNECTING, "")
            this.detailText = ""
            this.autoReconnect()
        }
        // 边缘高光按墙钟时间推进（与屏幕刷新率解耦，恒定约 14 秒一圈、30fps 提交）
        if (this.dockFlowActive()) {
            let nowMs = DateTime.now().toUnixTimeStamp().toNanoseconds() / 1000000
            if (this.dockFlowLastMs == 0) {
                this.dockFlowLastMs = nowMs
            }
            let elapsed = nowMs - this.dockFlowLastMs
            if (elapsed >= 33) {
                this.dockFlowLastMs = nowMs
                let dt = if (elapsed > 100) { 100 } else { elapsed }
                this.dockFlowPhase = this.dockFlowPhase + Float64(dt) / 14000.0
                if (this.dockFlowPhase >= 1.0) {
                    this.dockFlowPhase -= 1.0
                }
                this.paintDockFlow()
                this.paintLensFlow()
            }
        } else {
            this.dockFlowLastMs = 0
        }
        if (!this.tasks.isBusy() && this.subscriptions.size() == 0 && this.refreshSeconds == 0 &&
            this.keyboardPollFrames == 0 && !this.showingOverview() && !this.dockFlowActive()) {
            this.stopTick()
        }
    }

    /** 断线后自动重连一次（退避 1.5s）；用当前表单 + 拓扑 + TLS 重建会话。 */
    private func autoReconnect(): Unit {
        if (this.reconnectInFlight) {
            return
        }
        let port = parsePortText(this.port)
        if (port == 0) {
            this.setConnState(KIND_CONN_DISCONNECTED_IDLE, "")
            return
        }
        this.reconnectInFlight = true
        let attemptSeq = this.connAttemptSeq
        this.autoReconnectAttempt = attemptSeq
        let profile = ConnProfile("", this.host.trimAscii(), port, parseCount(this.dbText), this.password)
        let mode = this.connMode
        let master = this.masterName
        let tlsEn = this.tlsEnabled
        let verifyName = this.tlsVerifyName
        let ca = this.tlsCa
        this.submitTask("conn:auto", { =>
            sleep(Duration.millisecond * 1500)
            if (attemptSeq != this.connAttemptSeq) {
                return "CANCELLED"
            }
            let failure = this.conn.connect(profile, mode, master, tlsEn, verifyName, ca)
            if (failure.size > 0) {
                return "ERR|" + failure
            }
            return "OK|" + profile.label() + "|" + this.conn.serverSummary() + "|" + this.conn.dbsize().toString()
        })
    }

    private func writeFormToProfile(target: ConnProfile, withName: Bool): Unit {
        if (withName) {
            target.name = this.connName.trimAscii()
        }
        target.host = this.host.trimAscii()
        target.port = parsePortText(this.port)
        target.db = parseCount(this.dbText)
        target.password = this.password
        target.topology = this.connMode
        target.tlsEnabled = this.tlsEnabled
        target.masterName = this.masterName
        target.caPem = this.tlsCa
        if (this.password.size > 0) {
            target.credentialPending = false
        }
    }

    private func applyConnResult(value: String) {
        if (value.startsWith("ERR|")) {
            this.connEditingIndex = -1
            this.connectingIndex = -1
            this.connAlive = false
            this.setConnState(KIND_CONN_FAILED, value[4..])
            this.detailText = value[4..]
            this.logEvent("E", "conn", this.stateText)
            return
        }
        let parts = value.split("|")
        if (parts.size < 4) {
            this.connEditingIndex = -1
            this.connectingIndex = -1
            this.connAlive = false
            this.setConnState(KIND_CONN_FAILED, tr("conn.state.failedAnomaly"))
            return
        }
        this.connAlive = true
        this.setConnState(KIND_CONN_CONNECTED, parts[1])
        this.detailText = "${parts[2]} · keys=${parts[3]}"
        this.composingForm = false
        // 切连时旧会话关闭可能残留 lostConnection，成功建连后清掉避免误触发自动重连。
        this.conn.lostConnection = false
        let editingIndex = this.connEditingIndex
        this.connEditingIndex = -1
        var updatedIndex: Int64 = -1
        if (this.connectingIndex >= 0 && this.connectingIndex < this.profiles.size) {
            // 从列表建连：就地更新该档案（保留名称、分组与位置），不按地址 upsert。
            let idx = this.connectingIndex
            let target = this.profiles[idx]
            this.writeFormToProfile(target, false)
            this.activeProfileIndex = idx
            this.connectingIndex = -1
            updatedIndex = idx
        } else if (editingIndex >= 0 && editingIndex < this.profiles.size) {
            // 编辑连接：就地更新原档案，保留分组归属与排序位置。
            let target = this.profiles[editingIndex]
            this.writeFormToProfile(target, true)
            this.activeProfileIndex = editingIndex
            this.connectingIndex = -1
            updatedIndex = editingIndex
        } else {
            let profile = ConnProfile(this.connName, this.host.trimAscii(), parsePortText(this.port), parseCount(this.dbText),
                this.password, topology: this.connMode, tlsEnabled: this.tlsEnabled, masterName: this.masterName,
                caPem: this.tlsCa)
            this.profiles = upsertProfile(this.profiles, profile)
            this.syncActiveProfileIndex()
            updatedIndex = this.activeProfileIndex
        }
        if (updatedIndex >= 0 && updatedIndex < this.profiles.size) {
            let target = this.profiles[updatedIndex]
            if (target.tlsEnabled && target.caPem.trimAscii().size == 0 && this.conn.lastFetchedCaPem.size > 0) {
                target.caPem = this.conn.lastFetchedCaPem
                this.applyFetchedCaPem(this.conn.lastFetchedCaPem)
            }
        }
        saveProfiles(this.profiles)
        this.refreshProfileLabels()
        this.loadServerInfo()
        this.lastRefreshMs = DateTime.now().toUnixTimeStamp().toNanoseconds() / 1000000
        this.ensureTick()
        // 参考版 selectConnection 建连后立刻 scanKeys(true)，键页不会停在空态。
        this.scanFirst()
        this.logEvent("I", "conn", this.stateText)
    }

    /** 自动重连结果：只恢复会话状态并回写活动档案，不新建/upsert 档案（避免分组被空 group 覆盖）。 */
    private func applyReconnectResult(value: String) {
        let parts = value.split("|")
        if (parts.size < 4) {
            this.setConnState(KIND_CONN_RECONNECT_FAILED, "")
            return
        }
        this.connAlive = true
        this.conn.lostConnection = false
        this.setConnState(KIND_CONN_CONNECTED, parts[1])
        this.detailText = "${parts[2]} · keys=${parts[3]}"
        if (this.activeProfileIndex >= 0 && this.activeProfileIndex < this.profiles.size) {
            let target = this.profiles[this.activeProfileIndex]
            this.writeFormToProfile(target, false)
            if (target.tlsEnabled && target.caPem.trimAscii().size == 0 && this.conn.lastFetchedCaPem.size > 0) {
                target.caPem = this.conn.lastFetchedCaPem
                this.applyFetchedCaPem(this.conn.lastFetchedCaPem)
            }
            saveProfiles(this.profiles)
            this.refreshProfileLabels()
        }
        this.loadServerInfo()
        this.lastRefreshMs = DateTime.now().toUnixTimeStamp().toNanoseconds() / 1000000
        this.ensureTick()
        this.scanFirst()
        this.logEvent("I", "conn", this.stateText)
    }

    private func doDisconnect(): Unit {
        if (!this.conn.connected) {
            this.setConnState(KIND_CONN_DISCONNECTED, "")
            this.detailText = ""
            return
        }
        this.conn.close()
        this.pubsub.close()
        this.connAlive = false
        this.activeProfileIndex = -1
        this.connectingIndex = -1
        this.setConnState(KIND_CONN_DISCONNECTED, "")
        this.detailText = ""
        this.serverLines = ArrayList<String>()
        this.serverTrend = ""
        this.serverTrendModel.clear()
        this.logEvent("I", "conn", "已断开连接") // i18n-ignore: log
    }

    private func doSelectDb(db: Int64): Unit {
        if (db < 0) {
            this.setConnState(KIND_CONN_INVALID_DB, "")
            return
        }
        let prevDb = parseCount(this.dbText)
        this.dbText = db.toString()
        if (!this.conn.connected) {
            this.setConnState(KIND_CONN_DISCONNECTED, "")
            return
        }
        if (prevDb == db) {
            return
        }
        let host = this.host.trimAscii()
        let port = parsePortText(this.port)
        let profile = ConnProfile("", host, port, db, this.password)
        let failure = this.conn.connect(profile, this.connMode, this.masterName, this.tlsEnabled, this.tlsVerifyName, this.tlsCa)
        if (failure.size > 0) {
            this.dbText = prevDb.toString()
            let prevProfile = ConnProfile("", host, port, prevDb, this.password)
            let restored = this.conn.connect(prevProfile, this.connMode, this.masterName,
                this.tlsEnabled, this.tlsVerifyName, this.tlsCa)
            this.connAlive = restored.size == 0
            if (this.connAlive) {
                this.conn.setReadOnly(this.readOnly)
            }
            this.setConnState(KIND_CONN_SWITCH_FAILED, failure)
            return
        }
        saveCredential(credentialRef(profile), profile.password)
        this.conn.setReadOnly(this.readOnly)
        this.connAlive = true
        this.setConnState(KIND_CONN_CONNECTED, profile.label())
        this.detailText = "${this.conn.serverSummary()} · keys=${this.conn.dbsize()}"
        this.loadServerInfo()
        this.scanFirst()
    }

    private func loadAndConnect(profile: ConnProfile): Unit {
        this.applyProfile(profile)
        this.connName = profile.name
        this.composingForm = false
        this.doConnect()
    }

    private func scanFirst(): Unit {
        this.stressActive = false
        this.stressRows = Array<KeyRow>()
        if (!this.conn.connected) {
            this.setConnState(KIND_CONN_DISCONNECTED, "")
            this.scanError = tr("key.error.notConnected")
            return
        }
        this.scanLoading = true
        this.scanError = ""
        let pattern = scanMatch(this.scanPattern.trimAscii())
        this.submitTask("keys:scan:first", { =>
            let page = scanKeysLoop(this.conn, pattern, "0", 200, 1000)
            this.pendingKind = "page"
            this.pendingCursor = page.cursor
            this.pendingKeys = page.keys
            this.pendingScanError = page.error
            this.pendingKeyTypes = fetchKeyTypes(this.conn, page.keys)
            return "OK"
        })
    }

    private func scanMore(): Unit {
        if (this.stressActive) {
            this.loadStressPage()
            return
        }
        if (!this.conn.connected) {
            this.setConnState(KIND_CONN_DISCONNECTED, "")
            this.scanError = tr("key.error.notConnected")
            return
        }
        if (this.scanCursor == "0") {
            return
        }
        this.scanLoading = true
        let cursor = this.scanCursor
        let pattern = scanMatch(this.scanPattern.trimAscii())
        this.submitTask("keys:scan:more", { =>
            let page = scanKeysLoop(this.conn, pattern, cursor, 200, 1000)
            this.pendingKind = "more"
            this.pendingCursor = page.cursor
            this.pendingKeys = page.keys
            this.pendingScanError = page.error
            this.pendingKeyTypes = fetchKeyTypes(this.conn, page.keys)
            return "OK"
        })
    }

    private func applyScanFirst(): Unit {
        this.scanLoading = false
        this.scanError = this.pendingScanError
        this.keyModel.reset()
        this.keyModel.append(toKeyRows(this.pendingKeys, this.pendingKeyTypes), this.pendingCursor, this.pendingCursor == "0")
        this.scanCursor = this.pendingCursor
        this.hasMoreKeys = this.pendingCursor != "0"
        this.rebuildKeyViews()

        this.selectedKey = ""
        this.previewType = ""
        this.previewSize = ""
        this.previewBody = ""
    }

    private func applyScanMore(): Unit {
        this.scanLoading = false
        if (this.pendingScanError.size > 0) {
            this.scanError = this.pendingScanError
            return
        }
        this.keyModel.append(toKeyRows(this.pendingKeys, this.pendingKeyTypes), this.pendingCursor, this.pendingCursor == "0")
        this.scanCursor = this.pendingCursor
        this.hasMoreKeys = this.pendingCursor != "0"
        this.rebuildKeyViews()
    }

    /** 重新计算列表 / 树两种视图：先按当前输入本地过滤，再按展开集合摊平目录树。 */
    private func rebuildKeyViews(): Unit {
        let rows = this.currentKeyRows()
        let flat = ArrayList<String>()
        let types = ArrayList<String>()
        for (row in rows) {
            flat.add(row.key)
            types.add(row.typeId)
        }
        this.keys = flat
        this.keyTypes = types
        this.treeItems = treeItemList(flattenIndex(buildKeyIndex(rows), this.expandedPaths))
    }

    private func treeItemList(rows: Array<KeyTreeRow>): ArrayList<KeyTreeRow> {
        let out = ArrayList<KeyTreeRow>()
        for (row in rows) {
            out.add(row)
        }
        return out
    }

    private func stressLoadedRows(): Array<KeyRow> {
        let out = ArrayList<KeyRow>()
        var i: Int64 = 0
        while (i < this.stressOffset && i < this.stressRows.size) {
            out.add(this.stressRows[i])
            i += 1
        }
        return out.toArray()
    }

    private func currentKeyRows(): Array<KeyRow> {
        let needle = this.scanPattern.trimAscii()
        if (this.stressActive) {
            let loaded = this.stressLoadedRows()
            if (hasWildcard(needle)) {
                return loaded
            }
            let matched = ArrayList<KeyRow>()
            for (row in loaded) {
                if (row.key.contains(needle)) {
                    matched.add(row)
                }
            }
            return matched.toArray()
        }
        let filtered = if (hasWildcard(needle)) { this.keyModel.filteredBy("") } else { this.keyModel.filteredBy(needle) }
        return filtered.all()
    }

    private func toggleKeyPath(path: String): Unit {
        // 开合连同箭头旋转、图标换形、行底色一起过渡，不做硬切。
        getUIContext().animateTo(AnimateParam(duration: 200, curve: Curve.EaseInOut), { =>
            this.expandedPaths = accordionToggle(this.expandedPaths, path)
            this.expandedKeys = this.expandedList()
            this.treeItems = treeItemList(flattenIndex(buildKeyIndex(this.currentKeyRows()), this.expandedPaths))
        })
    }

    private func toggleKeyMode(): Unit {
        this.keyMode = if (this.keyMode == "tree") { "list" } else { "tree" }
        if (this.keyMode == "tree") {
            this.treeItems = treeItemList(flattenIndex(buildKeyIndex(this.currentKeyRows()), this.expandedPaths))
        }
    }

    private func reloadHistory(): Unit {
        let stored = this.settingsValue(KEY_CONSOLE_HISTORY)
        if (stored.size > 0) {
            this.history = decodeHistory(stored)
            return
        }
        var legacy = ArrayList<String>()
        match (appContext) {
            case Some(ctx) => legacy = loadLegacyHistory(ctx)
            case None => ()
        }
        this.history = legacy
        if (legacy.size > 0) {
            // 老版本历史只读迁移一次：迁移后 settings.v1 就是唯一来源。
            this.persistSetting(KEY_CONSOLE_HISTORY, encodeHistory(legacy))
        }
    }

    private func reloadShortcuts(): Unit {
        let stored = this.settingsValue(KEY_CONSOLE_SHORTCUTS)
        if (stored.size > 0) {
            this.shortcuts = ConsoleShortcuts.fromJson(stored)
        } else {
            this.shortcuts = loadShortcutStats()
            if (this.shortcuts.top(1).size > 0) {
                this.persistSetting(KEY_CONSOLE_SHORTCUTS, this.shortcuts.toJson())
            }
        }
        this.shortcutHints = arrayToList(this.shortcuts.top(5))
    }

    /** 写入一条设置并落盘，不打扰设置页状态文案。 */
    private func persistSetting(key: String, value: String): Unit {
        let outcome = validateSetting(this.settingsDoc, key, value, "", ArrayList<SettingValue>())
        if (!outcome.ok) {
            return
        }
        applySettingUpdate(this.settingsDoc, key, value, "", ArrayList<SettingValue>())
        this.saveSettings()
    }

    private func refreshSuggestions(value: String): Unit {
        this.suggestions = arrayToList(completeInput(value, REDIS_COMMANDS, this.keys.toArray()))
    }

    private func applySuggestion(candidate: String): Unit {
        this.cmdText = replaceLastToken(this.cmdText, candidate)
        this.refreshSuggestions(this.cmdText)
    }

    private func recordCommand(line: String): Unit {
        this.shortcuts.record(line, DateTime.now().toUnixTimeStamp().toNanoseconds() / 1000000)
        this.persistSetting(KEY_CONSOLE_SHORTCUTS, this.shortcuts.toJson())
        this.shortcutHints = arrayToList(this.shortcuts.top(5))
    }

    func timeText(): String {
        let seconds = (DateTime.now().toUnixTimeStamp().toSeconds() + 8 * 3600) % 86400
        let h = seconds / 3600
        let m = (seconds % 3600) / 60
        let s = seconds % 60
        return pad2(h) + ":" + pad2(m) + ":" + pad2(s)
    }

    func pad2(value: Int64): String {
        return if (value < 10) { "0" + value.toString() } else { value.toString() }
    }

    private func loadServerInfo(): Unit {
        if (!this.conn.connected) {
            this.srvStatus = tr("overview.statusNotConnected")
            return
        }
        this.srvLoading = true
        this.submitTask("server:info", { =>
            let info = this.conn.run("INFO", ArrayList<String>())
            if (info.startsWith("ERR")) {
                return "ERR|" + info
            }
            this.pendingSnapshot = Some(parseInfo(info))
            this.pendingClusterNodes = Array<ClusterNodeView>()
            if (this.connMode == "cluster") {
                let nodeArgs = ArrayList<String>()
                nodeArgs.add("NODES")
                let nodesText = this.conn.run("CLUSTER", nodeArgs)
                if (!nodesText.startsWith("ERR")) {
                    this.pendingClusterNodes = parseClusterNodes(nodesText)
                }
            }
            return "OK"
        })
    }

    private func applyServerInfo(value: String): Unit {
        this.srvLoading = false
        if (value.startsWith("ERR|")) {
            this.srvStatus = tf("overview.errInfo", [value[4..]])
            this.srvDbSize = -1
            this.srvNodes = ArrayList<ClusterNodeView>()
            return
        }
        this.srvStatus = ""
        match (this.pendingSnapshot) {
            case Some(snapshot) =>
                let lines = ArrayList<String>()
                let version = if (snapshot.version.size > 0) { snapshot.version } else { "unknown" }
                lines.add("Redis ${version} · ${snapshot.mode} · ${snapshot.role}")
                lines.add(tf("overview.lineUptime", [snapshot.uptimeSeconds.toString(), snapshot.connectedClients.toString(), snapshot.replicas.toString()]))
                lines.add(tf("overview.lineMemory", [formatBytes(snapshot.usedMemory), formatBytes(snapshot.maxMemory), fmtRatio(snapshot.memFragmentation)]))
                lines.add(tf("overview.lineHitRate", [fmtPercent(snapshot.hitRate), snapshot.hits.toString(), snapshot.misses.toString()]))
                lines.add(tf("overview.lineKeyspaces", [visibleKeyspaces(snapshot.keyspaces.toArray()).size.toString()]))
                if (this.pendingClusterNodes.size > 0) {
                    var masters: Int64 = 0
                    for (node in this.pendingClusterNodes) {
                        if (node.role == "master") {
                            masters = masters + 1
                        }
                    }
                    lines.add(tf("overview.lineCluster", [this.pendingClusterNodes.size.toString(), masters.toString()]))
                }
                this.serverLines = lines
                // ---- 结构化快照，供概览面板渲染 ----
                this.srvVersion = snapshot.version
                this.srvMode = snapshot.mode
                this.srvRole = snapshot.role
                this.srvPort = snapshot.port
                this.srvOs = snapshot.os
                if (this.activeProfileIndex >= 0 && this.activeProfileIndex < this.profiles.size) {
                    let cacheKey = this.profiles[this.activeProfileIndex].label()
                    this.infoCache[cacheKey] = snapshot.version + "\u{1}" + snapshot.os
                }
                this.srvUptime = snapshot.uptimeSeconds
                this.srvUsedMemory = snapshot.usedMemory
                this.srvMaxMemory = snapshot.maxMemory
                this.srvFragmentation = snapshot.memFragmentation
                this.srvHits = snapshot.hits
                this.srvMisses = snapshot.misses
                this.srvHitRate = snapshot.hitRate
                this.srvReplicas = snapshot.replicas
                this.srvRdbLastSave = snapshot.rdbLastSave
                this.srvRdbChanges = snapshot.rdbChanges
                this.srvAofEnabled = snapshot.aofEnabled
                this.srvKeyspaces = snapshot.keyspaces
                this.srvActiveDb = parseCount(this.dbText)
                this.srvDbSize = this.conn.dbsize()
                this.srvNodes = ArrayList<ClusterNodeView>()
                for (node in this.pendingClusterNodes) {
                    this.srvNodes.add(node)
                }
                let ops = numericInt(snapshot.value("Stats", "instantaneous_ops_per_sec"))
                this.serverTrendModel.push(TrendSample(snapshot.usedMemory, ops, DateTime.now().toUnixTimeStamp().toSeconds()))
                this.serverTrend = this.buildTrendText()
                let memRatios = ArrayList<Float64>()
                let opsRatios = ArrayList<Float64>()
                var i: Int64 = 0
                while (i < this.serverTrendModel.size()) {
                    memRatios.add(this.serverTrendModel.ratioAt(i, "memory"))
                    opsRatios.add(this.serverTrendModel.ratioAt(i, "ops"))
                    i += 1
                }
                this.srvMemRatios = memRatios
                this.srvOpsRatios = opsRatios
                // 概览快照同时决定切库下拉里的键数，重建一次避免列表停在旧计数。
                this.rebuildDbEntries()
            case None => ()
        }
    }

    private func buildTrendText(): String {
        let levels = "▁▂▃▄▅▆▇█"
        let runes = levels.toRuneArray()
        var out = tr("overview.trendPrefix")
        var i: Int64 = 0
        while (i < this.serverTrendModel.size()) {
            let ratio = this.serverTrendModel.ratioAt(i, "memory")
            var index = Int64(ratio * 8.0)
            if (index > 7) {
                index = 7
            }
            if (index < 0) {
                index = 0
            }
            out = out + runes[index].toString()
            i += 1
        }
        return out + "  " + tf("overview.trendSamples", [this.serverTrendModel.size().toString()])
    }

    /** TTL 命令回包转文案：-1 永久、-2 不存在、其余按秒。 */
    private func keyTtlText(ttl: String): String {
        if (ttl == "-1") {
            return tr("value.ttl.permanent")
        }
        if (ttl == "-2") {
            return tr("value.ttl.expired")
        }
        if (ttl.size == 0 || ttl.startsWith("ERR")) {
            return "—"
        }
        return tf("value.ttl.remaining", [ttl])
    }

    private func fmtPercent(value: Float64): String {
        if (value < 0.0) {
            return "—"
        }
        return (Int64(value * 100.0 + 0.5)).toString() + "%"
    }

    private func fmtRatio(value: Float64): String {
        if (value < 0.0) {
            return "—"
        }
        let scaled = Int64(value * 100.0 + 0.5)
        return (scaled / 100).toString() + "." + pad2(scaled % 100)
    }

    private func loadSettings(): Unit {
        let raw = readPreference("redis_easy_settings", "settings.v1")
        let parsed = parseSettingsDocument(raw)
        this.settingsDoc = parsed.doc
        this.syncSettingsState()
        this.settingsStatus = if (parsed.damaged) { tr("settings.status.damaged") } else { "" }
    }

    private func settingsValue(key: String): String {
        return resolveSettingValue(this.settingsDoc, key, "", ArrayList<SettingValue>())
    }

    public func aboutToAppear(): Unit {
        AppStorage.setOrCreate<String>("navKey", this.nav)
        this.setSubUnread(0)
        this.navPillY = this.navSlotY(this.navIndex())
        this.navPillH = this.navItemHeight()
        // 跟随系统主题：把系统深浅色绑定进 AppStorage，再由 @StorageProp 驱动重绘。
        Environment.envProp<ColorMode>("colorMode", ColorMode.Light)
        this.applyEffectiveLanguage()
        applyFontScale(this.settingsValue(KEY_MONO_FONT))
        this.refreshTheme()
        // 窄屏 dock 常驻：启动滴答驱动边缘流动高光
        if (this.dockFlowActive()) {
            this.ensureTick()
        }
    }

    /**
     * 系统返回键与屏幕边缘返回手势：按当前层级逐级后退，而不是直接退出前台。
     * 顺序为「确认框/弹窗/浮窗 → 消息详情 → 值浮层 → 键值详情 → 连接页」，
     * 已在连接页时才放行系统默认退出。
     */
    public func onBackPress(): Bool {
        return this.backOneLayer()
    }

    private func hasOpenModal(): Bool {
        return this.confirmOpen || this.composingForm || this.folderDialogOpen
            || this.movePickerOpen || this.dbPickerOpen || this.pubPickerOpen
            || this.subDetailOpen || this.valueOverlayOpen
    }

    private func backOneLayer(): Bool {
        if (this.confirmOpen) {
            this.resolveConfirm(false)
            return true
        }
        if (this.composingForm) {
            this.closeConnDialog()
            return true
        }
        if (this.folderDialogOpen) {
            this.folderDialogOpen = false
            return true
        }
        if (this.movePickerOpen) {
            this.movePickerOpen = false
            return true
        }
        if (this.dbPickerOpen) {
            this.dbPickerOpen = false
            return true
        }
        if (this.pubPickerOpen) {
            this.pubPickerCloseSignal = this.pubPickerCloseSignal + 1
            this.pubPickerOpen = false
            this.refreshShellInsets()
            return true
        }
        if (this.subDetailOpen) {
            this.subDetailOpen = false
            return true
        }
        if (this.valueOverlayOpen) {
            this.closeOverlaySignal = this.closeOverlaySignal + 1
            return true
        }
        if (this.nav == NAV_KEYS && this.selectedKey.size > 0) {
            this.clearSelectedKey()
            return true
        }
        if (this.nav != NAV_CONN) {
            this.selectNav(NAV_CONN)
            return true
        }
        return false
    }

    private func metaCtrl(meta: Int32): Bool {
        return (meta & 0x1000) != 0 || (meta & 0x2000) != 0 || (meta & 0x4000) != 0
    }

    private func metaMeta(meta: Int32): Bool {
        return (meta & 0x10000) != 0 || (meta & 0x20000) != 0 || (meta & 0x40000) != 0
    }

    private func metaShift(meta: Int32): Bool {
        return (meta & 0x1) != 0 || (meta & 0x40) != 0 || (meta & 0x80) != 0
    }

    private func trackModifierKeys(event: KeyEvent): Unit {
        let down = event.keyType == KeyType.Down
        let up = event.keyType == KeyType.Up
        if (!down && !up) {
            return
        }
        let code = event.keyCode
        if (code == 2072 || code == 2073) {
            this.heldCtrl = down
        } else if (code == 2076 || code == 2077) {
            this.heldMeta = down
        } else if (code == 2047 || code == 2048) {
            this.heldShift = down
        }
    }

    /** 全局快捷键：Ctrl/Cmd+K 终端、Ctrl/Cmd+F 键列表、Ctrl/Cmd+R 刷新键列表、Esc 逐层返回。 */
    private func onGlobalKey(event: KeyEvent): Unit {
        this.trackModifierKeys(event)
        if (event.keyType != KeyType.Down) {
            return
        }
        let ctrl = this.metaCtrl(event.metaKey) || this.heldCtrl
        let metaDown = this.metaMeta(event.metaKey) || this.heldMeta
        let shift = this.metaShift(event.metaKey) || this.heldShift
        let action = shortcutOf(Int64(event.keyCode), ctrl, metaDown, shift)
        if (action == ACT_NONE) {
            return
        }
        // 浮层打开时 Ctrl+K/F/R 会切走底层页面，只留 Esc 逐层退出。
        if (this.hasOpenModal() && action != ACT_BACK) {
            return
        }
        if (action == ACT_TERMINAL) {
            this.selectNav(NAV_CONSOLE)
        } else if (action == ACT_SEARCH) {
            if (this.conn.connected) {
                if (this.selectedKey.size > 0) {
                    this.clearSelectedKey()
                }
                this.openKeys()
            }
        } else if (action == ACT_REFRESH) {
            if (this.conn.connected && this.connTab == "keys"
                && (this.nav == NAV_KEYS || this.nav == NAV_CONN)) {
                this.clearSelectedKey()
                this.scanPattern = ""
                this.rebuildKeyViews()
                this.scanFirst()
            }
        } else if (action == ACT_BACK) {
            let _ = this.backOneLayer()
        }
    }

    private func systemDark(): Bool {
        return this.systemColorMode == ColorMode.Dark
    }

    private func onSystemColorChange(): Unit {
        this.refreshTheme()
    }

    private func onSystemLocaleChange(): Unit {
        this.applyEffectiveLanguage()
    }

    /** 按当前语言设置与系统 locale 解析生效语言并更新引擎；变化时触发整树重建。 */
    private func applyEffectiveLanguage(): Unit {
        let resolved = resolveLanguage(this.languageSetting, this.systemLocale)
        let changed = resolved != this.effectiveLanguage
        setLanguage(resolved)
        if (changed) {
            this.effectiveLanguage = resolved
            this.langVersion = this.langVersion + 1
            // 语言切换时清空缓存的瞬时提示/错误文本，避免界面残留旧语言。
            this.clearTransientMessages()
            // 连接状态按 stateKind + 参数重渲染；CA 状态为瞬时提示，已随 clearTransientMessages 清空。
            this.stateText = connStateText(this.stateKind, this.stateArg)
            // 日志分类标签按当前语言重算；日志正文保持生成时原文。
            this.refreshLogView()
        }
    }

    /** 统一写连接状态：种类 + 参数落状态字段，显示文本按当前语言渲染。 */
    private func setConnState(kind: String, arg: String): Unit {
        this.stateKind = kind
        this.stateArg = arg
        this.stateText = connStateText(kind, arg)
    }

    /** 语言切换时清空各面板缓存的瞬时提示与错误文本（不含历史日志正文与诊断明细）。 */
    private func clearTransientMessages(): Unit {
        this.settingsStatus = ""
        this.configStatus = ""
        this.caStatus = ""
        this.diagStatus = ""
        this.feedbackError = ""
        this.scanError = ""
        this.previewNote = ""
        this.valueNoteText = ""
        this.connTestState = ""
        this.subStatus = ""
        this.srvStatus = ""
        this.streamStatus = ""
        this.streamGroupStatus = ""
    }

    private func refreshTheme(): Unit {
        applyThemeMode(this.themeMode, this.systemDark())
        this.themeVersion = this.themeVersion + 1
        applyStatusBarContent(this.themeMode == "dark" || (this.themeMode == "system" && this.systemDark()), UI_TOKENS.bgSurface)
    }

    private func themeGlyph(): String {
        if (this.themeMode == "light") {
            return "○"
        }
        if (this.themeMode == "dark") {
            return "●"
        }
        return "◐"
    }

    private func themeModeLabel(): String {
        if (this.themeMode == "light") {
            return tr("theme.mode.light")
        }
        if (this.themeMode == "dark") {
            return tr("theme.mode.dark")
        }
        return tr("theme.mode.system")
    }

    /** 全局竖滑：上滑隐藏 dock、下滑显示 dock（阈值判定，忽略纯点击）。 */
    private func onPageTouch(event: TouchEvent): Unit {
        if (event.touches.size == 0) {
            return
        }
        let touch = event.touches[0]
        if (touch.touchType == TouchType.Down) {
            // 起手落在 dock 胶囊上时，揉面团/放大镜手势独占，不触发页面横滑切页或上滑收起。
            this.captureDockRect()
            if (this.touchInDock(touch.screenX, touch.screenY)) {
                this.dockTracking = false
                return
            }
            this.dockStartX = touch.screenX
            this.dockStartY = touch.screenY
            this.dockTracking = true
            return
        }
        if (touch.touchType == TouchType.Move && this.dockTracking) {
            // 在 Move 阶段就判定竖滑，避免列表滚动把后续 Up/Cancel 吃掉导致收放失效。
            if (this.phoneDock) {
                let mdx = touch.screenX - this.dockStartX
                let mdy = touch.screenY - this.dockStartY
                let madx = if (mdx < 0.0) { -mdx } else { mdx }
                let mady = if (mdy < 0.0) { -mdy } else { mdy }
                if (mady > 64.0 && mady > madx) {
                    if (this.dockHidden) {
                        if (mdy > 0.0) {
                            // 隐藏态：向下滑即全局唤出。
                            this.dockTracking = false
                            getUIContext().animateTo(AnimateParam(duration: 280, curve: Curve.Friction), { =>
                                this.dockHidden = false
                            })
                        }
                    } else {
                        // 可见态：仅底部起手向上滑才隐藏，避免滚动长列表误触。
                        let startY = this.dockStartY
                        let inBottom = this.rootCurHeight <= 0.0 || startY > this.rootCurHeight - 180.0
                        if (mdy < 0.0 && inBottom) {
                            this.dockTracking = false
                            getUIContext().animateTo(AnimateParam(duration: 280, curve: Curve.Friction), { =>
                                this.dockHidden = true
                            })
                        }
                    }
                }
            }
            return
        }
        if (touch.touchType == TouchType.Up && this.dockTracking) {
            this.dockTracking = false
            let dx = touch.screenX - this.dockStartX
            let dy = touch.screenY - this.dockStartY
            let adx = if (dx < 0.0) { -dx } else { dx }
            let ady = if (dy < 0.0) { -dy } else { dy }
            if (adx >= ady) {
                if (adx > 64.0 && !this.connSwipeActive) {
                    this.swipeHorizontal(if (dx < 0.0) { 1 } else { -1 })
                }
            } else if (ady > 64.0 && this.phoneDock) {
                if (dy > 0.0) {
                    // 下滑呼出：隐藏态下任意位置起手都生效。
                    if (this.dockHidden) {
                        getUIContext().animateTo(AnimateParam(duration: 280, curve: Curve.Friction), { =>
                            this.dockHidden = false
                        })
                    }
                } else {
                    // 上滑隐藏：仅从页面底部区域起手才收放，避免滚动长列表误触。
                    let startY = this.dockStartY
                    let inBottom = this.rootCurHeight <= 0.0 || startY > this.rootCurHeight - 180.0
                    if (inBottom && !this.dockHidden) {
                        getUIContext().animateTo(AnimateParam(duration: 280, curve: Curve.Friction), { =>
                            this.dockHidden = true
                        })
                    }
                }
            }
        } else if (touch.touchType == TouchType.Cancel) {
            this.dockTracking = false
        }
    }

    /** 水平分层切页：值为详情打开时整页豁免。dir=1 左滑(前进)、-1 右滑(后退)。 */
    private func swipeHorizontal(dir: Int64): Unit {
        if (this.nav == NAV_KEYS && this.selectedKey.size > 0) {
            return
        }
        if (this.stressActive && this.nav == NAV_KEYS) {
            return
        }
        if (dir > 0) {
            this.swipeForward()
        } else {
            this.swipeBackward()
        }
    }

    private func swipeForward(): Unit {
        if (this.nav == NAV_KEYS) {
            if (this.connTab == "server") {
                this.switchConnTab("keys")
            } else {
                this.selectNav(NAV_CONSOLE)
            }
        } else if (this.nav == NAV_CONN) {
            this.selectNav(NAV_CONSOLE)
        } else if (this.nav == NAV_CONSOLE) {
            this.switchPubTab("sub")
            this.selectNav(NAV_PUBSUB)
        } else if (this.nav == NAV_PUBSUB) {
            if (this.pubTab == "sub") {
                this.switchPubTab("stream")
            } else {
                this.selectNav(NAV_SETTINGS)
            }
        }
    }

    private func swipeBackward(): Unit {
        if (this.nav == NAV_KEYS) {
            if (this.connTab == "keys") {
                this.switchConnTab("server")
            } else {
                this.selectNav(NAV_CONN)
            }
        } else if (this.nav == NAV_CONSOLE) {
            this.selectNav(NAV_CONN)
        } else if (this.nav == NAV_PUBSUB) {
            if (this.pubTab == "stream") {
                this.switchPubTab("sub")
            } else {
                this.selectNav(NAV_CONSOLE)
            }
        } else if (this.nav == NAV_SETTINGS) {
            this.switchPubTab("sub")
            this.selectNav(NAV_PUBSUB)
        }
    }

    /** 键/服务器是连接工作区子页：dock 高亮仍落在「连接」。 */
    private func dockActive(key: String): Bool {
        if (key == NAV_CONN) {
            return this.nav == NAV_CONN || this.nav == NAV_KEYS
        }
        return this.nav == key
    }

    /**
     * 终端输入条让位：
     * - 输入框聚焦（键盘弹起）：按键盘高度上抬，令输入条停在键盘上沿，避免系统 PAN 把顶部推出去；
     * - 未聚焦：dock 可见时抬到胶囊之上；宽屏无 dock 时只让系统手势条。
     */
    private func isRootShrunk(height: Float64): Bool {
        return height > 0.0 && this.rootBaseHeight > 0.0
            && height < this.rootBaseHeight - 100.0
    }

    private func consoleBottomInset(): Int64 {
        if (this.consoleInputFocused) {
            return this.keyboardInset
        }
        let safe = currentInsetBottom()
        if (this.phoneDock && !this.dockHidden) {
            return 78 + safe
        }
        return safe
    }

    private func setInputKeyboard(active: Bool, isPub: Bool): Unit {
        if (isPub) {
            this.pubInputFocused = active
        } else {
            this.consoleInputFocused = active
        }
        if (active) {
            let known = currentKeyboardInset()
            // 预留安全余量，避免输入框贴着键盘上沿触发系统把整页上抬。
            this.keyboardInset = if (known > 0) { known + 24 } else { 340 }
            this.keyboardPollFrames = 120
            this.ensureTick()
        } else {
            this.keyboardPollFrames = 0
            this.keyboardInset = 0
        }
        this.refreshShellInsets()
    }

    private func refreshShellInsets(): Unit {
        let safe = currentInsetBottom()
        let inputFocused = this.consoleInputFocused || this.pubInputFocused || this.pubPickerOpen
            || this.dbPickerOpen
        let dock = if (this.phoneDock && !this.dockHidden && !inputFocused) {
            78 + safe
        } else {
            safe
        }
        if (this.shellDockInset != dock) {
            this.shellDockInset = dock
        }
        // 系统已经压缩窗口（RESIZE 避让）时输入条本身就在键盘上方，不能再抬一次。
        let lifted = if (this.isRootShrunk(this.rootCurHeight)) { 0 } else { this.keyboardInset }
        let consoleNext = if (this.consoleInputFocused) { lifted } else { dock }
        if (this.consoleBottomState != consoleNext) {
            this.consoleBottomState = consoleNext
        }
        let pubNext = if (this.pubInputFocused) { lifted } else { dock }
        if (this.pubBottomState != pubNext) {
            this.pubBottomState = pubNext
        }
    }

    /** px 偏移换算 vp：与 window_avoid.cj 同口径，ComponentUtils 给的是 px。 */
    private func pxOffsetToVp(px: Float64): Float64 {
        try {
            let density = Float64(getDefaultDisplaySync().densityPixels)
            if (density > 0.0) {
                return px / density
            }
        } catch (err: Exception) {
            ()
        }
        return px
    }

    /**
     * Down 时缓存胶囊屏幕几何并换算为 vp；仓颉 TouchObject.screenX/Y 实测已是 vp，
     * 二者同口径可直接相减。ComponentUtils 偶发取不到节点时按已知布局兜底。
     */
    private func captureDockRect(): Unit {
        let display = getDefaultDisplaySync()
        let density = Float64(display.densityPixels)
        let d = if (density > 0.0) { density } else { 1.0 }
        var got = false
        try {
            let rect = ComponentUtils.getRectangleById("reddy-glass-dock")
            if (rect.size.width > 0.0) {
                this.dockScreenX = this.pxOffsetToVp(rect.screenOffset.x)
                this.dockScreenY = this.pxOffsetToVp(rect.screenOffset.y)
                this.dockScreenW = this.pxOffsetToVp(rect.size.width)
                this.dockScreenH = this.pxOffsetToVp(rect.size.height)
                got = true
            }
        } catch (err: Exception) {
            ()
        }
        if (!got) {
            let screenW = Float64(display.width)
            let screenH = Float64(display.height)
            this.dockScreenW = this.widthVp * 0.75
            this.dockScreenH = 60.0
            this.dockScreenX = (screenW / d - this.dockScreenW) / 2.0
            this.dockScreenY = screenH / d - (10.0 + Float64(this.insetBottom) + 60.0)
        }
    }

    /** 触点是否落在 dock 胶囊范围内；竖向留一点宽容，横滑时不易脱手。 */
    private func touchInDock(screenX: Float64, screenY: Float64): Bool {
        if (this.dockScreenW <= 0.0) {
            return false
        }
        let x = screenX - this.dockScreenX
        let y = screenY - this.dockScreenY
        return x >= 0.0 && x <= this.dockScreenW && y >= -12.0 && y <= this.dockScreenH + 16.0
    }

    /** 屏幕坐标落入哪个 dock tab；不在胶囊内返回 ""。 */
    private func dockSlotAt(screenX: Float64, screenY: Float64): String {
        if (!this.touchInDock(screenX, screenY)) {
            return ""
        }
        let usable = this.dockScreenW - 12.0
        let x = screenX - this.dockScreenX - 6.0
        if (usable <= 0.0 || x < 0.0 || x > usable) {
            return ""
        }
        let slot = Int64(x * 4.0 / usable)
        if (slot == 0) {
            return NAV_CONN
        } else if (slot == 1) {
            return NAV_CONSOLE
        } else if (slot == 2) {
            return NAV_PUBSUB
        }
        return NAV_SETTINGS
    }

    /**
     * 真光学放大镜逐帧跟手：触点可在 dock 可见矩形内上下左右任意移动，
     * 坐标直接 clamp 到胶囊可见范围 [0,W]×[0,H]，不做吸附或缓动，保证镜心对准手指。
     */
    private func updateDockLens(screenX: Float64, screenY: Float64, down: Bool): Unit {
        if (down) {
            this.captureDockRect()
        }
        if (!this.touchInDock(screenX, screenY)) {
            this.dismissDockLens()
            return
        }
        let rawX = screenX - this.dockScreenX
        let rawY = screenY - this.dockScreenY
        let x = if (rawX < 0.0) { 0.0 } else if (rawX > this.dockScreenW) { this.dockScreenW } else { rawX }
        let y = if (rawY < 0.0) { 0.0 } else if (rawY > this.dockScreenH) { this.dockScreenH } else { rawY }
        this.dockLensTouchX = x
        this.dockLensTouchY = y
        this.dockLensActive = true
    }

    /** 抬手/取消：收起镜片，tab 保持原样不做假放大。 */
    private func dismissDockLens(): Unit {
        this.dockLensActive = false
    }

    private func cycleTheme(): Unit {
        let current = if (this.themeMode == "system") {
            if (this.systemDark()) { "dark" } else { "light" }
        } else {
            this.themeMode
        }
        this.applySettingValue(KEY_THEME, if (current == "dark") { "light" } else { "dark" })
    }

    private func syncSettingsState(): Unit {
        this.themeMode = normalizeThemeMode(this.settingsValue(KEY_THEME))
        this.languageSetting = this.settingsValue(KEY_LANGUAGE)
        this.applyEffectiveLanguage()
        this.monoFont = this.settingsValue(KEY_MONO_FONT)
        applyFontScale(this.monoFont)
        this.viewer.setLimits(parseCount(this.settingsValue(KEY_PROBE_BYTES)),
            parseCount(this.settingsValue(KEY_VIEW_BYTES)), parseCount(this.settingsValue(KEY_HARD_BYTES)))
        this.timeDisplay = this.settingsValue(KEY_TIME_DISPLAY)
        this.binaryDisplay = this.settingsValue(KEY_BINARY_DISPLAY)
        this.viewer.setDisplay(this.timeDisplay, this.binaryDisplay,
            DateTime.now().toUnixTimeStamp().toNanoseconds() / 1000000)
        this.logBuffer.setLimit(parseLogLimit(this.settingsValue(KEY_LOG_LIMIT)))
        this.logLimitText = this.logBuffer.capacity().toString()
        this.logPersistOn = this.settingsValue(KEY_LOG_PERSIST) != "false"
        this.consoleBufferLimit = parseConsoleBuffer(this.settingsValue(KEY_CONSOLE_BUFFER))
        this.consoleBufferText = this.consoleBufferLimit.toString()
        if (this.consoleLines.size > this.consoleBufferLimit) {
            let kept = ArrayList<ConsoleLine>()
            let start = this.consoleLines.size - this.consoleBufferLimit
            var i = start
            while (i < this.consoleLines.size) {
                kept.add(this.consoleLines[i])
                i += 1
            }
            this.consoleLines = kept
        }
        this.refreshLogView()
        this.refreshTheme()
        this.dangerConfirm = this.settingsValue(KEY_DANGER_CONFIRM)
        this.refreshSeconds = parseRefreshSeconds(this.settingsValue(KEY_REFRESH_INTERVAL))
        this.refreshIntervalText = this.refreshSeconds.toString()
        this.refreshLeft = this.refreshSeconds
        this.lastValueTickMs = 0
    }

    private func saveSettings(): Unit {
        writePreference("redis_easy_settings", "settings.v1", serializeSettings(this.settingsDoc))
    }

    private func applySettingValue(key: String, value: String): Unit {
        let outcome = validateSetting(this.settingsDoc, key, value, "", ArrayList<SettingValue>())
        if (!outcome.ok) {
            this.settingsStatus = outcome.reason
            return
        }
        applySettingUpdate(this.settingsDoc, key, value, "", ArrayList<SettingValue>())
        this.saveSettings()
        this.syncSettingsState()
        this.settingsStatus = if (key == KEY_LANGUAGE) {
            tf("settings.status.languageChanged", [languageName(this.effectiveLanguage)])
        } else if (key == KEY_REFRESH_INTERVAL) {
            tf("settings.status.refreshInterval", [refreshLabel(this.refreshSeconds)])
        } else if (key == KEY_CONSOLE_BUFFER) {
            tf("settings.status.consoleBuffer", [this.consoleBufferLimit.toString()])
        } else if (key == KEY_LOG_PERSIST) {
            if (this.logPersistOn) { tr("diag.logPersistOn") } else { tr("diag.logPersistOff") }
        } else {
            tr("settings.status.updated")
        }
        if (key == KEY_REFRESH_INTERVAL) {
            this.refreshLeft = this.refreshSeconds
        }
        if (this.refreshSeconds > 0) {
            this.lastRefreshMs = 0
            this.lastValueTickMs = 0
            this.ensureTick()
        }
        this.logEvent("I", "ui", this.settingsStatus)
    }

    private func setRefreshInterval(raw: String): Unit {
        this.refreshIntervalText = raw
    }

    private func setLogLimit(raw: String): Unit {
        this.logLimitText = raw
    }

    private func setConsoleBuffer(raw: String): Unit {
        this.consoleBufferText = raw
    }

    private func resetAppearanceSettings(): Unit {
        resetSettingGroup(this.settingsDoc, appearanceKeys())
        this.saveSettings()
        this.syncSettingsState()
        this.settingsStatus = tr("settings.status.appearanceReset")
    }

    private func runSelfCheck(): Unit {
        this.pendingDiagTitle = tr("diag.title.selfCheck")
        this.diagStatus = tr("diag.status.selfCheck")
        this.submitTask("diag:run", { =>
            this.pendingDiagLines = runSelfChecks(this.conn)
            return "OK"
        })
    }

    private func runDiagProbe(): Unit {
        this.pendingDiagTitle = tr("diag.probe")
        this.diagStatus = tr("diag.status.probe")
        this.submitTask("diag:probe", { =>
            this.pendingDiagLines = runProbeChecks(this.conn)
            return "OK"
        })
    }

    private func runDiagData(): Unit {
        this.pendingDiagTitle = tr("diag.dataCheck")
        this.diagStatus = tr("diag.status.data")
        this.submitTask("diag:data", { =>
            this.pendingDiagLines = runDataChecks(this.conn)
            return "OK"
        })
    }

    private func runDiagFormat(): Unit {
        this.pendingDiagTitle = tr("diag.formatCheck")
        this.diagStatus = tr("diag.status.format")
        this.submitTask("diag:format", { =>
            this.pendingDiagLines = runFormatChecks()
            return "OK"
        })
    }

    private func runDiagSubscribe(): Unit {
        this.pendingDiagTitle = tr("diag.subscribeTest")
        this.diagStatus = tr("diag.status.subscribe")
        let profile = ConnProfile("", this.host.trimAscii(), parsePortText(this.port), parseCount(this.dbText),
            this.password)
        this.submitTask("diag:subscribe", { =>
            let lines = ArrayList<String>()
            let problem = this.pubsub.ensure(profile.host, profile.port, profile.password, this.connMode,
                this.masterName, this.tlsEnabled, this.tlsVerifyName, this.tlsCa)
            if (problem.size > 0) {
                lines.add(tf("diag.sub.connFailed", [problem]))
            } else {
                lines.add(tr("diag.sub.connected"))
                let channel = "reddy:demo:" + DateTime.now().toUnixTimeStamp().toNanoseconds().toString()
                let failed = this.pubsub.subscribe("exact", channel)
                if (failed.size > 0) {
                    lines.add(tf("diag.sub.failed", [failed]))
                } else {
                    lines.add(tf("diag.sub.subscribed", [channel]))
                    this.pubsub.unsubscribe("exact", channel)
                    lines.add(tf("diag.sub.unsubscribed", [channel]))
                }
            }
            this.pendingDiagLines = lines
            return "OK"
        })
    }

    private func runStressDemo(): Unit {
        this.keyModel.reset()
        this.keyModel.generateDemo(100000)
        this.selectedKey = ""
        this.scanError = ""
        this.scanCursor = "0"
        this.stressActive = true
        this.stressOffset = 0
        this.stressRows = this.keyModel.filteredBy("").all()
        this.keys = ArrayList<String>()
        this.keyTypes = ArrayList<String>()
        this.treeItems = ArrayList<KeyTreeRow>()
        this.loadStressPage()
        this.diagStatus = tr("diag.stressLoaded")
        this.switchConnTab("keys")
        this.selectNav(NAV_KEYS)
        this.keyMode = "list"
    }

    /** 追加一页演示键到列表（避免一次性渲染 10 万行卡死）。 */
    private func loadStressPage(): Unit {
        let pageSize: Int64 = 300
        let start = this.stressOffset
        if (start >= this.stressRows.size) {
            this.hasMoreKeys = false
            return
        }
        let merged = ArrayList<String>()
        for (k in this.keys) {
            merged.add(k)
        }
        let mergedTypes = ArrayList<String>()
        for (t in this.keyTypes) {
            mergedTypes.add(t)
        }
        var end = start + pageSize
        if (end > this.stressRows.size) {
            end = this.stressRows.size
        }
        var i = start
        while (i < end) {
            merged.add(this.stressRows[i].key)
            mergedTypes.add(this.stressRows[i].typeId)
            i += 1
        }
        this.stressOffset = end
        this.hasMoreKeys = end < this.stressRows.size
        this.keys = merged
        this.keyTypes = mergedTypes
        if (this.keyMode == "tree") {
            this.treeItems = treeItemList(flattenIndex(buildKeyIndex(this.currentKeyRows()), this.expandedPaths))
        }
    }


    private func applySelfCheck(): Unit {
        this.diagLines = this.pendingDiagLines
        var failed: Int64 = 0
        var skipped: Int64 = 0
        for (line in this.diagLines) {
            if (line.contains("[skipped]")) {
                skipped = skipped + 1
            } else if (line.startsWith("✗")) {
                failed = failed + 1
            }
        }
        this.diagStatus = tf("diag.done", [this.pendingDiagTitle, this.diagLines.size.toString(), failed.toString()]) +
            (if (skipped > 0) { tf("diag.doneSkipped", [skipped.toString()]) } else { "" })
        this.logEvent("I", "app", this.diagStatus)
    }

    private func logEvent(level: String, category: String, message: String): Unit {
        this.logBuffer.record(level, category, message, DateTime.now().toUnixTimeStamp().toSeconds())
        if (this.logPersistOn) {
            rewriteDiskLog(this.logBuffer.entries())
        }
        this.refreshLogView()
    }

    private func refreshLogView(): Unit {
        let entries = this.logBuffer.entries()
        let rows = ArrayList<LogRow>()
        // 界面一次最多铺 500 行，但计数与淘汰严格按设置的保留条数执行。
        let window = if (this.logBuffer.capacity() > 500) { 500 } else { this.logBuffer.capacity() }
        let start = if (entries.size > window) { entries.size - window } else { 0 }
        var i = start
        while (i < entries.size) {
            let entry = entries[i]
            let clock = timeOfEpoch(entry.time)
            rows.add(LogRow(clock, fullTimeOfEpoch(entry.time), entry.level, entry.category,
                logCategoryLabel(entry.category), entry.message))
            i += 1
        }
        this.logRows = rows
        this.logCount = this.logBuffer.size()
        this.logFileKb = diskLogKb()
    }

    private func timeOfEpoch(seconds: Int64): String {
        let local = (seconds + 8 * 3600) % 86400
        return pad2(local / 3600) + ":" + pad2((local % 3600) / 60) + ":" + pad2(local % 60)
    }

    private func fullTimeOfEpoch(seconds: Int64): String {
        let days = floorDiv(seconds + 8 * 3600, 86400)
        let (year, month, day) = civilFromDays(days)
        return padNumber(year, 4) + "-" + padNumber(month, 2) + "-" + padNumber(day, 2) + " " + timeOfEpoch(seconds)
    }

    private func clearLog(): Unit {
        this.logBuffer.clear()
        clearDiskLog()
        this.refreshLogView()
    }

    private func toggleLogPersist(): Unit {
        let next = if (this.logPersistOn) { "false" } else { "true" }
        this.applySettingValue(KEY_LOG_PERSIST, next)
    }

    private func loadPersistedLog(): Unit {
        if (this.logLoaded) {
            return
        }
        this.logLoaded = true
        if (!this.logPersistOn) {
            return
        }
        let entries = loadDiskLog()
        if (entries.size == 0) {
            return
        }
        this.logBuffer.clear()
        for (entry in entries) {
            this.logBuffer.record(entry.level, entry.category, entry.message, entry.time)
        }
        this.refreshLogView()
    }

    private func loadFeedback(force: Bool): Unit {
        this.feedbackLoading = true
        this.feedbackError = ""
        this.submitTask("feedback:load", { =>
            let fetch = fetchIssues(force)
            this.pendingFeedbackItems = fetch.items
            this.pendingFeedbackError = fetch.error
            this.pendingFeedbackSource = fetch.source
            return "OK"
        })
    }

    private func applyFeedback(): Unit {
        this.feedbackLoading = false
        if (this.pendingFeedbackError.size > 0) {
            this.feedbackError = this.pendingFeedbackError
            this.feedbackRows = ArrayList<IssueRow>()
            this.feedbackSource = "none"
            this.logEvent("E", "app", "反馈加载失败：" + this.pendingFeedbackError) // i18n-ignore: log
            return
        }
        this.feedbackError = ""
        this.feedbackSource = this.pendingFeedbackSource
        this.feedbackAll = this.pendingFeedbackItems
        this.rebuildFeedback()
    }

    private func rebuildFeedback(): Unit {
        let rows = ArrayList<IssueRow>()
        for (item in this.feedbackAll) {
            let row = IssueRow()
            row.number = item.number
            row.title = item.title
            row.state = item.state
            row.updatedAt = formatIssueTime(item.updatedAt, -480)
            row.comments = item.comments
            var limit = item.labels.size
            if (limit > 3) {
                limit = 3
            }
            var i: Int64 = 0
            while (i < limit) {
                row.labels.add(item.labels[i])
                i += 1
            }
            row.url = item.url
            rows.add(row)
        }
        this.feedbackRows = rows
    }

    private func openExternalLink(url: String): Unit {
        if (url.size == 0) {
            return
        }
        match (appContext) {
            case Some(ctx) =>
                try {
                    ctx.startAbility(Want(uri: url, action: "ohos.want.action.viewData"))
                } catch (err: Exception) {
                    Hilog.warn(1, "ReddyCJ", "打开外部链接失败: ${err}") // i18n-ignore: log
                }
            case None => ()
        }
    }

    private func maybeRefreshServer(): Unit {
        if (!this.conn.connected || !this.showingOverview()) {
            return
        }
        let now = DateTime.now().toUnixTimeStamp().toNanoseconds() / 1000000
        if (this.lastRefreshMs != 0 && now - this.lastRefreshMs < SERVER_REFRESH_MS) {
            return
        }
        this.lastRefreshMs = now
        this.loadServerInfo()
    }

    /** 概览页（连接工作区 server 子页）是否正在显示。 */
    private func showingOverview(): Bool {
        if (!this.conn.connected || this.connTab != "server") {
            return false
        }
        if (this.nav == NAV_KEYS) {
            return true
        }
        if (this.nav == NAV_CONN && this.threeCol) {
            return true
        }
        return false
    }

    /**
     * 值页是否正在显示：窄屏独立键页，或宽屏三栏连接工作区的「键」子页。
     * 三栏布局下进入键子页时 nav 仍可能是 NAV_CONN，只看 nav == NAV_KEYS 会把
     * 正在显示的值页误判成不可见而一直显示「暂停」。
     */
    private func showingKeyPane(): Bool {
        if (!this.conn.connected || this.connTab != "keys") {
            return false
        }
        if (this.nav == NAV_KEYS) {
            return true
        }
        if (this.nav == NAV_CONN && this.threeCol) {
            return true
        }
        return false
    }

    /**
     * 值页自动刷新节拍：每秒递减倒计时，归零后重读当前键。
     * 与参考版一致——不在键页、未选中键或未连接时暂停，避免后台空跑；
     * 只有编辑/查看这类持有草稿的浮层才暂停，刷新菜单展开时照常倒计时。
     */
    private func tickValueAutoRefresh(): Unit {
        if (this.refreshSeconds <= 0) {
            if (this.refreshLeft != 0) {
                this.refreshLeft = 0
            }
            return
        }
        let now = DateTime.now().toUnixTimeStamp().toNanoseconds() / 1000000
        if (!this.showingKeyPane() || this.selectedKey.size == 0 || this.valueDraftOpen) {
            this.refreshPaused = true
            this.lastValueTickMs = now
            return
        }
        this.refreshPaused = false
        if (this.lastValueTickMs == 0 || now < this.lastValueTickMs) {
            this.lastValueTickMs = now
            return
        }
        if (now - this.lastValueTickMs < 1000) {
            return
        }
        this.lastValueTickMs = now
        this.refreshLeft = this.refreshLeft - 1
        if (this.refreshLeft <= 0) {
            this.refreshLeft = this.refreshSeconds
            this.refreshSpinAt = this.refreshSpinAt + 1
            if (!this.tasks.isBusy()) {
                this.selectKeySilently(this.selectedKey)
            }
        }
    }

    /** 值页手动刷新：重置倒计时后重读当前键，避免刚点完又立刻自动刷一次。 */
    private func refreshValueManually(): Unit {
        this.refreshLeft = this.refreshSeconds
        this.lastValueTickMs = 0
        if (this.selectedKey.size > 0) {
            this.selectKey(this.selectedKey)
        }
    }

    /** 值页下拉改档：写回设置中心，设置页与倒计时同步更新。 */
    private func setValueRefreshSeconds(seconds: Int64): Unit {
        this.applySettingValue(KEY_REFRESH_INTERVAL, seconds.toString())
        this.refreshLeft = this.refreshSeconds
        this.lastValueTickMs = 0
        if (this.refreshSeconds > 0) {
            this.ensureTick()
        }
    }

    /** 建立订阅连接并恢复该连接的订阅意图；在连接成功后的后台任务里调用。 */
    private func openSubscriptions(profile: ConnProfile): Unit {
        let key = subscriptionStoreKey(profile)
        if (key != this.subscriptionKey) {
            this.subscriptionKey = key
            this.subscriptions.clear()
            for (item in loadSubscriptionsForKey(key)) {
                this.subscriptions.add(item.kind, item.name)
            }
            this.pendingSubReset = true
        }
        let problem = this.pubsub.ensure(profile.host, profile.port, profile.password, this.connMode,
            this.masterName, this.tlsEnabled, this.tlsVerifyName, this.tlsCa)
        if (problem.size > 0) {
            this.pendingSubStatus = tf("pubsub.connFailed", [problem])
            return
        }
        for (item in this.subscriptions.all()) {
            let failed = this.pubsub.subscribe(item.kind, item.name)
            if (failed.size > 0) {
                this.pendingSubStatus = failed
            }
        }
    }

    private func drainSubscriptions(): Unit {
        if (this.pendingSubReset) {
            this.pendingSubReset = false
            this.subLog.clear()
            this.subPausedCount = 0
            this.setSubUnread(0)
            this.rebuildSubMessages()
            this.refreshSubLabels()
        }
        let events = this.pubsub.drain()
        if (events.size > 0) {
            if (this.subPaused) {
                this.subPausedCount = this.subPausedCount + events.size
            } else {
                for (event in events) {
                    this.subLog.add(PubMessage(event.kind, event.channel, "", event.message, this.timeText()))
                }
                while (this.subLog.size > 200) {
                    this.subLog.remove(at: 0)
                }
                this.rebuildSubMessages()
                let viewingMessages = this.nav == NAV_PUBSUB && this.pubTab == "sub"
                    && this.subChannelView == "messages"
                if (!viewingMessages) {
                    this.setSubUnread(this.subUnread + events.size)
                }
            }
        }
        if (this.pendingSubStatus.size > 0) {
            this.subStatus = this.pendingSubStatus
            this.pendingSubStatus = ""
        }
    }

    private func rebuildSubMessages(): Unit {
        let filtered = filterMessages(this.subLog.toArray(), "", this.subFilter)
        let lines = ArrayList<String>()
        let titles = ArrayList<String>()
        let metas = ArrayList<String>()
        let bodies = ArrayList<String>()
        // 倒序展示：最新一条固定在列表顶部，新消息到达时始终在可视范围内。
        var i: Int64 = filtered.size - 1
        while (i >= 0) {
            let msg = filtered[i]
            let prefix = if (msg.isPatternHit()) { tr("pubsub.patternPrefix") } else { "" }
            let payload = if (msg.payload.size > 200) { msg.payload[..200] + "…" } else { msg.payload }
            lines.add(msg.time + "  " + prefix + msg.channel + "  ·  " + payload)
            titles.add(prefix + msg.channel)
            metas.add(msg.time + "  ·  " + (if (msg.isPatternHit()) { tf("pubsub.meta.pattern", [msg.pattern]) } else { tr("pubsub.meta.exact") })
                + "  ·  " + tf("pubsub.meta.chars", [msg.payload.size.toString()]))
            bodies.add(msg.payload)
            i -= 1
        }
        this.subMessages = lines
        this.subMessageTitles = titles
        this.subMessageMetas = metas
        this.subMessageBodies = bodies
    }

    private func openSubMessage(index: Int64): Unit {
        if (index < 0 || index >= this.subMessageBodies.size) {
            return
        }
        this.subDetailTitle = if (index < this.subMessageTitles.size) { this.subMessageTitles[index] } else { tr("pubsub.detail.title") }
        this.subDetailMeta = if (index < this.subMessageMetas.size) { this.subMessageMetas[index] } else { "" }
        this.subDetailBody = this.subMessageBodies[index]
        this.subDetailView = "text"
        this.subDetailOpen = true
        // 详情浮层需要完整高度：先把焦点移出输入框，收起键盘。
        FocusControl.requestFocus("db-picker-blur-anchor")
    }

    private func subDetailText(): String {
        if (this.subDetailView == "hex") {
            return hexDump(utf8Encode(this.subDetailBody), 8192)
        }
        if (this.subDetailView == "base64") {
            return base64Encode(utf8Encode(this.subDetailBody), true)
        }
        return this.subDetailBody
    }

    private func copySubDetail(): Unit {
        let failure = copyPlainText(this.subDetailText())
        this.notify(if (failure.size == 0) { tf("common.copied", [tr("pubsub.copy.label")]) } else { tf("common.copyFailed", [tr("pubsub.copy.label"), failure]) })
    }

    private func refreshSubLabels(): Unit {
        let labels = ArrayList<String>()
        let keys = ArrayList<String>()
        let kinds = ArrayList<String>()
        let names = ArrayList<String>()
        for (item in this.subscriptions.all()) {
            labels.add(if (item.kind == SUB_PATTERN) { tr("pubsub.patternPrefix") + item.name } else { item.name })
            keys.add(item.key())
            kinds.add(item.kind)
            names.add(item.name)
        }
        this.subLabels = labels
        this.subKeys = keys
        this.subKinds = kinds
        this.subNames = names
    }

    private func subscribeChannel(): Unit {
        let name = this.subInput.trimAscii()
        if (name.size == 0) {
            return
        }
        let kind = if (this.subPatternMode) { SUB_PATTERN } else { SUB_EXACT }
        if (this.subscriptions.add(kind, name)) {
            let problem = this.pubsub.subscribe(kind, name)
            this.subStatus = if (problem.size > 0) { problem } else { tf("pubsub.subscribed", [name]) }
            saveSubscriptionsForKey(this.subscriptionKey, this.subscriptions.all())
            this.refreshSubLabels()
            this.ensureTick()
        }
        this.subInput = ""
    }

    private func unsubscribeAt(index: Int64): Unit {
        if (index < 0 || index >= this.subNames.size) {
            return
        }
        let kind = this.subKinds[index]
        let name = this.subNames[index]
        this.subscriptions.remove(kind, name)
        this.pubsub.unsubscribe(kind, name)
        saveSubscriptionsForKey(this.subscriptionKey, this.subscriptions.all())
        this.refreshSubLabels()
        this.subStatus = tf("pubsub.unsubscribed", [name])
    }

    private func toggleSubPause(): Unit {
        this.subPaused = !this.subPaused
        if (!this.subPaused) {
            this.subPausedCount = 0
            this.rebuildSubMessages()
        }
    }

    private func setSubUnread(value: Int64): Unit {
        if (this.subUnread != value) {
            this.subUnread = value
        }
        AppStorage.setOrCreate<Int64>("subUnread", value)
    }

    /** PubSubPane 频道视图变化：消息视图可见即视为已读。 */
    private func handleSubChannelView(view: String): Unit {
        this.subChannelView = view
        if (view == "messages") {
            this.setSubUnread(0)
        }
    }

    private func switchPubTab(tab: String): Unit {
        this.pubTab = tab
        if (tab == "stream" && this.streamKeyLabels.size == 0) {
            this.loadStreamKeys()
        }
    }

    private func loadStreamKeys(): Unit {
        if (!this.conn.connected) {
            this.streamStatus = tr("conn.state.disconnected")
            return
        }
        this.submitTask("stream:keys", { =>
            this.pendingStreamStats = this.conn.streamKeyStats(100)
            return "OK"
        })
    }

    private func applyStreamKeys(): Unit {
        let labels = ArrayList<String>()
        let names = ArrayList<String>()
        for (stat in this.pendingStreamStats) {
            labels.add(stat.name + "  · len " + stat.len.toString() + "  · groups " + stat.groups.toString())
            names.add(stat.name)
        }
        this.streamKeyLabels = labels
        this.streamNames = names
        this.streamStatus = tf("stream.status.keys", [this.pendingStreamStats.size.toString()])
    }

    private func selectStreamAt(index: Int64): Unit {
        if (index < 0 || index >= this.streamNames.size) {
            return
        }
        this.streamSelected = this.streamNames[index]
        this.streamKeyInput = this.streamSelected
        this.streamRaw = ArrayList<StreamEntry>()
        this.streamLastId = ""
        this.streamGroups = ArrayList<ConsumerGroup>()
        this.streamPending = ArrayList<PendingEntry>()
        this.streamSelectedGroup = ""
        this.streamGroupStatus = ""
        this.loadStreamPage(false)
    }

    private func loadStreamPage(more: Bool): Unit {
        let key = this.streamSelected
        if (key.size == 0) {
            return
        }
        let start = if (more && this.streamLastId.size > 0) { this.streamLastId } else { "-" }
        this.submitTask("stream:entries", { =>
            this.pendingStreamEntries = this.conn.streamEntries(key, start, "+", 50)
            this.pendingStreamMore = more
            if (!more) {
                this.pendingStreamGroupCount = this.conn.streamGroupCount(key)
            }
            return "OK"
        })
    }

    private func applyStreamEntries(): Unit {
        let incoming = this.pendingStreamEntries
        let merged = if (this.pendingStreamMore) {
            mergeNewEntries(this.streamRaw.toArray(), incoming)
        } else {
            incoming
        }
        this.streamRaw = ArrayList<StreamEntry>()
        for (entry in merged) {
            this.streamRaw.add(entry)
        }
        if (incoming.size > 0) {
            this.streamLastId = incoming[incoming.size - 1].id
        }
        this.streamCanMore = incoming.size >= 50
        this.rebuildStreamLines()
        this.streamStatus = tf("stream.status.loaded", [this.streamRaw.size.toString(), this.pendingStreamGroupCount.toString()])
        if (!this.pendingStreamMore && this.streamGroups.size == 0 && this.streamSelected.size > 0) {
            this.refreshStreamGroups()
        }
    }

    private func rebuildStreamLines(): Unit {
        let lines = ArrayList<String>()
        // 倒序展示：时间线按 ID 从新到旧排，最新一条固定在顶部，
        // 定时跟随追进来的新条目不需要滚动就落在可视范围内。
        let ordered = ArrayList<StreamEntry>()
        for (entry in this.streamRaw) {
            ordered.add(entry)
        }
        let arr = ordered.toArray()
        sort(arr, by: streamEntryNewerFirst, stable: true, descending: false)
        for (entry in arr) {
            var fields = ""
            for (pair in entry.fields) {
                if (pair.size >= 2) {
                    if (fields.size > 0) {
                        fields = fields + "  "
                    }
                    fields = fields + pair[0] + "=" + pair[1]
                }
            }
            lines.add(entry.id + "  " + fields)
        }
        this.streamEntries = lines
    }

    private func parseStreamFields(text: String): Array<FieldPair> {
        let pairs = ArrayList<FieldPair>()
        for (token in text.split(" ")) {
            let part = token.trimAscii()
            if (part.size == 0) {
                continue
            }
            let eq = part.toRuneArray()
            var pos: Int64 = -1
            var i: Int64 = 0
            while (i < eq.size) {
                if (eq[i] == r'=') {
                    pos = i
                    break
                }
                i += 1
            }
            if (pos <= 0) {
                continue
            }
            let fieldBuilder = StringBuilder()
            var k: Int64 = 0
            while (k < pos) {
                fieldBuilder.append(eq[k])
                k += 1
            }
            let valueBuilder = StringBuilder()
            k = pos + 1
            while (k < eq.size) {
                valueBuilder.append(eq[k])
                k += 1
            }
            pairs.add(FieldPair(fieldBuilder.toString(), valueBuilder.toString()))
        }
        return pairs.toArray()
    }

    private func xaddStream(): Unit {
        let key = if (this.streamKeyInput.trimAscii().size > 0) { this.streamKeyInput.trimAscii() } else { this.streamSelected }
        let fields = this.parseStreamFields(this.streamFields)
        let problem = validateXadd(key, fieldPairsToArgs(fields))
        if (problem.size > 0) {
            this.streamStatus = problem
            // 状态行在值区顶部，键盘/滚动时看不到；按钮在底部，必须用 toast 反馈。
            this.notify(problem)
            return
        }
        let command = xaddCommand(key, fieldPairsToArgs(fields))
        this.submitTask("stream:xadd", { =>
            this.pendingStreamStatus = this.conn.executeArrayCommand(command)
            return "OK"
        })
    }

    private func applyStreamXadd(): Unit {
        let reply = this.pendingStreamStatus
        if (reply.startsWith("ERR")) {
            this.streamStatus = reply
            this.notify(reply)
            return
        }
        this.streamStatus = tf("stream.status.appended", [reply])
        this.notify(tf("stream.notify.appended", [reply]))
        this.streamFields = ""
        if (this.streamSelected.size > 0) {
            this.loadStreamPage(false)
        } else {
            this.loadStreamKeys()
        }
    }

    /** 请求 XINFO GROUPS；action 区分普通刷新与操作后的静默刷新。 */
    private func requestStreamGroups(action: String): Unit {
        if (!this.conn.connected) {
            this.streamGroupStatus = tr("conn.state.disconnected")
            return
        }
        let key = this.streamSelected
        if (key.size == 0) {
            this.streamGroupStatus = tr("stream.group.selectKeyFirst")
            return
        }
        this.submitTask("stream:groups", { =>
            let cmd: Array<String> = ["XINFO", "GROUPS", key]
            let reply = this.conn.runCommandResp(cmd)
            this.pendingGroupAction = action
            if (respIsError(reply)) {
                this.pendingGroupErr = respErrorText(reply)
                this.pendingGroupsOut = ArrayList<ConsumerGroup>()
            } else {
                this.pendingGroupErr = ""
                let out = ArrayList<ConsumerGroup>()
                for (item in parseConsumerGroups(reply)) {
                    out.add(item)
                }
                this.pendingGroupsOut = out
            }
            return "OK"
        })
    }

    private func refreshStreamGroups(): Unit {
        this.requestStreamGroups("groups")
    }

    private func refreshStreamGroupsQuiet(): Unit {
        this.requestStreamGroups("groups-after")
    }

    private func streamGroupExists(name: String): Bool {
        for (g in this.streamGroups) {
            if (g.name == name) {
                return true
            }
        }
        return false
    }

    private func selectStreamGroup(name: String): Unit {
        if (name.size == 0) {
            return
        }
        this.streamSelectedGroup = name
        this.loadStreamPendingGroup(name)
    }

    private func loadStreamPendingGroup(group: String): Unit {
        if (!this.conn.connected) {
            this.streamGroupStatus = tr("conn.state.disconnected")
            return
        }
        let key = this.streamSelected
        if (key.size == 0 || group.size == 0) {
            this.streamGroupStatus = tr("stream.group.selectKeyAndGroup")
            return
        }
        this.submitTask("stream:groups", { =>
            let cmd: Array<String> = ["XPENDING", key, group, "-", "+", "10"]
            let reply = this.conn.runCommandResp(cmd)
            this.pendingGroupAction = "pending"
            this.pendingGroupTarget = group
            if (respIsError(reply)) {
                this.pendingGroupErr = respErrorText(reply)
                this.pendingPendingOut = ArrayList<PendingEntry>()
            } else {
                this.pendingGroupErr = ""
                let out = ArrayList<PendingEntry>()
                for (item in parsePendingEntries(reply)) {
                    out.add(item)
                }
                this.pendingPendingOut = out
            }
            return "OK"
        })
    }

    private func groupActionErrorKey(action: String): String {
        if (action == "create") {
            return "stream.group.err.create"
        }
        if (action == "destroy") {
            return "stream.group.err.destroy"
        }
        if (action == "ack") {
            return "stream.group.err.ack"
        }
        if (action == "claim") {
            return "stream.group.err.claim"
        }
        if (action == "read") {
            return "stream.group.err.read"
        }
        if (action == "pending") {
            return "stream.group.err.pending"
        }
        return "stream.group.err.refresh"
    }

    private func applyGroupReply(): Unit {
        let action = this.pendingGroupAction
        if (this.pendingGroupErr.size > 0) {
            this.streamGroupStatus = tf(this.groupActionErrorKey(action), [this.pendingGroupErr])
            return
        }
        if (action == "groups" || action == "groups-after") {
            this.streamGroups = this.pendingGroupsOut
            this.pendingStreamGroupCount = this.streamGroups.size
            if (!this.streamGroupExists(this.streamSelectedGroup)) {
                this.streamSelectedGroup = if (this.streamGroups.size > 0) { this.streamGroups[0].name } else { "" }
                this.streamPending = ArrayList<PendingEntry>()
            }
            if (action == "groups") {
                this.streamGroupStatus = tf("stream.group.status.groups", [this.streamGroups.size.toString()])
            }
            if (this.streamSelected.size > 0) {
                this.streamStatus = tf("stream.status.loaded", [this.streamRaw.size.toString(), this.streamGroups.size.toString()])
            }
            if (this.followPendingAfterGroups.size > 0) {
                let target = this.followPendingAfterGroups
                this.followPendingAfterGroups = ""
                if (this.streamGroupExists(target)) {
                    this.loadStreamPendingGroup(target)
                }
            }
            return
        }
        if (action == "pending") {
            this.streamPending = this.pendingPendingOut
            this.streamSelectedGroup = this.pendingGroupTarget
            return
        }
        if (action == "create") {
            this.streamGroupInput = ""
            this.streamSelectedGroup = this.pendingGroupTarget
            this.streamPending = ArrayList<PendingEntry>()
            this.streamGroupStatus = tf("stream.group.created", [this.pendingGroupTarget])
            this.refreshStreamGroupsQuiet()
            return
        }
        if (action == "destroy") {
            let name = this.pendingGroupTarget
            this.streamPending = ArrayList<PendingEntry>()
            this.streamSelectedGroup = ""
            this.streamGroupStatus = if (this.pendingGroupCount > 0) {
                tf("stream.group.deleted", [name])
            } else {
                tf("stream.group.missing", [name])
            }
            this.refreshStreamGroupsQuiet()
            return
        }
        if (action == "ack") {
            this.applyAckPending()
            return
        }
        if (action == "claim") {
            this.applyClaimPending()
            return
        }
        if (action == "read") {
            this.applyReadGroup()
            return
        }
    }

    private func applyAckPending(): Unit {
        let id = this.pendingGroupTarget
        let removed = this.pendingGroupCount
        if (removed > 0) {
            let groupName = this.streamSelectedGroup
            let nextPending = ArrayList<PendingEntry>()
            for (p in this.streamPending) {
                if (p.id != id) {
                    nextPending.add(p)
                }
            }
            this.streamPending = nextPending
            let nextGroups = ArrayList<ConsumerGroup>()
            for (g in this.streamGroups) {
                if (g.name == groupName) {
                    let remaining = if (g.pending >= removed) { g.pending - removed } else { 0 }
                    nextGroups.add(ConsumerGroup(g.name, g.consumers, remaining, g.lag))
                } else {
                    nextGroups.add(g)
                }
            }
            this.streamGroups = nextGroups
        }
        this.streamGroupStatus = if (removed > 0) { tf("stream.group.acked", [id]) } else { tf("stream.group.notPending", [id]) }
    }

    private func applyClaimPending(): Unit {
        let id = this.pendingGroupTarget
        let consumer = this.pendingGroupConsumer
        var found = false
        let next = ArrayList<PendingEntry>()
        for (p in this.streamPending) {
            if (p.id == id) {
                found = true
                next.add(PendingEntry(p.id, consumer, 0, p.deliveries + 1))
            } else {
                next.add(p)
            }
        }
        if (this.pendingGroupCount > 0) {
            this.streamPending = next
            this.streamGroupStatus = tf("stream.group.claimed", [id, consumer])
        } else if (found) {
            this.streamGroupStatus = tr("stream.group.claimIdleShort")
        } else {
            this.streamGroupStatus = tr("stream.group.claimGone")
        }
    }

    private func applyReadGroup(): Unit {
        let groupName = this.pendingGroupTarget
        let read = this.pendingReadOut
        if (read.size > 0) {
            let merged = mergeNewEntries(this.streamRaw.toArray(), read)
            this.streamRaw = ArrayList<StreamEntry>()
            for (entry in merged) {
                this.streamRaw.add(entry)
            }
            this.rebuildStreamLines()
        }
        let kind = if (this.pendingReadNew) { tr("stream.group.readKindNew") } else { tr("stream.group.readKindPending") }
        this.streamGroupStatus = if (read.size > 0) {
            tf("stream.group.readDone", [read.size.toString(), kind])
        } else {
            tr("stream.group.readEmpty")
        }
        this.followPendingAfterGroups = groupName
        this.refreshStreamGroupsQuiet()
    }

    private func createStreamGroup(): Unit {
        let group = this.streamGroupInput.trimAscii()
        if (group.size == 0) {
            this.streamGroupStatus = tr("stream.group.needGroupName")
            return
        }
        if (this.streamSelected.size == 0) {
            this.streamGroupStatus = tr("stream.group.selectKeyFirst")
            return
        }
        if (!this.conn.connected) {
            this.streamGroupStatus = tr("conn.state.disconnected")
            return
        }
        if (this.readOnly) {
            this.streamGroupStatus = tr("stream.group.readOnly")
            return
        }
        let key = this.streamSelected
        this.submitTask("stream:groups", { =>
            let reply = this.conn.runCommandResp(xgroupCreateCommand(key, group))
            this.pendingGroupAction = "create"
            this.pendingGroupTarget = group
            this.pendingGroupErr = if (respIsError(reply)) { respErrorText(reply) } else { "" }
            this.pendingGroupCount = 0
            return "OK"
        })
    }

    private func destroyStreamGroup(group: String): Unit {
        if (group.size == 0) {
            return
        }
        if (this.streamSelected.size == 0) {
            this.streamGroupStatus = tr("stream.group.selectKeyFirst")
            return
        }
        if (!this.conn.connected) {
            this.streamGroupStatus = tr("conn.state.disconnected")
            return
        }
        if (this.readOnly) {
            this.streamGroupStatus = tr("stream.group.readOnly")
            return
        }
        let key = this.streamSelected
        this.submitTask("stream:groups", { =>
            let reply = this.conn.runCommandResp(xgroupDestroyCommand(key, group))
            this.pendingGroupAction = "destroy"
            this.pendingGroupTarget = group
            if (respIsError(reply)) {
                this.pendingGroupErr = respErrorText(reply)
                this.pendingGroupCount = 0
            } else {
                this.pendingGroupErr = ""
                this.pendingGroupCount = respIntOf(reply)
            }
            return "OK"
        })
    }

    private func ackStreamPending(id: String): Unit {
        let group = this.streamSelectedGroup
        if (group.size == 0 || id.size == 0) {
            this.streamGroupStatus = tr("stream.group.needGroupAndMessage")
            return
        }
        if (!this.conn.connected) {
            this.streamGroupStatus = tr("conn.state.disconnected")
            return
        }
        if (this.readOnly) {
            this.streamGroupStatus = tr("stream.group.readOnly")
            return
        }
        let key = this.streamSelected
        this.submitTask("stream:groups", { =>
            let reply = this.conn.runCommandResp(xackCommand(key, group, id))
            this.pendingGroupAction = "ack"
            this.pendingGroupTarget = id
            if (respIsError(reply)) {
                this.pendingGroupErr = respErrorText(reply)
                this.pendingGroupCount = 0
            } else {
                this.pendingGroupErr = ""
                this.pendingGroupCount = respIntOf(reply)
            }
            return "OK"
        })
    }

    private func claimStreamPending(id: String): Unit {
        let group = this.streamSelectedGroup
        let consumer = if (this.streamConsumerInput.trimAscii().size > 0) {
            this.streamConsumerInput.trimAscii()
        } else {
            "default"
        }
        if (group.size == 0 || id.size == 0) {
            this.streamGroupStatus = tr("stream.group.needGroupAndMessage")
            return
        }
        let hint = validateConsumerName(consumer)
        if (hint.size > 0) {
            this.streamGroupStatus = hint
            return
        }
        if (!this.conn.connected) {
            this.streamGroupStatus = tr("conn.state.disconnected")
            return
        }
        if (this.readOnly) {
            this.streamGroupStatus = tr("stream.group.readOnly")
            return
        }
        let key = this.streamSelected
        let ids: Array<String> = [id]
        this.submitTask("stream:groups", { =>
            let reply = this.conn.runCommandResp(xclaimCommand(key, group, consumer, STREAM_CLAIM_IDLE_MS, ids))
            this.pendingGroupAction = "claim"
            this.pendingGroupTarget = id
            this.pendingGroupConsumer = consumer
            if (respIsError(reply)) {
                this.pendingGroupErr = respErrorText(reply)
                this.pendingGroupCount = 0
            } else {
                this.pendingGroupErr = ""
                this.pendingGroupCount = Int64(respItemsOf(reply).size)
            }
            return "OK"
        })
    }

    private func readStreamGroup(newMessages: Bool): Unit {
        let group = this.streamSelectedGroup
        let consumer = if (this.streamConsumerInput.trimAscii().size > 0) {
            this.streamConsumerInput.trimAscii()
        } else {
            "default"
        }
        if (group.size == 0) {
            this.streamGroupStatus = tr("stream.group.needGroup")
            return
        }
        let hint = validateConsumerName(consumer)
        if (hint.size > 0) {
            this.streamGroupStatus = hint
            return
        }
        if (this.streamSelected.size == 0) {
            this.streamGroupStatus = tr("stream.group.selectKeyFirst")
            return
        }
        if (!this.conn.connected) {
            this.streamGroupStatus = tr("conn.state.disconnected")
            return
        }
        if (this.readOnly) {
            this.streamGroupStatus = tr("stream.group.readOnly")
            return
        }
        let key = this.streamSelected
        this.submitTask("stream:groups", { =>
            let reply = this.conn.runCommandResp(xreadGroupCommand(key, group, consumer, 0, newMessages))
            this.pendingGroupAction = "read"
            this.pendingGroupTarget = group
            this.pendingGroupConsumer = consumer
            this.pendingReadNew = newMessages
            if (respIsError(reply)) {
                this.pendingGroupErr = respErrorText(reply)
                this.pendingReadOut = Array<StreamEntry>()
            } else {
                this.pendingGroupErr = ""
                this.pendingReadOut = parseStreamReadEntries(reply)
            }
            return "OK"
        })
    }

    private func publishMessage(): Unit {
        let channel = this.pubChannel.trimAscii()
        let payload = this.pubPayload
        let problem = validatePublish(channel, payload)
        if (problem.size > 0) {
            this.subStatus = problem
            // 发布条在页面底部，校验失败只写顶部状态行看不到，toast 同步提示。
            this.notify(problem)
            return
        }
        this.pendingPublishChannel = channel
        this.pendingPublishPayload = payload
        this.submitTask("pubsub:publish", { =>
            let args = ArrayList<String>()
            args.add(channel)
            args.add(payload)
            let reply = this.conn.run("PUBLISH", args)
            if (reply.startsWith("ERR")) {
                return "ERR|" + reply
            }
            return "OK|" + reply
        })
    }

    private func applyPublish(value: String): Unit {
        if (value.startsWith("ERR|")) {
            this.subStatus = value["ERR|".size..]
            this.notify(this.subStatus)
            return
        }
        let receivers = parseCount(value["OK|".size..])
        let receipt = PublishReceipt(this.pendingPublishChannel, this.pendingPublishPayload, receivers, this.timeText())
        let next = rememberPublish(this.publishLog.toArray(), receipt, 5)
        this.publishLog = ArrayList<PublishReceipt>()
        for (item in next) {
            this.publishLog.add(item)
        }
        let lines = ArrayList<String>()
        for (item in this.publishLog) {
            lines.add(item.summary() + " · " + item.detail())
        }
        this.pubReceipts = lines
        this.subStatus = tf("pubsub.publishedTo", [this.pendingPublishChannel, receivers.toString()])
        this.notify(this.subStatus)
        this.pubPayload = ""
        this.logEvent("I", "data", this.subStatus)
    }

    private func runCommand(): Unit {
        let line = this.cmdText.trimAscii()
        if (line.size == 0) {
            return
        }
        this.cmdText = ""
        this.suggestions = ArrayList<String>()
        let split = splitCommand(line)
        if (split.error.size == 0 && this.dangerConfirm != "off" &&
            needsConfirm(split.args, this.dangerConfirm, false)) {
            if (this.pendingDangerCommand != line) {
                this.pendingDangerCommand = line
                this.appendConsole(ConsoleLine("> " + line, "cmd", 0))
                this.appendConsole(ConsoleLine(tr("console.dangerConfirm"), "warn", 0))
                return
            }
            this.pendingDangerCommand = ""
        } else {
            this.pendingDangerCommand = ""
        }
        if (!this.conn.connected) {
            this.appendConsole(ConsoleLine("> " + line, "cmd", 0))
            this.appendConsole(ConsoleLine(tr("conn.state.disconnected"), "err", 0))
            return
        }
        this.submitTask("console:run", { =>
            let execution = consoleRun(line, { args => this.conn.runCommandResp(args) }, this.readOnly)
            this.pendingConsole = Some(execution)
            this.pendingConsoleLine = line
            return "OK"
        })
    }

    private func applyConsoleRun(): Unit {
        match (this.pendingConsole) {
            case Some(execution) =>
                var hasCommand = false
                for (item in execution.lines) {
                    if (item.kind == "cmd") {
                        hasCommand = true
                    }
                }
                if (!hasCommand) {
                    this.appendConsole(ConsoleLine("> " + this.pendingConsoleLine, "cmd", 0))
                }
                for (item in execution.lines) {
                    this.appendConsole(item)
                }
                this.appendConsole(ConsoleLine(tf("console.elapsed", [execution.elapsedMs.toString()]), "note", 0))
                if (execution.ok) {
                    this.recordCommand(this.pendingConsoleLine)
                    let split = splitCommand(this.pendingConsoleLine)
                    if (split.error.size == 0 && split.args.size == 2 &&
                        commandName(split.args) == "SELECT") {
                        let db = parseCount(split.args[1])
                        if (db >= 0) {
                            this.syncConsoleDb(db)
                        }
                    }
                }
            case None => ()
        }
        this.history = pushHistory(this.history, this.pendingConsoleLine)
        this.persistSetting(KEY_CONSOLE_HISTORY, encodeHistory(this.history))
    }

    private func syncConsoleDb(db: Int64): Unit {
        this.dbText = db.toString()
        let profile = ConnProfile("", this.host.trimAscii(), parsePortText(this.port), db, this.password)
        this.setConnState(KIND_CONN_CONNECTED, profile.label())
        this.detailText = "${this.conn.serverSummary()} · keys=${this.conn.dbsize()}"
        this.loadServerInfo()
        this.scanFirst()
    }

    /** 命令行提示符：`dbN>`，命令回显按执行时的库号写入行文本。 */
    private func consolePrompt(): String {
        return "db" + this.dbText.trimAscii() + ">"
    }

    private func appendConsole(item: ConsoleLine): Unit {
        let limit = if (this.consoleBufferLimit >= 1) { this.consoleBufferLimit } else { CONSOLE_BUFFER_DEFAULT }
        let keep = if (limit > 1) { limit - 1 } else { 1 }
        let next = ArrayList<ConsoleLine>()
        let start = if (this.consoleLines.size > keep) { this.consoleLines.size - keep } else { 0 }
        var i = start
        while (i < this.consoleLines.size) {
            next.add(this.consoleLines[i])
            i += 1
        }
        // 命令回显补 `dbN> ` 前缀，输出区看起来才是命令行；引擎若已带 `> ` 则先剥掉。
        var normalized = item
        if (item.kind == "cmd") {
            var body = item.text
            if (body.startsWith("> ")) {
                body = body[2..]
            }
            normalized = ConsoleLine(this.consolePrompt() + " " + body, item.kind, item.indent)
        }
        next.add(normalized)
        this.consoleLines = next
    }

    private func reuseHistory(line: String): Unit {
        this.cmdText = line
        this.refreshSuggestions(line)
    }

    /** 关闭值页返回键列表；选中态与预览字段一起清空，避免残留旧值。 */
    private func clearSelectedKey(): Unit {
        this.selectedKey = ""
        this.previewType = ""
        this.previewSize = ""
        this.previewBody = ""
        this.previewLines = ArrayList<RichLine>()
        this.previewNote = ""
        this.previewFormat = ""
        this.previewFormatIds = ArrayList<String>()
        this.previewFormatLabels = ArrayList<String>()
        this.previewCanLoadAll = false
        this.previewEditable = false
        this.previewRawType = ""
        this.previewTtl = ""
        this.previewEncoding = ""
        this.editText = ""
    }

    private func selectKey(key: String): Unit {
        this.previewSilent = false
        this.selectKeyInternal(key)
    }

    /** 自动刷新专用：不清空正文，读回内容签名一致时跳过重渲染，避免折叠区闪烁抖动。 */
    private func selectKeySilently(key: String): Unit {
        this.previewSilent = true
        this.selectKeyInternal(key)
    }

    private func selectKeyInternal(key: String): Unit {
        let keyChanged = key != this.selectedKey
        if (keyChanged) {
            this.valueViewTypeId = ""
            // 换键回到第一页；查询子串沿用（与参考版 PageRequest 保留 match 一致）。
            this.valuePageOffset = 0
        }
        this.selectedKey = key
        if (!this.previewSilent) {
            this.previewType = ""
            this.previewSize = ""
            this.previewBody = ""
            this.previewLines = ArrayList<RichLine>()
            this.previewNote = ""
            this.previewFormat = ""
            this.previewFormatIds = ArrayList<String>()
            this.previewFormatLabels = ArrayList<String>()
            this.previewCanLoadAll = false
            this.previewEditable = false
            this.previewRawType = ""
            this.previewTtl = ""
            this.previewEncoding = ""
            this.editText = ""
            this.valueStructured = false
            this.valueTypeId = ""
            this.valueColumns = ArrayList<String>()
            this.valueRows = ArrayList<ArrayList<String>>()
            this.valueRowIds = ArrayList<String>()
            this.valueText = ""
            this.valueNoteText = ""
            this.valueTotal = -1
            this.valueHasMore = false
        }
        this.submitTask("keys:preview", { =>
            let rawType = keyType(this.conn, key)
            this.pendingRawType = rawType
            let ttlArgs = ArrayList<String>()
            ttlArgs.add(key)
            let ttl = this.conn.run("TTL", ttlArgs).trimAscii()
            this.pendingTtl = keyTtlText(ttl)
            let encArgs = ArrayList<String>()
            encArgs.add("ENCODING")
            encArgs.add(key)
            let enc = this.conn.run("OBJECT", encArgs).trimAscii()
            this.pendingEncoding = if (enc.startsWith("ERR")) { "" } else { enc }
            if (isCollectionType(rawType)) {
                // 集合类型默认按自身读；若手选了同族视图（如 zset→geo）则带上 override。
                let ov = if (this.valueViewTypeId.size > 0 && this.valueViewTypeId != rawType &&
                    canSwitchView(rawType, this.valueViewTypeId)) {
                    this.valueViewTypeId
                } else {
                    ""
                }
                let isList = rawType == T_LIST
                let pageOffset = if (isList) { this.valuePageOffset } else { 0 }
                let loaded = loadCollectionValue(this.conn, key, rawType, ov,
                    valueMatchPattern(this.valueQuery), VALUE_PAGE_LIMIT, pageOffset)
                this.pendingStructured = true
                this.pendingValueTypeId = loaded.typeId
                this.pendingColumns = loaded.columns
                this.pendingRows = loaded.rows
                this.pendingRowIds = loaded.rowIds
                this.pendingValueText = loaded.text
                this.pendingValueNote = loaded.note
                this.pendingValueTotal = loaded.total
                this.pendingValueHasMore = loaded.hasMore
            } else if (this.valueViewTypeId.size > 0 && this.valueViewTypeId != rawType &&
                canSwitchView(rawType, this.valueViewTypeId)) {
                // 手动切换到同族视图（bitmap / hll / geo）：走类型处理器读原生列/行。
                let loaded = loadCollectionValue(this.conn, key, rawType, this.valueViewTypeId,
                    "", VALUE_PAGE_LIMIT, 0)
                this.pendingStructured = true
                this.pendingValueTypeId = loaded.typeId
                this.pendingColumns = loaded.columns
                this.pendingRows = loaded.rows
                this.pendingRowIds = loaded.rowIds
                this.pendingValueText = loaded.text
                this.pendingValueNote = loaded.note
                this.pendingValueTotal = loaded.total
                this.pendingValueHasMore = loaded.hasMore
            } else {
                let state = this.viewer.open(this.conn, key)
                this.pendingStructured = false
                this.pendingState = Some(state)
            }
            this.pendingSignature = this.computePendingSignature()
            return "OK"
        })
    }

    /** 把本轮读回的原始类型/正文/集合行压成内容签名，供自动刷新判断是否有变化。 */
    private func computePendingSignature(): String {
        var sig = this.pendingRawType + "|" + this.pendingTtl + "|" + this.pendingEncoding
        if (this.pendingStructured) {
            sig = sig + "|S|" + this.pendingValueTypeId + "|" + this.pendingValueTotal.toString()
            sig = sig + "|" + this.pendingValueNote + "|" + this.pendingValueText
            for (id in this.pendingRowIds) {
                sig = sig + "|" + id
            }
            for (row in this.pendingRows) {
                for (cell in row) {
                    sig = sig + "|" + cell
                }
            }
        } else {
            match (this.pendingState) {
                case Some(state) =>
                    sig = sig + "|T|" + state.format + "|" + state.total.toString() + "|" +
                        state.loaded.toString() + "|" + state.truncated.toString() + "|" + state.note +
                        "|" + state.text
                case None => sig = sig + "|N"
            }
        }
        return sig
    }

    /** 同族视图切换：string↔bitmap↔hll、zset↔geo，同一份字节换一种看法。 */
    private func switchValueView(target: String): Unit {
        if (target == this.valueViewCurrent) {
            return
        }
        this.valueViewTypeId = if (target == this.previewRawType) { "" } else { target }
        this.selectKey(this.selectedKey)
    }

    private func applyPreview(): Unit {
        let silent = this.previewSilent
        this.previewSilent = false
        if (silent && this.pendingSignature == this.valueSignature) {
            return
        }
        this.valueSignature = this.pendingSignature
        this.valueEpoch = this.valueEpoch + 1
        this.previewRawType = this.pendingRawType
        this.previewTtl = this.pendingTtl
        this.previewEncoding = this.pendingEncoding
        if (this.pendingStructured) {
            this.valueStructured = true
            this.valueTypeId = this.pendingValueTypeId
            this.valueColumns = this.pendingColumns
            this.valueRows = this.pendingRows
            this.valueRowIds = this.pendingRowIds
            this.valueText = this.pendingValueText
            this.valueNoteText = this.pendingValueNote
            this.valueTotal = this.pendingValueTotal
            this.valueHasMore = this.pendingValueHasMore
            this.previewType = this.pendingValueTypeId
            this.valueViewCurrent = this.pendingValueTypeId
            this.previewEditable = false
            this.editText = ""
            return
        }
        this.valueStructured = false
        match (this.pendingState) {
            case Some(state) => this.applyPreviewState(state)
            case None => ()
        }
    }

    private func applyPreviewState(state: FormatState): Unit {
        this.previewType = valueSummary(state)
        this.previewSize = tf("value.size.bytes", [formatBytes(state.total)])
        this.previewBody = valueBody(state)
        let lineList = ArrayList<RichLine>()
        for (line in state.lines) {
            lineList.add(line)
        }
        this.previewLines = lineList
        this.previewNote = valueNote(state)
        this.previewFormat = state.format
        this.previewFormatIds = valueFormatIds(state)
        this.previewFormatLabels = valueFormatLabels(state)
        this.previewCanLoadAll = state.canLoadAll
        this.previewRawType = this.pendingRawType
        this.previewTtl = this.pendingTtl
        this.previewEncoding = this.pendingEncoding
        this.valueViewCurrent = this.pendingRawType
        this.previewEditable = this.pendingRawType == "string" && !state.truncated
        // 编辑入口必须拿库里的原文，而不是当前视图的格式化文本（JSON/YAML 切换后尤其关键）。
        this.editText = if (this.previewEditable) { valueRawText(state) } else { "" }
    }

    /** 集合类型行级写：新增 / 修改 / 删除统一走引擎写计划，成功后重载值页。 */
    private func doValueWrite(kind: String, field: String, value: String, lat: String, indexText: String,
        rowId: String): Unit {
        if (this.selectedKey.size == 0) {
            return
        }
        let key = this.selectedKey
        let typeId = this.valueTypeId
        let readOnly = this.readOnly
        this.submitTask("keys:value:write", { =>
            let op = WriteOp(kind, key)
            op.field = field
            op.value = value
            op.lat = lat
            op.index = if (indexText.size > 0) { parseCount(indexText) } else { -1 }
            if (typeId == T_ZSET && (kind == W_ADD || kind == W_UPDATE)) {
                // zset 的分值走 op.score，成员走 op.field。
                op.score = value
            }
            let guard = guardWrite(readOnly, typeId, op)
            if (guard.size > 0) {
                return guard
            }
            match (handlerFor(typeId, false)) {
                case Some(handler) =>
                    let outcome = ValueWriter(readOnly).apply(handler, op, ConnCommandExecutor(this.conn))
                    if (outcome.ok) {
                        return ""
                    }
                    return outcome.message
                case None => return tr("ui.err.editUnsupported")
            }
        })
    }

    /** 删除当前键：DEL 成功后关闭值页并重扫列表。 */
    private func deleteSelectedKey(): Unit {
        if (this.selectedKey.size == 0 || this.readOnly) {
            return
        }
        let key = this.selectedKey
        this.confirmThen(tf("key.confirm.delete", [key]), { => this.doDeleteKey(key) })
    }

    private func doDeleteKey(key: String): Unit {
        this.pendingDeletedKey = key
        this.submitTask("keys:delete", { =>
            let args = ArrayList<String>()
            args.add(key)
            return this.conn.run("DEL", args)
        })
    }

    /** 键列表左滑删除某个具体键（带确认）。 */
    private func deleteKeyAt(key: String): Unit {
        if (this.readOnly) {
            this.notify(tr("ui.notify.readOnlyDelete"))
            return
        }
        this.confirmThen(tf("key.confirm.delete", [key]), { => this.doDeleteKey(key) })
    }

    /** 树模式左滑删除文件夹：删除该前缀下所有键（带确认）。 */
    private func deletePrefixAsk(prefix: String): Unit {
        if (this.readOnly) {
            this.notify(tr("ui.notify.readOnlyDelete"))
            return
        }
        this.confirmThen(tf("key.confirm.deletePrefix", [prefix]), { => this.submitTask("keys:deletePrefix", { => this.runDeletePrefix(prefix) }) })
    }

    private func runDeletePrefix(prefix: String): String {
        let pattern = prefix + "*"
        var cursor = "0"
        var total: Int64 = 0
        var guard: Int64 = 0
        var error = ""
        var done = false
        while (!done) {
            let page = scanKeysLoop(this.conn, pattern, cursor, 200, 100)
            if (page.error.size > 0) {
                error = page.error
                done = true
            } else {
                var i: Int64 = 0
                while (i < page.keys.size) {
                    let args = ArrayList<String>()
                    var j: Int64 = 0
                    while (j < 20 && i < page.keys.size) {
                        args.add(page.keys[i])
                        i += 1
                        j += 1
                    }
                    let reply = this.conn.run("DEL", args)
                    if (reply.startsWith("ERR")) {
                        error = reply
                        done = true
                        break
                    }
                    total += parseCount(reply.trimAscii())
                }
                cursor = page.cursor
                if (cursor == "0" || cursor.size == 0) {
                    done = true
                }
            }
            guard += 1
            if (guard > 100000) {
                done = true
            }
        }
        return if (error.size > 0) { "ERR|" + error } else { "OK|" + total.toString() }
    }

    private func applyDeletePrefix(value: String): Unit {
        if (value.startsWith("ERR")) {
            this.notify(tr("ui.notify.batchDeleteFailed"))
            this.scanFirst()
            return
        }
        let parts = value.split("|")
        let count = if (parts.size >= 2) { parseCount(parts[1]) } else { 0 }
        this.notify(tf("key.notify.deleted", [count.toString()]))
        this.clearSelectedKey()
        this.scanFirst()
    }

    private func applyDeleteKey(value: String): Unit {
        if (value.startsWith("ERR")) {
            this.previewNote = tf("ui.note.deleteFailed", [value])
            this.notify(tr("ui.notify.deleteFailed"))
            return
        }
        let removed = value.trimAscii()
        this.viewer.forgetKey(this.pendingDeletedKey)
        this.pendingDeletedKey = ""
        this.previewNote = if (removed == "1") { tr("key.note.deletedRescan") } else { tr("key.note.missingRescan") }
        this.notify(if (removed == "1") { tr("key.notify.deletedOne") } else { tr("key.notify.missing") })
        this.clearSelectedKey()
        this.scanFirst()
    }

    private func toggleReadOnly(): Unit {
        this.readOnly = !this.readOnly
        this.setConnState(if (this.readOnly) { KIND_CONN_READONLY } else { KIND_CONN_WRITABLE }, "")
        if (this.conn.connected) {
            this.conn.setReadOnly(this.readOnly)
        }
    }

    private func saveEditedValue(): Unit {
        if (!this.previewEditable || this.selectedKey.size == 0) {
            return
        }
        let key = this.selectedKey
        let value = this.editText
        let readOnly = this.readOnly
        this.submitTask("keys:preview:save", { =>
            let problem = writeStringValue(this.conn, key, value, readOnly)
            if (problem.size > 0) {
                return problem
            }
            return "OK"
        })
    }

    /** 视图切换只重渲染已加载字节，不发任何服务端命令。 */
    private func switchPreviewFormat(formatId: String): Unit {
        if (this.selectedKey.size == 0) {
            return
        }
        this.applyPreviewState(this.viewer.switchTo(formatId))
    }

    private func loadAllPreview(): Unit {
        if (this.selectedKey.size == 0) {
            return
        }
        this.submitTask("keys:preview:loadall", { =>
            let state = this.viewer.loadAll()
            this.pendingState = Some(state)
            return "OK"
        })
    }

    private func dropProfile(profile: ConnProfile): Unit {
        removeCredential(credentialRef(profile))
        this.profiles = removeProfile(this.profiles, profile)
        saveProfiles(this.profiles)
        this.refreshProfileLabels()
    }

    /** 按索引删除单个连接（复制品与原连接地址相同，必须按索引精确删一条）。 */
    private func dropProfileAt(index: Int64): Unit {
        if (index < 0 || index >= this.profiles.size) {
            return
        }
        let target = this.profiles[index]
        removeCredential(credentialRef(target))
        let next = ArrayList<ConnProfile>()
        var i: Int64 = 0
        for (p in this.profiles) {
            if (i != index) {
                next.add(p)
            }
            i += 1
        }
        this.profiles = next
        saveProfiles(this.profiles)
        this.refreshProfileLabels()
        this.notify(tf("ui.notify.deleted", [target.displayName()]))
    }

    /** 把连接档案映射成展示标签，供 ConnPane 子组件按下标回调。 */
    private func refreshProfileLabels(): Unit {
        let labels = ArrayList<String>()
        for (profile in this.profiles) {
            labels.add(profile.label())
        }
        this.profileLabels = labels
        this.refreshConnRows()
    }

    private func refreshConnRows(): Unit {
        let labels = ArrayList<String>()
        let groups = ArrayList<String>()
        let descs = ArrayList<String>()
        let topologies = ArrayList<String>()
        let tlsFlags = ArrayList<Bool>()
        let pendingFlags = ArrayList<Bool>()
        for (profile in this.profiles) {
            labels.add(profile.displayName())
            groups.add(profile.group)
            descs.add(profile.describe())
            topologies.add(profile.topology)
            tlsFlags.add(profile.tlsEnabled)
            pendingFlags.add(profile.credentialPending)
        }
        this.connRowsList = buildConnRows(labels, groups, this.folders, this.collapsedGroups, descs: descs,
            topologies: topologies, tlsFlags: tlsFlags, pendingFlags: pendingFlags)
        // 行列表只含展开分组里的条目；头部计数要显示档案总数，否则折叠后会出现「连接 0」。
        this.connProfileTotal = this.profiles.size
    }

    /** 统一 toast 提示。 */
    private func notify(message: String): Unit {
        getUIContext().getPromptAction().showToast(ShowToastOptions(message: message, duration: 1500))
    }

    /** 统一二次确认：确认后执行 action，取消则不执行。 */
    private func confirmThen(message: String, action: () -> Unit): Unit {
        this.confirmText = message
        this.pendingConfirm = Some(action)
        this.confirmOpen = true
    }

    private func resolveConfirm(ok: Bool): Unit {
        this.confirmOpen = false
        match (this.pendingConfirm) {
            case Some(action) =>
                this.pendingConfirm = None
                if (ok) {
                    action()
                }
            case None => ()
        }
    }

    /** 复制连接：置顶 + 名称 _Copy。 */
    private func copyEntry(index: Int64): Unit {
        if (index < 0 || index >= this.profiles.size) {
            return
        }
        let names = ArrayList<String>()
        for (p in this.profiles) {
            names.add(p.displayName())
        }
        let duplicated = duplicateConnProfile(this.profiles[index], names)
        let next = ArrayList<ConnProfile>()
        next.add(duplicated)
        for (p in this.profiles) {
            next.add(p)
        }
        this.profiles = next
        saveProfiles(this.profiles)
        this.refreshProfileLabels()
        this.notify(tf("ui.notify.copied", [duplicated.displayName()]))
    }

    private func folderExists(path: String): Bool {
        for (folder in this.folders) {
            if (folder == path) {
                return true
            }
        }
        return false
    }

    /** 同父级下生成不重名的子文件夹路径（A_Copy / A_Copy2…）。 */
    private func uniqueChildFolder(parent: String, base: String): String {
        var candidate = folderPathJoin(parent, base + "_Copy")
        if (!this.folderExists(candidate)) {
            return candidate
        }
        var n: Int64 = 2
        while (true) {
            candidate = folderPathJoin(parent, base + "_Copy" + n.toString())
            if (!this.folderExists(candidate)) {
                return candidate
            }
            n += 1
        }
        return candidate
    }

    private func expandFolder(path: String): Unit {
        if (path.size == 0) {
            return
        }
        for (item in this.collapsedGroups) {
            if (item == path) {
                return
            }
        }
        this.collapsedGroups.add(path)
        saveCollapsed(this.collapsedGroups)
    }

    /** 复制文件夹：仅空壳 _Copy，挂在同级。 */
    private func copyFolder(name: String): Unit {
        let parent = folderPathParent(name)
        let newName = this.uniqueChildFolder(parent, folderPathLeaf(name))
        let next = ArrayList<String>()
        next.add(newName)
        for (folder in this.folders) {
            next.add(folder)
        }
        this.folders = next
        saveFolders(this.folders)
        this.expandFolder(parent)
        this.refreshConnRows()
        this.notify(tf("ui.notify.folderCopied", [folderPathLeaf(newName)]))
    }

    private func openMovePicker(index: Int64): Unit {
        if (index < 0 || index >= this.profiles.size) {
            return
        }
        this.movePickerIndex = index
        this.movePickerOpen = true
    }

    private func applyMove(target: String): Unit {
        let index = this.movePickerIndex
        this.movePickerOpen = false
        this.movePickerIndex = -1
        if (index < 0 || index >= this.profiles.size) {
            return
        }
        this.profiles[index].group = target
        saveProfiles(this.profiles)
        this.refreshConnRows()
        this.notify(tf("ui.notify.moved", [if (target.size > 0) { target } else { tr("conn.group.ungrouped") }]))
    }

    private func profileGroups(): ArrayList<String> {
        let groups = ArrayList<String>()
        for (profile in this.profiles) {
            groups.add(profile.group)
        }
        return groups
    }

    private func captureProfileId(index: Int64): String {
        if (index >= 0 && index < this.profiles.size) {
            return profileIdentity(this.profiles[index])
        }
        return ""
    }

    private func relocateIndexById(oldId: String): Int64 {
        if (oldId.size == 0) {
            return -1
        }
        var i: Int64 = 0
        while (i < this.profiles.size) {
            if (profileIdentity(this.profiles[i]) == oldId) {
                return i
            }
            i += 1
        }
        return -1
    }

    private func applyProfileReorderOrder(order: ArrayList<Int64>, groups: ArrayList<String>): Unit {
        let old = this.profiles
        let next = ArrayList<ConnProfile>()
        for (idx in order) {
            if (idx >= 0 && idx < old.size) {
                next.add(old[idx])
            }
        }
        var i: Int64 = 0
        while (i < next.size && i < groups.size) {
            next[i].group = groups[i]
            i += 1
        }
        this.profiles = next
    }

    /** 档案重排/归组后保存，并按身份把活动连接与在建连接下标追到新位置。 */
    private func commitProfileOrder(oldActiveId: String, oldConnectingId: String): Unit {
        saveProfiles(this.profiles)
        if (oldActiveId.size > 0) {
            let pos = this.relocateIndexById(oldActiveId)
            if (pos >= 0) {
                this.activeProfileIndex = pos
            }
        }
        if (oldConnectingId.size > 0) {
            let pos = this.relocateIndexById(oldConnectingId)
            if (pos >= 0) {
                this.connectingIndex = pos
            }
        }
        this.refreshProfileLabels()
    }

    private func dropEntryOnEntry(fromIndex: Int64, targetIndex: Int64, targetGroup: String): Unit {
        if (fromIndex < 0 || fromIndex >= this.profiles.size || targetIndex < 0 || targetIndex >= this.profiles.size
            || fromIndex == targetIndex) {
            return
        }
        let oldGroup = this.profiles[fromIndex].group
        let oldActive = this.captureProfileId(this.activeProfileIndex)
        let oldConnecting = this.captureProfileId(this.connectingIndex)
        let result = reorderProfile(this.profileGroups(), fromIndex, targetIndex, targetGroup)
        this.applyProfileReorderOrder(result.order, result.groups)
        this.commitProfileOrder(oldActive, oldConnecting)
        if (oldGroup != targetGroup) {
            this.notify(tf("ui.notify.moved", [if (targetGroup.size > 0) { folderPathLeaf(targetGroup) } else { tr("conn.group.ungrouped") }]))
        } else {
            this.notify(tr("ui.notify.orderChanged"))
        }
    }

    private func dropEntryOnFolder(entryIndex: Int64, folder: String): Unit {
        if (entryIndex < 0 || entryIndex >= this.profiles.size || folder.size == 0) {
            return
        }
        var folderExists = false
        for (item in this.folders) {
            if (item == folder) {
                folderExists = true
            }
        }
        if (!folderExists) {
            this.notify(tr("ui.notify.moveFailedMissing"))
            return
        }
        if (this.profiles[entryIndex].group == folder) {
            return
        }
        let oldActive = this.captureProfileId(this.activeProfileIndex)
        let oldConnecting = this.captureProfileId(this.connectingIndex)
        let nextGroups = moveToGroup(this.profileGroups(), entryIndex, folder)
        var i: Int64 = 0
        while (i < this.profiles.size && i < nextGroups.size) {
            this.profiles[i].group = nextGroups[i]
            i += 1
        }
        this.expandFolder(folder)
        this.commitProfileOrder(oldActive, oldConnecting)
        this.notify(tf("ui.notify.moved", [folderPathLeaf(folder)]))
    }

    /** 拖到列表顶部/底部空白：连接移出文件夹到未分组并置顶/置底。 */
    private func dropEntryToEdge(entryIndex: Int64, atTop: Bool): Unit {
        if (entryIndex < 0 || entryIndex >= this.profiles.size) {
            return
        }
        let targetIndex = if (atTop) { 0 } else { this.profiles.size - 1 }
        let oldGroup = this.profiles[entryIndex].group
        if (entryIndex == targetIndex && oldGroup.size == 0) {
            return
        }
        let oldActive = this.captureProfileId(this.activeProfileIndex)
        let oldConnecting = this.captureProfileId(this.connectingIndex)
        let result = reorderProfile(this.profileGroups(), entryIndex, targetIndex, "")
        this.applyProfileReorderOrder(result.order, result.groups)
        this.commitProfileOrder(oldActive, oldConnecting)
        if (oldGroup.size > 0) {
            this.notify(tr("ui.notify.movedToUngrouped"))
        } else {
            this.notify(tr("ui.notify.orderChanged"))
        }
    }

    private func folderIndexOf(name: String): Int64 {
        var i: Int64 = 0
        while (i < this.folders.size) {
            if (this.folders[i] == name) {
                return i
            }
            i += 1
        }
        return -1
    }

    /** 把整个文件夹子树换父；路径与连接 group 同步改前缀。 */
    private func moveFolderSubtree(fromPath: String, targetParent: String): Bool {
        if (fromPath.size == 0 || fromPath == targetParent
            || (targetParent.size > 0 && folderPathIsUnder(targetParent, fromPath))) {
            return false
        }
        let newRoot = folderPathJoin(targetParent, folderPathLeaf(fromPath))
        if (newRoot == fromPath) {
            return false
        }
        if (this.folderExists(newRoot)) {
            this.notify(tr("ui.notify.duplicateGroup"))
            return false
        }
        let next = ArrayList<String>()
        for (folder in this.folders) {
            if (folderPathIsUnder(folder, fromPath)) {
                let suffix = if (folder == fromPath) { "" } else { folder[fromPath.size..] }
                next.add(newRoot + suffix)
            } else {
                next.add(folder)
            }
        }
        this.folders = next
        for (profile in this.profiles) {
            if (profile.group.size > 0 && folderPathIsUnder(profile.group, fromPath)) {
                let suffix = if (profile.group == fromPath) { "" } else { profile.group[fromPath.size..] }
                profile.group = newRoot + suffix
            }
        }
        let expanded = ArrayList<String>()
        for (item in this.collapsedGroups) {
            if (folderPathIsUnder(item, fromPath)) {
                let suffix = if (item == fromPath) { "" } else { item[fromPath.size..] }
                expanded.add(newRoot + suffix)
            } else {
                expanded.add(item)
            }
        }
        this.collapsedGroups = expanded
        this.expandFolder(targetParent)
        saveFolders(this.folders)
        saveProfiles(this.profiles)
        saveCollapsed(this.collapsedGroups)
        this.refreshProfileLabels()
        return true
    }

    private func dropFolderOnFolder(fromName: String, targetName: String): Unit {
        let from = this.folderIndexOf(fromName)
        let target = this.folderIndexOf(targetName)
        if (from < 0 || target < 0 || from == target) {
            return
        }
        // 同父级拖动 → 调整顺序；跨层级拖动 → 归入目标文件夹成为子分组。
        if (folderPathParent(fromName) == folderPathParent(targetName)) {
            this.folders = reorderFolder(this.folders, from, target)
            saveFolders(this.folders)
            this.refreshConnRows()
            this.notify(tr("ui.notify.orderChanged"))
            return
        }
        if (this.moveFolderSubtree(fromName, targetName)) {
            this.notify(tf("ui.notify.moved", [folderPathLeaf(targetName)]))
        }
    }

    private func dropFolderToEdge(folder: String, atTop: Bool): Unit {
        let from = this.folderIndexOf(folder)
        if (from < 0) {
            return
        }
        var moved = folder
        if (folderPathParent(folder).size > 0) {
            if (!this.moveFolderSubtree(folder, "")) {
                return
            }
            moved = folderPathLeaf(folder)
        }
        let at = this.folderIndexOf(moved)
        let target = if (atTop) { 0 } else { this.folders.size - 1 }
        if (at >= 0 && at != target) {
            this.folders = reorderFolder(this.folders, at, target)
            saveFolders(this.folders)
            this.refreshConnRows()
        }
        this.notify(tr("ui.notify.movedToTop"))
    }

    /** PC hover 概要文本（URL/拓扑/版本/OS/DB）。 */
    private func entryHoverText(index: Int64): String {
        if (index < 0 || index >= this.profiles.size) {
            return ""
        }
        let p = this.profiles[index]
        let scheme = if (p.tlsEnabled) { "rediss" } else { "redis" }
        let tlsSuffix = if (p.tlsEnabled) { " · TLS" } else { "" }
        var version = tr("overview.visibleAfterConnect")
        var osText = tr("overview.visibleAfterConnect")
        match (this.infoCache.get(p.label())) {
            case Some(raw) =>
                let parts = raw.split("\u{1}")
                if (parts.size >= 1) {
                    version = parts[0]
                }
                if (parts.size >= 2) {
                    osText = parts[1]
                }
            case None => ()
        }
        let dbShown = if (this.connAlive && this.activeProfileIndex == index) { this.dbText } else { p.db.toString() }
        let topo = if (p.topology.size > 0) { p.topology } else { "standalone" }
        return "URL  " + scheme + "://" + p.host + ":" + p.port.toString() + "/" + p.db.toString()
            + "\n拓扑  " + topo + tlsSuffix // i18n-ignore: tech
            + "\n版本  " + version // i18n-ignore: tech
            + "\n系统  " + osText // i18n-ignore: tech
            + "\nDB    " + dbShown
    }

    private func createFolder(parent!: String = ""): Unit {
        this.folderEditingName = ""
        this.folderDialogParent = parent
        this.folderDialogName = ""
        this.folderDialogOpen = true
    }

    private func beginRename(name: String): Unit {
        this.folderEditingName = name
        this.folderDialogParent = folderPathParent(name)
        this.folderDialogName = folderPathLeaf(name)
        this.folderDialogOpen = true
    }

    private func commitRename(): Unit {
        let oldPath = this.renamingFolder
        let trimmed = this.renameText.trimAscii().replace(FOLDER_PATH_SEP, "／")
        this.renamingFolder = ""
        if (oldPath.size == 0 || trimmed.size == 0 || trimmed == folderPathLeaf(oldPath)) {
            return
        }
        let newPath = folderPathJoin(folderPathParent(oldPath), trimmed)
        if (newPath == oldPath) {
            return
        }
        if (this.folderExists(newPath)) {
            this.notify(tr("ui.notify.folderExists"))
            return
        }
        let next = ArrayList<String>()
        for (folder in this.folders) {
            if (folderPathIsUnder(folder, oldPath)) {
                let suffix = if (folder == oldPath) { "" } else { folder[oldPath.size..] }
                next.add(newPath + suffix)
            } else {
                next.add(folder)
            }
        }
        this.folders = next
        saveFolders(this.folders)
        for (profile in this.profiles) {
            if (profile.group.size > 0 && folderPathIsUnder(profile.group, oldPath)) {
                let suffix = if (profile.group == oldPath) { "" } else { profile.group[oldPath.size..] }
                profile.group = newPath + suffix
            }
        }
        saveProfiles(this.profiles)
        let collapsed = ArrayList<String>()
        for (item in this.collapsedGroups) {
            if (folderPathIsUnder(item, oldPath)) {
                let suffix = if (item == oldPath) { "" } else { item[oldPath.size..] }
                collapsed.add(newPath + suffix)
            } else {
                collapsed.add(item)
            }
        }
        this.collapsedGroups = collapsed
        saveCollapsed(this.collapsedGroups)
        this.refreshConnRows()
        this.notify(tf("ui.notify.renamed", [trimmed]))
    }

    private func deleteFolder(name: String): Unit {
        let rescueTo = folderPathParent(name)
        let next = ArrayList<String>()
        for (folder in this.folders) {
            if (!folderPathIsUnder(folder, name)) {
                next.add(folder)
            }
        }
        this.folders = next
        saveFolders(this.folders)
        for (profile in this.profiles) {
            if (profile.group.size > 0 && folderPathIsUnder(profile.group, name)) {
                profile.group = rescueTo
            }
        }
        saveProfiles(this.profiles)
        let cols = ArrayList<String>()
        for (item in this.collapsedGroups) {
            if (!folderPathIsUnder(item, name)) {
                cols.add(item)
            }
        }
        this.collapsedGroups = cols
        saveCollapsed(this.collapsedGroups)
        this.refreshConnRows()
        this.notify(tf("ui.notify.folderDeleted", [folderPathLeaf(name)]))
    }

    private func toggleFolder(name: String): Unit {
        let next = ArrayList<String>()
        var found = false
        for (item in this.collapsedGroups) {
            if (item == name) {
                found = true
            } else {
                next.add(item)
            }
        }
        if (!found) {
            next.add(name)
        }
        getUIContext().animateTo(AnimateParam(duration: 200, curve: Curve.EaseInOut), { =>
            this.collapsedGroups = next
            this.refreshConnRows()
        })
        saveCollapsed(this.collapsedGroups)
    }

    private func cycleGroup(index: Int64): Unit {
        if (index < 0 || index >= this.profiles.size) {
            return
        }
        let options = ArrayList<String>()
        options.add("")
        for (folder in this.folders) {
            options.add(folder)
        }
        let current = this.profiles[index].group
        var pos: Int64 = 0
        var i: Int64 = 0
        while (i < options.size) {
            if (options[i] == current) {
                pos = i
            }
            i += 1
        }
        let next = options[(pos + 1) % options.size]
        this.profiles[index].group = next
        saveProfiles(this.profiles)
        this.refreshConnRows()
    }

    private func moveEntry(index: Int64, dir: Int64): Unit {
        let target = index + dir
        if (index < 0 || target < 0 || index >= this.profiles.size || target >= this.profiles.size) {
            return
        }
        if (this.profiles[index].group != this.profiles[target].group) {
            return
        }
        let next = ArrayList<ConnProfile>()
        var i: Int64 = 0
        while (i < this.profiles.size) {
            if (i == index) {
                next.add(this.profiles[target])
            } else if (i == target) {
                next.add(this.profiles[index])
            } else {
                next.add(this.profiles[i])
            }
            i += 1
        }
        this.profiles = next
        saveProfiles(this.profiles)
        this.refreshConnRows()
    }

    /** 把连接从所在文件夹释放到顶层（拖拽能力受限时的等价入口）。 */
    private func moveToTop(index: Int64): Unit {
        if (index < 0 || index >= this.profiles.size) {
            return
        }
        if (this.profiles[index].group.size == 0) {
            return
        }
        this.profiles[index].group = ""
        saveProfiles(this.profiles)
        this.refreshConnRows()
    }

    /** 按行重试连接：先回填表单再复用统一建连链路。 */
    private func retryEntry(index: Int64): Unit {
        if (index < 0 || index >= this.profiles.size) {
            return
        }
        if (this.profiles[index].credentialPending) {
            this.promptPendingCredential(index)
            return
        }
        this.activeProfileIndex = index
        this.connectingIndex = index
        this.connEditingIndex = -1
        this.loadAndConnect(this.profiles[index])
    }

    /** 待补全凭据：不发握手，直接引导到编辑弹窗重新填密码。 */
    private func promptPendingCredential(index: Int64): Unit {
        this.setConnState(KIND_CONN_PENDING_CREDENTIALS, "")
        this.detailText = tr("conn.cred.pendingDetail")
        this.notify(tr("conn.cred.pendingNotify"))
        this.openConnEdit(index)
    }

    /** 当前承载会话的档案下标（-1 = 无）；连接页只给这一行显示运行态。 */
    @State
    var activeProfileIndex: Int64 = -1

    /** 从列表点连接时记录的被连接档案下标；建连成功后就地更新该档案，避免按地址误合并复制品。 */
    private var connectingIndex: Int64 = -1

    /** 按当前表单地址回填 activeProfileIndex，供连接页高亮承载会话的那一行。 */
    private func syncActiveProfileIndex(): Unit {
        let host = this.host.trimAscii()
        let port = parsePortText(this.port)
        let db = parseCount(this.dbText)
        let name = this.connName
        var found: Int64 = -1
        var i: Int64 = 0
        while (i < this.profiles.size) {
            let p = this.profiles[i]
            let addrMatch = p.host == host && p.port == port && p.db == db
            // 名称可用时按名称消歧（复制品与源同址，只能靠名称区分）。
            if (addrMatch && (name.size == 0 || p.name == name)) {
                found = i
            }
            i += 1
        }
        this.activeProfileIndex = found
    }

    /** 进入连接工作区的「键」子页。 */
    private func openKeys(): Unit {
        this.switchConnTab("keys")
        this.selectNav(NAV_KEYS)
    }

    /** 进入连接工作区的「概览」子页，并立即采样一次。 */
    private func openOverview(): Unit {
        this.switchConnTab("server")
        this.loadServerInfo()
        this.selectNav(NAV_KEYS)
    }

    /** 导出配置：只含地址/库号/文件夹结构，不含密码；写入应用沙箱并提示路径。 */
    private func exportConfig(): Unit {
        saveProfiles(this.profiles)
        let result = exportProfilesToFile()
        if (result.startsWith("ERR")) {
            this.configStatus = tf("settings.config.exportFailed", [result[4..]])
            this.notify(tf("settings.config.exportFailed", [result[4..]]))
            return
        }
        this.configStatus = tf("conn.export.done", [result])
        this.logEvent("I", "data", "已导出连接配置（不含凭据）：" + result) // i18n-ignore: log
        this.notify(tf("conn.export.done", [result]))
    }

    /** 粘贴导入：合并新连接并跳过同名同址重复项；导入项标记「待补全凭据」。 */
    private func importConfig(raw: String): Unit {
        let text = raw.trimAscii()
        if (text.size == 0) {
            this.configStatus = tr("settings.config.importEmpty")
            this.notify(tr("settings.config.importEmpty"))
            return
        }
        let parsed = parseProfiles(text)
        if (parsed.profiles.size == 0) {
            let reason = if (parsed.problem.size > 0) { parsed.problem } else { tr("settings.config.noImportable") }
            this.configStatus = tf("settings.config.importFailed", [reason])
            this.notify(tf("settings.config.importFailed", [reason]))
            return
        }
        let imported = profilesFromRawV1(text)
        var added: Int64 = 0
        var skipped: Int64 = 0
        for (profile in imported) {
            var duplicate = false
            for (existing in this.profiles) {
                if (profileIdentity(existing) == profileIdentity(profile)) {
                    duplicate = true
                    break
                }
            }
            if (duplicate) {
                skipped += 1
                continue
            }
            profile.credentialPending = true
            this.profiles.add(profile)
            if (profile.group.size > 0) {
                for (ancestor in folderPathAncestors(profile.group)) {
                    var hasFolder = false
                    for (name in this.folders) {
                        if (name == ancestor) {
                            hasFolder = true
                            break
                        }
                    }
                    if (!hasFolder) {
                        this.folders.add(ancestor)
                    }
                }
            }
            added += 1
        }
        // 空文件夹也要导入；按 nodes 父链还原嵌套路径。
        for (folder in parsed.folders) {
            let path = folderPathById(parsed.folders, parsed.nodes, folder.id)
            if (path.size == 0) {
                continue
            }
            for (ancestor in folderPathAncestors(path)) {
                var exists = false
                for (name in this.folders) {
                    if (name == ancestor) {
                        exists = true
                        break
                    }
                }
                if (!exists) {
                    this.folders.add(ancestor)
                }
            }
        }
        saveProfiles(this.profiles)
        saveFolders(this.folders)
        this.refreshProfileLabels()
        this.logEvent("I", "data", "导入连接配置：新增 " + added.toString() + " 条，跳过 " + skipped.toString() + " 条") // i18n-ignore: log
        if (added == 0) {
            this.configStatus = tf("settings.config.noAdded", [skipped.toString()])
            this.notify(this.configStatus)
        } else if (skipped > 0) {
            this.configStatus = tf("settings.config.importedSkipped", [added.toString(), skipped.toString()])
            this.notify(this.configStatus)
        } else {
            this.configStatus = tf("settings.config.imported", [added.toString()])
            this.notify(this.configStatus)
        }
    }

    private func clearAllCredentials(): Unit {
        this.confirmThen(tr("conn.cred.clearConfirm"),
            { => this.doClearCredentials() })
    }

    private func doClearCredentials(): Unit {
        var cleared: Int64 = 0
        for (profile in this.profiles) {
            let ref = credentialRef(profile)
            let hadCredential = profile.password.size > 0 || loadCredential(ref).size > 0
            if (hadCredential) {
                removeCredential(ref)
                profile.password = ""
                profile.credentialPending = true
                cleared += 1
            }
        }
        saveProfiles(this.profiles)
        this.refreshProfileLabels()
        this.configStatus = tf("settings.config.credentialsCleared", [cleared.toString()])
        this.logEvent("I", "data", "已清除 " + cleared.toString() + " 条凭据") // i18n-ignore: log
        this.notify(this.configStatus)
    }

    /** 当前导航对应的引擎屏幕标识，用于断点布局决策。 */
    private func shellScreen(): String {
        if (this.nav == NAV_KEYS) {
            return SCREEN_KEYS
        }
        if (this.nav == NAV_PUBSUB) {
            return SCREEN_PUBSUB
        }
        if (this.nav == NAV_CONSOLE) {
            return SCREEN_KEYS
        }
        return SCREEN_CONNS
    }

    /** 是否进入宽屏（双/三栏），由引擎 planFor 统一判定，选中状态不因宽度变化而重置。 */
    private func applyWidth(width: Float64): Unit {
        this.widthVp = width
        let plan = planFor(width, this.shellScreen())
        this.wideFlag = plan.columns > 1
        this.threeCol = plan.columns >= 3
        this.phoneDock = width < 600.0
    }

    private func navItemHeight(): Float64 {
        return 40.0
    }

    private func navStep(): Float64 {
        return this.navItemHeight() + 4.0
    }

    private func navIndex(): Int64 {
        if (this.nav == NAV_CONSOLE) {
            return 1
        }
        if (this.nav == NAV_PUBSUB) {
            return 2
        }
        if (this.nav == NAV_SETTINGS) {
            return 3
        }
        return 0
    }

    private func navSlotY(index: Int64): Float64 {
        return Float64(index) * this.navStep()
    }

    private func onNavChanged(): Unit {
        // 宽屏导航轨在主题缓存子树里，@Prop 是快照；改由 AppStorage 驱动其高亮。
        let updated = AppStorage.set<String>("navKey", this.nav)
        if (!updated) {
            AppStorage.setOrCreate<String>("navKey", this.nav)
        }
        // 竖排胶囊两段弹簧：先拉伸覆盖旧+新跨距，再阻尼收拢到目标槽位。
        let curY = this.navPillY
        let curB = this.navPillY + this.navPillH
        let tY = this.navSlotY(this.navIndex())
        let tB = tY + this.navItemHeight()
        let sTop = if (curY < tY) { curY } else { tY }
        let sBot = if (curB > tB) { curB } else { tB }
        let settle = { => getUIContext().animateTo(AnimateParam(duration: 320, curve: Curve.Friction), { =>
            this.navPillY = tY
            this.navPillH = this.navItemHeight()
        }) }
        getUIContext().animateTo(
            AnimateParam(duration: 110, curve: Curve.FastOutSlowIn, onFinish: Some(settle)),
            { =>
                this.navPillY = sTop
                this.navPillH = sBot - sTop
            }
        )
    }

    private func selectNav(key: String): Unit {
        this.nav = key
        if (key == NAV_KEYS) {
            // 进入键页默认树模式（压力演示会把 keyMode 改成 list，需在此复位）。
            this.keyMode = "tree"
        }
        let plan = planFor(this.widthVp, this.shellScreen())
        this.wideFlag = plan.columns > 1
        this.threeCol = plan.columns >= 3
        // 概览页固定 3 秒轮询：回到连接工作区的概览子页时确保滴答在跑。
        if (this.showingOverview()) {
            this.ensureTick()
        }
    }

    /** 按需启动 vsync 滴答（Animator onFrame，仅在有事在途时运行，空闲即停，降低功耗）。 */
    private func ensureTick(): Unit {
        match (this.animator) {
            case Some(_) => return
            case None =>
                let opts = AnimatorOptions(duration: 16, easing: "linear", delay: 0,
                    fill: AnimatorFill.Forwards, direction: AnimatorDirection.Normal, iterations: -1,
                    begin: 0.0, end: 1.0)
                let anim = getUIContext().createAnimator(opts)
                anim.onFrame = { v => this.drainTasks() }
                anim.play()
                this.animator = Some(anim)
        }
    }

    private func stopTick(): Unit {
        match (this.animator) {
            case Some(anim) =>
                try {
                    anim.cancel()
                } catch (err: Exception) {
                    ()
                }
                this.animator = None
            case None => ()
        }
    }

    /** 提交后台任务并确保滴答在运行。 */
    private func submitTask(scope: String, work: () -> String): Unit {
        this.tasks.submit(scope, work)
        this.ensureTick()
    }

    /** 主题/字号版本 key：变化时整棵 UI 树按最新 token 重建。 */
    private func themeKeyItems(): ArrayList<Int64> {
        let items = ArrayList<Int64>()
        items.add(this.themeVersion * 1000000 + this.langVersion)
        return items
    }

    private func expandedList(): ArrayList<String> {
        let out = ArrayList<String>()
        for (path in this.expandedPaths) {
            out.add(path)
        }
        return out
    }

    @Builder
    func keyPaneView() {
        KeyPane(
            themeVersion: this.themeVersion,
            keys: this.keys,
            keyTypes: this.keyTypes,
            treeItems: this.treeItems,
            expanded: this.expandedKeys,
            keyMode: this.keyMode,
            stressMode: this.stressActive,
            scanPattern: this.scanPattern,
            selectedKey: this.selectedKey,
            previewType: this.previewType,
            previewKind: this.previewRawType,
            previewSize: this.previewSize,
            previewTtl: this.previewTtl,
            previewEncoding: this.previewEncoding,
            previewBody: this.previewBody,
            previewLines: this.previewLines,
            previewNote: this.previewNote,
            valueStructured: this.valueStructured,
            valueTypeId: this.valueTypeId,
            valueRawType: this.previewRawType,
            valueViewCurrent: this.valueViewCurrent,
            valueEpoch: this.valueEpoch,
            valueColumns: this.valueColumns,
            valueRows: this.valueRows,
            valueRowIds: this.valueRowIds,
            valueText: this.valueText,
            valueNoteText: this.valueNoteText,
            valueTotal: this.valueTotal,
            valueHasMore: this.valueHasMore,
            valueQuery: this.valueQuery,
            valuePageOffset: this.valuePageOffset,
            previewFormat: this.previewFormat,
            formatIds: this.previewFormatIds,
            formatLabels: this.previewFormatLabels,
            previewCanLoadAll: this.previewCanLoadAll,
            previewEditable: this.previewEditable,
            editText: this.editText,
            readOnly: this.readOnly,
            hasMore: this.hasMoreKeys,
            loading: this.scanLoading,
            error: this.scanError,
            wide: this.wideFlag,
            refreshSeconds: this.refreshSeconds,
            refreshLeft: this.refreshLeft,
            refreshPaused: this.refreshPaused,
            refreshSpinAt: this.refreshSpinAt,
            closeOverlaySignal: this.closeOverlaySignal,
            onRefresh: { => this.refreshValueManually() },
            onSetRefresh: { seconds => this.setValueRefreshSeconds(seconds) },
            onOverlayState: { open => this.valueOverlayOpen = open },
            onDraftState: { open => this.valueDraftOpen = open },
            onPatternChange: { value =>
                this.scanPattern = value
                this.rebuildKeyViews()
            },
            onClearPattern: { =>
                this.scanPattern = ""
                this.rebuildKeyViews()
                this.scanFirst()
            },
            onScan: { => this.scanFirst() },
            onLoadMore: { => this.scanMore() },
            onSelect: { item => this.selectKey(item) },
            onToggleMode: { => this.toggleKeyMode() },
            onTogglePath: { path => this.toggleKeyPath(path) },
            onSwitchFormat: { formatId => this.switchPreviewFormat(formatId) },
            onSwitchView: { viewId => this.switchValueView(viewId) },
            onLoadAll: { => this.loadAllPreview() },
            onEditChange: { value => this.editText = value },
            onSaveEdit: { => this.saveEditedValue() },
            onDeleteKey: { => this.deleteSelectedKey() },
            onDeleteKeyAt: { key: String => this.deleteKeyAt(key) },
            onDeletePrefix: { prefix: String => this.deletePrefixAsk(prefix) },
            onSwipeActive: { active: Bool => this.connSwipeActive = active },
            onToggleReadOnly: { => this.toggleReadOnly() },
            onBack: { => this.selectNav(NAV_CONN) },
            onClosePreview: { => this.clearSelectedKey() },
            onValueQuery: { query =>
                this.valueQuery = query
                this.valuePageOffset = 0
                if (this.selectedKey.size > 0) {
                    this.selectKeySilently(this.selectedKey)
                }
            },
            onValuePage: { offset =>
                this.valuePageOffset = if (offset < 0) { 0 } else { offset }
                if (this.selectedKey.size > 0) {
                    this.selectKeySilently(this.selectedKey)
                }
            },
            onValueWrite: { kind, field, value, lat, indexText, rowId =>
                this.doValueWrite(kind, field, value, lat, indexText, rowId) })
    }

    /** 顶栏状态：没有连接档案且未连接时显示「无连接」，与 ArkTS 顶栏一致。 */
    private func topStatusText(): String {
        if (this.stateKind == KIND_CONN_DISCONNECTED && this.connProfileTotal == 0) {
            return tr("top.status.none")
        }
        // 参考版顶栏状态胶囊只放连接状态词，不带地址；地址在连接页/概览里看。
        if (this.stateKind == KIND_CONN_CONNECTED) {
            return tr("top.status.connected")
        }
        return this.stateText
    }

    private func layoutSuffix(): String {
        if (this.threeCol) {
            return tr("top.layout.three")
        }
        if (this.wideFlag) {
            return tr("top.layout.two")
        }
        return tr("top.layout.one")
    }

    private func topCrumb(): String {
        if (this.nav == NAV_KEYS) {
            let addr = this.host.trimAscii()
            let base = if (addr.size > 0) { addr + ":" + this.port } else { tr("nav.conn") }
            return base + this.layoutSuffix()
        }
        return navTitle(this.nav)
    }

    private func navActive(key: String): Bool {
        if (key == NAV_CONN) {
            return this.nav == NAV_CONN || this.nav == NAV_KEYS
        }
        return this.nav == key
    }

    /** 宽屏导航项：复用 dock 的真 NavGlyph 放文字左侧；if 分支承载选中态，保证切页时重新着色。 */
    @Builder
    func navRailItem(label: String, key: String) {
        Row() {
            if (this.navActive(key)) {
                this.dockGlyph(key, UI_TOKENS.accent, 18)
                Text(label)
                    .fontSize(fsz(12))
                    .fontColor(UI_TOKENS.accent)
                    .margin(left: 6)
            } else {
                this.dockGlyph(key, UI_TOKENS.textTertiary, 18)
                Text(label)
                    .fontSize(fsz(12))
                    .fontColor(UI_TOKENS.textTertiary)
                    .margin(left: 6)
            }
        }
        .width(64)
        .height(this.navItemHeight())
        .justifyContent(FlexAlign.Center)
        .alignItems(VerticalAlign.Center)
        .onClick({ _ => this.selectNav(key) })
    }

    /** 宽屏左侧导航轨：滑动胶囊 + 内置节点按 this.nav 高亮（避免缓存子树 @Prop 快照）。 */
    @Builder
    func navRail() {
        Column() {
            Image(BRAND_MARK_URI)
                .width(22)
                .height(22)
                .fillColor(UI_TOKENS.accent)
                .margin(bottom: 14)
            Stack(alignContent: Alignment.TopStart) {
                Column()
                    .width(64)
                    .height(this.navPillH)
                    .borderRadius(12)
                    .backgroundColor(UI_TOKENS.accentWash)
                    .offset(x: 0.0, y: this.navPillY)
                Column(space: 4) {
                    this.navRailItem(tr("nav.conn"), NAV_CONN)
                    this.navRailItem(tr("nav.console"), NAV_CONSOLE)
                    this.navRailItem(tr("nav.pubsub"), NAV_PUBSUB)
                    this.navRailItem(tr("nav.settings"), NAV_SETTINGS)
                }
            }
        }
        .width(if (this.wideFlag) { 96.0 } else { 88.0 })
        .height(100.percent)
        .padding(top: 12, bottom: 12)
        .backgroundColor(UI_TOKENS.bgRail)
        .alignItems(HorizontalAlign.Center)
    }

    @Builder
    func topBar() {
        Row() {
            if (this.nav == NAV_KEYS) {
                Text("‹")
                    .fontSize(fsz(22))
                    .width(28)
                    .height(48)
                    .lineHeight(48)
                    .textAlign(TextAlign.Center)
                    .fontColor(UI_TOKENS.textSecondary)
                    .onClick({ _ => _ = this.onBackPress() })
                    .margin(right: 4)
            }
            Image(BRAND_MARK_URI)
                .width(18)
                .height(18)
                .fillColor(UI_TOKENS.accent)
            Text(this.topCrumb())
                .fontSize(fsz(12))
                .lineHeight(18)
                .fontColor(UI_TOKENS.textSecondary)
                .maxLines(1)
                .textOverflow(TextOverflow.Ellipsis)
                .margin(left: 8)
                .layoutWeight(1)
            Row() {
                if (this.connAlive) {
                    Row(space: 4) {
                        Text(tr("top.dbLabel"))
                            .fontSize(fsz(10))
                            .fontColor(UI_TOKENS.accent)
                        Text("db" + this.dbText)
                            .fontSize(fsz(10))
                            .fontColor(UI_TOKENS.accent)
                            .maxLines(1)
                            .textOverflow(TextOverflow.Ellipsis)
                            .constraintSize(maxWidth: 100)
                        ActionGlyph(kind: "chevronDown", size: 10, color: UI_TOKENS.textSecondary)
                    }
                    .height(24)
                    .padding(left: 8, right: 8)
                    .borderRadius(8)
                    .backgroundColor(UI_TOKENS.accentWash)
                    .alignItems(VerticalAlign.Center)
                    .margin(right: 6)
                    .onClick({ _ => this.openDbPicker() })
                }
                Row() {
                    Circle()
                        .width(6)
                        .height(6)
                        .fill(connStatusColor(this.stateKind))
                    Text(this.topStatusText())
                        .fontSize(fsz(11))
                        .fontColor(connStatusColor(this.stateKind))
                        .maxLines(1)
                        .textOverflow(TextOverflow.Ellipsis)
                        .margin(left: 4)
                }
                .height(24)
                .padding(left: 8, right: 8)
                .borderRadius(8)
                .backgroundColor(UI_TOKENS.bgSurfaceTertiary)
                .alignItems(VerticalAlign.Center)
                .constraintSize(maxWidth: 200)

                Row() {
                    Text(this.themeGlyph())
                        .fontSize(fsz(12))
                        .fontColor(UI_TOKENS.textSecondary)
                    if (!this.phoneDock) {
                        Text(this.themeModeLabel())
                            .fontSize(fsz(11))
                            .fontColor(UI_TOKENS.textSecondary)
                            .margin(left: 4)
                    }
                }
                .height(24)
                .padding(left: 8, right: 8)
                .borderRadius(8)
                .backgroundColor(UI_TOKENS.bgSurfaceTertiary)
                .alignItems(VerticalAlign.Center)
                .margin(left: 6)
                .onClick({ _ => this.cycleTheme() })
            }
            .alignItems(VerticalAlign.Center)
        }
        .width(100.percent)
        .height(48)
        .padding(left: 12, right: 12)
        .alignItems(VerticalAlign.Center)
    }

    private func dockLabelColor(key: String, kneaded: Bool): Int64 {
        if (this.dockActive(key)) {
            return UI_TOKENS.accent
        }
        if (kneaded || key == NAV_PUBSUB) {
            return UI_TOKENS.textSecondary
        }
        return UI_TOKENS.textTertiary
    }

    @Builder
    func dockGlyph(key: String, color: Int64, size: Int64) {
        if (key == NAV_CONN) {
            NavGlyph(kind: "connect", size: size, color: color)
        } else if (key == NAV_CONSOLE) {
            NavGlyph(kind: "terminal", size: size, color: color)
        } else if (key == NAV_PUBSUB) {
            NavGlyph(kind: "pubsub", size: size, color: color)
        } else {
            NavGlyph(kind: "settings", size: size, color: color)
        }
    }

    /**
     * dock 单项：保持原始尺寸与颜色；放大效果完全由 DockLens 内的 1.3x 镜像承载，
     * 避免「底层字体变大」这种假放大。if 分支重建保证 Canvas 字形与颜色随 nav 重估。
     */
    @Builder
    func dockItem(key: String, icon: String, label: String) {
        Column() {
            if (this.dockActive(key)) {
                this.dockGlyph(key, UI_TOKENS.accent, 18)
                Text(label)
                    .fontSize(fsz(10))
                    .fontColor(UI_TOKENS.accent)
                    .margin(top: 2)
            } else {
                this.dockGlyph(key, this.dockLabelColor(key, false), 18)
                Text(label)
                    .fontSize(fsz(10))
                    .fontColor(this.dockLabelColor(key, false))
                    .margin(top: 2)
            }
        }
        .layoutWeight(1)
        .height(52)
        .justifyContent(FlexAlign.Center)
    }

    /** 弹窗字段分发：所有输入框统一写回状态。 */
    private func onDialogField(field: String, value: String): Unit {
        if (field == "folder") {
            this.folderDialogName = value
            return
        }
        this.resetConnTest()
        if (field == "host") {
            this.host = value
        } else if (field == "port") {
            this.port = value
        } else if (field == "db") {
            this.dbText = value
        } else if (field == "password") {
            this.password = value
        } else if (field == "name") {
            this.connName = value
        } else if (field == "master") {
            this.masterName = value
        }
    }

    /** 名称留空时按 主机:端口 生成，与原版一致。 */
    private func resolvedConnName(): String {
        let n = this.connName.trimAscii()
        if (n.size > 0) {
            return n
        }
        return this.host.trimAscii() + ":" + this.port
    }

    private func resetConnTest(): Unit {
        this.connTestSeq += 1
        this.connTestRunning = false
        this.connTestOk = false
        this.connTestState = ""
    }

    private func closeConnDialog(): Unit {
        this.composingForm = false
        this.connEditingIndex = -1
        this.resetConnTest()
    }

    /** 测试当前表单配置（不保存、不影响当前活动会话）。 */
    private func startConnTest(): Unit {
        if (this.connTestRunning) {
            return
        }
        let port = parsePortText(this.port)
        if (port == 0) {
            this.connTestOk = false
            this.connTestState = tr("conn.test.invalidPort")
            return
        }
        if (this.tlsEnabled && this.tlsCa.trimAscii().size > 0) {
            let info = inspectCertificatePem(this.tlsCa)
            if (!info.ok) {
                this.connTestOk = false
                this.connTestState = tf("conn.test.certInvalid", [info.error])
                return
            }
        }
        let profile = ConnProfile(this.resolvedConnName(), this.host.trimAscii(), port, parseCount(this.dbText),
            this.password, topology: this.connMode, tlsEnabled: this.tlsEnabled, masterName: this.masterName)
        let mode = this.connMode
        let master = this.masterName
        let tlsEn = this.tlsEnabled
        let verifyName = this.tlsVerifyName
        let ca = this.tlsCa
        this.connTestSeq += 1
        let seq = this.connTestSeq
        this.connTestRunning = true
        this.connTestOk = false
        this.connTestState = tr("conn.test.running")
        this.submitTask("conn:test:" + seq.toString(), { =>
            let failure = this.conn.testConnection(profile, mode, master, tlsEn, verifyName, ca)
            if (failure.size == 0) {
                return "OK|"
            }
            return "ERR|" + failure
        })
    }

    private func applyFetchedCaPem(pem: String): Unit {
        this.tlsCa = pem
        let info = inspectCertificatePem(pem)
        if (info.ok) {
            this.caStatus = tf("ui.ca.recognizedAuto", [info.certCount.toString(), info.derBytes.toString(), info.sha256[0..16]])
        } else {
            this.caStatus = tr("ui.ca.fetchedAuto")
        }
    }

    private func applyConnTestResult(value: String): Unit {
        this.connTestRunning = false
        if (value.startsWith("OK|")) {
            this.connTestOk = true
            if (this.tlsEnabled && this.tlsCa.trimAscii().size == 0 && this.conn.lastFetchedCaPem.size > 0) {
                this.applyFetchedCaPem(this.conn.lastFetchedCaPem)
                this.connTestState = tr("conn.test.okAutoCert")
            } else {
                this.connTestState = tr("conn.test.ok")
            }
        } else if (value.startsWith("ERR|")) {
            this.connTestOk = false
            if (this.tlsEnabled && this.tlsCa.trimAscii().size == 0) {
                if (this.conn.lastFetchedCaPem.size > 0) {
                    this.connTestState = tf("conn.test.failedAutoCertVerify", [value[4..]])
                } else {
                    this.connTestState = tf("conn.test.failedAutoCert", [value[4..]])
                }
            } else {
                this.connTestState = tf("conn.test.failed", [value[4..]])
            }
        } else {
            this.connTestOk = false
            this.connTestState = tr("conn.test.anomaly")
        }
    }

    /** 弹窗提交前先落盘表单：编辑保留原分组/位置，新建按名称+地址 upsert 并保留被替换档案的分组。 */
    private func saveDialogProfile(editing: Int64, port: UInt16): Int64 {
        if (editing >= 0 && editing < this.profiles.size) {
            let target = this.profiles[editing]
            this.writeFormToProfile(target, true)
            // 用户已亲自确认并保存该档案：解除待补全，即使明确留空密码（无认证实例）。
            target.credentialPending = false
            saveCredential(credentialRef(target), this.password)
            saveProfiles(this.profiles)
            this.refreshProfileLabels()
            return editing
        }
        let nameText = this.connName.trimAscii()
        let hostText = this.host.trimAscii()
        let dbVal = parseCount(this.dbText)
        let topo = if (this.connMode.size > 0) { this.connMode } else { "standalone" }
        var savedIndex = this.profiles.size
        var matchedGroup = ""
        var found = false
        var idx: Int64 = 0
        while (idx < this.profiles.size) {
            let p = this.profiles[idx]
            let sameKey = if (nameText.size > 0) {
                p.name == nameText && p.host == hostText && p.port == port && p.db == dbVal
            } else {
                p.host == hostText && p.port == port && p.db == dbVal
            }
            if (!found && sameKey) {
                savedIndex = idx
                matchedGroup = p.group
                found = true
            }
            idx += 1
        }
        let profile = ConnProfile(nameText, hostText, port, dbVal, this.password, group: matchedGroup,
            topology: topo, tlsEnabled: this.tlsEnabled, masterName: this.masterName, caPem: this.tlsCa)
        this.profiles = upsertProfile(this.profiles, profile)
        saveCredential(credentialRef(profile), this.password)
        saveProfiles(this.profiles)
        this.refreshProfileLabels()
        return savedIndex
    }

    /** 打开「新建连接」弹窗。 */
    private func openConnCreate(): Unit {
        this.connEditingIndex = -1
        this.connectingIndex = -1
        this.connName = ""
        this.resetConnTest()
        this.composingForm = true
    }

    /** 打开「编辑连接」弹窗，按现有档案回填字段。 */
    private func openConnEdit(index: Int64): Unit {
        if (index < 0 || index >= this.profiles.size) {
            return
        }
        this.connectingIndex = -1
        this.connEditingIndex = index
        this.applyProfile(this.profiles[index])
        this.connName = this.profiles[index].name
        this.resetConnTest()
        this.composingForm = true
    }

    /** 保存并连接：编辑/新建都先保存表单，再尝试连接；连接失败也不丢修改。 */
    private func submitConnDialog(): Unit {
        let port = parsePortText(this.port)
        if (port == 0) {
            this.connTestRunning = false
            this.connTestOk = false
            this.connTestState = tr("conn.test.invalidPort")
            return
        }
        let editing = this.connEditingIndex
        this.composingForm = false
        this.resetConnTest()
        let savedIndex = this.saveDialogProfile(editing, port)
        this.connEditingIndex = -1
        this.connectingIndex = savedIndex
        this.activeProfileIndex = savedIndex
        this.notify(tr("ui.notify.saved"))
        this.doConnect()
    }

    private func connDialogTitle(): String {
        if (this.connEditingIndex >= 0) {
            return tr("conn.form.editTitle")
        }
        return tr("conn.form.newTitle")
    }

    private func folderDialogTitle(): String {
        if (this.folderEditingName.size > 0) {
            return tr("conn.folder.titleRename")
        }
        if (this.folderDialogParent.size > 0) {
            return tr("conn.folder.titleSubgroup")
        }
        return tr("conn.folder.titleNew")
    }

    private func submitFolderDialog(): Unit {
        let name = this.folderDialogName.trimAscii().replace(FOLDER_PATH_SEP, "／")
        if (name.size == 0) {
            return
        }
        let editing = this.folderEditingName
        this.folderDialogOpen = false
        if (editing.size > 0) {
            this.renamingFolder = editing
            this.renameText = name
            this.commitRename()
            return
        }
        var parent = this.folderDialogParent
        if (parent.size > 0 && !this.folderExists(parent)) {
            parent = ""
        }
        let path = folderPathJoin(parent, name)
        if (this.folderExists(path)) {
            this.notify(tr("ui.notify.folderExists"))
            return
        }
        this.folders.add(path)
        saveFolders(this.folders)
        this.expandFolder(parent)
        this.refreshConnRows()
        this.notify(tf("ui.notify.created", [name]))
    }

    @Builder
    func topoChip(label: String, mode: String) {
        Text(label)
            .fontSize(fsz(12))
            .fontColor(if (this.connMode == mode) {
                UI_TOKENS.accent
            } else {
                UI_TOKENS.textSecondary
            })
            .height(34)
            .padding(left: 12, right: 12)
            .borderRadius(8)
            .backgroundColor(if (this.connMode == mode) {
                UI_TOKENS.accentWash
            } else {
                UI_TOKENS.bgPage
            })
            .onClick({ _ =>
                this.connMode = mode
                this.resetConnTest()
            })
            .margin(right: 8)
    }

    @Builder
    func dialogField(label: String, value: String, field: String) {
        FloatField(label: label, initial: value, onValue: { v => this.onDialogField(field, v) })
    }

    @Builder
    func connDialogCard() {
        Column(space: 10) {
            Text(this.connDialogTitle())
                .fontSize(fsz(16))
                .fontWeight(FontWeight.Medium)
                .fontColor(UI_TOKENS.textPrimary)
                .width(100.percent)
            Row(space: 8) {
                this.topoChip(tr("conn.topo.standalone"), "standalone")
                this.topoChip("Sentinel", "sentinel")
                this.topoChip("Cluster", "cluster")
            }
            .width(100.percent)

            Row() {
                Column() {
                    Text(tr("conn.form.tlsTitle"))
                        .fontSize(fsz(11))
                        .fontColor(UI_TOKENS.textPrimary)
                    Text(tr("conn.form.tlsHint"))
                        .fontSize(fsz(9))
                        .fontColor(UI_TOKENS.textSecondary)
                        .margin(top: 2)
                }
                .alignItems(HorizontalAlign.Start)
                .layoutWeight(1)
                Toggle(ToggleType.Switch, isOn: this.tlsEnabled)
                    .selectedColor(UI_TOKENS.accent)
                    .onChange({ on =>
                        this.tlsEnabled = on
                        this.resetConnTest()
                    })
            }
            .width(100.percent)
            .padding(left: 10, right: 10, top: 6, bottom: 6)
            .backgroundColor(UI_TOKENS.bgPage)
            .borderRadius(9)
            .alignItems(VerticalAlign.Center)

            if (this.tlsEnabled) {
                Column(space: 6) {
                    Row() {
                        Text(tr("conn.form.customCa"))
                            .fontSize(fsz(10))
                            .fontColor(UI_TOKENS.textSecondary)
                            .layoutWeight(1)
                        Text(tr("conn.form.pickPem"))
                            .fontSize(fsz(11))
                            .fontColor(UI_TOKENS.accent)
                            .padding(left: 8, right: 8, top: 4, bottom: 4)
                            .borderRadius(6)
                            .backgroundColor(UI_TOKENS.accentWash)
                            .onClick({ _ => this.pickCaFile() })
                    }
                    .width(100.percent)
                    .alignItems(VerticalAlign.Center)

                    TextArea(placeholder: tr("conn.form.caPlaceholder"),
                        text: this.tlsCa)
                        .height(84)
                        .width(100.percent)
                        .fontSize(fsz(10))
                        .fontColor(UI_TOKENS.textPrimary)
                        .placeholderColor(UI_TOKENS.textTertiary)
                        .backgroundColor(UI_TOKENS.bgSurface)
                        .borderWidth(1)
                        .borderColor(UI_TOKENS.border)
                        .borderStyle(BorderStyle.Solid)
                        .borderRadius(9)
                        .padding(left: 10, right: 10, top: 8, bottom: 8)
                        .onChange({ v => this.updateTlsCa(v) })

                    if (this.caStatus.size > 0) {
                        Text(this.caStatus)
                            .fontSize(fsz(9))
                            .fontColor(if (this.caOk) {
                                UI_TOKENS.success
                            } else {
                                UI_TOKENS.danger
                            })
                            .width(100.percent)
                    }
                }
                .width(100.percent)
                .alignItems(HorizontalAlign.Start)
            }

            Row(space: 8) {
                Column() {
                    this.dialogField(tr("conn.form.host"), this.host, "host")
                }
                .layoutWeight(1)
                Column() {
                    this.dialogField(tr("conn.form.port"), this.port, "port")
                }
                .width(88)
            }
            .width(100.percent)

            if (this.connMode == "sentinel") {
                this.dialogField(tr("conn.form.masterName"), this.masterName, "master")
            }

            Row(space: 8) {
                Column() {
                    this.dialogField(tr("conn.form.password"), this.password, "password")
                }
                .layoutWeight(1)
                Column() {
                    this.dialogField(tr("conn.form.db"), this.dbText, "db")
                }
                .width(88)
            }
            .width(100.percent)

            this.dialogField(tr("conn.form.name"), this.connName, "name")

            Button(if (this.connTestRunning) { tr("conn.form.testing") } else { tr("conn.form.test") })
                .height(38)
                .width(100.percent)
                .fontSize(fsz(13))
                .backgroundColor(UI_TOKENS.accentWash)
                .fontColor(UI_TOKENS.accent)
                .borderRadius(19)
                .onClick({ _ => this.startConnTest() })

            if (this.connTestState.size > 0) {
                Text(this.connTestState)
                    .fontSize(fsz(11))
                    .fontColor(if (this.connTestRunning) {
                        UI_TOKENS.textSecondary
                    } else if (this.connTestOk) {
                        UI_TOKENS.success
                    } else {
                        UI_TOKENS.danger
                    })
                    .width(100.percent)
            }

            Row(space: 8) {
                Button(tr("conn.form.cancel"))
                    .height(44)
                    .layoutWeight(1)
                    .fontSize(fsz(14))
                    .backgroundColor(UI_TOKENS.bgSurfaceTertiary)
                    .fontColor(UI_TOKENS.textPrimary)
                    .borderRadius(22)
                    .onClick({ _ => this.closeConnDialog() })
                Button(if (this.connEditingIndex >= 0) {
                    tr("conn.form.save")
                } else {
                    tr("conn.form.saveConnect")
                })
                    .height(44)
                    .layoutWeight(2)
                    .fontSize(fsz(14))
                    .backgroundColor(UI_TOKENS.accent)
                    .fontColor(0xFFFFFFFF)
                    .borderRadius(22)
                    .onClick({ _ => this.submitConnDialog() })
            }
            .width(100.percent)
            .margin(top: 4)
        }
        .width(92.percent)
        .constraintSize(maxWidth: 400)
        .padding(top: 18, right: 16, bottom: 18, left: 16)
        .backgroundColor(UI_TOKENS.bgSurface)
        .borderRadius(22)
    }

    @Builder
    func folderDialogCard() {
        Column(space: 10) {
            Text(this.folderDialogTitle())
                .fontSize(fsz(16))
                .fontWeight(FontWeight.Medium)
                .fontColor(UI_TOKENS.textPrimary)
                .width(100.percent)
            this.dialogField(tr("conn.folder.name"), this.folderDialogName, "folder")
            Row(space: 8) {
                Button(tr("conn.form.cancel"))
                    .height(44)
                    .layoutWeight(1)
                    .fontSize(fsz(14))
                    .backgroundColor(UI_TOKENS.bgSurfaceTertiary)
                    .fontColor(UI_TOKENS.textPrimary)
                    .borderRadius(22)
                    .onClick({ _ => this.folderDialogOpen = false })
                Button(if (this.folderEditingName.size > 0) {
                    tr("conn.folder.rename")
                } else {
                    tr("conn.folder.create")
                })
                    .height(44)
                    .layoutWeight(2)
                    .fontSize(fsz(14))
                    .backgroundColor(UI_TOKENS.accent)
                    .fontColor(0xFFFFFFFF)
                    .borderRadius(22)
                    .onClick({ _ => this.submitFolderDialog() })
            }
            .width(100.percent)
            .margin(top: 4)
        }
        .width(86.percent)
        .constraintSize(maxWidth: 320)
        .padding(top: 18, right: 16, bottom: 18, left: 16)
        .backgroundColor(UI_TOKENS.bgSurface)
        .borderRadius(22)
    }

    @Builder
    func connDialogOverlay() {
        if (this.composingForm) {
            Stack(alignContent: Alignment.Center) {
                Text("")
                    .width(100.percent)
                    .height(100.percent)
                    .backgroundColor(0x66000000)
                    .onClick({ _ => this.closeConnDialog() })
                this.connDialogCard()
            }
            .width(100.percent)
            .height(100.percent)
        }
    }

    @Builder
    func folderDialogOverlay() {
        if (this.folderDialogOpen) {
            Stack(alignContent: Alignment.Center) {
                Text("")
                    .width(100.percent)
                    .height(100.percent)
                    .backgroundColor(0x66000000)
                    .onClick({ _ => this.folderDialogOpen = false })
                this.folderDialogCard()
            }
            .width(100.percent)
            .height(100.percent)
        }
    }

    /** 用当前 keyspace 快照重建切库列表；集群只有 db0（参考版同款收敛）。 */
    private func rebuildDbEntries(): Unit {
        let labels = ArrayList<String>()
        let values = ArrayList<Int64>()
        let cluster = this.connMode == "cluster"
        let maxDb: Int64 = if (cluster) { 0 } else { 15 }
        let current = parseCount(this.dbText)
        var db: Int64 = 0
        while (db <= maxDb) {
            var keys: Int64 = -1
            for (stat in this.srvKeyspaces) {
                if (dbNumber(stat.db) == db) {
                    keys = stat.keys
                }
            }
            var label = "db${db}"
            if (db == current) {
                label = label + tr("conn.db.currentSuffix")
            }
            if (keys >= 0) {
                label = label + tf("conn.db.keysSuffix", [keys.toString()])
            } else if (db > 0 && !cluster) {
                label = label + tr("conn.db.emptySuffix")
            }
            labels.add(label)
            values.add(db)
            db += 1
        }
        this.dbOptionLabels = labels
        this.dbOptionValues = values
    }

    private func openDbPicker(): Unit {
        this.rebuildDbEntries()
        let current = parseCount(this.dbText)
        var idx: Int64 = 0
        var i: Int64 = 0
        while (i < this.dbOptionValues.size) {
            if (this.dbOptionValues[i] == current) {
                idx = i
            }
            i += 1
        }
        this.dbPickerIndex = idx
        if (!this.wideFlag) {
            FocusControl.requestFocus("db-picker-blur-anchor")
        }
        this.dbPickerOpen = true
        this.refreshShellInsets()
    }

    private func closeDbPicker(): Unit {
        if (this.dbPickerOpen) {
            this.dbPickerOpen = false
            this.refreshShellInsets()
        }
    }

    private func confirmDbPicker(): Unit {
        if (this.dbPickerIndex >= 0 && this.dbPickerIndex < this.dbOptionValues.size) {
            let value = this.dbOptionValues[this.dbPickerIndex]
            this.closeDbPicker()
            this.doSelectDb(value)
        } else {
            this.closeDbPicker()
        }
    }

    /** 单栏移动端：底部滚轮选择数据库。 */
    @Builder
    func dbPickerWheelOverlay() {
        Stack(alignContent: Alignment.Bottom) {
            Text("")
                .width(100.percent)
                .height(100.percent)
                .backgroundColor(0x66000000)
                .onClick({ _ => this.closeDbPicker() })

            Column() {
                Row()
                    .width(36)
                    .height(4)
                    .borderRadius(2)
                    .backgroundColor(UI_TOKENS.border)
                    .margin(top: 10)

                Row() {
                    Text(tr("common.cancel"))
                        .fontSize(fsz(14))
                        .fontColor(UI_TOKENS.textSecondary)
                        .padding(left: 12, right: 12, top: 8, bottom: 8)
                        .onClick({ _ => this.closeDbPicker() })
                    Text(tr("ui.dbPicker.title"))
                        .fontSize(fsz(14))
                        .fontWeight(FontWeight.Medium)
                        .fontColor(UI_TOKENS.textPrimary)
                        .layoutWeight(1)
                        .textAlign(TextAlign.Center)
                    Text(tr("common.open"))
                        .fontSize(fsz(14))
                        .fontColor(if (this.dbOptionLabels.size > 0) {
                            UI_TOKENS.accent
                        } else {
                            UI_TOKENS.textTertiary
                        })
                        .padding(left: 12, right: 12, top: 8, bottom: 8)
                        .onClick({ _ => this.confirmDbPicker() })
                }
                .width(100.percent)
                .padding(left: 8, right: 8, top: 6, bottom: 4)
                .alignItems(VerticalAlign.Center)

                if (this.dbOptionLabels.size == 0) {
                    Text(tr("ui.dbPicker.empty"))
                        .fontSize(fsz(13))
                        .fontColor(UI_TOKENS.textTertiary)
                        .width(100.percent)
                        .textAlign(TextAlign.Center)
                        .padding(top: 40, bottom: 48)
                } else {
                    Scroll() {
                        Column() {
                            ForEach(this.dbOptionLabels,
                                itemGenerator: { label: String, index: Int64 =>
                                    Text(label)
                                        .fontSize(fsz(14))
                                        .fontColor(if (this.dbPickerIndex == index) { UI_TOKENS.accent } else { UI_TOKENS.textSecondary })
                                        .width(100.percent)
                                        .height(44)
                                        .textAlign(TextAlign.Center)
                                        .borderRadius(10)
                                        .backgroundColor(if (this.dbPickerIndex == index) { UI_TOKENS.accentWash } else { Color.Transparent })
                                        .onClick({ _ => this.dbPickerIndex = index })
                                },
                                keyGenerator: { label: String, index: Int64 => label + index.toString() })
                        }
                        .width(100.percent)
                    }
                    .width(100.percent)
                    .height(220)
                    .scrollable(ScrollDirection.Vertical)
                    .scrollBar(BarState.Auto)
                    .align(Alignment.Top)
                }

                Row()
                    .width(100.percent)
                    .height(12)
            }
            .width(100.percent)
            .backgroundColor(UI_TOKENS.bgSurface)
            .borderRadius(18)
            .clip(true)
        }
        .width(100.percent)
        .height(100.percent)
    }

    @Builder
    func dbPickerOverlay() {
        if (this.dbPickerOpen && !this.wideFlag) {
            this.dbPickerWheelOverlay()
        } else if (this.dbPickerOpen) {
            Stack(alignContent: Alignment.Center) {
                Text("")
                    .width(100.percent)
                    .height(100.percent)
                    .backgroundColor(0x66000000)
                    .onClick({ _ => this.closeDbPicker() })
                Column() {
                    Text(tr("ui.dbPicker.title"))
                        .fontSize(fsz(15))
                        .fontWeight(FontWeight.Medium)
                        .fontColor(UI_TOKENS.textPrimary)
                        .width(100.percent)
                        .margin(bottom: 8)
                    Scroll() {
                        Column(space: 4) {
                            ForEach(this.dbOptionLabels,
                                itemGenerator: { item: String, index: Int64 =>
                                    Row() {
                                        Circle()
                                            .width(5)
                                            .height(5)
                                            .fill(if (this.dbOptionValues[index] == parseCount(this.dbText)) {
                                                UI_TOKENS.accent
                                            } else {
                                                UI_TOKENS.textTertiary
                                            })
                                            .margin(right: 8)
                                        Text(item)
                                            .fontSize(fsz(12))
                                            .fontColor(if (this.dbOptionValues[index] == parseCount(this.dbText)) {
                                                UI_TOKENS.accent
                                            } else {
                                                UI_TOKENS.textPrimary
                                            })
                                            .layoutWeight(1)
                                            .maxLines(1)
                                            .textOverflow(TextOverflow.Ellipsis)
                                    }
                                    .width(100.percent)
                                    .height(34)
                                    .padding(left: 8, right: 8)
                                    .borderRadius(8)
                                    .backgroundColor(if (this.dbOptionValues[index] == parseCount(this.dbText)) {
                                        UI_TOKENS.accentWash
                                    } else {
                                        UI_TOKENS.bgSurfaceTertiary
                                    })
                                    .alignItems(VerticalAlign.Center)
                                    .onClick({ _ =>
                                        this.closeDbPicker()
                                        this.doSelectDb(this.dbOptionValues[index])
                                    })
                                },
                                keyGenerator: { item: String, index: Int64 => "dbpick-${index}-${item}" })
                        }
                        .width(100.percent)
                    }
                    .width(100.percent)
                    .constraintSize(maxHeight: 320)
                    .scrollBar(BarState.Auto)
                    Text(tr("common.cancel"))
                        .fontSize(fsz(12))
                        .fontColor(UI_TOKENS.textSecondary)
                        .width(100.percent)
                        .height(40)
                        .textAlign(TextAlign.Center)
                        .margin(top: 6)
                        .onClick({ _ => this.closeDbPicker() })
                }
                .width(72.percent)
                .constraintSize(maxWidth: 320)
                .padding(top: 14, right: 12, bottom: 8, left: 12)
                .backgroundColor(UI_TOKENS.bgSurface)
                .borderRadius(18)
                .alignItems(HorizontalAlign.Start)
            }
            .width(100.percent)
            .height(100.percent)
        }
    }

    /** dock 胶囊周长参数化：t 递增为视觉顺时针，返回 (x, y, 外法向 nx, ny)，单位 vp。 */
    private func dockEdgePoint(s: Float64, dockW: Float64, pad: Float64): (Float64, Float64, Float64, Float64) {
        let r = 30.0
        let l = dockW - 60.0
        let arcLen = 3.141592653589793 * r
        let total = 2.0 * l + 2.0 * arcLen
        var t = s
        while (t >= total) { t -= total }
        while (t < 0.0) { t += total }
        if (t < l) {
            return (pad + r + t, pad, 0.0, -1.0)
        }
        t -= l
        if (t < arcLen) {
            let a = -1.5707963267948966 + t / r
            return (pad + dockW - r + r * cos(a), pad + r + r * sin(a), cos(a), sin(a))
        }
        t -= arcLen
        if (t < l) {
            return (pad + dockW - r - t, pad + 60.0, 0.0, 1.0)
        }
        t -= l
        let a = 1.5707963267948966 + t / r
        return (pad + r + r * cos(a), pad + r + r * sin(a), cos(a), sin(a))
    }

    private func flowDot(ctx: CanvasRenderingContext2D, x: Float64, y: Float64,
        r: Float64, color: Int64, alpha: Float64, ratio: Float64,
        ox: Float64, oy: Float64, clipCx: Float64, clipCy: Float64, clipR: Float64): Unit {
        if (alpha <= 0.002) {
            return
        }
        let px = ox + x * ratio
        let py = oy + y * ratio
        var pr = r * ratio
        // 镜头内叠加：中心落在镜片内即绘制，半径按到圆边的余量收缩，既扩大可见窗口又不溢出圆外
        if (clipR > 0.0) {
            let dx = px - clipCx
            let dy = py - clipCy
            let dist = sqrt(dx * dx + dy * dy)
            if (dist >= clipR) {
                return
            }
            let room = clipR - dist
            if (pr > room) {
                pr = room
            }
            if (pr <= 0.15 * ratio) {
                return
            }
        }
        ctx.fillStyle = color
        ctx.globalAlpha = alpha
        ctx.beginPath()
        ctx.arc(px, py, pr, 0.0, 6.283185307179586)
        ctx.fill()
    }

    /**
     * 边缘逆时针流动高光：一小段收窄的明亮彗尾沿胶囊内缘推进。
     * 同一套绘制可落到胶囊 Canvas（ratio = cw/dockW）或按 1.3x 映射叠加进
     * 放大镜 Canvas（镜心对准触点），保证镜头里也实时看得见流动的高光。
     */
    private func paintFlowOnCanvas(ctx: CanvasRenderingContext2D, dockW: Float64,
        ratio: Float64, ox: Float64, oy: Float64,
        clipCx: Float64, clipCy: Float64, clipR: Float64, clear: Bool, boost: Float64): Unit {
        if (dockW <= 60.0 || ratio <= 0.0) {
            return
        }
        let cw = ctx.width
        let ch = ctx.height
        if (clear) {
            ctx.clearRect(0.0, 0.0, cw, ch)
        }
        let r = 30.0
        let l = dockW - 60.0
        let perimeter = 2.0 * l + 2.0 * 3.141592653589793 * r
        // phase 递增时 head 递减，即沿顺时针参数反向移动 = 视觉逆时针
        let head = (1.0 - this.dockFlowPhase) * perimeter
        let segLen = perimeter * 0.12
        let pieces = 18
        var i = 0
        while (i < pieces) {
            let u = Float64(i) / Float64(pieces)
            let (x, y, nx, ny) = this.dockEdgePoint(head + segLen * u, dockW, 0.0)
            // 对称钟形：中间最亮最宽，两端自然渐隐（不再头大尾小）
            let bell = sin(3.141592653589793 * u)
            let w = bell * bell
            let b = w * boost
            this.flowDot(ctx, x - nx * 2.0, y - ny * 2.0, 4.2,
                UI_TOKENS.lensLume, 0.22 * b, ratio, ox, oy, clipCx, clipCy, clipR)
            this.flowDot(ctx, x - nx * 0.8, y - ny * 0.8, 2.0,
                0xFFFFFFFF, 0.34 * b, ratio, ox, oy, clipCx, clipCy, clipR)
            this.flowDot(ctx, x - nx * 2.2, y - ny * 2.2, 1.9,
                UI_TOKENS.accent, 0.36 * b, ratio, ox, oy, clipCx, clipCy, clipR)
            this.flowDot(ctx, x - nx * 0.4, y - ny * 0.4, 0.85,
                0xFFFFFFFF, 0.85 * b, ratio, ox, oy, clipCx, clipCy, clipR)
            i += 1
        }
        ctx.globalAlpha = 1.0
    }

    /** 胶囊本体边缘高光。 */
    private func paintDockFlow(): Unit {
        let cw = this.dockFlowCtx.width
        let dockW = this.widthVp * 0.75
        if (cw <= 0.0) {
            return
        }
        this.paintFlowOnCanvas(this.dockFlowCtx, dockW, cw / dockW,
            0.0, 0.0, 0.0, 0.0, 0.0, true, 1.0)
    }

    /** 把同一段实时流动高光按 1.3x 映射叠加进镜片，镜心对准触点。 */
    private func paintLensFlow(): Unit {
        if (!this.dockLensActive) {
            return
        }
        let ctx = dockLensRefractCtx
        let cw = ctx.width
        let ch = ctx.height
        let base = cw / DOCK_LENS_CANVAS
        if (base <= 0.0) {
            return
        }
        let ratio = base * DOCK_LENS_ZOOM
        let ox = cw / 2.0 - this.dockLensTouchX * ratio
        let oy = ch / 2.0 - this.dockLensTouchY * ratio
        this.paintFlowOnCanvas(ctx, this.widthVp * 0.75, ratio, ox, oy,
            cw / 2.0, ch / 2.0, DOCK_LENS_HALF * base, false, 1.35)
    }

    /** dock 可见且无输入焦点时，边缘高光才流动；隐藏或键盘弹起即停掉滴答。 */
    private func dockFlowActive(): Bool {
        return this.phoneDock && !this.dockHidden && !this.consoleInputFocused
            && !this.pubInputFocused && !this.pubPickerOpen && !this.dbPickerOpen
    }

    @Builder
    func dockBar() {
        Column() {
            Stack(alignContent: Alignment.Center) {
                Stack() {
                    Row() {
                        this.dockItem(NAV_CONN, "⇄\u{FE0E}", tr("nav.conn"))
                        this.dockItem(NAV_CONSOLE, "›_\u{FE0E}", tr("nav.console"))
                        this.dockItem(NAV_PUBSUB, "◎\u{FE0E}", tr("nav.pubsub"))
                        this.dockItem(NAV_SETTINGS, "⚙\u{FE0E}", tr("nav.settings"))
                    }
                    .width(100.percent)
                    .height(100.percent)
                    .padding(left: 6, right: 6)
                    // 边缘流动高光作为胶囊自身图层，受胶囊 clip(true) 裁切
                    Canvas(this.dockFlowCtx)
                        .width(100.percent)
                        .height(100.percent)
                        .onReady({ => this.paintDockFlow() })
                }
                .id("reddy-glass-dock")
                .width(75.percent)
                .height(60)
                .linearGradient(angle: 180.0, colors: dockGlassColors())
                .backdropBlur(18.0)
                .border(width: 1, color: UI_TOKENS.dockRim)
                .borderRadius(30)
                .shadow(radius: 26.0, color: UI_TOKENS.dockShadow, offsetX: 0.0, offsetY: 10.0)
                .clip(true)
                // 放大镜盖在胶囊之上：兄弟浮层，不受胶囊 clip(true) 裁剪，直径可超出 60vp 高度
                DockLens(
                    touchX: this.dockLensTouchX,
                    touchY: this.dockLensTouchY,
                    dockLeft: this.widthVp * 0.125,
                    dockWidth: this.widthVp * 0.75,
                    dockHeight: 60.0,
                    activeKey: if (this.nav == NAV_KEYS) { NAV_CONN } else { this.nav },
                    active: this.dockLensActive)
            }
            .width(100.percent)
            .height(60)
            // 触摸挂在外层 Stack：放大镜与胶囊都能把 Down/Move/Up 冒泡到这里，不被兄弟层级截断
            .onTouch({ event =>
                // Up 时 touches 可能已清空，用 changedTouches 兜底拿抬手坐标。
                let pts = if (event.touches.size > 0) { event.touches } else { event.changedTouches }
                if (pts.size == 0) {
                    return
                }
                let t = pts[0]
                if (event.eventType == TouchType.Down) {
                    this.captureDockRect()
                    let dens = Float64(getDefaultDisplaySync().densityPixels)
                    let d = if (dens > 0.0) { dens } else { 1.0 }
                    captureDockSnapshot(this.dockScreenX * d, this.dockScreenY * d,
                        this.dockScreenW * d, this.dockScreenH * d, d)
                    this.updateDockLens(t.screenX, t.screenY, true)
                } else if (event.eventType == TouchType.Move) {
                    this.updateDockLens(t.screenX, t.screenY, false)
                } else if (event.eventType == TouchType.Up) {
                    let target = this.dockSlotAt(t.screenX, t.screenY)
                    this.dismissDockLens()
                    if (target.size > 0) {
                        this.selectNav(target)
                    }
                } else if (event.eventType == TouchType.Cancel) {
                    this.dismissDockLens()
                }
            })
        }
        .width(100.percent)
        .padding(bottom: 10 + this.insetBottom)
        .alignItems(HorizontalAlign.Center)
        .offset(x: 0.0, y: if (this.dockHidden) { 120.0 } else { 0.0 })
        .opacity(if (this.dockHidden) { 0.0 } else { 1.0 })
    }

    /** 子页签的固定槽位：滑块位置按槽位算，不依赖文字实测宽度。 */
    private func connTabSlotWidth(): Float64 {
        return 64.0
    }

    private func connTabSlotGap(): Float64 {
        return 4.0
    }

    /**
     * 切子页签：参考弹簧的手感——
     * 1) 先快速把滑块从「旧位」拉长到覆盖旧+新的跨距（110ms，FastOutSlowIn）；
     * 2) 动画结束回调里再让远端收缩到目标槽位（320ms，Friction 阻尼）。
     * 文字颜色跟随同一段状态变化，避免硬切。
     */
    private func switchConnTab(target: String): Unit {
        if (this.connTab == target) {
            return
        }
        if (target == "keys") {
            // 每次进入键子页默认树模式（压力演示会把 keyMode 改成 list）。
            this.keyMode = "tree"
        }
        let slot = if (target == "server") { 0.0 } else { this.connTabSlotWidth() + this.connTabSlotGap() }
        let curLeft = this.tabPillX
        let curRight = this.tabPillX + this.tabPillW
        let newLeft = slot
        let newRight = slot + this.connTabSlotWidth()
        let stretchLeft = if (curLeft < newLeft) { curLeft } else { newLeft }
        let stretchRight = if (curRight > newRight) { curRight } else { newRight }
        let targetLeft = newLeft
        let targetW = this.connTabSlotWidth()
        let animate = { => getUIContext().animateTo(AnimateParam(duration: 320, curve: Curve.Friction), { =>
            this.tabPillX = targetLeft
            this.tabPillW = targetW
        }) }
        getUIContext().animateTo(
            AnimateParam(
                duration: 110,
                curve: Curve.FastOutSlowIn,
                onFinish: Some(animate)
            ),
            { =>
                this.tabPillX = stretchLeft
                this.tabPillW = stretchRight - stretchLeft
                this.connTab = target
            }
        )
        if (target == "server") {
            this.loadServerInfo()
            this.lastRefreshMs = DateTime.now().toUnixTimeStamp().toNanoseconds() / 1000000
            this.ensureTick()
        }
    }

    @Builder
    func connSubTab(label: String, target: String) {
        Text(label)
            .fontSize(fsz(12))
            .fontColor(if (this.connTab == target) { UI_TOKENS.accent } else { UI_TOKENS.textSecondary })
            .width(this.connTabSlotWidth())
            .height(30)
            .textAlign(TextAlign.Center)
            .onClick({ _ => this.switchConnTab(target) })
    }

    /** 连接工作区子页签：概览 / 键（对应参考版 connSubTabs）。 */
    @Builder
    func connSubTabs() {
        Row() {
            Stack(alignContent: Alignment.TopStart) {
                Column()
                    .width(this.tabPillW)
                    .height(30)
                    .borderRadius(15)
                    .backgroundColor(UI_TOKENS.accentWash)
                    .border(width: 1, color: UI_TOKENS.accentBorder, radius: 15)
                    .offset(x: this.tabPillX, y: 0.0)
                Row(space: this.connTabSlotGap()) {
                    this.connSubTab(tr("server.tab.overview"), "server")
                    this.connSubTab(tr("key.tab"), "keys")
                }
            }
        }
        .width(100.percent)
        .padding(left: 12, right: 12, top: 8, bottom: 8)
        .backgroundColor(UI_TOKENS.bgSurfaceTertiary)
    }

    @Builder
    func serverPaneView() {
        ServerPane(
            themeVersion: this.themeVersion,
            bottomInset: this.consoleBottomState,
            connected: this.connAlive,
            status: this.srvStatus,
            loading: this.srvLoading,
            version: this.srvVersion,
            mode: this.srvMode,
            role: this.srvRole,
            port: this.srvPort,
            os: this.srvOs,
            uptimeSeconds: this.srvUptime,
            usedMemory: this.srvUsedMemory,
            maxMemory: this.srvMaxMemory,
            memFragmentation: this.srvFragmentation,
            hits: this.srvHits,
            misses: this.srvMisses,
            hitRate: this.srvHitRate,
            replicas: this.srvReplicas,
            rdbLastSave: this.srvRdbLastSave,
            rdbChanges: this.srvRdbChanges,
            aofEnabled: this.srvAofEnabled,
            dbSize: this.srvDbSize,
            dbTotal: -1,
            activeDb: this.srvActiveDb,
            keyspaces: this.srvKeyspaces,
            clusterNodes: this.srvNodes,
            memRatios: this.srvMemRatios,
            opsRatios: this.srvOpsRatios,
            onRefresh: { => this.loadServerInfo() })
    }

    /** 连接列表面板：宽屏三栏与手机单栏共用同一份 props。 */
    @Builder
    func confirmOverlay() {
        if (this.confirmOpen) {
            Stack(alignContent: Alignment.Center) {
                Column()
                    .width(100.percent)
                    .height(100.percent)
                    .backgroundColor(0x66000000)
                    .onClick({ _ => this.resolveConfirm(false) })
                Column(space: 14) {
                    Text(this.confirmText)
                        .fontSize(fsz(13))
                        .fontColor(UI_TOKENS.textPrimary)
                        .textAlign(TextAlign.Center)
                        .maxLines(4)
                    Row(space: 10) {
                        Button(tr("common.cancel"))
                            .height(32)
                            .fontSize(fsz(12))
                            .backgroundColor(UI_TOKENS.bgSurfaceTertiary)
                            .fontColor(UI_TOKENS.textSecondary)
                            .onClick({ _ => this.resolveConfirm(false) })
                        Button(tr("common.ok"))
                            .height(32)
                            .fontSize(fsz(12))
                            .backgroundColor(UI_TOKENS.accent)
                            .fontColor(0xFFFFFFFF)
                            .onClick({ _ => this.resolveConfirm(true) })
                    }
                }
                .width(280)
                .padding(18)
                .borderRadius(16)
                .backgroundColor(UI_TOKENS.bgSurface)
            }
            .width(100.percent)
            .height(100.percent)
        }
    }

    /** 消息详情浮层：标题/元信息 + 文本/Hex/Base64 三视图 + 复制。 */
    @Builder
    func subDetailOverlay() {
        if (this.subDetailOpen) {
            Stack(alignContent: Alignment.Center) {
                Column()
                    .width(100.percent)
                    .height(100.percent)
                    .backgroundColor(0x66000000)
                    .onClick({ _ => this.subDetailOpen = false })
                Column(space: 10) {
                    Row(space: 8) {
                        Text(this.subDetailTitle)
                            .fontSize(fsz(13))
                            .fontWeight(FontWeight.Medium)
                            .fontColor(UI_TOKENS.textPrimary)
                            .layoutWeight(1)
                            .maxLines(1)
                            .textOverflow(TextOverflow.Ellipsis)
                        Text("✕")
                            .fontSize(fsz(14))
                            .fontColor(UI_TOKENS.textTertiary)
                            .padding(4)
                            .onClick({ _ => this.subDetailOpen = false })
                    }
                    .width(100.percent)
                    Text(this.subDetailMeta)
                        .fontSize(fsz(10))
                        .fontColor(UI_TOKENS.textTertiary)
                        .width(100.percent)
                        .maxLines(2)
                    Row(space: 6) {
                        this.detailViewChip(tr("value.format.text"), "text")
                        this.detailViewChip("Hex", "hex")
                        this.detailViewChip("Base64", "base64")
                    }
                    .width(100.percent)
                    Scroll() {
                        Text(this.subDetailText())
                            .fontSize(fsz(11))
                            .fontFamily("HarmonyOS Sans Mono")
                            .fontColor(UI_TOKENS.textPrimary)
                            .width(100.percent)
                            .textAlign(TextAlign.Start)
                    }
                    .width(100.percent)
                    .height(240)
                    .padding(10)
                    .backgroundColor(UI_TOKENS.bgSurfaceTertiary)
                    .borderRadius(8)
                    .align(Alignment.TopStart)
                    Row(space: 10) {
                        Button(tr("value.copy"))
                            .height(32)
                            .fontSize(fsz(12))
                            .layoutWeight(1)
                            .backgroundColor(UI_TOKENS.bgSurfaceTertiary)
                            .fontColor(UI_TOKENS.accent)
                            .borderRadius(8)
                            .onClick({ _ => this.copySubDetail() })
                        Button(tr("ui.action.close"))
                            .height(32)
                            .fontSize(fsz(12))
                            .layoutWeight(1)
                            .backgroundColor(UI_TOKENS.accent)
                            .fontColor(0xFFFFFFFF)
                            .borderRadius(8)
                            .onClick({ _ => this.subDetailOpen = false })
                    }
                    .width(100.percent)
                }
                .width(520)
                .constraintSize(maxWidth: 92.percent)
                .padding(18)
                .borderRadius(16)
                .backgroundColor(UI_TOKENS.bgSurface)
            }
            .width(100.percent)
            .height(100.percent)
        }
    }

    @Builder
    func detailViewChip(label: String, view: String) {
        Text(label)
            .fontSize(fsz(11))
            .fontColor(if (this.subDetailView == view) { UI_TOKENS.accent } else { UI_TOKENS.textSecondary })
            .padding(left: 10, right: 10, top: 4, bottom: 4)
            .backgroundColor(if (this.subDetailView == view) { UI_TOKENS.accentWash } else { UI_TOKENS.bgSurfaceTertiary })
            .borderRadius(7)
            .onClick({ _ => this.subDetailView = view })
    }

    @Builder
    func moveRow(label: String, target: String) {
        Text(label)
            .fontSize(fsz(14))
            .fontColor(if (target.size == 0) { UI_TOKENS.textSecondary } else { UI_TOKENS.textPrimary })
            .width(100.percent)
            .height(48)
            .textAlign(TextAlign.Center)
            .onClick({ _ => this.applyMove(target) })
    }

    @Builder
    func movePickerOverlay() {
        if (this.movePickerOpen) {
            Stack(alignContent: Alignment.Bottom) {
                Column()
                    .width(100.percent)
                    .height(100.percent)
                    .backgroundColor(0x66000000)
                    .onClick({ _ => this.movePickerOpen = false })
                Column() {
                    Row() {
                        Text(tr("common.cancel"))
                            .fontSize(fsz(14))
                            .fontColor(UI_TOKENS.textSecondary)
                            .padding(left: 14, right: 14, top: 10, bottom: 10)
                            .onClick({ _ => this.movePickerOpen = false })
                        Text(tr("ui.folderMove.title"))
                            .fontSize(fsz(14))
                            .fontWeight(FontWeight.Medium)
                            .fontColor(UI_TOKENS.textPrimary)
                            .layoutWeight(1)
                            .textAlign(TextAlign.Center)
                        Text("")
                            .width(56)
                    }
                    .width(100.percent)
                    .alignItems(VerticalAlign.Center)
                    Scroll() {
                        Column() {
                            this.moveRow(tr("ui.folderMove.ungroupedTop"), "")
                            ForEach(this.folders,
                                itemGenerator: { folder: String, index: Int64 => this.moveRow(folder, folder) },
                                keyGenerator: { folder: String, index: Int64 => "mv-" + folder })
                        }
                        .width(100.percent)
                    }
                    .width(100.percent)
                    .height(260)
                    .scrollBar(BarState.Off)
                }
                .width(100.percent)
                .backgroundColor(UI_TOKENS.bgSurface)
                .borderRadius(18)
            }
            .width(100.percent)
            .height(100.percent)
        }
    }

    @Builder
    func connPaneView() {
        ConnPane(
            themeVersion: this.themeVersion,
            stateKind: this.stateKind,
            notice: this.connNotice,
            detailText: this.detailText,
            rows: this.connRowsList,
            profileTotal: this.connProfileTotal,
            folderTotal: this.folders.size,
            activeIndex: this.activeProfileIndex,
            onToggleFolder: { name => this.toggleFolder(name) },
            onCreateFolder: { => this.createFolder() },
            onCreateSubFolder: { name => this.createFolder(parent: name) },
            onDeleteFolder: { name: String =>
                let parent = folderPathParent(name)
                let rescue = if (parent.size > 0) { tf("conn.rescue.parent", [folderPathLeaf(parent)]) } else { tr("conn.group.ungrouped") }
                this.confirmThen(tf("conn.confirm.deleteFolder", [folderPathLeaf(name), rescue]),
                    { => this.deleteFolder(name) })
            },
            onCopyFolder: { name: String => this.copyFolder(name) },
            onConnectEntry: { index: Int64 =>
                if (index >= 0 && index < this.profiles.size) {
                    if (this.profiles[index].credentialPending) {
                        this.promptPendingCredential(index)
                    } else if (this.connAlive && this.activeProfileIndex == index) {
                        this.openOverview()
                    } else {
                        this.activeProfileIndex = index
                        this.connectingIndex = index
                        this.loadAndConnect(this.profiles[index])
                        // 参考版 selectConnection 落在「概览」子页，键页由顶部 tab 进入。
                        this.openOverview()
                    }
                }
            },
            onRetryEntry: { index: Int64 => this.retryEntry(index) },
            onDeleteEntry: { index: Int64 =>
                if (index >= 0 && index < this.profiles.size) {
                    let targetName = this.profiles[index].displayName()
                    this.confirmThen(tf("conn.confirm.deleteEntry", [targetName]), { => this.dropProfileAt(index) })
                }
            },
            onCopyEntry: { index: Int64 => this.copyEntry(index) },
            onMoveEntry: { index: Int64 => this.openMovePicker(index) },
            onDropEntryOnEntry: { from: Int64, target: Int64, targetGroup: String =>
                this.dropEntryOnEntry(from, target, targetGroup)
            },
            onDropEntryOnFolder: { index: Int64, folder: String => this.dropEntryOnFolder(index, folder) },
            onDropEntryToEdge: { index: Int64, atTop: Bool => this.dropEntryToEdge(index, atTop) },
            onDropFolderOnFolder: { from: String, target: String => this.dropFolderOnFolder(from, target) },
            onDropFolderToEdge: { folder: String, atTop: Bool => this.dropFolderToEdge(folder, atTop) },
            onRowSwipeActive: { active: Bool => this.connSwipeActive = active },
            entryInfo: { index: Int64 => this.entryHoverText(index) },
            onEditEntry: { index: Int64 =>
                if (index >= 0 && index < this.profiles.size) {
                    this.openConnEdit(index)
                }
            },
            onBeginRename: { name => this.beginRename(name) },
            onCompose: { => this.openConnCreate() })
    }

    /**
     * 宽屏三栏工作区（参考版 Index.keysWorkspace / plan.columns=3）：
     * 左侧连接列表（默认 216vp，对应 connsWidth），右侧「概览 / 键」子页；
     * 键子页内部再分键列表 + 值预览两栏（KeyPane wide 模式，默认 320vp）。
     */
    @Builder
    func connWorkspaceWide() {
        Row() {
            Column() {
                this.connPaneView()
            }
            .width(this.connsWidth)
            .height(100.percent)
            // hover 概要与右键菜单是自绘浮层，三栏时要越过右侧面板显示。
            .zIndex(20)
            // 参考版是 ConnPane 自带的右边框；本绑定 border 只支持四边同宽，
            // 用 1vp 竖线等价替代，避免四边都出线。
            Column()
                .width(1)
                .height(100.percent)
                .backgroundColor(UI_TOKENS.border)
            Column() {
                this.connSubTabs()
                Column() {
                    if (this.connTab == "server") {
                        this.serverPaneView()
                    } else {
                        this.keyPaneView()
                    }
                }
                .width(100.percent)
                .layoutWeight(1)
            }
            .layoutWeight(1)
            .height(100.percent)
        }
        .width(100.percent)
        .layoutWeight(1)
        .transition(paneTransition())
    }

    func build() {
        Column() {
            // 主题/字号切换时 themeVersion 变化，用 key 重建整棵 UI 树，
            // 让所有面板按最新 UI_TOKENS 重新求值（全局 token 不是响应式状态）。
            ForEach(this.themeKeyItems(),
                itemGenerator: { v: Int64, idx: Int64 =>
                    Stack(alignContent: Alignment.TopStart) {
                    Column() {
            Stack(alignContent: Alignment.Bottom) {
            Row() {
                // ---- 左侧导航轨（宽屏） ----
                if (!this.phoneDock) {
                    this.navRail()
                }

                // ---- 右侧主区 ----
                Column() {
                    if (this.nav == NAV_CONN) {
                    if (this.threeCol) {
                        this.connWorkspaceWide()
                    } else {
                    Column() {
                        this.connPaneView()
                    }
                    .width(100.percent)
                    .height(100.percent)
                    .transition(paneTransition())
                    }
                } else if (this.nav == NAV_CONSOLE) {
                    Column() {
                    ConsolePane(
                        themeVersion: this.themeVersion,
                        connected: this.connAlive,
                        lines: this.consoleLines,
                        history: this.history,
                        cmdText: this.cmdText,
                        suggestions: this.suggestions,
                        shortcutHints: this.shortcutHints,
                        onCmdChange: { value =>
                            this.cmdText = value
                            this.refreshSuggestions(value)
                        },
                        onRun: { => this.runCommand() },
                        onHistory: { item => this.reuseHistory(item) },
                        onSuggest: { item => this.applySuggestion(item) },
                        dbText: this.dbText,
                        bottomInset: this.consoleBottomState,
                        onToggleDbPicker: { => this.openDbPicker() },
                        onKeyboardActive: { active => this.setInputKeyboard(active, false) })
                    }
                    .width(100.percent)
                    .height(100.percent)
                    .transition(paneTransition())
                } else if (this.nav == NAV_KEYS) {
                    if (this.threeCol) {
                        this.connWorkspaceWide()
                    } else {
                    Column() {
                        this.connSubTabs()
                        if (this.connTab == "server") {
                            this.serverPaneView()
                        } else {
                            this.keyPaneView()
                        }
                    }
                    .width(100.percent)
                    .height(100.percent)
                    .transition(paneTransition())
                    }
                } else if (this.nav == NAV_PUBSUB) {
                    Column() {
                    PubSubPane(
                        themeVersion: this.themeVersion,
                        bottomInset: this.pubBottomState,
                        onKeyboardActive: { active => this.setInputKeyboard(active, true) },
                        onKeyPickerChange: { open =>
                            this.pubPickerOpen = open
                            this.refreshShellInsets()
                        },
                        closePickerSignal: this.pubPickerCloseSignal,
                        tab: this.pubTab,
                        labels: this.subLabels,
                        messages: this.subMessages,
                        onOpenMessage: { index => this.openSubMessage(index) },
                        onChannelViewChange: { view => this.handleSubChannelView(view) },
                        channelInput: this.subInput,
                        filterInput: this.subFilter,
                        patternMode: this.subPatternMode,
                        paused: this.subPaused,
                        pausedCount: this.subPausedCount,
                        status: this.subStatus,
                        streamKeyLabels: this.streamKeyLabels,
                        streamKeyInput: this.streamKeyInput,
                        streamSelected: this.streamSelected,
                        streamEntries: this.streamEntries,
                        streamFields: this.streamFields,
                        streamStatus: this.streamStatus,
                        streamCanMore: this.streamCanMore,
                        streamView: this.streamView,
                        groupInput: this.streamGroupInput,
                        consumerInput: this.streamConsumerInput,
                        groupStatus: this.streamGroupStatus,
                        groups: this.streamGroups,
                        pending: this.streamPending,
                        selectedGroup: this.streamSelectedGroup,
                        pubChannel: this.pubChannel,
                        pubPayload: this.pubPayload,
                        pubReceipts: this.pubReceipts,
                        onTab: { tab => this.switchPubTab(tab) },
                        onInput: { value => this.subInput = value },
                        onToggleMode: { => this.subPatternMode = !this.subPatternMode },
                        onSubscribe: { => this.subscribeChannel() },
                        onUnsubscribe: { index => this.unsubscribeAt(index) },
                        onFilter: { value =>
                            this.subFilter = value
                            this.rebuildSubMessages()
                        },
                        onTogglePause: { => this.toggleSubPause() },
                        onStreamKeyInput: { value => this.streamKeyInput = value },
                        onLoadStreamKeys: { => this.loadStreamKeys() },
                        onSelectStream: { index => this.selectStreamAt(index) },
                        onStreamFields: { value => this.streamFields = value },
                        onXadd: { => this.xaddStream() },
                        onLoadMoreStream: { => this.loadStreamPage(true) },
                        onStreamView: { view =>
                            this.streamView = view
                            if (view == "groups" && this.streamSelected.size > 0 && this.streamGroups.size == 0) {
                                this.refreshStreamGroups()
                            }
                        },
                        onGroupInput: { value => this.streamGroupInput = value },
                        onConsumerInput: { value => this.streamConsumerInput = value },
                        onSelectGroup: { name => this.selectStreamGroup(name) },
                        onCreateGroup: { => this.createStreamGroup() },
                        onRefreshGroups: { => this.refreshStreamGroups() },
                        onDestroyGroup: { name => this.destroyStreamGroup(name) },
                        onReadGroup: { newMessages => this.readStreamGroup(newMessages) },
                        onAckPending: { id => this.ackStreamPending(id) },
                        onClaimPending: { id => this.claimStreamPending(id) },
                        onPubChannel: { value => this.pubChannel = value },
                        onPubPayload: { value => this.pubPayload = value },
                        onPublish: { => this.publishMessage() })
                    }
                    .width(100.percent)
                    .height(100.percent)
                    .transition(paneTransition())
                } else if (this.nav == NAV_SETTINGS) {
                    Column() {
                    SettingsPane(
                        themeVersion: this.themeVersion,
                        themeMode: this.themeMode,
                        language: this.languageSetting,
                        effectiveLanguage: this.effectiveLanguage,
                        monoFont: this.monoFont,
                        timeDisplay: this.timeDisplay,
                        binaryDisplay: this.binaryDisplay,
                        dangerConfirm: this.dangerConfirm,
                        refreshInterval: this.refreshIntervalText,
                        consoleBuffer: this.consoleBufferText,
                        readOnly: this.readOnly,
                        status: this.settingsStatus,
                        diagLines: this.diagLines,
                        diagStatus: this.diagStatus,
                        diagHost: this.host,
                        diagPort: this.port,
                        diagDb: this.dbText,
                        diagPassword: this.password,
                        diagMode: this.connMode,
                        onDiagHost: { value => this.host = value },
                        onDiagPort: { value => this.port = value },
                        onDiagDb: { value => this.dbText = value },
                        onDiagPassword: { value => this.password = value },
                        onDiagMode: { value => this.connMode = value },
                        onDiagConnect: { => this.doConnect() },
                        onDiagReconnect: { => this.doConnect() },
                        onDiagDisconnect: { => this.doDisconnect() },
                        logRows: this.logRows,
                        logCount: this.logCount,
                        logFileKb: this.logFileKb,
                        logPersistOn: this.logPersistOn,
                        onToggleLogPersist: { => this.toggleLogPersist() },
                        feedbackLoading: this.feedbackLoading,
                        feedbackError: this.feedbackError,
                        feedbackRows: this.feedbackRows,
                        feedbackSource: this.feedbackSource,
                        appVersion: this.buildInfo.version,
                        buildTime: this.buildInfo.buildTime,
                        buildId: this.buildInfo.buildId,
                        targetApi: this.buildInfo.targetApi,
                        onSet: { key, value => this.applySettingValue(key, value) },
                        onRefreshInterval: { value => this.setRefreshInterval(value) },
                        onConsoleBuffer: { value => this.setConsoleBuffer(value) },
                        onToggleReadOnly: { => this.toggleReadOnly() },
                        onResetAppearance: { => this.resetAppearanceSettings() },
                        probeBytes: parseCount(this.settingsValue(KEY_PROBE_BYTES)),
                        viewBytes: parseCount(this.settingsValue(KEY_VIEW_BYTES)),
                        hardBytes: parseCount(this.settingsValue(KEY_HARD_BYTES)),
                        onSetLimit: { key: String, value: Int64 => this.applySettingValue(key, value.toString()) },
                        restoreScroll: this.settingsScrollPos,
                        onScrollPos: { y: Float64 => this.settingsScrollPos = y },
                        onRunDiag: { => this.runSelfCheck() },
                        onDiagProbe: { => this.runDiagProbe() },
                        onDiagDataCheck: { => this.runDiagData() },
                        onDiagFormatCheck: { => this.runDiagFormat() },
                        onDiagSubscribe: { => this.runDiagSubscribe() },
                        onDiagStress: { => this.runStressDemo() },
                        onClearLog: { => this.clearLog() },
                        onRefreshLog: { => this.refreshLogView() },
                        onLoadFeedback: { force => this.loadFeedback(force) },
                        onOpenLink: { url => this.openExternalLink(url) },
                        onExportConfig: { => this.exportConfig() },
                        onImportConfig: { raw => this.importConfig(raw) },
                        onClearCredentials: { => this.clearAllCredentials() },
                        configStatus: this.configStatus,
                        widthVp: this.widthVp)
                    }
                    .width(100.percent)
                    .height(100.percent)
                    .transition(paneTransition())
                } else {
                    Column() {
                    PlaceholderPane(title: navTitle(this.nav), hint: navHint(this.nav))
                    }
                    .width(100.percent)
                    .height(100.percent)
                    .transition(paneTransition())
                }
                }
                .layoutWeight(1)
                .height(100.percent)
                .backgroundColor(UI_TOKENS.bgPage)
            }
            .width(100.percent)
            .height(100.percent)
            .padding(top: currentInsetTop() + 48)
            .onTouch({ event => this.onPageTouch(event) })

                // dock 作为浮层压在内容之上，内容铺满整屏并可从胶囊下方滚过；
                // 上滑隐藏后内容自然铺满到手势区。
                // 键盘弹起（终端输入框聚焦）时自动收起 dock，给输出与输入条腾出空间。
                if (this.phoneDock && !this.consoleInputFocused
                    && !this.pubInputFocused && !this.pubPickerOpen && !this.dbPickerOpen) {
                    this.dockBar()
                }
            }
            .width(100.percent)
            .height(100.percent)
            .backgroundColor(UI_TOKENS.bgPage)
                    }
                    .width(100.percent)
                    .height(100.percent)
                    // 顶栏固定层：状态栏与系统栏色严格一致（避免色带断层），
                    // 仅 48vp 顶栏走玻璃透镜，键盘弹起时顶栏始终贴住屏幕顶部。
                    Column() {
                        Row()
                            .width(100.percent)
                            .height(currentInsetTop())
                            .backgroundColor(UI_TOKENS.bgSurface)
                        Column() {
                            this.topBar()
                        }
                        .width(100.percent)
                        .linearGradient(angle: 180.0, colors: headerGlassColors())
                        .backdropBlur(14.0)
                        .borderWidth(EdgeWidths(bottom: 1))
                        .borderColor(UI_TOKENS.border)
                    }
                    .width(100.percent)
                    Text("")
                        .id("db-picker-blur-anchor")
                        .focusable(true)
                        .width(1)
                        .height(1)
                        .opacity(0.0)
                    this.connDialogOverlay()
                    this.folderDialogOverlay()
                    this.dbPickerOverlay()
                    this.confirmOverlay()
                    this.movePickerOverlay()
                    this.subDetailOverlay()
                    }
                    .width(100.percent)
                    .height(100.percent)
                    .backgroundColor(UI_TOKENS.bgPage)
                    .expandSafeArea(types: [SafeAreaType.System, SafeAreaType.Cutout],
                        edges: [SafeAreaEdge.Top, SafeAreaEdge.Bottom])
                },
                keyGenerator: { v: Int64, idx: Int64 => v.toString() })
        }
        .width(100.percent)
        .height(100.percent)
        .onAreaChange({ oldArea, area =>
            let height = area.height.value
            if (height > 0.0) {
                let wasResized = this.isRootShrunk(height)
                this.rootCurHeight = height
                if (!windowKeyboardUp && (this.rootBaseHeight <= 0.0 || height > this.rootBaseHeight)) {
                    this.rootBaseHeight = height
                }
                let nowResized = this.isRootShrunk(height)
                if (wasResized != nowResized && (this.consoleInputFocused || this.pubInputFocused)) {
                    this.refreshShellInsets()
                }
            }
            this.applyWidth(area.width.value)
        })
        // 全局快捷键需要根节点持有焦点，否则未点过任何控件时 Ctrl+K 等无效。
        .id("app-root")
        .focusable(true)
        .defaultFocus(true)
        .onKeyEvent({ event => this.onGlobalKey(event) })
        .onAppear({ =>
            // 冷启动基线打点：与 "Cangjie runtime started" 的时间差即首帧耗时（8.4）。
            Hilog.info(1, "ReddyCJ", "first frame")
            this.folders = loadFolders()
            this.collapsedGroups = loadCollapsed()
            this.profiles = loadProfiles()
            this.refreshProfileLabels()
            this.viewer.loadPreferences()
            this.loadSettings()
            this.refreshShellInsets()
            this.reloadHistory()
            this.reloadShortcuts()
            this.loadPersistedLog()
            this.refreshLogView()
            if (lastProfileProblem.size > 0) {
                this.setConnState(KIND_CONN_CONFIG_CORRUPTED, "")
                this.connNotice = tf("ui.conn.damaged", [lastProfileProblem])
                this.logEvent("E", "conn", lastProfileProblem)
            }
            if (this.settingsStatus.size > 0) {
                this.logEvent("E", "ui", this.settingsStatus)
            }
        })
    }
}

