package ohos_app_cangjie_entry

import std.collection.ArrayList
import std.sync.Mutex
import ohos.base.launch
import ohos.ark_interop.JSCallInfo
import ohos.ark_interop.JSContext
import ohos.ark_interop.JSFunction
import ohos_app_cangjie_entry.adapters.probeAdapters
import ohos.ark_interop.JSValue
import ohos.app.ability.ui_ability.UIAbilityContext
import ohos.app.ability.ui_ability.createUIAbilityContextFromJSValue
import ohos.data.preferences.Preferences
import ohos.data.preferences.PreferencesValueType
import ohos.window.getLastWindow

/**
 * W0 探针：验证 ArkTS 注入的 UIAbilityContext 在仓颉侧可用于 preferences 与 window。
 * 真机取不到能力时返回结构化文本，不抛异常，便于 hdc 日志直接判定。
 */
var hostContext: ?UIAbilityContext = None
let HOST_PROBE_PREFS = "reddy_host_probe"
let HOST_PROBE_KEY = "probe"

func appendPart(parts: ArrayList<String>, text: String): Unit {
    parts.add(text)
}

func joinParts(parts: ArrayList<String>): String {
    var out = ""
    var index: Int64 = 0
    for (part in parts) {
        if (index > 0) {
            out = out + " "
        }
        out = out + part
        index = index + 1
    }
    return out
}

func probePreferences(context: UIAbilityContext): String {
    try {
        let prefs = Preferences.getPreferences(context, HOST_PROBE_PREFS)
        prefs.put(HOST_PROBE_KEY, PreferencesValueType.StringData("ok"))
        prefs.flush()
        let read = prefs.get(HOST_PROBE_KEY, PreferencesValueType.StringData(""))
        match (read) {
            case PreferencesValueType.StringData(value) => return "prefs=ok:${value}"
            case _ => return "prefs=unexpected_type"
        }
    } catch (err: Exception) {
        return "prefs=failed:${err.message}"
    }
}

func probeWindow(context: UIAbilityContext): String {
    try {
        let win = getLastWindow(context)
        let rect = win.getWindowProperties().windowRect
        return "window=ok:${rect.width}x${rect.height}"
    } catch (err: Exception) {
        return "window=failed:${err.message}"
    }
}

func cjHostInitImpl(runtime: JSContext, callInfo: JSCallInfo): JSValue {
    let value = callInfo[0]
    if (value.isUndefined() || value.isNull()) {
        return runtime.string("host=missing_context").toJSValue()
    }
    try {
        hostContext = Some(createUIAbilityContextFromJSValue(runtime, value))
        return runtime.string("host=injected").toJSValue()
    } catch (err: Exception) {
        return runtime.string("host=convert_failed:${err.message}").toJSValue()
    }
}

func cjHostProbeImpl(runtime: JSContext, _: JSCallInfo): JSValue {
    match (hostContext) {
        case None => return runtime.string("host=not_initialized").toJSValue()
        case Some(context) =>
            let parts = ArrayList<String>()
            appendPart(parts, probePreferences(context))
            appendPart(parts, probeWindow(context))
            return runtime.string(joinParts(parts)).toJSValue()
    }
}

var asyncCallback: ?JSFunction = None
var asyncContext: ?JSContext = None
let asyncMutex = Mutex()

func cjAsyncSetCallbackImpl(runtime: JSContext, callInfo: JSCallInfo): JSValue {
    if (!callInfo[0].isFunction()) {
        return runtime.string("callback=missing").toJSValue()
    }
    synchronized(asyncMutex) {
        asyncContext = Some(runtime)
        asyncCallback = Some(callInfo[0].asFunction())
    }
    return runtime.string("callback=registered").toJSValue()
}

func cjAsyncBeginImpl(runtime: JSContext, callInfo: JSCallInfo): JSValue {
    let requestId = callInfo[0].toString()
    let payload = callInfo[1].toString()
    var callbackHolder: ?JSFunction = None
    var contextHolder: ?JSContext = None
    synchronized(asyncMutex) {
        callbackHolder = asyncCallback
        contextHolder = asyncContext
    }
    let callbackCopy = callbackHolder
    let contextCopy = contextHolder
    spawn {
        let result = payload + "|done"
        if (let Some(callback) <- callbackCopy) {
            if (let Some(context) <- contextCopy) {
                launch {
                    => try {
                        context.newScope {
                            =>
                            let args = [context.string(requestId).toJSValue(), context.string(result).toJSValue()]
                            callback.call(args)
                        }
                    } catch (err: Exception) {
                        ()
                    }
                }
            }
        }
    }
    return runtime.string("accepted").toJSValue()
}

func cjHostAdapterProbeImpl(runtime: JSContext, _: JSCallInfo): JSValue {
    match (hostContext) {
        case None => return runtime.string("adapter=not_initialized").toJSValue()
        case Some(context) => try {
            return runtime.string(probeAdapters(context)).toJSValue()
        } catch (err: Exception) {
            return runtime.string("adapter=failed:").toJSValue()
        }
    }
}
