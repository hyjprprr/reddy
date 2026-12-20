package ohos_app_cangjie_entry

import kit.AbilityKit.AbilityStage
import kit.PerformanceAnalysisKit.Hilog

/**
 * 模块级入口：module.json5 的 srcEntry 指向这个类。
 * 只打一行日志，用于在 hilog 里确认 Cangjie 运行时已经起来了。
 */
class MyAbilityStage <: AbilityStage {
    public override func onCreate(): Unit {
        Hilog.info(1, "ReddyCJ", "MyAbilityStage onCreate")
    }
}
