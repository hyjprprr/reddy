package reddy_engine.format

import std.collection.ArrayList
import reddy_engine.i18n.tr
import reddy_engine.i18n.tf
import reddy_engine.text.utf8Decode

/**
 * 递归解码链路。
 *
 * 「base64 里套 gzip，gzip 里是 JSON」在配置中心、消息队列的载荷里非常常见。
 * 用户要看到的是最终内容，但排查时又需要知道中间经过了哪几步——所以链路既是
 * 一份结果（最后一层的字节），也是一份证据（每一层的字节都留着，可单独查看）。
 *
 * 三条边界：
 * - 层数上限（默认 3）：防止 base64 套 base64 自我循环；
 * - 输出上限：解压炸弹在这里被挡住，而不是等到 OOM；
 * - 单层失败不影响链路：记入 `failures` 后继续尝试其它解码器，上一层结果保留。
 */

public class ChainResult {
    /** `steps[0]` 恒为原值。 */
    public var steps: Array<ChainStep> = Array<ChainStep>()
    public var failures: Array<ChainFailure> = Array<ChainFailure>()
    /** 还有可解码的候选，但层数已达上限。 */
    public var depthCapped: Bool = false
}

class DecodedBytes {
    var ok: Bool = false
    var bytes: Array<UInt8> = Array<UInt8>()
    var note: String = ""
    var error: String = ""
}

/** 链一层的短名，用于 `base64 → gzip → JSON` 这种一行摘要。 */
public func stepShortName(id: String): String {
    if (id == F_BASE64) {
        return "base64"
    }
    if (id == F_GZIP) {
        return "gzip"
    }
    if (id == F_ZLIB) {
        return "zlib"
    }
    return id
}

public func stepLabel(id: String): String {
    if (id == F_BASE64) {
        return tr("fmt.step.base64")
    }
    if (id == F_GZIP) {
        return tr("fmt.step.gzip")
    }
    if (id == F_ZLIB) {
        return tr("fmt.step.zlib")
    }
    return id
}

func decodeOnce(id: String, bytes: Array<UInt8>, limit: Int64): DecodedBytes {
    let out = DecodedBytes()
    if (id == F_BASE64) {
        let decoded = base64Decode(utf8Decode(bytes))
        if (!decoded.ok) {
            out.error = decoded.error
            return out
        }
        out.ok = true
        out.bytes = decoded.bytes
        out.note = tf("fmt.decoded.bytes", [decoded.bytes.size.toString()])
        return out
    }
    if (id == F_GZIP || id == F_ZLIB) {
        let inflated = if (id == F_GZIP) { gunzip(bytes, limit) } else { zlibInflate(bytes, limit) }
        if (!inflated.ok) {
            out.error = inflated.error
            return out
        }
        out.ok = true
        out.bytes = inflated.bytes
        out.note = inflated.compressed.toString() + " → " + tf("fmt.decoded.tail", [inflated.bytes.size.toString(), inflated.note])
        return out
    }
    out.error = tf("fmt.decoder.unknown", [id])
    return out
}

public class DecodeChain {
    private let maxDepth: Int64
    private let maxBytes: Int64
    private let pipeline: ProbePipeline = ProbePipeline()

    public init(maxDepth: Int64, maxBytes: Int64) {
        this.maxDepth = maxDepth
        this.maxBytes = maxBytes
    }

    public func run(head: Array<UInt8>): ChainResult {
        let result = ChainResult()
        let steps = ArrayList<ChainStep>()
        let failures = ArrayList<ChainFailure>()
        steps.add(ChainStep("raw", tr("value.format.text"), head))
        // 只记录「在当前这层失败过的解码器」：base64 套 base64 是合法链路，
        // 用一个全局 tried 会把第二层直接挡掉
        var tried = ArrayList<String>()
        var current = head
        var decodes: Int64 = 0

        while (true) {
            let candidates = this.pipeline.probe(current, false)
            var next: ?Candidate = None
            for (candidate in candidates) {
                if (candidate.decoder && candidate.confident() && !containsText(tried, candidate.id)) {
                    next = Some(candidate)
                    break
                }
            }
            match (next) {
                case None => break
                case Some(step) =>
                    if (decodes >= this.maxDepth) {
                        result.depthCapped = true
                        break
                    }
                    tried.add(step.id)
                    let decoded = decodeOnce(step.id, current, this.maxBytes)
                    if (!decoded.ok) {
                        failures.add(ChainFailure(step.id, stepLabel(step.id), decoded.error))
                        continue
                    }
                    if (decoded.bytes.size == 0) {
                        failures.add(ChainFailure(step.id, stepLabel(step.id), tr("fmt.decode.empty")))
                        continue
                    }
                    tried = ArrayList<String>()
                    current = decoded.bytes
                    let chainStep = ChainStep(step.id, stepLabel(step.id), current)
                    chainStep.note = decoded.note
                    steps.add(chainStep)
                    decodes += 1
            }
        }
        result.steps = steps.toArray()
        result.failures = failures.toArray()
        return result
    }
}

func containsText(values: ArrayList<String>, target: String): Bool {
    for (value in values) {
        if (value == target) {
            return true
        }
    }
    return false
}
