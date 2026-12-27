package reddy_engine.ports

/**
 * 宿主能力端口：引擎只依赖这些接口，不直接调用 `ohos.*`。
 * 实现放在 entry 模块的 adapters 中，宿主机可用桩实现跑单测。
 */
public interface PreferencesPort {
    func getString(name: String, key: String, defValue: String): String
    func putString(name: String, key: String, value: String): Unit
    func flush(name: String): Unit
}

public interface LoggerPort {
    func debug(tag: String, message: String): Unit
    func info(tag: String, message: String): Unit
    func warn(tag: String, message: String): Unit
    func error(tag: String, message: String): Unit
}

public interface FsPort {
    func exists(path: String): Bool
    func readText(path: String): String
    func writeText(path: String, content: String): Unit
}

public interface HttpPort {
    func postJson(url: String, body: String, timeoutMs: Int64): String
}
