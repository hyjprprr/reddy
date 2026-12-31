package ohos_app_cangjie_entry.ui

import kit.ArkUI.*
import ohos.arkui.state_macro_manage.*
import ohos.arkui.state_management.AppStorage
import ohos.arkui.ui_context.{AnimatorDirection, AnimatorFill, AnimatorOptions, AnimatorResult}
import std.collection.ArrayList
import reddy_engine.{ConsumerGroup, PendingEntry, unreadTabLabel}

/**
 * 订阅 / Stream 工作台：
 * - 频道：订阅列表、消息流、近期发布三视图切换，底部为紧凑发布条。
 * - Stream：key 列表、条目时间线、加载更多与 XADD 追加。
 * 单栏结构按 ArkTS `PubSubPane` 的 phone 断点对齐。
 */
@Component
public class PubSubPane {
    @Prop
    var themeVersion: Int64
    @Prop
    var bottomInset: Int64
    /** 输入框聚焦/失焦：通知外壳收起 dock 并抬起底部操作栏。 */
    @Prop
    var onKeyboardActive: (Bool) -> Unit
    /** 滚轮选择器开合：通知外壳隐藏/恢复 dock，避免 dock 压住选择器。 */
    @Prop
    var onKeyPickerChange: (Bool) -> Unit
    /** 外壳 Esc 关闭滚轮选择器信号。 */
    @Prop
    @Watch[onClosePickerSignal]
    var closePickerSignal: Int64
    @Prop
    @Watch[onModeTabChanged]
    var tab: String
    @Prop
    var labels: ArrayList<String>
    @Prop
    var messages: ArrayList<String>
    /** 未读数由 vsync 轮询 AppStorage 搬运到 @State：@Prop/@StorageProp 在此不触发重建。 */
    @State
    var unreadCount: Int64 = 0
    @Prop
    var onOpenMessage: (Int64) -> Unit
    @Prop
    var onChannelViewChange: (String) -> Unit
    @Prop
    var channelInput: String
    @Prop
    var filterInput: String
    @Prop
    var patternMode: Bool
    @Prop
    var paused: Bool
    @Prop
    var pausedCount: Int64
    @Prop
    var status: String
    @Prop
    var streamKeyLabels: ArrayList<String>
    @Prop
    var streamKeyInput: String
    @Prop
    var streamSelected: String
    @Prop
    var streamEntries: ArrayList<String>
    @Prop
    var streamFields: String
    @Prop
    var streamStatus: String
    @Prop
    var streamCanMore: Bool
    @Prop
    @Watch[onStreamViewChanged]
    var streamView: String
    @Prop
    var groupInput: String
    @Prop
    var consumerInput: String
    @Prop
    var groupStatus: String
    @Prop
    var groups: ArrayList<ConsumerGroup>
    @Prop
    var pending: ArrayList<PendingEntry>
    @Prop
    var selectedGroup: String
    @Prop
    var pubChannel: String
    @Prop
    var pubPayload: String
    @Prop
    var pubReceipts: ArrayList<String>
    @Prop
    var onTab: (String) -> Unit
    @Prop
    var onInput: (String) -> Unit
    @Prop
    var onToggleMode: () -> Unit
    @Prop
    var onSubscribe: () -> Unit
    @Prop
    var onUnsubscribe: (Int64) -> Unit
    @Prop
    var onFilter: (String) -> Unit
    @Prop
    var onTogglePause: () -> Unit
    @Prop
    var onStreamKeyInput: (String) -> Unit
    @Prop
    var onLoadStreamKeys: () -> Unit
    @Prop
    var onSelectStream: (Int64) -> Unit
    @Prop
    var onStreamFields: (String) -> Unit
    @Prop
    var onXadd: () -> Unit
    @Prop
    var onLoadMoreStream: () -> Unit
    @Prop
    var onStreamView: (String) -> Unit
    @Prop
    var onGroupInput: (String) -> Unit
    @Prop
    var onConsumerInput: (String) -> Unit
    @Prop
    var onSelectGroup: (String) -> Unit
    @Prop
    var onCreateGroup: () -> Unit
    @Prop
    var onRefreshGroups: () -> Unit
    @Prop
    var onDestroyGroup: (String) -> Unit
    @Prop
    var onReadGroup: (Bool) -> Unit
    @Prop
    var onAckPending: (String) -> Unit
    @Prop
    var onClaimPending: (String) -> Unit
    @Prop
    var onPubChannel: (String) -> Unit
    @Prop
    var onPubPayload: (String) -> Unit
    @Prop
    var onPublish: () -> Unit

    /** 频道模式内的三视图：订阅 / 消息 / 已发布。 */
    @State
    @Watch[onChanViewChanged]
    var channelView: String = "subs"

    /** 消费组管理面板（建组 / 消费者 / 读消息）默认收起，组卡常驻。 */
    @State
    var manageOpen: Bool = false

    /** Stream key 底部滚轮选择器开关（点击“切换”或选择器条打开）。 */
    @State
    var keyPickerOpen: Bool = false

    /** 滚轮当前停留的 key 下标，点确认后生效。 */
    @State
    var pickerIndex: Int64 = 0

    @State
    var modePillX: Float64 = 0.0
    @State
    var modePillW: Float64 = 72.0
    @State
    var chanPillX: Float64 = 0.0
    @State
    var chanPillW: Float64 = 92.0
    @State
    var streamPillX: Float64 = 0.0
    @State
    var streamPillW: Float64 = 72.0

    private var unreadAnimator: ?AnimatorResult = None

    private func syncUnreadFromStorage(): Unit {
        match (AppStorage.get<Int64>("subUnread")) {
            case Some(value) =>
                if (this.unreadCount != value) {
                    this.unreadCount = value
                }
            case None => ()
        }
    }

    private func startUnreadPoll(): Unit {
        match (this.unreadAnimator) {
            case Some(_) => return
            case None => ()
        }
        try {
            let opts = AnimatorOptions(duration: 16, easing: "linear", delay: 0,
                fill: AnimatorFill.Forwards, direction: AnimatorDirection.Normal, iterations: -1,
                begin: 0.0, end: 1.0)
            let anim = getUIContext().createAnimator(opts)
            anim.onFrame = { _ => this.syncUnreadFromStorage() }
            anim.play()
            this.unreadAnimator = Some(anim)
        } catch (err: Exception) {
            this.unreadAnimator = None
        }
    }

    private func stopUnreadPoll(): Unit {
        match (this.unreadAnimator) {
            case Some(anim) =>
                try {
                    anim.cancel()
                } catch (err: Exception) {
                    ()
                }
                this.unreadAnimator = None
            case None => ()
        }
    }

    public func aboutToDisappear(): Unit {
        this.stopUnreadPoll()
    }

    public func aboutToAppear(): Unit {
        this.syncUnreadFromStorage()
        this.startUnreadPoll()
        this.onChannelViewChange(this.channelView)
        this.modePillX = this.pillSlotX(this.modeIndex(), this.modeSlotW())
        this.modePillW = this.modeSlotW()
        this.chanPillX = this.pillSlotX(this.chanIndex(), this.chanSlotW())
        this.chanPillW = this.chanSlotW()
        this.streamPillX = this.pillSlotX(this.streamIndex(), this.streamSlotW())
        this.streamPillW = this.streamSlotW()
    }

    private func pillSlotX(index: Int64, slotW: Float64): Float64 {
        return Float64(index) * (slotW + 4.0)
    }

    private func modeSlotW(): Float64 {
        return 72.0
    }

    private func chanSlotW(): Float64 {
        return 92.0
    }

    private func streamSlotW(): Float64 {
        return 72.0
    }

    private func modeIndex(): Int64 {
        return if (this.tab == "stream") { 1 } else { 0 }
    }

    private func chanIndex(): Int64 {
        if (this.channelView == "messages") {
            return 1
        }
        if (this.channelView == "published") {
            return 2
        }
        return 0
    }

    private func streamIndex(): Int64 {
        return if (this.streamView == "groups") { 1 } else { 0 }
    }

    /** 两段动画：先快速拉伸覆盖旧+新跨距，再阻尼收拢到目标槽位。 */
    private func stretchPill(curX: Float64, curW: Float64, targetX: Float64, targetW: Float64,
        apply: (Float64, Float64) -> Unit): Unit {
        let curRight = curX + curW
        let newRight = targetX + targetW
        let sL = if (curX < targetX) { curX } else { targetX }
        let sR = if (curRight > newRight) { curRight } else { newRight }
        let settle = { => getUIContext().animateTo(AnimateParam(duration: 320, curve: Curve.Friction), { => apply(targetX, targetW) }) }
        getUIContext().animateTo(
            AnimateParam(duration: 110, curve: Curve.FastOutSlowIn, onFinish: Some(settle)),
            { => apply(sL, sR - sL) }
        )
    }

    func onModeTabChanged(): Unit {
        this.stretchPill(this.modePillX, this.modePillW,
            this.pillSlotX(this.modeIndex(), this.modeSlotW()), this.modeSlotW(),
            { x, w => this.modePillX = x
                this.modePillW = w })
    }

    func onChanViewChanged(): Unit {
        this.stretchPill(this.chanPillX, this.chanPillW,
            this.pillSlotX(this.chanIndex(), this.chanSlotW()), this.chanSlotW(),
            { x, w => this.chanPillX = x
                this.chanPillW = w })
    }

    func onStreamViewChanged(): Unit {
        this.stretchPill(this.streamPillX, this.streamPillW,
            this.pillSlotX(this.streamIndex(), this.streamSlotW()), this.streamSlotW(),
            { x, w => this.streamPillX = x
                this.streamPillW = w })
    }

    func onClosePickerSignal(): Unit {
        if (this.keyPickerOpen) {
            this.keyPickerOpen = false
            this.onKeyPickerChange(false)
        }
    }

    @Builder
    func modeTab(label: String, mode: String) {
        Text(label)
            .fontSize(fsz(12))
            .fontColor(if (this.tab == mode) { UI_TOKENS.accent } else { UI_TOKENS.textSecondary })
            .width(this.modeSlotW())
            .height(30)
            .textAlign(TextAlign.Center)
            .onClick({ _ => this.onTab(mode) })
    }

    @Builder
    func modeTabs() {
        Row() {
            Stack(alignContent: Alignment.TopStart) {
                Column()
                    .width(this.modePillW)
                    .height(30)
                    .borderRadius(15)
                    .backgroundColor(UI_TOKENS.accentWash)
                    .border(width: 1, color: UI_TOKENS.accentBorder, radius: 15)
                    .offset(x: this.modePillX, y: 0.0)
                Row(space: 4.0) {
                    this.modeTab("频道", "sub")
                    this.modeTab("Stream", "stream")
                }
            }
        }
        .width(100.percent)
        .padding(left: 12, right: 12, top: 8, bottom: 8)
        .backgroundColor(UI_TOKENS.bgSurfaceTertiary)
    }

    @Builder
    func channelTab(label: String, view: String) {
        Text(label)
            .fontSize(fsz(11))
            .fontColor(if (this.channelView == view) { UI_TOKENS.accent } else { UI_TOKENS.textSecondary })
            .width(this.chanSlotW())
            .height(30)
            .textAlign(TextAlign.Center)
            .onClick({ _ =>
                this.channelView = view
                this.onChannelViewChange(view)
            })
    }

    /** 未读页签独立成无参 @Builder：文本在构建体内求值，随 @State unreadCount 刷新。 */
    @Builder
    func unreadTab() {
        Text(unreadTabLabel(this.unreadCount))
            .fontSize(fsz(11))
            .fontColor(if (this.channelView == "messages") { UI_TOKENS.accent } else { UI_TOKENS.textSecondary })
            .width(this.chanSlotW())
            .height(30)
            .textAlign(TextAlign.Center)
            .onClick({ _ =>
                this.channelView = "messages"
                this.onChannelViewChange("messages")
            })
    }

    @Builder
    func channelTabs() {
        Row() {
            Stack(alignContent: Alignment.TopStart) {
                Column()
                    .width(this.chanPillW)
                    .height(30)
                    .borderRadius(15)
                    .backgroundColor(UI_TOKENS.accentWash)
                    .border(width: 1, color: UI_TOKENS.accentBorder, radius: 15)
                    .offset(x: this.chanPillX, y: 0.0)
                Row(space: 4.0) {
                this.channelTab("订阅", "subs")
                this.unreadTab()
                    this.channelTab("已发布 (${this.pubReceipts.size})", "published")
                }
            }
        }
        .width(100.percent)
        .padding(left: 12, right: 12, top: 6, bottom: 6)
        .backgroundColor(UI_TOKENS.bgSurface)
    }

    @Builder
    func subscriptionColumn() {
        Column() {
            Text("订阅 (${this.labels.size})")
                .fontSize(fsz(12))
                .fontColor(UI_TOKENS.textSecondary)
                .width(100.percent)
                .padding(left: 12, right: 12, top: 10, bottom: 6)

            Row() {
                Text(if (this.patternMode) { "模式" } else { "精确" })
                    .fontSize(fsz(11))
                    .fontColor(UI_TOKENS.accent)
                    .padding(left: 8, right: 8, top: 4, bottom: 4)
                    .backgroundColor(UI_TOKENS.accentWash)
                    .borderRadius(8)
                    .onClick({ _ => this.onToggleMode() })
                TextInput(placeholder: if (this.patternMode) { "模式 sensor:*" } else { "频道名" },
                    text: this.channelInput)
                    .fontSize(fsz(12))
                    .fontColor(UI_TOKENS.textPrimary)
                    .placeholderColor(UI_TOKENS.textTertiary)
                    .height(36)
                    .layoutWeight(1)
                    .margin(left: 8)
                    .backgroundColor(UI_TOKENS.bgSurfaceTertiary)
                    .borderRadius(8)
                    .onTouch({ event =>
                        if (event.eventType == TouchType.Down) {
                            this.onKeyboardActive(true)
                        }
                    })
                    .onFocus({ => this.onKeyboardActive(true) })
                    .onBlur({ => this.onKeyboardActive(false) })
                    .onChange({ value => this.onInput(value) })
                    .onSubmit({ _ => this.onSubscribe() })
                Text("+")
                    .fontSize(fsz(16))
                    .fontColor(UI_TOKENS.accent)
                    .padding(left: 10, right: 6)
                    .onClick({ _ => this.onSubscribe() })
            }
            .width(100.percent)
            .padding(left: 12, right: 12, bottom: 8)
            .alignItems(VerticalAlign.Center)

            Text(if (this.status.size > 0) { this.status } else { "未连接订阅" })
                .fontSize(fsz(10))
                .fontColor(UI_TOKENS.textSecondary)
                .width(100.percent)
                .maxLines(2)
                .padding(left: 12, right: 12, bottom: 6)

            List() {
                ForEach(this.labels,
                    itemGenerator: { item: String, index: Int64 =>
                        ListItem() {
                            Row() {
                                Column() {
                                    Text(item)
                                        .fontSize(fsz(12))
                                        .fontColor(UI_TOKENS.textPrimary)
                                    Text(if (this.patternMode) { "模式订阅" } else { "精确频道" })
                                        .fontSize(fsz(10))
                                        .fontColor(UI_TOKENS.textTertiary)
                                        .margin(top: 2)
                                }
                                .layoutWeight(1)
                                .alignItems(HorizontalAlign.Start)
                                Text("✕")
                                    .fontSize(fsz(12))
                                    .fontColor(UI_TOKENS.textTertiary)
                                    .padding(8)
                                    .onClick({ _ => this.onUnsubscribe(index) })
                            }
                            .width(100.percent)
                            .padding(left: 12, right: 8, top: 8, bottom: 8)
                        }
                    },
                    keyGenerator: { item: String, index: Int64 => "sub-${index}-${item}" })
            }
            .width(100.percent)
            .layoutWeight(1)
            .alignListItem(ListItemAlign.Start)
        }
        .width(100.percent)
        .height(100.percent)
        .backgroundColor(UI_TOKENS.bgSurface)
        .alignItems(HorizontalAlign.Start)
    }

    @Builder
    func messageColumn() {
        Column() {
            Row() {
                Text("消息流 (${this.messages.size})")
                    .fontSize(fsz(12))
                    .fontColor(UI_TOKENS.textSecondary)
                    .layoutWeight(1)
                Text(if (this.paused) { "已暂停" } else { "跟随中" })
                    .fontSize(fsz(11))
                    .fontColor(if (this.paused) { UI_TOKENS.warn } else { UI_TOKENS.success })
                    .onClick({ _ => this.onTogglePause() })
            }
            .width(100.percent)
            .padding(left: 12, right: 12, top: 10, bottom: 6)
            .alignItems(VerticalAlign.Center)

            Row() {
                TextInput(placeholder: "按频道或内容过滤", text: this.filterInput)
                    .fontSize(fsz(12))
                    .fontColor(UI_TOKENS.textPrimary)
                    .placeholderColor(UI_TOKENS.textTertiary)
                    .height(36)
                    .layoutWeight(1)
                    .backgroundColor(UI_TOKENS.bgSurfaceTertiary)
                    .borderRadius(8)
                    .onTouch({ event =>
                        if (event.eventType == TouchType.Down) {
                            this.onKeyboardActive(true)
                        }
                    })
                    .onFocus({ => this.onKeyboardActive(true) })
                    .onBlur({ => this.onKeyboardActive(false) })
                    .onChange({ value => this.onFilter(value) })
            }
            .width(100.percent)
            .padding(left: 12, right: 12, bottom: 8)

            Text(if (this.paused) {
                "已暂停展示 · 新增 ${this.pausedCount} 条"
            } else {
                this.status
            })
                .fontSize(fsz(10))
                .fontColor(UI_TOKENS.textTertiary)
                .width(100.percent)
                .padding(left: 12, right: 12, bottom: 6)

            List() {
                ForEach(this.messages,
                    itemGenerator: { item: String, index: Int64 =>
                        ListItem() {
                            Text(item)
                                .fontSize(fsz(12))
                                .fontColor(UI_TOKENS.textPrimary)
                                .width(100.percent)
                                .textAlign(TextAlign.Start)
                                .padding(left: 12, right: 12, top: 8, bottom: 8)
                                .onClick({ _ => this.onOpenMessage(index) })
                        }
                    },
                    keyGenerator: { item: String, index: Int64 => "msg-${index}-${item}" })
            }
            .width(100.percent)
            .layoutWeight(1)
            .alignListItem(ListItemAlign.Start)
        }
        .width(100.percent)
        .height(100.percent)
        .backgroundColor(UI_TOKENS.bgSurface)
    }

    @Builder
    func publishedColumn() {
        Column() {
            Text("近期发布")
                .fontSize(fsz(12))
                .fontColor(UI_TOKENS.textSecondary)
                .width(100.percent)
                .padding(left: 12, right: 12, top: 10, bottom: 6)
            List() {
                ForEach(this.pubReceipts,
                    itemGenerator: { item: String, index: Int64 =>
                        ListItem() {
                            Text(item)
                                .fontSize(fsz(11))
                                .fontColor(UI_TOKENS.textPrimary)
                                .width(100.percent)
                                .maxLines(2)
                                .textOverflow(TextOverflow.Ellipsis)
                                .padding(left: 12, right: 12, top: 8, bottom: 8)
                        }
                    },
                    keyGenerator: { item: String, index: Int64 => "pub-${index}-${item}" })
            }
            .width(100.percent)
            .layoutWeight(1)
            .alignListItem(ListItemAlign.Start)
        }
        .width(100.percent)
        .height(100.percent)
        .backgroundColor(UI_TOKENS.bgSurface)
    }

    @Builder
    func compactPublishBar() {
        Row() {
            TextInput(placeholder: "频道", text: this.pubChannel)
                .fontSize(fsz(12))
                .fontColor(UI_TOKENS.textPrimary)
                .height(36)
                .width(96)
                .placeholderColor(UI_TOKENS.textTertiary)
                .backgroundColor(UI_TOKENS.bgSurfaceTertiary)
                .borderRadius(8)
                .onTouch({ event =>
                    if (event.eventType == TouchType.Down) {
                        this.onKeyboardActive(true)
                    }
                })
                .onFocus({ => this.onKeyboardActive(true) })
                .onBlur({ => this.onKeyboardActive(false) })
                .onChange({ value => this.onPubChannel(value) })
            TextInput(placeholder: "消息内容", text: this.pubPayload)
                .fontSize(fsz(12))
                .fontColor(UI_TOKENS.textPrimary)
                .height(36)
                .layoutWeight(1)
                .margin(left: 8)
                .placeholderColor(UI_TOKENS.textTertiary)
                .backgroundColor(UI_TOKENS.bgSurfaceTertiary)
                .borderRadius(8)
                .onTouch({ event =>
                    if (event.eventType == TouchType.Down) {
                        this.onKeyboardActive(true)
                    }
                })
                .onFocus({ => this.onKeyboardActive(true) })
                .onBlur({ => this.onKeyboardActive(false) })
                .onChange({ value => this.onPubPayload(value) })
                .onSubmit({ _ => this.onPublish() })
            Button("发布")
                .fontSize(fsz(11))
                .height(36)
                .width(60)
                .margin(left: 8)
                .backgroundColor(UI_TOKENS.accent)
                .fontColor(0xFFFFFFFF)
                .borderRadius(8)
                .onClick({ _ => this.onPublish() })
        }
        .width(100.percent)
        .alignItems(VerticalAlign.Center)
        .padding(left: 12, right: 12, top: 12, bottom: 8 + this.bottomInset)
        .backgroundColor(UI_TOKENS.bgSurface)
        .borderWidth(EdgeWidths(top: 1))
        .borderColor(UI_TOKENS.border)
    }

    @Builder
    func channelMode() {
        Column() {
            this.channelTabs()
            if (this.channelView == "subs") {
                Column() {
                    this.subscriptionColumn()
                }
                .layoutWeight(1)
            } else if (this.channelView == "messages") {
                Column() {
                    this.messageColumn()
                }
                .layoutWeight(1)
            } else {
                Column() {
                    this.publishedColumn()
                }
                .layoutWeight(1)
            }
            this.compactPublishBar()
        }
        .width(100.percent)
        .layoutWeight(1)
    }

    @Builder
    func streamTab(label: String, view: String) {
        Text(label)
            .fontSize(fsz(12))
            .fontColor(if (this.streamView == view) { UI_TOKENS.accent } else { UI_TOKENS.textSecondary })
            .width(this.streamSlotW())
            .height(30)
            .textAlign(TextAlign.Center)
            .onClick({ _ => this.onStreamView(view) })
    }

    @Builder
    func streamTabs() {
        Row() {
            Stack(alignContent: Alignment.TopStart) {
                Column()
                    .width(this.streamPillW)
                    .height(30)
                    .borderRadius(15)
                    .backgroundColor(UI_TOKENS.accentWash)
                    .border(width: 1, color: UI_TOKENS.accentBorder, radius: 15)
                    .offset(x: this.streamPillX, y: 0.0)
                Row(space: 4.0) {
                    this.streamTab("时间线", "timeline")
                    this.streamTab("消费组", "groups")
                }
            }
        }
        .width(100.percent)
        .margin(top: 6)
    }

    @Builder
    func groupCard(group: ConsumerGroup) {
        Column() {
            Row() {
                Text(group.name)
                    .fontSize(fsz(12))
                    .fontFamily("HarmonyOS Sans Mono")
                    .fontColor(if (this.selectedGroup == group.name) { UI_TOKENS.accent } else { UI_TOKENS.textPrimary })
                    .maxLines(1)
                    .textOverflow(TextOverflow.Ellipsis)
                    .layoutWeight(1)
                Text("lag " + group.lagText())
                    .fontSize(fsz(10))
                    .fontColor(UI_TOKENS.textSecondary)
            }
            .width(100.percent)
            .alignItems(VerticalAlign.Center)

            Row() {
                Text("消费者 ${group.consumers} · pending ${group.pending}")
                    .fontSize(fsz(10))
                    .fontColor(UI_TOKENS.textTertiary)
                    .layoutWeight(1)
                Text("删除")
                    .fontSize(fsz(10))
                    .fontColor(UI_TOKENS.danger)
                    .padding(left: 8)
                    .onClick({ _ => this.onDestroyGroup(group.name) })
            }
            .width(100.percent)
            .margin(top: 4)
            .alignItems(VerticalAlign.Center)

            if (this.selectedGroup == group.name && this.pending.size > 0) {
                Column() {
                    ForEach(this.pending,
                        itemGenerator: { p: PendingEntry, index: Int64 =>
                            Row() {
                                Column() {
                                    Text(p.id)
                                        .fontSize(fsz(11))
                                        .fontFamily("HarmonyOS Sans Mono")
                                        .fontColor(UI_TOKENS.textPrimary)
                                    Text(p.consumer + " · " + p.idleText() + " · " + p.deliveries.toString() + " 次")
                                        .fontSize(fsz(9))
                                        .fontColor(UI_TOKENS.textTertiary)
                                        .margin(top: 2)
                                }
                                .layoutWeight(1)
                                .alignItems(HorizontalAlign.Start)
                                Text("认领")
                                    .fontSize(fsz(11))
                                    .fontColor(UI_TOKENS.warn)
                                    .padding(left: 8)
                                    .onClick({ _ => this.onClaimPending(p.id) })
                                Text("XACK")
                                    .fontSize(fsz(11))
                                    .fontColor(UI_TOKENS.accent)
                                    .padding(left: 8)
                                    .onClick({ _ => this.onAckPending(p.id) })
                            }
                            .width(100.percent)
                            .padding(top: 6, bottom: 6)
                            .alignItems(VerticalAlign.Center)
                        },
                        keyGenerator: { p: PendingEntry, index: Int64 =>
                            "${p.id}:${p.consumer}:${p.deliveries}:${p.idleMs}"
                        })
                }
                .width(100.percent)
                .padding(left: 8, right: 8, top: 4, bottom: 4)
                .margin(top: 6)
                .backgroundColor(UI_TOKENS.bgSurfaceTertiary)
                .borderRadius(8)
                .alignItems(HorizontalAlign.Start)
            }
        }
        .width(100.percent)
        .padding(left: 12, right: 12, top: 8, bottom: 8)
        .alignItems(HorizontalAlign.Start)
        .onClick({ _ => this.onSelectGroup(group.name) })
    }

    @Builder
    func groupPanel() {
        Column() {
            Row() {
                Text("消费组 (${this.groups.size})")
                    .fontSize(fsz(12))
                    .fontColor(UI_TOKENS.textSecondary)
                    .layoutWeight(1)
                Text("刷新")
                    .fontSize(fsz(11))
                    .fontColor(UI_TOKENS.accent)
                    .padding(left: 12)
                    .onClick({ _ => this.onRefreshGroups() })
                Text(if (this.manageOpen) { "收起" } else { "管理" })
                    .fontSize(fsz(11))
                    .fontColor(UI_TOKENS.accent)
                    .padding(left: 12)
                    .onClick({ _ => this.manageOpen = !this.manageOpen })
            }
            .width(100.percent)
            .padding(left: 12, right: 12, top: 10, bottom: 6)
            .alignItems(VerticalAlign.Center)

            if (this.groupStatus.size > 0) {
                Text(this.groupStatus)
                    .fontSize(fsz(10))
                    .fontColor(UI_TOKENS.textSecondary)
                    .width(100.percent)
                    .maxLines(2)
                    .padding(left: 12, right: 12, bottom: 6)
            }

            if (this.manageOpen) {
                Column() {
                    Row() {
                        TextInput(placeholder: "新消费组名", text: this.groupInput)
                            .fontSize(fsz(12))
                            .fontColor(UI_TOKENS.textPrimary)
                            .placeholderColor(UI_TOKENS.textTertiary)
                            .height(34)
                            .layoutWeight(1)
                            .backgroundColor(UI_TOKENS.bgSurface)
                            .borderRadius(8)
                            .onTouch({ event =>
                                if (event.eventType == TouchType.Down) {
                                    this.onKeyboardActive(true)
                                }
                            })
                            .onFocus({ => this.onKeyboardActive(true) })
                            .onBlur({ => this.onKeyboardActive(false) })
                            .onChange({ value => this.onGroupInput(value) })
                        Text("建组")
                            .fontSize(fsz(11))
                            .fontColor(UI_TOKENS.accent)
                            .padding(left: 8)
                            .onClick({ _ => this.onCreateGroup() })
                    }
                    .width(100.percent)
                    .padding(left: 12, right: 12, bottom: 6)
                    .margin(top: 4)
                    .alignItems(VerticalAlign.Center)

                    Row() {
                        TextInput(placeholder: "消费者", text: this.consumerInput)
                            .fontSize(fsz(12))
                            .fontColor(UI_TOKENS.textPrimary)
                            .placeholderColor(UI_TOKENS.textTertiary)
                            .height(34)
                            .layoutWeight(1)
                            .backgroundColor(UI_TOKENS.bgSurface)
                            .borderRadius(8)
                            .onTouch({ event =>
                                if (event.eventType == TouchType.Down) {
                                    this.onKeyboardActive(true)
                                }
                            })
                            .onFocus({ => this.onKeyboardActive(true) })
                            .onBlur({ => this.onKeyboardActive(false) })
                            .onChange({ value => this.onConsumerInput(value) })
                        Text("读新")
                            .fontSize(fsz(11))
                            .fontColor(UI_TOKENS.accent)
                            .padding(left: 8)
                            .onClick({ _ => this.onReadGroup(true) })
                        Text("读pending")
                            .fontSize(fsz(11))
                            .fontColor(UI_TOKENS.accent)
                            .padding(left: 8)
                            .onClick({ _ => this.onReadGroup(false) })
                    }
                    .width(100.percent)
                    .padding(left: 12, right: 12, bottom: 8)
                    .margin(top: 4)
                    .alignItems(VerticalAlign.Center)
                }
                .width(100.percent)
                .backgroundColor(UI_TOKENS.bgSurfaceTertiary)
                .alignItems(HorizontalAlign.Start)
            }

            Scroll() {
                Column() {
                    if (this.groups.size == 0) {
                        Text("暂无消费组，点右上「管理」创建")
                            .fontSize(fsz(11))
                            .fontColor(UI_TOKENS.textTertiary)
                            .width(100.percent)
                            .textAlign(TextAlign.Center)
                            .padding(top: 24)
                    } else {
                        ForEach(this.groups,
                            itemGenerator: { g: ConsumerGroup, index: Int64 =>
                                Column() {
                                    this.groupCard(g)
                                    Column()
                                        .width(100.percent)
                                        .height(1)
                                        .backgroundColor(UI_TOKENS.border)
                                }
                                .width(100.percent)
                            },
                            keyGenerator: { g: ConsumerGroup, index: Int64 =>
                                "${g.name}:${g.consumers}:${g.pending}:${g.lag}:${this.selectedGroup}:${this.pending.size}"
                            })
                    }
                }
                .width(100.percent)
                .alignItems(HorizontalAlign.Start)
            }
            .width(100.percent)
            .layoutWeight(1)
            .margin(top: 2)
            .align(Alignment.TopStart)
        }
        .width(100.percent)
        .layoutWeight(1)
        .alignItems(HorizontalAlign.Start)
    }

    func streamEntryHead(line: String): String {
        let parts = line.split("  ")
        if (parts.size > 0) {
            return parts[0]
        }
        return line
    }

    func streamEntryTail(line: String): String {
        let parts = line.split("  ")
        if (parts.size > 1) {
            return parts[1]
        }
        return ""
    }

    @Builder
    func streamBody() {
        Column() {
            Row() {
                Column() {
                    Text(if (this.streamSelected.size > 0) { this.streamSelected } else { "选择 stream key" })
                        .fontSize(fsz(16))
                        .fontColor(if (this.streamSelected.size > 0) { UI_TOKENS.textPrimary } else { UI_TOKENS.accent })
                        .maxLines(1)
                        .textOverflow(TextOverflow.Ellipsis)
                    Text("${this.streamKeyLabels.size} 个 key")
                        .fontSize(fsz(11))
                        .fontColor(UI_TOKENS.textTertiary)
                        .margin(top: 2)
                }
                .layoutWeight(1)
                .alignItems(HorizontalAlign.Start)
                .onClick({ _ => this.openStreamPicker() })
                Text("切换")
                    .fontSize(fsz(12))
                    .fontColor(UI_TOKENS.accent)
                    .padding(8)
                    .onClick({ _ => this.openStreamPicker() })
            }
            .width(100.percent)
            .padding(top: 8, bottom: 8)
            .alignItems(VerticalAlign.Center)

            Text(if (this.streamStatus.size > 0) {
                this.streamStatus
            } else {
                "发现 ${this.streamKeyLabels.size} 个 stream key"
            })
                .fontSize(fsz(11))
                .fontColor(UI_TOKENS.textTertiary)
                .maxLines(2)

            this.streamTabs()

            if (this.streamView == "groups") {
                this.groupPanel()
            } else {
            Row() {
                Text("时间线 (${this.streamEntries.size})")
                    .fontSize(fsz(12))
                    .fontColor(if (this.streamSelected.size > 0) { UI_TOKENS.accent } else { UI_TOKENS.textSecondary })
                    .layoutWeight(1)
                Text(if (this.streamCanMore) { "加载更多" } else { "定时跟随" })
                    .fontSize(fsz(11))
                    .fontColor(if (this.streamCanMore) { UI_TOKENS.accent } else { UI_TOKENS.textTertiary })
                    .onClick({ _ =>
                        if (this.streamCanMore) {
                            this.onLoadMoreStream()
                        }
                    })
            }
            .width(100.percent)
            .padding(top: 10, bottom: 6)
            .alignItems(VerticalAlign.Center)

            Row() {
                TextInput(placeholder: "追加字段，例如 f1=v1 f2=v2", text: this.streamFields)
                    .fontSize(fsz(11))
                    .fontColor(UI_TOKENS.textPrimary)
                    .placeholderColor(UI_TOKENS.textTertiary)
                    .height(32)
                    .layoutWeight(1)
                    .backgroundColor(UI_TOKENS.bgSurfaceTertiary)
                    .borderRadius(8)
                    .onTouch({ event =>
                        if (event.eventType == TouchType.Down) {
                            this.onKeyboardActive(true)
                        }
                    })
                    .onFocus({ => this.onKeyboardActive(true) })
                    .onBlur({ => this.onKeyboardActive(false) })
                    .onChange({ value => this.onStreamFields(value) })
            }
            .width(100.percent)

            List() {
                ForEach(this.streamEntries,
                    itemGenerator: { item: String, index: Int64 =>
                        ListItem() {
                            Column(space: 2) {
                                Text(this.streamEntryHead(item))
                                    .fontSize(fsz(10))
                                    .fontFamily("HarmonyOS Sans Mono")
                                    .fontColor(UI_TOKENS.textTertiary)
                                    .width(100.percent)
                                    .textAlign(TextAlign.Start)
                                Text(this.streamEntryTail(item))
                                    .fontSize(fsz(12))
                                    .fontColor(UI_TOKENS.textPrimary)
                                    .width(100.percent)
                                    .textAlign(TextAlign.Start)
                            }
                            .width(100.percent)
                            .alignItems(HorizontalAlign.Start)
                            .padding(top: 6, bottom: 6)
                        }
                    },
                    keyGenerator: { item: String, index: Int64 => "se-${index}-${item}" })
                if (this.streamCanMore) {
                    ListItem() {
                        Button("加载更多")
                            .fontSize(fsz(11))
                            .height(32)
                            .width(100.percent)
                            .backgroundColor(UI_TOKENS.bgSurface)
                            .fontColor(UI_TOKENS.textSecondary)
                            .borderRadius(8)
                            .onClick({ _ => this.onLoadMoreStream() })
                    }
                    .margin(bottom: 4)
                }
            }
            .width(100.percent)
            .layoutWeight(1)
            .alignListItem(ListItemAlign.Start)
            .margin(top: 6)
            }

            Row() {
                Column(space: 2) {
                    Text("stream key")
                        .fontSize(fsz(9))
                        .fontColor(UI_TOKENS.textTertiary)
                    TextInput(placeholder: "stream key", text: this.streamKeyInput)
                        .fontSize(fsz(12))
                        .fontColor(UI_TOKENS.textPrimary)
                        .placeholderColor(UI_TOKENS.textTertiary)
                        .height(34)
                        .width(100.percent)
                        .backgroundColor(UI_TOKENS.bgSurfaceTertiary)
                        .borderRadius(8)
                        .onTouch({ event =>
                            if (event.eventType == TouchType.Down) {
                                this.onKeyboardActive(true)
                            }
                        })
                        .onFocus({ => this.onKeyboardActive(true) })
                        .onBlur({ => this.onKeyboardActive(false) })
                        .onChange({ value => this.onStreamKeyInput(value) })
                }
                .layoutWeight(1)
                .alignItems(HorizontalAlign.Start)
                Button("追加")
                    .fontSize(fsz(11))
                    .height(34)
                    .width(64)
                    .margin(left: 8)
                    .backgroundColor(UI_TOKENS.accent)
                    .fontColor(0xFFFFFFFF)
                    .borderRadius(8)
                    .onClick({ _ => this.onXadd() })
            }
            .width(100.percent)
            .padding(top: 8)
            .alignItems(VerticalAlign.Bottom)
        }
        .width(100.percent)
        .layoutWeight(1)
        .padding(top: 12, right: 20, bottom: 14 + this.bottomInset, left: 20)
        .alignItems(HorizontalAlign.Start)
    }

    private func openStreamPicker(): Unit {
        var idx: Int64 = 0
        var i: Int64 = 0
        while (i < this.streamKeyLabels.size) {
            let label = this.streamKeyLabels[i]
            if (this.streamSelected.size > 0 && label.size > this.streamSelected.size
                && label[..this.streamSelected.size] == this.streamSelected) {
                idx = i
            }
            i += 1
        }
        this.pickerIndex = idx
        FocusControl.requestFocus("pub-picker-blur-anchor")
        this.keyPickerOpen = true
        this.onKeyPickerChange(true)
        this.onLoadStreamKeys()
    }

    private func closeStreamPicker(): Unit {
        if (this.keyPickerOpen) {
            this.keyPickerOpen = false
            this.onKeyPickerChange(false)
        }
    }

    private func confirmStreamPicker(): Unit {
        if (this.pickerIndex >= 0 && this.pickerIndex < this.streamKeyLabels.size) {
            this.onSelectStream(this.pickerIndex)
        }
        this.closeStreamPicker()
    }

    /** 底部滚轮选择器：遮罩 + 从底部升起的圆角面板，滚轮选 Stream key。 */
    @Builder
    func keyPickerOverlay() {
        Stack(alignContent: Alignment.Bottom) {
            Text("")
                .width(100.percent)
                .height(100.percent)
                .backgroundColor(0x66000000)
                .onClick({ _ => this.closeStreamPicker() })

            Column() {
                Row()
                    .width(36)
                    .height(4)
                    .borderRadius(2)
                    .backgroundColor(UI_TOKENS.border)
                    .margin(top: 10)

                Row() {
                    Text("取消")
                        .fontSize(fsz(14))
                        .fontColor(UI_TOKENS.textSecondary)
                        .padding(left: 12, right: 12, top: 8, bottom: 8)
                        .onClick({ _ => this.closeStreamPicker() })
                    Text("选择 Stream")
                        .fontSize(fsz(14))
                        .fontWeight(FontWeight.Medium)
                        .fontColor(UI_TOKENS.textPrimary)
                        .layoutWeight(1)
                        .textAlign(TextAlign.Center)
                    Text("打开")
                        .fontSize(fsz(14))
                        .fontColor(if (this.streamKeyLabels.size > 0) {
                            UI_TOKENS.accent
                        } else {
                            UI_TOKENS.textTertiary
                        })
                        .padding(left: 12, right: 12, top: 8, bottom: 8)
                        .onClick({ _ => this.confirmStreamPicker() })
                }
                .width(100.percent)
                .padding(left: 8, right: 8, top: 6, bottom: 4)
                .alignItems(VerticalAlign.Center)

                if (this.streamKeyLabels.size == 0) {
                    Text("暂无 stream key")
                        .fontSize(fsz(13))
                        .fontColor(UI_TOKENS.textTertiary)
                        .width(100.percent)
                        .textAlign(TextAlign.Center)
                        .padding(top: 40, bottom: 48)
                } else {
                    Scroll() {
                        Column() {
                            ForEach(this.streamKeyLabels,
                                itemGenerator: { label: String, index: Int64 =>
                                    Text(label)
                                        .fontSize(fsz(14))
                                        .fontColor(if (this.pickerIndex == index) { UI_TOKENS.accent } else { UI_TOKENS.textSecondary })
                                        .width(100.percent)
                                        .height(44)
                                        .textAlign(TextAlign.Center)
                                        .borderRadius(10)
                                        .backgroundColor(if (this.pickerIndex == index) { UI_TOKENS.accentWash } else { Color.Transparent })
                                        .onClick({ _ => this.pickerIndex = index })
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
            .borderRadius(20)
            .padding(bottom: 8)
            .alignItems(HorizontalAlign.Center)
            .shadow(radius: 24.0, color: 0x33000000, offsetX: 0.0, offsetY: 8.0)
        }
        .width(100.percent)
        .height(100.percent)
    }

    func build() {
        Stack(alignContent: Alignment.Center) {
            Column() {
                this.modeTabs()
                if (this.tab == "sub") {
                    this.channelMode()
                } else {
                    this.streamBody()
                }
            }
            .width(100.percent)
            .height(100.percent)
            .alignItems(HorizontalAlign.Start)
            .backgroundColor(UI_TOKENS.bgPage)

            Text("")
                .id("pub-picker-blur-anchor")
                .focusable(true)
                .width(1)
                .height(1)
                .opacity(0.0)

            if (this.keyPickerOpen) {
                this.keyPickerOverlay()
            }
        }
        .width(100.percent)
        .height(100.percent)
        .backgroundColor(UI_TOKENS.bgPage)
    }
}
