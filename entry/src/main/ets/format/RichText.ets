/**
 * 富文本行模型：给值查看浮层提供带行号、语义高亮与折叠信息的行。
 *
 * 这里只做纯函数，不碰 UI 状态，也不发命令。JSON 行由现有的严格解析树生成，
 * 十六进制 / ASCII / 二进制 / Unicode 行直接读当前层的字节。之所以不把整段文本
 * 丢给一个 Web 组件去高亮：值可能来自不受信任的 Redis 键，HTML 注入和额外
 * 运行时都划不来；分段 + Span 渲染既安全又能跟上 ArkUI 的深浅色。
 */

import { RichLine, RichSegment } from './FormatTypes';
import {
  JsonNode, J_OBJECT, J_ARRAY, J_STRING, J_NUMBER, J_BOOLEAN, J_NULL
} from './JsonTree';
import { codecAscii, codecHex, codecUtf8 } from './Codec';

export const R_KEY: string = 'key';
export const R_STRING: string = 'string';
export const R_NUMBER: string = 'number';
export const R_BOOL: string = 'bool';
export const R_NULL: string = 'null';
export const R_PUNCT: string = 'punct';
export const R_INDEX: string = 'index';
export const R_COMMENT: string = 'comment';
export const R_BRACE: string = 'brace';
export const R_TEXT: string = 'text';

function seg(text: string, role: string): RichSegment {
  return new RichSegment(text, role);
}

function indent(depth: number): RichSegment {
  let spaces: string = '';
  for (let i: number = 0; i < depth * 2; i++) {
    spaces += ' ';
  }
  return seg(spaces, R_PUNCT);
}

function hexByte(value: number): string {
  return codecHex(new Uint8Array([value]));
}

function numberLines(lines: RichLine[], maxLines: number): RichLine[] {
  const kept: RichLine[] = lines.slice(0, Math.max(0, maxLines - 1));
  kept.push(new RichLine(kept.length + 1, 0, '$more', [], false, -1,
    [seg('… 已达到 ' + maxLines.toString() + ' 行上限', R_COMMENT)]));
  return kept;
}

function scalarSegments(node: JsonNode): RichSegment[] {
  if (node.kind === J_STRING) {
    return [seg('"' + node.text.split('\n').join('\\n') + '"', R_STRING)];
  }
  if (node.kind === J_NUMBER) {
    return [seg(node.text, R_NUMBER)];
  }
  if (node.kind === J_BOOLEAN) {
    return [seg(node.text, R_BOOL)];
  }
  return [seg('null', R_NULL)];
}

function scalarRole(node: JsonNode): string {
  if (node.kind === J_STRING) {
    return R_STRING;
  }
  if (node.kind === J_NUMBER) {
    return R_NUMBER;
  }
  if (node.kind === J_BOOLEAN) {
    return R_BOOL;
  }
  return R_NULL;
}

/**
 * JSON 树 → 带行号的富文本行。
 *
 * 容器本身各占一行（`{` / `}`，`[` / `]`），折叠点落在开始行；所有子节点仍然
 * 全部生成，UI 用 `parents` 过滤，这样折叠/展开不用重新解析 JSON。
 */
export function jsonRichLines(root: JsonNode, maxLines: number): RichLine[] {
  const lines: RichLine[] = [];
  let rootClosed: boolean = false;

  const append = (path: string, parents: string[], depth: number,
    collapsible: boolean, foldedCount: number, segments: RichSegment[]): void => {
    if (lines.length >= maxLines - 1) {
      return;
    }
    lines.push(new RichLine(lines.length + 1, depth, path, parents.slice(),
      collapsible, foldedCount, segments));
  };

  const emit = (node: JsonNode, path: string, parents: string[], depth: number,
    label: string, isIndex: boolean, comma: string): void => {
    if (lines.length >= maxLines - 1) {
      return;
    }
    const container: boolean = node.kind === J_OBJECT || node.kind === J_ARRAY;
    const prefix: RichSegment[] = [indent(depth)];
    // 数组下标是渲染器为对齐对象字段补出来的辅助标签，原始 JSON 里并不存在。
    // 只给对象成员显示 "key": ；数组元素直接渲染值，与原始文本逐字对应。
    if (label.length > 0 && !isIndex) {
      prefix.push(seg('"' + label + '"', R_KEY));
      prefix.push(seg(': ', R_PUNCT));
    }
    if (!container) {
      const parts: RichSegment[] = prefix.concat(scalarSegments(node));
      parts.push(seg(comma, R_PUNCT));
      const beforeScalar: number = lines.length;
      append(path, parents, depth, false, -1, parts);
      if (path === '$' && lines.length > beforeScalar) {
        rootClosed = true;
      }
      return;
    }

    const open: string = node.kind === J_OBJECT ? '{' : '[';
    const close: string = node.kind === J_OBJECT ? '}' : ']';
    const count: number = node.size();
    if (count === 0) {
      const parts: RichSegment[] = prefix.concat([
        seg(open, R_BRACE), seg(close + comma, R_BRACE)
      ]);
      const beforeEmpty: number = lines.length;
      append(path, parents, depth, false, -1, parts);
      if (path === '$' && lines.length > beforeEmpty) {
        rootClosed = true;
      }
      return;
    }

    const head: RichSegment[] = prefix.concat([seg(open, R_BRACE)]);
    append(path, parents, depth, true, count, head);

    const childParents: string[] = parents.concat([path]);
    for (let i: number = 0; i < count; i++) {
      const child: JsonNode = node.children[i];
      const childIsObject: boolean = node.kind === J_OBJECT;
      const childLabel: string = childIsObject ? node.keys[i] : '[' + i.toString() + ']';
      const childPath: string = path + '/' + (childIsObject ? childLabel : i.toString());
      emit(child, childPath, childParents, depth + 1, childLabel, !childIsObject,
        i === count - 1 ? '' : ',');
    }
    const beforeClose: number = lines.length;
    append(path, parents, depth, false, -1,
      [indent(depth), seg(close + comma, R_BRACE)]);
    if (path === '$' && lines.length > beforeClose) {
      rootClosed = true;
    }
  };

  emit(root, '$', [], 0, '', false, '');
  return rootClosed ? lines : numberLines(lines, maxLines);
}

/** 普通文本按行编号，超长行截断，避免一行把浮层横向撑爆。 */
export function textRichLines(text: string, maxLines: number): RichLine[] {
  const raw: string[] = text.split('\n');
  const lines: RichLine[] = [];
  const limit: number = Math.min(raw.length, maxLines - 1);
  for (let i: number = 0; i < limit; i++) {
    const line: string = raw[i].length > 4096 ? raw[i].substring(0, 4096) + '…' : raw[i];
    lines.push(new RichLine(i + 1, 0, '$text-' + i.toString(), [], false, -1,
      [seg(line, R_TEXT)]));
  }
  if (raw.length > limit) {
    return numberLines(lines, maxLines);
  }
  return lines;
}

/** Hex 视图：每行 16 字节大写十六进制，行号由 UI 的行号槽提供，不重复显示偏移。 */
export function hexRichLines(bytes: Uint8Array, maxLines: number): RichLine[] {
  const lines: RichLine[] = [];
  const limit: number = Math.min(bytes.length, (maxLines - 1) * 16);
  let offset: number = 0;
  while (offset < limit) {
    const count: number = Math.min(16, limit - offset);
    const parts: RichSegment[] = [];
    for (let i: number = 0; i < count; i++) {
      parts.push(seg(hexByte(bytes[offset + i]), R_NUMBER));
      parts.push(seg(' ', R_PUNCT));
    }
    lines.push(new RichLine(lines.length + 1, 0, '$hex-' + offset.toString(), [], false, -1, parts));
    offset += 16;
  }
  if (offset < bytes.length) {
    return numberLines(lines, maxLines);
  }
  return lines;
}

/**
 * ASCII 视图：按官方 buffer 的 ascii 解码逐字节呈现字符流。
 * 与 Hex 视图的差别在于这里只显示字符——可打印字符原样，控制字符写
 * `\\xNN` 转义（保留字节边界，不把高位字节硬拼成 UTF-8 汉字）。
 * 每行 16 字符，行号由 UI 提供；视图之间按行号对照同一位置。
 */
export function asciiRichLines(bytes: Uint8Array, maxLines: number): RichLine[] {
  const lines: RichLine[] = [];
  const text: string = codecAscii(bytes);
  const limit: number = Math.min(text.length, (maxLines - 1) * 16);
  let offset: number = 0;
  while (offset < limit) {
    const count: number = Math.min(16, limit - offset);
    const parts: RichSegment[] = [];
    for (let i: number = 0; i < count; i++) {
      const value: number = bytes[offset + i];
      const ch: string = text.charAt(offset + i);
      const printable: boolean = value >= 0x20 && value < 0x7f;
      parts.push(seg(printable ? ch + ' ' : '\\x' + hexByte(value) + ' ',
        printable ? R_STRING : R_COMMENT));
    }
    lines.push(new RichLine(lines.length + 1, 0, '$asc-' + offset.toString(), [], false, -1, parts));
    offset += 16;
  }
  if (offset < text.length) {
    return numberLines(lines, maxLines);
  }
  return lines;
}

/** 二进制视图：每字节 8 位，按 8 字节断行。 */
export function binaryRichLines(bytes: Uint8Array, maxLines: number): RichLine[] {
  const lines: RichLine[] = [];
  const limit: number = Math.min(bytes.length, (maxLines - 1) * 8);
  let offset: number = 0;
  while (offset < limit) {
    const count: number = Math.min(8, limit - offset);
    const parts: RichSegment[] = [];
    for (let i: number = 0; i < count; i++) {
      const value: number = bytes[offset + i];
      let bits: string = '';
      for (let bit: number = 7; bit >= 0; bit--) {
        bits += ((value >> bit) & 1).toString();
      }
      parts.push(seg(bits + ' ', R_NUMBER));
    }
    lines.push(new RichLine(lines.length + 1, 0, '$bin-' + offset.toString(), [], false, -1, parts));
    offset += 8;
  }
  if (offset < bytes.length) {
    return numberLines(lines, maxLines);
  }
  return lines;
}

/**
 * Unicode 视图：把文本按 Unicode 码位列出 `U+XXXX 字符`。
 *
 * 文本由调用方用官方 UTF-8 解码器得到；这里用标准的 codePointAt / fromCodePoint
 * 遍历码位（代理对算一个字符，不做字节级猜测）。每行放 4 个码位，避免纯 ASCII
 * 内容一行一个撑出几百行。
 */
export function unicodeRichLines(text: string, maxLines: number): RichLine[] {
  const lines: RichLine[] = [];
  const perLine: number = 4;
  let index: number = 0;
  let code: number = 0;
  while (index < text.length && lines.length < maxLines - 1) {
    const parts: RichSegment[] = [];
    for (let slot: number = 0; slot < perLine && index < text.length; slot++) {
      const point: number = text.codePointAt(index) as number;
      const width: number = point > 0xffff ? 2 : 1;
      let escaped: string = point.toString(16).toUpperCase();
      while (escaped.length < 4) {
        escaped = '0' + escaped;
      }
      const glyph: string = point < 0x20 || (point >= 0x7F && point <= 0x9F)
        ? '␣' : String.fromCodePoint(point);
      parts.push(seg('U+' + escaped, R_NUMBER));
      parts.push(seg(' ' + glyph + '  ', R_STRING));
      index += width;
      code += 1;
    }
    lines.push(new RichLine(lines.length + 1, 0, '$u-' + code.toString(), [], false, -1, parts));
  }
  if (index < text.length) {
    return numberLines(lines, maxLines);
  }
  return lines;
}

/**
 * YAML 标量按值类型分角色：数字、布尔、null 与字符串必须一眼可分。
 * YAML 1.2 里 true/false 大小写不敏感、`~` 也是 null；这里只认最常见的
 * 几种写法，拿不准的一律按字符串处理，宁可少上色也不要把字段名染色。
 */
export function yamlScalarRole(value: string): string {
  const v: string = value.trim();
  if (v.length === 0) {
    return R_TEXT;
  }
  const lower: string = v.toLowerCase();
  if (lower === 'null' || v === '~') {
    return R_NULL;
  }
  if (lower === 'true' || lower === 'false') {
    return R_BOOL;
  }
  if (/^-?(?:\d+\.?\d*|\.\d+)(?:[eE][+-]?\d+)?$/.test(v)) {
    return R_NUMBER;
  }
  return R_STRING;
}

/** 流式集合里的一个片段：可能是 `key: value`，也可能是裸标量。 */
function pushYamlPair(text: string, parts: RichSegment[]): void {
  const colon: number = text.indexOf(':');
  if (colon > 0) {
    parts.push(seg(text.substring(0, colon + 1), R_KEY));
    pushYamlValue(text.substring(colon + 1), parts);
  } else {
    pushYamlValue(text, parts);
  }
}

/** 流式集合里的标量片段：`{a: 1}` / `[1, 2]` 也要逐项着色，别整段糊成字符串色。 */
function flowScalarSegments(value: string): RichSegment[] {
  const parts: RichSegment[] = [];
  let start: number = 0;
  for (let i: number = 0; i < value.length; i++) {
    const ch: string = value.charAt(i);
    if (ch !== ',' && ch !== '{' && ch !== '}' && ch !== '[' && ch !== ']') {
      continue;
    }
    if (i > start) {
      pushYamlPair(value.substring(start, i), parts);
    }
    parts.push(seg(ch, R_PUNCT));
    start = i + 1;
  }
  if (start < value.length) {
    pushYamlPair(value.substring(start), parts);
  }
  return parts;
}

/**
 * 把值部分的原始前导空白拼回第一个着色片段。
 *
 * `pushYamlValueParts` 内部用 trim() 判定标量类型，但 `key: value` 的冒号后
 * 必须保留那个空格——「name: reddy」被渲染成「name:reddy」会破坏 YAML 语法。
 * 空白和可见 token 同段，ArkUI 才不会因为纯空格 Span 把它吃掉。
 */
function pushYamlValue(value: string, parts: RichSegment[]): void {
  const lead: string = value.substring(0, value.length - value.trimStart().length);
  const before: number = parts.length;
  pushYamlValueParts(value, parts);
  if (lead.length > 0 && parts.length > before) {
    const first: RichSegment = parts[before];
    parts[before] = seg(lead + first.text, first.role);
  }
}

/**
 * 把 `key: value` 的值部分拆成若干着色片段。
 *
 * 处理四类 YAML 常见写法：行尾注释、块标量标记（`|` / `>`）、
 * 流式集合（`{a: 1}` / `[1, 2]`）、以及带引号的普通标量。
 * 引号内的 `#` 和 `:` 不参与切分，避免把 `"hello: world"` 截成两段。
 */
function pushYamlValueParts(value: string, parts: RichSegment[]): void {
  const trimmed: string = value.trim();
  if (trimmed.length === 0) {
    return;
  }
  // 行尾注释：只在引号外、前面有空白的 `#` 处切分。
  let quote: string = '';
  let commentAt: number = -1;
  for (let i: number = 0; i < trimmed.length; i++) {
    const ch: string = trimmed.charAt(i);
    if (quote.length > 0) {
      if (ch === quote) {
        quote = '';
      }
      continue;
    }
    if (ch === '"' || ch === '\'') {
      quote = ch;
    } else if (ch === '#' && i > 0 && trimmed.charAt(i - 1) === ' ') {
      commentAt = i;
      break;
    }
  }
  const body: string = commentAt > 0 ? trimmed.substring(0, commentAt).trimEnd() : trimmed;
  const comment: string = commentAt > 0 ? trimmed.substring(commentAt) : '';

  if (body.length > 0) {
    if (body === '|' || body === '>' || body === '|-' || body === '>-' ||
      body === '|+' || body === '>+') {
      parts.push(seg(body, R_PUNCT));
    } else if (body.startsWith('{') && body.endsWith('}')) {
      parts.push(seg('{', R_BRACE));
      const inner: RichSegment[] = flowScalarSegments(body.substring(1, body.length - 1));
      for (let i: number = 0; i < inner.length; i++) {
        parts.push(inner[i]);
      }
      parts.push(seg('}', R_BRACE));
    } else if (body.startsWith('[') && body.endsWith(']')) {
      parts.push(seg('[', R_BRACE));
      const inner: RichSegment[] = flowScalarSegments(body.substring(1, body.length - 1));
      for (let i: number = 0; i < inner.length; i++) {
        parts.push(inner[i]);
      }
      parts.push(seg(']', R_BRACE));
    } else {
      parts.push(seg(body, yamlScalarRole(body)));
    }
  }
  if (comment.length > 0) {
    parts.push(seg(' ' + comment, R_COMMENT));
  }
}

/**
 * YAML 文本按语法上色：键、列表项、标量、注释、文档标记分开。
 *
 * 缩进空格必须和第一个可见 token 拼进同一个 Span——ArkUI 对「纯空格 Span」
 * 的排版不稳定，拆成独立片段时视觉上会吃掉缩进，看起来就像库没生成缩进。
 * 换行本身由每行一个 RichLine 保证；空行也保留成行，不吞掉段落间距。
 */
export function yamlRichLines(yaml: string, maxLines: number): RichLine[] {
  const raw: string[] = yaml.split('\n');
  const lines: RichLine[] = [];
  const limit: number = Math.min(raw.length, maxLines - 1);
  for (let i: number = 0; i < limit; i++) {
    const line: string = raw[i].length > 4096 ? raw[i].substring(0, 4096) + '…' : raw[i];
    if (line.trim().length === 0) {
      lines.push(new RichLine(i + 1, 0, '$yaml-' + i.toString(), [], false, -1,
        [seg(' ', R_TEXT)]));
      continue;
    }
    const indent: string = line.substring(0, line.length - line.trimStart().length);
    const trimmed: string = line.trimStart();
    const parts: RichSegment[] = [];
    if (trimmed.startsWith('---') || trimmed.startsWith('...')) {
      // 文档开始/结束标记，不是键值对。
      parts.push(seg(line, R_PUNCT));
    } else if (trimmed.startsWith('#')) {
      parts.push(seg(line, R_COMMENT));
    } else if (trimmed.startsWith('- ')) {
      parts.push(seg(indent + '-', R_INDEX));
      const item: string = trimmed.substring(2);
      const colon: number = item.indexOf(':');
      if (colon > 0) {
        // `- key: value`：列表项的键与值分开着色。
        parts.push(seg(' ' + item.substring(0, colon + 1), R_KEY));
        pushYamlValue(item.substring(colon + 1), parts);
      } else {
        pushYamlValue(item, parts);
      }
    } else {
      const colon: number = trimmed.indexOf(':');
      if (colon > 0) {
        // 键行（含 `key:` 这种无值的空容器行）：缩进与键同段，值单独着色。
        parts.push(seg(indent + trimmed.substring(0, colon + 1), R_KEY));
        pushYamlValue(trimmed.substring(colon + 1), parts);
      } else {
        parts.push(seg(line, R_TEXT));
      }
    }
    lines.push(new RichLine(i + 1, 0, '$yaml-' + i.toString(), [], false, -1, parts));
  }
  if (raw.length > limit) {
    return numberLines(lines, maxLines);
  }
  return lines;
}
