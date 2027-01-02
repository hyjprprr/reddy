package reddy_engine.format

import std.collection.ArrayList

/**
 * DEFLATE / gzip / zlib 解压（纯仓颉实现）。
 *
 * 为什么不依赖系统 zlib：OH 侧只有文件级 API，而探测流程只需要「看前几 KB 判断类型」，
 * 落临时文件既慢又脏。纯逻辑的另一个好处是可以用固定字节样本做逐字节回归——
 * 解压算法写错会立刻在测试里暴露，而不是等用户在界面上看到半截乱码。
 *
 * 实现覆盖 RFC 1951（DEFLATE）的三种块：存储块、固定 Huffman、动态 Huffman，
 * 以及 RFC 1952（gzip）与 RFC 1950（zlib）的封装与校验和。
 * 输出有硬上限：一个 200 字节的 gzip 炸弹可以解出 10 GB，必须在这里拦住。
 */

let LENGTH_BASE: Array<Int64> = [
    3, 4, 5, 6, 7, 8, 9, 10, 11, 13, 15, 17, 19, 23, 27, 31,
    35, 43, 51, 59, 67, 83, 99, 115, 131, 163, 195, 227, 258
]
let LENGTH_EXTRA: Array<Int64> = [
    0, 0, 0, 0, 0, 0, 0, 0, 1, 1, 1, 1, 2, 2, 2, 2,
    3, 3, 3, 3, 4, 4, 4, 4, 5, 5, 5, 5, 0
]
let DIST_BASE: Array<Int64> = [
    1, 2, 3, 4, 5, 7, 9, 13, 17, 25, 33, 49, 65, 97, 129, 193,
    257, 385, 513, 769, 1025, 1537, 2049, 3073, 4097, 6145, 8193, 12289, 16385, 24577
]
let DIST_EXTRA: Array<Int64> = [
    0, 0, 0, 0, 1, 1, 2, 2, 3, 3, 4, 4, 5, 5, 6, 6,
    7, 7, 8, 8, 9, 9, 10, 10, 11, 11, 12, 12, 13, 13
]
let CODE_LENGTH_ORDER: Array<Int64> = [
    16, 17, 18, 0, 8, 7, 9, 6, 10, 5, 11, 4, 12, 3, 13, 2, 14, 1, 15
]

class InflateError <: Exception {
    init(message: String) {
        super(message)
    }
}

/** 逐位读取（DEFLATE 的位序是「低位在前」）。 */
class BitReader {
    private let data: Array<UInt8>
    private var pos: Int64
    private var bitBuf: Int64 = 0
    private var bitCnt: Int64 = 0

    init(data: Array<UInt8>, start: Int64) {
        this.data = data
        this.pos = start
    }

    func bit(): Int64 {
        if (this.bitCnt == 0) {
            if (this.pos >= this.data.size) {
                throw InflateError("解压数据意外结束") // i18n-ignore: tech
            }
            this.bitBuf = Int64(this.data[this.pos])
            this.pos += 1
            this.bitCnt = 8
        }
        let value = this.bitBuf & 1
        this.bitBuf = this.bitBuf >> 1
        this.bitCnt -= 1
        return value
    }

    func bits(count: Int64): Int64 {
        var value: Int64 = 0
        var i: Int64 = 0
        while (i < count) {
            value |= this.bit() << i
            i += 1
        }
        return value
    }

    func align(): Unit {
        this.bitBuf = 0
        this.bitCnt = 0
    }

    func byte(): Int64 {
        if (this.pos >= this.data.size) {
            throw InflateError("解压数据意外结束") // i18n-ignore: tech
        }
        let value = Int64(this.data[this.pos])
        this.pos += 1
        return value
    }

    func uint16(): Int64 {
        return this.byte() | (this.byte() << 8)
    }
}

/** 规范 Huffman 树，按 puff 的「计数 + 符号表」方式解码，避免建大表。 */
class HuffmanTree {
    private var counts: Array<Int64> = Array<Int64>(16, repeat: 0)
    private var symbols: Array<Int64> = Array<Int64>()

    func build(lengths: Array<Int64>): Bool {
        let counts = ArrayList<Int64>(16)
        var i: Int64 = 0
        while (i <= 15) {
            counts.add(0)
            i += 1
        }
        for (len in lengths) {
            counts[Int64(len)] += 1
        }
        if (counts[0] == lengths.size) {
            this.counts = counts.toArray()
            this.symbols = Array<Int64>()
            return true // 空树：合法，但解码任何位都会失败
        }
        var left: Int64 = 1
        var len: Int64 = 1
        while (len <= 15) {
            left = (left << 1) - counts[Int64(len)]
            if (left < 0) {
                return false // 超额订阅
            }
            len += 1
        }
        let offs = ArrayList<Int64>(16)
        i = 0
        while (i <= 15) {
            offs.add(0)
            i += 1
        }
        len = 1
        while (len < 15) {
            offs[Int64(len + 1)] = offs[Int64(len)] + counts[Int64(len)]
            len += 1
        }
        let symbols = ArrayList<Int64>(lengths.size)
        for (l in lengths) {
            if (l != 0) {
                symbols.add(Int64(0))
            }
        }
        i = 0
        while (i < lengths.size) {
            let l = lengths[i]
            if (l != 0) {
                symbols[Int64(offs[Int64(l)])] = i
                offs[Int64(l)] += 1
            }
            i += 1
        }
        this.counts = counts.toArray()
        this.symbols = symbols.toArray()
        return true
    }

    func decode(reader: BitReader): Int64 {
        var code: Int64 = 0
        var first: Int64 = 0
        var index: Int64 = 0
        var len: Int64 = 1
        while (len <= 15) {
            code |= reader.bit()
            let count = this.counts[Int64(len)]
            if (code - first < count) {
                return this.symbols[Int64(index + (code - first))]
            }
            index += count
            first = (first + count) << 1
            code <<= 1
            len += 1
        }
        throw InflateError("Huffman 码无效") // i18n-ignore: tech
    }
}

/** 可增长的输出缓冲，超过上限立即失败（防解压炸弹）。 */
class OutBuffer {
    private let buf = ArrayList<UInt8>()
    private let limit: Int64

    init(expected: Int64, limit: Int64) {
        this.limit = limit
    }

    private func ensure(extra: Int64): Unit {
        if (this.buf.size + extra > this.limit) {
            throw InflateError("解压结果超过 " + // i18n-ignore: tech
                ((this.limit + 512) / 1024).toString() + " KB 上限") // i18n-ignore: tech
        }
    }

    func push(value: Int64): Unit {
        this.ensure(1)
        this.buf.add(UInt8(value & 0xFF))
    }

    /** LZ77 回溯复制。源与目标可以重叠，逐字节复制即可正确。 */
    func copyBack(distance: Int64, length: Int64): Unit {
        if (distance <= 0 || distance > this.buf.size) {
            throw InflateError("LZ77 回溯距离越界") // i18n-ignore: tech
        }
        this.ensure(length)
        var from: Int64 = this.buf.size - distance
        var i: Int64 = 0
        while (i < length) {
            this.buf.add(this.buf[Int64(from)])
            from += 1
            i += 1
        }
    }

    func bytes(): Array<UInt8> {
        return this.buf.toArray()
    }
}

class DynamicTrees {
    let lit = HuffmanTree()
    let dist = HuffmanTree()
}

func fixedTrees(): DynamicTrees {
    let trees = DynamicTrees()
    let litLengths = ArrayList<Int64>(288)
    var i: Int64 = 0
    while (i < 288) {
        if (i < 144) {
            litLengths.add(8)
        } else if (i < 256) {
            litLengths.add(9)
        } else if (i < 280) {
            litLengths.add(7)
        } else {
            litLengths.add(8)
        }
        i += 1
    }
    let distLengths = ArrayList<Int64>(30)
    i = 0
    while (i < 30) {
        distLengths.add(5)
        i += 1
    }
    trees.lit.build(litLengths.toArray())
    trees.dist.build(distLengths.toArray())
    return trees
}

func readDynamicTrees(reader: BitReader): DynamicTrees {
    let hlit = reader.bits(5) + 257
    let hdist = reader.bits(5) + 1
    let hclen = reader.bits(4) + 4
    let codeLengths = Array<Int64>(19, repeat: 0)
    var i: Int64 = 0
    while (i < hclen) {
        codeLengths[Int64(CODE_LENGTH_ORDER[i])] = reader.bits(3)
        i += 1
    }
    let codeTree = HuffmanTree()
    if (!codeTree.build(codeLengths)) {
        throw InflateError("码长表的 Huffman 树无效") // i18n-ignore: tech
    }

    let total = hlit + hdist
    let lengths = ArrayList<Int64>()
    while (lengths.size < total) {
        let symbol = codeTree.decode(reader)
        if (symbol < 16) {
            lengths.add(symbol)
            continue
        }
        var repeat: Int64 = 0
        var value: Int64 = 0
        if (symbol == 16) {
            if (lengths.size == 0) {
                throw InflateError("重复码没有前值") // i18n-ignore: tech
            }
            value = lengths[lengths.size - 1]
            repeat = reader.bits(2) + 3
        } else if (symbol == 17) {
            repeat = reader.bits(3) + 3
        } else if (symbol == 18) {
            repeat = reader.bits(7) + 11
        } else {
            throw InflateError("非法码长符号 " + symbol.toString()) // i18n-ignore: tech
        }
        if (lengths.size + repeat > total) {
            throw InflateError("码长数量超过声明值") // i18n-ignore: tech
        }
        i = 0
        while (i < repeat) {
            lengths.add(value)
            i += 1
        }
    }

    let all = lengths.toArray()
    let litLengths = Array<Int64>(hlit, repeat: 0)
    i = 0
    while (i < hlit) {
        litLengths[Int64(i)] = all[i]
        i += 1
    }
    let distLengths = Array<Int64>(hdist, repeat: 0)
    i = 0
    while (i < hdist) {
        distLengths[Int64(i)] = all[hlit + i]
        i += 1
    }
    let trees = DynamicTrees()
    if (!trees.lit.build(litLengths)) {
        throw InflateError("字面量 Huffman 树超额订阅") // i18n-ignore: tech
    }
    if (!trees.dist.build(distLengths)) {
        throw InflateError("距离 Huffman 树超额订阅") // i18n-ignore: tech
    }
    return trees
}

func decodeBlock(reader: BitReader, out: OutBuffer, trees: DynamicTrees): Unit {
    while (true) {
        let symbol = trees.lit.decode(reader)
        if (symbol < 256) {
            out.push(symbol)
            continue
        }
        if (symbol == 256) {
            return
        }
        let lengthIndex = symbol - 257
        if (lengthIndex < 0 || lengthIndex >= LENGTH_BASE.size) {
            throw InflateError("非法长度符号 " + symbol.toString()) // i18n-ignore: tech
        }
        let length = LENGTH_BASE[Int64(lengthIndex)] + reader.bits(LENGTH_EXTRA[Int64(lengthIndex)])
        let distSymbol = trees.dist.decode(reader)
        if (distSymbol < 0 || distSymbol >= DIST_BASE.size) {
            throw InflateError("非法距离符号 " + distSymbol.toString()) // i18n-ignore: tech
        }
        let distance = DIST_BASE[Int64(distSymbol)] + reader.bits(DIST_EXTRA[Int64(distSymbol)])
        out.copyBack(distance, length)
    }
}

/** 从 `start` 开始解一段裸 DEFLATE 流。 */
public func inflateRaw(data: Array<UInt8>, start: Int64, expected: Int64, limit: Int64): Array<UInt8> {
    let reader = BitReader(data, start)
    let out = OutBuffer(expected, limit)
    let fixed = fixedTrees()
    var last: Int64 = 0
    while (last == 0) {
        last = reader.bits(1)
        let blockType = reader.bits(2)
        if (blockType == 0) {
            reader.align()
            let length = reader.uint16()
            let inverse = reader.uint16()
            if ((length ^ 0xFFFF) != inverse) {
                throw InflateError("存储块长度校验失败") // i18n-ignore: tech
            }
            var i: Int64 = 0
            while (i < length) {
                out.push(reader.byte())
                i += 1
            }
        } else if (blockType == 1) {
            decodeBlock(reader, out, fixed)
        } else if (blockType == 2) {
            decodeBlock(reader, out, readDynamicTrees(reader))
        } else {
            throw InflateError("DEFLATE 块类型 3 非法") // i18n-ignore: tech
        }
    }
    return out.bytes()
}

let CRC_TABLE: Array<Int64> = buildCrcTable()

func buildCrcTable(): Array<Int64> {
    let table = ArrayList<Int64>(256)
    var n: Int64 = 0
    while (n < 256) {
        var c = n
        var k: Int64 = 0
        while (k < 8) {
            if ((c & 1) != 0) {
                c = 0xEDB88320 ^ (c >> 1)
            } else {
                c = c >> 1
            }
            k += 1
        }
        table.add(c)
        n += 1
    }
    return table.toArray()
}

public func crc32(bytes: Array<UInt8>): Int64 {
    var crc: Int64 = 0xFFFFFFFF
    for (b in bytes) {
        crc = CRC_TABLE[Int64((crc ^ Int64(b)) & 0xFF)] ^ (crc >> 8)
    }
    return crc ^ 0xFFFFFFFF
}

func adler32(bytes: Array<UInt8>): Int64 {
    var a: Int64 = 1
    var b: Int64 = 0
    for (byte in bytes) {
        a = (a + Int64(byte)) % 65521
        b = (b + a) % 65521
    }
    return (b << 16) | a
}

public class InflateResult {
    public var ok: Bool = false
    public var bytes: Array<UInt8> = Array<UInt8>()
    public var error: String = ""
    /** 校验和结论，例如「校验和通过」「CRC 不匹配」。 */
    public var note: String = ""
    public var compressed: Int64 = 0
}

func skipZeroTerminated(data: Array<UInt8>, from: Int64): Int64 {
    var pos = from
    while (pos < data.size) {
        let value = data[Int64(pos)]
        pos += 1
        if (value == 0) {
            return pos
        }
    }
    return pos
}

/**
 * gzip 解压。
 * 头部按 RFC 1952 解析（含文件名、注释、额外字段三种可选段），尾部取最后 8 字节做校验。
 */
public func gunzip(data: Array<UInt8>, limit: Int64): InflateResult {
    let result = InflateResult()
    result.compressed = data.size
    try {
        if (data.size < 18 || data[0] != 0x1F || data[1] != 0x8B) {
            result.error = "不是 gzip 数据" // i18n-ignore: tech
            return result
        }
        if (data[2] != 8) {
            result.error = "不支持的 gzip 压缩方法 " + Int64(data[2]).toString() // i18n-ignore: tech
            return result
        }
        var pos: Int64 = 10
        let flags = Int64(data[3])
        if ((flags & 0x04) != 0) {
            if (pos + 2 > data.size) {
                result.error = "gzip 头部不完整" // i18n-ignore: tech
                return result
            }
            let extraLength = Int64(data[Int64(pos)]) | (Int64(data[Int64(pos + 1)]) << 8)
            pos += 2 + extraLength
        }
        if ((flags & 0x08) != 0) {
            pos = skipZeroTerminated(data, pos)
        }
        if ((flags & 0x10) != 0) {
            pos = skipZeroTerminated(data, pos)
        }
        if ((flags & 0x02) != 0) {
            pos += 2
        }
        if (pos >= data.size - 8) {
            result.error = "gzip 数据被截断" // i18n-ignore: tech
            return result
        }
        let expected = Int64(data[data.size - 4]) | (Int64(data[data.size - 3]) << 8) |
            (Int64(data[data.size - 2]) << 16) | (Int64(data[data.size - 1]) << 24)
        let safeExpected = if (expected > 0 && expected <= limit) { expected } else { 0 }
        let out = inflateRaw(data, pos, safeExpected, limit)
        result.bytes = out
        result.ok = true
        let wantCrc = Int64(data[data.size - 8]) | (Int64(data[data.size - 7]) << 8) |
            (Int64(data[data.size - 6]) << 16) | (Int64(data[data.size - 5]) << 24)
        let gotCrc = crc32(out)
        if (wantCrc != gotCrc) {
            result.note = "CRC 校验不匹配（内容可能被改写）" // i18n-ignore: tech
        } else if (expected > 0 && expected <= limit && expected != out.size) {
            result.note = "解压长度与声明值不一致" // i18n-ignore: tech
        } else {
            result.note = "CRC 校验通过" // i18n-ignore: tech
        }
    } catch (err: Exception) {
        result.ok = false
        result.bytes = Array<UInt8>()
        result.error = err.message
    }
    return result
}

/** zlib（RFC 1950）解压。带预置字典的流无法在缺少字典时解压，直接报明确原因。 */
public func zlibInflate(data: Array<UInt8>, limit: Int64): InflateResult {
    let result = InflateResult()
    result.compressed = data.size
    try {
        if (data.size < 6) {
            result.error = "不是 zlib 数据" // i18n-ignore: tech
            return result
        }
        let cmf = Int64(data[0])
        let flg = Int64(data[1])
        if ((cmf & 0x0F) != 8) {
            result.error = "不是 zlib 数据" // i18n-ignore: tech
            return result
        }
        if (((cmf << 8) | flg) % 31 != 0) {
            result.error = "zlib 头部校验失败" // i18n-ignore: tech
            return result
        }
        if ((flg & 0x20) != 0) {
            result.error = "需要预置字典，无法独立解压" // i18n-ignore: tech
            return result
        }
        let out = inflateRaw(data, 2, 0, limit)
        result.bytes = out
        result.ok = true
        let want = (Int64(data[data.size - 4]) << 24) | (Int64(data[data.size - 3]) << 16) |
            (Int64(data[data.size - 2]) << 8) | Int64(data[data.size - 1])
        result.note = if (want == adler32(out)) { "Adler-32 校验通过" } else { "Adler-32 校验不匹配" } // i18n-ignore: tech
    } catch (err: Exception) {
        result.ok = false
        result.bytes = Array<UInt8>()
        result.error = err.message
    }
    return result
}
