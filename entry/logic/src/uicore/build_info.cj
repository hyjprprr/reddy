package reddy_logic.uicore

/*
 * 构建期注入的 build_info.json（rawfile）解析。
 *
 * 文件由 entry/hvigorfile.ts 在每次构建时覆盖写入，结构固定为扁平字符串字段：
 *   { "APP_VERSION": "...", "BUILD_TIME": "...", "BUILD_ID": "...", "TARGET_API": "..." }
 * 缺失或字段不全时回落到「未注入」，由关于页原样展示。
 */

public let BUILD_INFO_FALLBACK: String = "未注入"

public class BuildInfo {
    public let version: String
    public let buildTime: String
    public let buildId: String
    public let targetApi: String

    public init(version: String, buildTime: String, buildId: String, targetApi: String) {
        this.version = version
        this.buildTime = buildTime
        this.buildId = buildId
        this.targetApi = targetApi
    }
}

public func fallbackBuildInfo(): BuildInfo {
    return BuildInfo(BUILD_INFO_FALLBACK, BUILD_INFO_FALLBACK, BUILD_INFO_FALLBACK, BUILD_INFO_FALLBACK)
}

func buildInfoField(raw: String, key: String): String {
    for (line in raw.split("\n")) {
        let parts = line.split("\"")
        if (parts.size >= 4 && parts[1] == key) {
            let value = parts[3].trimAscii()
            if (value.size > 0) {
                return value
            }
        }
    }
    return BUILD_INFO_FALLBACK
}

public func parseBuildInfo(raw: String): BuildInfo {
    if (raw.trimAscii().size == 0) {
        return fallbackBuildInfo()
    }
    return BuildInfo(
        buildInfoField(raw, "APP_VERSION"),
        buildInfoField(raw, "BUILD_TIME"),
        buildInfoField(raw, "BUILD_ID"),
        buildInfoField(raw, "TARGET_API")
    )
}
