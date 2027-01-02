package reddy_engine.format

import std.collection.ArrayList
import reddy_engine.i18n.tr
import reddy_engine.i18n.tf

/**
 * 从数据源读取用于探测/展示的字节。
 *
 * 这一层唯一重要的事情是：**只发读命令**。探测一个值不应该在服务端留下任何痕迹，
 * 也不该为了「看看是不是 JSON」把 100 MB 的字符串拉到手机上。因此：
 * - 头部探测固定 `STRLEN` + `GETRANGE 0 (probeBytes-1)`；
 * - 全量加载分块读取（512 KB/块），中途可取消，超硬上限直接拒绝且不发 `GETRANGE`；
 * - 引擎只依赖 `FormatSource` 端口，宿主适配层负责把命令发出去。
 */

public class SourceChunk {
    public var key: String = ""
    public var bytes: Array<UInt8> = Array<UInt8>()
    /** 服务端报告的完整长度（STRLEN）。 */
    public var total: Int64 = 0
    public var truncated: Bool = false
    public var error: String = ""
}

/** 分块加载的进度与取消开关。界面把同一个对象传进来即可读进度、置取消。 */
public class LoadProgress {
    public var loaded: Int64 = 0
    public var total: Int64 = 0
    public var cancelled: Bool = false

    public init() {}

    public func percent(): Int64 {
        if (this.total <= 0) {
            return 0
        }
        let value = this.loaded * 100 / this.total
        return if (value > 100) { 100 } else { value }
    }
}

/** 宿主适配：一次长度查询与一次区间读取。实现方不得发写命令。 */
public interface FormatSource {
    func length(key: String): SourceChunk
    func read(key: String, offset: Int64, length: Int64): SourceChunk
}

const READ_CHUNK: Int64 = 512 * 1024

public class ValueSourceReader {
    private let source: FormatSource
    private let limits: FormatLimits

    public init(source: FormatSource, limits: FormatLimits) {
        this.source = source
        this.limits = limits
    }

    /** 只读头部。命中上限时 `truncated=true`，调用方据此降低结构化解析的置信度。 */
    public func head(key: String): SourceChunk {
        return this.slice(key, this.limits.probeBytes)
    }

    /**
     * 读取一段用于展示的字节（默认 64 KB）。
     * 与 `head` 是同一条命令形状，差别只在长度；单独留一个方法是为了让调用点说清意图。
     */
    public func slice(key: String, maxBytes: Int64): SourceChunk {
        let chunk = SourceChunk()
        chunk.key = key
        let lengthChunk = this.source.length(key)
        if (runeCount(lengthChunk.error) > 0) {
            chunk.error = lengthChunk.error
            return chunk
        }
        chunk.total = lengthChunk.total
        if (chunk.total <= 0) {
            return chunk
        }
        let wanted = if (maxBytes < 1) { 1 } else { maxBytes }
        let readChunk = this.source.read(key, 0, wanted)
        if (runeCount(readChunk.error) > 0) {
            chunk.error = readChunk.error
            return chunk
        }
        chunk.bytes = readChunk.bytes
        chunk.truncated = chunk.total > chunk.bytes.size
        return chunk
    }

    /**
     * 全量加载。
     * 先 `STRLEN` 再决定要不要读：超过硬上限时连第一块都不发，
     * 否则「拒绝加载」这件事本身就要先把几十兆搬过来。
     */
    public func full(key: String, progress: LoadProgress): SourceChunk {
        let chunk = SourceChunk()
        chunk.key = key
        let lengthChunk = this.source.length(key)
        if (runeCount(lengthChunk.error) > 0) {
            chunk.error = lengthChunk.error
            return chunk
        }
        let total = lengthChunk.total
        chunk.total = total
        progress.total = total
        if (total > this.limits.hardBytes) {
            chunk.error = tf("fmt.limit.reason", [formatBytes(total), formatBytes(this.limits.hardBytes)])
            return chunk
        }
        if (total <= 0) {
            return chunk
        }
        let collected = ArrayList<UInt8>()
        var offset: Int64 = 0
        while (offset < total) {
            if (progress.cancelled) {
                chunk.error = tr("fmt.load.cancelled")
                chunk.bytes = collected.toArray()
                return chunk
            }
            let length = if (READ_CHUNK < total - offset) { READ_CHUNK } else { total - offset }
            let part = this.source.read(key, offset, length)
            if (runeCount(part.error) > 0) {
                chunk.error = part.error
                chunk.bytes = collected.toArray()
                return chunk
            }
            if (part.bytes.size == 0) {
                // 服务端长度与实际不一致（并发写短了）：按已读部分收尾，不假装读全
                chunk.bytes = collected.toArray()
                chunk.truncated = true
                return chunk
            }
            for (value in part.bytes) {
                collected.add(value)
            }
            offset += part.bytes.size
            progress.loaded = offset
        }
        chunk.bytes = collected.toArray()
        chunk.total = total
        chunk.truncated = offset < total
        return chunk
    }
}
