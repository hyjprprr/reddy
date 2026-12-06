import {
  RespValue, RespErrorReply, RespSimple, RespInteger, RespBulk, RespArray, RespSet,
  RespPush, RespMap, RespMapEntry, RespDouble, RespBoolean, RespBigNumber, RespVerbatim, RespNull
} from '../protocol/resp/RespValue';

/**
 * 回复的取值工具。
 *
 * 所有函数都不抛异常：数据层的解码面对的是服务端返回的任意字节，
 * 一个意外类型就让整页崩掉是不可接受的。取不到就返回空串 / -1，
 * 由调用方决定是显示「—」还是报错。
 */

export function isError(value: RespValue): boolean {
  return value instanceof RespErrorReply;
}

export function errorText(value: RespValue): string {
  return value instanceof RespErrorReply ? (value as RespErrorReply).message : '';
}

/** 压成一行文本，仅用于展示与简单取值。 */
export function textOf(value: RespValue): string {
  if (value instanceof RespBulk) {
    return (value as RespBulk).text();
  }
  if (value instanceof RespSimple) {
    return (value as RespSimple).text;
  }
  if (value instanceof RespInteger) {
    return (value as RespInteger).raw;
  }
  if (value instanceof RespDouble) {
    return (value as RespDouble).raw;
  }
  if (value instanceof RespBigNumber) {
    return (value as RespBigNumber).digits;
  }
  if (value instanceof RespVerbatim) {
    return (value as RespVerbatim).text;
  }
  if (value instanceof RespBoolean) {
    return (value as RespBoolean).value ? 'true' : 'false';
  }
  if (value instanceof RespNull) {
    return '';
  }
  return '';
}

export function intOf(value: RespValue): number {
  if (value instanceof RespInteger) {
    return (value as RespInteger).value;
  }
  if (value instanceof RespDouble) {
    return Math.trunc((value as RespDouble).value);
  }
  const text: string = textOf(value);
  const parsed: number = Number(text);
  return Number.isFinite(parsed) ? parsed : -1;
}

export function numOf(value: RespValue): number {
  if (value instanceof RespDouble) {
    return (value as RespDouble).value;
  }
  if (value instanceof RespInteger) {
    return (value as RespInteger).value;
  }
  const parsed: number = Number(textOf(value));
  return Number.isFinite(parsed) ? parsed : Number.NaN;
}

/** 数组 / 集合 / 推送三种「一串值」统一取出；其余类型返回空数组。 */
export function itemsOf(value: RespValue): RespValue[] {
  if (value instanceof RespArray) {
    return (value as RespArray).items;
  }
  if (value instanceof RespSet) {
    return (value as RespSet).items;
  }
  if (value instanceof RespPush) {
    return (value as RespPush).items;
  }
  return [];
}

export function mapEntriesOf(value: RespValue): RespValue[] {
  const out: RespValue[] = [];
  if (value instanceof RespMap) {
    const entries: RespMapEntry[] = (value as RespMap).entries;
    for (let i: number = 0; i < entries.length; i++) {
      out.push(entries[i].key);
      out.push(entries[i].value);
    }
  }
  return out;
}

export function isNull(value: RespValue): boolean {
  return value instanceof RespNull;
}

/**
 * 取扁平数组里的第 n 个，越界返回 null。
 * 解码时逐项取比一次 `for` 更啰嗦，但少了「数组长度不对就静默错位」的风险。
 */
export function at(items: RespValue[], index: number): RespValue | null {
  if (index < 0 || index >= items.length) {
    return null;
  }
  return items[index];
}

/** 扁平数组按 [键, 值, 键, 值…] 转成成对的二维数组，尾部残缺的丢掉。 */
export function pairsOf(flat: RespValue[]): RespValue[][] {
  const pairs: RespValue[][] = [];
  for (let i: number = 0; i + 1 < flat.length; i += 2) {
    pairs.push([flat[i], flat[i + 1]]);
  }
  return pairs;
}

/**
 * 把浮点分值格式化成「不留无意义小数」的文本。
 * `2.0` 显示成 `2`，否则 zset 里全是 `2.0000000000000004` 之类的噪声。
 */
export function scoreText(value: number): string {
  if (!Number.isFinite(value)) {
    return Number.isNaN(value) ? 'nan' : (value > 0 ? 'inf' : '-inf');
  }
  if (Number.isInteger(value)) {
    return value.toString();
  }
  return value.toFixed(6).replace(/0+$/, '').replace(/\.$/, '');
}
