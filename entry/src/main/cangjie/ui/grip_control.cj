package ohos_app_cangjie_entry.ui

import kit.AbilityKit.UIAbilityContext
import reddy_engine.i18n.{tr, tf}
import kit.PerformanceAnalysisKit.Hilog
import ohos.app.ability.ui_ability.*
import ohos.ark_interop.*
import ohos.arkui.state_management.AppStorage
import ohos.base.canIUse
import ohos.business_exception.*
import ohos.data.preferences.*

/*
 * 智感握姿：持久化开关 + DETECT_GESTURE 授权 + 握持手订阅 + 布局镜像状态。
 *
 * Cangjie SDK 未暴露 MultimodalAwarenessKit，这里沿用 file_picker 的 ark_interop 方案：
 * 通过 JSRuntime 加载系统 `@ohos.multimodalAwareness.motion` 与 `@ohos.abilityAccessCtrl`，
 * 回调统一写模块级握姿状态，由设置页 vsync 轮询搬到 @State（不直接跨线程写 UI 状态）。
 */

const GRIP_STORE_NAME: String = "redis_easy_ui"
const GRIP_KEY: String = "grip.enabled"
const GRIP_TAG: String = "ReddyCJ"
const GRIP_HOLDING_EVENT: String = "holdingHandChanged"
const GRIP_OPERATING_EVENT: String = "operatingHandChanged"
const GRIP_PERMISSION: String = "ohos.permission.DETECT_GESTURE"

/** 握持手：right（默认/关闭）或 left；由 motion 回调写入、UI 线程轮询读取。 */
var gripHandState: String = "right"
/** 最近一次订阅/授权结果，供日志与排查。 */
var gripLastStatus: String = ""
var gripSubscribed: Bool = false
/** 权限结果只建标志；真正的 motion 订阅由设置页 vsync 在普通 UI 帧里发起（避免 Promise 回调作用域）。 */
var gripPendingSubscribe: Bool = false

private var gripMotionModule: ?JSObject = None
private var gripMotionCallback: ?JSFunction = None
private var gripEventName: String = GRIP_HOLDING_EVENT

func loadGripEnabled(): Bool {
    match (AppStorage.get<UIAbilityContext>("abilityContext")) {
        case Some(ctx) =>
            try {
                let prefs = Preferences.getPreferences(ctx, GRIP_STORE_NAME)
                match (prefs.get(GRIP_KEY, BoolData(true))) {
                    case BoolData(flag) => return flag
                    case _ => return true
                }
            } catch (err: Exception) {
                Hilog.warn(1, GRIP_TAG, "握姿偏好读取失败 ${err}") // i18n-ignore: log
                return true
            }
        case None => return true
    }
}

func saveGripEnabled(enabled: Bool): Unit {
    match (AppStorage.get<UIAbilityContext>("abilityContext")) {
        case Some(ctx) =>
            try {
                let prefs = Preferences.getPreferences(ctx, GRIP_STORE_NAME)
                prefs.put(GRIP_KEY, BoolData(enabled))
                prefs.flush()
            } catch (err: Exception) {
                Hilog.warn(1, GRIP_TAG, "握姿偏好写入失败 ${err}") // i18n-ignore: log
            }
        case None => ()
    }
}

func currentGripHand(): String {
    return gripHandState
}

func gripJSContext(): ?JSContext {
    match (AppStorage.get<JSRuntime>("jsRuntime")) {
        case Some(runtime) => return Some(runtime.mainContext)
        case None => return None
    }
}

func gripAbilityContextValue(context: JSContext): JSValue {
    match (AppStorage.get<UIAbilityContext>("abilityContext")) {
        case Some(value) => return value.toJSValue(context)
        case None => return context.undefined().toJSValue()
    }
}

func gripNoopConsole(context: JSContext, _: JSCallInfo): JSValue {
    return context.undefined().toJSValue()
}

func gripInstallConsoleShim(context: JSContext): Unit {
    try {
        let global = context.global
        if (global.hasProperty("console")) {
            return
        }
        let consoleObject = context.object()
        let noop = context.function(gripNoopConsole)
        consoleObject["log"] = noop.toJSValue()
        consoleObject["info"] = noop.toJSValue()
        consoleObject["warn"] = noop.toJSValue()
        consoleObject["error"] = noop.toJSValue()
        global["console"] = consoleObject.toJSValue()
    } catch (_: Exception) {
        return
    }
}

/** 加载系统 ArkTS 模块并展开 default 导出（motion/abilityAccessCtrl 均为 export default）。 */
func gripRequireModule(context: JSContext, names: Array<String>): ?JSObject {
    gripInstallConsoleShim(context)
    for (name in names) {
        try {
            let value = context.requireSystemNativeModule(name)
            if (value.isObject()) {
                let object = value.asObject()
                if (object.hasProperty("default")) {
                    let fallback = object["default"]
                    if (fallback.isObject()) {
                        return Some(fallback.asObject())
                    }
                }
                return Some(object)
            }
        } catch (err: BusinessException) {
            Hilog.warn(1, GRIP_TAG, "grip module ${name} unavailable code=${err.code}")
        } catch (_: Exception) {
            Hilog.warn(1, GRIP_TAG, "grip module ${name} unavailable")
        }
    }
    return None
}

func gripJSMessage(value: JSValue): String {
    try {
        if (value.isString()) {
            return value.toString()
        }
        if (value.isObject()) {
            let object = value.asObject()
            if (object.hasProperty("message")) {
                return object["message"].toString()
            }
        }
        return value.toString()
    } catch (_: Exception) {
        return tr("grip.execFailed")
    }
}

func gripPermissionGranted(result: JSValue): Bool {
    try {
        if (!result.isObject()) {
            return false
        }
        let object = result.asObject()
        if (!object.hasProperty("authResults")) {
            return false
        }
        let arr = object["authResults"].asArray()
        var i: Int64 = 0
        while (i < arr.size) {
            if (arr[i].asNumber().toFloat64() == 0.0) {
                return true
            }
            i += 1
        }
    } catch (_: Exception) {
        return false
    }
    return false
}

func gripOnHoldingHand(context: JSContext, callInfo: JSCallInfo): JSValue {
    try {
        let code = callInfo[0].asNumber().toFloat64()
        var hand = ""
        if (code == 1.0) {
            hand = "left"
        } else if (code == 2.0) {
            hand = "right"
        }
        if (hand.size > 0) {
            gripHandState = hand
            gripLastStatus = tf("grip.hand", [hand])
        }
    } catch (err: Exception) {
        Hilog.warn(1, GRIP_TAG, "握姿回调解析失败 ${err}") // i18n-ignore: log
    }
    return context.undefined().toJSValue()
}

/** 订阅 holdingHandChanged；设备不支持（801）或未授权（201）时返回 false 并保持右手布局。 */
func gripSubscribeHoldingHand(): Unit {
    if (gripSubscribed) {
        return
    }
    if (!canIUse("SystemCapability.MultimodalAwareness.Motion")) {
        gripLastStatus = tr("grip.unsupported")
        Hilog.info(1, GRIP_TAG, "设置页握姿感知：设备不支持，保持右手布局") // i18n-ignore: log
        return
    }
    match (gripJSContext()) {
        case None =>
            gripLastStatus = tr("grip.jsNotReady")
            return
        case Some(context) =>
            match (gripRequireModule(context, ["@ohos.multimodalAwareness.motion", "ohos.multimodalAwareness.motion",
                "multimodalAwareness.motion"])) {
                case None =>
                    gripLastStatus = tr("grip.moduleUnavailable")
                    Hilog.warn(1, GRIP_TAG, "设置页握姿感知：motion 模块加载失败，保持右手布局") // i18n-ignore: log
                case Some(motion) =>
                    let callback = context.function { ctx: JSContext, callInfo: JSCallInfo =>
                        gripOnHoldingHand(ctx, callInfo)
                    }
                    var subscribed = false
                    try {
                        motion.callMethod("on", [
                            context.string(GRIP_HOLDING_EVENT).toJSValue(),
                            callback.toJSValue()
                        ])
                        subscribed = true
                        gripEventName = GRIP_HOLDING_EVENT
                    } catch (err: Exception) {
                        Hilog.warn(1, GRIP_TAG, "holdingHandChanged 订阅失败，尝试 operatingHandChanged：${err}") // i18n-ignore: log
                        try {
                            motion.callMethod("on", [
                                context.string(GRIP_OPERATING_EVENT).toJSValue(),
                                callback.toJSValue()
                            ])
                            subscribed = true
                            gripEventName = GRIP_OPERATING_EVENT
                        } catch (err2: Exception) {
                            gripLastStatus = tf("grip.subscribeFailed", [err2.toString()])
                            Hilog.warn(1, GRIP_TAG, "订阅握姿事件失败，保持右手布局：${err2}") // i18n-ignore: log
                        }
                    }
                    if (subscribed) {
                        gripMotionModule = Some(motion)
                        gripMotionCallback = Some(callback)
                        gripSubscribed = true
                        gripLastStatus = tr("grip.subscribed")
                        Hilog.info(1, GRIP_TAG, "设置页握姿感知：订阅成功（${gripEventName}）") // i18n-ignore: log
                    }
            }
    }
}

func gripUnsubscribeHoldingHand(): Unit {
    gripPendingSubscribe = false
    if (!gripSubscribed) {
        gripHandState = "right"
        return
    }
    try {
        match (gripJSContext()) {
            case Some(context) =>
                match (gripMotionModule) {
                    case Some(motion) =>
                        match (gripMotionCallback) {
                            case Some(callback) =>
                                motion.callMethod("off", [
                                    context.string(gripEventName).toJSValue(),
                                    callback.toJSValue()
                                ])
                            case None => ()
                        }
                    case None => ()
                }
            case None => ()
        }
    } catch (err: Exception) {
        Hilog.warn(1, GRIP_TAG, "退订握姿事件失败：${err}") // i18n-ignore: log
    }
    gripSubscribed = false
    gripMotionCallback = None
    gripMotionModule = None
    gripHandState = "right"
    gripLastStatus = ""
}

/** 申请 DETECT_GESTURE 动态权限；回调只置标志，订阅动作由设置页 vsync 在普通 UI 帧发起。 */
func gripRequestPermissionAndSubscribe(): Unit {
    gripPendingSubscribe = false
    match (gripJSContext()) {
        case None =>
            gripLastStatus = tr("grip.jsNotReady")
            return
        case Some(context) =>
            match (gripRequireModule(context, ["@ohos.abilityAccessCtrl", "ohos.abilityAccessCtrl",
                "abilityAccessCtrl"])) {
                case None =>
                    Hilog.warn(1, GRIP_TAG, "设置页握姿感知：权限模块不可用，尝试直接订阅") // i18n-ignore: log
                    gripPendingSubscribe = true
                case Some(access) =>
                    try {
                        let manager = access.callMethod("createAtManager", []).asObject()
                        let perms = context.array([
                            context.string(GRIP_PERMISSION).toJSValue()
                        ]).toJSValue()
                        let result = manager.callMethod("requestPermissionsFromUser", [
                            gripAbilityContextValue(context),
                            perms
                        ])
                        if (result.isPromise()) {
                            result.asPromise().then(
                                context.function { ctx: JSContext, callInfo: JSCallInfo =>
                                    if (gripPermissionGranted(callInfo[0])) {
                                        Hilog.info(1, GRIP_TAG, "设置页握姿感知：DETECT_GESTURE 已授权") // i18n-ignore: log
                                        gripPendingSubscribe = true
                                    } else {
                                        gripLastStatus = tr("grip.permissionDenied")
                                        gripPendingSubscribe = false
                                        Hilog.info(1, GRIP_TAG, "设置页握姿感知：用户未授权 DETECT_GESTURE，保持右手布局") // i18n-ignore: log
                                    }
                                    ctx.undefined().toJSValue()
                                },
                                onRejected: context.function { ctx: JSContext, callInfo: JSCallInfo =>
                                    Hilog.warn(1, GRIP_TAG,
                                        tf("grip.permissionFailed", [gripJSMessage(callInfo[0])]))
                                    gripPendingSubscribe = true
                                    ctx.undefined().toJSValue()
                                }
                            )
                        } else {
                            gripPendingSubscribe = true
                        }
                    } catch (err: Exception) {
                        Hilog.warn(1, GRIP_TAG, "握姿权限申请异常，尝试直接订阅：${err}") // i18n-ignore: log
                        gripPendingSubscribe = true
                    }
            }
    }
}

/** 设置页 vsync 每帧调用：权限通过后在普通 UI 帧订阅握持手。 */
func gripCheckPending(enabled: Bool): Unit {
    if (enabled && gripPendingSubscribe && !gripSubscribed) {
        gripPendingSubscribe = false
        gripSubscribeHoldingHand()
    }
}
