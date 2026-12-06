/**
 * 低层特征识别：魔数、字符集、轻量格式（JWT / URL / 时间戳 / XML 结构）。
 *
 * 每个函数都只回答「这段字节像不像 X」，不负责排序或置信度——那是 `Probe` 的事。
 * 拆开的原因是这些判定要能单独测：一个魔数写错，会让整类内容在界面上消失。
 */

import { base64UrlDecode, Base64Result } from './Base64';
import { parseJson, JsonParseResult } from './JsonTree';

export const M_GZIP: string = 'gzip';
export const M_ZLIB: string = 'zlib';
export const M_PNG: string = 'png';
export const M_JPEG: string = 'jpeg';
export const M_PDF: string = 'pdf';

export function startsWithBytes(bytes: Uint8Array, prefix: number[]): boolean {
  if (bytes.length < prefix.length) {
    return false;
  }
  for (let i: number = 0; i < prefix.length; i++) {
    if (bytes[i] !== prefix[i]) {
      return false;
    }
  }
  return true;
}

export function startsWithAscii(bytes: Uint8Array, text: string): boolean {
  if (bytes.length < text.length) {
    return false;
  }
  for (let i: number = 0; i < text.length; i++) {
    if (bytes[i] !== text.charCodeAt(i)) {
      return false;
    }
  }
  return true;
}

const ZLIB_SECOND_BYTES: number[] = [0x01, 0x5e, 0x9c, 0xda];

/** 魔数识别。返回空串表示没有命中任何已知二进制格式。 */
export function magicId(bytes: Uint8Array): string {
  if (bytes.length >= 2 && bytes[0] === 0x1f && bytes[1] === 0x8b) {
    return M_GZIP;
  }
  if (bytes.length >= 2 && bytes[0] === 0x78 && ZLIB_SECOND_BYTES.indexOf(bytes[1]) >= 0 &&
    ((bytes[0] << 8) | bytes[1]) % 31 === 0) {
    return M_ZLIB;
  }
  if (startsWithBytes(bytes, [0x89, 0x50, 0x4e, 0x47, 0x0d, 0x0a, 0x1a, 0x0a])) {
    return M_PNG;
  }
  if (startsWithBytes(bytes, [0xff, 0xd8, 0xff])) {
    return M_JPEG;
  }
  if (startsWithAscii(bytes, '%PDF-')) {
    return M_PDF;
  }
  return '';
}

export function magicLabel(id: string): string {
  if (id === M_GZIP) {
    return 'gzip 压缩数据';
  }
  if (id === M_ZLIB) {
    return 'zlib 压缩数据';
  }
  if (id === M_PNG) {
    return 'PNG 图片';
  }
  if (id === M_JPEG) {
    return 'JPEG 图片';
  }
  if (id === M_PDF) {
    return 'PDF 文档';
  }
  return '二进制';
}

/** ISO 8601 风格的时间文本，保留秒即可：毫秒在排查缓存时没有意义。 */
function pad2(value: number): string {
  return value < 10 ? '0' + value.toString() : value.toString();
}

function formatDate(epochMs: number): string {
  const date: Date = new Date(epochMs);
  if (isNaN(date.getTime())) {
    return '';
  }
  return date.getUTCFullYear().toString() + '-' + pad2(date.getUTCMonth() + 1) + '-' +
    pad2(date.getUTCDate()) + ' ' + pad2(date.getUTCHours()) + ':' +
    pad2(date.getUTCMinutes()) + ':' + pad2(date.getUTCSeconds()) + ' UTC';
}

/**
 * 时间戳识别：只认 10 位（秒）与 13 位（毫秒）纯数字，且落在 2000–2100 年之间。
 * 这个区间是有意的窄：`1234567890` 是 2009 年，而 `100` 这种值更可能是计数器，
 * 把它显示成 1970 年只会误导。
 */
export function timestampNote(text: string): string {
  const trimmed: string = text.trim();
  let digits: number = 0;
  for (let i: number = 0; i < trimmed.length; i++) {
    const ch: string = trimmed.charAt(i);
    if (ch < '0' || ch > '9') {
      return '';
    }
    digits += 1;
  }
  if (digits !== 10 && digits !== 13) {
    return '';
  }
  const raw: number = Number(trimmed);
  if (!Number.isFinite(raw)) {
    return '';
  }
  const epochMs: number = digits === 10 ? raw * 1000 : raw;
  if (epochMs < 946684800000 || epochMs > 4102444800000) {
    return '';
  }
  const formatted: string = formatDate(epochMs);
  return formatted.length === 0 ? '' : formatted + '（' + (digits === 10 ? '秒' : '毫秒') + '级时间戳）';
}

export function isUrl(text: string): boolean {
  const trimmed: string = text.trim();
  if (trimmed.length === 0 || trimmed.length > 2048) {
    return false;
  }
  const schemes: string[] = ['http://', 'https://', 'redis://', 'rediss://', 'ftp://', 'ws://', 'wss://'];
  for (let i: number = 0; i < schemes.length; i++) {
    if (trimmed.startsWith(schemes[i])) {
      for (let k: number = schemes[i].length; k < trimmed.length; k++) {
        const ch: string = trimmed.charAt(k);
        if (ch === ' ' || ch === '\n' || ch === '\t' || ch === '\r') {
          return false;
        }
      }
      return trimmed.length > schemes[i].length;
    }
  }
  return false;
}

export class JwtParts {
  valid: boolean = false;
  header: string = '';
  payload: string = '';
  note: string = '';
}

/**
 * JWT 识别：三段 base64url，头段必须解出带 `alg` 的 JSON 对象。
 * 只按「三个点」判断会把 `a.b.c` 这种普通字符串也算进来，必须解开头段才有证据。
 */
export function inspectJwt(text: string): JwtParts {
  const parts: JwtParts = new JwtParts();
  const trimmed: string = text.trim();
  const segments: string[] = trimmed.split('.');
  if (segments.length !== 3) {
    return parts;
  }
  for (let i: number = 0; i < 3; i++) {
    if (segments[i].length === 0) {
      return parts;
    }
  }
  const head: string = decodeBase64UrlText(segments[0]);
  if (head.length === 0) {
    return parts;
  }
  const headJson: JsonParseResult = parseJson(head);
  if (!headJson.ok || headJson.top !== 'object') {
    return parts;
  }
  let hasAlg: boolean = false;
  for (let i: number = 0; i < headJson.node.keys.length; i++) {
    if (headJson.node.keys[i] === 'alg') {
      hasAlg = true;
    }
  }
  if (!hasAlg) {
    return parts;
  }
  parts.valid = true;
  parts.header = head;
  parts.payload = decodeBase64UrlText(segments[1]);
  parts.note = '头段与载荷可解码，签名为 ' + segments[2].length.toString() + ' 字符（未校验）';
  return parts;
}

function decodeBase64UrlText(segment: string): string {
  const decoded: Base64Result = base64UrlDecode(segment);
  if (!decoded.ok) {
    return '';
  }
  // 用 UTF-8 解码：JWT 里的中文声明必须原样显示
  return utf8Text(decoded.bytes);
}

/**
 * 局部 UTF-8 解码，只用于 JWT 段与探测提示。
 * 与协议层的 `utf8Decode` 同源逻辑，但保持本层零依赖，便于单测直接加载。
 */
function utf8Text(bytes: Uint8Array): string {
  let out: string = '';
  let i: number = 0;
  while (i < bytes.length) {
    const b0: number = bytes[i];
    if (b0 < 0x80) {
      out += String.fromCharCode(b0);
      i += 1;
      continue;
    }
    let need: number = 0;
    let cp: number = 0;
    if (b0 >= 0xc2 && b0 <= 0xdf) {
      need = 1;
      cp = b0 & 0x1f;
    } else if (b0 >= 0xe0 && b0 <= 0xef) {
      need = 2;
      cp = b0 & 0x0f;
    } else if (b0 >= 0xf0 && b0 <= 0xf4) {
      need = 3;
      cp = b0 & 0x07;
    } else {
      out += '\uFFFD';
      i += 1;
      continue;
    }
    if (i + need >= bytes.length) {
      out += '\uFFFD';
      i += 1;
      continue;
    }
    let ok: boolean = true;
    for (let k: number = 1; k <= need; k++) {
      const b: number = bytes[i + k];
      if ((b & 0xc0) !== 0x80) {
        ok = false;
        break;
      }
      cp = (cp << 6) | (b & 0x3f);
    }
    if (!ok || cp > 0x10ffff) {
      out += '\uFFFD';
      i += 1;
      continue;
    }
    if (cp <= 0xffff) {
      out += String.fromCharCode(cp);
    } else {
      const value: number = cp - 0x10000;
      out += String.fromCharCode(0xd800 + (value >> 10), 0xdc00 + (value & 0x3ff));
    }
    i += need + 1;
  }
  return out;
}

export class XmlCheck {
  ok: boolean = false;
  /** 结构完整时的置信度；`<?xml` 声明再加一点。 */
  confidence: number = 0;
  error: string = '';
  root: string = '';
  elements: number = 0;
}

/**
 * XML 结构检查。
 *
 * 不做完整的 XML 解析（DTD、实体、命名空间都不在探测范围内），
 * 只验证「标签成对、只有一个根、注释与 CDATA 不干扰」——这足以区分
 * 真正的 XML 与「恰好以 `<` 开头的文本」，后者在日志里非常常见。
 */
export function checkXml(text: string): XmlCheck {
  const check: XmlCheck = new XmlCheck();
  const trimmed: string = text.trim();
  if (trimmed.length === 0 || trimmed.charAt(0) !== '<') {
    return check;
  }
  let pos: number = 0;
  const stack: string[] = [];
  let roots: number = 0;
  let elements: number = 0;
  let sawDeclaration: boolean = false;

  while (pos < trimmed.length) {
    const ch: string = trimmed.charAt(pos);
    if (ch !== '<') {
      // 文本内容：跳过，直到下一个标签。顶层出现非空白文本即不是良构 XML。
      let next: number = trimmed.indexOf('<', pos);
      if (next < 0) {
        next = trimmed.length;
      }
      const textPart: string = trimmed.substring(pos, next);
      if (stack.length === 0 && textPart.trim().length > 0) {
        check.error = '根元素之外存在文本内容';
        return check;
      }
      pos = next;
      continue;
    }
    if (trimmed.startsWith('<!--', pos)) {
      const end: number = trimmed.indexOf('-->', pos + 4);
      if (end < 0) {
        check.error = '注释未闭合';
        return check;
      }
      pos = end + 3;
      continue;
    }
    if (trimmed.startsWith('<![CDATA[', pos)) {
      const end: number = trimmed.indexOf(']]>', pos + 9);
      if (end < 0) {
        check.error = 'CDATA 未闭合';
        return check;
      }
      pos = end + 3;
      continue;
    }
    if (trimmed.startsWith('<!DOCTYPE', pos) || trimmed.startsWith('<!doctype', pos)) {
      const end: number = trimmed.indexOf('>', pos);
      if (end < 0) {
        check.error = 'DOCTYPE 未闭合';
        return check;
      }
      pos = end + 1;
      continue;
    }
    if (trimmed.startsWith('<?', pos)) {
      const end: number = trimmed.indexOf('?>', pos + 2);
      if (end < 0) {
        check.error = '处理指令未闭合';
        return check;
      }
      if (pos === 0) {
        sawDeclaration = trimmed.startsWith('<?xml', 0);
      }
      pos = end + 2;
      continue;
    }
    if (trimmed.startsWith('</', pos)) {
      const end: number = trimmed.indexOf('>', pos + 2);
      if (end < 0) {
        check.error = '结束标签未闭合';
        return check;
      }
      const name: string = trimmed.substring(pos + 2, end).trim();
      if (stack.length === 0 || stack[stack.length - 1] !== name) {
        check.error = '结束标签 </' + name + '> 与开始标签不匹配';
        return check;
      }
      stack.pop();
      pos = end + 1;
      continue;
    }
    const end: number = trimmed.indexOf('>', pos + 1);
    if (end < 0) {
      check.error = '开始标签未闭合';
      return check;
    }
    let body: string = trimmed.substring(pos + 1, end);
    const selfClosing: boolean = body.endsWith('/');
    if (selfClosing) {
      body = body.substring(0, body.length - 1);
    }
    const nameEnd: number = nameEndOf(body);
    const name: string = body.substring(0, nameEnd);
    if (name.length === 0) {
      check.error = '标签名为空';
      return check;
    }
    elements += 1;
    if (stack.length === 0) {
      roots += 1;
      if (check.root.length === 0) {
        check.root = name;
      }
    }
    if (!selfClosing) {
      stack.push(name);
    }
    pos = end + 1;
  }
  if (stack.length > 0) {
    check.error = '标签 <' + stack[stack.length - 1] + '> 未闭合';
    return check;
  }
  if (roots !== 1) {
    check.error = roots === 0 ? '没有根元素' : '存在多个根元素';
    return check;
  }
  check.ok = true;
  check.elements = elements;
  check.confidence = sawDeclaration ? 0.97 : 0.85;
  return check;
}

function nameEndOf(body: string): number {
  let i: number = 0;
  while (i < body.length) {
    const ch: string = body.charAt(i);
    if (ch === ' ' || ch === '\t' || ch === '\n' || ch === '\r' || ch === '/') {
      return i;
    }
    i += 1;
  }
  return body.length;
}
