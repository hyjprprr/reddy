import {
  RespValue, RespSimple, RespErrorReply, RespInteger, RespBulk, RespNull, RespArray,
  RespMap, RespMapEntry, RespSet, RespDouble, RespBoolean, RespBigNumber, RespVerbatim,
  RespPush, RespAttribute
} from './RespValue.ts';

/**
 * 将 RESP 值序列化为单行可读文本。
 *
 * 仅用于诊断日志与单元测试断言，不用于协议编码。
 * 格式约定：`+简单串`、`-错误`、`:整数`、`$5:hello`、`_`（空值）、`*2[..]`、`%1{k=>v}`、`~1[..]`、`>1[..]`。
 */
export function debugValue(value: RespValue): string {
  if (value instanceof RespSimple) {
    return '+' + value.text;
  }
  if (value instanceof RespErrorReply) {
    return '-' + value.message;
  }
  if (value instanceof RespInteger) {
    return ':' + value.raw;
  }
  if (value instanceof RespBulk) {
    return '$' + value.byteLength().toString() + ':' + escapeBytes(value.bytes);
  }
  if (value instanceof RespNull) {
    return '_';
  }
  if (value instanceof RespArray) {
    return '*' + value.size().toString() + '[' + debugList(value.items) + ']';
  }
  if (value instanceof RespPush) {
    return '>' + value.size().toString() + '[' + debugList(value.items) + ']';
  }
  if (value instanceof RespSet) {
    return '~' + value.items.length.toString() + '[' + debugList(value.items) + ']';
  }
  if (value instanceof RespMap) {
    return '%' + value.size().toString() + '{' + debugEntries(value.entries) + '}';
  }
  if (value instanceof RespDouble) {
    return ',' + value.raw;
  }
  if (value instanceof RespBoolean) {
    return value.value ? '#t' : '#f';
  }
  if (value instanceof RespBigNumber) {
    return '(' + value.digits;
  }
  if (value instanceof RespVerbatim) {
    return '=' + value.format + ':' + value.text;
  }
  if (value instanceof RespAttribute) {
    return '|{' + debugEntries(value.attrs.entries) + '}=>' + debugValue(value.value);
  }
  return '?' + value.kind;
}

function debugList(items: RespValue[]): string {
  const parts: string[] = [];
  for (let i: number = 0; i < items.length; i++) {
    parts.push(debugValue(items[i]));
  }
  return parts.join(',');
}

function debugEntries(entries: RespMapEntry[]): string {
  const parts: string[] = [];
  for (let i: number = 0; i < entries.length; i++) {
    parts.push(debugValue(entries[i].key) + '=>' + debugValue(entries[i].value));
  }
  return parts.join(',');
}

/**
 * 字节转义：可打印 ASCII 原样输出，其余写成 `\xNN`，反斜杠转义为 `\\`。
 * 这样测试失败时能一眼看出二进制内容差异，而不是看到一串替换字符。
 */
export function escapeBytes(bytes: Uint8Array): string {
  const parts: string[] = [];
  for (let i: number = 0; i < bytes.length; i++) {
    const b: number = bytes[i];
    if (b === 0x5C) {
      parts.push('\\\\');
    } else if (b >= 0x20 && b <= 0x7E) {
      parts.push(String.fromCharCode(b));
    } else {
      const hex: string = b.toString(16).toUpperCase();
      parts.push('\\x' + (hex.length < 2 ? '0' + hex : hex));
    }
  }
  return parts.join('');
}
