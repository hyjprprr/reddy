package reddy_engine

/** 值页顶部的十种基础类型视图，顺序即界面展示顺序。 */
public let VIEW_TYPES: Array<String> = [
    T_STRING, T_JSON, T_HASH, T_LIST, T_SET, T_ZSET, T_STREAM, T_BITMAP, T_HLL, T_GEO
]

/** 一个类型的可用操作。字段显式列出，避免调用方猜「addLabel 非空就算可新增」。 */
public class ValueActionCaps {
    /** 顶栏整值复制：只有 string / json 有真正的一整段值。 */
    public var copyWhole: Bool = false
    /** 顶栏整值编辑：只有 string / json 支持 SET / JSON.SET 覆盖。 */
    public var editWhole: Bool = false
    /** 顶部新增入口。 */
    public var add: Bool = false
    /** 新增按钮文案：字段 / 元素 / 成员 / 消息。 */
    public var addLabel: String = ""
    /** 新增时是否需要额外的名字输入框（hash 字段、stream 字段名）。 */
    public var addNeedsField: Bool = false
    /** 行内编辑。 */
    public var rowEdit: Bool = false
    /** 行内删除。 */
    public var rowRemove: Bool = false
}

public func actionsForType(typeId: String): ValueActionCaps {
    let caps = ValueActionCaps()
    if (typeId == T_STRING || typeId == T_JSON) {
        caps.copyWhole = true
        caps.editWhole = true
        return caps
    }
    if (typeId == T_HASH) {
        caps.add = true
        caps.addLabel = "字段" // i18n-ignore: tech
        caps.addNeedsField = true
        caps.rowEdit = true
        caps.rowRemove = true
        return caps
    }
    if (typeId == T_LIST) {
        caps.add = true
        caps.addLabel = "元素" // i18n-ignore: tech
        caps.rowEdit = true
        caps.rowRemove = true
        return caps
    }
    if (typeId == T_SET) {
        caps.add = true
        caps.addLabel = "成员" // i18n-ignore: tech
        caps.addNeedsField = true
        caps.rowEdit = true
        caps.rowRemove = true
        return caps
    }
    if (typeId == T_STREAM) {
        caps.add = true
        caps.addLabel = "消息" // i18n-ignore: tech
        caps.addNeedsField = true
        caps.rowRemove = true
        return caps
    }
    if (typeId == T_ZSET) {
        caps.add = true
        caps.addLabel = "成员" // i18n-ignore: tech
        caps.addNeedsField = true
        caps.rowEdit = true
        caps.rowRemove = true
        return caps
    }
    if (typeId == T_GEO) {
        caps.add = true
        caps.addLabel = "位置" // i18n-ignore: tech
        caps.addNeedsField = true
        caps.rowEdit = true
        caps.rowRemove = true
        return caps
    }
    if (typeId == T_BITMAP) {
        caps.add = true
        caps.addLabel = "位" // i18n-ignore: tech
        caps.rowEdit = true
        caps.rowRemove = true
        return caps
    }
    if (typeId == T_HLL) {
        caps.add = true
        caps.addLabel = "元素" // i18n-ignore: tech
        return caps
    }
    return caps
}

public func canCopyWhole(typeId: String): Bool {
    return actionsForType(typeId).copyWhole
}

public func canEditWhole(typeId: String): Bool {
    return actionsForType(typeId).editWhole
}

/**
 * 单元格是否值得打开「查看」浮层。
 * 首列是序号 / 成员身份，不展开；zset 的分值列是固定浮点数字，展开无信息量。
 */
public func canInspectCell(typeId: String, columnIndex: Int64, cell: String): Bool {
    if (cell.size == 0) {
        return false
    }
    if (typeId == T_GEO) {
        return columnIndex == 0
    }
    if (typeId == T_SET) {
        return columnIndex == 0
    }
    if (typeId == T_BITMAP) {
        return columnIndex == 1
    }
    if (typeId == T_HLL) {
        return false
    }
    if (columnIndex <= 0) {
        return false
    }
    if (typeId == T_ZSET) {
        return columnIndex == 1
    }
    return true
}

public func canAdd(typeId: String): Bool {
    return actionsForType(typeId).add
}

public func addLabel(typeId: String): String {
    return actionsForType(typeId).addLabel
}

public func canEditRow(typeId: String, row: ValueRow): Bool {
    return actionsForType(typeId).rowEdit && row.editable
}

public func canRemoveRow(typeId: String, row: ValueRow): Bool {
    return actionsForType(typeId).rowRemove && row.editable
}

/** 删除时真正要交给写命令的值：stream / zset / geo 用成员或消息 id，不是行尾单元格。 */
public func rowRemoveValue(typeId: String, row: ValueRow): String {
    let last = if (row.cells.size > 0) { row.cells[row.cells.size - 1] } else { "" }
    if (typeId == T_STREAM || typeId == T_ZSET || typeId == T_GEO || typeId == T_HASH || typeId == T_SET) {
        return row.id
    }
    return last
}

/** 编辑时输入框里的初始值：zset 是分值，其它类型取行尾单元格。 */
public func rowEditValue(typeId: String, row: ValueRow): String {
    return if (row.cells.size > 0) { row.cells[row.cells.size - 1] } else { "" }
}

/** zset 的分值编辑需要在输入框上方标出语义，否则用户不知道自己在改什么。 */
public func isScoreEdit(typeId: String, kind: String): Bool {
    return typeId == T_ZSET && (kind == W_ADD || kind == W_UPDATE)
}

/** 某个底层类型允许切换到的视图类型。 */
public func allowedViewTypes(rawType: String): Array<String> {
    if (rawType == T_HASH || rawType == T_LIST || rawType == T_SET || rawType == T_STREAM) {
        return [rawType]
    }
    if (rawType == T_ZSET) {
        return [T_ZSET, T_GEO]
    }
    if (rawType == T_STRING) {
        return [T_STRING, T_BITMAP, T_HLL]
    }
    let lowered = asciiLower(rawType)
    if (lowered == "rejson-rl" || lowered == "rejson" || lowered == "json") {
        return [T_JSON]
    }
    if (rawType == T_UNKNOWN || rawType.size == 0) {
        return VIEW_TYPES
    }
    return VIEW_TYPES
}

/** 某个基础类型视图对当前底层类型是否合法。 */
public func canSwitchView(rawType: String, target: String): Bool {
    for (candidate in allowedViewTypes(rawType)) {
        if (candidate == target) {
            return true
        }
    }
    return false
}
