package ohos_app_cangjie_entry.ui

import kit.ArkUI.*
import ohos.arkui.state_macro_manage.*
import std.collection.ArrayList
import ohos.arkui.component.lazy_for_each.*
import reddy_engine.{KEY_TREE_ROW_GROUP, KeyTreeRow, isExpanded}

/** 懒加载数据源：只按索引取当前可见行，避免十万键一次性展开全部子节点。 */
class KeyListSource <: IDataSource<String> {
    private var items: ArrayList<String>
    private let listeners = ArrayList<DataChangeListener>()

    init(items: ArrayList<String>) {
        this.items = items
    }

    func update(items: ArrayList<String>): Unit {
        this.items = items
        for (listener in this.listeners) {
            listener.onDataReloaded()
        }
    }

    public func totalCount(): Int64 {
        return this.items.size
    }

    public func getData(index: Int64): String {
        return this.items[index]
    }

    public func registerDataChangeListener(listener: DataChangeListener): Unit {
        this.listeners.add(listener)
    }

    public func unregisterDataChangeListener(listener: DataChangeListener): Unit {
    }
}

class KeyTreeSource <: IDataSource<KeyTreeRow> {
    private var items: ArrayList<KeyTreeRow>
    private let listeners = ArrayList<DataChangeListener>()

    init(items: ArrayList<KeyTreeRow>) {
        this.items = items
    }

    func update(items: ArrayList<KeyTreeRow>): Unit {
        this.items = items
        for (listener in this.listeners) {
            listener.onDataReloaded()
        }
    }

    public func totalCount(): Int64 {
        return this.items.size
    }

    public func getData(index: Int64): KeyTreeRow {
        return this.items[index]
    }

    public func registerDataChangeListener(listener: DataChangeListener): Unit {
        this.listeners.add(listener)
    }

    public func unregisterDataChangeListener(listener: DataChangeListener): Unit {
    }
}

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
    var wide: Bool
    @Prop
    var onPatternChange: (String) -> Unit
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
    var onToggleReadOnly: () -> Unit
    @Prop
    var onBack: () -> Unit
    @Prop
    var onClosePreview: () -> Unit

    private let keySource: KeyListSource = KeyListSource(ArrayList<String>())
    private let treeSource: KeyTreeSource = KeyTreeSource(ArrayList<KeyTreeRow>())

    func onKeysChanged(): Unit {
        this.keySource.update(this.keys)
    }

    func onTreeChanged(): Unit {
        this.treeSource.update(this.treeItems)
    }

    public func aboutToAppear(): Unit {
        this.keySource.update(this.keys)
        this.treeSource.update(this.treeItems)
    }

    @Builder
    func keyHeader() {
        Row() {
            Text("‹")
                .fontSize(fsz(16))
                .fontColor(UI_TOKENS.textSecondary)
                .padding(right: 8)
                .onClick({ _ => this.onBack() })
            Text("键")
                .fontSize(fsz(16))
                .fontColor(UI_TOKENS.textPrimary)
            Text(this.keys.size.toString())
                .fontSize(fsz(12))
                .fontColor(UI_TOKENS.textTertiary)
                .margin(left: 6)
            Blank()
            Text(if (this.keyMode == "tree") { "列表" } else { "树" })
                .fontSize(fsz(12))
                .fontColor(UI_TOKENS.accent)
                .padding(left: 8, right: 8)
                .onClick({ _ => this.onToggleMode() })
            Text("刷新")
                .fontSize(fsz(12))
                .fontColor(UI_TOKENS.accent)
                .padding(left: 8)
                .onClick({ _ => this.onScan() })
        }
        .width(100.percent)
        .height(32)
        .alignItems(VerticalAlign.Center)
    }

    @Builder
    func keyToolbar() {
        Row() {
            TextInput(placeholder: "过滤键名（含 * ? 走服务端 MATCH）", text: this.scanPattern)
                .fontSize(fsz(12))
                .height(36)
                .layoutWeight(1)
                .backgroundColor(UI_TOKENS.bgSurface)
                .borderRadius(10)
                .onChange({ value => this.onPatternChange(value) })
                .onSubmit({ _ => this.onScan() })
        }
        .width(100.percent)
        .alignItems(VerticalAlign.Center)
    }

    @Builder
    func flatKeyList() {
        List() {
            LazyForEach(this.keySource,
                itemGenerator: { item: String, index: Int64 =>
                    ListItem() {
                        Row() {
                            Text(keyTypeAt(this.keyTypes, index))
                                .fontSize(fsz(9))
                                .fontColor(keyTypeColor(keyTypeAt(this.keyTypes, index)))
                                .width(42)
                            Text(item)
                                .fontSize(fsz(12))
                                .fontColor(UI_TOKENS.textPrimary)
                                .layoutWeight(1)
                                .height(40)
                                .textAlign(TextAlign.Start)
                                .padding(top: 0, right: 10, bottom: 0, left: 0)
                        }
                        .width(100.percent)
                        .height(40)
                        .padding(left: 10)
                        .borderRadius(8)
                        .backgroundColor(if (item == this.selectedKey) { UI_TOKENS.accentWash } else { UI_TOKENS.bgSurface })
                        .alignItems(VerticalAlign.Center)
                    }
                    .margin(bottom: 6)
                    .onClick({ _ => this.onSelect(item) })
                },
                keyGenerator: { item: String, index: Int64 => item })
            if (this.hasMore) {
                ListItem() {
                    Button("加载更多")
                        .fontSize(fsz(12))
                        .height(36)
                        .width(100.percent)
                        .backgroundColor(UI_TOKENS.bgSurface)
                        .fontColor(UI_TOKENS.textSecondary)
                        .borderRadius(10)
                        .onClick({ _ => this.onLoadMore() })
                }
                .margin(bottom: 6)
            }
        }
        .width(100.percent)
        .layoutWeight(1)
        .margin(top: 10)
    }

    @Builder
    func treeKeyList() {
        List() {
            LazyForEach(this.treeSource,
                itemGenerator: { item: KeyTreeRow, index: Int64 =>
                    ListItem() {
                        Row() {
                            if (item.kind == KEY_TREE_ROW_GROUP) {
                                Column() {
                                    Row()
                                        .width(8)
                                        .height(3)
                                        .backgroundColor(UI_TOKENS.accent)
                                        .borderRadius(2)
                                    Row()
                                        .width(16)
                                        .height(10)
                                        .backgroundColor(UI_TOKENS.accent)
                                        .borderRadius(2)
                                }
                                .width(16)
                                .margin(right: 4)
                                .alignItems(HorizontalAlign.Start)
                                Text(item.label)
                                    .fontSize(fsz(12))
                                    .fontColor(UI_TOKENS.textPrimary)
                                    .layoutWeight(1)
                                    .maxLines(1)
                                    .textOverflow(TextOverflow.Ellipsis)
                                Text(item.count.toString())
                                    .fontSize(fsz(11))
                                    .fontColor(UI_TOKENS.textTertiary)
                                    .margin(right: 6)
                                Text("›")
                                    .fontSize(fsz(14))
                                    .fontColor(UI_TOKENS.textTertiary)
                            } else {
                                Text("●")
                                    .fontSize(fsz(9))
                                    .fontColor(UI_TOKENS.accent)
                                    .width(18)
                                    .height(18)
                                    .textAlign(TextAlign.Center)
                                Text(item.label)
                                    .fontSize(fsz(12))
                                    .fontColor(UI_TOKENS.textPrimary)
                                    .layoutWeight(1)
                                    .maxLines(1)
                                    .textOverflow(TextOverflow.Ellipsis)
                            }
                        }
                        .width(100.percent)
                        .height(40)
                        .padding(left: 10.0 + Float64(item.depth) * 14.0, right: 10)
                        .borderRadius(8)
                        .backgroundColor(if (item.kind != KEY_TREE_ROW_GROUP && item.fullKey == this.selectedKey) { UI_TOKENS.accentWash } else { UI_TOKENS.bgPage })
                        .alignItems(VerticalAlign.Center)
                        .onClick({ _ =>
                            if (item.kind == KEY_TREE_ROW_GROUP) {
                                this.onTogglePath(item.path)
                            } else {
                                this.onSelect(item.fullKey)
                            }
                        })
                    }
                    .margin(bottom: 6)
                },
                keyGenerator: { item: KeyTreeRow, index: Int64 => item.kind + item.path + item.fullKey })
            if (this.hasMore) {
                ListItem() {
                    Button("加载更多")
                        .fontSize(fsz(12))
                        .height(36)
                        .width(100.percent)
                        .backgroundColor(UI_TOKENS.bgSurface)
                        .fontColor(UI_TOKENS.textSecondary)
                        .borderRadius(10)
                        .onClick({ _ => this.onLoadMore() })
                }
                .margin(bottom: 6)
            }
        }
        .width(100.percent)
        .layoutWeight(1)
        .margin(top: 10)
    }

    @Builder
    func keyListBody() {
        this.keyToolbar()

        if (this.hasMore) {
            Text("已加载 ${this.keys.size} 个键（还有更多，可继续加载）")
                .fontSize(fsz(11))
                .fontColor(UI_TOKENS.textTertiary)
                .margin(top: 8)
        }

        if (this.keyMode == "tree") {
            this.treeKeyList()
        } else {
            this.flatKeyList()
        }
    }

    @Builder
    func keyPreviewBody() {
        Row() {
            Text(this.selectedKey)
                .fontSize(fsz(16))
                .fontColor(UI_TOKENS.textPrimary)
                .layoutWeight(1)
                .maxLines(1)
                .textOverflow(TextOverflow.Ellipsis)
            Text(if (this.previewKind.size > 0) { this.previewKind } else { "value" })
                .fontSize(fsz(10))
                .fontColor(UI_TOKENS.textSecondary)
                .padding(left: 8, right: 8, top: 3, bottom: 3)
                .backgroundColor(UI_TOKENS.bgSurfaceTertiary)
                .borderRadius(6)
                .margin(left: 8)
            Text(if (this.readOnly) { "只读" } else { "可写" })
                .fontSize(fsz(10))
                .fontColor(if (this.readOnly) { UI_TOKENS.warn } else { UI_TOKENS.accent })
                .padding(left: 8, right: 8, top: 3, bottom: 3)
                .backgroundColor(if (this.readOnly) { UI_TOKENS.bgSurfaceTertiary } else { UI_TOKENS.accentWash })
                .borderRadius(6)
                .margin(left: 6)
                .onClick({ _ => this.onToggleReadOnly() })
            Text("✕")
                .fontSize(fsz(14))
                .fontColor(UI_TOKENS.textTertiary)
                .padding(left: 10)
                .onClick({ _ => this.onClosePreview() })
        }
        .width(100.percent)
        .alignItems(VerticalAlign.Center)
        if (this.previewType.size > 0) {
            Text(this.previewType)
                .fontSize(fsz(11))
                .fontColor(UI_TOKENS.textTertiary)
                .margin(top: 8)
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
                                .borderRadius(8)
                                .onClick({ _ => this.onSwitchFormat(this.formatIds[index]) })
                        },
                        keyGenerator: { label: String, index: Int64 => label + index.toString() })
                }
            }
            .width(100.percent)
            .scrollable(ScrollDirection.Horizontal)
            .scrollBar(BarState.Off)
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
                    .fontSize(fsz(12))
                    .height(36)
                    .layoutWeight(1)
                    .backgroundColor(UI_TOKENS.bgSurface)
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

                    Column() {
                        if (this.selectedKey.size == 0) {
                            Text("选择左侧的键查看预览")
                                .fontSize(fsz(12))
                                .fontColor(UI_TOKENS.textTertiary)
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
        .padding(left: 12, right: 12)
        .alignItems(HorizontalAlign.Start)
    }
}

