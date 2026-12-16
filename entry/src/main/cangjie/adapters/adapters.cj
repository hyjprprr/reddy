package ohos_app_cangjie_entry.adapters

import ohos.app.ability.ui_ability.UIAbilityContext
import ohos.file.fs.FileIo
import ohos.file.fs.OpenMode
import ohos.hilog.Hilog
import reddy_engine.ports.FsPort
import reddy_engine.ports.LoggerPort

/** LoggerPort 的平台实现：走系统 hilog，tag 与消息都由调用方给出。 */
public class HilogLogger <: LoggerPort {
    private let domain: UInt32

    public init(domain: UInt32) {
        this.domain = domain
    }

    public func debug(tag: String, message: String): Unit {
        Hilog.debug(domain, tag, "%{public}s", [message])
    }

    public func info(tag: String, message: String): Unit {
        Hilog.info(domain, tag, "%{public}s", [message])
    }

    public func warn(tag: String, message: String): Unit {
        Hilog.warn(domain, tag, "%{public}s", [message])
    }

    public func error(tag: String, message: String): Unit {
        Hilog.error(domain, tag, "%{public}s", [message])
    }
}

/** FsPort 的平台实现：应用沙箱内的文本读写。 */
public class DeviceFs <: FsPort {
    public func exists(path: String): Bool {
        try {
            FileIo.access(path)
            return true
        } catch (err: Exception) {
            return false
        }
    }

    public func readText(path: String): String {
        return FileIo.readText(path)
    }

    public func writeText(path: String, content: String): Unit {
        let file = FileIo.open(path, mode: OpenMode.CREATE | OpenMode.READ_WRITE | OpenMode.TRUNC)
        try {
            FileIo.write(file.fd, content)
        } finally {
            FileIo.close(file)
        }
    }
}

/** W1 自检：日志适配器 + 文件适配器在真机上可用。 */
public func probeAdapters(context: UIAbilityContext): String {
    let logger: LoggerPort = HilogLogger(0)
    logger.info("cjAdapter", "logger adapter ok")
    let fsPort: FsPort = DeviceFs()
    let path = context.filesDir + "/cj-adapter-probe.txt"
    fsPort.writeText(path, "adapter-ok")
    let value = fsPort.readText(path)
    return "log=ok fs=${value} exists=${fsPort.exists(path)}"
}
