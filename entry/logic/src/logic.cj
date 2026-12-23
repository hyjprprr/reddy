package reddy_logic

/*
 * 纯逻辑子树（host core + UI core）的模块根。
 * 只放不依赖 ohos/ArkUI 的规则与模型，便于在开发机运行 `cjpm test`。
 */

public func reddyLogicModuleName(): String {
    return "reddy_logic"
}
