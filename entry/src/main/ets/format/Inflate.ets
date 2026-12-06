/**
 * DEFLATE / gzip / zlib 解压（纯 TypeScript 实现）。
 *
 * 为什么不调 `@ohos.zlib`：它只有文件级 API（`decompressFile`），
 * 要把内存里的几 KB 头部先落到缓存文件再读回来。对一个「只看前 4 KB 判断类型」的
 * 探测流程来说，这既慢又脏（临时文件、并发命名、失败清理）。更关键的是——
 * 纯逻辑才能在 Node 里对着 `node:zlib` 做逐字节比对，解压算法写错了会立刻暴露，
 * 而不是等用户在界面上看到半截乱码。
 *
 * 实现覆盖 RFC 1951（DEFLATE）的三种块：存储块、固定 Huffman、动态 Huffman，
 * 以及 RFC 1952（gzip）与 RFC 1950（zlib）的封装与校验和。
 * 输出有硬上限：一个 200 字节的 gzip 炸弹可以解出 10 GB，必须在这里拦住。
 */

const LENGTH_BASE: number[] = [
  3, 4, 5, 6, 7, 8, 9, 10, 11, 13, 15, 17, 19, 23, 27, 31,
  35, 43, 51, 59, 67, 83, 99, 115, 131, 163, 195, 227, 258
];
const LENGTH_EXTRA: number[] = [
  0, 0, 0, 0, 0, 0, 0, 0, 1, 1, 1, 1, 2, 2, 2, 2,
  3, 3, 3, 3, 4, 4, 4, 4, 5, 5, 5, 5, 0
];
const DIST_BASE: number[] = [
  1, 2, 3, 4, 5, 7, 9, 13, 17, 25, 33, 49, 65, 97, 129, 193,
  257, 385, 513, 769, 1025, 1537, 2049, 3073, 4097, 6145, 8193, 12289, 16385, 24577
];
const DIST_EXTRA: number[] = [
  0, 0, 0, 0, 1, 1, 2, 2, 3, 3, 4, 4, 5, 5, 6, 6,
  7, 7, 8, 8, 9, 9, 10, 10, 11, 11, 12, 12, 13, 13
];
const CODE_LENGTH_ORDER: number[] = [
  16, 17, 18, 0, 8, 7, 9, 6, 10, 5, 11, 4, 12, 3, 13, 2, 14, 1, 15
];

/** 逐位读取（DEFLATE 的位序是「低位在前」）。 */
class BitReader {
  private readonly data: Uint8Array;
  private pos: number;
  private bitBuf: number = 0;
  private bitCnt: number = 0;

  constructor(data: Uint8Array, start: number) {
    this.data = data;
    this.pos = start;
  }

  bit(): number {
    if (this.bitCnt === 0) {
      if (this.pos >= this.data.length) {
        throw new Error('解压数据意外结束');
      }
      this.bitBuf = this.data[this.pos];
      this.pos += 1;
      this.bitCnt = 8;
    }
    const value: number = this.bitBuf & 1;
    this.bitBuf = this.bitBuf >> 1;
    this.bitCnt -= 1;
    return value;
  }

  bits(count: number): number {
    let value: number = 0;
    for (let i: number = 0; i < count; i++) {
      value |= this.bit() << i;
    }
    return value;
  }

  align(): void {
    this.bitBuf = 0;
    this.bitCnt = 0;
  }

  byte(): number {
    if (this.pos >= this.data.length) {
      throw new Error('解压数据意外结束');
    }
    const value: number = this.data[this.pos];
    this.pos += 1;
    return value;
  }

  uint16(): number {
    return this.byte() | (this.byte() << 8);
  }
}

/** 规范 Huffman 树，按 puff 的「计数 + 符号表」方式解码，避免建大表。 */
class HuffmanTree {
  private counts: number[] = [];
  private symbols: number[] = [];

  build(lengths: number[]): boolean {
    this.counts = [];
    for (let i: number = 0; i <= 15; i++) {
      this.counts.push(0);
    }
    for (let i: number = 0; i < lengths.length; i++) {
      this.counts[lengths[i]] += 1;
    }
    if (this.counts[0] === lengths.length) {
      this.symbols = [];
      return true; // 空树：合法，但解码任何位都会失败
    }
    let left: number = 1;
    for (let len: number = 1; len <= 15; len++) {
      left = (left << 1) - this.counts[len];
      if (left < 0) {
        return false; // 超额订阅
      }
    }
    const offs: number[] = [];
    for (let len: number = 0; len <= 15; len++) {
      offs.push(0);
    }
    for (let len: number = 1; len < 15; len++) {
      offs[len + 1] = offs[len] + this.counts[len];
    }
    const symbols: number[] = [];
    for (let i: number = 0; i < lengths.length; i++) {
      symbols.push(0);
    }
    for (let i: number = 0; i < lengths.length; i++) {
      const len: number = lengths[i];
      if (len !== 0) {
        symbols[offs[len]] = i;
        offs[len] += 1;
      }
    }
    this.symbols = symbols;
    return true;
  }

  decode(reader: BitReader): number {
    let code: number = 0;
    let first: number = 0;
    let index: number = 0;
    for (let len: number = 1; len <= 15; len++) {
      code |= reader.bit();
      const count: number = this.counts[len];
      if (code - first < count) {
        return this.symbols[index + (code - first)];
      }
      index += count;
      first = (first + count) << 1;
      code <<= 1;
    }
    throw new Error('Huffman 码无效');
  }
}

/** 可增长的输出缓冲，超过上限立即失败（防解压炸弹）。 */
class OutBuffer {
  private buf: Uint8Array;
  private used: number = 0;
  private readonly limit: number;

  constructor(expected: number, limit: number) {
    this.limit = limit;
    let initial: number = expected > 0 ? expected : 4096;
    if (initial > limit) {
      initial = limit;
    }
    if (initial < 64) {
      initial = 64;
    }
    this.buf = new Uint8Array(initial);
  }

  private ensure(extra: number): void {
    if (this.used + extra > this.limit) {
      throw new Error('解压结果超过 ' + Math.round(this.limit / 1024).toString() + ' KB 上限');
    }
    if (this.used + extra <= this.buf.length) {
      return;
    }
    let next: number = this.buf.length * 2;
    while (next < this.used + extra) {
      next *= 2;
    }
    if (next > this.limit) {
      next = this.limit;
    }
    const grown: Uint8Array = new Uint8Array(next);
    grown.set(this.buf.subarray(0, this.used));
    this.buf = grown;
  }

  push(value: number): void {
    this.ensure(1);
    this.buf[this.used] = value;
    this.used += 1;
  }

  /** LZ77 回溯复制。源与目标可以重叠，逐字节复制即可正确。 */
  copyBack(distance: number, length: number): void {
    if (distance <= 0 || distance > this.used) {
      throw new Error('LZ77 回溯距离越界');
    }
    this.ensure(length);
    let from: number = this.used - distance;
    for (let i: number = 0; i < length; i++) {
      this.buf[this.used] = this.buf[from];
      this.used += 1;
      from += 1;
    }
  }

  bytes(): Uint8Array {
    return this.buf.slice(0, this.used);
  }
}

class DynamicTrees {
  lit: HuffmanTree = new HuffmanTree();
  dist: HuffmanTree = new HuffmanTree();
}

function fixedTrees(): DynamicTrees {
  const trees: DynamicTrees = new DynamicTrees();
  const litLengths: number[] = [];
  for (let i: number = 0; i < 288; i++) {
    if (i < 144) {
      litLengths.push(8);
    } else if (i < 256) {
      litLengths.push(9);
    } else if (i < 280) {
      litLengths.push(7);
    } else {
      litLengths.push(8);
    }
  }
  const distLengths: number[] = [];
  for (let i: number = 0; i < 30; i++) {
    distLengths.push(5);
  }
  trees.lit.build(litLengths);
  trees.dist.build(distLengths);
  return trees;
}

function readDynamicTrees(reader: BitReader): DynamicTrees {
  const hlit: number = reader.bits(5) + 257;
  const hdist: number = reader.bits(5) + 1;
  const hclen: number = reader.bits(4) + 4;
  const codeLengths: number[] = [];
  for (let i: number = 0; i < 19; i++) {
    codeLengths.push(0);
  }
  for (let i: number = 0; i < hclen; i++) {
    codeLengths[CODE_LENGTH_ORDER[i]] = reader.bits(3);
  }
  const codeTree: HuffmanTree = new HuffmanTree();
  if (!codeTree.build(codeLengths)) {
    throw new Error('码长表的 Huffman 树无效');
  }

  const total: number = hlit + hdist;
  const lengths: number[] = [];
  while (lengths.length < total) {
    const symbol: number = codeTree.decode(reader);
    if (symbol < 16) {
      lengths.push(symbol);
      continue;
    }
    let repeat: number = 0;
    let value: number = 0;
    if (symbol === 16) {
      if (lengths.length === 0) {
        throw new Error('重复码没有前值');
      }
      value = lengths[lengths.length - 1];
      repeat = reader.bits(2) + 3;
    } else if (symbol === 17) {
      repeat = reader.bits(3) + 3;
    } else if (symbol === 18) {
      repeat = reader.bits(7) + 11;
    } else {
      throw new Error('非法码长符号 ' + symbol.toString());
    }
    if (lengths.length + repeat > total) {
      throw new Error('码长数量超过声明值');
    }
    for (let i: number = 0; i < repeat; i++) {
      lengths.push(value);
    }
  }

  const trees: DynamicTrees = new DynamicTrees();
  if (!trees.lit.build(lengths.slice(0, hlit))) {
    throw new Error('字面量 Huffman 树超额订阅');
  }
  if (!trees.dist.build(lengths.slice(hlit))) {
    throw new Error('距离 Huffman 树超额订阅');
  }
  return trees;
}

function decodeBlock(reader: BitReader, out: OutBuffer, trees: DynamicTrees): void {
  while (true) {
    const symbol: number = trees.lit.decode(reader);
    if (symbol < 256) {
      out.push(symbol);
      continue;
    }
    if (symbol === 256) {
      return;
    }
    const lengthIndex: number = symbol - 257;
    if (lengthIndex < 0 || lengthIndex >= LENGTH_BASE.length) {
      throw new Error('非法长度符号 ' + symbol.toString());
    }
    const length: number = LENGTH_BASE[lengthIndex] + reader.bits(LENGTH_EXTRA[lengthIndex]);
    const distSymbol: number = trees.dist.decode(reader);
    if (distSymbol < 0 || distSymbol >= DIST_BASE.length) {
      throw new Error('非法距离符号 ' + distSymbol.toString());
    }
    const distance: number = DIST_BASE[distSymbol] + reader.bits(DIST_EXTRA[distSymbol]);
    out.copyBack(distance, length);
  }
}

/** 从 `start` 开始解一段裸 DEFLATE 流。 */
export function inflateRaw(data: Uint8Array, start: number, expected: number, limit: number): Uint8Array {
  const reader: BitReader = new BitReader(data, start);
  const out: OutBuffer = new OutBuffer(expected, limit);
  const fixed: DynamicTrees = fixedTrees();
  let last: number = 0;
  while (last === 0) {
    last = reader.bits(1);
    const type: number = reader.bits(2);
    if (type === 0) {
      reader.align();
      const length: number = reader.uint16();
      const inverse: number = reader.uint16();
      if ((length ^ 0xffff) !== inverse) {
        throw new Error('存储块长度校验失败');
      }
      for (let i: number = 0; i < length; i++) {
        out.push(reader.byte());
      }
    } else if (type === 1) {
      decodeBlock(reader, out, fixed);
    } else if (type === 2) {
      decodeBlock(reader, out, readDynamicTrees(reader));
    } else {
      throw new Error('DEFLATE 块类型 3 非法');
    }
  }
  return out.bytes();
}

let crcTable: number[] | null = null;

function crcTableOf(): number[] {
  if (crcTable !== null) {
    return crcTable;
  }
  const table: number[] = [];
  for (let n: number = 0; n < 256; n++) {
    let c: number = n;
    for (let k: number = 0; k < 8; k++) {
      c = (c & 1) !== 0 ? (0xEDB88320 ^ (c >>> 1)) : (c >>> 1);
    }
    table.push(c >>> 0);
  }
  crcTable = table;
  return table;
}

export function crc32(bytes: Uint8Array): number {
  const table: number[] = crcTableOf();
  let crc: number = 0xFFFFFFFF;
  for (let i: number = 0; i < bytes.length; i++) {
    crc = table[(crc ^ bytes[i]) & 0xFF] ^ (crc >>> 8);
  }
  return (crc ^ 0xFFFFFFFF) >>> 0;
}

function adler32(bytes: Uint8Array): number {
  let a: number = 1;
  let b: number = 0;
  for (let i: number = 0; i < bytes.length; i++) {
    a = (a + bytes[i]) % 65521;
    b = (b + a) % 65521;
  }
  return ((b << 16) | a) >>> 0;
}

export class InflateResult {
  ok: boolean = false;
  bytes: Uint8Array = new Uint8Array(0);
  error: string = '';
  /** 校验和结论，例如「校验和通过」「CRC 不匹配」。 */
  note: string = '';
  compressed: number = 0;
}

function skipZeroTerminated(data: Uint8Array, from: number): number {
  let pos: number = from;
  while (pos < data.length) {
    const value: number = data[pos];
    pos += 1;
    if (value === 0) {
      return pos;
    }
  }
  return pos;
}

/**
 * gzip 解压。
 * 头部按 RFC 1952 解析（含文件名、注释、额外字段三种可选段），尾部取最后 8 字节做校验。
 */
export function gunzip(data: Uint8Array, limit: number): InflateResult {
  const result: InflateResult = new InflateResult();
  result.compressed = data.length;
  try {
    if (data.length < 18 || data[0] !== 0x1f || data[1] !== 0x8b) {
      result.error = '不是 gzip 数据';
      return result;
    }
    if (data[2] !== 8) {
      result.error = '不支持的 gzip 压缩方法 ' + data[2].toString();
      return result;
    }
    let pos: number = 10;
    const flags: number = data[3];
    if ((flags & 0x04) !== 0) {
      if (pos + 2 > data.length) {
        result.error = 'gzip 头部不完整';
        return result;
      }
      const extraLength: number = data[pos] | (data[pos + 1] << 8);
      pos += 2 + extraLength;
    }
    if ((flags & 0x08) !== 0) {
      pos = skipZeroTerminated(data, pos);
    }
    if ((flags & 0x10) !== 0) {
      pos = skipZeroTerminated(data, pos);
    }
    if ((flags & 0x02) !== 0) {
      pos += 2;
    }
    if (pos >= data.length - 8) {
      result.error = 'gzip 数据被截断';
      return result;
    }
    const expected: number = data[data.length - 4] | (data[data.length - 3] << 8) |
      (data[data.length - 2] << 16) | (data[data.length - 1] << 24);
    const safeExpected: number = expected > 0 && expected <= limit ? expected : 0;
    const out: Uint8Array = inflateRaw(data, pos, safeExpected, limit);
    result.bytes = out;
    result.ok = true;
    const wantCrc: number = (data[data.length - 8] | (data[data.length - 7] << 8) |
      (data[data.length - 6] << 16) | (data[data.length - 5] << 24)) >>> 0;
    const gotCrc: number = crc32(out);
    if (wantCrc !== gotCrc) {
      result.note = 'CRC 校验不匹配（内容可能被改写）';
    } else if (expected > 0 && expected <= limit && expected !== out.length) {
      result.note = '解压长度与声明值不一致';
    } else {
      result.note = 'CRC 校验通过';
    }
  } catch (err) {
    result.ok = false;
    result.bytes = new Uint8Array(0);
    result.error = (err as Error).message;
  }
  return result;
}

/** zlib（RFC 1950）解压。带预置字典的流无法在缺少字典时解压，直接报明确原因。 */
export function zlibInflate(data: Uint8Array, limit: number): InflateResult {
  const result: InflateResult = new InflateResult();
  result.compressed = data.length;
  try {
    if (data.length < 6) {
      result.error = '不是 zlib 数据';
      return result;
    }
    const cmf: number = data[0];
    const flg: number = data[1];
    if ((cmf & 0x0f) !== 8) {
      result.error = '不是 zlib 数据';
      return result;
    }
    if (((cmf << 8) | flg) % 31 !== 0) {
      result.error = 'zlib 头部校验失败';
      return result;
    }
    if ((flg & 0x20) !== 0) {
      result.error = '需要预置字典，无法独立解压';
      return result;
    }
    const out: Uint8Array = inflateRaw(data, 2, 0, limit);
    result.bytes = out;
    result.ok = true;
    const want: number = ((data[data.length - 4] << 24) | (data[data.length - 3] << 16) |
      (data[data.length - 2] << 8) | data[data.length - 1]) >>> 0;
    result.note = want === adler32(out) ? 'Adler-32 校验通过' : 'Adler-32 校验不匹配';
  } catch (err) {
    result.ok = false;
    result.bytes = new Uint8Array(0);
    result.error = (err as Error).message;
  }
  return result;
}
