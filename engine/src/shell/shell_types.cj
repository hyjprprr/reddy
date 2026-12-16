package reddy_engine.shell

/**
 * 外壳模型层骨架：W4 起承载键树、连接分组、控制台与订阅模型。
 * W1 只定义目录节点与树行，确保树形语义先有稳定形状。
 */
public const TREE_ROW_GROUP: String = "group"
public const TREE_ROW_KEY: String = "key"

public class TreeRow {
    public let kind: String
    public let path: String
    public let label: String
    public let count: Int64

    public init(kind: String, path: String, label: String, count: Int64) {
        this.kind = kind
        this.path = path
        this.label = label
        this.count = count
    }
}

public func isGroupRow(row: TreeRow): Bool {
    return row.kind == TREE_ROW_GROUP
}
