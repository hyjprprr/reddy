package ohos_app_cangjie_entry.ui

import kit.ArkUI.*
import ohos.arkui.state_macro_manage.*
import ohos.arkui.state_management.AppStorage
import ohos.arkui.ui_context.{AnimatorDirection, AnimatorFill, AnimatorOptions, AnimatorResult}
import std.collection.ArrayList
import ohos.device_info.DeviceInfo
import ohos_app_cangjie_entry.ffi.copyPlainText
import reddy_engine.{ACT_BACK, ACT_REFRESH, ACT_SEARCH, ACT_TERMINAL, KEY_LANGUAGE, breakpointLabel, breakpointOf, shortcutHint}
import reddy_engine.i18n.*

let SETTINGS_ISSUE_URL: String = "https://github.com/hyjprprr/reddy/issues"
let SETTINGS_ISSUE_HINT: String = "github.com/hyjprprr/reddy/issues"
let SETTINGS_REPO_URL: String = "https://github.com/hyjprprr/reddy"
let SETTINGS_REPO_HINT: String = "github.com/hyjprprr/reddy"
let SETTINGS_LICENSE_LINE: String = "MIT License"

func maskSecret(value: String): String {
    let count = if (value.size > 8) { 8 } else { value.size }
    let builder = StringBuilder()
    var i: Int64 = 0
    while (i < count) {
        builder.append("•")
        i += 1
    }
    return builder.toString()
}

func logLevelColor(level: String): Int64 {
    if (level == "E") {
        return UI_TOKENS.danger
    }
    if (level == "W") {
        return UI_TOKENS.warn
    }
    if (level == "D") {
        return UI_TOKENS.textTertiary
    }
    return UI_TOKENS.accent
}

func settingsInfoText(value: String): String {
    return if (value.size > 0) { value } else { tr("settings.info.notInjected") }
}

func deviceModelText(): String {
    try {
        let model = DeviceInfo.productModel
        return if (model.size > 0) { model } else { tr("settings.info.unknownDevice") }
    } catch (err: Exception) {
        return tr("settings.info.unknownDevice")
    }
}

func deviceOsText(): String {
    try {
        let version = DeviceInfo.displayVersion
        return if (version.size > 0) { version } else { tr("settings.info.unknownVersion") }
    } catch (err: Exception) {
        return tr("settings.info.unknownVersion")
    }
}

func deviceSdkText(): String {
    try {
        return DeviceInfo.sdkApiVersion.toString()
    } catch (err: Exception) {
        return tr("settings.info.notInjected")
    }
}

func deviceKindText(): String {
    try {
        let kind = DeviceInfo.deviceType
        return if (kind.size > 0) { kind } else { tr("settings.info.unknownDevice") }
    } catch (err: Exception) {
        return tr("settings.info.unknownDevice")
    }
}

func shortcutActionLabel(action: String): String {
    if (action == ACT_TERMINAL) {
        return tr("settings.shortcut.terminal")
    }
    if (action == ACT_SEARCH) {
        return tr("settings.shortcut.search")
    }
    if (action == ACT_REFRESH) {
        return tr("settings.shortcut.refresh")
    }
    if (action == ACT_BACK) {
        return tr("settings.shortcut.back")
    }
    return action
}

/**
 * 设置面板：左侧竖排分区栏（常规/诊断/日志/反馈/关于）+ 右侧卡片分组。
 * 选项与校验由 `engine/settings_model` 决定，面板只负责展示与回调。
 */
@Component
public class SettingsPane {
    @Prop
    var themeVersion: Int64
    @Prop
    var themeMode: String
    @Prop
    var language: String
    @Prop
    var effectiveLanguage: String
    @Prop
    var monoFont: String
    @Prop
    var timeDisplay: String
    @Prop
    var binaryDisplay: String
    @Prop
    var dangerConfirm: String
    @Prop
    var refreshInterval: String
    @Prop
    var consoleBuffer: String
    @Prop
    var readOnly: Bool
    @Prop
    var status: String
    @Prop
    var diagLines: ArrayList<String>
    @Prop
    var diagStatus: String
    @Prop
    var diagHost: String
    @Prop
    var diagPort: String
    @Prop
    var diagDb: String
    @Prop
    var diagPassword: String
    @Prop
    var diagMode: String
    @Prop
    var onDiagHost: (String) -> Unit
    @Prop
    var onDiagPort: (String) -> Unit
    @Prop
    var onDiagDb: (String) -> Unit
    @Prop
    var onDiagPassword: (String) -> Unit
    @Prop
    var onDiagMode: (String) -> Unit
    @Prop
    var onDiagConnect: () -> Unit
    @Prop
    var onDiagReconnect: () -> Unit
    @Prop
    var onDiagDisconnect: () -> Unit
    @Prop
    @Watch[onLogRowsChanged]
    var logRows: ArrayList<LogRow>
    @Prop
    var logCount: Int64
    @Prop
    var logFileKb: String
    @Prop
    var logPersistOn: Bool
    @Prop
    var onToggleLogPersist: () -> Unit
    @Prop
    var feedbackLoading: Bool
    @Prop
    var feedbackError: String
    @Prop
    var feedbackRows: ArrayList<IssueRow>
    @Prop
    var feedbackSource: String
    @Prop
    var appVersion: String
    @Prop
    var buildTime: String
    @Prop
    var buildId: String
    @Prop
    var targetApi: String
    @Prop
    var onSet: (String, String) -> Unit
    @Prop
    var onRefreshInterval: (String) -> Unit
    @Prop
    var onConsoleBuffer: (String) -> Unit
    @Prop
    var onToggleReadOnly: () -> Unit
    @Prop
    var onResetAppearance: () -> Unit
    @Prop
    var probeBytes: Int64
    @Prop
    var viewBytes: Int64
    @Prop
    var hardBytes: Int64
    @Prop
    var onSetLimit: (String, Int64) -> Unit
    @Prop
    var onRunDiag: () -> Unit
    @Prop
    var onDiagProbe: () -> Unit
    @Prop
    var onDiagDataCheck: () -> Unit
    @Prop
    var onDiagFormatCheck: () -> Unit
    @Prop
    var onDiagSubscribe: () -> Unit
    @Prop
    var onDiagStress: () -> Unit
    @Prop
    var onClearLog: () -> Unit
    @Prop
    var onRefreshLog: () -> Unit
    @Prop
    var onLoadFeedback: (Bool) -> Unit
    @Prop
    var onOpenLink: (String) -> Unit
    @Prop
    var onExportConfig: () -> Unit
    @Prop
    var onImportConfig: (String) -> Unit
    @Prop
    var onClearCredentials: () -> Unit
    @Prop
    var configStatus: String
    /** 当前窗口宽度（vp）：设置「当前窗口」卡片展示与断点判断。 */
    @Prop
    var widthVp: Float64

    @State
    @Watch[onSectionChanged]
    var section: String = "general"

    @State
    var pressedSection: String = ""

    @State
    var sectPillY: Float64 = 0.0
    @State
    var sectPillH: Float64 = 34.0

    @State
    var gripEnabled: Bool = true

    /** 握持手：right 默认（栏目在左）/ left（栏目让到右侧）。 */
    @State
    var gripHand: String = "right"

    private var gripAnimator: ?AnimatorResult = None

    @State
    var importOpen: Bool = false

    @State
    var importText: String = ""

    @State
    var diagShowPassword: Bool = false

    @State
    var diagContentH: Float64 = 0.0

    @State
    var diagViewH: Float64 = 0.0

    @State
    var logFilterKey: String = "all"

    @State
    var filteredLogRows: ArrayList<LogRow> = ArrayList<LogRow>()

    @Prop
    var restoreScroll: Float64
    @Prop
    var onScrollPos: (Float64) -> Unit

    private let settingsScroller: Scroller = Scroller()

    public func aboutToAppear(): Unit {
        this.rebuildLogRows()
        this.sectPillY = this.sectSlotY(this.sectIndex())
        this.sectPillH = this.sectSlotH()
        this.gripEnabled = loadGripEnabled()
        AppStorage.setOrCreate<Bool>("smartGripEnabled", this.gripEnabled)
        if (this.gripEnabled) {
            gripRequestPermissionAndSubscribe()
        }
        this.startGripPoll()
    }

    public func aboutToDisappear(): Unit {
        this.stopGripPoll()
        gripUnsubscribeHoldingHand()
    }

    /** vsync 轮询模块级握姿状态并搬到 @State：JS 回调线程不直接写组件状态。 */
    private func startGripPoll(): Unit {
        match (this.gripAnimator) {
            case Some(_) => return
            case None => ()
        }
        try {
            let opts = AnimatorOptions(duration: 16, easing: "linear", delay: 0,
                fill: AnimatorFill.Forwards, direction: AnimatorDirection.Normal, iterations: -1,
                begin: 0.0, end: 1.0)
            let anim = getUIContext().createAnimator(opts)
            anim.onFrame = { _ =>
                gripCheckPending(this.gripEnabled)
                let hand = currentGripHand()
                if (hand != this.gripHand) {
                    let target = hand
                    getUIContext().animateTo(AnimateParam(duration: 320, curve: Curve.Friction), { =>
                        this.gripHand = target
                    })
                }
            }
            anim.play()
            this.gripAnimator = Some(anim)
        } catch (err: Exception) {
            this.gripAnimator = None
        }
    }

    private func stopGripPoll(): Unit {
        match (this.gripAnimator) {
            case Some(anim) =>
                try {
                    anim.cancel()
                } catch (err: Exception) {
                    ()
                }
                this.gripAnimator = None
            case None => ()
        }
    }

    /** 开关切换：开启时持久化并申请授权订阅；关闭时持久化、退订并回到右手默认布局。 */
    private func toggleGrip(): Unit {
        this.gripEnabled = !this.gripEnabled
        saveGripEnabled(this.gripEnabled)
        AppStorage.setOrCreate<Bool>("smartGripEnabled", this.gripEnabled)
        if (this.gripEnabled) {
            gripRequestPermissionAndSubscribe()
        } else {
            gripUnsubscribeHoldingHand()
            getUIContext().animateTo(AnimateParam(duration: 320, curve: Curve.Friction), { =>
                this.gripHand = "right"
            })
        }
    }

    func onLogRowsChanged(): Unit {
        this.rebuildLogRows()
    }

    private func sectSlotH(): Float64 {
        return 34.0
    }

    private func sectSlotStep(): Float64 {
        return this.sectSlotH() + 4.0
    }

    private func sectIndex(): Int64 {
        if (this.section == "diag") {
            return 1
        }
        if (this.section == "logs") {
            return 2
        }
        if (this.section == "feedback") {
            return 3
        }
        if (this.section == "about") {
            return 4
        }
        return 0
    }

    private func sectSlotY(index: Int64): Float64 {
        return Float64(index) * this.sectSlotStep()
    }

    /** 纵向两段动画：先拉伸覆盖旧+新跨距，再阻尼收拢到目标槽位。 */
    func onSectionChanged(): Unit {
        let curY = this.sectPillY
        let curB = this.sectPillY + this.sectPillH
        let tY = this.sectSlotY(this.sectIndex())
        let tB = tY + this.sectSlotH()
        let sTop = if (curY < tY) { curY } else { tY }
        let sBot = if (curB > tB) { curB } else { tB }
        let settle = { => getUIContext().animateTo(AnimateParam(duration: 320, curve: Curve.Friction), { =>
            this.sectPillY = tY
            this.sectPillH = this.sectSlotH()
        }) }
        getUIContext().animateTo(
            AnimateParam(duration: 110, curve: Curve.FastOutSlowIn, onFinish: Some(settle)),
            { =>
                this.sectPillY = sTop
                this.sectPillH = sBot - sTop
            }
        )
    }

    private func rebuildLogRows(): Unit {
        let rows = ArrayList<LogRow>()
        for (row in this.logRows) {
            if (this.logFilterKey == "all" || row.category == this.logFilterKey) {
                rows.add(row)
            }
        }
        this.filteredLogRows = rows
    }

    private func setLogFilter(key: String): Unit {
        if (this.logFilterKey == key) {
            return
        }
        this.logFilterKey = key
        this.rebuildLogRows()
    }

    private func copyDiagnostics(): Unit {
        var text = "Reddy 诊断信息\n" // i18n-ignore: tech
        text += "版本：" + settingsInfoText(this.appVersion) + "\n" // i18n-ignore: tech
        text += "构建时间：" + settingsInfoText(this.buildTime) + "\n" // i18n-ignore: tech
        text += "构建标识：" + settingsInfoText(this.buildId) + "\n" // i18n-ignore: tech
        text += "目标 API：" + settingsInfoText(this.targetApi) + "\n" // i18n-ignore: tech
        text += "设备：" + deviceModelText() + "\n" // i18n-ignore: tech
        text += "系统版本：" + deviceOsText() + "\n" // i18n-ignore: tech
        text += "SDK API：" + deviceSdkText() + "\n"
        if (this.logRows.size > 0) {
            text += "最近日志：\n" // i18n-ignore: tech
            var i: Int64 = 0
            while (i < this.logRows.size && i < 20) {
                let row = this.logRows[i]
                text += row.fullTime + " [" + row.level + "/" + row.category + "] " + row.message + "\n"
                i += 1
            }
        }
        let failure = copyPlainText(text)
        let message = if (failure.size == 0) {
            tr("diag.copyDone")
        } else {
            tf("diag.copyFailed", [failure])
        }
        getUIContext().getPromptAction().showToast(ShowToastOptions(message: message, duration: 1500))
    }

    @Builder
    func optionRow(title: String, key: String, current: String, options: ArrayList<String>, labels: ArrayList<String>) {
        if (title.size > 0) {
            Text(title)
                .fontSize(fsz(12))
                .fontColor(UI_TOKENS.textSecondary)
                .width(100.percent)
                .textAlign(TextAlign.Center)
                .margin(top: 12)
        }
        Row(space: 6) {
            ForEach(labels,
                itemGenerator: { label: String, index: Int64 =>
                    Button(label)
                        .fontSize(fsz(11))
                        .fontWeight(FontWeight.Normal)
                        .height(32)
                        .layoutWeight(1)
                        .padding(0)
                        .backgroundColor(if (index < options.size && options[index] == current) { UI_TOKENS.accentWash } else { UI_TOKENS.bgSurfaceTertiary })
                        .fontColor(if (index < options.size && options[index] == current) { UI_TOKENS.accent } else { UI_TOKENS.textSecondary })
                        .border(width: 1, color: if (index < options.size && options[index] == current) { UI_TOKENS.accentBorder } else { Color.Transparent })
                        .borderRadius(8)
                        .onClick({ _ =>
                            if (index < options.size) {
                                this.onSet(key, options[index])
                            }
                        })
                },
                keyGenerator: { label: String, index: Int64 => "opt-${key}-${index}-${label}" })
        }
        .width(100.percent)
        .margin(top: 6)
    }

    @Builder
    func sectionTitle(text: String) {
        Text(text)
            .fontSize(fsz(11))
            .fontColor(UI_TOKENS.textTertiary)
            .width(100.percent)
            .padding(left: 2, bottom: 6)
    }

    @Builder
    func infoRow(title: String, value: String) {
        Row() {
            Text(title)
                .fontSize(fsz(11.5))
                .fontColor(UI_TOKENS.textSecondary)
                .maxLines(1)
                .constraintSize(minWidth: 64)
            Text(value)
                .fontSize(fsz(11.5))
                .fontColor(UI_TOKENS.textPrimary)
                .textAlign(TextAlign.End)
                .layoutWeight(1)
                .maxLines(2)
                .textOverflow(TextOverflow.Ellipsis)
                .margin(left: 8)
        }
        .width(100.percent)
        .alignItems(VerticalAlign.Top)
    }

    @Builder
    func linkRow(title: String, url: String, hint: String) {
        Row(space: 8) {
            Column(space: 2) {
                Text(title)
                    .fontSize(fsz(11.5))
                    .fontColor(UI_TOKENS.textPrimary)
                Text(hint)
                    .fontSize(fsz(10.5))
                    .fontColor(UI_TOKENS.textTertiary)
            }
            .alignItems(HorizontalAlign.Start)
            .layoutWeight(1)
            Text("↗")
                .fontSize(fsz(13))
                .fontColor(UI_TOKENS.accent)
        }
        .width(100.percent)
        .padding(left: 10, right: 10, top: 8, bottom: 8)
        .borderRadius(8)
        .backgroundColor(UI_TOKENS.bgSurfaceTertiary)
        .onClick({ _ => this.onOpenLink(url) })
    }

    @Builder
    func logFilterChip(key: String, label: String) {
        Text(label)
            .fontSize(fsz(11))
            .height(32)
            .padding(left: 10, right: 10)
            .textAlign(TextAlign.Center)
            .fontColor(if (this.logFilterKey == key) { UI_TOKENS.accent } else { UI_TOKENS.textSecondary })
            .backgroundColor(if (this.logFilterKey == key) {
                UI_TOKENS.accentSoft
            } else {
                UI_TOKENS.bgSurfaceTertiary
            })
            .border(width: 1, color: if (this.logFilterKey == key) {
                UI_TOKENS.accentBorder
            } else {
                UI_TOKENS.bgSurfaceTertiary
            })
            .borderRadius(16)
            .onClick({ _ => this.setLogFilter(key) })
    }

    @Builder
    func issueRow(item: IssueRow) {
        Column(space: 3) {
            Row(space: 6) {
                Text(if (item.state == "closed") { "●" } else { "○" })
                    .fontSize(fsz(10))
                    .fontColor(if (item.state == "closed") { UI_TOKENS.textTertiary } else { UI_TOKENS.accent })
                Text(item.title)
                    .fontSize(fsz(11.5))
                    .fontColor(UI_TOKENS.textPrimary)
                    .maxLines(2)
                    .textOverflow(TextOverflow.Ellipsis)
                    .layoutWeight(1)
            }
            .width(100.percent)
            Row() {
                Text("#" + item.number.toString())
                    .fontSize(fsz(10))
                    .fontFamily("HarmonyOS Sans Mono")
                    .fontColor(UI_TOKENS.accent)
                Text("  ·  " + item.updatedAt)
                    .fontSize(fsz(10))
                    .fontColor(UI_TOKENS.textTertiary)
                if (item.comments > 0) {
                    Text(tf("feedback.comments", [item.comments.toString()]))
                        .fontSize(fsz(10))
                        .fontColor(UI_TOKENS.textTertiary)
                }
            }
            .width(100.percent)
            if (item.labels.size > 0) {
                Row(space: 4) {
                    ForEach(item.labels,
                        itemGenerator: { label: String, index: Int64 =>
                            Text(label)
                                .fontSize(fsz(9))
                                .fontColor(UI_TOKENS.textSecondary)
                                .padding(left: 5, right: 5, top: 1, bottom: 1)
                                .borderRadius(4)
                                .backgroundColor(UI_TOKENS.bgSurfaceTertiary)
                        },
                        keyGenerator: { label: String, index: Int64 => "label-${index}-${label}" })
                }
                .width(100.percent)
            }
        }
        .width(100.percent)
        .padding(left: 10, right: 10, top: 9, bottom: 9)
        .borderRadius(8)
        .backgroundColor(UI_TOKENS.bgSurfaceTertiary)
        .alignItems(HorizontalAlign.Start)
        .onClick({ _ => this.onOpenLink(item.url) })
    }

    @Builder
    func sectionItem(label: String, key: String) {
        Text(label)
            .fontSize(fsz(12))
            .fontColor(if (this.section == key) { UI_TOKENS.accent } else { UI_TOKENS.textSecondary })
            .width(100.percent)
            .height(34)
            .textAlign(TextAlign.Center)
            .maxLines(1)
            .borderRadius(8)
            .backgroundColor(Color.Transparent)
            .scale(x: if (this.pressedSection == key) { 0.96 } else { 1.0 },
                y: if (this.pressedSection == key) { 0.96 } else { 1.0 })
            .onTouch({ event =>
                if (event.eventType == TouchType.Down) {
                    this.pressedSection = key
                } else if (event.eventType == TouchType.Up || event.eventType == TouchType.Cancel) {
                    this.pressedSection = ""
                }
            })
            .onClick({ _ =>
                if (this.section != key) {
                    this.section = key
                    if (key == "feedback") {
                        this.onLoadFeedback(false)
                    }
                }
            })
    }

    @Builder
    func navColumn() {
        Stack(alignContent: Alignment.TopStart) {
            Column(space: 10) {
                Image(BRAND_MARK_URI)
                    .width(28)
                    .height(32)
                    .fillColor(UI_TOKENS.textTertiary)
                    .opacity(0.34)
                ForEach(arrayToList(["R", "E", "D", "D", "Y"]),
                    itemGenerator: { ch: String, index: Int64 =>
                        Text(ch)
                            .fontSize(fsz(18))
                            .fontWeight(FontWeight.Bold)
                            .fontColor(UI_TOKENS.textTertiary)
                            .opacity(0.42)
                            .rotate(angle: 90.0)
                    },
                    keyGenerator: { ch: String, index: Int64 => "wm-${index}-${ch}" })
            }
            .width(100.percent)
            .height(100.percent)
            .alignItems(HorizontalAlign.Center)
            .justifyContent(FlexAlign.Center)
            .padding(bottom: 316)

            Column() {
                Stack(alignContent: Alignment.TopStart) {
                    Column()
                        .width(100.percent)
                        .height(this.sectPillH)
                        .borderRadius(8)
                        .backgroundColor(UI_TOKENS.accentWash)
                        .border(width: 1, color: UI_TOKENS.accentBorder, radius: 8)
                        .offset(x: 0.0, y: this.sectPillY)
                    Column(space: 4) {
                        this.sectionItem(tr("settings.section.general"), "general")
                        this.sectionItem(tr("settings.section.diag"), "diag")
                        this.sectionItem(tr("settings.section.logs"), "logs")
                        this.sectionItem(tr("settings.section.feedback"), "feedback")
                        this.sectionItem(tr("settings.section.about"), "about")
                    }
                    .width(100.percent)
                }
                .width(100.percent)
            }
            .width(100.percent)
            .height(100.percent)
            .justifyContent(FlexAlign.End)
            .padding(left: 6, right: 6, bottom: 130)
        }
        .width(88)
        .height(100.percent)
        .backgroundColor(UI_TOKENS.bgSurface)
        // 握姿切换用 offset 补间而非 if 重建子树：右手 0，左手滑到内容区右侧
        .offset(x: if (this.gripHand == "left") { this.widthVp - 88.0 } else { 0.0 }, y: 0.0)
    }

    @Builder
    func gripRow() {
        Row() {
            Column() {
                Text(tr("settings.general.grip"))
                    .fontSize(fsz(12))
                    .fontColor(UI_TOKENS.textPrimary)
                Text(tr("settings.general.gripHint"))
                    .fontSize(fsz(10))
                    .fontColor(UI_TOKENS.textTertiary)
                    .margin(top: 2)
            }
            .layoutWeight(1)
            .alignItems(HorizontalAlign.Start)
            .margin(right: 8)

            Row() {
                Text("")
                    .width(18)
                    .height(18)
                    .borderRadius(9)
                    .backgroundColor(Color.White)
            }
            .width(40)
            .height(22)
            .borderRadius(11)
            .padding(left: if (this.gripEnabled) { 19 } else { 3 }, right: if (this.gripEnabled) { 3 } else { 19 })
            .backgroundColor(if (this.gripEnabled) { UI_TOKENS.accent } else { UI_TOKENS.bgSurfaceTertiary })
            .onClick({ _ => this.toggleGrip() })
        }
        .width(100.percent)
        .constraintSize(minHeight: 48)
        .padding(top: 6, bottom: 6)
        .margin(top: 12)
        .alignItems(VerticalAlign.Center)
    }

    @Builder
    func shortcutRow(action: String) {
        Row() {
            Text(shortcutActionLabel(action))
                .fontSize(fsz(12))
                .fontColor(UI_TOKENS.textPrimary)
                .layoutWeight(1)
            Text(shortcutHint(action))
                .fontSize(fsz(10.5))
                .fontFamily("HarmonyOS Sans Mono")
                .fontColor(UI_TOKENS.textSecondary)
                .padding(left: 6, right: 6, top: 2, bottom: 2)
                .borderRadius(4)
                .backgroundColor(UI_TOKENS.bgSurfaceTertiary)
        }
        .width(100.percent)
        .margin(top: 8)
        .alignItems(VerticalAlign.Center)
    }

    @Builder
    func windowInfoRow(label: String, value: String) {
        Row() {
            Text(label)
                .fontSize(fsz(12))
                .fontColor(UI_TOKENS.textSecondary)
                .layoutWeight(1)
            Text(value)
                .fontSize(fsz(12))
                .fontColor(UI_TOKENS.textPrimary)
        }
        .width(100.percent)
        .margin(top: 6)
        .alignItems(VerticalAlign.Center)
    }

    @Builder
    func limitRow(title: String, key: String, current: Int64) {
        Row() {
            Text(title)
                .fontSize(fsz(12))
                .fontColor(UI_TOKENS.textSecondary)
                .layoutWeight(1)
            Text(formatBytes(current))
                .fontSize(fsz(12))
                .fontColor(UI_TOKENS.textPrimary)
            Text("−")
                .fontSize(fsz(15))
                .fontColor(UI_TOKENS.accent)
                .padding(left: 14, right: 8)
                .onClick({ _ => this.onSetLimit(key, stepBytes(current, false)) })
            Text("+")
                .fontSize(fsz(15))
                .fontColor(UI_TOKENS.accent)
                .padding(left: 4, right: 4)
                .onClick({ _ => this.onSetLimit(key, stepBytes(current, true)) })
        }
        .width(100.percent)
        .height(36)
        .alignItems(VerticalAlign.Center)
    }

    @Builder
    func langButton(code: String, label: String) {
        Button(label)
            .fontSize(fsz(11))
            .fontWeight(FontWeight.Normal)
            .height(34)
            .layoutWeight(1)
            .padding(left: 4, right: 4)
            .backgroundColor(if (this.language == code) { UI_TOKENS.accentWash } else { UI_TOKENS.bgSurfaceTertiary })
            .fontColor(if (this.language == code) { UI_TOKENS.accent } else { UI_TOKENS.textSecondary })
            .border(width: 1, color: if (this.language == code) { UI_TOKENS.accentBorder } else { Color.Transparent })
            .borderRadius(8)
            .onClick({ _ => this.onSet(KEY_LANGUAGE, code) })
    }

    @Builder
    func generalSection() {
        Scroll(this.settingsScroller) {
            Column() {
                Column() {
                    Text(tr("settings.general.appearance"))
                        .fontSize(fsz(12))
                        .fontColor(UI_TOKENS.textSecondary)
                    this.optionRow("", "theme.mode", this.themeMode,
                        arrayToList(["system", "light", "dark"]),
                        arrayToList([tr("settings.general.theme.system"), tr("settings.general.theme.light"), tr("settings.general.theme.dark")]))
                    Text(tr("settings.general.theme.hint"))
                        .fontSize(fsz(10))
                        .fontColor(UI_TOKENS.textTertiary)
                        .margin(top: 6)
                    this.gripRow()
                }
                .width(100.percent)
                .padding(16)
                .backgroundColor(UI_TOKENS.bgSurface)
                .borderRadius(14)
                .alignItems(HorizontalAlign.Start)

                Column() {
                    Text(tr("settings.language.title"))
                        .fontSize(fsz(12))
                        .fontColor(UI_TOKENS.textSecondary)
                    Row() {
                        this.langButton("system",
                            tf("settings.language.following", [languageName(this.effectiveLanguage)]))
                    }
                    .width(100.percent)
                    .margin(top: 8)
                    Row(space: 6) {
                        this.langButton("zh-Hans", tr("settings.language.zhHans"))
                        this.langButton("zh-Hant", tr("settings.language.zhHant"))
                        this.langButton("ja", tr("settings.language.ja"))
                    }
                    .width(100.percent)
                    .margin(top: 6)
                    Row(space: 6) {
                        this.langButton("ko", tr("settings.language.ko"))
                        this.langButton("en", tr("settings.language.en"))
                    }
                    .width(100.percent)
                    .margin(top: 6)
                }
                .width(100.percent)
                .padding(16)
                .margin(top: 12)
                .backgroundColor(UI_TOKENS.bgSurface)
                .borderRadius(14)
                .alignItems(HorizontalAlign.Start)

                Column() {
                    Text(tr("settings.general.display"))
                        .fontSize(fsz(12))
                        .fontColor(UI_TOKENS.textSecondary)
                    this.optionRow(tr("settings.general.monoFont"), "display.monoFont", this.monoFont,
                        arrayToList(["small", "medium", "large"]),
                        arrayToList([tr("settings.general.size.small"), tr("settings.general.size.medium"), tr("settings.general.size.large")]))
                    this.optionRow(tr("settings.general.timeDisplay"), "display.time", this.timeDisplay,
                        arrayToList(["relative", "local", "utc"]),
                        arrayToList([tr("settings.general.time.relative"), tr("settings.general.time.local"), "UTC"]))
                    this.optionRow(tr("settings.general.binaryDisplay"), "display.binary", this.binaryDisplay,
                        arrayToList(["hex", "printable"]),
                        arrayToList([tr("settings.general.binary.hex"), tr("settings.general.binary.printable")]))
                    Text(tr("settings.general.resetAppearance"))
                        .fontSize(fsz(11))
                        .fontColor(UI_TOKENS.accent)
                        .width(100.percent)
                        .textAlign(TextAlign.End)
                        .margin(top: 14)
                        .onClick({ _ => this.onResetAppearance() })
                }
                .width(100.percent)
                .padding(16)
                .margin(top: 12)
                .backgroundColor(UI_TOKENS.bgSurface)
                .borderRadius(14)
                .alignItems(HorizontalAlign.Start)

                Column() {
                    Text(tr("settings.general.thresholds"))
                        .fontSize(fsz(12))
                        .fontColor(UI_TOKENS.textSecondary)
                    this.limitRow(tr("settings.general.limit.probe"), "limit.probeBytes", this.probeBytes)
                    this.limitRow(tr("settings.general.limit.view"), "limit.viewBytes", this.viewBytes)
                    this.limitRow(tr("settings.general.limit.hard"), "limit.hardBytes", this.hardBytes)
                    Text(tr("settings.general.autoRefreshHint"))
                        .fontSize(fsz(11))
                        .fontColor(UI_TOKENS.textTertiary)
                        .margin(top: 10)
                }
                .width(100.percent)
                .padding(16)
                .margin(top: 12)
                .backgroundColor(UI_TOKENS.bgSurface)
                .borderRadius(14)
                .alignItems(HorizontalAlign.Start)

                Column() {
                    Text(tr("settings.general.security"))
                        .fontSize(fsz(12))
                        .fontColor(UI_TOKENS.textSecondary)
                    this.optionRow(tr("settings.general.dangerConfirm"), "danger.confirm", this.dangerConfirm,
                        arrayToList(["always", "high", "off"]),
                        arrayToList([tr("settings.general.danger.always"), tr("settings.general.danger.high"), tr("settings.refresh.off")]))
                    Row() {
                        Text(tr("settings.general.readOnly"))
                            .fontSize(fsz(12))
                            .fontColor(UI_TOKENS.textSecondary)
                            .layoutWeight(1)
                        Button(if (this.readOnly) { tr("settings.general.readOnlyOn") } else { tr("settings.general.readOnlyOff") })
                            .fontSize(fsz(11))
                            .height(30)
                            .backgroundColor(if (this.readOnly) { UI_TOKENS.accentWash } else { UI_TOKENS.bgSurfaceTertiary })
                            .fontColor(if (this.readOnly) { UI_TOKENS.accent } else { UI_TOKENS.textSecondary })
                            .borderRadius(8)
                            .onClick({ _ => this.onToggleReadOnly() })
                    }
                    .width(100.percent)
                    .margin(top: 12)
                    .alignItems(VerticalAlign.Center)

                    Text(tr("settings.general.refreshInterval"))
                        .fontSize(fsz(12))
                        .fontColor(UI_TOKENS.textSecondary)
                        .margin(top: 18)
                    Row() {
                        TextInput(placeholder: "0", text: this.refreshInterval)
                            .fontSize(fsz(12))
                            .fontColor(UI_TOKENS.textPrimary)
                            .placeholderColor(UI_TOKENS.textTertiary)
                            .height(34)
                            .layoutWeight(1)
                            .backgroundColor(UI_TOKENS.bgSurfaceTertiary)
                            .borderRadius(8)
                            .onChange({ value => this.onRefreshInterval(value) })
                        Button(tr("settings.general.apply"))
                            .fontSize(fsz(11))
                            .height(34)
                            .width(64)
                            .margin(left: 8)
                            .backgroundColor(UI_TOKENS.accent)
                            .fontColor(0xFFFFFFFF)
                            .borderRadius(8)
                            .onClick({ _ => this.onSet("refresh.interval", this.refreshInterval) })
                    }
                    .width(100.percent)
                    .margin(top: 6)
                    .alignItems(VerticalAlign.Center)

                    Text(tr("settings.general.consoleBuffer"))
                        .fontSize(fsz(12))
                        .fontColor(UI_TOKENS.textSecondary)
                        .margin(top: 18)
                    Row() {
                        TextInput(placeholder: "1000", text: this.consoleBuffer)
                            .fontSize(fsz(12))
                            .fontColor(UI_TOKENS.textPrimary)
                            .placeholderColor(UI_TOKENS.textTertiary)
                            .height(34)
                            .layoutWeight(1)
                            .backgroundColor(UI_TOKENS.bgSurfaceTertiary)
                            .borderRadius(8)
                            .onChange({ value => this.onConsoleBuffer(value) })
                        Button(tr("settings.general.apply"))
                            .fontSize(fsz(11))
                            .height(34)
                            .width(64)
                            .margin(left: 8)
                            .backgroundColor(UI_TOKENS.accent)
                            .fontColor(0xFFFFFFFF)
                            .borderRadius(8)
                            .onClick({ _ => this.onSet("console.bufferLines", this.consoleBuffer) })
                    }
                    .width(100.percent)
                    .margin(top: 6)
                    .alignItems(VerticalAlign.Center)

                }
                .width(100.percent)
                .padding(16)
                .margin(top: 12)
                .backgroundColor(UI_TOKENS.bgSurface)
                .borderRadius(14)
                .alignItems(HorizontalAlign.Start)

                // Config & credentials: export/import never carry passwords; imported rows stay pending.
                Column() {
                    Text(tr("settings.general.config"))
                        .fontSize(fsz(12))
                        .fontColor(UI_TOKENS.textSecondary)
                    Text(tr("settings.general.configHint"))
                        .fontSize(fsz(10.5))
                        .fontColor(UI_TOKENS.textTertiary)
                        .lineHeight(15)
                        .width(100.percent)
                        .margin(top: 6)
                    Row(space: 8) {
                        Button(tr("settings.general.exportConfig"))
                            .height(32)
                            .fontSize(fsz(11))
                            .layoutWeight(1)
                            .backgroundColor(UI_TOKENS.bgSurfaceTertiary)
                            .fontColor(UI_TOKENS.textPrimary)
                            .borderRadius(8)
                            .onClick({ _ => this.onExportConfig() })
                        Button(if (this.importOpen) { tr("settings.general.importCollapse") } else { tr("settings.general.importPaste") })
                            .height(32)
                            .fontSize(fsz(11))
                            .layoutWeight(1)
                            .backgroundColor(UI_TOKENS.bgSurfaceTertiary)
                            .fontColor(UI_TOKENS.textPrimary)
                            .borderRadius(8)
                            .onClick({ _ =>
                                this.importOpen = !this.importOpen
                                if (!this.importOpen) {
                                    this.importText = ""
                                }
                            })
                    }
                    .width(100.percent)
                    .margin(top: 10)

                    if (this.importOpen) {
                        TextArea(placeholder: tr("settings.general.importPlaceholder"), text: this.importText)
                            .width(100.percent)
                            .height(96)
                            .fontSize(fsz(10.5))
                            .fontColor(UI_TOKENS.textPrimary)
                            .placeholderColor(UI_TOKENS.textTertiary)
                            .backgroundColor(UI_TOKENS.bgSurfaceTertiary)
                            .borderRadius(8)
                            .margin(top: 8)
                            .onChange({ value => this.importText = value })
                        Row(space: 8) {
                            Button(tr("common.cancel"))
                                .height(32)
                                .fontSize(fsz(11))
                                .layoutWeight(1)
                                .backgroundColor(UI_TOKENS.bgSurfaceTertiary)
                                .fontColor(UI_TOKENS.textSecondary)
                                .borderRadius(8)
                                .onClick({ _ =>
                                    this.importOpen = false
                                    this.importText = ""
                                })
                            Button(tr("settings.general.importConfirm"))
                                .height(32)
                                .fontSize(fsz(11))
                                .layoutWeight(1)
                                .backgroundColor(UI_TOKENS.accent)
                                .fontColor(0xFFFFFFFF)
                                .borderRadius(8)
                                .onClick({ _ =>
                                    if (this.importText.trimAscii().size > 0) {
                                        this.onImportConfig(this.importText)
                                    }
                                    this.importOpen = false
                                    this.importText = ""
                                })
                        }
                        .width(100.percent)
                        .margin(top: 8)
                    }

                    Text(tr("settings.general.clearCredentials"))
                        .fontSize(fsz(10.5))
                        .fontColor(UI_TOKENS.danger)
                        .margin(top: 12)
                        .onClick({ _ => this.onClearCredentials() })
                    if (this.configStatus.size > 0) {
                        Text(this.configStatus)
                            .fontSize(fsz(10.5))
                            .fontColor(UI_TOKENS.textSecondary)
                            .width(100.percent)
                            .margin(top: 10)
                    }
                }
                .width(100.percent)
                .padding(16)
                .margin(top: 12)
                .backgroundColor(UI_TOKENS.bgSurface)
                .borderRadius(14)
                .alignItems(HorizontalAlign.Start)

                Column() {
                    Text(tr("settings.general.shortcuts"))
                        .fontSize(fsz(12))
                        .fontColor(UI_TOKENS.textSecondary)
                    this.shortcutRow(ACT_TERMINAL)
                    this.shortcutRow(ACT_SEARCH)
                    this.shortcutRow(ACT_REFRESH)
                    this.shortcutRow(ACT_BACK)
                }
                .width(100.percent)
                .padding(16)
                .margin(top: 12)
                .backgroundColor(UI_TOKENS.bgSurface)
                .borderRadius(14)
                .alignItems(HorizontalAlign.Start)

                Column() {
                    Text(tr("settings.general.window"))
                        .fontSize(fsz(12))
                        .fontColor(UI_TOKENS.textSecondary)
                    this.windowInfoRow(tr("settings.general.width"), Int64(this.widthVp + 0.5).toString() + " vp")
                    this.windowInfoRow(tr("settings.general.layout"), breakpointLabel(breakpointOf(this.widthVp)))
                    this.windowInfoRow(tr("about.device"), deviceKindText())
                }
                .width(100.percent)
                .padding(16)
                .margin(top: 12)
                .backgroundColor(UI_TOKENS.bgSurface)
                .borderRadius(14)
                .alignItems(HorizontalAlign.Start)

                if (this.status.size > 0) {
                    Text(this.status)
                        .fontSize(fsz(11))
                        .fontColor(UI_TOKENS.textTertiary)
                        .margin(top: 12)
                }
            }
            .width(100.percent)
            .padding(top: 20, right: 20, bottom: 110, left: 20)
            .alignItems(HorizontalAlign.Start)
        }
        .width(100.percent)
        .height(100.percent)
        .align(Alignment.TopStart)
        .onScrollStop({ =>
            match (this.settingsScroller.currentOffset()) {
                case Some(offset) => this.onScrollPos(offset.yOffset)
                case None => ()
            }
        })
        .onAppear({ =>
            if (this.restoreScroll > 0.5) {
                this.settingsScroller.scrollTo(xOffset: 0.0, yOffset: this.restoreScroll, animation: false)
            }
        })
    }

    @Builder
    func diagSection() {
        Scroll() {
            Column() {
                Text(tr("settings.section.diag"))
                    .fontSize(fsz(13))
                    .fontColor(UI_TOKENS.textPrimary)
                Row() {
                    Text(tr("diag.standalone"))
                        .fontSize(fsz(11))
                        .fontColor(if (this.diagMode == "standalone") { UI_TOKENS.accent } else { UI_TOKENS.textSecondary })
                        .padding(left: 10, right: 10, top: 4, bottom: 4)
                        .backgroundColor(if (this.diagMode == "standalone") { UI_TOKENS.accentWash } else { UI_TOKENS.bgSurfaceTertiary })
                        .borderRadius(8)
                        .onClick({ _ => this.onDiagMode("standalone") })
                    Text("Sentinel")
                        .fontSize(fsz(11))
                        .fontColor(if (this.diagMode == "sentinel") { UI_TOKENS.accent } else { UI_TOKENS.textSecondary })
                        .padding(left: 10, right: 10, top: 4, bottom: 4)
                        .backgroundColor(if (this.diagMode == "sentinel") { UI_TOKENS.accentWash } else { UI_TOKENS.bgSurfaceTertiary })
                        .borderRadius(8)
                        .margin(left: 6)
                        .onClick({ _ => this.onDiagMode("sentinel") })
                    Text("Cluster")
                        .fontSize(fsz(11))
                        .fontColor(if (this.diagMode == "cluster") { UI_TOKENS.accent } else { UI_TOKENS.textSecondary })
                        .padding(left: 10, right: 10, top: 4, bottom: 4)
                        .backgroundColor(if (this.diagMode == "cluster") { UI_TOKENS.accentWash } else { UI_TOKENS.bgSurfaceTertiary })
                        .borderRadius(8)
                        .margin(left: 6)
                        .onClick({ _ => this.onDiagMode("cluster") })
                }
                .width(100.percent)
                .margin(top: 8)

                Row() {
                    TextInput(placeholder: tr("diag.host"), text: this.diagHost)
                        .fontSize(fsz(12))
                        .fontColor(UI_TOKENS.textPrimary)
                        .placeholderColor(UI_TOKENS.textTertiary)
                        .height(34)
                        .layoutWeight(1)
                        .backgroundColor(UI_TOKENS.bgSurfaceTertiary)
                        .borderRadius(8)
                        .onChange({ value => this.onDiagHost(value) })
                    TextInput(placeholder: tr("diag.port"), text: this.diagPort)
                        .fontSize(fsz(12))
                        .fontColor(UI_TOKENS.textPrimary)
                        .placeholderColor(UI_TOKENS.textTertiary)
                        .height(34)
                        .width(64)
                        .margin(left: 8)
                        .backgroundColor(UI_TOKENS.bgSurfaceTertiary)
                        .borderRadius(8)
                        .onChange({ value => this.onDiagPort(value) })
                }
                .width(100.percent)
                .margin(top: 8)

                Row() {
                    if (this.diagShowPassword) {
                        TextInput(placeholder: tr("diag.password"), text: this.diagPassword)
                            .fontSize(fsz(12))
                            .height(34)
                            .layoutWeight(1)
                            .backgroundColor(UI_TOKENS.bgSurfaceTertiary)
                            .borderRadius(8)
                            .onChange({ value => this.onDiagPassword(value) })
                    } else {
                        Text(if (this.diagPassword.size > 0) { maskSecret(this.diagPassword) } else {
                            tr("diag.password") })
                            .fontSize(fsz(12))
                            .height(34)
                            .layoutWeight(1)
                            .padding(left: 12, right: 12)
                            .textAlign(TextAlign.Start)
                            .fontColor(if (this.diagPassword.size > 0) { UI_TOKENS.textPrimary } else {
                                UI_TOKENS.textTertiary })
                            .backgroundColor(UI_TOKENS.bgSurfaceTertiary)
                            .borderRadius(8)
                            .onClick({ _ => this.diagShowPassword = true })
                    }
                    Row() {
                        ActionGlyph(kind: "eye", size: 16,
                            color: if (this.diagShowPassword) { UI_TOKENS.accent } else { UI_TOKENS.textTertiary })
                    }
                    .height(34)
                    .padding(left: 8, right: 8)
                    .margin(left: 6)
                    .justifyContent(FlexAlign.Center)
                    .backgroundColor(UI_TOKENS.bgSurfaceTertiary)
                    .borderRadius(8)
                    .onClick({ _ => this.diagShowPassword = !this.diagShowPassword })
                    TextInput(placeholder: tr("diag.db"), text: this.diagDb)
                        .fontSize(fsz(12))
                        .fontColor(UI_TOKENS.textPrimary)
                        .placeholderColor(UI_TOKENS.textTertiary)
                        .height(34)
                        .width(44)
                        .margin(left: 8)
                        .backgroundColor(UI_TOKENS.bgSurfaceTertiary)
                        .borderRadius(8)
                        .onChange({ value => this.onDiagDb(value) })
                }
                .width(100.percent)
                .margin(top: 8)

                Row(space: 8) {
                    Button(tr("diag.connect"))
                        .fontSize(fsz(12))
                        .height(34)
                        .layoutWeight(1)
                        .backgroundColor(UI_TOKENS.accent)
                        .fontColor(0xFFFFFFFF)
                        .borderRadius(8)
                        .onClick({ _ => this.onDiagConnect() })
                    Button(tr("diag.probe"))
                        .fontSize(fsz(12))
                        .height(34)
                        .layoutWeight(1)
                        .backgroundColor(UI_TOKENS.bgSurfaceTertiary)
                        .fontColor(UI_TOKENS.textPrimary)
                        .borderRadius(8)
                        .onClick({ _ => this.onDiagProbe() })
                }
                .width(100.percent)
                .margin(top: 10)

                Row(space: 8) {
                    Button(tr("diag.reconnect"))
                        .fontSize(fsz(12))
                        .height(34)
                        .layoutWeight(1)
                        .backgroundColor(UI_TOKENS.bgSurfaceTertiary)
                        .fontColor(UI_TOKENS.textPrimary)
                        .borderRadius(8)
                        .onClick({ _ => this.onDiagReconnect() })
                    Button(tr("diag.disconnect"))
                        .fontSize(fsz(12))
                        .height(34)
                        .layoutWeight(1)
                        .backgroundColor(UI_TOKENS.bgSurfaceTertiary)
                        .fontColor(UI_TOKENS.textPrimary)
                        .borderRadius(8)
                        .onClick({ _ => this.onDiagDisconnect() })
                }
                .width(100.percent)
                .margin(top: 8)

                Row(space: 8) {
                    Button(tr("diag.subscribeTest"))
                        .fontSize(fsz(12))
                        .height(34)
                        .layoutWeight(1)
                        .backgroundColor(UI_TOKENS.bgSurfaceTertiary)
                        .fontColor(UI_TOKENS.textPrimary)
                        .borderRadius(8)
                        .onClick({ _ => this.onDiagSubscribe() })
                    Button(tr("diag.dataCheck"))
                        .fontSize(fsz(12))
                        .height(34)
                        .layoutWeight(1)
                        .backgroundColor(UI_TOKENS.bgSurfaceTertiary)
                        .fontColor(UI_TOKENS.textPrimary)
                        .borderRadius(8)
                        .onClick({ _ => this.onDiagDataCheck() })
                }
                .width(100.percent)
                .margin(top: 8)

                Row(space: 8) {
                    Button(tr("diag.formatCheck"))
                        .fontSize(fsz(12))
                        .height(34)
                        .layoutWeight(1)
                        .backgroundColor(UI_TOKENS.bgSurfaceTertiary)
                        .fontColor(UI_TOKENS.textPrimary)
                        .borderRadius(8)
                        .onClick({ _ => this.onDiagFormatCheck() })
                    Button(tr("diag.stress"))
                        .fontSize(fsz(12))
                        .height(34)
                        .layoutWeight(1)
                        .backgroundColor(UI_TOKENS.bgSurfaceTertiary)
                        .fontColor(UI_TOKENS.accent)
                        .borderRadius(8)
                        .onClick({ _ => this.onDiagStress() })
                }
                .width(100.percent)
                .margin(top: 8)

                Row() {
                    Text(this.diagStatus)
                        .fontSize(fsz(11))
                        .fontColor(UI_TOKENS.textTertiary)
                        .layoutWeight(1)
                        .maxLines(2)
                }
                .width(100.percent)
                .margin(top: 8)

                ForEach(this.diagLines,
                    itemGenerator: { item: String, index: Int64 =>
                        Text(item)
                            .fontSize(fsz(10))
                            .fontColor(if (item.startsWith("✓")) { UI_TOKENS.success } else if (item.startsWith("✗")) {
                                UI_TOKENS.danger } else { UI_TOKENS.textSecondary })
                            .width(100.percent)
                            .margin(top: 4)
                    },
                    keyGenerator: { item: String, index: Int64 => "diag-${index}-${item}" })
            }
            .width(100.percent)
            .padding(16)
            .margin(top: 20, bottom: 20)
            .backgroundColor(UI_TOKENS.bgSurface)
            .borderRadius(14)
            .alignItems(HorizontalAlign.Start)
            .onAreaChange({ _, now => this.diagContentH = now.height.value })
        }
        .width(100.percent)
        .height(100.percent)
        .padding(left: 20, right: 20)
        .onAreaChange({ _, now => this.diagViewH = now.height.value })
        .align(if (this.diagViewH > 0.0 && this.diagContentH < this.diagViewH) {
            Alignment.Center
        } else {
            Alignment.TopStart
        })
    }

    @Builder
    func logsSection() {
        Column() {
            Column(space: 8) {
                Row(space: 10) {
                    Column(space: 2) {
                        Text(tr("logs.title"))
                            .fontSize(fsz(13))
                            .fontColor(UI_TOKENS.textPrimary)
                        Text(tr("logs.hint"))
                            .fontSize(fsz(10.5))
                            .fontColor(UI_TOKENS.textTertiary)
                    }
                    .layoutWeight(1)
                    .alignItems(HorizontalAlign.Start)
                    Row() {
                        Text("")
                            .width(18)
                            .height(18)
                            .borderRadius(9)
                            .backgroundColor(Color.White)
                    }
                    .width(40)
                    .height(22)
                    .borderRadius(11)
                    .padding(left: if (this.logPersistOn) { 19 } else { 3 },
                        right: if (this.logPersistOn) { 3 } else { 19 })
                    .backgroundColor(if (this.logPersistOn) { UI_TOKENS.accent } else { UI_TOKENS.bgSurfaceTertiary })
                    .onClick({ _ => this.onToggleLogPersist() })
                }
                .width(100.percent)
                Row(space: 8) {
                    Text(tf("logs.buffer", [this.logCount.toString(), this.logFileKb.toString()]))
                        .fontSize(fsz(10.5))
                        .fontColor(UI_TOKENS.textTertiary)
                        .layoutWeight(1)
                    Text(tr("key.refresh"))
                        .fontSize(fsz(11))
                        .fontColor(UI_TOKENS.accent)
                        .padding(left: 8, right: 8, top: 4, bottom: 4)
                        .borderRadius(8)
                        .backgroundColor(UI_TOKENS.bgSurfaceTertiary)
                        .onClick({ _ => this.onRefreshLog() })
                    Text(tr("logs.clear"))
                        .fontSize(fsz(11))
                        .fontColor(UI_TOKENS.danger)
                        .padding(left: 8, right: 8, top: 4, bottom: 4)
                        .borderRadius(8)
                        .backgroundColor(UI_TOKENS.bgSurfaceTertiary)
                        .onClick({ _ => this.onClearLog() })
                }
                .width(100.percent)
                .alignItems(VerticalAlign.Center)
            }
            .width(100.percent)
            .padding(12)
            .backgroundColor(UI_TOKENS.bgSurface)
            .border(width: 1, color: UI_TOKENS.border)
            .borderRadius(12)
            .alignItems(HorizontalAlign.Start)

            Row(space: 6) {
                this.logFilterChip("all", tr("logs.filter.all"))
                this.logFilterChip("app", tr("log.category.app"))
                this.logFilterChip("conn", tr("log.category.conn"))
                this.logFilterChip("data", tr("log.category.data"))
                this.logFilterChip("ui", tr("log.category.ui"))
            }
            .width(100.percent)
            .margin(top: 10)

            Column() {
                if (this.filteredLogRows.size == 0) {
                    Column(space: 6) {
                        Text("⌗")
                            .fontSize(fsz(26))
                            .fontColor(UI_TOKENS.textTertiary)
                        Text(tr("logs.empty.title"))
                            .fontSize(fsz(12))
                            .fontColor(UI_TOKENS.textSecondary)
                        Text(tr("logs.empty.hint"))
                            .fontSize(fsz(10.5))
                            .fontColor(UI_TOKENS.textTertiary)
                    }
                    .width(100.percent)
                    .padding(top: 40, bottom: 40)
                } else {
                    Scroll() {
                        Column() {
                            ForEach(this.filteredLogRows,
                                itemGenerator: { row: LogRow, index: Int64 =>
                                    Row(space: 6) {
                                        Text(row.clock)
                                            .fontSize(fsz(9.5))
                                            .fontFamily("HarmonyOS Sans Mono")
                                            .fontColor(UI_TOKENS.textTertiary)
                                        Text(row.level)
                                            .fontSize(fsz(9.5))
                                            .fontFamily("HarmonyOS Sans Mono")
                                            .fontColor(logLevelColor(row.level))
                                            .width(14)
                                        Text(row.categoryLabel)
                                            .fontSize(fsz(9.5))
                                            .fontColor(UI_TOKENS.textSecondary)
                                            .padding(left: 4, right: 4)
                                            .borderRadius(4)
                                            .backgroundColor(UI_TOKENS.bgSurfaceTertiary)
                                        Text(row.message)
                                            .fontSize(fsz(10))
                                            .fontFamily("HarmonyOS Sans Mono")
                                            .fontColor(UI_TOKENS.textPrimary)
                                            .layoutWeight(1)
                                            .maxLines(3)
                                            .textOverflow(TextOverflow.Ellipsis)
                                    }
                                    .width(100.percent)
                                    .padding(top: 4, bottom: 4, left: 8, right: 8)
                                    .borderWidth(EdgeWidths(top: 0, right: 0, bottom: 1, left: 0))
                                    .borderColor(UI_TOKENS.border)
                                    .borderRadius(8)
                                },
                                keyGenerator: { row: LogRow, index: Int64 =>
                                    "log-${row.fullTime}_${index}_${row.message.size}" })
                        }
                        .width(100.percent)
                        .alignItems(HorizontalAlign.Start)
                    }
                    .width(100.percent)
                    .layoutWeight(1)
                    .scrollBar(BarState.Auto)
                    .align(Alignment.TopStart)
                }
            }
            .width(100.percent)
            .layoutWeight(1)
            .margin(top: 8)
            .backgroundColor(UI_TOKENS.bgSurface)
            .border(width: 1, color: UI_TOKENS.border)
            .borderRadius(12)
            .clip(true)
        }
        .width(100.percent)
        .height(100.percent)
        .padding(12)
        .alignItems(HorizontalAlign.Start)
    }

    @Builder
    func feedbackSection() {
        Scroll() {
            Column(space: 14) {
                Column(space: 8) {
                    Row(space: 8) {
                        Text(tr("feedback.recent"))
                            .fontSize(fsz(12))
                            .fontColor(UI_TOKENS.textPrimary)
                            .layoutWeight(1)
                        if (this.feedbackSource == "cache") {
                            Text(tr("feedback.cache"))
                                .fontSize(fsz(10.5))
                                .fontColor(UI_TOKENS.textTertiary)
                        }
                        Text(tr("key.refresh"))
                            .fontSize(fsz(11))
                            .fontColor(UI_TOKENS.accent)
                            .onClick({ _ => this.onLoadFeedback(true) })
                    }
                    .width(100.percent)
                    if (this.feedbackLoading && this.feedbackRows.size == 0) {
                        Text(tr("feedback.loading"))
                            .fontSize(fsz(11))
                            .fontColor(UI_TOKENS.textSecondary)
                            .width(100.percent)
                            .padding(8)
                    } else if (this.feedbackError.size > 0) {
                        Text(this.feedbackError + tr("feedback.errorHint"))
                            .fontSize(fsz(11))
                            .fontColor(UI_TOKENS.textSecondary)
                            .lineHeight(17)
                            .width(100.percent)
                            .padding(8)
                    } else {
                        ForEach(this.feedbackRows,
                            itemGenerator: { item: IssueRow, index: Int64 =>
                                this.issueRow(item)
                            },
                            keyGenerator: { item: IssueRow, index: Int64 => "issue-${item.number}" })
                    }
                }
                .width(100.percent)
                .padding(12)
                .backgroundColor(UI_TOKENS.bgSurface)
                .border(width: 1, color: UI_TOKENS.border)
                .borderRadius(12)
                .alignItems(HorizontalAlign.Start)

                Column(space: 8) {
                    this.sectionTitle(tr("feedback.title"))
                    Text(tr("feedback.intro"))
                        .fontSize(fsz(11.5))
                        .fontColor(UI_TOKENS.textSecondary)
                        .lineHeight(18)
                        .width(100.percent)
                    this.linkRow("GitHub Issues", SETTINGS_ISSUE_URL, SETTINGS_ISSUE_HINT)
                }
                .width(100.percent)
                .padding(12)
                .backgroundColor(UI_TOKENS.bgSurface)
                .border(width: 1, color: UI_TOKENS.border)
                .borderRadius(12)
                .alignItems(HorizontalAlign.Start)
            }
            .width(100.percent)
            .padding(12)
            .alignItems(HorizontalAlign.Start)
        }
        .width(100.percent)
        .height(100.percent)
        .align(Alignment.Center)
    }

    @Builder
    func aboutSection() {
        Scroll() {
            Column(space: 14) {
                Column(space: 6) {
                    this.sectionTitle(tr("about.app"))
                    this.infoRow(tr("about.name"), "Reddy")
                    this.infoRow(tr("overview.version"), settingsInfoText(this.appVersion))
                    this.infoRow(tr("about.buildTime"), settingsInfoText(this.buildTime))
                    this.infoRow(tr("about.buildId"), settingsInfoText(this.buildId))
                    this.infoRow(tr("about.targetApi"), settingsInfoText(this.targetApi))
                    this.infoRow(tr("about.license"), SETTINGS_LICENSE_LINE)
                }
                .width(100.percent)
                .padding(12)
                .backgroundColor(UI_TOKENS.bgSurface)
                .border(width: 1, color: UI_TOKENS.border)
                .borderRadius(12)
                .alignItems(HorizontalAlign.Start)

                Column(space: 6) {
                    this.sectionTitle(tr("about.licenseTitle"))
                    Text(tr("about.licenseBody"))
                        .fontSize(fsz(11.5))
                        .fontColor(UI_TOKENS.textSecondary)
                        .lineHeight(18)
                        .width(100.percent)
                }
                .width(100.percent)
                .padding(12)
                .backgroundColor(UI_TOKENS.bgSurface)
                .border(width: 1, color: UI_TOKENS.border)
                .borderRadius(12)
                .alignItems(HorizontalAlign.Start)

                Column(space: 6) {
                    this.sectionTitle(tr("about.depsTitle"))
                    this.infoRow(tr("about.runtime"), "redis-sdk 3.0.0 · hyperion 3.0.0 · cangjie-stdx 1.2.0.1")
                    this.infoRow(tr("about.testFramework"), "hypium 1.0.25 · hamock 1.0.0")
                    this.infoRow(tr("about.platform"), "HarmonyOS SDK（@kit.*）")
                    Text(tr("about.depsBody"))
                        .fontSize(fsz(10.5))
                        .fontColor(UI_TOKENS.textTertiary)
                        .lineHeight(16)
                        .width(100.percent)
                }
                .width(100.percent)
                .padding(12)
                .backgroundColor(UI_TOKENS.bgSurface)
                .border(width: 1, color: UI_TOKENS.border)
                .borderRadius(12)
                .alignItems(HorizontalAlign.Start)

                Column(space: 6) {
                    this.sectionTitle(tr("about.env"))
                    this.infoRow(tr("about.device"), deviceModelText())
                    this.infoRow(tr("about.systemVersion"), deviceOsText())
                    this.infoRow("SDK API", deviceSdkText())
                    Button(tr("about.copyDiagnostics"))
                        .height(32)
                        .fontSize(fsz(11))
                        .width(100.percent)
                        .margin(top: 4)
                        .backgroundColor(UI_TOKENS.accentSoft)
                        .fontColor(UI_TOKENS.accent)
                        .borderRadius(16)
                        .onClick({ _ => this.copyDiagnostics() })
                    Text(tr("about.diagHint"))
                        .fontSize(fsz(10))
                        .fontColor(UI_TOKENS.textTertiary)
                        .lineHeight(14)
                        .width(100.percent)
                }
                .width(100.percent)
                .padding(12)
                .backgroundColor(UI_TOKENS.bgSurface)
                .border(width: 1, color: UI_TOKENS.border)
                .borderRadius(12)
                .alignItems(HorizontalAlign.Start)

                Column(space: 6) {
                    this.sectionTitle(tr("about.privacyTitle"))
                    Text(tr("about.privacyBody"))
                        .fontSize(fsz(10.5))
                        .fontColor(UI_TOKENS.textSecondary)
                        .lineHeight(16)
                        .width(100.percent)
                }
                .width(100.percent)
                .padding(12)
                .backgroundColor(UI_TOKENS.bgSurface)
                .border(width: 1, color: UI_TOKENS.border)
                .borderRadius(12)
                .alignItems(HorizontalAlign.Start)

                Column(space: 6) {
                    this.sectionTitle(tr("about.scopeTitle"))
                    this.infoRow(tr("about.scope.ssh"), tr("about.scope.sshDetail"))
                    this.infoRow(tr("about.scope.map"), tr("about.scope.mapDetail"))
                    this.infoRow(tr("about.scope.clusterEdit"), tr("about.scope.clusterEditDetail"))
                    this.infoRow(tr("about.scope.tx"), tr("about.scope.txDetail"))
                    Text(tr("about.thresholdHint"))
                        .fontSize(fsz(10.5))
                        .fontColor(UI_TOKENS.textTertiary)
                        .lineHeight(16)
                        .width(100.percent)
                }
                .width(100.percent)
                .padding(12)
                .backgroundColor(UI_TOKENS.bgSurface)
                .border(width: 1, color: UI_TOKENS.border)
                .borderRadius(12)
                .alignItems(HorizontalAlign.Start)

                Column(space: 8) {
                    this.sectionTitle(tr("about.home"))
                    this.linkRow(tr("about.repo"), SETTINGS_REPO_URL, SETTINGS_REPO_HINT)
                }
                .width(100.percent)
                .padding(12)
                .backgroundColor(UI_TOKENS.bgSurface)
                .border(width: 1, color: UI_TOKENS.border)
                .borderRadius(12)
                .alignItems(HorizontalAlign.Start)
            }
            .width(100.percent)
            .padding(12)
            .alignItems(HorizontalAlign.Start)
        }
        .width(100.percent)
        .height(100.percent)
        .align(Alignment.TopStart)
    }

    @Builder
    func contentColumn() {
        Column() {
            if (this.section == "diag") {
                this.diagSection()
            } else if (this.section == "logs") {
                this.logsSection()
            } else if (this.section == "feedback") {
                this.feedbackSection()
            } else if (this.section == "about") {
                this.aboutSection()
            } else {
                this.generalSection()
            }
        }
        .layoutWeight(1)
        .height(100.percent)
        .backgroundColor(UI_TOKENS.bgPage)
        // 与导航条反向平移，两栏在 animateTo 中平滑互换而非瞬间重建
        .offset(x: if (this.gripHand == "left") { -88.0 } else { 0.0 }, y: 0.0)
    }

    func build() {
        Row() {
            this.navColumn()
            this.contentColumn()
        }
        .width(100.percent)
        .height(100.percent)
        .backgroundColor(UI_TOKENS.bgPage)
    }
}

func arrayToList(items: Array<String>): ArrayList<String> {
    let out = ArrayList<String>()
    for (item in items) {
        out.add(item)
    }
    return out
}

/** 阈值展示：B / KB / MB，整除时不带小数，否则保留一位。 */
func formatBytes(size: Int64): String {
    let unit: Int64 = if (size >= 1048576) { 1048576 } else if (size >= 1024) { 1024 } else { 1 }
    let suffix = if (unit == 1048576) { " MB" } else if (unit == 1024) { " KB" } else { " B" }
    let whole = size / unit
    let tenth = (size % unit) * 10 / unit
    if (tenth == 0) {
        return whole.toString() + suffix
    }
    return whole.toString() + "." + tenth.toString() + suffix
}

/** 步进：小于 1KB 用 512B，1KB~1MB 用 1KB，超过 1MB 用 1MB；最小 512B。 */
func stepBytes(size: Int64, up: Bool): Int64 {
    let step: Int64 = if (size >= 1048576) { 1048576 } else if (size >= 1024) { 1024 } else { 512 }
    let next = if (up) { size + step } else { size - step }
    return if (next < 512) { 512 } else { next }
}
