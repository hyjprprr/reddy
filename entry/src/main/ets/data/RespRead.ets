import { CangjieWireNode } from '../cj/CangjieBridge';
import { utf8Decode } from '../common/utils/Utf8Text';

/**
 * 仓颉线格式节点的取值工具。
 * 所有函数都不抛异常：数据层面对的是服务端返回的任意字节，
 * 一个意外类型就让整页崩掉是不可接受的。取不到就返回空串 / -1，
 * 由调用方决定是显示「—」还是报错。
 */

export function isError(value: CangjieWireNode): boolean {
  return value.t === 'e';
}

export function errorText(value: CangjieWireNode): string {
  return value.t === 'e' ? textOf(value) : '';
}

export function bulkBytes(value: CangjieWireNode): Uint8Array {
  if (value.t === 'b') {
    return new Uint8Array(value.b === undefined ? new ArrayBuffer(0) : value.b);
  }
  return new Uint8Array(0);
}

/** 压成一行文本，仅用于展示与简单取值。 */
export function textOf(value: CangjieWireNode): string {
  if (value.t === 'b') {
    return utf8Decode(bulkBytes(value));
  }
  if (value.t === 'n') {
    return '';
  }
  if (value.t === 'bool') {
    return value.v === 'true' ? 'true' : 'false';
  }
  return value.v === undefined ? '' : value.v;
}

export function intOf(value: CangjieWireNode): number {
  if (value.t === 'i' || value.t === 'd') {
    const parsed: number = Number(value.v === undefined ? '' : value.v);
    return Number.isFinite(parsed) ? Math.trunc(parsed) : -1;
  }
  const text: string = textOf(value);
  const parsed: number = Number(text);
  return Number.isFinite(parsed) ? parsed : -1;
}

export function numOf(value: CangjieWireNode): number {
  if (value.t === 'd' || value.t === 'i') {
    const parsed: number = Number(value.v === undefined ? '' : value.v);
    return Number.isFinite(parsed) ? parsed : Number.NaN;
  }
  const parsed: number = Number(textOf(value));
  return Number.isFinite(parsed) ? parsed : Number.NaN;
}

/** 数组 / 集合 / 推送 / 映射的「一列值」统一取出；其余类型返回空数组。 */
export function itemsOf(value: CangjieWireNode): CangjieWireNode[] {
  if (value.t === 'array' || value.t === 'set' || value.t === 'push' || value.t === 'm') {
    return value.nodes === undefined ? [] : value.nodes;
  }
  return [];
}

export function mapEntriesOf(value: CangjieWireNode): CangjieWireNode[] {
  return value.t === 'm' ? itemsOf(value) : [];
}

export function isNull(value: CangjieWireNode): boolean {
  return value.t === 'n';
}

/** 取扁平数组里的第 n 个，越界返回 null。 */
export function at(items: CangjieWireNode[], index: number): CangjieWireNode | null {
  if (index < 0 || index >= items.length) {
    return null;
  }
  return items[index];
}

/** 扁平数组按 [键, 值, 键, 值…] 转成成对的二维数组，尾部件缺的丢掉。 */
export function pairsOf(flat: CangjieWireNode[]): CangjieWireNode[][] {
  const pairs: CangjieWireNode[][] = [];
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
