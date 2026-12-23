package reddy_engine.format

/**
 * 显示偏好：时间格式与二进制渲染方式。
 *
 * 与 `ViewPreferences`（按键记住的视图选择）刻意分开：后者是「这个键用哪种视图」，
 * 这里是「所有键都该怎么显示时间/二进制」，两者的生命周期与存储位置都不同。
 */
public const BINARY_HEX: String = "hex"
public const BINARY_PRINTABLE: String = "printable"

public class DisplayPreferences {
    /** `relative` / `local` / `utc`，与 settings_model 的取值一致。 */
    public var timeMode: String = TIME_RELATIVE
    /** `hex` 或 `printable`。 */
    public var binaryMode: String = BINARY_HEX
    /** 本地相对 UTC 的偏移分钟数（东八区为 -480，沿用 Date.getTimezoneOffset 语义）。 */
    public var localOffsetMinutes: Int64 = -480
    /** 计算相对时间用的「现在」；0 表示不展示相对差值。 */
    public var nowMs: Int64 = 0

    public init() {}

    public init(timeMode: String, binaryMode: String, localOffsetMinutes: Int64) {
        this.timeMode = timeMode
        this.binaryMode = binaryMode
        this.localOffsetMinutes = localOffsetMinutes
    }

    public func printableBinary(): Bool {
        return this.binaryMode == BINARY_PRINTABLE
    }
}
