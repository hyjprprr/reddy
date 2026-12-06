import {
  RespValue, RespSimple, RespErrorReply, RespInteger, RespBulk, RespNull, RespArray,
  RespMap, RespMapEntry, RespSet, RespDouble, RespBoolean, RespBigNumber, RespVerbatim,
  RespPush, RespAttribute
} from './RespValue.ts';
import { utf8Decode } from './Utf8.ts';

export const STATUS_VALUE: string = 'value';
export const STATUS_NEED_MORE: string = 'need-more';
export const STATUS_ERROR: string = 'error';

/**
 * 一次解析尝试的结果。
 * - `value`：解析出一个完整的顶层值，已从缓冲区消费；
 * - `need-more`：字节不足，缓冲区保持不变，等待下一次 push；
 * - `error`：字节流已不可信，缓冲区被清空，调用方应断开并重连。
 */
export class ParseResult {
  readonly status: string;
  readonly value: RespValue | null;
  readonly message: string;

  private constructor(status: string, value: RespValue | null, message: string) {
    this.status = status;
    this.value = value;
    this.message = message;
  }

  static ofValue(value: RespValue): ParseResult {
    return new ParseResult(STATUS_VALUE, value, '');
  }

  static needMore(): ParseResult {
    return new ParseResult(STATUS_NEED_MORE, null, '');
  }

  static ofError(message: string): ParseResult {
    return new ParseResult(STATUS_ERROR, null, message);
  }
}

/** 内部控制流：字节不足，需要更多数据。 */
class NeedMoreError extends Error {
  constructor() {
    super('need more bytes');
  }
}

/** 内部控制流：字节流非法，不可继续解析。 */
class RespFault extends Error {
  readonly detail: string;

  constructor(detail: string) {
    super(detail);
    this.detail = detail;
  }
}

const CR: number = 0x0D;
const LF: number = 0x0A;
const BYTE_PLUS: number = 0x2B;
const BYTE_MINUS: number = 0x2D;
const BYTE_COLON: number = 0x3A;
const BYTE_DOLLAR: number = 0x24;
const BYTE_STAR: number = 0x2A;
const BYTE_UNDERSCORE: number = 0x5F;
const BYTE_COMMA: number = 0x2C;
const BYTE_HASH: number = 0x23;
const BYTE_LPAREN: number = 0x28;
const BYTE_EQUAL: number = 0x3D;
const BYTE_PERCENT: number = 0x25;
const BYTE_TILDE: number = 0x7E;
const BYTE_GT: number = 0x3E;
const BYTE_PIPE: number = 0x7C;

/**
 * RESP2 / RESP3 增量解析器。
 *
 * 设计要点：
 * - TCP 只保证字节流，不保证边界；`push` 接收任意切片，`next` 每次尝试取出一个完整顶层值。
 * - 采用「游标 + 回滚」：解析到一半发现字节不足时抛 NeedMore，游标复位，缓冲区原样保留。
 *   这比显式状态机代码量小得多，且对半包/粘包天然正确；代价是超长数组在多次到达时会被重复扫描，
 *   而实际响应的元素数受展示上限约束，这个代价可接受。
 * - 任何非法字节都转成 error 而不是抛给调用方，并且清空缓冲区——流一旦错位，继续解析只会产生垃圾。
 */
export class RespStreamParser {
  private buf: Uint8Array;
  private end: number = 0;
  private pos: number = 0;

  private readonly maxBulk: number;
  private readonly maxDepth: number;
  private readonly maxItems: number;
  private readonly maxLine: number;

  constructor(maxBulk: number = 512 * 1024 * 1024, maxDepth: number = 64,
              maxItems: number = 1000000, maxLine: number = 64 * 1024) {
    this.buf = new Uint8Array(1024);
    this.maxBulk = maxBulk;
    this.maxDepth = maxDepth;
    this.maxItems = maxItems;
    this.maxLine = maxLine;
  }

  /** 追加一段网络字节。不解析，仅缓存。 */
  push(chunk: Uint8Array): void {
    if (chunk.length === 0) {
      return;
    }
    this.ensure(chunk.length);
    for (let i: number = 0; i < chunk.length; i++) {
      this.buf[this.end + i] = chunk[i];
    }
    this.end += chunk.length;
  }

  /** 当前缓冲区中尚未消费的字节数。 */
  pending(): number {
    return this.end;
  }

  /** 丢弃所有缓存，用于连接重建。 */
  reset(): void {
    this.end = 0;
    this.pos = 0;
  }

  /**
   * 尝试取出一个完整的顶层值。
   * 成功时消费对应字节；失败（need-more）时缓冲区完全不变。
   */
  next(): ParseResult {
    if (this.end === 0) {
      return ParseResult.needMore();
    }
    this.pos = 0;
    try {
      const value: RespValue = this.parseValue(0);
      this.consume(this.pos);
      return ParseResult.ofValue(value);
    } catch (e) {
      if (e instanceof NeedMoreError) {
        return ParseResult.needMore();
      }
      if (e instanceof RespFault) {
        const message: string = (e as RespFault).detail;
        this.reset();
        return ParseResult.ofError(message);
      }
      this.reset();
      return ParseResult.ofError('unexpected parser failure');
    }
  }

  // ---- 内部实现 ----

  private consume(count: number): void {
    if (count >= this.end) {
      this.end = 0;
      this.pos = 0;
      return;
    }
    let write: number = 0;
    for (let i: number = count; i < this.end; i++) {
      this.buf[write] = this.buf[i];
      write += 1;
    }
    this.end = write;
    this.pos = 0;
  }

  private ensure(extra: number): void {
    const needed: number = this.end + extra;
    if (needed <= this.buf.length) {
      return;
    }
    let cap: number = this.buf.length;
    while (cap < needed) {
      cap = cap * 2;
    }
    const next: Uint8Array = new Uint8Array(cap);
    for (let i: number = 0; i < this.end; i++) {
      next[i] = this.buf[i];
    }
    this.buf = next;
  }

  private requireBytes(count: number): void {
    if (this.end - this.pos < count) {
      throw new NeedMoreError();
    }
  }

  /** 读取一行（不含 CRLF），游标移到下一行行首。 */
  private readLine(): string {
    for (let i: number = this.pos; i < this.end; i++) {
      const b: number = this.buf[i];
      if (b === CR) {
        if (i + 1 >= this.end) {
          throw new NeedMoreError();
        }
        if (this.buf[i + 1] !== LF) {
          throw new RespFault('expected LF after CR at offset ' + i.toString());
        }
        const line: string = asciiOf(this.buf, this.pos, i);
        this.pos = i + 2;
        return line;
      }
      if (b === LF) {
        throw new RespFault('unexpected LF at offset ' + i.toString());
      }
    }
    if (this.end - this.pos > this.maxLine) {
      throw new RespFault('header line exceeds ' + this.maxLine.toString() + ' bytes');
    }
    throw new NeedMoreError();
  }

  private parseValue(depth: number): RespValue {
    if (depth > this.maxDepth) {
      throw new RespFault('nesting depth exceeds ' + this.maxDepth.toString());
    }
    if (this.pos >= this.end) {
      throw new NeedMoreError();
    }
    const type: number = this.buf[this.pos];
    switch (type) {
      case BYTE_PLUS:
        this.pos += 1;
        return new RespSimple(this.readLine());
      case BYTE_MINUS:
        this.pos += 1;
        return new RespErrorReply(this.readLine());
      case BYTE_COLON:
        this.pos += 1;
        return this.parseIntegerValue();
      case BYTE_DOLLAR:
        this.pos += 1;
        return this.parseBulk();
      case BYTE_STAR:
        this.pos += 1;
        return this.parseAggregate(depth, BYTE_STAR);
      case BYTE_UNDERSCORE:
        this.pos += 1;
        this.readLine();
        return new RespNull();
      case BYTE_COMMA:
        this.pos += 1;
        return this.parseDouble();
      case BYTE_HASH:
        this.pos += 1;
        return this.parseBoolean();
      case BYTE_LPAREN:
        this.pos += 1;
        return new RespBigNumber(this.parseBigNumber());
      case BYTE_EQUAL:
        this.pos += 1;
        return this.parseVerbatim();
      case BYTE_PERCENT:
        this.pos += 1;
        return this.parseAggregate(depth, BYTE_PERCENT);
      case BYTE_TILDE:
        this.pos += 1;
        return this.parseAggregate(depth, BYTE_TILDE);
      case BYTE_GT:
        this.pos += 1;
        return this.parseAggregate(depth, BYTE_GT);
      case BYTE_PIPE:
        this.pos += 1;
        return this.parseAttribute(depth);
      default:
        throw new RespFault('unexpected type byte 0x' + hexByte(type));
    }
  }

  private parseIntegerValue(): RespInteger {
    const line: string = this.readLine();
    return new RespInteger(parseDecimal(line), line);
  }

  private parseBulk(): RespValue {
    const line: string = this.readLine();
    const len: number = parseDecimal(line);
    if (len === -1) {
      return new RespNull();
    }
    if (len < -1) {
      throw new RespFault('invalid bulk length ' + len.toString());
    }
    if (len > this.maxBulk) {
      throw new RespFault('bulk length ' + len.toString() + ' exceeds limit ' + this.maxBulk.toString());
    }
    this.requireBytes(len + 2);
    const start: number = this.pos;
    if (this.buf[start + len] !== CR || this.buf[start + len + 1] !== LF) {
      throw new RespFault('bulk string not terminated by CRLF');
    }
    const bytes: Uint8Array = new Uint8Array(len);
    for (let i: number = 0; i < len; i++) {
      bytes[i] = this.buf[start + i];
    }
    this.pos = start + len + 2;
    return new RespBulk(bytes);
  }

  private parseAggregate(depth: number, type: number): RespValue {
    const count: number = parseDecimal(this.readLine());
    if (count === -1) {
      return new RespNull();
    }
    if (count < -1) {
      throw new RespFault('invalid aggregate length ' + count.toString());
    }
    if (count > this.maxItems) {
      throw new RespFault('aggregate size ' + count.toString() + ' exceeds limit ' + this.maxItems.toString());
    }
    if (type === BYTE_PERCENT) {
      const entries: RespMapEntry[] = [];
      for (let i: number = 0; i < count; i++) {
        const key: RespValue = this.parseValue(depth + 1);
        const value: RespValue = this.parseValue(depth + 1);
        entries.push(new RespMapEntry(key, value));
      }
      return new RespMap(entries);
    }
    const items: RespValue[] = [];
    for (let i: number = 0; i < count; i++) {
      items.push(this.parseValue(depth + 1));
    }
    if (type === BYTE_STAR) {
      return new RespArray(items);
    }
    if (type === BYTE_TILDE) {
      return new RespSet(items);
    }
    return new RespPush(items);
  }

  private parseAttribute(depth: number): RespAttribute {
    const count: number = parseDecimal(this.readLine());
    if (count < 0) {
      throw new RespFault('invalid attribute length ' + count.toString());
    }
    if (count > this.maxItems) {
      throw new RespFault('attribute size ' + count.toString() + ' exceeds limit');
    }
    const entries: RespMapEntry[] = [];
    for (let i: number = 0; i < count; i++) {
      const key: RespValue = this.parseValue(depth + 1);
      const value: RespValue = this.parseValue(depth + 1);
      entries.push(new RespMapEntry(key, value));
    }
    const inner: RespValue = this.parseValue(depth + 1);
    return new RespAttribute(new RespMap(entries), inner);
  }

  private parseDouble(): RespDouble {
    const raw: string = this.readLine();
    if (raw === 'inf') {
      return new RespDouble(Infinity, raw);
    }
    if (raw === '-inf') {
      return new RespDouble(-Infinity, raw);
    }
    if (raw === 'nan') {
      return new RespDouble(NaN, raw);
    }
    const value: number = Number(raw);
    if (Number.isNaN(value)) {
      throw new RespFault('invalid double "' + raw + '"');
    }
    return new RespDouble(value, raw);
  }

  private parseBoolean(): RespBoolean {
    const line: string = this.readLine();
    if (line === 't') {
      return new RespBoolean(true);
    }
    if (line === 'f') {
      return new RespBoolean(false);
    }
    throw new RespFault('invalid boolean "' + line + '"');
  }

  private parseBigNumber(): string {
    const line: string = this.readLine();
    if (!isSignedDecimal(line)) {
      throw new RespFault('invalid big number "' + line + '"');
    }
    return line;
  }

  private parseVerbatim(): RespVerbatim {
    const len: number = parseDecimal(this.readLine());
    if (len < 4) {
      throw new RespFault('verbatim length ' + len.toString() + ' is too short');
    }
    if (len > this.maxBulk) {
      throw new RespFault('verbatim length exceeds limit');
    }
    this.requireBytes(len + 2);
    const start: number = this.pos;
    if (this.buf[start + len] !== CR || this.buf[start + len + 1] !== LF) {
      throw new RespFault('verbatim string not terminated by CRLF');
    }
    const format: string = asciiOf(this.buf, start, start + 3);
    if (this.buf[start + 3] !== BYTE_COLON) {
      throw new RespFault('verbatim format must be followed by ":"');
    }
    const body: Uint8Array = new Uint8Array(len - 4);
    for (let i: number = 0; i < len - 4; i++) {
      body[i] = this.buf[start + 4 + i];
    }
    this.pos = start + len + 2;
    return new RespVerbatim(format, utf8Decode(body));
  }
}

/** ASCII 切片转字符串：协议头与简单串按字节直出，不做 UTF-8 解释。 */
function asciiOf(buf: Uint8Array, from: number, to: number): string {
  const parts: string[] = [];
  for (let i: number = from; i < to; i++) {
    parts.push(String.fromCharCode(buf[i]));
  }
  return parts.join('');
}

/**
 * 解析十进制长度/整数。
 * 拒绝空串、正负号重复、非数字字符，以及超出安全整数范围的绝对值。
 */
function parseDecimal(text: string): number {
  if (text.length === 0) {
    throw new RespFault('empty number');
  }
  let i: number = 0;
  let sign: number = 1;
  if (text.charCodeAt(0) === BYTE_MINUS) {
    sign = -1;
    i = 1;
  }
  if (i >= text.length) {
    throw new RespFault('invalid number "' + text + '"');
  }
  let value: number = 0;
  for (; i < text.length; i++) {
    const c: number = text.charCodeAt(i);
    if (c < 0x30 || c > 0x39) {
      throw new RespFault('invalid number "' + text + '"');
    }
    value = value * 10 + (c - 0x30);
    if (value > 9007199254740991) {
      throw new RespFault('number out of range "' + text + '"');
    }
  }
  return sign * value;
}

function isSignedDecimal(text: string): boolean {
  if (text.length === 0) {
    return false;
  }
  let i: number = text.charCodeAt(0) === BYTE_MINUS ? 1 : 0;
  if (i >= text.length) {
    return false;
  }
  for (; i < text.length; i++) {
    const c: number = text.charCodeAt(i);
    if (c < 0x30 || c > 0x39) {
      return false;
    }
  }
  return true;
}

function hexByte(value: number): string {
  const hex: string = value.toString(16).toUpperCase();
  return hex.length < 2 ? '0' + hex : hex;
}
