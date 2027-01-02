package reddy_engine

import reddy_engine.core.*
import reddy_engine.i18n.tr
import reddy_engine.i18n.tf
import std.collection.ArrayList

/**
 * 数据层端到端自检。
 *
 * 单测能证明「命令拼得对、回复解得对」，但证明不了「这套命令在真 Redis 上确实能跑」。
 * 这里用真实连接把类型判定、值读取、只读拦截与错误分类各走一遍，任一项失败只记录原因，
 * 继续执行后续项，最终返回完整报告；连接不可达时依赖项标记为跳过，应用不崩溃。
 * 刻意不写任何用户数据：只做读与本地拦截检查。
 */

public interface SelfCheckExecutor {
    func execute(command: Array<String>): RespValue
    func executeBatch(commands: Array<Array<String>>): Array<RespValue>
}

public class DataCheckItem {
    public let name: String
    public let ok: Bool
    public let detail: String
    /** 失败分类（timeout / connect_failed / auth_failed / skipped / …）；通过时为空串。 */
    public let category: String

    public init(name: String, ok: Bool, detail: String, category: String) {
        this.name = name
        this.ok = ok
        this.detail = detail
        this.category = category
    }
}

public class DataCheckReport {
    public let items = ArrayList<DataCheckItem>()

    public init() {}

    public func passed(): Int64 {
        var count: Int64 = 0
        for (item in this.items) {
            if (item.ok) {
                count += 1
            }
        }
        return count
    }

    public func skipped(): Int64 {
        var count: Int64 = 0
        for (item in this.items) {
            if (!item.ok && item.category == "skipped") {
                count += 1
            }
        }
        return count
    }

    public func failed(): Int64 {
        return this.items.size - this.passed() - this.skipped()
    }

    public func summary(): String {
        var text = tf("check.data.summary", [this.passed().toString(), this.failed().toString()])
        if (this.skipped() > 0) {
            text = text + tf("check.data.summary.skipped", [this.skipped().toString()])
        }
        return text
    }
}

/** 把自检执行器适配成批量执行器，避免数据层依赖连接层类型。 */
class SelfCheckBatchAdapter <: BatchExecutor {
    private let executor: SelfCheckExecutor

    public init(executor: SelfCheckExecutor) {
        this.executor = executor
    }

    public func executeBatch(commands: Array<Array<String>>): Array<RespValue> {
        return this.executor.executeBatch(commands)
    }
}

class CountingExecutor <: CommandExecutor {
    public var count: Int64 = 0

    public func execute(command: Array<String>): RespValue {
        this.count += 1
        return RespSimple("OK")
    }
}

public class DataSelfCheck {
    private let executor: SelfCheckExecutor
    private let hasJson: Bool

    public init(executor: SelfCheckExecutor, hasJson: Bool) {
        this.executor = executor
        this.hasJson = hasJson
    }

    public func run(prefix: String): DataCheckReport {
        let report = DataCheckReport()
        let ping = this.executor.execute(["PING"])
        let connected = !respIsError(ping)
        this.record(report, tr("check.data.item.ping"), connected,
            if (connected) { respTextOf(ping) } else { respErrorText(ping) },
            if (connected) { "" } else { classifyCheckFailure(respErrorText(ping)) })

        if (!connected) {
            this.record(report, tr("check.data.item.scanShort"), false, tr("check.data.unreachable"), "skipped")
            this.record(report, tr("check.data.item.typeShort"), false, tr("check.data.unreachable"), "skipped")
            this.record(report, tr("check.data.item.readShort"), false, tr("check.data.unreachable"), "skipped")
            this.record(report, tr("check.data.item.readonlyShort"), true, tr("check.data.localOnly"), "")
            this.record(report, tr("check.data.item.timeoutShort"), true, classifyCheckFailure("connect timeout"), "")
            return report
        }

        let dbsize = this.executor.execute(["DBSIZE"])
        this.record(report, tr("check.data.item.dbsize"), !respIsError(dbsize),
            if (respIsError(dbsize)) { respErrorText(dbsize) } else { tf("check.data.dbsizeKeys", [respTextOf(dbsize)]) },
            if (respIsError(dbsize)) { classifyCheckFailure(respErrorText(dbsize)) } else { "" })

        // SCAN 单页可能合法地返回 0 个键（大 keyspace 下 cursor 未必归零），
        // 所以翻页直到拿到样本或 cursor 归零，避免把大库误判成空库。
        var sampleKey = ""
        var scanOk = true
        var scanDetail = ""
        var cursor = "0"
        var pages: Int64 = 0
        while (true) {
            let scan = this.executor.execute(["SCAN", cursor, "COUNT", "100"])
            if (respIsError(scan)) {
                scanOk = false
                scanDetail = respErrorText(scan)
                break
            }
            let parts = respItemsOf(scan)
            if (parts.size < 2) {
                scanOk = false
                scanDetail = tr("check.data.scanBadReply")
                break
            }
            for (key in respItemsOf(parts[1])) {
                let text = respTextOf(key)
                if (text.size > 0) {
                    sampleKey = text
                    break
                }
            }
            if (sampleKey.size > 0) {
                break
            }
            cursor = respTextOf(parts[0])
            pages += 1
            if (cursor == "0" || pages >= 20) {
                break
            }
        }
        this.record(report, tr("check.data.item.scan"), scanOk,
            if (!scanOk) { scanDetail } else if (sampleKey.size > 0) { tf("check.data.sampleKey", [sampleKey]) } else { tr("check.data.emptyDb") },
            if (scanOk) { "" } else { classifyCheckFailure(scanDetail) })

        if (sampleKey.size == 0) {
            this.record(report, tr("check.data.item.typeShort"), false, tr("check.data.noSampleType"), "skipped")
            this.record(report, tr("check.data.item.readShort"), false, tr("check.data.noSampleRead"), "skipped")
        } else {
            let typeReply = this.executor.execute(["TYPE", sampleKey])
            let typeOk = !respIsError(typeReply)
            let rawType = if (typeOk) { asciiLower(respTextOf(typeReply)) } else { T_UNKNOWN }
            this.record(report, tr("check.data.item.type"), typeOk,
                if (typeOk) { rawType } else { respErrorText(typeReply) },
                if (typeOk) { "" } else { classifyCheckFailure(respErrorText(typeReply)) }
            )
            let meta = KeyMeta()
            meta.key = sampleKey
            meta.rawType = rawType
            meta.typeId = rawType
            meta.exists = true
            let reader = ValueReader(SelfCheckBatchAdapter(this.executor), this.hasJson)
            let view = reader.read(meta, PageRequest.first(64), "")
            // 截断是分页读的正常结果（大值本来就只加载前一段），不算读取失败；
            // 只有解码/探测链真的报错时才判失败。
            let truncatedWord = tr("fmt.truncated")
            let truncated = view.note.size > 0 && view.note.contains(truncatedWord)
            let viewOk = view.typeId.size > 0 && (view.note.size == 0 || truncated)
            this.record(report, tr("check.data.item.readShort"), viewOk,
                view.typeId + (if (view.note.size > 0) { tr("check.data.detailSep") + view.note } else { "" }),
                if (viewOk) { "" } else { "decode_failed" })
        }

        // 只读约束：本地拒绝且一条命令都不发
        let counter = CountingExecutor()
        let writeOp = WriteOp(W_SET, prefix + ":selfcheck")
        writeOp.value = "x"
        let outcome = ValueWriter(true).apply(StringValueHandler(), writeOp, counter)
        let guard = guardWrite(true, T_STRING, writeOp)
        let readOnlyOk = outcome.blocked && !outcome.ok && counter.count == 0 && guard.size > 0
        this.record(report, tr("check.data.item.readonlyShort"), readOnlyOk,
            if (readOnlyOk) { tr("check.data.noCommandSent") } else { tr("check.data.readonlyBad") }, "")

        this.record(report, tr("check.data.item.timeoutShort"), classifyCheckFailure("connect timeout") == "timeout",
            classifyCheckFailure("connect timeout"), "")
        return report
    }

    func record(report: DataCheckReport, name: String, ok: Bool, detail: String, category: String): Unit {
        report.items.add(DataCheckItem(name, ok, detail, category))
    }
}

/** 把失败原文归到自检报告的分类维度。 */
public func classifyCheckFailure(detail: String): String {
    let lower = detail.toAsciiLower()
    if (lower.contains("timeout") || lower.contains("timed out")) {
        return "timeout"
    }
    if (lower.contains("connect") || lower.contains("connection refused") || lower.contains("unreachable")) {
        return "connect_failed"
    }
    if (lower.contains("noauth") || lower.contains("wrongpass") || lower.contains("auth")) {
        return "auth_failed"
    }
    if (lower.contains("wrongtype")) {
        return "wrong_type"
    }
    return "server_error"
}
