package ohos_app_cangjie_entry

import std.collection.ArrayList
import reddy_engine.*
import reddy_engine.format.*
import reddy_engine.core.*
import reddy_engine.text.utf8Encode

/*
 * 值查看适配层：把宿主层会话的 STRLEN / GETRANGE 原始字节接到
 * `reddy_engine.format.FormatController`，探测定型、解码链与视图切换全部在本地完成。
 * 切换格式只重渲染当前字节，不再访问服务端。
 */

class SessionFormatSource <: FormatSource {
    private var conn: ?RedisConn = None

    func attach(target: RedisConn): Unit {
        this.conn = Some(target)
    }

    public func length(key: String): SourceChunk {
        let chunk = SourceChunk()
        chunk.key = key
        match (this.conn) {
            case Some(target) =>
                let total = target.valueLength(key)
                if (total < 0) {
                    chunk.error = "读取值长度失败（键可能已删除）"
                } else {
                    chunk.total = total
                }
            case None => chunk.error = "未连接"
        }
        return chunk
    }

    public func read(key: String, offset: Int64, length: Int64): SourceChunk {
        let chunk = SourceChunk()
        chunk.key = key
        if (length <= 0) {
            return chunk
        }
        match (this.conn) {
            case Some(target) =>
                let (bytes, error) = target.readRange(key, offset, offset + length - 1)
                if (error.size > 0) {
                    chunk.error = error
                } else {
                    chunk.bytes = bytes
                    chunk.total = bytes.size
                }
            case None => chunk.error = "未连接"
        }
        return chunk
    }
}

public class ValueViewer {
    private let source: SessionFormatSource
    private var controller: FormatController
    private var display: DisplayPreferences = DisplayPreferences()

    init() {
        this.source = SessionFormatSource()
        this.controller = FormatController(this.source, FormatLimits.defaults(), ViewPreferences())
    }

    /** 按设置里的探测/展示/全量上限重建控制器；非法组合保持默认值。 */
    func setLimits(probe: Int64, view: Int64, hard: Int64): Unit {
        if (probe <= 0 || view < probe || hard < view) {
            return
        }
        let limits = FormatLimits.defaults()
        limits.probeBytes = probe
        limits.viewBytes = view
        limits.hardBytes = hard
        this.controller = FormatController(this.source, limits, ViewPreferences())
        this.controller.setDisplay(this.display)
    }

    /**
     * 时间/二进制偏好真正参与值渲染：切换设置后，下一次打开或切换视图即按新规则显示。
     * `nowMs` 每次刷新，保证「相对时间」不是首次打开时的快照。
     */
    func setDisplay(timeMode: String, binaryMode: String, nowMs: Int64): Unit {
        this.display.timeMode = timeMode
        this.display.binaryMode = binaryMode
        this.display.nowMs = nowMs
        this.controller.setDisplay(this.display)
    }

    func open(conn: RedisConn, key: String): FormatState {
        this.source.attach(conn)
        let state = this.controller.open(key, "")
        this.controller.setDisplay(this.display)
        return state
    }

    func switchTo(formatId: String): FormatState {
        return this.controller.switchTo(formatId)
    }

    func loadAll(): FormatState {
        return this.controller.loadAll(LoadProgress())
    }
}

func indentOf(depth: Int64): String {
    var out = ""
    var i: Int64 = 0
    while (i < depth) {
        out = out + "  "
        i += 1
    }
    return out
}

func joinLines(lines: ArrayList<String>): String {
    var out = ""
    for (line in lines) {
        if (out.size > 0) {
            out = out + "\n"
        }
        out = out + line
    }
    return out
}

/** 当前视图的正文：优先单值文本，其次富文本行，最后结构化行。 */
public func valueBody(state: FormatState): String {
    if (state.text.size > 0) {
        return state.text
    }
    if (state.lines.size > 0) {
        let lines = ArrayList<String>()
        for (line in state.lines) {
            lines.add(indentOf(line.depth) + line.text())
        }
        return joinLines(lines)
    }
    if (state.rows.size > 0) {
        let lines = ArrayList<String>()
        for (row in state.rows) {
            lines.add(indentOf(row.depth) + row.label + " = " + row.value)
        }
        return joinLines(lines)
    }
    return ""
}

public func valueSummary(state: FormatState): String {
    let kind = if (state.detectedType.size > 0) { state.detectedType } else { state.format }
    var summary = kind + " · " + formatBytes(state.total)
    if (state.truncated) {
        summary = summary + " · 已截断 · 已载 " + formatBytes(state.loaded) + " / 共 " + formatBytes(state.total)
    }
    return summary
}

public func valueNote(state: FormatState): String {
    return state.note
}

public func valueFormatIds(state: FormatState): ArrayList<String> {
    let ids = ArrayList<String>()
    for (candidate in state.viewCandidates) {
        ids.add(candidate.id)
    }
    return ids
}

public func valueFormatLabels(state: FormatState): ArrayList<String> {
    let labels = ArrayList<String>()
    for (candidate in state.viewCandidates) {
        labels.add(candidate.label)
    }
    return labels
}

/** 把 RedisConn 适配成引擎写命令执行器。 */
class ConnCommandExecutor <: CommandExecutor {
    private let conn: RedisConn

    init(conn: RedisConn) {
        this.conn = conn
    }

    public func execute(command: Array<String>): RespValue {
        if (command.size == 0) {
            return RespError("空命令")
        }
        let args = ArrayList<String>()
        var i: Int64 = 1
        while (i < command.size) {
            args.add(command[i])
            i += 1
        }
        let text = this.conn.run(command[0], args)
        if (text.startsWith("ERR ")) {
            return RespError(text["ERR ".size..])
        }
        return RespSimple(text)
    }
}

/**
 * 字符串整值写回：只读与未知类型在本地拦截，不发送任何命令。
 * 返回空串表示成功；否则返回可读失败原因。
 */
func writeStringValue(conn: RedisConn, key: String, value: String, readOnly: Bool): String {
    let op = WriteOp(W_SET, key)
    op.value = value
    let guard = guardWrite(readOnly, T_STRING, op)
    if (guard.size > 0) {
        return guard
    }
    match (handlerFor(T_STRING, false)) {
        case Some(handler) =>
            let writer = ValueWriter(readOnly)
            let outcome = writer.apply(handler, op, ConnCommandExecutor(conn))
            if (outcome.ok) {
                return ""
            }
            return outcome.message
        case None => return "字符串处理器不可用"
    }
}

