package reddy_engine.format

import std.collection.ArrayList
import reddy_engine.i18n.tr
import reddy_engine.i18n.tf

/**
 * 字节转储视图：十六进制每行 16 字节，二进制每行 8 字节。
 *
 * 不附 ASCII 字符列——字符解读交给 ASCII 视图，避免一列里混两种信息。
 * 偏移量不再显示：查看浮层已有行号槽，再摆一列 8 位偏移只是重复脚手架。
 * 超过 `maxBytes` 就停止，不生成整片文本——一个 64 MB 的值渲染成字符串会直接
 * 把客户端拖死。
 */

const BYTES_PER_LINE: Int64 = 16

func hexByte(value: UInt8): String {
    return codecHex([value])
}

func viewLimit(total: Int64, maxBytes: Int64): Int64 {
    if (maxBytes <= 0 || total < maxBytes) {
        return total
    }
    return maxBytes
}

/** 单行：`7B 22 61 22 ...` */
public func hexLine(bytes: Array<UInt8>, offset: Int64, count: Int64): String {
    let parts = ArrayList<String>()
    var i: Int64 = 0
    while (i < count) {
        parts.add(hexByte(bytes[offset + i]))
        i += 1
    }
    return joinStrings(parts.toArray(), " ")
}

/**
 * 生成多行十六进制文本。
 * `maxBytes` 之外的内容不渲染，由调用方用提示条说明「仅显示前 N 字节」。
 */
public func hexDump(bytes: Array<UInt8>, maxBytes: Int64): String {
    let limit = viewLimit(bytes.size, maxBytes)
    let lines = ArrayList<String>()
    var offset: Int64 = 0
    while (offset < limit) {
        let count = if (BYTES_PER_LINE < limit - offset) { BYTES_PER_LINE } else { limit - offset }
        lines.add(hexLine(bytes, offset, count))
        offset += BYTES_PER_LINE
    }
    if (limit < bytes.size) {
        lines.add(tf("fmt.hex.omitted", [(bytes.size - limit).toString()]))
    }
    return joinStrings(lines.toArray(), "\n")
}

/**
 * 二进制视图：每字节 8 位，高位在前，按 8 字节断行。
 * 位序与单元格浮层的 `binaryRichLines` 保持一致，避免两处看到相反的字节序。
 */
public func binaryDump(bytes: Array<UInt8>, maxBytes: Int64): String {
    let limit = viewLimit(bytes.size, maxBytes)
    let lines = ArrayList<String>()
    var offset: Int64 = 0
    while (offset < limit) {
        let count = if (8 < limit - offset) { 8 } else { limit - offset }
        let parts = ArrayList<String>()
        var i: Int64 = 0
        while (i < count) {
            let value = Int64(bytes[offset + i])
            var bits = ""
            var bit: Int64 = 7
            while (bit >= 0) {
                bits = bits + (((value >> bit) & 1)).toString()
                bit -= 1
            }
            parts.add(bits)
            i += 1
        }
        lines.add(joinStrings(parts.toArray(), " "))
        offset += 8
    }
    if (limit < bytes.size) {
        lines.add(tf("fmt.hex.omitted", [(bytes.size - limit).toString()]))
    }
    return joinStrings(lines.toArray(), "\n")
}

/** 紧凑十六进制，用于提示条里展示前几字节（如 `1f 8b 08 00`）。 */
public func hexPreview(bytes: Array<UInt8>, count: Int64): String {
    let limit = if (bytes.size < count) { bytes.size } else { count }
    let parts = ArrayList<String>()
    var i: Int64 = 0
    while (i < limit) {
        parts.add(hexByte(bytes[i]))
        i += 1
    }
    return joinStrings(parts.toArray(), " ")
}

/**
 * 可打印字符视图：二进制展示偏好的另一档。
 * 按 16 字节断行，非可打印字节写 `.`，不尝试 UTF-8 解码——截断在多字节字符
 * 中间时解码器会给出替换符，反而看不出原始字节边界。
 */
public func printableDump(bytes: Array<UInt8>, maxBytes: Int64): String {
    let limit = viewLimit(bytes.size, maxBytes)
    let lines = ArrayList<String>()
    var offset: Int64 = 0
    while (offset < limit) {
        let count = if (BYTES_PER_LINE < limit - offset) { BYTES_PER_LINE } else { limit - offset }
        let text = ArrayList<Rune>()
        var i: Int64 = 0
        while (i < count) {
            let value = Int64(bytes[offset + i])
            if ((value >= 32 && value < 127) || value == 9 || value == 10 || value == 13) {
                text.add(Rune(UInt32(value)))
            } else {
                text.add(r'.')
            }
            i += 1
        }
        lines.add(String(text.toArray()))
        offset += BYTES_PER_LINE
    }
    if (limit < bytes.size) {
        lines.add(tf("fmt.hex.omitted", [(bytes.size - limit).toString()]))
    }
    return joinStrings(lines.toArray(), "\n")
}

/** 可打印比例：用于判断「这堆字节是不是文本」。 */
public func printableRatio(bytes: Array<UInt8>): Float64 {
    if (bytes.size == 0) {
        return 0.0
    }
    var printable: Int64 = 0
    for (b in bytes) {
        let value = Int64(b)
        if ((value >= 32 && value < 127) || value == 9 || value == 10 || value == 13 || value >= 0xC0) {
            printable += 1
        }
    }
    return Float64(printable) / Float64(bytes.size)
}
