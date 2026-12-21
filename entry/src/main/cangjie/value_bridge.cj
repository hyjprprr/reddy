package ohos_app_cangjie_entry

import std.collection.ArrayList
import std.convert.Parsable
import reddy_engine.*
import reddy_engine.core.*
import reddy_engine.CommandExecutor as EngineExecutor
import ohos.ark_interop.JSCallInfo
import ohos.ark_interop.JSContext
import ohos.ark_interop.JSValue
import reddy_engine.format.joinStrings
import redis_sdk.client.*
import redis_sdk.client.api.*
import reddy_host.*

/**
 * 数据层自检的桥出口：把会话命令适配进引擎的 DataSelfCheck，逐项返回结果。
 *
 * 自检只读不写：PING / DBSIZE / SCAN / TYPE / 读一页值，以及本地只读拦截校验。
 * 任一项失败只记录原因，不中断后续项；连接不可达时依赖项标记为跳过。
 */
class SessionSelfCheckAdapter <: SelfCheckExecutor {
    let sessionId: String
    let timeoutMs: Int64 = 8000

    init(sessionId: String) {
        this.sessionId = sessionId
    }

    public func execute(command: Array<String>): RespValue {
        let replies = this.executeBatch([command])
        if (replies.size == 0) {
            return RespError("command_failed")
        }
        return replies[0]
    }

    public func executeBatch(commands: Array<Array<String>>): Array<RespValue> {
        let out = ArrayList<RespValue>()
        try {
            let messages = executeBatchOnSession(this.sessionId, commands, this.timeoutMs)
            for (message in messages) {
                out.add(wireToResp(messageToWire(message)))
            }
        } catch (err: ReadOnlyViolationException) {
            out.add(RespError("READONLY " + err.message))
        } catch (err: RedisTimeoutException) {
            out.add(RespError("timeout " + err.message))
        } catch (err: RedisServerReplyException) {
            out.add(RespError(err.reply))
        } catch (err: Exception) {
            out.add(RespError(err.message))
        }
        return out.toArray()
    }
}

func valueSelfCheckJson(report: DataCheckReport): String {
    let items = ArrayList<String>()
    for (item in report.items) {
        items.add("{\"name\":\"" + escapeBridgeJson(item.name) + "\",\"ok\":" +
            (if (item.ok) { "true" } else { "false" }) + ",\"detail\":\"" +
            escapeBridgeJson(item.detail) + "\",\"category\":\"" + escapeBridgeJson(item.category) + "\"}")
    }
    return "{\"ok\":true,\"items\":[" + joinStrings(items.toArray(), ",") +
        "],\"summary\":\"" + escapeBridgeJson(report.summary()) +
        "\",\"errorCode\":\"\",\"errorMessage\":\"\"}"
}

func cjValueSelfCheckImpl(runtime: JSContext, callInfo: JSCallInfo): JSValue {
    let sessionId = callInfo[0].toString()
    let hasJson = callInfo[1].toBoolean()
    let prefix = callInfo[2].toString()
    let report = DataSelfCheck(SessionSelfCheckAdapter(sessionId), hasJson).run(prefix)
    return runtime.string(valueSelfCheckJson(report)).toJSValue()
}

/** 值页读取的批量执行器：只用会话连接，不在桥里拼业务命令。 */
class SessionValueExecutor <: BatchExecutor {
    let sessionId: String
    let timeoutMs: Int64 = 8000

    init(sessionId: String) {
        this.sessionId = sessionId
    }

    public func executeBatch(commands: Array<Array<String>>): Array<RespValue> {
        let out = ArrayList<RespValue>()
        try {
            let messages = executeBatchOnSession(this.sessionId, commands, this.timeoutMs)
            for (message in messages) {
                out.add(wireToResp(messageToWire(message)))
            }
        } catch (err: RedisTimeoutException) {
            out.add(RespError("timeout " + err.message))
        } catch (err: RedisServerReplyException) {
            out.add(RespError(err.reply))
        } catch (err: Exception) {
            out.add(RespError(err.message))
        }
        return out.toArray()
    }
}

func booleans(value: Bool): String {
    return if (value) { "true" } else { "false" }
}

func metaJson(meta: KeyMeta): String {
    return "{\"key\":\"" + escapeBridgeJson(meta.key) +
        "\",\"rawType\":\"" + escapeBridgeJson(meta.rawType) +
        "\",\"type\":\"" + escapeBridgeJson(meta.typeId) +
        "\",\"encoding\":\"" + escapeBridgeJson(meta.encoding) +
        "\",\"ttl\":" + meta.ttl.toString() +
        ",\"size\":" + meta.size.toString() +
        ",\"sizeKind\":\"" + escapeBridgeJson(meta.sizeKind) +
        "\",\"sizeSource\":\"" + escapeBridgeJson(meta.sizeSource) +
        "\",\"exists\":" + booleans(meta.exists) +
        ",\"suggestGeo\":" + booleans(meta.suggestGeo) + "}"
}

func viewRowJson(row: ValueRow): String {
    let cells = ArrayList<String>()
    for (cell in row.cells) {
        cells.add("\"" + escapeBridgeJson(cell) + "\"")
    }
    return "{\"id\":\"" + escapeBridgeJson(row.id) + "\",\"cells\":[" + joinStrings(cells.toArray(), ",") +
        "],\"editable\":" + booleans(row.editable) + "}"
}

func viewJson(view: ValueView): String {
    let columns = ArrayList<String>()
    for (column in view.columns) {
        columns.add("\"" + escapeBridgeJson(column) + "\"")
    }
    let rows = ArrayList<String>()
    for (row in view.rows) {
        rows.add(viewRowJson(row))
    }
    return "{\"type\":\"" + escapeBridgeJson(view.typeId) +
        "\",\"label\":\"" + escapeBridgeJson(view.label) +
        "\",\"columns\":[" + joinStrings(columns.toArray(), ",") +
        "],\"rows\":[" + joinStrings(rows.toArray(), ",") +
        "],\"text\":\"" + escapeBridgeJson(view.text) +
        "\",\"cursor\":\"" + escapeBridgeJson(view.cursor) +
        "\",\"hasMore\":" + booleans(view.hasMore) +
        ",\"total\":" + view.total.toString() +
        ",\"truncated\":" + booleans(view.truncated) +
        ",\"note\":\"" + escapeBridgeJson(view.note) + "\"}"
}

func cjValueMetaImpl(runtime: JSContext, callInfo: JSCallInfo): JSValue {
    let requestId = callInfo[0].toString()
    let sessionId = callInfo[1].toString()
    let keys = readStringArray(callInfo[2])
    let hasJson = callInfo[3].toBoolean()
    runFormatAsync(requestId) {
        =>
        let first = KeyMetaReader.phaseOnePlan(keys)
        let metas = KeyMetaReader.decodePhaseOne(first,
            SessionValueExecutor(sessionId).executeBatch(first.commands()), keys)
        let second = KeyMetaReader.phaseTwoPlan(metas, hasJson)
        var finalMetas = metas
        if (second.steps.size > 0) {
            finalMetas = KeyMetaReader.decodePhaseTwo(second,
                SessionValueExecutor(sessionId).executeBatch(second.commands()), metas, hasJson)
        }
        let items = ArrayList<String>()
        for (meta in finalMetas) {
            items.add(metaJson(meta))
        }
        "{\"ok\":true,\"items\":[" + joinStrings(items.toArray(), ",") +
            "],\"errorCode\":\"\",\"errorMessage\":\"\"}"
    }
    return runtime.string("accepted").toJSValue()
}

func cjValuePageImpl(runtime: JSContext, callInfo: JSCallInfo): JSValue {
    let requestId = callInfo[0].toString()
    let sessionId = callInfo[1].toString()
    let hasJson = callInfo[2].toBoolean()
    let key = callInfo[3].toString()
    let rawType = callInfo[4].toString()
    let typeId = callInfo[5].toString()
    let encoding = callInfo[6].toString()
    let cursor = callInfo[7].toString()
    let offset = Int64(callInfo[8].toNumber())
    let limit = Int64(callInfo[9].toNumber())
    let pattern = callInfo[10].toString()
    let order = callInfo[11].toString()
    let desc = callInfo[12].toBoolean()
    let override = callInfo[13].toString()
    runFormatAsync(requestId) {
        =>
        let meta = KeyMeta()
        meta.key = key
        meta.rawType = rawType
        meta.typeId = typeId
        meta.encoding = encoding
        meta.exists = true
        let page = PageRequest.first(if (limit > 0) { limit } else { 100 })
        page.cursor = if (cursor.size > 0) { cursor } else { "0" }
        page.offset = if (offset > 0) { offset } else { 0 }
        page.pattern = pattern
        page.order = if (order.size > 0) { order } else { ORDER_SCORE }
        page.desc = desc
        let view = ValueReader(SessionValueExecutor(sessionId), hasJson).read(meta, page, override)
        "{\"ok\":true,\"view\":" + viewJson(view) + ",\"errorCode\":\"\",\"errorMessage\":\"\"}"
    }
    return runtime.string("accepted").toJSValue()
}
func infoGroupJson(group: InfoGroup): String {
    let fields = ArrayList<String>()
    for (field in group.fields) {
        fields.add("{\"key\":\"" + escapeBridgeJson(field.key) + "\",\"value\":\"" +
            escapeBridgeJson(field.value) + "\"}")
    }
    return "{\"name\":\"" + escapeBridgeJson(group.name) + "\",\"fields\":[" +
        joinStrings(fields.toArray(), ",") + "]}"
}

func keyspaceJson(stat: KeyspaceStat): String {
    return "{\"db\":\"" + escapeBridgeJson(stat.db) + "\",\"keys\":" + stat.keys.toString() +
        ",\"expires\":" + stat.expires.toString() + ",\"avgTtl\":" + stat.avgTtl.toString() + "}"
}

func nodeJson(node: ClusterNodeView): String {
    return "{\"id\":\"" + escapeBridgeJson(node.id) + "\",\"address\":\"" + escapeBridgeJson(node.address) +
        "\",\"role\":\"" + escapeBridgeJson(node.role) + "\",\"slots\":\"" + escapeBridgeJson(node.slots) +
        "\",\"master\":\"" + escapeBridgeJson(node.master) + "\"}"
}

func serverSnapshotJson(snapshot: ServerSnapshot, nodes: Array<ClusterNodeView>, dbSize: Int64,
    dbTotal: Int64): String {
    let groups = ArrayList<String>()
    for (group in snapshot.groups) {
        groups.add(infoGroupJson(group))
    }
    let keyspaces = ArrayList<String>()
    for (stat in snapshot.keyspaces) {
        keyspaces.add(keyspaceJson(stat))
    }
    let distributions = ArrayList<String>()
    for (dist in snapshot.distributions) {
        let groups = ArrayList<String>()
        for (group in dist.groups) {
            groups.add("{\"name\":\"" + escapeBridgeJson(group.key) + "\",\"value\":\"" +
                escapeBridgeJson(group.value) + "\"}")
        }
        distributions.add("{\"db\":\"" + escapeBridgeJson(dist.db) + "\",\"groups\":[" +
            joinStrings(groups.toArray(), ",") + "]}")
    }
    let nodeItems = ArrayList<String>()
    for (node in nodes) {
        nodeItems.add(nodeJson(node))
    }
    return "{\"ok\":true,\"snapshot\":{\"version\":\"" + escapeBridgeJson(snapshot.version) +
        "\",\"mode\":\"" + escapeBridgeJson(snapshot.mode) + "\",\"role\":\"" + escapeBridgeJson(snapshot.role) +
        "\",\"port\":\"" + escapeBridgeJson(snapshot.port) + "\",\"os\":\"" + escapeBridgeJson(snapshot.os) +
        "\",\"uptimeSeconds\":" + snapshot.uptimeSeconds.toString() +
        ",\"usedMemory\":" + snapshot.usedMemory.toString() +
        ",\"maxMemory\":" + snapshot.maxMemory.toString() +
        ",\"memFragmentation\":" + snapshot.memFragmentation.toString() +
        ",\"hits\":" + snapshot.hits.toString() + ",\"misses\":" + snapshot.misses.toString() +
        ",\"hitRate\":" + snapshot.hitRate.toString() +
        ",\"connectedClients\":" + snapshot.connectedClients.toString() +
        ",\"replicas\":" + snapshot.replicas.toString() +
        ",\"rdbLastSave\":" + snapshot.rdbLastSave.toString() +
        ",\"rdbChanges\":" + snapshot.rdbChanges.toString() +
        ",\"aofEnabled\":" + booleans(snapshot.aofEnabled) +
        ",\"groups\":[" + joinStrings(groups.toArray(), ",") + "]" +
        ",\"keyspaces\":[" + joinStrings(keyspaces.toArray(), ",") + "]" +
        ",\"distributions\":[" + joinStrings(distributions.toArray(), ",") + "]}" +
        ",\"nodes\":[" + joinStrings(nodeItems.toArray(), ",") + "]" +
        ",\"dbSize\":" + dbSize.toString() +
        ",\"dbTotal\":" + dbTotal.toString() +
        ",\"errorCode\":\"\",\"errorMessage\":\"\"}"
}

func cjServerProbeImpl(runtime: JSContext, callInfo: JSCallInfo): JSValue {
    let requestId = callInfo[0].toString()
    let sessionId = callInfo[1].toString()
    let cluster = callInfo[2].toBoolean()
    runFormatAsync(requestId) {
        =>
        let executor = SessionValueExecutor(sessionId)
        let infoReplies = executor.executeBatch([["INFO"]])
        if (infoReplies.size == 0) {
            return "{\"ok\":false,\"errorCode\":\"command_failed\",\"errorMessage\":\"INFO 无返回\"}"
        }
        let infoReply = infoReplies[0]
        if (respIsError(infoReply)) {
            return "{\"ok\":false,\"errorCode\":\"" + escapeBridgeJson(classifyServerError(respErrorText(infoReply))) +
                "\",\"errorMessage\":\"" + escapeBridgeJson(respErrorText(infoReply)) + "\"}"
        }
        let snapshot = parseInfo(respTextOf(infoReply))
        var dbSize: Int64 = -1
        let sizeReplies = executor.executeBatch([["DBSIZE"]])
        if (sizeReplies.size > 0 && !respIsError(sizeReplies[0])) {
            dbSize = respIntOf(sizeReplies[0])
        }
        var nodes: Array<ClusterNodeView> = Array<ClusterNodeView>()
        var dbTotal: Int64 = -1
        if (cluster) {
            dbTotal = 1
            let nodeReplies = executor.executeBatch([["CLUSTER", "NODES"]])
            if (nodeReplies.size > 0 && !respIsError(nodeReplies[0])) {
                nodes = parseClusterNodes(respTextOf(nodeReplies[0]))
            }
        } else {
            // CONFIG 可能被 rename/禁用；取不到时由界面退回「非空库数」口径
            let configReplies = executor.executeBatch([["CONFIG", "GET", "databases"]])
            if (configReplies.size > 0 && !respIsError(configReplies[0])) {
                let configItems = respItemsOf(configReplies[0])
                if (configItems.size >= 2) {
                    try {
                        dbTotal = Int64.parse(respTextOf(configItems[1]))
                    } catch (err: Exception) {
                        dbTotal = -1
                    }
                }
            }
        }
        serverSnapshotJson(snapshot, nodes, dbSize, dbTotal)
    }
    return runtime.string("accepted").toJSValue()
}
func cjConnSelectImpl(runtime: JSContext, callInfo: JSCallInfo): JSValue {
    let requestId = callInfo[0].toString()
    let sessionId = callInfo[1].toString()
    let db = Int64(callInfo[2].toNumber())
    runFormatAsync(requestId) {
        =>
        let replies = SessionValueExecutor(sessionId).executeBatch([["SELECT", db.toString()]])
        if (replies.size == 0) {
            return "{\"ok\":false,\"success\":false,\"errorCode\":\"command_failed\",\"errorMessage\":\"SELECT 无返回\"}"
        }
        let reply = replies[0]
        let error = respIsError(reply)
        let success = selectSucceeded(respTextOf(reply), error)
        let code = if (error) { classifyServerError(respErrorText(reply)) } else { "" }
        let message = if (error) { respErrorText(reply) } else { "" }
        "{\"ok\":true,\"success\":" + booleans(success) + ",\"errorCode\":\"" + escapeBridgeJson(code) +
            "\",\"errorMessage\":\"" + escapeBridgeJson(message) + "\"}"
    }
    return runtime.string("accepted").toJSValue()
}
/** 直接发 CONFIG GET databases：绕开命令类型解析，避免 SDK 对 CONFIG 的固定参数假设。 */
func configDbTotalRaw(sessionId: String): Int64 {
    try {
        let client = requireClient(sessionId)
        let args = CommandArgs()
        args.add("GET")
        args.add("databases")
        let reply = client.getCommandExecutor().executeCommand(RedisCommand("CONFIG", args))
        let items = respItemsOf(wireToResp(messageToWire(reply)))
        if (items.size >= 2) {
            return Int64.parse(respTextOf(items[1]))
        }
    } catch (err: Exception) {
        return -1
    }
    return -1
}
func consoleLineJson(line: ConsoleLine): String {
    return "{\"text\":\"" + escapeBridgeJson(line.text) + "\",\"kind\":\"" +
        escapeBridgeJson(line.kind) + "\",\"indent\":" + line.indent.toString() + "}"
}

func cjConsoleRunImpl(runtime: JSContext, callInfo: JSCallInfo): JSValue {
    let requestId = callInfo[0].toString()
    let sessionId = callInfo[1].toString()
    let line = callInfo[2].toString()
    let readOnly = callInfo[3].toBoolean()
    runFormatAsync(requestId) {
        =>
        let executor = SessionValueExecutor(sessionId)
        let result = consoleRun(line, { command: Array<String> =>
            let replies = executor.executeBatch([command])
            if (replies.size == 0) {
                RespError("command_failed")
            } else {
                replies[0]
            }
        }, readOnly)
        let lines = ArrayList<String>()
        for (item in result.lines) {
            lines.add(consoleLineJson(item))
        }
        "{\"ok\":" + booleans(result.ok) + ",\"lines\":[" + joinStrings(lines.toArray(), ",") +
            "],\"elapsedMs\":" + result.elapsedMs.toString() +
            ",\"errorCode\":\"" + escapeBridgeJson(result.errorCode) +
            "\",\"errorMessage\":\"" + escapeBridgeJson(result.errorMessage) + "\"}"
    }
    return runtime.string("accepted").toJSValue()
}
func keyTreeRowJson(row: KeyTreeRow): String {
    return "{\"kind\":\"" + escapeBridgeJson(row.kind) +
        "\",\"label\":\"" + escapeBridgeJson(row.label) +
        "\",\"fullKey\":\"" + escapeBridgeJson(row.fullKey) +
        "\",\"path\":\"" + escapeBridgeJson(row.path) +
        "\",\"depth\":" + row.depth.toString() +
        ",\"count\":" + row.count.toString() + "}"
}

/** 键树异步预计算：行数据进来，扁平可见行出去，UI 不再每次 build 重算整棵树。 */
func cjKeyTreeFlatImpl(runtime: JSContext, callInfo: JSCallInfo): JSValue {
    let requestId = callInfo[0].toString()
    let keys = readStringArray(callInfo[1])
    let types = readStringArray(callInfo[2])
    let ttls = readStringArray(callInfo[3])
    let sizes = readStringArray(callInfo[4])
    let expanded = readStringArray(callInfo[5])
    runFormatAsync(requestId) {
        =>
        let rows = ArrayList<KeyRow>()
        var i: Int64 = 0
        while (i < keys.size) {
            let ttl = if (i < ttls.size) { Int64.parse(ttls[i]) } else { -1 }
            let size = if (i < sizes.size) { Int64.parse(sizes[i]) } else { 0 }
            let typeName = if (i < types.size) { types[i] } else { "string" }
            rows.add(KeyRow(keys[i], typeName, ttl, size))
            i += 1
        }
        let flat = flattenIndex(buildKeyIndex(rows.toArray()), expanded)
        let items = ArrayList<String>()
        for (row in flat) {
            items.add(keyTreeRowJson(row))
        }
        "{\"ok\":true,\"rows\":[" + joinStrings(items.toArray(), ",") +
            "],\"errorCode\":\"\",\"errorMessage\":\"\"}"
    }
    return runtime.string("accepted").toJSValue()
}
/** 单命令执行器：只在写入桥内部使用，保持 ArkTS 侧不再拼写命令。 */
class SessionWriteExecutor <: EngineExecutor {
    let sessionId: String
    let timeoutMs: Int64 = 8000

    init(sessionId: String) {
        this.sessionId = sessionId
    }

    public func execute(command: Array<String>): RespValue {
        try {
            let messages = executeBatchOnSession(this.sessionId, [command], this.timeoutMs)
            if (messages.size == 0) {
                return RespError("command_failed")
            }
            return wireToResp(messageToWire(messages[0]))
        } catch (err: ReadOnlyViolationException) {
            return RespError("READONLY " + err.message)
        } catch (err: RedisTimeoutException) {
            return RespError("timeout " + err.message)
        } catch (err: RedisServerReplyException) {
            return RespError(err.reply)
        } catch (err: Exception) {
            return RespError(err.message)
        }
    }
}

func writeOutcomeJson(outcome: WriteOutcome): String {
    return "{\"ok\":" + booleans(outcome.ok) +
        ",\"blocked\":" + booleans(outcome.blocked) +
        ",\"unsupported\":" + booleans(outcome.unsupported) +
        ",\"message\":\"" + escapeBridgeJson(outcome.message) +
        "\",\"effect\":\"" + escapeBridgeJson(outcome.effect) + "\"}"
}

/** 写回出口：命令编排、只读拦截与服务端错误归一都在引擎内完成。 */
func cjValueWriteImpl(runtime: JSContext, callInfo: JSCallInfo): JSValue {
    let sessionId = callInfo[0].toString()
    let handlerId = callInfo[1].toString()
    let op = WriteOp(callInfo[2].toString(), callInfo[3].toString())
    op.field = callInfo[4].toString()
    op.value = callInfo[5].toString()
    op.index = Int64(callInfo[6].toNumber())
    op.score = callInfo[7].toString()
    op.lat = callInfo[8].toString()
    op.ttlSeconds = Int64(callInfo[9].toNumber())
    let readOnly = callInfo[10].toBoolean()
    match (handlerFor(handlerId, true)) {
        case Some(handler) =>
            let outcome = ValueWriter(readOnly).apply(handler, op, SessionWriteExecutor(sessionId))
            return runtime.string(writeOutcomeJson(outcome)).toJSValue()
        case None =>
            let outcome = WriteOutcome.unsupportedOp("当前视图不支持该操作：" + op.kind +
                "（类型 " + handlerId + "）")
            return runtime.string(writeOutcomeJson(outcome)).toJSValue()
    }
}

func stringArrayJson(values: Array<String>): String {
    let parts = ArrayList<String>()
    for (value in values) {
        parts.add("\"" + escapeBridgeJson(value) + "\"")
    }
    return "[" + joinStrings(parts.toArray(), ",") + "]"
}

/** 键过滤：把界面输入翻译成 SCAN 模式，规则在引擎内统一。 */
func cjKeyScanMatchImpl(runtime: JSContext, callInfo: JSCallInfo): JSValue {
    return runtime.string(scanMatch(callInfo[0].toString())).toJSValue()
}

func cjKeyTreeDefaultExpandedImpl(runtime: JSContext, callInfo: JSCallInfo): JSValue {
    let keys = readStringArray(callInfo[0])
    let types = readStringArray(callInfo[1])
    let ttls = readStringArray(callInfo[2])
    let sizes = readStringArray(callInfo[3])
    let rows = ArrayList<KeyRow>()
    var i: Int64 = 0
    while (i < keys.size) {
        let ttl = if (i < ttls.size) { Int64.parse(ttls[i]) } else { -1 }
        let size = if (i < sizes.size) { Int64.parse(sizes[i]) } else { 0 }
        let typeName = if (i < types.size) { types[i] } else { "string" }
        rows.add(KeyRow(keys[i], typeName, ttl, size))
        i += 1
    }
    return runtime.string(stringArrayJson(defaultExpanded(rows.toArray()))).toJSValue()
}

func cjKeyTreeIsExpandedImpl(runtime: JSContext, callInfo: JSCallInfo): JSValue {
    return runtime.boolean(isExpanded(readStringArray(callInfo[0]), callInfo[1].toString())).toJSValue()
}

func cjKeyTreeAccordionImpl(runtime: JSContext, callInfo: JSCallInfo): JSValue {
    return runtime.string(stringArrayJson(accordionToggle(readStringArray(callInfo[0]),
        callInfo[1].toString()))).toJSValue()
}

func cjKeyTreePrefixImpl(runtime: JSContext, callInfo: JSCallInfo): JSValue {
    return runtime.string(keyPrefixOf(callInfo[0].toString())).toJSValue()
}

/** 控制台命令行切分与补全：引号/转义规则只在引擎内实现一次。 */
func cjConsoleSplitImpl(runtime: JSContext, callInfo: JSCallInfo): JSValue {
    let result = splitCommand(callInfo[0].toString())
    return runtime.string("{\"args\":" + stringArrayJson(result.args) +
        ",\"error\":\"" + escapeBridgeJson(result.error) + "\"}").toJSValue()
}

func cjConsoleCompleteImpl(runtime: JSContext, callInfo: JSCallInfo): JSValue {
    let candidates = completeInput(callInfo[0].toString(), readStringArray(callInfo[1]),
        readStringArray(callInfo[2]))
    return runtime.string(stringArrayJson(candidates)).toJSValue()
}

func cjConsoleReplaceLastImpl(runtime: JSContext, callInfo: JSCallInfo): JSValue {
    return runtime.string(replaceLastToken(callInfo[0].toString(), callInfo[1].toString())).toJSValue()
}

func cjThemeNormalizeImpl(runtime: JSContext, callInfo: JSCallInfo): JSValue {
    return runtime.string(normalizeThemeMode(callInfo[0].toString())).toJSValue()
}

func cjThemeResolveDarkImpl(runtime: JSContext, callInfo: JSCallInfo): JSValue {
    return runtime.boolean(resolveDark(callInfo[0].toString(), callInfo[1].toBoolean())).toJSValue()
}

func cjThemeLabelImpl(runtime: JSContext, callInfo: JSCallInfo): JSValue {
    return runtime.string(themeModeLabel(callInfo[0].toString())).toJSValue()
}

func cjThemeNextImpl(runtime: JSContext, callInfo: JSCallInfo): JSValue {
    return runtime.string(nextThemeMode(callInfo[0].toString())).toJSValue()
}

func cjFontScaleImpl(runtime: JSContext, callInfo: JSCallInfo): JSValue {
    return runtime.number(fontScaleFor(callInfo[0].toString())).toJSValue()
}

func cjRefreshParseImpl(runtime: JSContext, callInfo: JSCallInfo): JSValue {
    return runtime.number(Float64(parseRefreshSeconds(callInfo[0].toString()))).toJSValue()
}

func cjRefreshLabelImpl(runtime: JSContext, callInfo: JSCallInfo): JSValue {
    return runtime.string(refreshLabel(Int64(callInfo[0].toNumber()))).toJSValue()
}

func cjRefreshPresetImpl(runtime: JSContext, callInfo: JSCallInfo): JSValue {
    return runtime.boolean(isRefreshPreset(Int64(callInfo[0].toNumber()))).toJSValue()
}

func cjRefreshCountdownImpl(runtime: JSContext, callInfo: JSCallInfo): JSValue {
    return runtime.string(countdownText(Int64(callInfo[0].toNumber()),
        Int64(callInfo[1].toNumber()), callInfo[2].toBoolean())).toJSValue()
}
