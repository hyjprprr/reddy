import { utf8Decode } from './Utf8.ts';

/**
 * RESP 值的类型判别名。
 *
 * 采用「基类 + 子类 + kind 字段」而非 TypeScript 的对象联合类型，原因：
 * ArkTS 的类型收窄对字符串字面量联合支持有限，而 `instanceof` 是稳定且可读的分派方式。
 * 上层按 kind 做粗分流、按 instanceof 做精细取值，两者都不需要 any。
 */
export const KIND_SIMPLE: string = 'simple';
export const KIND_ERROR: string = 'error';
export const KIND_INTEGER: string = 'integer';
export const KIND_BULK: string = 'bulk';
export const KIND_NULL: string = 'null';
export const KIND_ARRAY: string = 'array';
export const KIND_MAP: string = 'map';
export const KIND_SET: string = 'set';
export const KIND_DOUBLE: string = 'double';
export const KIND_BOOLEAN: string = 'boolean';
export const KIND_BIGNUM: string = 'bignum';
export const KIND_VERBATIM: string = 'verbatim';
export const KIND_PUSH: string = 'push';
export const KIND_ATTRIBUTE: string = 'attribute';

/**
 * 所有 RESP 值的公共基类。仅承载类型判别，不含业务语义。
 */
export class RespValue {
  readonly kind: string;

  constructor(kind: string) {
    this.kind = kind;
  }
}

/** `+OK\r\n` */
export class RespSimple extends RespValue {
  readonly text: string;

  constructor(text: string) {
    super(KIND_SIMPLE);
    this.text = text;
  }
}

/** `-ERR message\r\n`，服务端返回的错误响应。 */
export class RespErrorReply extends RespValue {
  readonly message: string;

  constructor(message: string) {
    super(KIND_ERROR);
    this.message = message;
  }
}

/** `:1000\r\n` */
export class RespInteger extends RespValue {
  readonly value: number;
  /** 原始十进制文本，保留超出 double 精度时的完整值（Redis 整数为 int64）。 */
  readonly raw: string;

  constructor(value: number, raw: string) {
    super(KIND_INTEGER);
    this.value = value;
    this.raw = raw;
  }
}

/**
 * `$6\r\nfoobar\r\n`
 *
 * 字节原样保留：值可能是 gzip、图片或 bitmap，强制转字符串会破坏内容。
 * 需要文本时显式调用 text()。
 */
export class RespBulk extends RespValue {
  readonly bytes: Uint8Array;

  constructor(bytes: Uint8Array) {
    super(KIND_BULK);
    this.bytes = bytes;
  }

  byteLength(): number {
    return this.bytes.length;
  }

  text(): string {
    return utf8Decode(this.bytes);
  }
}

/** RESP2 的 `$-1` / `*-1`，RESP3 的 `_\r\n`。 */
export class RespNull extends RespValue {
  constructor() {
    super(KIND_NULL);
  }
}

/** `*2\r\n...` 数组，元素可为任意类型（含嵌套数组）。 */
export class RespArray extends RespValue {
  readonly items: RespValue[];

  constructor(items: RespValue[]) {
    super(KIND_ARRAY);
    this.items = items;
  }

  size(): number {
    return this.items.length;
  }
}

/** 映射中的一对键值，RESP3 `%` 与属性 `|` 共用。 */
export class RespMapEntry {
  readonly key: RespValue;
  readonly value: RespValue;

  constructor(key: RespValue, value: RespValue) {
    this.key = key;
    this.value = value;
  }
}

/** RESP3 `%2\r\n...` */
export class RespMap extends RespValue {
  readonly entries: RespMapEntry[];

  constructor(entries: RespMapEntry[]) {
    super(KIND_MAP);
    this.entries = entries;
  }

  size(): number {
    return this.entries.length;
  }
}

/** RESP3 `~2\r\n...`，无序集合。 */
export class RespSet extends RespValue {
  readonly items: RespValue[];

  constructor(items: RespValue[]) {
    super(KIND_SET);
    this.items = items;
  }
}

/** RESP3 `,3.14\r\n`。raw 保留原始文本，便于识别 inf / -inf / nan。 */
export class RespDouble extends RespValue {
  readonly value: number;
  readonly raw: string;

  constructor(value: number, raw: string) {
    super(KIND_DOUBLE);
    this.value = value;
    this.raw = raw;
  }
}

/** RESP3 `#t\r\n` / `#f\r\n` */
export class RespBoolean extends RespValue {
  readonly value: boolean;

  constructor(value: boolean) {
    super(KIND_BOOLEAN);
    this.value = value;
  }
}

/** RESP3 `(3492890328409238509324850943850943825024385\r\n`，超出 double 精度，按字符串保留。 */
export class RespBigNumber extends RespValue {
  readonly digits: string;

  constructor(digits: string) {
    super(KIND_BIGNUM);
    this.digits = digits;
  }
}

/** RESP3 `=15\r\ntxt:Some string\r\n`，前三字节为格式标识（txt / mkd）。 */
export class RespVerbatim extends RespValue {
  readonly format: string;
  readonly text: string;

  constructor(format: string, text: string) {
    super(KIND_VERBATIM);
    this.format = format;
    this.text = text;
  }
}

/** RESP3 `>3\r\n...`，客户端追踪等场景的带外推送。 */
export class RespPush extends RespValue {
  readonly items: RespValue[];

  constructor(items: RespValue[]) {
    super(KIND_PUSH);
    this.items = items;
  }

  size(): number {
    return this.items.length;
  }
}

/**
 * RESP3 `|1\r\n...` 属性，语义上附着于其后紧跟的响应。
 * 未开启客户端追踪时服务端不会发送；保留解析能力以免将来出现「无法解释的字节」。
 */
export class RespAttribute extends RespValue {
  readonly attrs: RespMap;
  readonly value: RespValue;

  constructor(attrs: RespMap, value: RespValue) {
    super(KIND_ATTRIBUTE);
    this.attrs = attrs;
    this.value = value;
  }
}
