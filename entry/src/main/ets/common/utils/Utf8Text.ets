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

/**
 * 字节序列中是否存在明确的非法 UTF-8 序列。
 *
 * 用途是给「这串字节能不能当文本看」提供硬证据：控制字节之外的另一类情况是
 * 高位字节本身不合法，例如 SETBIT 写出的 0xDB 0x6D——0xDB 是双字节起始符，
 * 但 0x6D 不是续字节。utf8Decode 会把它替换成 U+FFFD，界面因此显示乱码。
 *
 * 与 utf8Decode 的 WHATWG 容错不同，这里只回答「是否可能是合法 UTF-8」，
 * 因此对越界编码（overlong）、代理区、超出 U+10FFFF 一律判非法。
 * 唯一的例外是**末尾截断**：采样只取前 16 字节，可能恰好切在多字节字符中间，
 * 这种不算非法证据，否则中文键会被误判成位图。
 */
export function hasInvalidUtf8(bytes: Uint8Array): boolean {
  let i: number = 0;
  while (i < bytes.length) {
    const b0: number = bytes[i];
    if (b0 < 0x80) {
      i += 1;
      continue;
    }
    let need: number = 0;
    let lower: number = 0x80;
    let upper: number = 0xBF;
    if (b0 >= 0xC2 && b0 <= 0xDF) {
      need = 1;
    } else if (b0 >= 0xE0 && b0 <= 0xEF) {
      need = 2;
      if (b0 === 0xE0) {
        lower = 0xA0; // 避免 overlong
      } else if (b0 === 0xED) {
        upper = 0x9F; // 排除 UTF-16 代理区
      }
    } else if (b0 >= 0xF0 && b0 <= 0xF4) {
      need = 3;
      if (b0 === 0xF0) {
        lower = 0x90; // 避免 overlong
      } else if (b0 === 0xF4) {
        upper = 0x8F; // 不超过 U+10FFFF
      }
    } else {
      // 0x80-0xC1 是孤立续字节或 overlong 起始；0xF5-0xFF 越界
      return true;
    }
    for (let k: number = 1; k <= need; k++) {
      if (i + k >= bytes.length) {
        return false; // 末尾截断，交给采样策略，不算证据
      }
      const b: number = bytes[i + k];
      const min: number = k === 1 ? lower : 0x80;
      const max: number = k === 1 ? upper : 0xBF;
      if (b < min || b > max) {
        return true;
      }
    }
    i += need + 1;
  }
  return false;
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
