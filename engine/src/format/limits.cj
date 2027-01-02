package reddy_engine.format
import reddy_engine.i18n.tf
import reddy_engine.i18n.tr

/**
 * 三级阈值与截断策略。
 *
 * 三个数字解决三种不同的问题，不能合并：
 * - **探测 4 KB**：判断类型只看头部，不值当为了识别一个 100 MB 的值先把它搬过来；
 * - **展示 64 KB**：一次渲染 64 KB 已经是几屏，再多用户也读不完，但内存与帧率会受影响；
 * - **硬上限 64 MB**：到这里是安全底线，超过就拒绝全量加载，只保留截断视图。
 *
 * 阈值集中在这个类里，设置页改的就是它的字段；散落在各处的 `65536` 迟早会互相打架。
 */

/** 一位小数的整数文本（1.0 - 9.9 区间），与 ArkTS `toFixed(1)` 的显示一致。 */
func unitsText(value: Float64): String {
    if (value < 10.0) {
        let tenths = Int64(value * 10.0 + 0.5)
        if (tenths >= 100) {
            return "10.0"
        }
        return (tenths / 10).toString() + "." + (tenths % 10).toString()
    }
    return Int64(value + 0.5).toString()
}

public func formatBytes(size: Int64): String {
    if (size < 0) {
        return tr("common.unknown")
    }
    if (size < 1024) {
        return size.toString() + " B"
    }
    if (size < 1024 * 1024) {
        return unitsText(Float64(size) / 1024.0) + " KB"
    }
    return unitsText(Float64(size) / (1024.0 * 1024.0)) + " MB"
}

public class FormatLimits {
    /** 探测只读的头部字节数。 */
    public var probeBytes: Int64 = 4096
    /** 单次展示的字节上限。 */
    public var viewBytes: Int64 = 64 * 1024
    /** 全量加载的硬上限；超过即拒绝。 */
    public var hardBytes: Int64 = 64 * 1024 * 1024
    /** 解码链路最大层数。 */
    public var maxDecodeDepth: Int64 = 3
    /** 单层解码的输出上限，防解压炸弹。 */
    public var maxDecodeBytes: Int64 = 16 * 1024 * 1024

    public static func defaults(): FormatLimits {
        return FormatLimits()
    }

    /** 阈值必须单调：探测 < 展示 ≤ 硬上限，否则「加载更多」会越过安全线。 */
    public func valid(): Bool {
        return this.probeBytes > 0 && this.probeBytes <= this.viewBytes &&
            this.viewBytes <= this.hardBytes && this.maxDecodeDepth >= 1
    }
}

public class LoadPolicy {
    /** 是否允许「加载全部」。 */
    public var allowAll: Bool = true
    /** 拒绝原因；允许时为空串。 */
    public var reason: String = ""
    /** 截断提示；未截断时为空串。 */
    public var hint: String = ""
}

/** 规格要求的提示语：`已截断，仅加载前 64 KB，共 460 KB`。 */
public func truncationHint(loaded: Int64, total: Int64): String {
    return tf("fmt.truncation.hint", [formatBytes(loaded), formatBytes(total)])
}

public func planLoad(total: Int64, limits: FormatLimits): LoadPolicy {
    let policy = LoadPolicy()
    if (total > limits.hardBytes) {
        policy.allowAll = false
        policy.reason = tf("fmt.limit.reason", [formatBytes(total), formatBytes(limits.hardBytes)])
        policy.hint = truncationHint(limits.viewBytes, total) + tr("fmt.limit.hintSuffix")
        return policy
    }
    if (total > limits.viewBytes) {
        policy.hint = truncationHint(limits.viewBytes, total)
    }
    return policy
}

/** 解码层数上限的提示语。 */
public func depthHint(maxDepth: Int64): String {
    return tf("fmt.depth.hint", [maxDepth.toString()])
}
