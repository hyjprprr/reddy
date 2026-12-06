import { utf8Encode } from './Utf8.ts';

const CR: number = 0x0D;
const LF: number = 0x0A;
const BYTE_STAR: number = 0x2A;
const BYTE_DOLLAR: number = 0x24;

/**
 * 命令参数。字符串按 UTF-8 编码，Uint8Array 原样发送（二进制安全）。
 */
export type RespArg = string | Uint8Array;

/**
 * 将命令编码为 RESP 数组（客户端统一使用数组形式，不使用 inline 命令）。
 *
 * 例：`['SET', 'k', 'a b']` → `*3\r\n$3\r\nSET\r\n$1\r\nk\r\n$3\r\na b\r\n`
 *
 * 参数中的空格与引号无需转义——长度前缀协议本身就能表达任意字节，
 * 这正是不能用「按空格切分拼接字符串」的原因。
 */
export function encodeCommand(args: string[]): Uint8Array {
  const parts: RespArg[] = [];
  for (let i: number = 0; i < args.length; i++) {
    parts.push(args[i]);
  }
  return encodeArgs(parts);
}

/** 同上，但允许混入原始字节参数（如 `SET key <binary>`）。 */
export function encodeCommandBinary(args: RespArg[]): Uint8Array {
  return encodeArgs(args);
}

function encodeArgs(args: RespArg[]): Uint8Array {
  const out: number[] = [];
  out.push(BYTE_STAR);
  appendAscii(out, args.length.toString());
  out.push(CR, LF);

  for (let i: number = 0; i < args.length; i++) {
    const arg: RespArg = args[i];
    let bytes: Uint8Array;
    if (typeof arg === 'string') {
      bytes = utf8Encode(arg);
    } else {
      bytes = arg;
    }
    out.push(BYTE_DOLLAR);
    appendAscii(out, bytes.length.toString());
    out.push(CR, LF);
    for (let k: number = 0; k < bytes.length; k++) {
      out.push(bytes[k]);
    }
    out.push(CR, LF);
  }
  return new Uint8Array(out);
}

function appendAscii(out: number[], text: string): void {
  for (let i: number = 0; i < text.length; i++) {
    out.push(text.charCodeAt(i));
  }
}
