package ohos_app_cangjie_entry

import std.collection.ArrayList
import std.collection.HashMap
import std.convert.Parsable
import std.sync.Mutex
import ohos.base.launch
import ohos.ark_interop.JSCallInfo
import ohos.ark_interop.JSContext
import ohos.ark_interop.JSFunction
import ohos.ark_interop.JSValue
import reddy_engine.*
import reddy_engine.format.*
import redis_sdk.client.*
import redis_sdk.client.api.*
import reddy_host.*

/**
 * 格式化能力的异步出口。
 *
 * 一次请求返回整屏 FormatState（JSON 文本），计算在工作线程完成，
 * 结果经 `ohos.base.launch` 投递回主线程，避免大值解析占用 ArkTS 线程。
 * 切换视图/层/加载更多只读取引擎内已缓存的字节，不再向服务端发命令。
 */

/** 用会话连接读原始字节；只发 STRLEN / GETRANGE。 */
class SessionFormatSource <: FormatSource {
    let sessionId: String

    init(sessionId: String) {
        this.sessionId = sessionId
    }

    public func length(key: String): SourceChunk {
        let chunk = SourceChunk()
        chunk.key = key
        try {
            let client = requireClient(this.sessionId)
            let reply = executeRaw(client, CommandType.STRLEN, singleArg(key), 8000)
            chunk.total = Int64.parse(reply.toString())
        } catch (err: Exception) {
            chunk.error = err.message
        }
        return chunk
    }

    public func read(key: String, offset: Int64, length: Int64): SourceChunk {
        let chunk = SourceChunk()
        chunk.key = key
        if (length <= 0) {
            return chunk
        }
        try {
            let client = requireClient(this.sessionId)
            let args = CommandArgs()
            args.add(key)
            args.add(offset.toString())
            args.add((offset + length - 1).toString())
            let reply = client.getCommandExecutor().executeCommand(RedisCommand("GETRANGE", args))
            match (reply) {
                case bulk: BulkStringRedisMessage => match (bulk.getByteArray()) {
                    case Some(bytes) => chunk.bytes = bytes
                    case None => chunk.error = "GETRANGE 返回空字节"
                }
                case err: ErrorRedisMessage => chunk.error = err.getValue()
                case _ => chunk.error = "GETRANGE 返回值不是字符串"
            }
        } catch (err: Exception) {
            chunk.error = err.message
        }
        return chunk
    }
}

class FormatRequestSlot {
    var controller: ?FormatController = None
    var prefs: ViewPreferences = ViewPreferences()
}

let formatSlots = HashMap<String, FormatRequestSlot>()
let formatSlotsMutex = Mutex()

func putFormatSlot(id: String, slot: FormatRequestSlot): Unit {
    synchronized(formatSlotsMutex) {
        formatSlots[id] = slot
    }
}

func getFormatSlot(id: String): ?FormatRequestSlot {
    synchronized(formatSlotsMutex) {
        return formatSlots.get(id)
    }
}

func removeFormatSlot(id: String): Unit {
    synchronized(formatSlotsMutex) {
        formatSlots.remove(id)
    }
}

func limitsFrom(probeBytes: Int64, viewBytes: Int64, hardBytes: Int64, maxDepth: Int64,
    maxDecodeBytes: Int64): FormatLimits {
    let limits = FormatLimits()
    if (probeBytes > 0) {
        limits.probeBytes = probeBytes
    }
    if (viewBytes > 0) {
        limits.viewBytes = viewBytes
    }
    if (hardBytes > 0) {
        limits.hardBytes = hardBytes
    }
    if (maxDepth > 0) {
        limits.maxDecodeDepth = maxDepth
    }
    if (maxDecodeBytes > 0) {
        limits.maxDecodeBytes = maxDecodeBytes
    }
    return limits
}

func formatReplyJson(ok: Bool, stateJson: String, code: String, message: String): String {
    if (ok) {
        return "{\"ok\":true,\"state\":" + stateJson + ",\"errorCode\":\"\",\"errorMessage\":\"\"}"
    }
    return "{\"ok\":false,\"state\":null,\"errorCode\":\"" + escapeBridgeJson(code) +
        "\",\"errorMessage\":\"" + escapeBridgeJson(message) + "\"}"
}

func hex4(r: Rune): String {
    let value = Int64(UInt32(r))
    let digits = ["0", "1", "2", "3", "4", "5", "6", "7", "8", "9", "a", "b", "c", "d", "e", "f"]
    let out = StringBuilder()
    out.append("\\u")
    out.append(digits[(value >> 12) & 0xF])
    out.append(digits[(value >> 8) & 0xF])
    out.append(digits[(value >> 4) & 0xF])
    out.append(digits[value & 0xF])
    return out.toString()
}

func escapeBridgeJson(text: String): String {
    let sb = StringBuilder()
    for (r in text.toRuneArray()) {
        if (r == r'"') {
            sb.append("\\\"")
        } else if (r == r'\\') {
            sb.append("\\\\")
        } else if (r == r'\n') {
            sb.append("\\n")
        } else if (r == r'\r') {
            sb.append("\\r")
        } else if (r == r'\t') {
            sb.append("\\t")
        } else if (UInt32(r) < 0x20) {
            sb.append(hex4(r))
        } else {
            sb.append(runeText(r))
        }
    }
    return sb.toString()
}

/** 计算完成后回主线程调用 ArkTS 注册的 `(requestId, result)` 回调。 */
func deliverFormatResult(requestId: String, result: String): Unit {
    var callbackHolder: ?JSFunction = None
    var contextHolder: ?JSContext = None
    synchronized(asyncMutex) {
        callbackHolder = asyncCallback
        contextHolder = asyncContext
    }
    if (let Some(callback) <- callbackHolder) {
        if (let Some(context) <- contextHolder) {
            let idCopy = requestId
            let resultCopy = result
            launch {
                => try {
                    context.newScope {
                        =>
                        let args = [context.string(idCopy).toJSValue(), context.string(resultCopy).toJSValue()]
                        callback.call(args)
                    }
                } catch (err: Exception) {
                    ()
                }
            }
        }
    }
}

func runFormatAsync(requestId: String, work: () -> String): Unit {
    spawn {
        var result = ""
        try {
            result = work()
        } catch (err: Exception) {
            result = formatReplyJson(false, "", "format_failed", err.message)
        }
        deliverFormatResult(requestId, result)
    }
}

func cjFormatOpenImpl(runtime: JSContext, callInfo: JSCallInfo): JSValue {
    let requestId = callInfo[0].toString()
    let sessionId = callInfo[1].toString()
    let key = callInfo[2].toString()
    let override = callInfo[3].toString()
    let prefsJson = callInfo[4].toString()
    let probeBytes = Int64(callInfo[5].toNumber())
    let viewBytes = Int64(callInfo[6].toNumber())
    let hardBytes = Int64(callInfo[7].toNumber())
    let maxDepth = Int64(callInfo[8].toNumber())
    let maxDecodeBytes = Int64(callInfo[9].toNumber())
    runFormatAsync(requestId) {
        =>
        let slot = FormatRequestSlot()
        slot.prefs = ViewPreferences.fromJson(prefsJson)
        let controller = FormatController(SessionFormatSource(sessionId),
            limitsFrom(probeBytes, viewBytes, hardBytes, maxDepth, maxDecodeBytes), slot.prefs)
        slot.controller = Some(controller)
        putFormatSlot(requestId, slot)
        let state = controller.open(key, override)
        formatReplyJson(true, formatStateToJson(state), "", "")
    }
    return runtime.string("accepted").toJSValue()
}

func cjFormatSwitchImpl(runtime: JSContext, callInfo: JSCallInfo): JSValue {
    let requestId = callInfo[0].toString()
    let format = callInfo[1].toString()
    runFormatAsync(requestId) {
        =>
        match (getFormatSlot(requestId)) {
            case Some(slot) => match (slot.controller) {
                case Some(controller) => formatReplyJson(true,
                    formatStateToJson(controller.switchTo(format)), "", "")
                case None => formatReplyJson(false, "", "not_opened", "格式化会话尚未打开")
            }
            case None => formatReplyJson(false, "", "not_opened", "格式化会话不存在")
        }
    }
    return runtime.string("accepted").toJSValue()
}

func cjFormatLayerImpl(runtime: JSContext, callInfo: JSCallInfo): JSValue {
    let requestId = callInfo[0].toString()
    let layer = Int64(callInfo[1].toNumber())
    runFormatAsync(requestId) {
        =>
        match (getFormatSlot(requestId)) {
            case Some(slot) => match (slot.controller) {
                case Some(controller) => formatReplyJson(true,
                    formatStateToJson(controller.selectLayer(layer)), "", "")
                case None => formatReplyJson(false, "", "not_opened", "格式化会话尚未打开")
            }
            case None => formatReplyJson(false, "", "not_opened", "格式化会话不存在")
        }
    }
    return runtime.string("accepted").toJSValue()
}

func cjFormatLoadAllImpl(runtime: JSContext, callInfo: JSCallInfo): JSValue {
    let requestId = callInfo[0].toString()
    runFormatAsync(requestId) {
        =>
        match (getFormatSlot(requestId)) {
            case Some(slot) => match (slot.controller) {
                case Some(controller) => formatReplyJson(true,
                    formatStateToJson(controller.loadAll(LoadProgress())), "", "")
                case None => formatReplyJson(false, "", "not_opened", "格式化会话尚未打开")
            }
            case None => formatReplyJson(false, "", "not_opened", "格式化会话不存在")
        }
    }
    return runtime.string("accepted").toJSValue()
}

func cjFormatRememberImpl(runtime: JSContext, callInfo: JSCallInfo): JSValue {
    let requestId = callInfo[0].toString()
    let scope = callInfo[1].toString()
    var message = ""
    match (getFormatSlot(requestId)) {
        case Some(slot) => match (slot.controller) {
            case Some(controller) => message = controller.remember(scope)
            case None => message = ""
        }
        case None => message = ""
    }
    let obj = runtime.object()
    obj.setProperty("message", runtime.string(message).toJSValue())
    return obj.toJSValue()
}

func cjFormatCloseImpl(runtime: JSContext, callInfo: JSCallInfo): JSValue {
    removeFormatSlot(callInfo[0].toString())
    return runtime.string("closed").toJSValue()
}

/** 单元格值渲染同样走引擎，返回整屏 FormatState JSON。 */
func selfCheckReplyJson(items: Array<SelfCheckItem>): String {
    let parts = ArrayList<String>()
    for (item in items) {
        parts.add("{\"name\":\"" + escapeBridgeJson(item.name) + "\",\"ok\":" +
            (if (item.ok) { "true" } else { "false" }) + ",\"detail\":\"" +
            escapeBridgeJson(item.detail) + "\"}")
    }
    return "{\"ok\":true,\"items\":[" + joinStrings(parts.toArray(), ",") + "],\"errorCode\":\"\",\"errorMessage\":\"\"}"
}

func cjFormatSelfCheckImpl(runtime: JSContext, callInfo: JSCallInfo): JSValue {
    let requestId = callInfo[0].toString()
    runFormatAsync(requestId) {
        =>
        selfCheckReplyJson(runFormatSelfCheck())
    }
    return runtime.string("accepted").toJSValue()
}
func cjFormatCellImpl(runtime: JSContext, callInfo: JSCallInfo): JSValue {
    let requestId = callInfo[0].toString()
    let text = callInfo[1].toString()
    let format = callInfo[2].toString()
    let layer = Int64(callInfo[3].toNumber())
    runFormatAsync(requestId) {
        =>
        let state = renderCellValue(text, format, layer)
        formatReplyJson(true, formatStateToJson(state), "", "")
    }
    return runtime.string("accepted").toJSValue()
}

func valueProfileJson(profile: ValueProfile): String {
    return "{\"encoding\":\"" + escapeBridgeJson(profile.encoding) +
        "\",\"type\":\"" + escapeBridgeJson(profile.typeName) +
        "\",\"typeKind\":\"" + escapeBridgeJson(profile.typeKind) +
        "\",\"bytes\":" + profile.bytes.toString() +
        ",\"note\":\"" + escapeBridgeJson(profile.note) + "\"}"
}

/** 值详情角标的同步出口：只在打开查看浮层时调用一次，不做高频逐行计算。 */
func cjValueProfileImpl(runtime: JSContext, callInfo: JSCallInfo): JSValue {
    let text = callInfo[0].toString()
    return runtime.string(valueProfileJson(profileValue(text))).toJSValue()
}
