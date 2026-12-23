package ohos_app_cangjie_entry

import kit.AbilityKit.Want
import kit.AbilityKit.UIAbility
import kit.AbilityKit.UIAbilityContext
import kit.AbilityKit.LaunchParam
import kit.ArkUI.WindowStage
import kit.PerformanceAnalysisKit.Hilog
import ohos.ark_interop.JSRuntime
import ohos.arkui.state_management.AppStorage

/**
 * 应用级 UIAbility（仓颉版）。
 *
 * 生命周期回调里只做三件事：打日志、建页面、报错。
 * 页面组件名与 @Entry 类名一致（EntryView），由 loadContent 按名字挂载。
 */
class MainAbility <: UIAbility {
    public init() {
        super()
        registerSelf()
    }

    public override func onCreate(want: Want, launchParam: LaunchParam): Unit {
        setAppContext(this.context)
        AppStorage.setOrCreate<UIAbilityContext>("abilityContext", this.context)
        Hilog.info(1, "ReddyCJ", "MainAbility onCreate ${want.abilityName}")
    }

    public override func onWindowStageCreate(windowStage: WindowStage): Unit {
        Hilog.info(1, "ReddyCJ", "MainAbility onWindowStageCreate")
        AppStorage.setOrCreate<JSRuntime>("jsRuntime", JSRuntime())
        setupWindowAvoid()
        try {
            windowStage.loadContent("EntryView")
        } catch (err: Exception) {
            Hilog.error(1, "ReddyCJ", "loadContent failed: ${err}")
        }
    }

    public override func onDestroy(): Unit {
        Hilog.info(1, "ReddyCJ", "MainAbility onDestroy")
    }
}
