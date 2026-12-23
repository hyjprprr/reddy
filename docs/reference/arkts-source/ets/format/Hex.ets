/**
 * 字节转储视图：十六进制每行 16 字节，二进制每行 8 字节。
 * 不附 ASCII 字符列——字符解读交给 ASCII 视图，避免一列里混两种信息。
 * 偏移量不再显示：查看浮层已有行号槽，再摆一列 8 位偏移只是重复脚手架。
 * 超过 `maxBytes` 就停止，不生成整片文本——一个 64 MB 的值渲染成字符串会直接
 * 把客户端拖死。
 */

import { codecHex } from './Codec';

const BYTES_PER_LINE: number = 16;

/** 单字节 hex 也走官方编码，避免自己维护十六进制字母表。 */
function hexByte(value: number): string {
  return codecHex(new Uint8Array([value]));
}

/** 单行：`7B 22 61 22 ...` */
export function hexLine(bytes: Uint8Array, offset: number, count: number): string {
  let hexPart: string = '';
  for (let i: number = 0; i < count; i++) {
    hexPart += hexByte(bytes[offset + i]) + ' ';
  }
  return hexPart.trimEnd();
}

/**
 * 生成多行十六进制文本。
 * `maxBytes` 之外的内容不渲染，由调用方用提示条说明「仅显示前 N 字节」。
 */
export function hexDump(bytes: Uint8Array, maxBytes: number): string {
  const limit: number = Math.min(bytes.length, maxBytes > 0 ? maxBytes : bytes.length);
  const lines: string[] = [];
  let offset: number = 0;
  while (offset < limit) {
    const count: number = Math.min(BYTES_PER_LINE, limit - offset);
    lines.push(hexLine(bytes, offset, count));
    offset += BYTES_PER_LINE;
  }
  if (limit < bytes.length) {
    lines.push('… 已省略 ' + (bytes.length - limit).toString() + ' 字节');
  }
  return lines.join('\n');
}

/**
 * 二进制视图：每字节 8 位，高位在前，按 8 字节断行。
 * 位序与单元格浮层的 `binaryRichLines` 保持一致，避免两处看到相反的字节序。
 */
export function binaryDump(bytes: Uint8Array, maxBytes: number): string {
  const limit: number = Math.min(bytes.length, maxBytes > 0 ? maxBytes : bytes.length);
  const lines: string[] = [];
  let offset: number = 0;
  while (offset < limit) {
    const count: number = Math.min(8, limit - offset);
    const parts: string[] = [];
    for (let i: number = 0; i < count; i++) {
      const value: number = bytes[offset + i];
      let bits: string = '';
      for (let bit: number = 7; bit >= 0; bit--) {
        bits += ((value >> bit) & 1).toString();
      }
      parts.push(bits);
    }
    lines.push(parts.join(' '));
    offset += 8;
  }
  if (limit < bytes.length) {
    lines.push('… 已省略 ' + (bytes.length - limit).toString() + ' 字节');
  }
  return lines.join('\n');
}

/** 紧凑十六进制，用于提示条里展示前几字节（如 `1f 8b 08 00`）。 */
export function hexPreview(bytes: Uint8Array, count: number): string {
  const limit: number = Math.min(bytes.length, count);
  const parts: string[] = [];
  for (let i: number = 0; i < limit; i++) {
    parts.push(hexByte(bytes[i]));
  }
  return parts.join(' ');
}

/**
 * 可打印字符视图：二进制展示偏好的另一档。
 * 按 16 字节断行，非可打印字节写 `.`，不尝试 UTF-8 解码——截断在多字节字符
 * 中间时解码器会给出替换符，反而看不出原始字节边界。
 */
export function printableDump(bytes: Uint8Array, maxBytes: number): string {
  const limit: number = Math.min(bytes.length, maxBytes > 0 ? maxBytes : bytes.length);
  const lines: string[] = [];
  let offset: number = 0;
  while (offset < limit) {
    const count: number = Math.min(BYTES_PER_LINE, limit - offset);
    let text: string = '';
    for (let i: number = 0; i < count; i++) {
      const value: number = bytes[offset + i];
      text += (value >= 32 && value < 127) || value === 9 || value === 10 || value === 13
        ? String.fromCharCode(value) : '.';
    }
    lines.push(text);
    offset += BYTES_PER_LINE;
  }
  if (limit < bytes.length) {
    lines.push('… 已省略 ' + (bytes.length - limit).toString() + ' 字节');
  }
  return lines.join('\n');
}

/** 可打印比例：用于判断「这堆字节是不是文本」。 */
export function printableRatio(bytes: Uint8Array): number {
  if (bytes.length === 0) {
    return 0;
  }
  let printable: number = 0;
  for (let i: number = 0; i < bytes.length; i++) {
    const value: number = bytes[i];
    if ((value >= 32 && value < 127) || value === 9 || value === 10 || value === 13 || value >= 0xC0) {
      printable += 1;
    }
  }
  return printable / bytes.length;
}
