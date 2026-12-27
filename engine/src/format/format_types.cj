package reddy_engine.format

/**
 * 内容格式化的公共模型。
 *
 * 设计上的核心分离：**候选（Candidate）**是对「这段字节可能是什么」的猜测，
 * **链路（ChainStep）**是对字节做过一次真正变换后的结果。两者不能合并——
 * 一个 base64 候选在解码失败时仍要出现在列表里（并标明不可用），
 * 而一条成功的链路层则必须拿着解码后的字节供用户逐层查看。
 */

/** 格式标识。界面用它做单选、记忆偏好，因此必须是稳定字符串。 */
public const F_TEXT: String = "text"
public const F_JSON: String = "json"
public const F_XML: String = "xml"
public const F_HEX: String = "hex"
public const F_BASE64: String = "base64"
public const F_GZIP: String = "gzip"
public const F_ZLIB: String = "zlib"
public const F_PNG: String = "png"
public const F_JPEG: String = "jpeg"
public const F_PDF: String = "pdf"
public const F_JWT: String = "jwt"
public const F_URL: String = "url"
public const F_TIMESTAMP: String = "timestamp"
public const F_BINARY: String = "binary"
public const F_ASCII: String = "ascii"
public const F_UNICODE: String = "unicode"
public const F_YAML: String = "yaml"

/** 所有可手动切换的格式，界面据此区分「格式候选」与「值类型视图」。 */
public let KNOWN_FORMATS: Array<String> = [
    F_TEXT, F_JSON, F_XML, F_HEX, F_BASE64, F_GZIP, F_ZLIB,
    F_PNG, F_JPEG, F_PDF, F_JWT, F_URL, F_TIMESTAMP, F_BINARY, F_YAML
]

/** 候选的类别：决定它在列表里的位置与是否算「类型结论」。 */
public const KIND_TEXT: String = "text"
public const KIND_STRUCT: String = "structured"
public const KIND_BINARY: String = "binary"
public const KIND_ENCODED: String = "encoded"
/** 兜底视图（十六进制）。不算结论，任何输入都会有。 */
public const KIND_FALLBACK: String = "fallback"

/**
 * 置信度阈值。
 *
 * 只有过线的候选才会被当成「系统判定为 X」写进提示条；线下的候选仍会出现在
 * 「其他视图」里让用户手动选。宁可不猜，也不要让用户以为自己看到的就是真相。
 */
public const CONFIDENT: Float64 = 0.6

/** 一次探测的候选。 */
public class Candidate {
    public let id: String
    public let label: String
    public let kind: String
    /** 0..1。留两位小数即可，界面不需要假精确。 */
    public var confidence: Float64
    /** 判定依据，解释「为什么认为是它」。 */
    public var note: String = ""
    /** 该视图对应的字节数（解码类为解码后的长度）。 */
    public var bytes: Int64 = 0
    /** 可作为解码链的一层。 */
    public var decoder: Bool = false

    public init(id: String, label: String, kind: String, confidence: Float64) {
        this.id = id
        this.label = label
        this.kind = kind
        this.confidence = confidence
    }

    public func confident(): Bool {
        return this.confidence >= CONFIDENT
    }
}

/** 解码链路中的一层。`bytes` 是该层解码后的结果，任一层都可单独查看。 */
public class ChainStep {
    public let id: String
    public let label: String
    public var bytes: Array<UInt8>
    public var note: String = ""
    /** 该层解码是否成功；失败时保留 `bytes` 为上一层的字节。 */
    public var ok: Bool = true

    public init(id: String, label: String, bytes: Array<UInt8>) {
        this.id = id
        this.label = label
        this.bytes = bytes
    }
}

/** 解码失败记录：不塞进链路，避免用户以为「失败也是一层」。 */
public class ChainFailure {
    public let id: String
    public let label: String
    public let reason: String

    public init(id: String, label: String, reason: String) {
        this.id = id
        this.label = label
        this.reason = reason
    }
}

/** 结构化视图的一行（JSON 树 / 十六进制行）。 */
public class FormatRow {
    public let id: String
    /** 缩进层级，仅结构化视图使用。 */
    public let depth: Int64
    public let label: String
    public let value: String
    /** 值的类别，界面据此上色：string/number/boolean/null/object/array。 */
    public let kind: String

    public init(id: String, depth: Int64, label: String, value: String, kind: String) {
        this.id = id
        this.depth = depth
        this.label = label
        this.value = value
        this.kind = kind
    }
}

/** 富文本片段：一段文字 + 语义色角色。JSON / Hex / ASCII / Binary 共用。 */
public class RichSegment {
    public let text: String
    public let role: String

    public init(text: String, role: String) {
        this.text = text
        this.role = role
    }
}

/** 带行号、缩进与折叠信息的一行。行号按完全展开后的结构编号。 */
public class RichLine {
    public let no: Int64
    public let depth: Int64
    public let path: String
    /** 祖先容器路径；UI 据此判断该行是否被某个折叠节点隐藏。 */
    public let parents: Array<String>
    public let collapsible: Bool
    /** 折叠时显示的成员数；-1 表示不可折叠。 */
    public let foldedCount: Int64
    public let segments: Array<RichSegment>

    public init(no: Int64, depth: Int64, path: String, parents: Array<String>,
        collapsible: Bool, foldedCount: Int64, segments: Array<RichSegment>) {
        this.no = no
        this.depth = depth
        this.path = path
        this.parents = parents
        this.collapsible = collapsible
        this.foldedCount = foldedCount
        this.segments = segments
    }

    public func text(): String {
        let sb = StringBuilder()
        for (seg in this.segments) {
            sb.append(seg.text)
        }
        return sb.toString()
    }
}

/** 一个键的格式化结果。界面只读这一个对象，不必知道探测细节。 */
public class FormatState {
    public var key: String = ""
    /** 按置信度降序排列，兜底视图在最后。判定（bestCandidate/verdict）只看它。 */
    public var candidates: Array<Candidate> = Array<Candidate>()
    /**
     * 候选栏的展示顺序：文本固定在最前，其余保持 candidates 的相对顺序。
     * 判定仍用 candidates——「判定为 JSON」不能因为把文本挪到前面就变成文本。
     */
    public var viewCandidates: Array<Candidate> = Array<Candidate>()
    /** 当前展示的链路层索引：0 是原始字节，1 起是解码结果。 */
    public var layer: Int64 = 0
    /** 链路各层，`steps[0]` 恒为原值。 */
    public var steps: Array<ChainStep> = Array<ChainStep>()
    /** 解码失败但被尝试过的候选。 */
    public var failures: Array<ChainFailure> = Array<ChainFailure>()
    /** 当前视图格式。 */
    public var format: String = F_TEXT
    /** 单值视图正文（文本/十六进制/原始 base64）。 */
    public var text: String = ""
    /** 结构化视图的行。 */
    public var rows: Array<FormatRow> = Array<FormatRow>()
    /** 带行号与语法色的富文本行，值查看浮层优先使用它。 */
    public var lines: Array<RichLine> = Array<RichLine>()
    public var note: String = ""
    /** 值的总字节数（来自 STRLEN），不是已加载字节数。 */
    public var total: Int64 = 0
    public var loaded: Int64 = 0
    public var truncated: Bool = false
    public var canLoadAll: Bool = false
    public var hardBlocked: Bool = false
    /** 链路的人类可读形式：`base64 → gzip → JSON`。 */
    public var chainText: String = ""
    /** 达到解码层数上限。 */
    public var depthCapped: Bool = false
    /** 已过线的判定，供提示条使用；空串表示没有结论。 */
    public var verdict: String = ""
    /**
     * 探测到的结构化类型（如 json），供顶部类型 chip 使用。
     * 只有 string/json 这类单值键、且探测结论过线时才填；空串表示沿用底层类型。
     */
    public var detectedType: String = ""
}

/** 置信度格式化为整数百分比，避免界面上出现 0.9732 这种噪声。 */
public func confidenceText(confidence: Float64): String {
    return Int64(confidence * 100.0 + 0.5).toString() + "%"
}
