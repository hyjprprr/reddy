package reddy_engine.format

/**
 * 格式化层骨架：W2 起承载探测、解码链、行渲染。
 * W1 只建立包边界与类型标签，确保后续实现有稳定入口。
 */
public const FORMAT_TEXT: String = "text"
public const FORMAT_JSON: String = "json"
public const FORMAT_HEX: String = "hex"
public const FORMAT_BASE64: String = "base64"
public const KIND_STRUCT: String = "struct"
public const KIND_FALLBACK: String = "fallback"

/** 格式化行：渲染层只消费这些扁平字段。 */
public class FormatRow {
    public let indent: Int64
    public let label: String
    public let value: String
    public let kind: String

    public init(indent: Int64, label: String, value: String, kind: String) {
        this.indent = indent
        this.label = label
        this.value = value
        this.kind = kind
    }
}

public func knownFormats(): Array<String> {
    return [FORMAT_TEXT, FORMAT_JSON, FORMAT_HEX, FORMAT_BASE64]
}
