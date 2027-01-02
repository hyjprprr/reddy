package ohos_app_cangjie_entry.ui

import kit.ArkUI.*
import reddy_engine.i18n.{tr, tf}
import ohos.arkui.state_macro_manage.*
import std.collection.ArrayList
import reddy_engine.{ClusterNodeView, KeyspaceStat, dbNumber, visibleKeyspaces}
import reddy_engine.format.formatBytes
import ohos.arkui.ui_context.{AnimatorDirection, AnimatorFill, AnimatorOptions, AnimatorResult}

/*
 * 服务器概览面板：把外壳解析好的 ServerSnapshot 渲染成
 * 页头 / 当前库横幅 / 身份与内存指标 / 趋势图 / Keyspace 表 / 复制持久化 / 集群节点。
 * 组件不执行命令、不持有定时器，采样与降级判断全部由外壳决定。
 */

func unknownText(value: Int64): String {
    if (value < 0) {
        return "—"
    }
    return value.toString()
}

func memoryText(used: Int64): String {
    if (used < 0) {
        return "—"
    }
    return formatBytes(used)
}

func maxMemoryText(max: Int64): String {
    if (max <= 0) {
        return tr("overview.unlimited")
    }
    return formatBytes(max)
}

func hitRateText(rate: Float64): String {
    if (rate < 0.0) {
        return "—"
    }
    return (Int64(rate * 1000.0 + 0.5) / 10).toString() + "." + (Int64(rate * 1000.0 + 0.5) % 10).toString() + "%"
}

func fragText(value: Float64): String {
    if (value < 0.0) {
        return "—"
    }
    let scaled = Int64(value * 100.0 + 0.5)
    return (scaled / 100).toString() + "." + (scaled % 100).toString()
}

@Component
public class ServerPane {
    @Prop
    var themeVersion: Int64
    @Prop
    var bottomInset: Int64
    @Prop
    var connected: Bool
    @Prop
    var status: String
    @Prop
    var loading: Bool
    @Prop
    var version: String
    @Prop
    var mode: String
    @Prop
    var role: String
    @Prop
    var port: String
    @Prop
    @Watch[onOsChanged]
    var os: String
    @Prop
    var uptimeSeconds: Int64
    @Prop
    var usedMemory: Int64
    @Prop
    var maxMemory: Int64
    @Prop
    var memFragmentation: Float64
    @Prop
    var hits: Int64
    @Prop
    var misses: Int64
    @Prop
    var hitRate: Float64
    @Prop
    var replicas: Int64
    @Prop
    var rdbLastSave: Int64
    @Prop
    var rdbChanges: Int64
    @Prop
    var aofEnabled: Bool
    @Prop
    var dbSize: Int64
    @Prop
    var dbTotal: Int64
    @Prop
    var activeDb: Int64
    @Prop
    var keyspaces: ArrayList<KeyspaceStat>
    @Prop
    var clusterNodes: ArrayList<ClusterNodeView>
    @Prop
    var memRatios: ArrayList<Float64>
    @Prop
    var opsRatios: ArrayList<Float64>
    @Prop
    var onRefresh: () -> Unit

    /** 长值卡片（操作系统）的横向滚动器与实测视口宽度。 */
    private let osScroller: Scroller = Scroller()
    @State
    var osViewW: Float64 = 0.0
    /** 趋势图固定 24 个槽位，与参考版「最近 24 个采样点」一致。 */
    private var trendSlots: ArrayList<Int64> = ArrayList<Int64>()
    private var osAnimator: ?AnimatorResult = None
    private var osFrameTick: Int64 = 0

    /** 长值的估算内容宽度（16vp 等宽 ASCII 约 8.9vp/字）。 */
    private func longValueWidth(value: String): Float64 {
        return Float64(value.size) * fsz(16) * 0.56
    }

    /**
     * 内容越界的卡片自动横向滚动：每两帧推 0.7vp，到尾部跳回开头循环。
     * 参考版用 textOverflow.MARQUEE，这套 SDK 没有跑马灯/动画属性，只能自己推。
     */
    private func startOsMarquee(): Unit {
        match (this.osAnimator) {
            case Some(_) => return
            case None => ()
        }
        let opts = AnimatorOptions(duration: 16, easing: "linear", delay: 0,
            fill: AnimatorFill.Forwards, direction: AnimatorDirection.Normal, iterations: -1,
            begin: 0.0, end: 1.0)
        let anim = getUIContext().createAnimator(opts)
        anim.onFrame = { _ =>
            this.osFrameTick += 1
            if (this.osFrameTick % 2 != 0) {
                return
            }
            try {
                if (!this.osScroller.isAtEnd()) {
                    this.osScroller.scrollBy(xOffset: 0.7, yOffset: 0.0)
                } else {
                    this.osScroller.scrollTo(xOffset: 0.0, yOffset: 0.0, animation: false)
                }
            } catch (err: Exception) {
                ()
            }
        }
        anim.play()
        this.osAnimator = Some(anim)
    }

    private func stopOsMarquee(): Unit {
        match (this.osAnimator) {
            case Some(anim) =>
                try {
                    anim.cancel()
                } catch (err: Exception) {
                    ()
                }
                this.osAnimator = None
            case None => ()
        }
    }

    /** 操作系统长值的滚动器在面板重建后可能换实例，出现时重新拉起。 */
    func onOsChanged(): Unit {
        this.stopOsMarquee()
        if (this.longValueWidth(this.os) > this.osViewW && this.osViewW > 0.0) {
            this.startOsMarquee()
        }
    }

    public func aboutToAppear(): Unit {
        var slot: Int64 = 0
        while (slot < 24) {
            this.trendSlots.add(slot)
            slot += 1
        }
        if (this.os.size > 18) {
            this.startOsMarquee()
        }
    }

    public func aboutToDisappear(): Unit {
        this.stopOsMarquee()
    }

    private func currentHasKeyspace(): Bool {
        for (stat in this.keyspaces) {
            if (dbNumber(stat.db) == this.activeDb) {
                return true
            }
        }
        return false
    }

    private func headerLabel(): String {
        if (this.version.size > 0) {
            let sub = if (this.role.size > 0) { this.role } else { this.mode }
            return "Redis ${this.version} · ${sub}"
        }
        return tr("overview.title")
    }

    private func dbBadgeRight(): String {
        if (this.dbTotal > 0) {
            return tf("overview.dbCount", [this.activeDb.toString(), this.dbTotal.toString()])
        }
        if (this.keyspaces.size > 0) {
            return tf("overview.nonEmptyDbCount", [this.activeDb.toString(), this.keyspaces.size.toString()])
        }
        return "db${this.activeDb}"
    }

    @Builder
    func metricCard(label: String, value: String, hint: String) {
        Column() {
            Text(label)
                .fontSize(fsz(10))
                .fontColor(UI_TOKENS.textSecondary)
            // 短值水平居中；超长值（如操作系统 release）放进横向 Scroll：
            // 内容越界自动滚动（startOsMarquee），不越界时按实测视口宽度居中。
            if (value.size > 18) {
                Scroll(this.osScroller) {
                    // 绑定层里横向 Scroll 的子节点默认会被压成视口宽：显式给内容宽度，
                    // 文本才会真正超出视口、可以滑动。
                    Row() {
                        Text(value)
                            .fontSize(fsz(16))
                            .fontWeight(FontWeight.Medium)
                            .fontColor(UI_TOKENS.textPrimary)
                            .maxLines(1)
                    }
                    .height(22)
                    .width(this.longValueWidth(value))
                    .offset(x: if (this.longValueWidth(value) < this.osViewW) {
                        (this.osViewW - this.longValueWidth(value)) / 2.0
                    } else {
                        0.0
                    }, y: 0.0)
                    .alignItems(VerticalAlign.Center)
                }
                .width(100.percent)
                .height(22)
                .scrollable(ScrollDirection.Horizontal)
                .scrollBar(BarState.Off)
                .align(Alignment.TopStart)
                .margin(top: 3)
                .onAreaChange({ _, now =>
                    if (now.width.value > 0.0 && now.width.value != this.osViewW) {
                        this.osViewW = now.width.value
                        // 视口宽度晚于 os 值就绪时（首屏常见），这里补一次判定，避免跑马灯永远不启动。
                        this.onOsChanged()
                    }
                })
            } else {
                Text(value)
                    .fontSize(fsz(16))
                    .fontWeight(FontWeight.Medium)
                    .fontColor(UI_TOKENS.textPrimary)
                    .maxLines(1)
                    .width(100.percent)
                    .textAlign(TextAlign.Center)
                    .margin(top: 3)
            }
            if (hint.size > 0) {
                Text(hint)
                    .fontSize(fsz(9))
                    .fontColor(UI_TOKENS.textTertiary)
                    .maxLines(1)
                    .textOverflow(TextOverflow.Ellipsis)
                    .width(100.percent)
                    .textAlign(TextAlign.Center)
                    .margin(top: 2)
            }
        }
        .layoutWeight(1)
        .padding(left: 12, right: 12, top: 10, bottom: 10)
        .backgroundColor(UI_TOKENS.bgPage)
        .border(width: 1, color: UI_TOKENS.border)
        .borderRadius(10)
        .alignItems(HorizontalAlign.Center)
    }

    @Builder
    func metricSection(title: String, aLabel: String, aValue: String, aHint: String,
        bLabel: String, bValue: String, bHint: String, cLabel: String, cValue: String, cHint: String,
        dLabel: String, dValue: String, dHint: String) {
        Column() {
            Text(title)
                .fontSize(fsz(11))
                .fontWeight(FontWeight.Medium)
                .fontColor(UI_TOKENS.textPrimary)
                .width(100.percent)
                .textAlign(TextAlign.Center)
            Row(space: 12) {
                this.metricCard(aLabel, aValue, aHint)
                this.metricCard(bLabel, bValue, bHint)
            }
            .width(100.percent)
            .margin(top: 8)
            Row(space: 12) {
                this.metricCard(cLabel, cValue, cHint)
                this.metricCard(dLabel, dValue, dHint)
            }
            .width(100.percent)
            .margin(top: 8)
        }
        .width(100.percent)
        .margin(top: 16)
        .alignItems(HorizontalAlign.Start)
    }

    @Builder
    func trendChart() {
        Column() {
            Row(space: 8) {
                Text(tr("overview.trend"))
                    .fontSize(fsz(11))
                    .fontColor(UI_TOKENS.textSecondary)
                    .layoutWeight(1)
                Row(space: 3) {
                    Column()
                        .width(8)
                        .height(8)
                        .borderRadius(2)
                        .backgroundColor(UI_TOKENS.accentWash)
                    Text(tr("overview.memory"))
                        .fontSize(fsz(9))
                        .fontColor(UI_TOKENS.textSecondary)
                }
                .alignItems(VerticalAlign.Center)
                Row(space: 3) {
                    Column()
                        .width(8)
                        .height(8)
                        .borderRadius(2)
                        .backgroundColor(UI_TOKENS.accent)
                    Text("OPS")
                        .fontSize(fsz(9))
                        .fontColor(UI_TOKENS.textSecondary)
                }
                .alignItems(VerticalAlign.Center)
            }
            .width(100.percent)
            .alignItems(VerticalAlign.Center)

            Row(space: 3) {
                ForEach(this.trendSlots,
                    itemGenerator: { slot: Int64, index: Int64 =>
                        Stack(alignContent: Alignment.Bottom) {
                            Column()
                                .width(100.percent)
                                .height(if (slot < this.memRatios.size && this.memRatios[slot] > 0.02) {
                                    this.memRatios[slot] * 68.0
                                } else {
                                    8.0
                                })
                                .backgroundColor(UI_TOKENS.accentWash)
                                .borderRadius(2)
                            Column()
                                .width(100.percent)
                                .height(8)
                                .backgroundColor(UI_TOKENS.accent)
                                .borderRadius(2)
                                .opacity(if (slot < this.opsRatios.size && this.opsRatios[slot] > 0.0) {
                                    0.35 + this.opsRatios[slot] * 0.65
                                } else {
                                    0.15
                                })
                        }
                        .layoutWeight(1)
                        .height(74)
                    },
                    keyGenerator: { slot: Int64, index: Int64 => "trend-${slot}" })
            }
            .width(100.percent)
            .height(74)
            .margin(top: 8)
            .backgroundColor(UI_TOKENS.bgPage)
            .borderRadius(8)
            .padding(left: 8, right: 8)
            .alignItems(VerticalAlign.Bottom)

            Text(tf("overview.samples", [this.memRatios.size.toString()]))
                .fontSize(fsz(9))
                .fontColor(UI_TOKENS.textTertiary)
                .margin(top: 6)
        }
        .width(100.percent)
        .margin(top: 16)
        .alignItems(HorizontalAlign.Start)
    }

    @Builder
    func keyspaceTable() {
        Column() {
            Text("Keyspace")
                .fontSize(fsz(11))
                .fontColor(UI_TOKENS.textSecondary)
            Row() {
                Text(tr("top.dbLabel")).fontSize(fsz(9)).fontColor(UI_TOKENS.textTertiary).width(150)
                Text(tr("overview.col.keys")).fontSize(fsz(9)).fontColor(UI_TOKENS.textTertiary).width(48)
                Text(tr("overview.col.expires")).fontSize(fsz(9)).fontColor(UI_TOKENS.textTertiary).width(48)
                Text(tr("overview.col.avgTtl")).fontSize(fsz(9)).fontColor(UI_TOKENS.textTertiary).layoutWeight(1)
            }
            .width(100.percent)
            .margin(top: 6)
            ForEach(visibleKeyspaces(this.keyspaces.toArray()),
                itemGenerator: { item: KeyspaceStat, index: Int64 =>
                    Row() {
                        Text(if (dbNumber(item.db) == this.activeDb) { item.db + tr("conn.db.currentSuffix") } else { item.db })
                            .fontSize(fsz(11))
                            .fontColor(UI_TOKENS.accent)
                            .fontWeight(if (dbNumber(item.db) == this.activeDb) { FontWeight.Medium } else {
                                FontWeight.Normal
                            })
                            .width(150)
                            .maxLines(1)
                        Text(unknownText(item.keys))
                            .fontSize(fsz(11))
                            .fontColor(UI_TOKENS.textPrimary)
                            .width(48)
                        Text(unknownText(item.expires))
                            .fontSize(fsz(11))
                            .fontColor(UI_TOKENS.textSecondary)
                            .width(48)
                        Text(unknownText(item.avgTtl))
                            .fontSize(fsz(11))
                            .fontColor(UI_TOKENS.textTertiary)
                            .layoutWeight(1)
                    }
                    .width(100.percent)
                    .padding(left: 4, right: 4, top: 5, bottom: 5)
                    .backgroundColor(if (dbNumber(item.db) == this.activeDb) { UI_TOKENS.accentWash } else {
                        UI_TOKENS.bgPage
                    })
                    .borderRadius(6)
                    .margin(top: 4)
                    .alignItems(VerticalAlign.Center)
                },
                keyGenerator: { item: KeyspaceStat, index: Int64 => "db-${item.db}-${item.keys}" })
            if (!this.currentHasKeyspace()) {
                Row() {
                    Text("db" + this.activeDb.toString() + tr("conn.db.currentSuffix"))
                        .fontSize(fsz(11))
                        .fontColor(UI_TOKENS.accent)
                        .fontWeight(FontWeight.Medium)
                        .width(150)
                    Text(tr("overview.noKeys"))
                        .fontSize(fsz(11))
                        .fontColor(UI_TOKENS.textTertiary)
                        .layoutWeight(1)
                }
                .width(100.percent)
                .padding(left: 4, right: 4, top: 5, bottom: 5)
                .backgroundColor(UI_TOKENS.accentWash)
                .borderRadius(6)
                .margin(top: 4)
                .alignItems(VerticalAlign.Center)
            }
        }
        .width(100.percent)
        .margin(top: 16)
        .alignItems(HorizontalAlign.Start)
    }

    private func aofText(): String {
        if (this.aofEnabled) {
            return tr("overview.on")
        }
        return tr("settings.refresh.off")
    }

    private func persistText(): String {
        return tf("overview.persist", [unknownText(this.replicas), unknownText(this.rdbLastSave), unknownText(this.rdbChanges), this.aofText()])
    }

    @Builder
    func persistRow() {
        Column() {
            Text(tr("overview.replication"))
                .fontSize(fsz(11))
                .fontColor(UI_TOKENS.textSecondary)
            Text(this.persistText())
                .fontSize(fsz(10))
                .fontColor(UI_TOKENS.textPrimary)
                .width(100.percent)
                .margin(top: 6)
        }
        .width(100.percent)
        .margin(top: 16)
        .alignItems(HorizontalAlign.Start)
    }

    @Builder
    func clusterRows() {
        Column() {
            Text(tf("overview.clusterNodes", [this.clusterNodes.size.toString()]))
                .fontSize(fsz(11))
                .fontColor(UI_TOKENS.textSecondary)
            ForEach(this.clusterNodes,
                itemGenerator: { item: ClusterNodeView, index: Int64 =>
                    Column() {
                        Row() {
                            Text(item.address)
                                .fontSize(fsz(11))
                                .fontColor(UI_TOKENS.textPrimary)
                                .layoutWeight(1)
                            Text(item.role)
                                .fontSize(fsz(10))
                                .fontColor(UI_TOKENS.accent)
                        }
                        .width(100.percent)
                        Text(tf("overview.clusterSlots", [item.slots, item.master]))
                            .fontSize(fsz(9))
                            .fontColor(UI_TOKENS.textTertiary)
                            .maxLines(2)
                            .margin(top: 2)
                    }
                    .width(100.percent)
                    .padding(8)
                    .backgroundColor(UI_TOKENS.bgPage)
                    .borderRadius(8)
                    .margin(top: 6)
                    .alignItems(HorizontalAlign.Start)
                },
                keyGenerator: { item: ClusterNodeView, index: Int64 => "node-${item.id}-${item.role}" })
        }
        .width(100.percent)
        .margin(top: 16)
        .alignItems(HorizontalAlign.Start)
    }

    @Builder
    func emptyState() {
        Column() {
            Text(tr("top.dbLabel"))
                .fontSize(fsz(28))
                .fontColor(UI_TOKENS.textTertiary)
            Text(tr("conn.state.disconnected"))
                .fontSize(fsz(14))
                .fontColor(UI_TOKENS.textPrimary)
                .margin(top: 8)
            Text(tr("overview.emptyHint"))
                .fontSize(fsz(12))
                .fontColor(UI_TOKENS.textSecondary)
                .textAlign(TextAlign.Center)
                .lineHeight(18)
                .constraintSize(maxWidth: 360)
                .margin(top: 8)
        }
        .width(100.percent)
        .layoutWeight(1)
        .justifyContent(FlexAlign.Center)
        .alignItems(HorizontalAlign.Center)
        .padding(16)
    }

    func build() {
        Column() {
            Row() {
                Row() {
                    Text(this.headerLabel())
                        .fontSize(fsz(11))
                        .fontColor(UI_TOKENS.textSecondary)
                        .maxLines(1)
                        .textOverflow(TextOverflow.Ellipsis)
                        .layoutWeight(1)
                    Text(if (this.loading) { tr("overview.collecting") } else { tr("key.refresh") })
                        .fontSize(fsz(11))
                        .fontColor(UI_TOKENS.accent)
                        .onClick({ _ =>
                            if (!this.loading) {
                                this.onRefresh()
                            }
                        })
                }
                .width(100.percent)
                .constraintSize(maxWidth: 720)
                .padding(left: 12, right: 12)
                .alignItems(VerticalAlign.Center)
            }
            .width(100.percent)
            .height(38)
            .justifyContent(FlexAlign.Center)
            .alignItems(VerticalAlign.Center)

            if (!this.connected && this.status.size == 0) {
                this.emptyState()
            } else {
                Scroll() {
                    // 内容整体居中：Row 撑满内容区，内部 Column 限宽 720 后水平居中。
                    Row() {
                    Column() {
                        if (this.status.size > 0) {
                            Text(this.status)
                                .fontSize(fsz(10))
                                .fontColor(UI_TOKENS.warn)
                                .lineHeight(15)
                                .width(100.percent)
                        }
                        if (this.dbSize >= 0) {
                            Row() {
                                Column() {
                                    Text(tr("overview.currentKeys"))
                                        .fontSize(fsz(10))
                                        .fontColor(UI_TOKENS.textSecondary)
                                    Text(this.dbSize.toString())
                                        .fontSize(fsz(22))
                                        .fontWeight(FontWeight.Bold)
                                        .fontColor(UI_TOKENS.accent)
                                        .margin(top: 2)
                                }
                                .alignItems(HorizontalAlign.Start)
                                Text(this.dbBadgeRight())
                                    .fontSize(fsz(10))
                                    .fontColor(UI_TOKENS.textTertiary)
                                    .layoutWeight(1)
                                    .textAlign(TextAlign.End)
                            }
                            .width(100.percent)
                            .padding(left: 14, right: 14, top: 10, bottom: 10)
                            .backgroundColor(UI_TOKENS.accentWash)
                            .borderRadius(12)
                            .margin(top: 8)
                            .alignItems(VerticalAlign.Center)
                        }

                        if (this.version.size > 0) {
                            this.metricSection(tr("overview.identity"),
                                tr("overview.version"), this.version, this.mode,
                                tr("overview.role"), if (this.role.size > 0) { this.role } else { "—" },
                                tf("overview.port", [if (this.port.size > 0) { this.port } else { "—" }]),
                                tr("overview.uptime"), unknownText(this.uptimeSeconds) + " s", "uptime_in_seconds",
                                tr("overview.os"), if (this.os.size > 0) { this.os } else { "—" }, "os")
                            this.metricSection(tr("overview.memHit"),
                                tr("overview.usedMemory"), memoryText(this.usedMemory), "used_memory",
                                tr("overview.maxMemory"), maxMemoryText(this.maxMemory), "maxmemory",
                                tr("overview.fragmentation"), fragText(this.memFragmentation), "mem_fragmentation_ratio",
                                tr("overview.hitRate"), hitRateText(this.hitRate),
                                tf("overview.hitsMisses", [unknownText(this.hits), unknownText(this.misses)]))
                            this.trendChart()
                        }

                        if (this.keyspaces.size > 0 || !this.currentHasKeyspace()) {
                            this.keyspaceTable()
                        }

                        if (this.replicas >= 0 || this.rdbLastSave >= 0 || this.aofEnabled) {
                            this.persistRow()
                        }

                        if (this.clusterNodes.size > 0) {
                            this.clusterRows()
                        }
                    }
                    .width(100.percent)
                    .constraintSize(maxWidth: 720)
                    .padding(left: 12, right: 12, bottom: 24 + this.bottomInset)
                    .alignItems(HorizontalAlign.Start)
                    }
                    .width(100.percent)
                    .justifyContent(FlexAlign.Center)
                    .alignItems(VerticalAlign.Top)
                }
                .width(100.percent)
                .layoutWeight(1)
                .align(Alignment.TopStart)
            }
        }
        .width(100.percent)
        .height(100.percent)
        .alignItems(HorizontalAlign.Center)
        .backgroundColor(UI_TOKENS.bgSurface)
    }
}
