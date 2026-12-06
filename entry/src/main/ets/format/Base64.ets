/**
 * Base64 编解码（标准字母表与 URL 安全字母表）。
 *
 * 不用 `@ohos.util.Base64Helper`：探测要在 Node 单测里跑同一条代码路径，
 * 而且判定「这段文本是不是 base64」需要对字符集与长度的严格校验——
 * 系统的解码器遇到非法输入的行为因版本而异，不适合拿来当判定依据。
 */

const ALPHABET: string = 'ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/';

export class Base64Result {
  ok: boolean = false;
  bytes: Uint8Array = new Uint8Array(0);
  error: string = '';
}

function valueOf(ch: string, urlSafe: boolean): number {
  if (ch >= 'A' && ch <= 'Z') {
    return ch.charCodeAt(0) - 65;
  }
  if (ch >= 'a' && ch <= 'z') {
    return ch.charCodeAt(0) - 97 + 26;
  }
  if (ch >= '0' && ch <= '9') {
    return ch.charCodeAt(0) - 48 + 52;
  }
  if (ch === '+') {
    return 62;
  }
  if (ch === '/') {
    return 63;
  }
  if (urlSafe && ch === '-') {
    return 62;
  }
  if (urlSafe && ch === '_') {
    return 63;
  }
  return -1;
}

/** 去掉换行与空白：PEM、邮件头里的 base64 常常按 64 列折行。 */
export function stripBase64Space(text: string): string {
  let out: string = '';
  for (let i: number = 0; i < text.length; i++) {
    const ch: string = text.charAt(i);
    if (ch === ' ' || ch === '\t' || ch === '\n' || ch === '\r') {
      continue;
    }
    out += ch;
  }
  return out;
}

/** 字符集与长度是否构成合法 base64（不判断解码后的内容是否有意义）。 */
export function isBase64Text(text: string, urlSafe: boolean): boolean {
  const body: string = stripBase64Space(text);
  if (body.length < 8) {
    return false;
  }
  let end: number = body.length;
  let padding: number = 0;
  while (end > 0 && body.charAt(end - 1) === '=') {
    padding += 1;
    end -= 1;
    if (padding > 2) {
      return false;
    }
  }
  // 填充可以省略（`aGVsbG8` 就是合法的），因此只校验字符集与「残余 1 字符」这种硬错误
  for (let i: number = 0; i < end; i++) {
    if (valueOf(body.charAt(i), urlSafe) < 0) {
      return false;
    }
  }
  // 只剩 1 个有效字符时无法构成一个字节
  if ((end + padding) % 4 === 1) {
    return false;
  }
  return true;
}

function decodeBody(body: string, urlSafe: boolean): Base64Result {
  const result: Base64Result = new Base64Result();
  let end: number = body.length;
  while (end > 0 && body.charAt(end - 1) === '=') {
    end -= 1;
  }
  const out: number[] = [];
  let i: number = 0;
  while (i + 4 <= end) {
    const c0: number = valueOf(body.charAt(i), urlSafe);
    const c1: number = valueOf(body.charAt(i + 1), urlSafe);
    const c2: number = valueOf(body.charAt(i + 2), urlSafe);
    const c3: number = valueOf(body.charAt(i + 3), urlSafe);
    if (c0 < 0 || c1 < 0 || c2 < 0 || c3 < 0) {
      result.error = '包含 base64 字母表之外的字符';
      return result;
    }
    const packed: number = (c0 << 18) | (c1 << 12) | (c2 << 6) | c3;
    out.push((packed >> 16) & 0xff);
    out.push((packed >> 8) & 0xff);
    out.push(packed & 0xff);
    i += 4;
  }
  const rest: number = end - i;
  if (rest === 2) {
    const c0: number = valueOf(body.charAt(i), urlSafe);
    const c1: number = valueOf(body.charAt(i + 1), urlSafe);
    if (c0 < 0 || c1 < 0) {
      result.error = '尾部字符非法';
      return result;
    }
    out.push(((c0 << 2) | (c1 >> 4)) & 0xff);
  } else if (rest === 3) {
    const c0: number = valueOf(body.charAt(i), urlSafe);
    const c1: number = valueOf(body.charAt(i + 1), urlSafe);
    const c2: number = valueOf(body.charAt(i + 2), urlSafe);
    if (c0 < 0 || c1 < 0 || c2 < 0) {
      result.error = '尾部字符非法';
      return result;
    }
    out.push(((c0 << 2) | (c1 >> 4)) & 0xff);
    out.push(((c1 << 4) | (c2 >> 2)) & 0xff);
  } else if (rest === 1) {
    result.error = '长度不合法';
    return result;
  }
  result.bytes = new Uint8Array(out);
  result.ok = true;
  return result;
}

/** 标准 alphabet + `+` `/`。 */
export function base64Decode(text: string): Base64Result {
  const body: string = stripBase64Space(text);
  if (!isBase64Text(body, false)) {
    const result: Base64Result = new Base64Result();
    result.error = '不是合法的 base64 文本';
    return result;
  }
  return decodeBody(body, false);
}

/** URL 安全 alphabet + `-` `_`，JWT 用的就是这种（且不带填充）。 */
export function base64UrlDecode(text: string): Base64Result {
  const body: string = stripBase64Space(text);
  if (!isBase64Text(body, true)) {
    const result: Base64Result = new Base64Result();
    result.error = '不是合法的 base64url 文本';
    return result;
  }
  return decodeBody(body, true);
}

/** 编码：没有填充需求时省略 `=`，便于在提示里展示紧凑形式。 */
export function base64Encode(bytes: Uint8Array, padding: boolean): string {
  let out: string = '';
  let i: number = 0;
  while (i + 3 <= bytes.length) {
    const packed: number = (bytes[i] << 16) | (bytes[i + 1] << 8) | bytes[i + 2];
    out += ALPHABET.charAt((packed >> 18) & 0x3f);
    out += ALPHABET.charAt((packed >> 12) & 0x3f);
    out += ALPHABET.charAt((packed >> 6) & 0x3f);
    out += ALPHABET.charAt(packed & 0x3f);
    i += 3;
  }
  const rest: number = bytes.length - i;
  if (rest === 1) {
    const packed: number = bytes[i] << 16;
    out += ALPHABET.charAt((packed >> 18) & 0x3f);
    out += ALPHABET.charAt((packed >> 12) & 0x3f);
    if (padding) {
      out += '==';
    }
  } else if (rest === 2) {
    const packed: number = (bytes[i] << 16) | (bytes[i + 1] << 8);
    out += ALPHABET.charAt((packed >> 18) & 0x3f);
    out += ALPHABET.charAt((packed >> 12) & 0x3f);
    out += ALPHABET.charAt((packed >> 6) & 0x3f);
    if (padding) {
      out += '=';
    }
  }
  return out;
}
