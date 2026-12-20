package ohos_app_cangjie_entry

import std.collection.ArrayList
import std.convert.Parsable
import reddy_engine.*
import reddy_engine.format.joinStrings
import ohos.ark_interop.JSCallInfo
import ohos.ark_interop.JSContext
import ohos.ark_interop.JSValue

/**
 * 外壳模型的桥出口：连接分组、断点布局、导航栈、快捷键、订阅/流与常用指令。
 *
 * 规则计算全部在 reddy_engine 内完成；这里只负责把 ArkTS 的扁平数组/标量
 * 还原成引擎类型，再把结果编码成 JSON 供 ArkTS 映射回 DTO。
 */

// ---------------------------------------------------------------- 连接分组

func connNodesFromArrays(kinds: Array<String>, ids: Array<String>, parents: Array<String>): Array<ConnTreeNode> {
    let out = ArrayList<ConnTreeNode>()
    var i: Int64 = 0
    while (i < ids.size) {
        let kind = if (i < kinds.size) { kinds[i] } else { CONN_TREE_ENTRY }
        let parentId = if (i < parents.size) { parents[i] } else { "" }
        out.add(ConnTreeNode(kind, ids[i], parentId))
        i += 1
    }
    return out.toArray()
}

func connFoldersFromArrays(ids: Array<String>, names: Array<String>): Array<ConnFolder> {
    let out = ArrayList<ConnFolder>()
    var i: Int64 = 0
    while (i < ids.size) {
        out.add(ConnFolder(ids[i], if (i < names.size) { names[i] } else { "" }))
        i += 1
    }
    return out.toArray()
}

func connEntriesFromArrays(ids: Array<String>, names: Array<String>, hosts: Array<String>,
    ports: Array<String>): Array<ConnNode> {
    let out = ArrayList<ConnNode>()
    var i: Int64 = 0
    while (i < ids.size) {
        var port: Int64 = 0
        if (i < ports.size) {
            try {
                port = Int64.parse(ports[i])
            } catch (err: Exception) {
                port = 0
            }
        }
        out.add(ConnNode(ids[i], if (i < names.size) { names[i] } else { "" },
            if (i < hosts.size) { hosts[i] } else { "" }, port))
        i += 1
    }
    return out.toArray()
}

func connNodesJson(nodes: Array<ConnTreeNode>): String {
    let items = ArrayList<String>()
    for (node in nodes) {
        items.add("{\"kind\":\"" + escapeBridgeJson(node.kind) +
            "\",\"id\":\"" + escapeBridgeJson(node.id) +
            "\",\"parentId\":\"" + escapeBridgeJson(node.parentId) + "\"}")
    }
    return "[" + joinStrings(items.toArray(), ",") + "]"
}

func connFoldersJson(folders: Array<ConnFolder>): String {
    let items = ArrayList<String>()
    for (folder in folders) {
        items.add("{\"id\":\"" + escapeBridgeJson(folder.id) +
            "\",\"name\":\"" + escapeBridgeJson(folder.name) + "\"}")
    }
    return "[" + joinStrings(items.toArray(), ",") + "]"
}

func connRowsJson(rows: Array<ConnTreeRow>): String {
    let items = ArrayList<String>()
    for (row in rows) {
        items.add("{\"kind\":\"" + escapeBridgeJson(row.kind) +
            "\",\"id\":\"" + escapeBridgeJson(row.id) +
            "\",\"parentId\":\"" + escapeBridgeJson(row.parentId) +
            "\",\"name\":\"" + escapeBridgeJson(row.name) +
            "\",\"depth\":" + row.depth.toString() +
            ",\"expanded\":" + booleans(row.expanded) +
            ",\"count\":" + row.count.toString() + "}")
    }
    return "{\"rows\":[" + joinStrings(items.toArray(), ",") + "]}"
}

func connMutationJson(mutation: ConnTreeMutation): String {
    return "{\"changed\":" + booleans(mutation.changed) +
        ",\"nodes\":" + connNodesJson(mutation.nodes) +
        ",\"folders\":" + connFoldersJson(mutation.folders) +
        ",\"removedEntries\":" + stringArrayJson(mutation.removedEntries) + "}"
}

func cjConnNameImpl(runtime: JSContext, callInfo: JSCallInfo): JSValue {
    let entry = ConnNode("", callInfo[0].toString(), callInfo[1].toString(),
        Int64(callInfo[2].toNumber()))
    return runtime.string(connNameOf(entry)).toJSValue()
}

func cjConnFolderNameImpl(runtime: JSContext, callInfo: JSCallInfo): JSValue {
    let folders = connFoldersFromArrays(readStringArray(callInfo[0]), readStringArray(callInfo[1]))
    return runtime.string(folderNameOf(folders, callInfo[2].toString())).toJSValue()
}

func cjConnIsExpandedImpl(runtime: JSContext, callInfo: JSCallInfo): JSValue {
    return runtime.boolean(connIsExpanded(readStringArray(callInfo[0]), callInfo[1].toString())).toJSValue()
}

func cjConnToggleImpl(runtime: JSContext, callInfo: JSCallInfo): JSValue {
    let expanded = connToggleExpanded(readStringArray(callInfo[0]), callInfo[1].toString())
    return runtime.string(stringArrayJson(expanded)).toJSValue()
}

func cjConnSubtreeImpl(runtime: JSContext, callInfo: JSCallInfo): JSValue {
    let nodes = connNodesFromArrays(readStringArray(callInfo[0]), readStringArray(callInfo[1]),
        readStringArray(callInfo[2]))
    let ids = folderSubtreeIds(nodes, callInfo[3].toString())
    return runtime.string(stringArrayJson(ids)).toJSValue()
}

func cjConnTreeRowsImpl(runtime: JSContext, callInfo: JSCallInfo): JSValue {
    let nodes = connNodesFromArrays(readStringArray(callInfo[0]), readStringArray(callInfo[1]),
        readStringArray(callInfo[2]))
    let folders = connFoldersFromArrays(readStringArray(callInfo[3]), readStringArray(callInfo[4]))
    let entries = connEntriesFromArrays(readStringArray(callInfo[5]), readStringArray(callInfo[6]),
        readStringArray(callInfo[7]), readStringArray(callInfo[8]))
    let rows = connTreeRows(nodes, folders, entries, readStringArray(callInfo[9]))
    return runtime.string(connRowsJson(rows)).toJSValue()
}

func cjConnMoveImpl(runtime: JSContext, callInfo: JSCallInfo): JSValue {
    let kinds = readStringArray(callInfo[0])
    let nodes = connNodesFromArrays(kinds, readStringArray(callInfo[1]), readStringArray(callInfo[2]))
    let moved = connMoveNode(nodes, callInfo[3].toString(), callInfo[4].toString(),
        callInfo[5].toString())
    return runtime.string("{\"changed\":" + booleans(moved.size != nodes.size || !sameConnNodes(nodes, moved)) +
        ",\"nodes\":" + connNodesJson(moved) + "}").toJSValue()
}

func sameConnNodes(left: Array<ConnTreeNode>, right: Array<ConnTreeNode>): Bool {
    if (left.size != right.size) {
        return false
    }
    var i: Int64 = 0
    while (i < left.size) {
        if (left[i].kind != right[i].kind || left[i].id != right[i].id ||
            left[i].parentId != right[i].parentId) {
            return false
        }
        i += 1
    }
    return true
}

func cjConnAddFolderImpl(runtime: JSContext, callInfo: JSCallInfo): JSValue {
    let nodes = connNodesFromArrays(readStringArray(callInfo[0]), readStringArray(callInfo[1]),
        readStringArray(callInfo[2]))
    let folders = connFoldersFromArrays(readStringArray(callInfo[3]), readStringArray(callInfo[4]))
    let mutation = addFolder(nodes, folders, callInfo[5].toString(), callInfo[6].toString(),
        callInfo[7].toString())
    return runtime.string(connMutationJson(mutation)).toJSValue()
}

func cjConnRenameFolderImpl(runtime: JSContext, callInfo: JSCallInfo): JSValue {
    let folders = connFoldersFromArrays(readStringArray(callInfo[0]), readStringArray(callInfo[1]))
    let mutation = renameFolder(folders, callInfo[2].toString(), callInfo[3].toString())
    return runtime.string(connMutationJson(mutation)).toJSValue()
}

func cjConnDeleteFolderImpl(runtime: JSContext, callInfo: JSCallInfo): JSValue {
    let nodes = connNodesFromArrays(readStringArray(callInfo[0]), readStringArray(callInfo[1]),
        readStringArray(callInfo[2]))
    let folders = connFoldersFromArrays(readStringArray(callInfo[3]), readStringArray(callInfo[4]))
    let mutation = deleteFolder(nodes, folders, callInfo[5].toString(), callInfo[6].toBoolean())
    return runtime.string(connMutationJson(mutation)).toJSValue()
}

func cjConnRemoveEntryImpl(runtime: JSContext, callInfo: JSCallInfo): JSValue {
    let nodes = connNodesFromArrays(readStringArray(callInfo[0]), readStringArray(callInfo[1]),
        readStringArray(callInfo[2]))
    let next = removeEntryNode(nodes, callInfo[3].toString())
    return runtime.string("{\"nodes\":" + connNodesJson(next) + "}").toJSValue()
}

// ---------------------------------------------------------------- 断点与布局

func cjBreakpointOfImpl(runtime: JSContext, callInfo: JSCallInfo): JSValue {
    return runtime.string(breakpointOf(callInfo[0].toNumber())).toJSValue()
}

func cjBreakpointLabelImpl(runtime: JSContext, callInfo: JSCallInfo): JSValue {
    return runtime.string(breakpointLabel(callInfo[0].toString())).toJSValue()
}

func cjLayoutPlanImpl(runtime: JSContext, callInfo: JSCallInfo): JSValue {
    let plan = planFor(callInfo[0].toNumber(), callInfo[1].toString())
    return runtime.string("{\"breakpoint\":\"" + escapeBridgeJson(plan.breakpoint) +
        "\",\"columns\":" + plan.columns.toString() +
        ",\"showConns\":" + booleans(plan.showConns) +
        ",\"showKeys\":" + booleans(plan.showKeys) +
        ",\"showValue\":" + booleans(plan.showValue) +
        ",\"connsAsDrawer\":" + booleans(plan.connsAsDrawer) +
        ",\"splittable\":" + booleans(plan.splittable) +
        ",\"railLabels\":" + booleans(plan.railLabels) + "}").toJSValue()
}

func cjScreenAfterResizeImpl(runtime: JSContext, callInfo: JSCallInfo): JSValue {
    return runtime.string(screenAfterResize(callInfo[0].toNumber(), callInfo[1].toString())).toJSValue()
}

func cjClampConnsWidthImpl(runtime: JSContext, callInfo: JSCallInfo): JSValue {
    return runtime.number(clampConnsWidth(callInfo[0].toNumber(), callInfo[1].toNumber(),
        callInfo[2].toNumber())).toJSValue()
}

func cjClampKeysWidthImpl(runtime: JSContext, callInfo: JSCallInfo): JSValue {
    return runtime.number(clampKeysWidth(callInfo[0].toNumber(), callInfo[1].toNumber(),
        callInfo[2].toNumber())).toJSValue()
}

// ---------------------------------------------------------------- 导航栈

func navJson(nav: ShellNav): String {
    return "{\"current\":\"" + escapeBridgeJson(nav.current()) + "\"}"
}

func shellNavFromStack(stack: Array<String>): ShellNav {
    let nav = ShellNav()
    nav.reset(if (stack.size > 0) { stack[0] } else { SCREEN_CONNS })
    var i: Int64 = 1
    while (i < stack.size) {
        nav.push(stack[i])
        i += 1
    }
    return nav
}

func shellNavStackJson(nav: ShellNav): String {
    let items = ArrayList<String>()
    let depth = nav.depth()
    var i: Int64 = 0
    while (i < depth) {
        items.add("\"" + escapeBridgeJson(nav.at(i)) + "\"")
        i += 1
    }
    return "{\"current\":\"" + escapeBridgeJson(nav.current()) +
        "\",\"stack\":[" + joinStrings(items.toArray(), ",") + "]}"
}

func cjNavPushImpl(runtime: JSContext, callInfo: JSCallInfo): JSValue {
    let nav = shellNavFromStack(readStringArray(callInfo[0]))
    nav.push(callInfo[1].toString())
    return runtime.string(shellNavStackJson(nav)).toJSValue()
}

func cjNavPopImpl(runtime: JSContext, callInfo: JSCallInfo): JSValue {
    let nav = shellNavFromStack(readStringArray(callInfo[0]))
    nav.pop()
    return runtime.string(shellNavStackJson(nav)).toJSValue()
}

func cjNavDescribeImpl(runtime: JSContext, callInfo: JSCallInfo): JSValue {
    let nav = shellNavFromStack(readStringArray(callInfo[0]))
    nav.selectedKey = callInfo[1].toString()
    return runtime.string(nav.describe(callInfo[2].toString())).toJSValue()
}

// ---------------------------------------------------------------- 快捷键

func cjShortcutBackImpl(runtime: JSContext, callInfo: JSCallInfo): JSValue {
    return runtime.string(backTarget(callInfo[0].toBoolean(), callInfo[1].toString(),
        callInfo[2].toBoolean())).toJSValue()
}

func cjShortcutOfImpl(runtime: JSContext, callInfo: JSCallInfo): JSValue {
    return runtime.string(shortcutOf(Int64(callInfo[0].toNumber()), callInfo[1].toBoolean(),
        callInfo[2].toBoolean(), callInfo[3].toBoolean())).toJSValue()
}

func cjShortcutHintImpl(runtime: JSContext, callInfo: JSCallInfo): JSValue {
    return runtime.string(shortcutHint(callInfo[0].toString())).toJSValue()
}

// ---------------------------------------------------------------- 常用指令

func cjConsoleNormalizeNameImpl(runtime: JSContext, callInfo: JSCallInfo): JSValue {
    return runtime.string(normalizeCommandName(callInfo[0].toString())).toJSValue()
}

func cjConsoleShortcutRecordImpl(runtime: JSContext, callInfo: JSCallInfo): JSValue {
    let stats = ConsoleShortcuts.fromJson(callInfo[0].toString())
    stats.record(callInfo[1].toString(), Int64(callInfo[2].toNumber()))
    return runtime.string(stats.toJson()).toJSValue()
}

func cjConsoleShortcutTopImpl(runtime: JSContext, callInfo: JSCallInfo): JSValue {
    let stats = ConsoleShortcuts.fromJson(callInfo[0].toString())
    return runtime.string(stringArrayJson(stats.top(Int64(callInfo[1].toNumber())))).toJSValue()
}

func cjConsoleShortcutSanitizeImpl(runtime: JSContext, callInfo: JSCallInfo): JSValue {
    return runtime.string(ConsoleShortcuts.fromJson(callInfo[0].toString()).toJson()).toJSValue()
}

// ---------------------------------------------------------------- 订阅模型

func pubMessageJson(message: PubMessage): String {
    return "{\"kind\":\"" + escapeBridgeJson(message.kind) +
        "\",\"channel\":\"" + escapeBridgeJson(message.channel) +
        "\",\"pattern\":\"" + escapeBridgeJson(message.pattern) +
        "\",\"payload\":\"" + escapeBridgeJson(message.payload) + "\"}"
}

func cjSubFilterImpl(runtime: JSContext, callInfo: JSCallInfo): JSValue {
    let channels = readStringArray(callInfo[0])
    let payloads = readStringArray(callInfo[1])
    let marker = ArrayList<PubMessage>()
    var i: Int64 = 0
    while (i < channels.size) {
        marker.add(PubMessage("message", channels[i], i.toString(),
            if (i < payloads.size) { payloads[i] } else { "" }, ""))
        i += 1
    }
    let filtered = filterMessages(marker.toArray(), callInfo[2].toString(), callInfo[3].toString())
    let indices = ArrayList<String>()
    for (message in filtered) {
        indices.add(message.pattern)
    }
    return runtime.string("[" + joinStrings(indices.toArray(), ",") + "]").toJSValue()
}

func cjSubMessageFromFrameImpl(runtime: JSContext, callInfo: JSCallInfo): JSValue {
    let message = messageFromFrame(readStringArray(callInfo[0]), callInfo[1].toString())
    match (message) {
        case Some(item) => return runtime.string("{\"hit\":true,\"message\":" + pubMessageJson(item) + "}").toJSValue()
        case None => return runtime.string("{\"hit\":false}").toJSValue()
    }
}

func cjSubIsAckImpl(runtime: JSContext, callInfo: JSCallInfo): JSValue {
    return runtime.boolean(isAcknowledgement(readStringArray(callInfo[0]))).toJSValue()
}

func cjSubValidatePublishImpl(runtime: JSContext, callInfo: JSCallInfo): JSValue {
    return runtime.string(validatePublish(callInfo[0].toString(), callInfo[1].toString())).toJSValue()
}

func cjSubRememberImpl(runtime: JSContext, callInfo: JSCallInfo): JSValue {
    let channels = readStringArray(callInfo[0])
    let payloads = readStringArray(callInfo[1])
    let receivers = readStringArray(callInfo[2])
    let existing = ArrayList<PublishReceipt>()
    var i: Int64 = 0
    while (i < channels.size) {
        var count: Int64 = 0
        if (i < receivers.size) {
            try {
                count = Int64.parse(receivers[i])
            } catch (err: Exception) {
                count = 0
            }
        }
        existing.add(PublishReceipt(channels[i], if (i < payloads.size) { payloads[i] } else { "" },
            count, "i:" + i.toString()))
        i += 1
    }
    let item = PublishReceipt(callInfo[3].toString(), callInfo[4].toString(),
        Int64(callInfo[5].toNumber()), "new")
    let kept = rememberPublish(existing.toArray(), item, Int64(callInfo[6].toNumber()))
    let markers = ArrayList<String>()
    for (receipt in kept) {
        if (receipt.time == "new") {
            markers.add("-1")
        } else {
            markers.add(receipt.time[2..receipt.time.size])
        }
    }
    return runtime.string("[" + joinStrings(markers.toArray(), ",") + "]").toJSValue()
}

func cjSubShouldCountUnreadImpl(runtime: JSContext, callInfo: JSCallInfo): JSValue {
    return runtime.boolean(shouldCountUnread(Int64(callInfo[0].toNumber()), callInfo[1].toString(),
        callInfo[2].toString())).toJSValue()
}

func cjSubUnreadLabelImpl(runtime: JSContext, callInfo: JSCallInfo): JSValue {
    return runtime.string(unreadTabLabel(Int64(callInfo[0].toNumber()))).toJSValue()
}

func cjSubCapDrawerImpl(runtime: JSContext, callInfo: JSCallInfo): JSValue {
    return runtime.number(Float64(capDrawerHeight(Int64(callInfo[0].toNumber()),
        Int64(callInfo[1].toNumber())))).toJSValue()
}

func cjSubShouldRescanImpl(runtime: JSContext, callInfo: JSCallInfo): JSValue {
    return runtime.boolean(shouldRescanStream(Int64(callInfo[0].toNumber()),
        Int64(callInfo[1].toNumber()))).toJSValue()
}

func cjSubShouldRebuildImpl(runtime: JSContext, callInfo: JSCallInfo): JSValue {
    return runtime.boolean(shouldRebuildSession(callInfo[0].toString(), callInfo[1].toString())).toJSValue()
}

func cjSubSerializeImpl(runtime: JSContext, callInfo: JSCallInfo): JSValue {
    let kinds = readStringArray(callInfo[0])
    let names = readStringArray(callInfo[1])
    let subs = ArrayList<Subscription>()
    var i: Int64 = 0
    while (i < names.size) {
        subs.add(Subscription(if (i < kinds.size) { kinds[i] } else { SUB_EXACT }, names[i]))
        i += 1
    }
    return runtime.string(serializeSubscriptions(subs.toArray())).toJSValue()
}

func cjSubParseImpl(runtime: JSContext, callInfo: JSCallInfo): JSValue {
    let subs = parseSubscriptions(callInfo[0].toString())
    let items = ArrayList<String>()
    for (sub in subs) {
        items.add("{\"kind\":\"" + escapeBridgeJson(sub.kind) +
            "\",\"name\":\"" + escapeBridgeJson(sub.name) + "\"}")
    }
    return runtime.string("[" + joinStrings(items.toArray(), ",") + "]").toJSValue()
}

func cjSubSetApplyImpl(runtime: JSContext, callInfo: JSCallInfo): JSValue {
    let kinds = readStringArray(callInfo[0])
    let names = readStringArray(callInfo[1])
    let set = SubscriptionSet()
    var i: Int64 = 0
    while (i < names.size) {
        set.add(if (i < kinds.size) { kinds[i] } else { SUB_EXACT }, names[i])
        i += 1
    }
    let operation = callInfo[2].toString()
    let ok = if (operation == "remove") {
        set.remove(callInfo[3].toString(), callInfo[4].toString())
    } else {
        set.add(callInfo[3].toString(), callInfo[4].toString())
    }
    let items = ArrayList<String>()
    let subs = set.all()
    for (sub in subs) {
        items.add("{\"kind\":\"" + escapeBridgeJson(sub.kind) +
            "\",\"name\":\"" + escapeBridgeJson(sub.name) + "\"}")
    }
    return runtime.string("{\"ok\":" + booleans(ok) +
        ",\"items\":[" + joinStrings(items.toArray(), ",") + "]}").toJSValue()
}

func cjSubSetHasImpl(runtime: JSContext, callInfo: JSCallInfo): JSValue {
    let kinds = readStringArray(callInfo[0])
    let names = readStringArray(callInfo[1])
    let set = SubscriptionSet()
    var i: Int64 = 0
    while (i < names.size) {
        set.add(if (i < kinds.size) { kinds[i] } else { SUB_EXACT }, names[i])
        i += 1
    }
    return runtime.boolean(set.has(callInfo[2].toString(), callInfo[3].toString())).toJSValue()
}

func cjSubSetCommandsImpl(runtime: JSContext, callInfo: JSCallInfo): JSValue {
    let kinds = readStringArray(callInfo[0])
    let names = readStringArray(callInfo[1])
    let set = SubscriptionSet()
    var i: Int64 = 0
    while (i < names.size) {
        set.add(if (i < kinds.size) { kinds[i] } else { SUB_EXACT }, names[i])
        i += 1
    }
    let items = ArrayList<String>()
    for (command in set.subscribeCommands()) {
        items.add(stringArrayJson(command))
    }
    return runtime.string("[" + joinStrings(items.toArray(), ",") + "]").toJSValue()
}

// ---------------------------------------------------------------- Stream 模型

func streamFieldsFromFlat(flat: Array<String>): Array<Array<String>> {
    let out = ArrayList<Array<String>>()
    var i: Int64 = 0
    while (i + 1 < flat.size) {
        out.add([flat[i], flat[i + 1]])
        i += 2
    }
    return out.toArray()
}

func streamFieldsJson(fields: Array<Array<String>>): String {
    let items = ArrayList<String>()
    for (pair in fields) {
        items.add(stringArrayJson(pair))
    }
    return "[" + joinStrings(items.toArray(), ",") + "]"
}

func cjStreamCountImpl(runtime: JSContext, callInfo: JSCallInfo): JSValue {
    let ids = readStringArray(callInfo[0])
    let entries = ArrayList<StreamEntry>()
    for (id in ids) {
        entries.add(StreamEntry(id, Array<Array<String>>()))
    }
    return runtime.number(Float64(countEntries(entries.toArray()))).toJSValue()
}

func cjStreamXaddImpl(runtime: JSContext, callInfo: JSCallInfo): JSValue {
    let args = xaddCommand(callInfo[0].toString(), streamFieldsFromFlat(readStringArray(callInfo[1])))
    return runtime.string(stringArrayJson(args)).toJSValue()
}

func cjStreamValidateXaddImpl(runtime: JSContext, callInfo: JSCallInfo): JSValue {
    return runtime.string(validateXadd(callInfo[0].toString(),
        streamFieldsFromFlat(readStringArray(callInfo[1])))).toJSValue()
}

func cjStreamPairsToArgsImpl(runtime: JSContext, callInfo: JSCallInfo): JSValue {
    let flat = readStringArray(callInfo[0])
    let pairs = ArrayList<FieldPair>()
    var i: Int64 = 0
    while (i + 1 < flat.size) {
        pairs.add(FieldPair(flat[i], flat[i + 1]))
        i += 2
    }
    return runtime.string(streamFieldsJson(fieldPairsToArgs(pairs.toArray()))).toJSValue()
}

func cjStreamFilterPairsImpl(runtime: JSContext, callInfo: JSCallInfo): JSValue {
    let flat = readStringArray(callInfo[0])
    let pairs = ArrayList<FieldPair>()
    var i: Int64 = 0
    while (i + 1 < flat.size) {
        pairs.add(FieldPair(flat[i], flat[i + 1]))
        i += 2
    }
    let next = filterFieldPairs(pairs.toArray(), Int64(callInfo[1].toNumber()))
    let out = ArrayList<String>()
    for (pair in next) {
        out.add(pair.field)
        out.add(pair.value)
    }
    return runtime.string(stringArrayJson(out.toArray())).toJSValue()
}

func cjStreamXackImpl(runtime: JSContext, callInfo: JSCallInfo): JSValue {
    return runtime.string(stringArrayJson(xackCommand(callInfo[0].toString(),
        callInfo[1].toString(), callInfo[2].toString()))).toJSValue()
}

func cjStreamGroupFromPairsImpl(runtime: JSContext, callInfo: JSCallInfo): JSValue {
    let group = groupFromPairs(streamFieldsFromFlat(readStringArray(callInfo[0])))
    return runtime.string("{\"name\":\"" + escapeBridgeJson(group.name) +
        "\",\"consumers\":" + group.consumers.toString() +
        ",\"pending\":" + group.pending.toString() +
        ",\"lag\":" + group.lag.toString() + "}").toJSValue()
}

func cjStreamXgroupCreateImpl(runtime: JSContext, callInfo: JSCallInfo): JSValue {
    return runtime.string(stringArrayJson(xgroupCreateCommand(callInfo[0].toString(),
        callInfo[1].toString()))).toJSValue()
}

func cjStreamXgroupDestroyImpl(runtime: JSContext, callInfo: JSCallInfo): JSValue {
    return runtime.string(stringArrayJson(xgroupDestroyCommand(callInfo[0].toString(),
        callInfo[1].toString()))).toJSValue()
}

func cjStreamXreadGroupImpl(runtime: JSContext, callInfo: JSCallInfo): JSValue {
    return runtime.string(stringArrayJson(xreadGroupCommand(callInfo[0].toString(),
        callInfo[1].toString(), callInfo[2].toString(), Int64(callInfo[3].toNumber()),
        callInfo[4].toBoolean()))).toJSValue()
}

func cjStreamXclaimImpl(runtime: JSContext, callInfo: JSCallInfo): JSValue {
    return runtime.string(stringArrayJson(xclaimCommand(callInfo[0].toString(),
        callInfo[1].toString(), callInfo[2].toString(), Int64(callInfo[3].toNumber()),
        readStringArray(callInfo[4])))).toJSValue()
}

func cjStreamValidateConsumerImpl(runtime: JSContext, callInfo: JSCallInfo): JSValue {
    return runtime.string(validateConsumerName(callInfo[0].toString())).toJSValue()
}

func cjStreamMergeImpl(runtime: JSContext, callInfo: JSCallInfo): JSValue {
    let existing = ArrayList<StreamEntry>()
    for (id in readStringArray(callInfo[0])) {
        existing.add(StreamEntry(id, Array<Array<String>>()))
    }
    let incoming = ArrayList<StreamEntry>()
    for (id in readStringArray(callInfo[1])) {
        incoming.add(StreamEntry(id, Array<Array<String>>()))
    }
    let merged = mergeNewEntries(existing.toArray(), incoming.toArray())
    let ids = ArrayList<String>()
    for (entry in merged) {
        ids.add(entry.id)
    }
    return runtime.string(stringArrayJson(ids.toArray())).toJSValue()
}

func cjStreamAckImpl(runtime: JSContext, callInfo: JSCallInfo): JSValue {
    let pending = ArrayList<PendingEntry>()
    for (id in readStringArray(callInfo[0])) {
        pending.add(PendingEntry(id, "", 0, 0))
    }
    let group = ConsumerGroup("", 0, Int64(callInfo[1].toNumber()), -1)
    let found = ackPending(pending, group, callInfo[2].toString())
    return runtime.string("{\"found\":" + booleans(found) +
        ",\"pending\":" + group.pending.toString() + "}").toJSValue()
}

func cjStreamClaimImpl(runtime: JSContext, callInfo: JSCallInfo): JSValue {
    let ids = readStringArray(callInfo[0])
    let consumers = readStringArray(callInfo[1])
    let deliveries = readStringArray(callInfo[2])
    let idle = readStringArray(callInfo[3])
    let pending = ArrayList<PendingEntry>()
    var i: Int64 = 0
    while (i < ids.size) {
        var deliveryCount: Int64 = 0
        var idleMs: Int64 = 0
        if (i < deliveries.size) {
            try {
                deliveryCount = Int64.parse(deliveries[i])
            } catch (err: Exception) {
                deliveryCount = 0
            }
        }
        if (i < idle.size) {
            try {
                idleMs = Int64.parse(idle[i])
            } catch (err: Exception) {
                idleMs = 0
            }
        }
        pending.add(PendingEntry(ids[i], if (i < consumers.size) { consumers[i] } else { "" },
            idleMs, deliveryCount))
        i += 1
    }
    let found = claimPending(pending.toArray(), callInfo[4].toString(), callInfo[5].toString())
    let nextConsumers = ArrayList<String>()
    let nextDeliveries = ArrayList<String>()
    let nextIdle = ArrayList<String>()
    for (entry in pending) {
        nextConsumers.add(entry.consumer)
        nextDeliveries.add(entry.deliveries.toString())
        nextIdle.add(entry.idleMs.toString())
    }
    return runtime.string("{\"found\":" + booleans(found) +
        ",\"consumers\":" + stringArrayJson(nextConsumers.toArray()) +
        ",\"deliveries\":" + stringArrayJson(nextDeliveries.toArray()) +
        ",\"idle\":" + stringArrayJson(nextIdle.toArray()) + "}").toJSValue()
}
