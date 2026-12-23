package ohos_app_cangjie_entry.host

/*
 * 宿主层（reddy_host）对外的事件出口。
 *
 * 目标：把「连接生命周期、拓扑路由、TLS、订阅与重连看门狗」等与 JS 无关的
 * 逻辑从 entry 的 interop 适配层里抽出来，让 ArkTS 桥（entry）与原生 cjapp
 * 复用同一套实现。规则本身归这里，前端只通过下列接口接收事件并渲染。
 *
 * 两个前端各自实现接口：
 * - entry：onState/onEvent 里用 ohos.base.launch 投递到主线程再调 JSFunction；
 * - cjapp：直接在 UI 线程 update @State。
 *
 * 接口刻意不依赖 ohos.ark_interop，保证 hostkit 不反向绑死到 JS 运行时。
 */

/** 会话状态变迁出口：状态 + 可选的错误码/原因。 */
public interface SessionSink {
    func onState(state: String, code: String, message: String): Unit
}

/** 订阅/流事件出口：kind 取 message/pmessage 等，channel 与 message 随事件而定。 */
public interface SubSink {
    func onEvent(kind: String, channel: String, message: String): Unit
}
