package ohos_app_cangjie_entry

import ohos.ark_interop.{JSContext, JSFunction}
import ohos.base.launch
import reddy_host.SessionSink
import reddy_host.SubSink
import reddy_host.setSubSink

/**
 * 宿主层 `SessionSink` 的 ArkTS 适配：
 * 把状态事件经 `ohos.base.launch` 投递到主线程，再调用 JSFunction 回调。
 *
 * 真正的连接/路由/命令编排在 `reddy_host`，这里只保留 JS 侧的投递细节，
 * 保证导出签名与行为不变。
 */
class JsSessionSink <: SessionSink {
    private let context: JSContext
    private let callback: JSFunction

    init(context: JSContext, callback: JSFunction) {
        this.context = context
        this.callback = callback
    }

    public func onState(state: String, code: String, message: String): Unit {
        launch {
            => try {
                this.context.newScope {
                    =>
                    let args = [this.context.string(state).toJSValue(), this.context.string(code).toJSValue(),
                        this.context.string(message).toJSValue()]
                    this.callback.call(args)
                }
            } catch (err: Exception) {
                ()
            }
        }
    }
}


/**
 * 宿主层 `SubSink` 的 ArkTS 适配：主线程投递 + JSFunction 回调。
 * 订阅事件本身由 `reddy_host` 产生（含重连看门狗），这里只负责把事件送回 JS。
 */
class JsSubSink <: SubSink {
    private let context: JSContext
    private let callback: JSFunction

    init(context: JSContext, callback: JSFunction) {
        this.context = context
        this.callback = callback
    }

    public func onEvent(kind: String, channel: String, message: String): Unit {
        launch {
            => try {
                this.context.newScope {
                    =>
                    let args = [this.context.string(kind).toJSValue(), this.context.string(channel).toJSValue(),
                        this.context.string(message).toJSValue()]
                    this.callback.call(args)
                }
            } catch (err: Exception) {
                ()
            }
        }
    }
}

/** 把 JS 回调挂到宿主层订阅槽，保持原导出函数名与行为不变。 */
func setSubscriberCallback(id: String, context: JSContext, callback: JSFunction): Unit {
    setSubSink(id, JsSubSink(context, callback))
}