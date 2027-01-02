package ohos_app_cangjie_entry

import kit.PerformanceAnalysisKit.Hilog
import ohos.resource_manager.*
import reddy_engine.text.utf8Decode
import reddy_logic.uicore.{BuildInfo, fallbackBuildInfo, parseBuildInfo}

/*
 * 读取构建期注入的 rawfile/build_info.json。
 * 文件缺失、读取失败或字段不全时回落到「未注入」，不阻断关于页渲染。
 */
func loadBuildInfo(): BuildInfo {
    match (appContext) {
        case Some(ctx) =>
            try {
                let raw = utf8Decode(ctx.resourceManager.getRawFileContent("build_info.json"))
                return parseBuildInfo(raw)
            } catch (err: Exception) {
                Hilog.warn(1, "ReddyCJ", "build_info.json 读取失败: ${err}") // i18n-ignore: log
                return fallbackBuildInfo()
            }
        case None => return fallbackBuildInfo()
    }
}
