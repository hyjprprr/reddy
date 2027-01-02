package ohos_app_cangjie_entry

import std.collection.ArrayList
import reddy_engine.i18n.tf
import reddy_engine.*
import reddy_engine.format.*
import reddy_engine.core.*
import reddy_engine.text.utf8Encode
import reddy_engine.i18n.tr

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
                    chunk.error = tr("ui.err.readValueLengthFailed")
                } else {
                    chunk.total = total
                }
            case None => chunk.error = tr("conn.state.disconnected")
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
            case None => chunk.error = tr("conn.state.disconnected")
        }
        return chunk
    }
}

public class ValueViewer {
    private let source: SessionFormatSource
    private var prefs: ViewPreferences = ViewPreferences()
    private var limits: FormatLimits = FormatLimits.defaults()
    private var controller: FormatController
    private var display: DisplayPreferences = DisplayPreferences()
    /** 当前打开的键：切换格式时按该键记住偏好。 */
    private var currentKey: String = ""

    init() {
        this.source = SessionFormatSource()
        this.controller = FormatController(this.source, this.limits, this.prefs)
    }

    /** 从 preferences 加载视图偏好并重建控制器（启动时、打开首个键前调用）。 */
    func loadPreferences(): Unit {
        this.prefs = loadViewPreferences()
        this.rebuildController()
    }

    private func rebuildController(): Unit {
        this.controller = FormatController(this.source, this.limits, this.prefs)
        this.controller.setDisplay(this.display)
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
        this.limits = limits
        this.rebuildController()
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
        this.currentKey = key
        let state = this.controller.open(key, "")
        this.controller.setDisplay(this.display)
        return state
    }

    /** 手动切换格式：切换后按精确键记住并落盘，下次打开同一键自动恢复。 */
    func switchTo(formatId: String): FormatState {
        let state = this.controller.switchTo(formatId)
        if (this.currentKey.size > 0 && state.format.size > 0) {
            this.prefs.rememberKey(this.currentKey, state.format)
            saveViewPreferences(this.prefs)
        }
        return state
    }

    /** 记住当前格式（scope: key / prefix），由引擎生成提示并持久化。 */
    func remember(scope: String): String {
        let message = this.controller.remember(scope)
        saveViewPreferences(this.prefs)
        return message
    }

    /** 键被删除后清除其精确偏好，避免残留全量文档持续增长。 */
    func forgetKey(key: String): Unit {
        if (key.size == 0) {
            return
        }
        this.prefs.forgetKey(key)
        saveViewPreferences(this.prefs)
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

/** 编辑入口拿原始文本：不看当前视图，始终解码当前链路层的原始字节。 */
public func valueRawText(state: FormatState): String {
    if (state.steps.size == 0) {
        return state.text
    }
    let layer = if (state.layer >= 0 && state.layer < state.steps.size) { state.layer } else { 0 }
    return utf8Decode(state.steps[layer].bytes)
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
        summary = summary + tf("value.prefix.truncated", [formatBytes(state.loaded), formatBytes(state.total)])
    }
    return summary
}

public func valueNote(state: FormatState): String {
    return state.note
}

/**
 * 值页视图页签：文本 / 探测到的其它格式 / JSON / YAML / HEX 常驻。
 *
 * 参考版只列探测候选，YAML 未被识别时用户就找不到入口；这里把 JSON/YAML
 * 作为可手动切换的固定视图，HEX 用英文简称，避免出现「十六进制」。
 */
public func valueFormatIds(state: FormatState): ArrayList<String> {
    let ids = ArrayList<String>()
    ids.add(F_TEXT)
    for (candidate in state.viewCandidates) {
        if (candidate.id != F_TEXT && candidate.id != F_JSON && candidate.id != F_YAML &&
            candidate.id != F_HEX && !ids.contains(candidate.id)) {
            ids.add(candidate.id)
        }
    }
    if (!ids.contains(F_JSON)) {
        ids.add(F_JSON)
    }
    if (!ids.contains(F_YAML)) {
        ids.add(F_YAML)
    }
    ids.add(F_HEX)
    return ids
}

public func valueFormatLabels(state: FormatState): ArrayList<String> {
    let labels = ArrayList<String>()
    for (id in valueFormatIds(state)) {
        if (id == F_JSON) {
            labels.add("JSON")
        } else if (id == F_YAML) {
            labels.add("YAML")
        } else if (id == F_HEX) {
            labels.add("HEX")
        } else if (id == F_TEXT) {
            labels.add(tr("value.format.text"))
        } else {
            var label = id
            for (candidate in state.viewCandidates) {
                if (candidate.id == id) {
                    label = candidate.label
                }
            }
            labels.add(label)
        }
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
            return RespError(tr("ui.err.emptyCommand"))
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
        case None => return tr("ui.err.stringHandlerUnavailable")
    }
}

