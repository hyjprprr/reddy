package ohos_app_cangjie_entry

import kit.AbilityKit.Want
import kit.LocalizationKit.*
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
func readSystemLocale(ctx: UIAbilityContext): String {
    try {
        let locale = ctx.resourceManager.getConfiguration().locale
        if (locale.size > 0) {
            return locale
        }
    } catch (err: Exception) {
        ()
    }
    try {
        let preferred = System.getAppPreferredLanguage()
        if (preferred.size > 0) {
            return preferred
        }
    } catch (err: Exception) {
        ()
    }
    return ""
}

class MainAbility <: UIAbility {
    public init() {
        super()
        registerSelf()
    }

    public override func onCreate(want: Want, launchParam: LaunchParam): Unit {
        setAppContext(this.context)
        AppStorage.setOrCreate<UIAbilityContext>("abilityContext", this.context)
        let startupLocale = readSystemLocale(this.context)
        AppStorage.setOrCreate<String>("systemLocale", startupLocale)
        Hilog.info(1, "ReddyCJ", "MainAbility onCreate ${want.abilityName}")
        Hilog.info(1, "ReddyCJ", "systemLocale=${startupLocale}")
    }

    public override func onForeground(): Unit {
        // 仓颉绑定无 onConfigurationUpdate：系统语言变化后回到前台时刷新 locale。
        let foregroundLocale = readSystemLocale(this.context)
        AppStorage.setOrCreate<String>("systemLocale", foregroundLocale)
        Hilog.info(1, "ReddyCJ", "MainAbility onForeground")
        Hilog.info(1, "ReddyCJ", "onForeground systemLocale=${foregroundLocale}")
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
