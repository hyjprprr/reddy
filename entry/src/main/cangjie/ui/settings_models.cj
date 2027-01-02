package ohos_app_cangjie_entry.ui

import std.collection.ArrayList
import reddy_engine.i18n.tr

/** 设置·日志列表行：界面只读，字段由外壳按 LogBuffer 刷新。 */
public class LogRow {
    public var clock: String = ""
    public var fullTime: String = ""
    public var level: String = "I"
    public var category: String = "app"
    public var categoryLabel: String = tr("log.category.app")
    public var message: String = ""

    public init() {}

    public init(clock: String, fullTime: String, level: String, category: String, categoryLabel: String,
        message: String) {
        this.clock = clock
        this.fullTime = fullTime
        this.level = level
        this.category = category
        this.categoryLabel = categoryLabel
        this.message = message
    }
}

/** 设置·反馈列表行：GitHub Issue 的展示副本。 */
public class IssueRow {
    public var number: Int64 = 0
    public var title: String = ""
    public var state: String = "open"
    public var updatedAt: String = ""
    public var comments: Int64 = 0
    public var labels: ArrayList<String> = ArrayList<String>()
    public var url: String = ""

    public init() {}
}
