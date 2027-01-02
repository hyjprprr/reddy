package reddy_engine

import reddy_engine.i18n.tr

/**
 * 断点与布局形态。
 * 只做纯计算：给定窗口宽度与当前处于单栏栈的第几层，返回该显示哪几栏。
 * 判断逻辑全部在 planFor 里，单测能覆盖 600/840 两个边界而不用起模拟器。
 */
public const BP_COMPACT: String = "compact"
public const BP_MEDIUM: String = "medium"
public const BP_EXPANDED: String = "expanded"

/** 双栏起点：600vp 是平板竖屏的典型宽度。 */
public const BP_MEDIUM_MIN: Float64 = 600.0
/** 三栏起点。 */
public const BP_EXPANDED_MIN: Float64 = 840.0

public const PANE_CONNS_MIN: Float64 = 168.0
public const PANE_CONNS_MAX: Float64 = 320.0
public const PANE_KEYS_MIN: Float64 = 220.0
public const PANE_KEYS_MAX: Float64 = 480.0
public const PANE_VALUE_MIN: Float64 = 320.0

public const SCREEN_CONNS: String = "conns"
public const SCREEN_KEYS: String = "keys"
public const SCREEN_VALUE: String = "value"
public const SCREEN_PUBSUB: String = "pubsub"
public const PUBSUB_SEG_CHANNEL: String = "channel"
public const PUBSUB_SEG_STREAM: String = "stream"

public func breakpointOf(widthVp: Float64): String {
    if (widthVp < BP_MEDIUM_MIN) {
        return BP_COMPACT
    }
    if (widthVp < BP_EXPANDED_MIN) {
        return BP_MEDIUM
    }
    return BP_EXPANDED
}

/** 断点的中文说明，用于自检与调试面板展示。 */
public func breakpointLabel(breakpoint: String): String {
    if (breakpoint == BP_COMPACT) {
        return tr("layout.one")
    }
    if (breakpoint == BP_MEDIUM) {
        return tr("layout.two")
    }
    return tr("layout.three")
}

public class LayoutPlan {
    public var breakpoint: String = BP_COMPACT
    /** 可见栏数，单栏时恒为 1。 */
    public var columns: Int64 = 1
    public var showConns: Bool = false
    public var showKeys: Bool = false
    public var showValue: Bool = false
    /** 连接列表是否只能以抽屉形式打开（双栏）。 */
    public var connsAsDrawer: Bool = false
    /** 分隔条是否可拖拽（仅三栏）。 */
    public var splittable: Bool = false
    /** 侧边轨是否带文字标签。 */
    public var railLabels: Bool = false

    public init(breakpoint: String) {
        this.breakpoint = breakpoint
    }
}

/**
 * 布局决策。
 * 单栏只看 screen；双栏固定「键 + 值」，连接走抽屉；三栏全展示。
 */
public func planFor(widthVp: Float64, screen: String): LayoutPlan {
    let plan = LayoutPlan(breakpointOf(widthVp))
    if (plan.breakpoint == BP_COMPACT) {
        plan.columns = 1
        plan.showConns = screen == SCREEN_CONNS
        plan.showKeys = screen == SCREEN_KEYS
        plan.showValue = screen == SCREEN_VALUE
        plan.connsAsDrawer = false
        plan.splittable = false
        plan.railLabels = false
        return plan
    }
    if (plan.breakpoint == BP_MEDIUM) {
        plan.columns = 2
        plan.showConns = false
        plan.showKeys = true
        plan.showValue = true
        plan.connsAsDrawer = true
        plan.splittable = false
        plan.railLabels = false
        return plan
    }
    plan.columns = 3
    plan.showConns = true
    plan.showKeys = true
    plan.showValue = true
    plan.connsAsDrawer = false
    plan.splittable = true
    plan.railLabels = true
    return plan
}

/** 从窄变宽时，栈里已有的层级不该丢：能一起展示就一起展示。 */
public func screenAfterResize(widthVp: Float64, screen: String): String {
    return screen
}

/** 拖拽后把栏宽夹回可用区间，同时保证值栏不被挤没。 */
public func clampConnsWidth(width: Float64, totalWidth: Float64, keysWidth: Float64): Float64 {
    var max = PANE_CONNS_MAX
    let byTotal = totalWidth - keysWidth - PANE_VALUE_MIN
    if (byTotal < max) {
        max = byTotal
    }
    if (max < PANE_CONNS_MIN) {
        max = PANE_CONNS_MIN
    }
    if (width < PANE_CONNS_MIN) {
        return PANE_CONNS_MIN
    }
    return if (width > max) { max } else { width }
}

public func clampKeysWidth(width: Float64, totalWidth: Float64, connsWidth: Float64): Float64 {
    var max = PANE_KEYS_MAX
    let byTotal = totalWidth - connsWidth - PANE_VALUE_MIN
    if (byTotal < max) {
        max = byTotal
    }
    if (max < PANE_KEYS_MIN) {
        max = PANE_KEYS_MIN
    }
    if (width < PANE_KEYS_MIN) {
        return PANE_KEYS_MIN
    }
    return if (width > max) { max } else { width }
}
