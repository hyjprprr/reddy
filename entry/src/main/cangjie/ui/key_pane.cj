package ohos_app_cangjie_entry.ui

import kit.ArkUI.*
import ohos.arkui.state_macro_manage.*
import std.collection.ArrayList
import reddy_engine.{KEY_TREE_ROW_GROUP, KeyTreeRow, isExpanded, TREE_PATH_SEP}
import reddy_engine.{actionsForType, canInspectCell, canAdd, addLabel, allowedViewTypes, W_ADD, W_UPDATE, W_REMOVE, T_HASH, T_LIST, T_SET, T_ZSET, T_STREAM, T_BITMAP, T_HLL, T_GEO, VALUE_PAGE_LIMIT}
import reddy_engine.{REFRESH_PRESETS, refreshLabel, countdownText, parseRefreshSeconds}
import reddy_engine.format.{CELL_VIEWS, cellViewLabel, cellHasStructure, cellSummary, renderCellValue, profileValue, ValueProfile, FormatState, ChainStep, RichLine, RichSegment, EF_RAW, EF_JSON, EF_YAML, BASE_RAW, BASE_COMPACT_JSON, BASE_PRETTY_JSON, BASE_YAML, detectBaseFormat, formatForEdit, serializeForSaveStrict, editorHighlightSegments, EditorFormatResult, R_KEY, R_STRING, R_NUMBER, R_BOOL, R_NULL, R_PUNCT, R_INDEX, R_COMMENT, R_BRACE, R_TEXT}
import ohos_app_cangjie_entry.ffi.copyPlainText
import reddy_engine.i18n.{tr, tf}


/**
 * 键面板：SCAN 输入、列�?/ 树两种模式、过滤、键列表、值预览�? * 宽屏（双/三栏）：列表 320vp + 右侧预览并排�? * 窄屏（单栏）：列表占满，选中键后在下方叠出预览区�? */

func keyTreeArrow(expanded: ArrayList<String>, item: KeyTreeRow): String {
    if (item.kind != KEY_TREE_ROW_GROUP) {
        return ""
    }
        return if (isExpanded(expanded.toArray(), item.path)) { "▸" } else { "▾" }
}

func keyTreeLabel(item: KeyTreeRow): String {
    if (item.kind == KEY_TREE_ROW_GROUP) {
        return item.label + "  (" + item.count.toString() + ")"
    }
    return item.label
}

/** 列表行的类型标签；分页与过滤�?keys/keyTypes 同步重建，越界时留空�?*/
/** 自动刷新预设档判定：自定义秒数不画勾选。 */
func refreshIsPreset(seconds: Int64): Bool {
    return REFRESH_PRESETS.contains(seconds)
}

func keyTypeAt(types: ArrayList<String>, index: Int64): String {
    if (index >= 0 && index < types.size) {
        return types[index]
    }
    return ""
}

/** �?ArkTS KeyPane 的类型着色同一意图：用现有 token 区分 string/hash/list/set/zset/stream�?*/
func keyTypeColor(kind: String): Int64 {
    if (kind == "string") {
        return UI_TOKENS.accent
    }
    if (kind == "hash") {
        return UI_TOKENS.success
    }
    if (kind == "list") {
        return UI_TOKENS.warn
    }
    if (kind == "set") {
        return UI_TOKENS.danger
    }
    if (kind == "zset") {
        return UI_TOKENS.accent
    }
    if (kind == "stream") {
        return UI_TOKENS.textSecondary
    }
    return UI_TOKENS.textTertiary
}

@Component
public class KeyPane {
    @Prop
    var themeVersion: Int64
    @Prop
    @Watch[onKeysChanged]
    var keys: ArrayList<String>
    @Prop
    var keyTypes: ArrayList<String>
    @Prop
    @Watch[onTreeChanged]
    var treeItems: ArrayList<KeyTreeRow>
    @Prop
    @Watch[onExpandedChanged]
    var expanded: ArrayList<String>
    @Prop
    var keyMode: String
    @Prop
    var stressMode: Bool
    @Prop
    var scanPattern: String
    @Prop
    var selectedKey: String
    @Prop
    var previewType: String
    @Prop
    var previewKind: String
    @Prop
    var previewSize: String
    @Prop
    var previewTtl: String
    @Prop
    var previewEncoding: String
    @Prop
    var previewBody: String
    @Prop
    @Watch[onPreviewLinesChanged]
    var previewLines: ArrayList<RichLine>
    @Prop
    var previewNote: String
    @Prop
    var valueStructured: Bool
    @Prop
    @Watch[onValueTypeChanged]
    var valueTypeId: String
    @Prop
    var valueRawType: String
    @Prop
    var valueViewCurrent: String
    @Prop
    var valueEpoch: Int64
    @Prop
    var valueColumns: ArrayList<String>
    @Prop
    var valueRows: ArrayList<ArrayList<String>>
    @Prop
    var valueRowIds: ArrayList<String>
    @Prop
    var valueText: String
    @Prop
    var valueNoteText: String
    @Prop
    var valueTotal: Int64
    @Prop
    var valueHasMore: Bool
    /** 值页工具栏：MATCH 查询子串（hash/set 生效）与 list 分页偏移。 */
    @Prop
    var valueQuery: String
    @Prop
    var valuePageOffset: Int64
    @Prop
    var onValueQuery: (String) -> Unit
    @Prop
    var onValuePage: (Int64) -> Unit
    @Prop
    var previewFormat: String
    @Prop
    var formatIds: ArrayList<String>
    @Prop
    var formatLabels: ArrayList<String>
    @Prop
    var previewCanLoadAll: Bool
    @Prop
    var previewEditable: Bool
    @Prop
    var editText: String
    @Prop
    var readOnly: Bool
    @Prop
    var hasMore: Bool
    @Prop
    var loading: Bool
    @Prop
    var error: String
    @Prop
    var wide: Bool
    /** 自动刷新：间隔来自设置中心，倒计时与暂停态由外壳逐秒推进。 */
    @Prop
    var refreshSeconds: Int64
    @Prop
    var refreshLeft: Int64
    @Prop
    var refreshPaused: Bool
    /** 每次倒计时归零递增，触发刷新胶囊箭头顺时针转一圈。 */
    @Prop
    @Watch[onRefreshSpin]
    var refreshSpinAt: Int64
    /** 系统返回键/边缘返回手势递增：先关值页浮层，而不是直接退出应用。 */
    @Prop
    @Watch[onCloseOverlaySignal]
    var closeOverlaySignal: Int64
    @Prop
    var onRefresh: () -> Unit
    @Prop
    var onSetRefresh: (Int64) -> Unit
    /** 浮层开关状态：编辑/查看/刷新菜单任一打开（供外壳做返回逐层关闭与快捷键保护）。 */
    @Prop
    var onOverlayState: (Bool) -> Unit
    /** 草稿浮层状态：仅编辑/查看打开时为真（供外壳暂停值页自动刷新）。 */
    @Prop
    var onDraftState: (Bool) -> Unit
    @Prop
    var onPatternChange: (String) -> Unit
    @Prop
    var onClearPattern: () -> Unit
    @Prop
    var onScan: () -> Unit
    @Prop
    var onLoadMore: () -> Unit
    @Prop
    var onSelect: (String) -> Unit
    @Prop
    var onToggleMode: () -> Unit
    @Prop
    var onTogglePath: (String) -> Unit
    @Prop
    var onSwitchFormat: (String) -> Unit
    @Prop
    var onSwitchView: (String) -> Unit
    @Prop
    var onLoadAll: () -> Unit
    @Prop
    var onEditChange: (String) -> Unit
    @Prop
    var onSaveEdit: () -> Unit
    @Prop
    var onDeleteKey: () -> Unit
    @Prop
    var onDeleteKeyAt: (String) -> Unit
    @Prop
    var onDeletePrefix: (String) -> Unit
    @Prop
    var onSwipeActive: (Bool) -> Unit
    @Prop
    var onToggleReadOnly: () -> Unit
    @Prop
    var onBack: () -> Unit
    @Prop
    var onClosePreview: () -> Unit
    @Prop
    var onValueWrite: (String, String, String, String, String, String) -> Unit

    /** 编辑弹窗状态�?*/
    @State
    @Watch[onModalChanged]
    var editOpen: Bool = false

    @State
    var editKind: String = ""

    @State
    var editTitleText: String = ""

    @State
    var editFieldText: String = ""

    @State
    var editValueDraft: String = ""

    @State
    var editLatText: String = ""

    @State
    var editIndexText: String = ""

    @State
    var editNeedsField: Bool = false

    @State
    var editNeedsValue: Bool = true

    @State
    var editNeedsLat: Bool = false

    @State
    var editNeedsIndex: Bool = false

    @State
    var editRemove: Bool = false

    @State
    var editRowId: String = ""

    /** 编辑原文与格式基线：保存时按打开时的结构还原。 */
    @State
    var editOriginal: String = ""

    @State
    var editBase: String = BASE_RAW

    @State
    var editFormat: String = EF_RAW

    @State
    var editFormatHint: String = ""

    @State
    var editStructured: Bool = false

    /** 整键编辑（string/json 单值）与集合行编辑共用同一个浮层。 */
    @State
    var editWhole: Bool = false

    /** 值页富文本树的折叠路径；换键/换视图后必须清空。 */
    @State
    var previewFolded: ArrayList<String> = ArrayList<String>()

    @State
    var editHintText: String = ""

    /** 查看弹窗状态（单元格内容）：格式管线与折叠路径都按原版重做。 */
    @State
    @Watch[onModalChanged]
    var inspectOpen: Bool = false

    @State
    var inspectTitleText: String = ""

    @State
    var inspectRaw: String = ""

    @State
    var inspectFormatState: FormatState = FormatState()

    @State
    var inspectProfile: ValueProfile = ValueProfile()

    @State
    var inspectFolded: ArrayList<String> = ArrayList<String>()

    /** 自动刷新下拉：预设档与自定义秒数。 */
    @State
    @Watch[onModalChanged]
    var refreshMenuOpen: Bool = false

    @State
    var refreshCustomOpen: Bool = false

    @State
    var refreshCustomText: String = ""

    @State
    var refreshCustomHint: String = ""

    /** 刷新胶囊箭头角度：每次自动刷新累加 360，animateTo 顺时针转一圈。 */
    @State
    var refreshSpinAngle: Float32 = 0.0

    /** 当前页排序（仅 hash/list 可见）：空串=原始顺序，字段/索引/值 + 升降序。 */
    @State
    var sortBy: String = ""

    @State
    var sortDesc: Bool = false

    /** 编辑区富文本控制器：按格式给每个片段上色，对齐参考版 RichEditor。 */
    private let editController: RichEditorController = RichEditorController()
    /** 程序化重建 span 期间跳过 onDidChange，避免回写草稿造成抖动。 */
    private var editSpansWriting: Bool = false

    /** 左滑返回键页：记录按下起点，抬起时按水平位移判定�?*/
    @State
    var swipeStartX: Float64 = 0.0

    @State
    var swipeStartY: Float64 = 0.0

    @State
    var swipeTracking: Bool = false

    /** 左滑（负向水平位移）超过阈值且纵向位移小，则退回键页�?*/
    private func onValueSwipe(event: TouchEvent): Unit {
        if (event.touches.size == 0) {
            return
        }
        let touch = event.touches[0]
        if (touch.touchType == TouchType.Down) {
            this.swipeStartX = touch.screenX
            this.swipeStartY = touch.screenY
            this.swipeTracking = true
        } else if (touch.touchType == TouchType.Up && this.swipeTracking) {
            this.swipeTracking = false
            let dx = touch.screenX - this.swipeStartX
            let dy = touch.screenY - this.swipeStartY
            if (dx < -70.0 && (if (dy < 0.0) { -dy } else { dy }) < 70.0) {
                this.onClosePreview()
            }
        } else if (touch.touchType == TouchType.Cancel) {
            this.swipeTracking = false
        }
    }

    /** 树叶子行的类型：参�?rowOf 的第二行摘要，取�?KeyTreeRow.row�?*/
    private func treeLeafType(item: KeyTreeRow): String {
        match (item.row) {
            case Some(r) => return r.typeId
            case None => return ""
        }
    }

    /** 目录是否展开：绑定层 isExpanded �?Array，这里统一转换�?*/
    private func isGroupOpen(path: String): Bool {
        return isExpanded(this.expanded.toArray(), path)
    }

    /** 值页元信息行：类�?· TTL · 编码（缺项自动省略）�?*/
    private func metaText(): String {
        var out = this.previewType
        if (this.previewTtl.size > 0) {
            out = out + " · TTL " + this.previewTtl
        }
        if (this.previewEncoding.size > 0) {
            out = out + " · " + tf("value.meta.encoding", [this.previewEncoding])
        }
        return out
    }

    func onKeysChanged(): Unit {
        // 列表改用 Scroll+ForEach 直接渲染 @Prop keys，无需同步数据源。
    }

    /** 编辑/查看/刷新菜单浮层开关：通知外壳暂停或恢复自动刷新，并供系统返回逐层关闭。 */
    func onModalChanged(): Unit {
        this.onOverlayState(this.editOpen || this.inspectOpen || this.refreshMenuOpen)
        // 刷新菜单不持有草稿，展开时不应把自动刷新标成「暂停」；仅编辑/查看才暂停。
        this.onDraftState(this.editOpen || this.inspectOpen)
    }

    /** 倒计时归零：刷新胶囊箭头顺时针转一圈，提示已发起一次自动刷新。 */
    func onRefreshSpin(): Unit {
        getUIContext().animateTo(AnimateParam(duration: 650, curve: Curve.EaseInOut), { =>
            this.refreshSpinAngle = this.refreshSpinAngle + Float32(360.0)
        })
    }

    /** 复制并给出明确结果反馈：没提示的复制等于没告诉用户成没成。 */
    private func doCopy(text: String, label: String): Unit {
        if (text.size == 0) {
            return
        }
        let failure = copyPlainText(text)
        let message = if (failure.size == 0) { tf("common.copied", [label]) } else { tf("common.copyFailed", [label, failure]) }
        getUIContext().getPromptAction().showToast(ShowToastOptions(message: message, duration: 1500))
    }

    /** 系统返回：优先关闭编辑/查看/刷新菜单浮层，保留底下的值页。 */
    func onCloseOverlaySignal(): Unit {
        if (this.editOpen) {
            this.editOpen = false
        }
        if (this.inspectOpen) {
            this.inspectOpen = false
        }
        if (this.refreshMenuOpen) {
            this.refreshMenuOpen = false
            this.refreshCustomOpen = false
        }
    }

    /** 换类型后排序维度失效（list 的 index / hash 的 field），回到原始顺序。 */
    func onValueTypeChanged(): Unit {
        if (this.sortBy.size > 0) {
            this.sortBy = ""
        }
        if (this.sortDesc) {
            this.sortDesc = false
        }
    }

    /** 换键或换视图后行集合整体替换，旧折叠路径失效。 */
    func onPreviewLinesChanged(): Unit {
        if (this.previewFolded.size > 0) {
            this.previewFolded = ArrayList<String>()
        }
    }

    private func isPreviewFolded(path: String): Bool {
        return this.previewFolded.contains(path)
    }

    private func togglePreviewFold(path: String): Unit {
        let next = ArrayList<String>()
        var found = false
        for (item in this.previewFolded) {
            if (item == path) {
                found = true
            } else {
                next.add(item)
            }
        }
        if (!found) {
            next.add(path)
        }
        this.previewFolded = next
    }

    private func previewVisibleLines(): ArrayList<RichLine> {
        let out = ArrayList<RichLine>()
        for (line in this.previewLines) {
            var hidden = false
            for (parent in line.parents) {
                if (this.isPreviewFolded(parent)) {
                    hidden = true
                    break
                }
            }
            if (!hidden) {
                out.add(line)
            }
        }
        return out
    }

    func onTreeChanged(): Unit {
        // 同上：树列表直接 ForEach this.treeItems。
    }

    /**
     * 展开集合单独挂 @Watch；值落地后再排一次重绘，才能拿到新状态。 */
    func onExpandedChanged(): Unit {
    }

    public func aboutToAppear(): Unit {
    }

    @Builder
    func keyHeader() {
        Row(space: 6) {
            Text(tr("key.tab"))
                .fontSize(fsz(12.5))
                .fontWeight(FontWeight.Medium)
                .fontColor(UI_TOKENS.textPrimary)
            Text(this.keys.size.toString())
                .fontSize(fsz(10.5))
                .fontColor(UI_TOKENS.textTertiary)
            Blank()
            Text(if (this.keyMode == "tree") { tr("key.mode.tree") } else { tr("key.mode.list") })
                .fontSize(fsz(11))
                .fontColor(UI_TOKENS.accent)
                .padding(left: 6, right: 6, top: 3, bottom: 3)
                .onClick({ _ => this.onToggleMode() })
            Text(if (this.loading) { tr("key.scanning") } else { tr("key.refresh") })
                .fontSize(fsz(11))
                .fontColor(if (this.loading) { UI_TOKENS.textTertiary } else { UI_TOKENS.accent })
                .onClick({ _ =>
                    if (!this.loading) {
                        this.onScan()
                    }
                })
        }
        .width(100.percent)
        .height(32)
        .padding(left: 12, right: 12)
        .alignItems(VerticalAlign.Center)
    }

    @Builder
    func keyToolbar() {
        Row(space: 8) {
            TextInput(placeholder: tr("key.filter.placeholder"), text: this.scanPattern)
                .fontSize(fsz(11))
                .placeholderFont(size: fsz(10), weight: FontWeight.Normal)
                .placeholderColor(UI_TOKENS.textTertiary)
                .fontColor(UI_TOKENS.textPrimary)
                .height(32)
                .layoutWeight(1)
                .backgroundColor(UI_TOKENS.bgSurfaceTertiary)
                .borderRadius(8)
                .onChange({ value => this.onPatternChange(value) })
                .onSubmit({ _ => this.onScan() })
            if (this.scanPattern.size > 0) {
                Text(tr("key.filter.clear"))
                    .fontSize(fsz(10.5))
                    .fontColor(UI_TOKENS.accent)
                    .onClick({ _ => this.onClearPattern() })
            }
        }
        .width(100.percent)
        .height(40)
        .padding(left: 12, right: 12)
        .alignItems(VerticalAlign.Center)
    }

    @Builder
    func keyEmptyState(glyph: String, title: String, detail: String, showRetry: Bool) {
        Column() {
            Text(glyph)
                .fontSize(fsz(28))
                .fontColor(UI_TOKENS.textTertiary)
            Text(title)
                .fontSize(fsz(14))
                .fontColor(UI_TOKENS.textPrimary)
                .margin(top: 8)
            if (detail.size > 0) {
                Text(detail)
                    .fontSize(fsz(12))
                    .fontColor(UI_TOKENS.textSecondary)
                    .textAlign(TextAlign.Center)
                    .lineHeight(18)
                    .constraintSize(maxWidth: 360)
                    .margin(top: 8)
            }
            if (showRetry) {
                Button(tr("key.retry"))
                    .fontSize(fsz(12))
                    .height(32)
                    .margin(top: 12)
                    .backgroundColor(UI_TOKENS.accent)
                    .fontColor(0xFFFFFFFF)
                    .borderRadius(16)
                    .onClick({ _ => this.onScan() })
            }
        }
        .width(100.percent)
        .layoutWeight(1)
        .justifyContent(FlexAlign.Center)
        .alignItems(HorizontalAlign.Center)
        .padding(16)
    }

    private var swipeX0: Float64 = 0.0
    private var swipeY0: Float64 = 0.0
    private var swipeKey0: String = ""
    private var swipeHoriz: Bool = false
    private var suppressClick: Bool = false
    @State
    var swipeKey: String = ""
    @State
    var swipeDx: Float64 = 0.0

    private func swipeCluster(): Float64 {
        return 64.0
    }

    private func kFrontX(key: String): Float64 {
        if (this.swipeKey == key) {
            return this.swipeDx
        }
        return 0.0
    }

    private func closeSwipe(): Unit {
        this.swipeKey = ""
        this.swipeDx = 0.0
    }

    /** 目录 path（用 \u0001 分段）转 Redis 前缀：`user:profile:`。 */
    private func treePrefix(path: String): String {
        let parts = path.split(TREE_PATH_SEP)
        var out = ""
        for (p in parts) {
            if (out.size > 0) {
                out = out + ":"
            }
            out = out + p
        }
        return out + ":"
    }

    /** 行左滑：跟手平移露出右侧删除按钮；松手过半程保持展开。 */
    private func swipeTouch(kind: String, key: String, event: TouchEvent): Unit {
        if (event.touches.size == 0) {
            return
        }
        let t = event.touches[0]
        let disabled = this.stressMode || this.keys.size + this.treeItems.size > 2000
        if (t.touchType == TouchType.Down) {
            this.swipeKey0 = key
            this.swipeX0 = t.screenX
            this.swipeY0 = t.screenY
            this.swipeHoriz = false
            this.suppressClick = false
            // 新一轮手势：解除横滑拦截；若判定为行左滑，Move 时再置真并保持到下次按下。
            this.onSwipeActive(false)
            return
        }
        if (this.swipeKey0 != key) {
            return
        }
        let dx = t.screenX - this.swipeX0
        let dy = t.screenY - this.swipeY0
        let adx = if (dx < 0.0) { -dx } else { dx }
        let ady = if (dy < 0.0) { -dy } else { dy }
        if (t.touchType == TouchType.Move) {
            if (adx > 12.0 && adx > ady) {
                this.swipeHoriz = true
                this.onSwipeActive(true)
                if (disabled) {
                    return
                }
                if (this.swipeKey != key) {
                    this.swipeKey = key
                }
                let cluster = this.swipeCluster()
                this.swipeDx = if (dx < -cluster) { -cluster } else if (dx > 0.0) { 0.0 } else { dx }
            }
            return
        }
        if (t.touchType == TouchType.Up) {
            if (this.swipeHoriz) {
                this.suppressClick = true
                if (disabled) {
                    return
                }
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
    }

    /** 键行/树文件夹行的删除动作（kind: key 单键 / prefix 前缀）。 */
    private func swipeDelete(kind: String, key: String): Unit {
        if (kind == "prefix") {
            this.onDeletePrefix(key)
        } else {
            this.onDeleteKeyAt(key)
        }
    }

    @Builder
    func keyDeleteBtn(action: () -> Unit) {
        Column() {
            Text(tr("key.row.delete"))
                .fontSize(fsz(11))
                .fontColor(0xFFFFFFFF)
        }
        .width(64)
        .height(40)
        .justifyContent(FlexAlign.Center)
        .backgroundColor(UI_TOKENS.danger)
        .onClick({ _ => action() })
    }

    @Builder
    func flatKeyList() {
        // 绑定层问题：ListItem 的自定义子树在 doDeepRender 会抛 NoneValueException。
        // 列表改用 Scroll + Column 内联行（与 ConnPane 一致）。
        Scroll() {
            Column() {
                ForEach(this.keys,
                    itemGenerator: { item: String, index: Int64 =>
                        Column() {
                        Row() {
                        Row(space: 8) {
                            Column() {
                                Circle()
                                    .width(6)
                                    .height(6)
                                    .fill(keyTypeColor(keyTypeAt(this.keyTypes, index)))
                            }
                            .width(16)
                            .justifyContent(FlexAlign.Center)
                            Column(space: 2) {
                                Text(item)
                                    .fontSize(fsz(12))
                                    .fontColor(if (item == this.selectedKey) { UI_TOKENS.accent } else { UI_TOKENS.textPrimary })
                                    .maxLines(1)
                                    .textOverflow(TextOverflow.Ellipsis)
                                    .width(100.percent)
                                    .textAlign(TextAlign.Start)
                                Text(keyTypeAt(this.keyTypes, index))
                                    .fontSize(fsz(10))
                                    .fontColor(UI_TOKENS.textTertiary)
                                    .maxLines(1)
                                    .width(100.percent)
                                    .textAlign(TextAlign.Start)
                            }
                            .layoutWeight(1)
                            .alignItems(HorizontalAlign.Start)
                        }
                        .width(100.percent)
                        .height(40)
                        .padding(left: 10, right: 10, top: 4, bottom: 4)
                        .borderRadius(8)
                        .backgroundColor(if (item == this.selectedKey) { UI_TOKENS.accentWashSoft } else { Color.Transparent })
                        .alignItems(VerticalAlign.Center)
                        .onTouch({ e => this.swipeTouch("key", item, e) })
                        .onClick({ _ =>
                            if (this.suppressClick) {
                                this.suppressClick = false
                            } else if (this.swipeKey == item) {
                                this.closeSwipe()
                            } else {
                                this.onSelect(item)
                            }
                        })
                        this.keyDeleteBtn({ =>
                            this.closeSwipe()
                            this.swipeDelete("key", item)
                        })
                        }
                        .width(100.percent)
                        .offset(x: this.kFrontX(item), y: 0.0)
                        }
                        .width(100.percent)
                        .clip(true)
                    },
                    keyGenerator: { item: String, index: Int64 => item })
                this.listFooter()
            }
            .width(100.percent)
            .alignItems(HorizontalAlign.Start)
        }
        .width(100.percent)
        .layoutWeight(1)
        .padding(left: 6, right: 6)
        .scrollBar(BarState.Auto)
        .align(Alignment.TopStart)
    }

    @Builder
    func treeKeyList() {
        Scroll() {
            Column(space: 6) {
                ForEach(this.treeItems,
                    itemGenerator: { item: KeyTreeRow, index: Int64 =>
                        if (item.kind == KEY_TREE_ROW_GROUP) {
                            Column() {
                            Row() {
                            Row(space: 8) {
                                // 与连接页 FolderIcon 同一套几�?配色（ShellParts.ets:923）：
                                // 19x15 蓝色剪影，展开时主体变矮露出浅色内页。
                                Stack(alignContent: Alignment.TopStart) {
                                    Column()
                                        .width(9)
                                        .height(4)
                                        .borderRadius(1)
                                        .backgroundColor(UI_TOKENS.folderBody)
                                        .offset(x: 0, y: 2)
                                    if (this.isGroupOpen(item.path)) {
                                        Column()
                                            .width(15)
                                            .height(4)
                                            .borderRadius(1)
                                            .backgroundColor(UI_TOKENS.folderInner)
                                            .offset(x: 2, y: 5)
                                    }
                                    Column()
                                        .width(19)
                                        .height(if (this.isGroupOpen(item.path)) { 6 } else { 10 })
                                        .borderRadius(1.5)
                                        .backgroundColor(UI_TOKENS.folderBody)
                                        .offset(x: 0, y: if (this.isGroupOpen(item.path)) { 9 } else { 5 })
                                }
                                .width(19)
                                .height(15)
                                .clip(true)
                                Text(item.label)
                                    .fontSize(fsz(12))
                                    .fontWeight(FontWeight.Medium)
                                    .fontColor(UI_TOKENS.textPrimary)
                                    .layoutWeight(1)
                                    .maxLines(1)
                                    .textOverflow(TextOverflow.Ellipsis)
                                    .textAlign(TextAlign.Start)
                                Text(item.count.toString())
                                    .fontSize(fsz(10))
                                    .fontWeight(FontWeight.Medium)
                                    .fontColor(if (this.isGroupOpen(item.path)) { UI_TOKENS.accent } else { UI_TOKENS.textSecondary })
                                    .width(44)
                                    .maxLines(1)
                                    .textAlign(TextAlign.End)
                                // Chevron：指向右的折线，展开绕中心转 +90°，收起转回。
                                Stack() {
                                    Line(width: 10, height: 10)
                                        .startPoint((1.0, 1.0))
                                        .endPoint((9.0, 5.0))
                                        .stroke(if (this.isGroupOpen(item.path)) { UI_TOKENS.accent } else { UI_TOKENS.textTertiary })
                                        .strokeWidth(1.6)
                                        .strokeLineCap(LineCapStyle.Round)
                                    Line(width: 10, height: 10)
                                        .startPoint((9.0, 5.0))
                                        .endPoint((1.0, 9.0))
                                        .stroke(if (this.isGroupOpen(item.path)) { UI_TOKENS.accent } else { UI_TOKENS.textTertiary })
                                        .strokeWidth(1.6)
                                        .strokeLineCap(LineCapStyle.Round)
                                }
                                .width(10)
                                .height(10)
                                .rotate(angle: if (this.isGroupOpen(item.path)) { 90.0 } else { 0.0 }, centerX: 5.0, centerY: 5.0)
                            }
                            .width(100.percent)
                            .height(40)
                            .padding(left: 10.0 + Float64(item.depth) * 14.0, right: 7)
                            .borderRadius(12)
                            .backgroundColor(if (this.isGroupOpen(item.path)) { UI_TOKENS.accentWashSoft } else { Color.Transparent })
                            .alignItems(VerticalAlign.Center)
                            .onTouch({ e => this.swipeTouch("prefix", this.treePrefix(item.path), e) })
                            .onClick({ _ =>
                                if (this.suppressClick) {
                                    this.suppressClick = false
                                } else if (this.swipeKey == this.treePrefix(item.path)) {
                                    this.closeSwipe()
                                } else {
                                    this.onTogglePath(item.path)
                                }
                            })
                            this.keyDeleteBtn({ =>
                                this.closeSwipe()
                                this.swipeDelete("prefix", this.treePrefix(item.path))
                            })
                            }
                            .width(100.percent)
                            .offset(x: this.kFrontX(this.treePrefix(item.path)), y: 0.0)
                            }
                            .width(100.percent)
                            .clip(true)
                        } else {
                            Column() {
                            Row() {
                            Row(space: 8) {
                                Column() {
                                    Circle()
                                        .width(6)
                                        .height(6)
                                        .fill(keyTypeColor(this.treeLeafType(item)))
                                }
                                .width(16)
                                .justifyContent(FlexAlign.Center)
                                Column(space: 2) {
                                    Text(item.label)
                                        .fontSize(fsz(12))
                                        .fontColor(if (item.fullKey == this.selectedKey) { UI_TOKENS.accent } else { UI_TOKENS.textPrimary })
                                        .maxLines(1)
                                        .textOverflow(TextOverflow.Ellipsis)
                                        .width(100.percent)
                                        .textAlign(TextAlign.Start)
                                    if (this.treeLeafType(item).size > 0) {
                                        Text(this.treeLeafType(item))
                                            .fontSize(fsz(10))
                                            .fontColor(UI_TOKENS.textTertiary)
                                            .maxLines(1)
                                            .width(100.percent)
                                            .textAlign(TextAlign.Start)
                                    }
                                }
                                .layoutWeight(1)
                                .alignItems(HorizontalAlign.Start)
                            }
                            .width(100.percent)
                            .height(40)
                            .padding(left: 10.0 + Float64(item.depth) * 14.0, right: 10, top: 4, bottom: 4)
                            .borderRadius(8)
                            .backgroundColor(if (item.fullKey == this.selectedKey) { UI_TOKENS.accentWashSoft } else { Color.Transparent })
                            .alignItems(VerticalAlign.Center)
                            .onTouch({ e => this.swipeTouch("key", item.fullKey, e) })
                            .onClick({ _ =>
                                if (this.suppressClick) {
                                    this.suppressClick = false
                                } else if (this.swipeKey == item.fullKey) {
                                    this.closeSwipe()
                                } else {
                                    this.onSelect(item.fullKey)
                                }
                            })
                            this.keyDeleteBtn({ =>
                                this.closeSwipe()
                                this.swipeDelete("key", item.fullKey)
                            })
                            }
                            .width(100.percent)
                            .offset(x: this.kFrontX(item.fullKey), y: 0.0)
                            }
                            .width(100.percent)
                            .clip(true)
                        }
                    },
                    keyGenerator: { item: KeyTreeRow, index: Int64 =>
                        // 展开态不改 key：节点重建的话开合旋转动画就没了。
                        // 展开变化由 @Prop expanded 的重绘驱动属性更新。
                        if (item.kind == KEY_TREE_ROW_GROUP) {
                            item.kind + item.path + item.count.toString()
                        } else {
                            item.kind + item.fullKey
                        } })
                this.listFooter()
            }
            .width(100.percent)
            .alignItems(HorizontalAlign.Start)
        }
        .width(100.percent)
        .layoutWeight(1)
        .padding(left: 6, right: 6)
        .scrollBar(BarState.Auto)
        .align(Alignment.TopStart)
    }

    @Builder
    func listFooter() {
        Row() {
            Text(if (!this.hasMore) { tr("key.end") } else if (this.loading) { tr("key.loadingMore") } else { tr("key.loadMore") })
                .fontSize(fsz(10.5))
                .fontColor(UI_TOKENS.textTertiary)
        }
        .width(100.percent)
        .height(40)
        .justifyContent(FlexAlign.Center)
        .onClick({ _ =>
            if (this.hasMore && !this.loading) {
                this.onLoadMore()
            }
        })
    }

    @Builder
    func keyListBody() {
        this.keyToolbar()
        Divider()
            .color(UI_TOKENS.border)
            .strokeWidth(1)

        if (this.keys.size == 0) {
            if (this.error.size > 0 && !this.loading) {
                this.keyEmptyState("⚠", tr("key.empty.errorTitle"), this.error, true)
            } else {
                this.keyEmptyState("⌘", if (this.loading) { tr("key.empty.scanningTitle") } else { tr("key.empty.title") },
                    if (this.loading) { tr("key.empty.scanningHint") } else {
                        tr("key.empty.hint")
                    }, false)
            }
        } else {
            if (this.error.size > 0) {
                Row() {
                    Text(tf("key.error.scanInterrupted", [this.error]))
                        .fontSize(fsz(11))
                        .fontColor(UI_TOKENS.danger)
                        .layoutWeight(1)
                        .maxLines(2)
                        .textOverflow(TextOverflow.Ellipsis)
                    Text(tr("key.retry"))
                        .fontSize(fsz(11))
                        .fontColor(UI_TOKENS.accent)
                        .margin(left: 8)
                        .onClick({ _ => this.onScan() })
                }
                .width(100.percent)
                .margin(top: 8)
                .alignItems(VerticalAlign.Center)
            }

            if (this.keyMode == "tree") {
                this.treeKeyList()
            } else {
                this.flatKeyList()
            }
        }
    }

    /** 类型能力：新�?/ 行编�?/ 行删除�?*/
    private func capsRowEdit(): Bool {
        return actionsForType(this.valueTypeId).rowEdit
    }

    private func capsRowRemove(): Bool {
        return actionsForType(this.valueTypeId).rowRemove
    }

    private func rowLastCell(cells: ArrayList<String>): String {
        return if (cells.size > 0) { cells[cells.size - 1] } else { "" }
    }

    /** 引擎 addLabel() 返回内部中文标签，弹窗标题在展示层映射为当前语言。 */
    private func addLabelText(t: String): String {
        let label = addLabel(t)
        if (label == "字段") { return tr("value.add.field") } // i18n-ignore: tech
        if (label == "元素") { return tr("value.add.element") } // i18n-ignore: tech
        if (label == "成员") { return tr("value.add.member") } // i18n-ignore: tech
        if (label == "消息") { return tr("value.add.message") } // i18n-ignore: tech
        if (label == "位置") { return tr("value.add.position") } // i18n-ignore: tech
        if (label == "位") { return tr("value.add.bit") } // i18n-ignore: tech
        return label
    }

    private func editHintFor(t: String, kind: String): String {
        if (t == T_ZSET) {
            return tr("value.hint.zset")
        }
        if (t == T_GEO) {
            return tr("value.hint.geo")
        }
        if (t == T_BITMAP) {
            return tr("value.hint.bitmap")
        }
        if (t == T_SET && kind == W_UPDATE) {
            return tr("value.hint.setUpdate")
        }
        if (t == T_STREAM && kind == W_ADD) {
            return tr("value.hint.streamAdd")
        }
        return ""
    }

    /** 单值键（string/json）的编辑入口：与集合行编辑分开，不共用字段名。 */
    private func openWholeEdit(): Unit {
        this.editWhole = true
        this.editOpen = true
        this.editKind = ""
        this.editTitleText = tr("value.edit.title.whole")
        this.editRemove = false
        this.editRowId = ""
        this.editFieldText = ""
        this.editLatText = ""
        this.editIndexText = ""
        this.editNeedsField = false
        this.editNeedsLat = false
        this.editNeedsIndex = false
        this.editNeedsValue = true
        this.editStructured = true
        this.editValueDraft = this.editText
        this.editOriginal = this.editText
        this.editBase = detectBaseFormat(this.editText)
        this.editFormat = EF_RAW
        this.editFormatHint = ""
        this.editHintText = ""
    }

    /** 打开「新增」弹窗，按类型决定需要哪些输入框。 */
    private func openAdd(): Unit {
        let t = this.valueTypeId
        this.editWhole = false
        this.editKind = W_ADD
        this.editTitleText = tf("value.edit.title.add", [this.addLabelText(t)])
        this.editFieldText = ""
        this.editValueDraft = ""
        this.editLatText = ""
        this.editIndexText = ""
        this.editRemove = false
        this.editRowId = ""
        this.editNeedsIndex = false
        this.editNeedsLat = false
        this.editNeedsValue = true
        this.editOriginal = ""
        this.editBase = BASE_RAW
        this.editFormat = EF_RAW
        this.editFormatHint = ""
        this.editHintText = ""
        // 与参考版一致：只对无附加维度的类型开放结构化编辑。
        this.editStructured = t != T_ZSET && t != T_GEO && t != T_BITMAP
        // hash 字段 / stream 字段名 / zset 成员需要名字框；set 成员直接填在值里。
        this.editNeedsField = t == T_HASH || t == T_STREAM || t == T_ZSET
        if (t == T_GEO) {
            this.editNeedsField = true
            this.editNeedsLat = true
        } else if (t == T_BITMAP) {
            this.editNeedsIndex = true
        }
        this.editHintText = this.editHintFor(t, this.editKind)
        this.editOpen = true
    }

    /** 打开「编辑」弹窗：按类型预填字段与当前值。 */
    private func openRowEdit(rowIdx: Int64): Unit {
        if (rowIdx < 0 || rowIdx >= this.valueRows.size) {
            return
        }
        let cells = this.valueRows[rowIdx]
        let rowId = if (rowIdx < this.valueRowIds.size) { this.valueRowIds[rowIdx] } else { "" }
        let last = this.rowLastCell(cells)
        let t = this.valueTypeId
        this.editWhole = false
        this.editKind = W_UPDATE
        this.editTitleText = tf("value.edit.title.row", [rowId])
        this.editRemove = false
        this.editRowId = rowId
        this.editLatText = ""
        this.editIndexText = ""
        this.editNeedsLat = false
        this.editNeedsIndex = false
        this.editNeedsField = false
        this.editNeedsValue = true
        this.editFieldText = ""
        this.editValueDraft = last
        this.editOriginal = last
        this.editBase = detectBaseFormat(last)
        this.editFormat = EF_RAW
        this.editFormatHint = ""
        this.editHintText = ""
        // 与参考版一致：集合类型的普通成员走结构化编辑（原文 / JSON / YAML），
        // zset 分值、geo 经纬度、bitmap 位值这类附加维度仍用单行输入。
        this.editStructured = t != T_ZSET && t != T_GEO && t != T_BITMAP
        if (t == T_HASH) {
            this.editFieldText = rowId
            this.editNeedsField = false
        } else if (t == T_LIST) {
            this.editIndexText = rowId
            this.editNeedsIndex = true
        } else if (t == T_SET) {
            this.editFieldText = rowId
            this.editNeedsField = false
        } else if (t == T_ZSET) {
            this.editFieldText = rowId
            this.editNeedsField = false
        } else if (t == T_GEO) {
            // geo 行：[成员, 经度, 纬度]。
            this.editFieldText = if (cells.size > 0) { cells[0] } else { rowId }
            this.editValueDraft = if (cells.size > 1) { cells[1] } else { "" }
            this.editLatText = if (cells.size > 2) { cells[2] } else { "" }
            this.editNeedsField = false
            this.editNeedsLat = true
        } else if (t == T_BITMAP) {
            // 位行：行 id 当作位偏移，值填 0/1。
            this.editIndexText = rowId
            this.editValueDraft = "1"
            this.editNeedsIndex = true
        }
        this.editHintText = this.editHintFor(t, this.editKind)
        this.editOpen = true
    }

    /** 打开「删除」确认：按类型决定交给写命令的字�?值�?*/
    private func openRowRemove(rowIdx: Int64): Unit {
        if (rowIdx < 0 || rowIdx >= this.valueRows.size) {
            return
        }
        let cells = this.valueRows[rowIdx]
        let rowId = if (rowIdx < this.valueRowIds.size) { this.valueRowIds[rowIdx] } else { "" }
        let last = this.rowLastCell(cells)
        let t = this.valueTypeId
        this.editWhole = false
        this.editKind = W_REMOVE
        this.editTitleText = tr("key.row.delete")
        this.editRemove = true
        this.editRowId = rowId
        this.editNeedsField = false
        this.editNeedsValue = false
        this.editNeedsLat = false
        this.editNeedsIndex = false
        this.editFieldText = ""
        this.editValueDraft = ""
        if (t == T_HASH || t == T_ZSET || t == T_GEO) {
            // HDEL / ZREM 用字段名或成员（行 id）。
            this.editFieldText = rowId
        } else if (t == T_STREAM) {
            // XDEL 用消息 id。
            this.editValueDraft = rowId
        } else if (t == T_BITMAP) {
            // SETBIT 置 0：位偏移走行 id（写时 op.index）。
            this.editIndexText = rowId
            this.editValueDraft = rowId
        } else {
            // list LREM / set SREM 用元素值。
            this.editValueDraft = last
        }
        this.editOpen = true
    }

    private func commitEdit(): Unit {
        var payload = this.editValueDraft
        if (this.editStructured && !this.editRemove) {
            // 保存只提交纯文本，并按打开时的基线还原成原结构。
            let result = serializeForSaveStrict(payload, this.editBase, this.editFormat)
            if (!result.ok) {
                this.editFormatHint = result.message
                return
            }
            payload = result.text
        }
        this.editOpen = false
        if (this.editWhole) {
            this.onEditChange(payload)
            this.onSaveEdit()
            return
        }
        this.onValueWrite(this.editKind, this.editFieldText, payload, this.editLatText, this.editIndexText,
            this.editRowId)
    }

    /** 切换编辑视图格式：JSON / YAML 只是编辑期视图，不改变基线。 */
    private func applyEditFormat(target: String): Unit {
        var previous = this.editValueDraft
        if (this.editFormat != EF_RAW && target == EF_RAW) {
            previous = this.editOriginal
        }
        let result = formatForEdit(if (target == EF_RAW) { this.editOriginal } else { previous }, target)
        this.editFormatHint = result.message
        if (result.ok) {
            this.editValueDraft = result.text
            this.editFormat = target
            this.rebuildEditSpans()
        }
    }

    /** 按当前编辑格式重刷着色片段；清空+重建，切换视图后立即生效。 */
    private func rebuildEditSpans(): Unit {
        this.editSpansWriting = true
        this.editController.deleteSpans(start: 0, end: 1000000)
        for (segment in editorHighlightSegments(this.editValueDraft, this.editFormat)) {
            let style = RichEditorTextStyle(
                fontColor: this.segmentColor(segment.role),
                fontSize: fsz(11),
                fontFamily: "HarmonyOS Sans Mono"
            )
            this.editController.addTextSpan(content: segment.text, options: RichEditorTextSpanOptions(style: style))
        }
        this.editSpansWriting = false
        this.editController.setCaretOffset(0)
    }

    /** 把编辑器里的 span 文本拼回草稿，保存与格式切换都读这份纯文本。 */
    private func editorPlainText(): String {
        let sb = StringBuilder()
        for (span in this.editController.getSpans(start: 0, end: 1000000)) {
            match (span) {
                case textSpan: RichEditorTextSpanResult => sb.append(textSpan.value)
                case _ => ()
            }
        }
        return sb.toString()
    }

    private func onEditorDidChange(): Unit {
        if (this.editSpansWriting) {
            return
        }
        this.editValueDraft = this.editorPlainText()
    }

    /** 自动刷新菜单：选择预设档后立即写回设置并收起。 */
    private func chooseRefresh(seconds: Int64): Unit {
        this.refreshMenuOpen = false
        this.refreshCustomOpen = false
        this.refreshCustomHint = ""
        this.onSetRefresh(seconds)
    }

    private func commitCustomRefresh(): Unit {
        let seconds = parseRefreshSeconds(this.refreshCustomText)
        let trimmed = this.refreshCustomText.trimAscii()
        if (trimmed.size == 0 || seconds <= 0 || trimmed != seconds.toString()) {
            this.refreshCustomHint = tr("key.autorefresh.customHint")
            return
        }
        this.chooseRefresh(seconds)
    }

    /** 打开查看浮层：与参考版一致，先做一次基础画像，再按文本视图渲染。 */
    private func openInspect(title: String, body: String): Unit {
        this.inspectTitleText = title
        this.inspectRaw = body
        this.inspectProfile = profileValue(body)
        this.inspectFormatState = renderCellValue(body, "", -1)
        this.inspectFolded = ArrayList<String>()
        this.inspectOpen = true
    }

    private func isInspectFolded(path: String): Bool {
        return this.inspectFolded.contains(path)
    }

    private func toggleInspectFold(path: String): Unit {
        let next = ArrayList<String>()
        var found = false
        for (item in this.inspectFolded) {
            if (item == path) {
                found = true
            } else {
                next.add(item)
            }
        }
        if (!found) {
            next.add(path)
        }
        this.inspectFolded = next
    }

    /** 折叠后的可见行：父路径被折叠的行整行隐藏。 */
    private func inspectVisibleLines(): ArrayList<RichLine> {
        let out = ArrayList<RichLine>()
        for (line in this.inspectFormatState.lines) {
            var hidden = false
            for (parent in line.parents) {
                if (this.isInspectFolded(parent)) {
                    hidden = true
                    break
                }
            }
            if (!hidden) {
                out.add(line)
            }
        }
        return out
    }

    /** 富文本语义色：沿用现有 token 中最接近原版 code_* 的一组。 */
    private func segmentColor(role: String): Int64 {
        if (role == R_KEY) {
            return UI_TOKENS.accent
        }
        if (role == R_STRING) {
            return UI_TOKENS.success
        }
        if (role == R_NUMBER) {
            return UI_TOKENS.warn
        }
        if (role == R_BOOL) {
            return UI_TOKENS.danger
        }
        if (role == R_NULL) {
            return UI_TOKENS.textTertiary
        }
        if (role == R_INDEX) {
            return UI_TOKENS.accent
        }
        if (role == R_BRACE) {
            return UI_TOKENS.textSecondary
        }
        if (role == R_COMMENT) {
            return UI_TOKENS.textTertiary
        }
        if (role == R_PUNCT) {
            return UI_TOKENS.textSecondary
        }
        return UI_TOKENS.textPrimary
    }

    private func inspectLinesList(): ArrayList<RichLine> {
        return this.inspectVisibleLines()
    }

    private func segmentsList(line: RichLine): ArrayList<RichSegment> {
        let out = ArrayList<RichSegment>()
        for (segment in line.segments) {
            out.add(segment)
        }
        return out
    }

    private func cellViewsList(): ArrayList<String> {
        let out = ArrayList<String>()
        for (id in CELL_VIEWS) {
            out.add(id)
        }
        return out
    }

    private func chainStepsList(): ArrayList<ChainStep> {
        let out = ArrayList<ChainStep>()
        for (step in this.inspectFormatState.steps) {
            out.add(step)
        }
        return out
    }

    private func switchInspectFormat(id: String): Unit {
        this.inspectFolded = ArrayList<String>()
        this.inspectFormatState = renderCellValue(this.inspectRaw, id, this.inspectFormatState.layer)
    }

    private func selectInspectLayer(layer: Int64): Unit {
        this.inspectFolded = ArrayList<String>()
        this.inspectFormatState = renderCellValue(this.inspectRaw, "", layer)
    }

    /** 值页大小/体积行：集合「共 N 项」，单值用 viewer 的体积摘要。 */
    private func valueMetaLine(): String {
        var parts = ArrayList<String>()
        if (this.valueStructured) {
            if (this.valueTotal >= 0) {
                parts.add(tf("value.size.items", [this.valueTotal.toString()]))
            }
        } else if (this.previewSize.size > 0) {
            parts.add(this.previewSize)
        }
        if (this.previewEncoding.size > 0) {
            parts.add(tf("value.meta.encoding", [this.previewEncoding]))
        }
        var out = ""
        for (part in parts) {
            if (out.size > 0) {
                out = out + " · "
            }
            out = out + part
        }
        return out
    }

    /** 工具栏只在 hash/list 出现：这两类的字段/元素可搜可排，其余结构保持原样。 */
    private func valueSortable(): Bool {
        return this.valueTypeId == T_HASH || this.valueTypeId == T_LIST
    }

    private func sortLabel(): String {
        if (this.sortBy == "field") {
            return tf("value.sort.label", [tr("value.sort.field")])
        }
        if (this.sortBy == "value") {
            return tf("value.sort.label", [tr("value.sort.value")])
        }
        if (this.sortBy == "index") {
            return tf("value.sort.label", [tr("value.sort.index")])
        }
        return tr("value.sort")
    }

    /** 循环维度与参考版一致：list 在索引/值间切换，hash 在字段/值间切换。 */
    private func cycleSort(): Unit {
        if (this.valueTypeId == T_LIST) {
            this.sortBy = if (this.sortBy == "index") { "value" } else { "index" }
        } else {
            this.sortBy = if (this.sortBy == "field") { "value" } else { "field" }
        }
    }

    /** 行比较：索引维度用原始行号，字段/值维度取第一/第二列文本。 */
    private func compareRowAt(ai: Int64, bi: Int64): Int64 {
        if (this.sortBy == "index") {
            return if (ai < bi) { -1 } else if (ai > bi) { 1 } else { 0 }
        }
        let col: Int64 = if (this.sortBy == "value") { 1 } else { 0 }
        let a = this.valueRows[ai]
        let b = this.valueRows[bi]
        let av = if (col < a.size) { a[col] } else { "" }
        let bv = if (col < b.size) { b[col] } else { "" }
        if (av < bv) {
            return -1
        }
        if (av > bv) {
            return 1
        }
        return 0
    }

    /**
     * 表格显示顺序：返回原始行下标，排序只影响展示，不改变 valueRows / valueRowIds，
     * 行内编辑与删除仍按原始下标定位，list 的绝对索引不会因排序错位。
     */
    private func displayOrder(): ArrayList<Int64> {
        let order = ArrayList<Int64>()
        var i: Int64 = 0
        while (i < this.valueRows.size) {
            order.add(i)
            i += 1
        }
        if (this.sortBy.size == 0) {
            return order
        }
        var a: Int64 = 1
        while (a < order.size) {
            let current = order[a]
            var b = a - 1
            while (b >= 0 && this.compareRowAt(order[b], current) > 0) {
                order[b + 1] = order[b]
                b -= 1
            }
            order[b + 1] = current
            a += 1
        }
        if (this.sortDesc) {
            var left: Int64 = 0
            var right: Int64 = order.size - 1
            while (left < right) {
                let tmp = order[left]
                order[left] = order[right]
                order[right] = tmp
                left += 1
                right -= 1
            }
        }
        return order
    }

    /** 值页工具栏：字段/元素搜索（服务端 MATCH）+ 排序 + 升降序。 */
    @Builder
    func valueToolbar() {
        if (this.valueSortable()) {
            Row(space: 8) {
                TextInput(placeholder: if (this.valueTypeId == T_HASH) {
                    tr("value.search.field")
                } else {
                    tr("value.search.element")
                }, text: this.valueQuery)
                    .fontSize(fsz(10))
                    .placeholderFont(size: fsz(10), weight: FontWeight.Normal)
                    .placeholderColor(UI_TOKENS.textTertiary)
                    .height(28)
                    .width(180)
                    .backgroundColor(UI_TOKENS.bgSurfaceTertiary)
                    .borderRadius(6)
                    .onChange({ v => this.onValueQuery(v) })
                Text(this.sortLabel())
                    .fontSize(fsz(10.5))
                    .fontColor(UI_TOKENS.accent)
                    .onClick({ _ => this.cycleSort() })
                Text(if (this.sortDesc) { "↓" } else { "↑" })
                    .fontSize(fsz(11))
                    .fontColor(UI_TOKENS.accent)
                    .onClick({ _ => this.sortDesc = !this.sortDesc })
            }
            .width(100.percent)
            .padding(bottom: 6)
        }
    }

    /** list 分页：LRANGE 按偏移取页，上一页/下一页写入外壳的 valuePageOffset。 */
    @Builder
    func valuePager() {
        Row(space: 12) {
            Text("‹")
                .fontSize(fsz(12))
                .fontColor(if (this.valuePageOffset > 0) { UI_TOKENS.accent } else { UI_TOKENS.textTertiary })
                .onClick({ _ =>
                    if (this.valuePageOffset > 0) {
                        this.onValuePage(this.valuePageOffset - VALUE_PAGE_LIMIT)
                    }
                })
            Text(tf("value.page", [(this.valuePageOffset / VALUE_PAGE_LIMIT + 1).toString()]))
                .fontSize(fsz(10))
                .fontColor(UI_TOKENS.textSecondary)
            if (this.valueHasMore) {
                Text("›")
                    .fontSize(fsz(12))
                    .fontColor(UI_TOKENS.accent)
                    .onClick({ _ => this.onValuePage(this.valuePageOffset + VALUE_PAGE_LIMIT) })
            }
        }
        .width(100.percent)
        .padding(top: 8)
    }

    @Builder
    func valueHeader() {
        Row(space: 6) {
            Text("‹")
                .fontSize(fsz(24))
                .fontColor(UI_TOKENS.accent)
                .width(30)
                .textAlign(TextAlign.Center)
                .onClick({ _ => this.onClosePreview() })
            Text(this.selectedKey)
                .fontSize(fsz(12.5))
                .fontWeight(FontWeight.Medium)
                .fontColor(UI_TOKENS.textPrimary)
                .layoutWeight(1)
                .maxLines(1)
                .textOverflow(TextOverflow.Ellipsis)
            Text(if (this.valueStructured) { this.valueTypeId } else { this.previewKind })
                .fontSize(fsz(10))
                .fontColor(UI_TOKENS.textSecondary)
                .padding(left: 6, right: 6, top: 2, bottom: 2)
                .backgroundColor(UI_TOKENS.bgSurfaceTertiary)
                .borderRadius(4)
            if (this.previewTtl.size > 0) {
                Text(this.previewTtl)
                    .fontSize(fsz(10))
                    .fontColor(UI_TOKENS.textTertiary)
                    .maxLines(1)
            }
            // 刷新胶囊：整块点击直接展开频率菜单，手动刷新作为菜单第一项。
            Row(space: 4) {
                Text("↻")
                    .fontSize(fsz(12))
                    .fontColor(UI_TOKENS.accent)
                    .rotate(angle: this.refreshSpinAngle)
                Text(countdownText(this.refreshSeconds, this.refreshLeft, this.refreshPaused))
                    .fontSize(fsz(9))
                    .fontColor(UI_TOKENS.accent)
                    .width(26)
                    .textAlign(TextAlign.Center)
                ActionGlyph(kind: "chevronDown", size: 10, color: UI_TOKENS.textSecondary)
            }
            .height(24)
            .padding(left: 6, right: 5)
            .borderRadius(6)
            .backgroundColor(UI_TOKENS.bgSurfaceTertiary)
            .borderWidth(1)
            .borderColor(UI_TOKENS.border)
            .onClick({ _ =>
                this.refreshCustomOpen = false
                this.refreshCustomHint = ""
                this.refreshMenuOpen = !this.refreshMenuOpen
            })
            // 单值键单独给编辑入口：正文只读展示，避免把整段值塞在输入框里。
            if (!this.readOnly && this.previewEditable) {
                Row() {
                    ActionGlyph(kind: "pencil", size: 15, color: UI_TOKENS.accent)
                }
                .width(26)
                .height(26)
                .justifyContent(FlexAlign.Center)
                .onClick({ _ => this.openWholeEdit() })
            }
            if (!this.readOnly && canAdd(this.valueTypeId)) {
                Row() {
                    ActionGlyph(kind: "plus", size: 16, color: UI_TOKENS.accent)
                }
                .width(26)
                .height(26)
                .justifyContent(FlexAlign.Center)
                .onClick({ _ => this.openAdd() })
            }
            if (this.previewBody.size > 0) {
                Text(tr("value.copy"))
                    .fontSize(fsz(11))
                    .fontColor(UI_TOKENS.accent)
                    .padding(left: 4)
                    .onClick({ _ =>
                        this.doCopy(if (this.editText.size > 0) { this.editText } else { this.previewBody }, tr("value.copy.label"))
                    })
            }
            if (!this.readOnly) {
                Row() {
                    ActionGlyph(kind: "trash", size: 15, color: UI_TOKENS.danger)
                }
                .width(26)
                .height(26)
                .justifyContent(FlexAlign.Center)
                .onClick({ _ => this.onDeleteKey() })
            }
        }
        .width(100.percent)
        .height(38)
        .alignItems(VerticalAlign.Center)
        if (this.valueMetaLine().size > 0) {
            Text(this.valueMetaLine())
                .fontSize(fsz(10))
                .fontColor(UI_TOKENS.textTertiary)
                .margin(top: 4, bottom: 4)
                .width(100.percent)
                .textAlign(TextAlign.Start)
        }
    }

    /** 集合类型的表格：列头 + 每行单元格，行尾「操作」列与可查看单元格的「查看」入口�?*/
    /** 引擎 ValueView.columns 保留内部中文标签，展示层按当前语言映射。 */
    private func valueColumnText(column: String): String {
        if (column == "值") { return tr("value.col.value") } // i18n-ignore: tech
        if (column == "字段") { return tr("value.col.field") } // i18n-ignore: tech
        if (column == "成员") { return tr("value.col.member") } // i18n-ignore: tech
        if (column == "分值") { return tr("value.col.score") } // i18n-ignore: tech
        if (column == "经度") { return tr("value.col.longitude") } // i18n-ignore: tech
        if (column == "纬度") { return tr("value.col.latitude") } // i18n-ignore: tech
        if (column == "消息 ID") { return tr("value.col.messageId") } // i18n-ignore: tech
        if (column == "字节偏移") { return tr("value.col.byteOffset") } // i18n-ignore: tech
        if (column == "位（高位在左）") { return tr("value.col.bits") } // i18n-ignore: tech
        if (column == "置位数") { return tr("value.col.bitCount") } // i18n-ignore: tech
        if (column == "估算基数") { return tr("value.col.cardinality") } // i18n-ignore: tech
        return column
    }

    @Builder
    func valueTable() {
        Scroll() {
            Column() {
                this.valueToolbar()
                Row(space: 4) {
                    ForEach(this.valueColumns,
                        itemGenerator: { column: String, index: Int64 =>
                            Text(this.valueColumnText(column))
                                .fontSize(fsz(10))
                                .fontWeight(FontWeight.Medium)
                                .fontColor(UI_TOKENS.textSecondary)
                                .layoutWeight(1)
                                .maxLines(1)
                                .textOverflow(TextOverflow.Ellipsis)
                        },
                        keyGenerator: { column: String, index: Int64 => "h" + column + index.toString() })
                    if (!this.readOnly && (this.capsRowEdit() || this.capsRowRemove())) {
                        Text(tr("value.col.actions"))
                            .fontSize(fsz(10))
                            .fontColor(UI_TOKENS.textTertiary)
                            .width(56)
                            .textAlign(TextAlign.End)
                    }
                }
                .width(100.percent)
                .height(28)
                .padding(left: 8, right: 8)
                .backgroundColor(UI_TOKENS.bgSurfaceTertiary)
                ForEach(this.displayOrder(),
                    itemGenerator: { originalIndex: Int64, displayIndex: Int64 =>
                        Row(space: 4) {
                            ForEach(this.valueRows[originalIndex],
                                itemGenerator: { cell: String, index: Int64 =>
                                    Row(space: 2) {
                                        // 与参考版一致：结构化单元格只显示类型摘要，
                                        // 完整内容留给「查看」浮层，避免整段 JSON 撑爆表格。
                                        Text(if (cellHasStructure(cell)) { cellSummary(cell) } else { cell })
                                            .fontSize(fsz(11))
                                            .fontColor(if (index == 0) { UI_TOKENS.accent } else { UI_TOKENS.textPrimary })
                                            .layoutWeight(1)
                                            .maxLines(1)
                                            .textOverflow(TextOverflow.Ellipsis)
                                        if (canInspectCell(this.valueTypeId, index, cell)) {
                                            Row() {
                                                ActionGlyph(kind: "eye", size: 15, color: UI_TOKENS.accent)
                                            }
                                            .width(20)
                                            .height(20)
                                            .justifyContent(FlexAlign.Center)
                                            .onClick({ _ =>
                                                let rowId = if (originalIndex < this.valueRowIds.size) {
                                                    this.valueRowIds[originalIndex]
                                                } else {
                                                    ""
                                                }
                                                let label = if (index < this.valueColumns.size) {
                                                    this.valueColumnText(this.valueColumns[index])
                                                } else {
                                                    tr("value.col.value")
                                                }
                                                this.openInspect(label + " · " + rowId, cell)
                                            })
                                        }
                                    }
                                    .layoutWeight(1)
                                },
                                keyGenerator: { cell: String, index: Int64 => "c" + this.valueEpoch.toString() + originalIndex.toString() + index.toString() + (if (cellHasStructure(cell)) { cellSummary(cell) } else { cell }) })
                            if (!this.readOnly && (this.capsRowEdit() || this.capsRowRemove())) {
                                Row(space: 10) {
                                    if (this.capsRowEdit()) {
                                        Row() {
                                            ActionGlyph(kind: "pencil", size: 15, color: UI_TOKENS.accent)
                                        }
                                        .width(22)
                                        .height(22)
                                        .justifyContent(FlexAlign.Center)
                                        .onClick({ _ => this.openRowEdit(originalIndex) })
                                    }
                                    if (this.capsRowRemove()) {
                                        Row() {
                                            ActionGlyph(kind: "trash", size: 15, color: UI_TOKENS.danger)
                                        }
                                        .width(22)
                                        .height(22)
                                        .justifyContent(FlexAlign.Center)
                                        .onClick({ _ => this.openRowRemove(originalIndex) })
                                    }
                                }
                                .width(56)
                                .justifyContent(FlexAlign.End)
                            }
                        }
                        .width(100.percent)
                        .padding(left: 8, right: 8, top: 7, bottom: 7)
                        .borderWidth(EdgeWidths(bottom: 1))
                        .borderColor(UI_TOKENS.border)
                    },
                    keyGenerator: { originalIndex: Int64, displayIndex: Int64 =>
                        "r" + this.valueEpoch.toString() + "-" + (if (this.sortDesc) { "d" } else { "a" }) +
                        this.sortBy + "-" + displayIndex.toString() + "-" + originalIndex.toString() })
                if (this.valueTypeId == T_LIST) {
                    this.valuePager()
                }
                if (this.valueTotal >= 0) {
                    Text(tf("value.total", [this.valueTotal.toString()]))
                        .fontSize(fsz(10))
                        .fontColor(UI_TOKENS.textTertiary)
                        .width(100.percent)
                        .textAlign(TextAlign.Start)
                        .margin(top: 8)
                }
            }
            .width(100.percent)
            .alignItems(HorizontalAlign.Start)
        }
        .width(100.percent)
        .layoutWeight(1)
        .align(Alignment.TopStart)
        .scrollBar(BarState.Auto)
    }

    /** 编辑/新增弹窗：沿用参考版 ModalCard 结构（头部 / 限高滚动 / 尾栏）。 */
    @Builder
    func valueEditModal() {
        Stack(alignContent: Alignment.Center) {
            // 编辑草稿不能被误触丢失：遮罩不响应点击（dismissible=false）。
            Column()
                .width(100.percent)
                .height(100.percent)
                .backgroundColor(0x66000000)
            Column() {
                Row(space: 8) {
                    Text(this.editTitleText)
                        .fontSize(fsz(13))
                        .fontWeight(FontWeight.Medium)
                        .fontColor(UI_TOKENS.textPrimary)
                        .layoutWeight(1)
                        .maxLines(1)
                        .textOverflow(TextOverflow.Ellipsis)
                    Row() {
                        ActionGlyph(kind: "xmark", size: 16, color: UI_TOKENS.textSecondary)
                    }
                    .width(32)
                    .height(32)
                    .justifyContent(FlexAlign.Center)
                    .onClick({ _ => this.editOpen = false })
                }
                .width(100.percent)
                .height(48)
                .alignItems(VerticalAlign.Center)
                Scroll() {
                    Column(space: 10) {
                        // 参考版把完整键路径放在标题下方，确认写入目标。
                        Text(this.selectedKey)
                            .fontSize(fsz(10))
                            .fontColor(UI_TOKENS.textSecondary)
                            .width(100.percent)
                            .maxLines(1)
                            .textOverflow(TextOverflow.Ellipsis)
                        if (this.editHintText.size > 0) {
                            Text(this.editHintText)
                                .fontSize(fsz(10))
                                .fontColor(UI_TOKENS.textTertiary)
                                .width(100.percent)
                        }
                        if (this.editNeedsField) {
                            FloatField(label: tr("value.edit.field"), initial: this.editFieldText,
                                onValue: { v => this.editFieldText = v })
                        }
                        if (this.editNeedsLat) {
                            Row(space: 8) {
                                Column() {
                                    FloatField(label: tr("value.col.longitude"), initial: this.editValueDraft,
                                        onValue: { v => this.editValueDraft = v })
                                }
                                .layoutWeight(1)
                                Column() {
                                    FloatField(label: tr("value.col.latitude"), initial: this.editLatText,
                                        onValue: { v => this.editLatText = v })
                                }
                                .layoutWeight(1)
                            }
                            .width(100.percent)
                        }
                        if (this.editRemove) {
                            Text(tf("value.edit.deleteTarget", [
                                (if (this.editFieldText.size > 0) { this.editFieldText } else { this.editValueDraft })
                            ]))
                                .fontSize(fsz(11))
                                .fontColor(UI_TOKENS.textPrimary)
                                .width(100.percent)
                                .padding(10)
                                .backgroundColor(UI_TOKENS.bgSurfaceTertiary)
                                .borderWidth(1)
                                .borderColor(UI_TOKENS.border)
                                .borderRadius(8)
                        } else if (this.editStructured) {
                            // 原文 / JSON / YAML 三个格式页签：只影响编辑视图，保存仍按基线还原。
                            Row(space: 6) {
                                Text(tr("value.edit.formatRaw"))
                                    .fontSize(fsz(11))
                                    .height(28)
                                    .padding(left: 10, right: 10)
                                    .borderRadius(7)
                                    .fontColor(if (this.editFormat == EF_RAW) { UI_TOKENS.accent } else { UI_TOKENS.textSecondary })
                                    .backgroundColor(if (this.editFormat == EF_RAW) { UI_TOKENS.accentWashSoft } else { UI_TOKENS.bgSurfaceTertiary })
                                    .onClick({ _ => this.applyEditFormat(EF_RAW) })
                                Text("JSON")
                                    .fontSize(fsz(11))
                                    .height(28)
                                    .padding(left: 10, right: 10)
                                    .borderRadius(7)
                                    .fontColor(if (this.editFormat == EF_JSON) { UI_TOKENS.accent } else { UI_TOKENS.textSecondary })
                                    .backgroundColor(if (this.editFormat == EF_JSON) { UI_TOKENS.accentWashSoft } else { UI_TOKENS.bgSurfaceTertiary })
                                    .onClick({ _ => this.applyEditFormat(EF_JSON) })
                                Text("YAML")
                                    .fontSize(fsz(11))
                                    .height(28)
                                    .padding(left: 10, right: 10)
                                    .borderRadius(7)
                                    .fontColor(if (this.editFormat == EF_YAML) { UI_TOKENS.accent } else { UI_TOKENS.textSecondary })
                                    .backgroundColor(if (this.editFormat == EF_YAML) { UI_TOKENS.accentWashSoft } else { UI_TOKENS.bgSurfaceTertiary })
                                    .onClick({ _ => this.applyEditFormat(EF_YAML) })
                            }
                            .width(100.percent)
                            RichEditor(this.editController)
                                .height(180)
                                .width(100.percent)
                                .backgroundColor(UI_TOKENS.bgSurfaceTertiary)
                                .borderWidth(1)
                                .borderColor(UI_TOKENS.border)
                                .borderRadius(7)
                                .padding(left: 8, right: 8, top: 6, bottom: 6)
                                .onReady({ => this.rebuildEditSpans() })
                                .onDidChange({ before, after => this.onEditorDidChange() })
                            if (this.editFormatHint.size > 0) {
                                Text(this.editFormatHint)
                                    .fontSize(fsz(10))
                                    .fontColor(UI_TOKENS.danger)
                                    .width(100.percent)
                            }
                            Text(tr("value.edit.note"))
                                .fontSize(fsz(10))
                                .fontColor(UI_TOKENS.textTertiary)
                                .width(100.percent)
                        } else if (this.editNeedsValue) {
                            FloatField(label: if (this.valueTypeId == T_ZSET) {
                                tr("value.col.score")
                            } else if (this.valueTypeId == T_BITMAP) {
                                tr("value.edit.bitValue")
                            } else {
                                tr("value.col.value")
                            }, initial: this.editValueDraft, onValue: { v => this.editValueDraft = v })
                        }
                        if (this.editNeedsIndex) {
                            FloatField(label: tr("value.edit.index"), initial: this.editIndexText,
                                onValue: { v => this.editIndexText = v })
                        }
                    }
                    .width(100.percent)
                    .alignItems(HorizontalAlign.Start)
                }
                .width(100.percent)
                .constraintSize(maxHeight: 460)
                .scrollBar(BarState.Auto)
                Row() {
                    Row(space: 6) {
                        Button(tr("common.cancel"))
                            .fontSize(fsz(11.5))
                            .height(30)
                            .layoutWeight(10)
                            .backgroundColor(UI_TOKENS.bgSurfaceTertiary)
                            .fontColor(UI_TOKENS.textPrimary)
                            .borderRadius(8)
                            .onClick({ _ => this.editOpen = false })
                        Button(if (this.editRemove) { tr("key.row.delete") } else { tr("common.save") })
                            .fontSize(fsz(11.5))
                            .height(30)
                            .layoutWeight(16)
                            .backgroundColor(if (this.editRemove) { UI_TOKENS.danger } else { UI_TOKENS.accent })
                            .fontColor(0xFFFFFFFF)
                            .borderRadius(8)
                            .onClick({ _ => this.commitEdit() })
                    }
                    .width(100.percent)
                }
                .width(100.percent)
                .constraintSize(minHeight: 44)
                .alignItems(VerticalAlign.Center)
            }
            .width(92.percent)
            .constraintSize(maxWidth: 640)
            .padding(16)
            .backgroundColor(UI_TOKENS.bgSurface)
            .borderRadius(16)
        }
        .width(100.percent)
        .height(100.percent)
    }

    /** 查看弹窗里的富文本代码块：行号 + 折叠箭头 + 语义分色。 */
    @Builder
    func inspectRichContent() {
        Column(space: 0) {
            ForEach(this.inspectLinesList(),
                itemGenerator: { line: RichLine, lineIndex: Int64 =>
                    Row(space: 6) {
                        Text(line.no.toString())
                            .fontSize(fsz(9))
                            .fontColor(UI_TOKENS.textTertiary)
                            .width(26)
                            .textAlign(TextAlign.End)
                        Text(if (line.collapsible) {
                            if (this.isInspectFolded(line.path)) { "▸" } else { "▾" }
                        } else {
                            " "
                        })
                            .fontSize(fsz(10))
                            .fontColor(UI_TOKENS.textSecondary)
                            .width(10)
                            .textAlign(TextAlign.Center)
                            .onClick({ _ =>
                                if (line.collapsible) {
                                    this.toggleInspectFold(line.path)
                                }
                            })
                        Text() {
                            ForEach(this.segmentsList(line),
                                itemGenerator: { segment: RichSegment, segmentIndex: Int64 =>
                                    Span(segment.text)
                                        .fontSize(fsz(11))
                                        .fontColor(this.segmentColor(segment.role))
                                },
                                keyGenerator: { segment: RichSegment, segmentIndex: Int64 =>
                                    "seg-" + line.no.toString() + "-" + segmentIndex.toString() })
                        }
                        .layoutWeight(1)
                        if (line.collapsible && this.isInspectFolded(line.path)) {
                            Text("// " + line.foldedCount.toString() + " items")
                                .fontSize(fsz(9))
                                .fontColor(UI_TOKENS.textTertiary)
                        }
                    }
                    .width(100.percent)
                    .padding(top: 1, bottom: 1)
                    .alignItems(VerticalAlign.Top)
                },
                keyGenerator: { line: RichLine, lineIndex: Int64 =>
                    "rich-" + this.inspectFormatState.format + "-" + this.inspectFormatState.layer.toString() +
                    "-" + line.no.toString() })
        }
        .width(100.percent)
        .padding(8)
        .backgroundColor(UI_TOKENS.bgSurfaceTertiary)
        .borderWidth(1)
        .borderColor(UI_TOKENS.border)
        .borderRadius(6)
    }

    /** 查看弹窗：编码/类型徽章 + 视图页签 + 富文本代码块（对齐参考 ValueOverlay）。 */
    @Builder
    func valueInspectModal() {
        Stack(alignContent: Alignment.Center) {
            Column()
                .width(100.percent)
                .height(100.percent)
                .backgroundColor(0x66000000)
                .onClick({ _ => this.inspectOpen = false })
            Column() {
                Row(space: 8) {
                    Text(this.inspectTitleText)
                        .fontSize(fsz(13))
                        .fontWeight(FontWeight.Medium)
                        .fontColor(UI_TOKENS.textPrimary)
                        .layoutWeight(1)
                        .maxLines(1)
                        .textOverflow(TextOverflow.Ellipsis)
                    Text(tr("value.copy"))
                        .fontSize(fsz(11))
                        .fontColor(UI_TOKENS.accent)
                        .padding(left: 4, right: 4)
                        .onClick({ _ => this.doCopy(this.inspectRaw, tr("value.copy.label.content")) })
                    Row() {
                        ActionGlyph(kind: "xmark", size: 16, color: UI_TOKENS.textSecondary)
                    }
                    .width(32)
                    .height(32)
                    .justifyContent(FlexAlign.Center)
                    .onClick({ _ => this.inspectOpen = false })
                }
                .width(100.percent)
                .height(48)
                .alignItems(VerticalAlign.Center)
                Scroll() {
                    Column(space: 10) {
                        Row(space: 6) {
                            Text(this.inspectProfile.encoding)
                                .fontSize(fsz(8))
                                .fontColor(UI_TOKENS.accent)
                                .padding(left: 5, right: 5, top: 2, bottom: 2)
                                .borderRadius(4)
                                .backgroundColor(UI_TOKENS.accentWashSoft)
                            Text(this.inspectProfile.typeName)
                                .fontSize(fsz(8))
                                .fontColor(UI_TOKENS.textSecondary)
                                .padding(left: 5, right: 5, top: 2, bottom: 2)
                                .borderRadius(4)
                                .backgroundColor(UI_TOKENS.bgSurfaceTertiary)
                        }
                        .width(100.percent)
                        if (this.inspectFormatState.steps.size > 1) {
                            Scroll() {
                                Row(space: 6) {
                                    ForEach(this.chainStepsList(),
                                        itemGenerator: { step: ChainStep, stepIndex: Int64 =>
                                            Text(step.label)
                                                .fontSize(fsz(10))
                                                .fontColor(if (stepIndex == this.inspectFormatState.layer) {
                                                    UI_TOKENS.accent
                                                } else {
                                                    UI_TOKENS.textSecondary
                                                })
                                                .padding(left: 7, right: 7, top: 4, bottom: 4)
                                                .borderRadius(5)
                                                .backgroundColor(if (stepIndex == this.inspectFormatState.layer) {
                                                    UI_TOKENS.accentWashSoft
                                                } else {
                                                    UI_TOKENS.bgSurfaceTertiary
                                                })
                                                .onClick({ _ => this.selectInspectLayer(stepIndex) })
                                        },
                                        keyGenerator: { step: ChainStep, stepIndex: Int64 =>
                                            "layer-" + stepIndex.toString() })
                                }
                            }
                            .width(100.percent)
                            .scrollable(ScrollDirection.Horizontal)
                            .scrollBar(BarState.Off)
                            .align(Alignment.TopStart)
                        }
                        Scroll() {
                            Row(space: 6) {
                                ForEach(this.cellViewsList(),
                                    itemGenerator: { id: String, viewIndex: Int64 =>
                                        Text(cellViewLabel(id))
                                            .fontSize(fsz(10))
                                            .fontColor(if (id == this.inspectFormatState.format) {
                                                UI_TOKENS.accent
                                            } else {
                                                UI_TOKENS.textSecondary
                                            })
                                            .padding(left: 7, right: 7, top: 4, bottom: 4)
                                            .borderRadius(5)
                                            .backgroundColor(if (id == this.inspectFormatState.format) {
                                                UI_TOKENS.accentWashSoft
                                            } else {
                                                UI_TOKENS.bgSurfaceTertiary
                                            })
                                            .onClick({ _ => this.switchInspectFormat(id) })
                                    },
                                    keyGenerator: { id: String, viewIndex: Int64 => "ovview-" + id })
                            }
                        }
                        .width(100.percent)
                        .scrollable(ScrollDirection.Horizontal)
                        .scrollBar(BarState.Off)
                        .align(Alignment.TopStart)
                        if (this.inspectFormatState.note.size > 0) {
                            Text(this.inspectFormatState.note)
                                .fontSize(fsz(10))
                                .fontColor(UI_TOKENS.textTertiary)
                                .width(100.percent)
                        }
                        if (this.inspectFormatState.lines.size > 0) {
                            this.inspectRichContent()
                        } else {
                            Text(this.inspectFormatState.text)
                                .fontSize(fsz(11))
                                .fontColor(UI_TOKENS.textPrimary)
                                .width(100.percent)
                                .padding(6)
                                .backgroundColor(UI_TOKENS.bgSurfaceTertiary)
                                .borderWidth(1)
                                .borderColor(UI_TOKENS.border)
                                .borderRadius(8)
                        }
                    }
                    .width(100.percent)
                    .alignItems(HorizontalAlign.Start)
                }
                .width(100.percent)
                .constraintSize(maxHeight: 520)
                .align(Alignment.TopStart)
                .scrollBar(BarState.Auto)
            }
            .width(92.percent)
            .constraintSize(maxWidth: 720)
            .padding(16)
            .backgroundColor(UI_TOKENS.bgSurface)
            .borderRadius(16)
        }
        .width(100.percent)
        .height(100.percent)
    }

    /** 自动刷新下拉：预设档 + 自定义秒数，与参考 ValuePane.refreshMenuPanel 对齐。 */
    @Builder
    func refreshMenuPanel() {
        Column(space: 0) {
            Text(if (this.refreshSeconds <= 0) {
                tr("key.autorefresh.off")
            } else if (this.refreshPaused) {
                tf("key.autorefresh.paused", [refreshLabel(this.refreshSeconds)])
            } else {
                tf("key.autorefresh.countdown", [this.refreshLeft.toString()])
            })
                .fontSize(fsz(10))
                .fontColor(UI_TOKENS.textSecondary)
                .width(100.percent)
                .height(32)
                .padding(bottom: 6)
                .borderWidth(EdgeWidths(bottom: 1))
                .borderColor(UI_TOKENS.border)
            Row(space: 6) {
                Text("↻")
                    .fontSize(fsz(11))
                    .fontColor(UI_TOKENS.accent)
                Text(tr("key.autorefresh.now"))
                    .fontSize(fsz(11))
                    .fontColor(UI_TOKENS.accent)
                    .layoutWeight(1)
            }
            .width(100.percent)
            .height(32)
            .onClick({ _ =>
                this.refreshMenuOpen = false
                this.onRefresh()
            })
            if (this.refreshCustomOpen) {
                Row(space: 6) {
                    TextInput(placeholder: "1-3600", text: this.refreshCustomText)
                        .fontSize(fsz(10))
                        .placeholderFont(size: fsz(9), weight: FontWeight.Normal)
                        .placeholderColor(UI_TOKENS.textTertiary)
                        .height(26)
                        .width(88)
                        .backgroundColor(UI_TOKENS.bgSurfaceTertiary)
                        .borderRadius(6)
                        .onChange({ v =>
                            this.refreshCustomText = v
                            this.refreshCustomHint = ""
                        })
                    Text(tr("common.ok"))
                        .fontSize(fsz(10))
                        .fontColor(UI_TOKENS.accent)
                        .onClick({ _ => this.commitCustomRefresh() })
                    Text(tr("common.cancel"))
                        .fontSize(fsz(10))
                        .fontColor(UI_TOKENS.textSecondary)
                        .onClick({ _ =>
                            this.refreshCustomOpen = false
                            this.refreshCustomHint = ""
                        })
                }
                .width(100.percent)
                .padding(top: 6)
                if (this.refreshCustomHint.size > 0) {
                    Text(this.refreshCustomHint)
                        .fontSize(fsz(9))
                        .fontColor(UI_TOKENS.danger)
                        .width(100.percent)
                        .padding(top: 4)
                }
            } else {
                ForEach(REFRESH_PRESETS,
                    itemGenerator: { seconds: Int64, presetIndex: Int64 =>
                        Row() {
                            Text(refreshLabel(seconds))
                                .fontSize(fsz(11))
                                .fontColor(UI_TOKENS.textPrimary)
                                .layoutWeight(1)
                            if (seconds == this.refreshSeconds) {
                                Text("✓")
                                    .fontSize(fsz(11))
                                    .fontColor(UI_TOKENS.accent)
                            }
                        }
                        .width(100.percent)
                        .height(32)
                        .onClick({ _ => this.chooseRefresh(seconds) })
                    },
                    keyGenerator: { seconds: Int64, presetIndex: Int64 => "refresh-preset-" + seconds.toString() })
                Row() {
                    Text(if (this.refreshSeconds > 0 && !refreshIsPreset(this.refreshSeconds)) {
                        tf("key.autorefresh.custom", [refreshLabel(this.refreshSeconds)])
                    } else {
                        tr("key.autorefresh.customPrompt")
                    })
                        .fontSize(fsz(11))
                        .fontColor(UI_TOKENS.textPrimary)
                        .layoutWeight(1)
                }
                .width(100.percent)
                .height(32)
                .onClick({ _ =>
                    this.refreshCustomText = if (this.refreshSeconds > 0) { this.refreshSeconds.toString() } else { "" }
                    this.refreshCustomHint = ""
                    this.refreshCustomOpen = true
                })
            }
        }
        .width(100.percent)
    }

    /** 同族视图切换 chips：string↔bitmap↔hll、zset↔geo（由引擎 allowedViewTypes 决定）。 */
    @Builder
    func valueViewSwitcher() {
        if (allowedViewTypes(this.valueRawType).size > 1) {
            Scroll() {
                Row(space: 6) {
                    ForEach(allowedViewTypes(this.valueRawType),
                        itemGenerator: { id: String, index: Int64 =>
                            Text(id)
                                .fontSize(fsz(10))
                                .fontColor(if (id == this.valueViewCurrent) {
                                    UI_TOKENS.accent
                                } else {
                                    UI_TOKENS.textSecondary
                                })
                                .padding(left: 8, right: 8, top: 4, bottom: 4)
                                .borderRadius(6)
                                .backgroundColor(if (id == this.valueViewCurrent) {
                                    UI_TOKENS.accentWash
                                } else {
                                    UI_TOKENS.bgSurfaceTertiary
                                })
                                .onClick({ _ =>
                                    if (id != this.valueViewCurrent) {
                                        this.onSwitchView(id)
                                    }
                                })
                        },
                        keyGenerator: { id: String, index: Int64 => "vt" + id })
                }
            }
            .width(100.percent)
            .scrollable(ScrollDirection.Horizontal)
            .scrollBar(BarState.Off)
            .align(Alignment.TopStart)
            .margin(top: 6)
        }
    }

    /** 值页正文富文本：行号 + 折叠箭头 + 语义分色，和查看浮层同一套 token。 */
    @Builder
    func previewRichContent() {
        Column(space: 0) {
            ForEach(this.previewVisibleLines(),
                itemGenerator: { line: RichLine, lineIndex: Int64 =>
                    Row(space: 6) {
                        Text(line.no.toString())
                            .fontSize(fsz(9))
                            .fontColor(UI_TOKENS.textTertiary)
                            .width(26)
                            .textAlign(TextAlign.End)
                        Text(if (line.collapsible) {
                            if (this.isPreviewFolded(line.path)) { "▸" } else { "▾" }
                        } else {
                            " "
                        })
                            .fontSize(fsz(10))
                            .fontColor(UI_TOKENS.textSecondary)
                            .width(10)
                            .textAlign(TextAlign.Center)
                            .onClick({ _ =>
                                if (line.collapsible) {
                                    this.togglePreviewFold(line.path)
                                }
                            })
                        Text() {
                            ForEach(this.segmentsList(line),
                                itemGenerator: { segment: RichSegment, segmentIndex: Int64 =>
                                    Span(segment.text)
                                        .fontSize(fsz(11.5))
                                        .fontColor(this.segmentColor(segment.role))
                                },
                                keyGenerator: { segment: RichSegment, segmentIndex: Int64 =>
                                    "pvseg-" + this.previewFormat + "-" + line.no.toString() + "-" +
                                    segmentIndex.toString() })
                        }
                        .layoutWeight(1)
                        if (line.collapsible && this.isPreviewFolded(line.path)) {
                            Text("// " + line.foldedCount.toString() + " items")
                                .fontSize(fsz(9))
                                .fontColor(UI_TOKENS.textTertiary)
                        }
                    }
                    .width(100.percent)
                    .padding(top: 1, bottom: 1)
                    .alignItems(VerticalAlign.Top)
                },
                keyGenerator: { line: RichLine, lineIndex: Int64 =>
                    "pvrich-" + this.previewFormat + "-" + line.no.toString() })
        }
        .width(100.percent)
        .padding(8)
        .backgroundColor(UI_TOKENS.bgSurfaceTertiary)
        .borderWidth(1)
        .borderColor(UI_TOKENS.border)
        .borderRadius(6)
    }

    @Builder
    func keyPreviewBody() {
        Column() {
            this.valueHeader()
            Divider()
                .color(UI_TOKENS.border)
                .strokeWidth(1)
            this.valueViewSwitcher()
            if (this.previewNote.size > 0) {
                Text(this.previewNote)
                    .fontSize(fsz(11))
                    .fontColor(UI_TOKENS.textTertiary)
                    .margin(top: 6)
                    .maxLines(4)
                    .textOverflow(TextOverflow.Ellipsis)
            }
            if (this.valueNoteText.size > 0) {
                Text(this.valueNoteText)
                    .fontSize(fsz(10))
                    .fontColor(UI_TOKENS.textTertiary)
                    .margin(top: 6)
                    .width(100.percent)
                    .textAlign(TextAlign.Start)
            }
            if (this.formatLabels.size > 0) {
                Scroll() {
                    Row() {
                        ForEach(this.formatLabels,
                            itemGenerator: { label: String, index: Int64 =>
                                Button(label)
                                    .fontSize(fsz(11))
                                    .height(28)
                                    .margin(right: 6)
                                    .backgroundColor(if (this.formatIds[index] == this.previewFormat) { UI_TOKENS.accentWash } else { UI_TOKENS.bgSurface })
                                    .fontColor(if (this.formatIds[index] == this.previewFormat) { UI_TOKENS.accent } else { UI_TOKENS.textSecondary })
                                    .border(width: 1, color: if (this.formatIds[index] == this.previewFormat) { UI_TOKENS.accentBorder } else { UI_TOKENS.bgSurface }, radius: 8)
                                    .borderRadius(8)
                                    .onClick({ _ => this.onSwitchFormat(this.formatIds[index]) })
                            },
                            keyGenerator: { label: String, index: Int64 => label + index.toString() })
                    }
                }
                .width(100.percent)
                .scrollable(ScrollDirection.Horizontal)
                .scrollBar(BarState.Off)
                .align(Alignment.TopStart)
                .margin(top: 8)
            }
            if (this.previewCanLoadAll) {
                Button(tr("value.loadAll"))
                    .fontSize(fsz(11))
                    .height(28)
                    .margin(top: 6)
                    .backgroundColor(UI_TOKENS.bgSurface)
                    .fontColor(UI_TOKENS.textSecondary)
                    .borderRadius(8)
                    .onClick({ _ => this.onLoadAll() })
            }
            if (this.valueStructured) {
                if (this.valueRows.size > 0) {
                    this.valueTable()
                } else if (this.valueText.size > 0) {
                    Scroll() {
                        Text(this.valueText)
                            .fontSize(fsz(12))
                            .fontColor(UI_TOKENS.textSecondary)
                            .width(100.percent)
                            .textAlign(TextAlign.Start)
                    }
                    .width(100.percent)
                    .layoutWeight(1)
                    .align(Alignment.TopStart)
                    .margin(top: 8)
                } else {
                    Text(tr("value.noView"))
                        .fontSize(fsz(11))
                        .fontColor(UI_TOKENS.textTertiary)
                        .margin(top: 12)
                }
            } else if (this.previewLines.size > 0) {
                Scroll() {
                    Column() {
                        this.previewRichContent()
                    }
                    .width(100.percent)
                }
                .width(100.percent)
                .layoutWeight(1)
                .align(Alignment.TopStart)
                .margin(top: 8)
            } else {
                Scroll() {
                    Text(this.previewBody)
                        .fontSize(fsz(12))
                        .fontColor(UI_TOKENS.textSecondary)
                        .width(100.percent)
                        .textAlign(TextAlign.Start)
                }
                .width(100.percent)
                .layoutWeight(1)
                .align(Alignment.TopStart)
                .margin(top: 8)
            }
        }
        .width(100.percent)
        .height(100.percent)
        .alignItems(HorizontalAlign.Start)
    }

    func build() {
        Stack(alignContent: Alignment.Center) {
        Column() {
            if (this.wide) {
                Row() {
                    Column() {
                        this.keyHeader()
                        this.keyListBody()
                    }
                    .width(320)
                    .height(100.percent)
                    .padding(top: 14, right: 12, bottom: 14, left: 12)
                    .alignItems(HorizontalAlign.Start)

                    Column()
                        .width(1)
                        .height(100.percent)
                        .backgroundColor(UI_TOKENS.border)

                    Column() {
                        if (this.selectedKey.size == 0) {
                            this.keyEmptyState("⌘", tr("value.empty.title"), tr("value.empty.detail"), false)
                        } else {
                            this.keyPreviewBody()
                        }
                    }
                    .layoutWeight(1)
                    .height(100.percent)
                    .padding(top: 14, right: 16, bottom: 14, left: 8)
                    .alignItems(HorizontalAlign.Start)
                }
                .width(100.percent)
                .layoutWeight(1)
            } else {
                Column() {
                    if (this.selectedKey.size > 0) {
                        this.keyPreviewBody()
                    } else {
                        this.keyHeader()
                        this.keyListBody()
                    }
                }
                .width(100.percent)
                .layoutWeight(1)
                .padding(top: 8, right: 12, bottom: 14, left: 12)
                .alignItems(HorizontalAlign.Start)
                .onTouch({ event =>
                    if (this.selectedKey.size > 0) {
                        this.onValueSwipe(event)
                    }
                })
            }
        }
        .width(100.percent)
        .height(100.percent)
        .alignItems(HorizontalAlign.Start)
        .backgroundColor(UI_TOKENS.bgSurface)
        if (this.editOpen) {
            this.valueEditModal()
        }
        if (this.inspectOpen) {
            this.valueInspectModal()
        }
        if (this.refreshMenuOpen) {
            Stack(alignContent: Alignment.TopEnd) {
                Column()
                    .width(100.percent)
                    .height(100.percent)
                    .onClick({ _ =>
                        this.refreshMenuOpen = false
                        this.refreshCustomOpen = false
                    })
                Column() {
                    this.refreshMenuPanel()
                }
                .width(200)
                .margin(top: 60, right: 12)
                .padding(10)
                .backgroundColor(UI_TOKENS.bgSurface)
                .borderWidth(1)
                .borderColor(UI_TOKENS.border)
                .borderRadius(10)
            }
            .width(100.percent)
            .height(100.percent)
        }
        }
        .width(100.percent)
        .layoutWeight(1)
    }
}
