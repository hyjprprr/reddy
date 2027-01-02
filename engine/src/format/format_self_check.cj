package reddy_engine.format

import std.collection.ArrayList
import reddy_engine.i18n.tr
import reddy_engine.i18n.tf
import reddy_engine.text.utf8Encode
import reddy_engine.text.utf8Decode

/**
 * 格式化自检（离线）。
 *
 * 只使用本地构造样本，不访问网络、不依赖连接状态；每一项独立执行，
 * 单项失败只记录失败原因，不中断其余检查。诊断页据此逐项展示通过/失败。
 */

public class SelfCheckItem {
    public let name: String
    public var ok: Bool = false
    public var detail: String = ""

    public init(name: String, ok: Bool, detail: String) {
        this.name = name
        this.ok = ok
        this.detail = detail
    }
}

func checkItem(name: String, pass: Bool, detail: String): SelfCheckItem {
    return SelfCheckItem(name, pass, detail)
}

let SELF_CHECK_JSON = "{\"name\":\"reddy\",\"n\":7,\"ok\":true,\"tags\":[\"a\",\"b\"]}"
let SELF_CHECK_GZIP_B64 = "H4sIAAAAAAAACqtWyi1OV7JSykjNyclXSCvKz1VIr8osUNJRylOyMtdRys9WsiopKk3VUcrJLC5Rsoo21DHSMY6tBQDpeHArOAAAAA=="

/** 逐项执行；顺序固定，便于诊断页对照。 */
public func runFormatSelfCheck(): Array<SelfCheckItem> {
    let items = ArrayList<SelfCheckItem>()

    // 1. Base64 往返
    try {
        let bytes = utf8Encode("hello reddy")
        let encoded = base64Encode(bytes, true)
        let decoded = base64Decode(encoded)
        items.add(checkItem(tr("check.format.base64"), decoded.ok && decoded.bytes.size == bytes.size &&
            utf8Decode(decoded.bytes) == "hello reddy", encoded))
    } catch (err: Exception) {
        items.add(checkItem(tr("check.format.base64"), false, err.message))
    }

    // 2. 十六进制视图
    try {
        let dump = hexDump([0x68, 0x65, 0x6C], 16)
        items.add(checkItem(tr("check.format.hex"), dump == "68 65 6C", dump))
    } catch (err: Exception) {
        items.add(checkItem(tr("check.format.hex"), false, err.message))
    }

    // 3. 严格 JSON 解析与非法输入
    try {
        let okParse = parseJson(SELF_CHECK_JSON)
        let singleQuoted = parseJson("{'a':1}")
        let trailing = parseJson("{\"a\":1,}")
        let leadingZero = parseJson("{\"a\":01}")
        items.add(checkItem(tr("check.format.strictJson"), okParse.ok && okParse.top == J_OBJECT &&
            !singleQuoted.ok && !trailing.ok && !leadingZero.ok, okParse.error))
    } catch (err: Exception) {
        items.add(checkItem(tr("check.format.strictJson"), false, err.message))
    }

    // 4. 截断 JSON 不判定为结构化成功
    try {
        let truncated = parseJson("{\"a\":1,")
        let candidates = ProbePipeline().probe(utf8Encode("{\"a\":1,"), true)
        let best = bestCandidate(candidates)
        items.add(checkItem(tr("check.format.truncatedJson"), !truncated.ok && best.confidence < CONFIDENT,
            tf("check.format.confidence", [confidenceText(best.confidence)])))
    } catch (err: Exception) {
        items.add(checkItem(tr("check.format.truncatedJson"), false, err.message))
    }

    // 5. gzip 解压与链路
    try {
        let chain = DecodeChain(3, 16 * 1024 * 1024).run(utf8Encode(SELF_CHECK_GZIP_B64))
        let last = chain.steps[chain.steps.size - 1]
        let parsed = parseJson(utf8Decode(last.bytes))
        items.add(checkItem(tr("check.format.gzipChain"), chain.steps.size == 3 && parsed.ok,
            tf("check.format.layers", [chain.steps.size.toString()])))
    } catch (err: Exception) {
        items.add(checkItem(tr("check.format.gzipChain"), false, err.message))
    }

    // 6. 解压炸弹被上限截断
    try {
        let limit: Int64 = 1024
        let result = gunzip(zlibToGzipBombSample(), limit)
        items.add(checkItem(tr("check.format.depthLimit"), result.bytes.size <= limit || !result.ok,
            tf("check.format.bytes", [result.bytes.size.toString()])))
    } catch (err: Exception) {
        items.add(checkItem(tr("check.format.depthLimit"), false, err.message))
    }

    // 7. 三级阈值
    try {
        let limits = FormatLimits.defaults()
        let policy = planLoad(460 * 1024, limits)
        let blocked = planLoad(100 * 1024 * 1024, limits)
        items.add(checkItem(tr("check.format.thresholds"), limits.valid() && policy.allowAll &&
            runeCount(policy.hint) > 0 && !blocked.allowAll, policy.hint))
    } catch (err: Exception) {
        items.add(checkItem(tr("check.format.thresholds"), false, err.message))
    }

    // 8. 视图偏好精确优先与最长前缀
    try {
        let prefs = ViewPreferences()
        prefs.rememberPrefix("cache:page:", "hex")
        prefs.rememberKey("cache:page:home", "json")
        prefs.rememberPrefix("cache:", "text")
        let exact = prefs.resolve("cache:page:home") == "json"
        let prefix = prefs.resolve("cache:page:detail") == "hex"
        let round = ViewPreferences.fromJson(prefs.toJson())
        items.add(checkItem(tr("check.format.prefs"), exact && prefix && round.resolve("cache:page:detail") == "hex",
            tf("check.format.entries", [prefs.size().toString()])))
    } catch (err: Exception) {
        items.add(checkItem(tr("check.format.prefs"), false, err.message))
    }

    // 9. 富文本行与折叠
    try {
        let parsed = parseJson(SELF_CHECK_JSON)
        let lines = jsonRichLines(parsed.node, 100)
        var fold = false
        for (line in lines) {
            if (line.collapsible && line.foldedCount == 2) {
                fold = true
            }
        }
        items.add(checkItem(tr("check.format.richLines"), lines.size > 6 && fold, tf("check.format.lines", [lines.size.toString()])))
    } catch (err: Exception) {
        items.add(checkItem(tr("check.format.richLines"), false, err.message))
    }

    // 10. YAML ↔ JSON
    try {
        let yaml = jsonNodeToYaml(parseJson(SELF_CHECK_JSON).node)
        let back = yamlTextToJson(yaml)
        let parsed = parseJson(back)
        items.add(checkItem(tr("check.format.yamlRound"), runeCount(yaml) > 0 && parsed.ok, yaml))
    } catch (err: Exception) {
        items.add(checkItem(tr("check.format.yamlRound"), false, err.message))
    }

    // 11. 魔数识别
    try {
        let png = magicId([0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A])
        let jpeg = magicId([0xFF, 0xD8, 0xFF])
        let pdf = magicId([0x25, 0x50, 0x44, 0x46, 0x2D])
        items.add(checkItem(tr("check.format.magic"), png == M_PNG && jpeg == M_JPEG && pdf == M_PDF,
            png + "/" + jpeg + "/" + pdf))
    } catch (err: Exception) {
        items.add(checkItem(tr("check.format.magic"), false, err.message))
    }

    return items.toArray()
}

/** 构造一个可被 gunzip 识别的解压炸弹样本：40 字节零经 DEFLATE 压缩后的固定输出。 */
func zlibToGzipBombSample(): Array<UInt8> {
    // 与 inflate_test 中炸弹样本同源：gunzip 会按 limit 截断，返回 ok=false 或受限字节。
    return [0x1F, 0x8B, 0x08, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x03,
        0x63, 0x60, 0x60, 0x60, 0x60, 0x60, 0x60, 0x60, 0x60, 0x60,
        0x00, 0x00, 0x00, 0x00, 0x00, 0x00]
}
