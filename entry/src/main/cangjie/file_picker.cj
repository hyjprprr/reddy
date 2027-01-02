package ohos_app_cangjie_entry

import kit.AbilityKit.UIAbilityContext
import reddy_engine.i18n.{tr, tf}
import kit.PerformanceAnalysisKit.Hilog
import ohos.app.ability.ui_ability.*
import ohos.ark_interop.*
import ohos.arkui.state_management.AppStorage
import ohos.business_exception.*
import ohos.file.fs.*

/*
 * 纯仓颉调用系统文件选择器：通过 ohos.ark_interop 在应用内拿到 ArkUI 的 JSRuntime，
 * 加载系统 `file.picker` 模块，调 DocumentViewPicker.select，再按返回的 URI 读取文本。
 *
 * 参考 atomgit SoraLuna/core-file-kit-file-picker-read-write-pure-cangjie-demo：
 * - jsRuntime / abilityContext 由 MainAbility 写入 AppStorage；
 * - requireSystemNativeModule 加载 ArkTS 系统模块；
 * - Promise 回调里把 URI 读成字符串后交回调用方。
 */

let PICKER_TAG: String = "ReddyCJ"

func pickerJSContext(): JSContext {
    let result = Box(None<JSRuntime>)
    while (true) {
        match (AppStorage.get<JSRuntime>("jsRuntime")) {
            case None => sleep(Duration.millisecond)
            case Some(jsRuntime) =>
                result.value = jsRuntime
                break
        }
    }
    return result.value.getOrThrow().mainContext
}

func pickerAbilityContextValue(context: JSContext): JSValue {
    match (AppStorage.get<UIAbilityContext>("abilityContext")) {
        case Some(value) => return value.toJSValue(context)
        case None => return context.undefined().toJSValue()
    }
}

func pickerNoopConsole(context: JSContext, _: JSCallInfo): JSValue {
    return context.undefined().toJSValue()
}

func pickerInstallConsoleShim(context: JSContext): Unit {
    try {
        let global = context.global
        if (global.hasProperty("console")) {
            return
        }
        let consoleObject = context.object()
        let noop = context.function(pickerNoopConsole)
        consoleObject["log"] = noop.toJSValue()
        consoleObject["info"] = noop.toJSValue()
        consoleObject["warn"] = noop.toJSValue()
        consoleObject["error"] = noop.toJSValue()
        global["console"] = consoleObject.toJSValue()
    } catch (_: Exception) {
        return
    }
}

func pickerRequireModule(context: JSContext, names: Array<String>): ?JSObject {
    pickerInstallConsoleShim(context)
    for (name in names) {
        try {
            let value = context.requireSystemNativeModule(name)
            if (value.isObject()) {
                return value.asObject()
            }
        } catch (error: BusinessException) {
            Hilog.warn(1, PICKER_TAG, "module ${name} unavailable code=${error.code}")
        } catch (_: Exception) {
            Hilog.warn(1, PICKER_TAG, "module ${name} unavailable")
        }
    }
    return None
}

func pickerJsErrorText(value: JSValue): String {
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
        return tr("ui.picker.execFailed")
    }
}

func readTextFromUri(uri: String): String {
    let file = FileIo.open(uri, mode: OpenMode.READ_ONLY)
    try {
        let stat = FileIo.stat(file.fd)
        let buffer = Array<Byte>(stat.size) { _ => 0 }
        let count = FileIo.read(file.fd, buffer)
        let actual = if (count < stat.size) { buffer[..count] } else { buffer }
        let builder = StringBuilder()
        builder.appendFromUtf8(actual)
        return builder.toString()
    } finally {
        FileIo.close(file)
    }
}

/**
 * 拉起系统文件选择器（单文件，过滤 pem/crt/cer），选中后读成文本回调。
 * 回调可能运行在 JS 主线程；调用方若改 UI 状态需自行保证在 UI 线程。
 */
public func pickCertificateFile(onPicked: (String) -> Unit, onError: (String) -> Unit): Unit {
    let context = pickerJSContext()
    match (pickerRequireModule(context, ["file.picker", "@ohos:file.picker", "ohos.file.picker"])) {
        case Some(moduleObject) =>
            try {
                let pickerClass = moduleObject["DocumentViewPicker"].asClass()
                let viewPicker = pickerClass.new(pickerAbilityContextValue(context)).asObject()
                let options = context.object()
                options["maxSelectNumber"] = context.number(1.0).toJSValue()
                options["fileSuffixFilters"] = context.array([
                    context.string("证书(.pem,.crt,.cer)|.pem,.crt,.cer").toJSValue() // i18n-ignore: tech
                ]).toJSValue()
                let result = viewPicker.callMethod("select", [options.toJSValue()])
                if (result.isPromise()) {
                    result.asPromise().then(
                        context.function { ctx: JSContext, callInfo: JSCallInfo =>
                            try {
                                let uris = callInfo[0].asArray()
                                if (uris.size == 0) {
                                    onError(tr("ui.picker.noFile"))
                                } else {
                                    let uri = uris[0].toString()
                                    let text = readTextFromUri(uri)
                                    onPicked(text)
                                }
                            } catch (error: Exception) {
                                onError(tf("ui.picker.readFailed", [error.toString()]))
                            }
                            ctx.undefined().toJSValue()
                        },
                        onRejected: context.function { ctx: JSContext, callInfo: JSCallInfo =>
                            onError(tf("ui.picker.selectFailed", [pickerJsErrorText(callInfo[0])]))
                            ctx.undefined().toJSValue()
                        }
                    )
                } else {
                    onError(tr("ui.picker.noPromise"))
                }
            } catch (error: Exception) {
                onError(tf("ui.picker.callFailed", [error.toString()]))
            }
        case None => onError(tr("ui.picker.moduleUnavailable"))
    }
}
