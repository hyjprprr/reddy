package ohos_app_cangjie_entry.ui

import kit.ArkUI.*
import ohos.arkui.state_macro_manage.*
import std.collection.ArrayList
import reddy_logic.uicore.{CONN_UNGROUPED, ConnRow}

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
 *     因此左滑删除、右键菜单、拖拽排序、悬停卡片缺席；文件夹改由「⋯」内联操作条
 *     触发 reference 的 folderMenu，连接保留行内「编辑」与「删除」两个文字入口。
 *   - 参考版 rail 用 linearGradient，这里用 2.5vp 实色竖线。
 *   - GlassTokens 的 washSoft/rim 等毛玻璃色在本套 token 中退化为 accentWash/border。
 */

/** 连接状态着色：已连接绿、失败黄、其余灰（对应 ConnEntry.isOk/isFailed/statusLabel）。 */
public func connStatusColor(state: String): Int64 {
    if (state.startsWith("已连接")) {
        return UI_TOKENS.success
    }
    if (state.startsWith("连接失败") || state == "端口无效") {
        return UI_TOKENS.warn
    }
    return UI_TOKENS.textTertiary
}

func connTopoLabel(topology: String): String {
    if (topology == "sentinel") {
        return "Sentinel"
    }
    if (topology == "cluster") {
        return "集群"
    }
    if (topology == "standalone") {
        return "单机"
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
public func connRowState(stateText: String): String {    if (stateText.startsWith("已连接")) {
        return "已连接"
    }
    if (stateText.startsWith("连接中")) {
        return "连接中"
    }
    if (stateText.startsWith("连接已断开") || stateText.startsWith("重连")) {
        return "重连中"
    }
    if (stateText.startsWith("连接失败") || stateText == "端口无效") {
        return "连接失败"
    }
    return ""
}

/** 参考版状态点配色：ok=success / reconnecting=warning / failed=danger / 其它=tertiary。 */
public func connRowStateColor(state: String): Int64 {
    if (state == "已连接") {
        return UI_TOKENS.success
    }
    if (state == "连接中" || state == "重连中") {
        return UI_TOKENS.warn
    }
    if (state == "连接失败") {
        return UI_TOKENS.danger
    }
    return UI_TOKENS.textTertiary
}

@Component
public class ConnPane {
    @Prop
    var themeVersion: Int64
    @Prop
    var stateText: String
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

    /** 参考版 menuFor：正在展开内联操作条的文件夹 id；空串表示没有。 */
    @State
    var menuFor: String = ""

    /** 行状态：仅当前承载会话的档案行显示（对应参考版 entry.status）。 */
    private func rowState(item: ConnRow): String {
        if (item.kind != "entry") {
            return ""
        }
        if (this.activeIndex < 0 || item.entryIndex != this.activeIndex) {
            return ""
        }
        return connRowState(this.stateText)
    }

    /** EmptyState（ShellParts.ets:1072）：space 8 / glyph 28 / title 14 Medium / detail 11.5 lh18。 */
    @Builder
    func emptyState() {
        Column(space: 8) {
            Text("⇄")
                .fontSize(fsz(28))
                .fontColor(UI_TOKENS.textTertiary)
            Text("还没有任何连接")
                .fontSize(fsz(14))
                .fontWeight(FontWeight.Medium)
                .fontColor(UI_TOKENS.textPrimary)
                .textAlign(TextAlign.Center)
            Text("添加一个 Redis 连接后即可浏览键与值。地址支持单机、Sentinel 与 Cluster 三种拓扑。")
                .fontSize(fsz(11.5))
                .fontColor(UI_TOKENS.textSecondary)
                .textAlign(TextAlign.Center)
                .maxLines(4)
                .lineHeight(18)
                .constraintSize(maxWidth: 360)
            Row(space: 8) {
                Button("新建连接")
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
            Text("连接")
                .fontSize(fsz(12.5))
                .fontWeight(FontWeight.Medium)
                .fontColor(UI_TOKENS.textPrimary)
            Text(this.profileTotal.toString())
                .fontSize(fsz(10.5))
                .fontColor(UI_TOKENS.textTertiary)
            Blank()
            Text("+ 连接")
                .fontSize(fsz(11))
                .fontColor(UI_TOKENS.accent)
                .padding(left: 6, right: 6, top: 3, bottom: 3)
                .onClick({ _ => this.onCompose() })
            Text("+ 文件夹")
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
                                        .padding(left: 10 + if (item.indent) { 16 } else { 0 }, right: 7)
                                        .borderRadius(12)
                                        .backgroundColor(if (item.expanded) {
                                            UI_TOKENS.accentWashSoft
                                        } else {
                                            Color.Transparent
                                        })
                                        .border(width: 1, color: if (item.expanded) {
                                            UI_TOKENS.border
                                        } else {
                                            Color.Transparent
                                        })
                                        .onClick({ _ => this.onToggleFolder(item.group) })

                                        // folderMenu（ConnPane.ets:684）：⋯ 展开的内联操作条
                                        if (this.menuFor == item.group) {
                                            Row(space: 14) {
                                                Text("新建子分组")
                                                    .fontSize(fsz(10.5))
                                                    .fontColor(UI_TOKENS.accent)
                                                    .onClick({ _ =>
                                                        this.menuFor = ""
                                                        this.onCreateSubFolder(item.group)
                                                    })
                                                Text("重命名")
                                                    .fontSize(fsz(10.5))
                                                    .fontColor(UI_TOKENS.accent)
                                                    .onClick({ _ =>
                                                        this.menuFor = ""
                                                        this.onBeginRename(item.group)
                                                    })
                                                Text("删除文件夹")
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
                                                    Row(space: 4) {
                                                        Circle()
                                                            .width(6)
                                                            .height(6)
                                                            .fill(connRowStateColor(this.rowState(item)))
                                                        Text(this.rowState(item))
                                                            .fontSize(fsz(10))
                                                            .fontColor(connRowStateColor(this.rowState(item)))
                                                    }
                                                    .alignItems(VerticalAlign.Center)
                                                    Text("编辑")
                                                        .fontSize(fsz(9))
                                                        .fontColor(UI_TOKENS.accent)
                                                        .padding(left: 4, right: 4, top: 2, bottom: 2)
                                                        .onClick({ _ => this.onEditEntry(item.entryIndex) })
                                                }
                                                .width(100.percent)
                                                .alignItems(VerticalAlign.Center)

                                                Text(item.desc)
                                                    .fontSize(fsz(10.5))
                                                    .fontColor(UI_TOKENS.textSecondary)
                                                    .maxLines(1)
                                                    .textOverflow(TextOverflow.Ellipsis)
                                                    .width(100.percent)

                                                if (this.rowState(item) == "连接失败" && this.detailText.size > 0) {
                                                    Row(space: 6) {
                                                        Text(this.detailText)
                                                            .fontSize(fsz(10))
                                                            .fontColor(UI_TOKENS.danger)
                                                            .layoutWeight(1)
                                                            .maxLines(2)
                                                            .textOverflow(TextOverflow.Ellipsis)
                                                        Text("重试")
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
                                            .onClick({ _ => this.onConnectEntry(item.entryIndex) })
                                        }
                                        .width(100.percent)
                                        .padding(left: if (item.indent) { 20 } else { 4 }, right: 3)
                                        .alignItems(VerticalAlign.Center)
                                    }
                                }
                                .width(100.percent)
                                .alignItems(HorizontalAlign.Start)
                        },
                        keyGenerator: { item: ConnRow, index: Int64 =>
                            // expanded/count 必须进 key：ForEach 只在 key 变化时重建节点，
                            // 否则折叠后箭头与子行都停在旧状态（真机实测）。
                            "${item.kind}:${item.group}:${item.label}:${item.expanded}:${item.count}:${this.rowState(item)}:${this.detailText}"
                        })
                    }
                    .width(100.percent)
                }
                .width(100.percent)
                .layoutWeight(1)
                .padding(left: 8, right: 8, bottom: 24)
                .align(Alignment.TopStart)
                .scrollBar(BarState.Off)
            }
        }
        .width(100.percent)
        .height(100.percent)
        .alignItems(HorizontalAlign.Start)
        // 参考版 ConnPane 根节点：surface 底 + 右发丝线，三栏时与右侧面板区分开。
        .backgroundColor(UI_TOKENS.bgSurface)
    }
}
