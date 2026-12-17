package reddy_engine

import std.collection.ArrayList

/**
 * 服务端趋势序列。
 *
 * 只在客户端内存里维护，绝不写回服务端。长度固定，视图不可见时由调用方
 * 停掉定时器；每次采样只发一条 INFO，命令数不随键数量增长。
 */
public class TrendSample {
    public var memory: Int64 = -1
    public var ops: Int64 = -1
    public var at: Int64 = 0

    public init(memory: Int64, ops: Int64, at: Int64) {
        this.memory = memory
        this.ops = ops
        this.at = at
    }
}

public class ServerTrend {
    private let samples = ArrayList<TrendSample>()
    public let limit: Int64

    public init() {
        this.limit = 30
    }

    public init(limit: Int64) {
        this.limit = if (limit > 0) { limit } else { 30 }
    }

    public func push(sample: TrendSample): Unit {
        this.samples.add(sample)
        while (this.samples.size > this.limit) {
            this.samples.remove(at: 0)
        }
    }

    public func all(): Array<TrendSample> {
        return this.samples.toArray()
    }

    public func size(): Int64 {
        return this.samples.size
    }

    public func clear(): Unit {
        while (this.samples.size > 0) {
            this.samples.remove(at: this.samples.size - 1)
        }
    }

    /** 归一到 0..1，供条形图使用；全为无效值时返回 0。 */
    public func ratioAt(index: Int64, field: String): Float64 {
        if (this.samples.size == 0 || index < 0 || index >= this.samples.size) {
            return 0.0
        }
        var max: Int64 = 0
        for (sample in this.samples) {
            let value = if (field == "memory") { sample.memory } else { sample.ops }
            if (value > max) {
                max = value
            }
        }
        if (max <= 0) {
            return 0.0
        }
        let current = if (field == "memory") { this.samples[index].memory } else { this.samples[index].ops }
        return if (current > 0) { Float64(current) / Float64(max) } else { 0.0 }
    }
}
