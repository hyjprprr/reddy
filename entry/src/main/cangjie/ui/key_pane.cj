package ohos_app_cangjie_entry.ui

import kit.ArkUI.*
import ohos.arkui.state_macro_manage.*
import std.collection.ArrayList
import reddy_engine.{KEY_TREE_ROW_GROUP, KeyTreeRow, isExpanded}


/**
 * 键面板：SCAN 输入、列表 / 树两种模式、过滤、键列表、值预览。
 * 宽屏（双/三栏）：列表 320vp + 右侧预览并排。
 * 窄屏（单栏）：列表占满，选中键后在下方叠出预览区。
 */

func keyTreeArrow(expanded: ArrayList<String>, item: KeyTreeRow): String {
    if (item.kind != KEY_TREE_ROW_GROUP) {
        return ""
    }
    return if (isExpanded(expanded.toArray(), item.path)) { "▾" } else { "▸" }
}

func keyTreeLabel(item: KeyTreeRow): String {
    if (item.kind == KEY_TREE_ROW_GROUP) {
        return item.label + "  (" + item.count.toString() + ")"
    }
    return item.label
}

/** 列表行的类型标签；分页与过滤后 keys/keyTypes 同步重建，越界时留空。 */
func keyTypeAt(types: ArrayList<String>, index: Int64): String {
    if (index >= 0 && index < types.size) {
        return types[index]
    }
    return ""
}

/** 与 ArkTS KeyPane 的类型着色同一意图：用现有 token 区分 string/hash/list/set/zset/stream。 */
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
    var previewNote: String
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
    var onLoadAll: () -> Unit
    @Prop
    var onEditChange: (String) -> Unit
    @Prop
    var onSaveEdit: () -> Unit
    @Prop
    var onDeleteKey: () -> Unit
    @Prop
    var onToggleReadOnly: () -> Unit
    @Prop
    var onBack: () -> Unit
    @Prop
    var onClosePreview: () -> Unit

    /** 树叶子行的类型：参考 rowOf 的第二行摘要，取自 KeyTreeRow.row。 */
    private func treeLeafType(item: KeyTreeRow): String {
        match (item.row) {
            case Some(r) => return r.typeId
            case None => return ""
        }
    }

    /** 目录是否展开：绑定层 isExpanded 要 Array，这里统一转换。 */
    private func isGroupOpen(path: String): Bool {
        return isExpanded(this.expanded.toArray(), path)
    }

    /** 值页元信息行：类型 · TTL · 编码（缺项自动省略）。 */
    private func metaText(): String {
        var out = this.previewType
        if (this.previewTtl.size > 0) {
            out = out + " · TTL " + this.previewTtl
        }
        if (this.previewEncoding.size > 0) {
            out = out + " · 编码 " + this.previewEncoding
        }
        return out
    }

    func onKeysChanged(): Unit {
        // 列表改用 Scroll+ForEach 直接读 @Prop keys，无需同步数据源。
    }

    func onTreeChanged(): Unit {
        // 同上：树列表直接 ForEach this.treeItems。
    }

    /**
     * 展开集合单独带 @Watch：绑定层按声明顺序逐个套用 @Prop，treeItems 先应用
     * 并触发重绘时 expanded 还是旧值，箭头/图标会停在收起态（实机复现）。
     * 给 expanded 挂个空的 @Watch，值落地后再排一次重绘，才能拿到新状态。
     */
    func onExpandedChanged(): Unit {
    }

    public func aboutToAppear(): Unit {
    }

    @Builder
    func keyHeader() {
        Row(space: 6) {
            Text("键")
                .fontSize(fsz(12.5))
                .fontWeight(FontWeight.Medium)
                .fontColor(UI_TOKENS.textPrimary)
            Text(this.keys.size.toString())
                .fontSize(fsz(10.5))
                .fontColor(UI_TOKENS.textTertiary)
            Blank()
            Text(if (this.keyMode == "tree") { "列表" } else { "树" })
                .fontSize(fsz(11))
                .fontColor(UI_TOKENS.accent)
                .padding(left: 6, right: 6, top: 3, bottom: 3)
                .onClick({ _ => this.onToggleMode() })
            Text(if (this.loading) { "扫描中…" } else { "刷新" })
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
            TextInput(placeholder: "过滤键名（含 * ? 走服务端 MATCH）", text: this.scanPattern)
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
                Text("清除")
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
                Button("重试")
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

    @Builder
    func flatKeyList() {
        // 绑定层问题：ListItem 的自定义子树在 doDeepRender 会抛 NoneValueException，
        // 列表改用 Scroll + Column 内联行（与 ConnPane 一致）。
        Scroll() {
            Column() {
                ForEach(this.keys,
                    itemGenerator: { item: String, index: Int64 =>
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
                        .onClick({ _ => this.onSelect(item) })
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
                            Row(space: 8) {
                                // 与连接页 FolderIcon 同一套几何/配色（ShellParts.ets:923）：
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
                            .onClick({ _ => this.onTogglePath(item.path) })
                        } else {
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
                            .onClick({ _ => this.onSelect(item.fullKey) })
                        }
                    },
                    keyGenerator: { item: KeyTreeRow, index: Int64 =>
                        // 展开态不进 key：节点重建的话开合旋转动画就没了；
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
            Text(if (!this.hasMore) { "已到底" } else if (this.loading) { "加载中…" } else { "继续加载" })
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
                this.keyEmptyState("⚠", "键列表没加载出来", this.error, true)
            } else {
                this.keyEmptyState("⌗", if (this.loading) { "正在扫描键…" } else { "这里还没有键" },
                    if (this.loading) { "正在向服务端分页拉取键名，请稍候。" } else {
                        "换一个过滤条件，或连上实例后点「刷新」重新扫描。"
                    }, false)
            }
        } else {
            if (this.error.size > 0) {
                Row() {
                    Text("扫描中断：${this.error}")
                        .fontSize(fsz(11))
                        .fontColor(UI_TOKENS.danger)
                        .layoutWeight(1)
                        .maxLines(2)
                        .textOverflow(TextOverflow.Ellipsis)
                    Text("重试")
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

    @Builder
    func keyPreviewBody() {
        Row(space: 8) {
            Text(this.selectedKey)
                .fontSize(fsz(12.5))
                .fontWeight(FontWeight.Medium)
                .fontColor(UI_TOKENS.textPrimary)
                .layoutWeight(1)
                .maxLines(1)
                .textOverflow(TextOverflow.Ellipsis)
            Text(if (this.previewKind.size > 0) { this.previewKind } else { "value" })
                .fontSize(fsz(10))
                .fontColor(UI_TOKENS.textSecondary)
                .padding(left: 6, right: 6, top: 2, bottom: 2)
                .backgroundColor(UI_TOKENS.bgSurfaceTertiary)
                .borderRadius(4)
            Text(if (this.readOnly) { "只读" } else { "可写" })
                .fontSize(fsz(10))
                .fontColor(if (this.readOnly) { UI_TOKENS.warn } else { UI_TOKENS.accent })
                .padding(left: 6, right: 6, top: 2, bottom: 2)
                .backgroundColor(if (this.readOnly) { UI_TOKENS.bgSurfaceTertiary } else { UI_TOKENS.accentWash })
                .borderRadius(4)
                .onClick({ _ => this.onToggleReadOnly() })
            if (!this.readOnly) {
                Text("删除")
                    .fontSize(fsz(11))
                    .fontColor(UI_TOKENS.danger)
                    .padding(left: 8)
                    .onClick({ _ => this.onDeleteKey() })
            }
            Text("✕")
                .fontSize(fsz(14))
                .fontColor(UI_TOKENS.textTertiary)
                .padding(left: 10)
                .onClick({ _ => this.onClosePreview() })
        }
        .width(100.percent)
        .alignItems(VerticalAlign.Center)
        if (this.metaText().size > 0) {
            Text(this.metaText())
                .fontSize(fsz(10))
                .fontColor(UI_TOKENS.textTertiary)
                .margin(top: 6)
                .width(100.percent)
                .textAlign(TextAlign.Start)
        }
        Divider()
            .color(UI_TOKENS.border)
            .strokeWidth(1)
            .margin(top: 8)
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
        if (this.previewNote.size > 0) {
            Text(this.previewNote)
                .fontSize(fsz(11))
                .fontColor(UI_TOKENS.textTertiary)
                .margin(top: 6)
                .maxLines(4)
                .textOverflow(TextOverflow.Ellipsis)
        }
        if (this.previewCanLoadAll) {
            Button("加载全部")
                .fontSize(fsz(11))
                .height(28)
                .margin(top: 6)
                .backgroundColor(UI_TOKENS.bgSurface)
                .fontColor(UI_TOKENS.textSecondary)
                .borderRadius(8)
                .onClick({ _ => this.onLoadAll() })
        }
        if (this.previewEditable) {
            Row() {
                TextInput(placeholder: "值内容", text: this.editText)
                    .fontSize(fsz(11))
                    .height(32)
                    .layoutWeight(1)
                    .backgroundColor(UI_TOKENS.bgSurfaceTertiary)
                    .borderRadius(8)
                    .onChange({ value => this.onEditChange(value) })
                Button("保存")
                    .fontSize(fsz(11))
                    .height(32)
                    .width(64)
                    .margin(left: 8)
                    .backgroundColor(UI_TOKENS.accent)
                    .fontColor(0xFFFFFFFF)
                    .borderRadius(8)
                    .enabled(!this.readOnly)
                    .onClick({ _ => this.onSaveEdit() })
            }
            .width(100.percent)
            .margin(top: 8)
            .alignItems(VerticalAlign.Center)
        } else {
            Scroll() {
                Column() {
                    Text(this.previewBody)
                        .fontSize(fsz(12))
                        .fontColor(UI_TOKENS.textSecondary)
                        .width(100.percent)
                        .textAlign(TextAlign.Start)
                }
                .width(100.percent)
                .alignItems(HorizontalAlign.Start)
            }
            .width(100.percent)
            .layoutWeight(1)
            .align(Alignment.TopStart)
            .margin(top: 12)
        }
    }

    func build() {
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
                            this.keyEmptyState("⌘", "选择一个键", "在左侧键列表中选择一个键，这里会显示它的类型、TTL 与内容。", false)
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
            }
        }
        .width(100.percent)
        .layoutWeight(1)
        .alignItems(HorizontalAlign.Start)
        .backgroundColor(UI_TOKENS.bgSurface)
    }
}

