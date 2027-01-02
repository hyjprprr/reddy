package reddy_engine.format

import reddy_engine.text.utf8Encode
import reddy_engine.i18n.tr
import reddy_engine.i18n.tf

/**
 * 值编码 / 类型的初步判断（纯函数，无网络、无 UI）。
 *
 * 值一进入详情就先跑一遍这个函数，把「编码」与「类型」两枚标记算好：
 * 编码回答「这段内容按什么字节编码」，类型回答「它看起来是什么结构」。
 * 判断只用于角标提示，默认展示仍按原值文本，用户可自行切到任意视图。
 *
 * 与 ProbePipeline 的分工：probe 给出按置信度排序的一组候选（供视图切换），
 * 这里挑出唯一一枚过线的结论做成角标；没有结论就老实写「文本」，不硬猜。
 */

/** 编码常量的字面值，UI 侧只做展示，不做推断。 */
public const ENC_UTF8: String = "UTF-8"
public const ENC_BINARY: String = "Binary"

/** 值详情角标的初步判断结果。 */
public class ValueProfile {
    /** 编码：UTF-8 / Binary。输入本身是字符串，非文本字节即归 Binary。 */
    public var encoding: String = ENC_UTF8
    /** 类型：JSON / Base64 / GZip 等；没有过线结论时为「文本」。ArkTS 侧字段名为 `type`（仓颉关键字，此处改名）。 */
    public var typeName: String = tr("value.format.text")
    /** 类型类别，UI 据此上色（structured / encoded / binary / text）。 */
    public var typeKind: String = "text"
    /** 字节数，供提示。 */
    public var bytes: Int64 = 0
    /** 判断依据，鼠标悬停/无障碍使用。 */
    public var note: String = ""
}

let valuePipeline: ProbePipeline = ProbePipeline()

/**
 * 对一段已经拿到手的值做基础判断。
 *
 * 编码：命中已知二进制魔数或含控制字节 → Binary；否则按 UTF-8 处理。
 * 类型：取 Probe 的最高置信候选，过线且不是兜底视图才算结论。
 */
public func profileValue(text: String): ValueProfile {
    let result = ValueProfile()
    let bytes = utf8Encode(text)
    result.bytes = bytes.size
    let magic = magicId(bytes)
    if (magic.size > 0 || looksBinary(bytes)) {
        result.encoding = ENC_BINARY
    }
    if (result.encoding == ENC_BINARY) {
        // 输入是字符串，UTF-8 重编码后原始魔数已不可靠；含控制字节就按二进制处理，
        // 不要一边标 Binary 编码、一边又把类型写成「文本」这种自相矛盾的结论。
        result.typeName = tr("fmt.view.binary")
        result.typeKind = "binary"
        result.note = tr("fmt.profile.binaryNote")
        return result
    }
    let candidates = valuePipeline.probe(bytes, false)
    let best = bestCandidate(candidates)
    if (best.confident() && best.kind != KIND_FALLBACK) {
        result.typeName = best.label
        result.typeKind = best.kind
        result.note = best.note
    }
    return result
}

/** 角标合并文案：编码 · 类型，例如「UTF-8 · JSON」。 */
public func profileLabel(profile: ValueProfile): String {
    return profile.encoding + " · " + profile.typeName
}
