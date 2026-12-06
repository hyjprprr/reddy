/**
 * UTF-8 编解码。
 *
 * 协议层不依赖 @ohos.util 的 TextEncoder/Decoder，原因有二：
 * 1) 纯函数便于在本地单测中直接覆盖边界（非法序列、代理对、四字节字符）；
 * 2) 避免在单元测试环境中引入系统能力桩。
 *
 * 非法字节序列按 WHATWG 规范替换为 U+FFFD，不抛异常——协议解析不应因一个坏字节整体失败。
 */

const REPLACEMENT: number = 0xFFFD;

/**
 * 将字符串编码为 UTF-8 字节。
 * 孤立代理项按 U+FFFD 处理，与浏览器 TextEncoder 行为一致。
 */
export function utf8Encode(input: string): Uint8Array {
  const out: number[] = [];
  let i: number = 0;
  while (i < input.length) {
    let cp: number = input.charCodeAt(i);
    if (cp >= 0xD800 && cp <= 0xDBFF) {
      if (i + 1 < input.length) {
        const low: number = input.charCodeAt(i + 1);
        if (low >= 0xDC00 && low <= 0xDFFF) {
          cp = 0x10000 + ((cp - 0xD800) << 10) + (low - 0xDC00);
          i += 1;
        } else {
          cp = REPLACEMENT;
        }
      } else {
        cp = REPLACEMENT;
      }
    } else if (cp >= 0xDC00 && cp <= 0xDFFF) {
      cp = REPLACEMENT;
    }
    pushCodePoint(out, cp);
    i += 1;
  }
  return new Uint8Array(out);
}

/**
 * 将 UTF-8 字节解码为字符串。非法序列产出 U+FFFD。
 */
export function utf8Decode(bytes: Uint8Array): string {
  const parts: string[] = [];
  let i: number = 0;
  while (i < bytes.length) {
    const b0: number = bytes[i];
    if (b0 < 0x80) {
      parts.push(String.fromCharCode(b0));
      i += 1;
      continue;
    }
    let need: number = 0;
    let cp: number = 0;
    let min: number = 0;
    if (b0 >= 0xC2 && b0 <= 0xDF) {
      need = 1; cp = b0 & 0x1F; min = 0x80;
    } else if (b0 >= 0xE0 && b0 <= 0xEF) {
      need = 2; cp = b0 & 0x0F; min = 0x800;
    } else if (b0 >= 0xF0 && b0 <= 0xF4) {
      need = 3; cp = b0 & 0x07; min = 0x10000;
    } else {
      parts.push(String.fromCharCode(REPLACEMENT));
      i += 1;
      continue;
    }
    if (i + need >= bytes.length) {
      // 截断序列：剩余字节不足以构成完整码点
      parts.push(String.fromCharCode(REPLACEMENT));
      i += 1;
      continue;
    }
    let ok: boolean = true;
    for (let k: number = 1; k <= need; k++) {
      const b: number = bytes[i + k];
      if ((b & 0xC0) !== 0x80) {
        ok = false;
        break;
      }
      cp = (cp << 6) | (b & 0x3F);
    }
    if (!ok || cp < min || cp > 0x10FFFF || (cp >= 0xD800 && cp <= 0xDFFF)) {
      parts.push(String.fromCharCode(REPLACEMENT));
      i += 1;
      continue;
    }
    if (cp <= 0xFFFF) {
      parts.push(String.fromCharCode(cp));
    } else {
      const v: number = cp - 0x10000;
      parts.push(String.fromCharCode(0xD800 + (v >> 10), 0xDC00 + (v & 0x3FF)));
    }
    i += need + 1;
  }
  return parts.join('');
}

function pushCodePoint(out: number[], cp: number): void {
  if (cp < 0x80) {
    out.push(cp);
  } else if (cp < 0x800) {
    out.push(0xC0 | (cp >> 6));
    out.push(0x80 | (cp & 0x3F));
  } else if (cp < 0x10000) {
    out.push(0xE0 | (cp >> 12));
    out.push(0x80 | ((cp >> 6) & 0x3F));
    out.push(0x80 | (cp & 0x3F));
  } else {
    out.push(0xF0 | (cp >> 18));
    out.push(0x80 | ((cp >> 12) & 0x3F));
    out.push(0x80 | ((cp >> 6) & 0x3F));
    out.push(0x80 | (cp & 0x3F));
  }
}

/**
 * 统计字符串的 UTF-8 字节数，不分配中间数组。
 */
export function utf8Length(input: string): number {
  let n: number = 0;
  for (let i: number = 0; i < input.length; i++) {
    const c: number = input.charCodeAt(i);
    if (c < 0x80) {
      n += 1;
    } else if (c < 0x800) {
      n += 2;
    } else if (c >= 0xD800 && c <= 0xDBFF) {
      n += 4;
      i += 1;
    } else {
      n += 3;
    }
  }
  return n;
}
