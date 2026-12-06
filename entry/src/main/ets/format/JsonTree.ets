/**
 * 严格 JSON 解析与树形展开。
 *
 * 为什么不用 `JSON.parse`：
 * 1) ArkTS 里它的返回是 `Object`，遍历要靠动态类型，与「禁用 any」的约束正面冲突；
 * 2) 它对手写解析无法给出「第几个字符出错」这种可读信息，而探测恰恰需要区分
 *    「完整 JSON」与「被截断的 JSON」——前者才能算判定成功。
 *
 * 因此这里实现 RFC 8259 的严格子集：拒绝单引号、尾逗号、前导零、`NaN`、
 * 未加引号的键与字符串里的裸控制字符。解析失败一律返回原因，不抛到调用方。
 */

import { FormatRow } from './FormatTypes';

export const J_OBJECT: string = 'object';export const J_ARRAY: string = 'array';
export const J_STRING: string = 'string';
export const J_NUMBER: string = 'number';
export const J_BOOLEAN: string = 'boolean';
export const J_NULL: string = 'null';

/** 解析树的节点。字段偏宽是为了让十几种形态共用一种结构，避免联合类型的类型收窄开销。 */
export class JsonNode {
  kind: string;
  /** 字符串值 / 数字原文 / 布尔字面量。 */
  text: string = '';
  /** 对象成员名；数组为空。 */
  keys: string[] = [];
  children: JsonNode[] = [];

  constructor(kind: string) {
    this.kind = kind;
  }

  size(): number {
    return this.kind === J_OBJECT || this.kind === J_ARRAY ? this.children.length : 0;
  }
}

class ParseFailure extends Error {
  constructor(message: string) {
    super(message);
  }
}

const MAX_DEPTH: number = 64;
const MAX_NODES: number = 200000;

class JsonParser {
  private readonly text: string;
  private pos: number = 0;
  private nodes: number = 0;

  constructor(text: string) {
    this.text = text;
  }

  parse(): JsonNode {
    this.skipSpace();
    const node: JsonNode = this.parseValue(0);
    this.skipSpace();
    if (this.pos < this.text.length) {
      throw new ParseFailure('第 ' + (this.pos + 1).toString() + ' 个字符后存在多余内容');
    }
    return node;
  }

  private parseValue(depth: number): JsonNode {
    if (depth > MAX_DEPTH) {
      throw new ParseFailure('嵌套超过 ' + MAX_DEPTH.toString() + ' 层');
    }
    this.nodes += 1;
    if (this.nodes > MAX_NODES) {
      throw new ParseFailure('节点数超过 ' + MAX_NODES.toString() + '，不再展开');
    }
    if (this.pos >= this.text.length) {
      throw new ParseFailure('内容意外结束');
    }
    const ch: string = this.text.charAt(this.pos);
    if (ch === '{') {
      return this.parseObject(depth);
    }
    if (ch === '[') {
      return this.parseArray(depth);
    }
    if (ch === '"') {
      const node: JsonNode = new JsonNode(J_STRING);
      node.text = this.parseString();
      return node;
    }
    if (ch === 't' || ch === 'f' || ch === 'n') {
      return this.parseLiteral();
    }
    if (ch === '-' || (ch >= '0' && ch <= '9')) {
      return this.parseNumber();
    }
    throw new ParseFailure('第 ' + (this.pos + 1).toString() + ' 个字符无法识别：' + ch);
  }

  private parseObject(depth: number): JsonNode {
    const node: JsonNode = new JsonNode(J_OBJECT);
    this.pos += 1; // {
    this.skipSpace();
    if (this.peek() === '}') {
      this.pos += 1;
      return node;
    }
    while (true) {
      this.skipSpace();
      if (this.peek() !== '"') {
        throw new ParseFailure('第 ' + (this.pos + 1).toString() + ' 个字符处缺少带引号的键');
      }
      const key: string = this.parseString();
      this.skipSpace();
      if (this.peek() !== ':') {
        throw new ParseFailure('第 ' + (this.pos + 1).toString() + ' 个字符处缺少冒号');
      }
      this.pos += 1;
      this.skipSpace();
      node.keys.push(key);
      node.children.push(this.parseValue(depth + 1));
      this.skipSpace();
      const ch: string = this.peek();
      if (ch === ',') {
        this.pos += 1;
        this.skipSpace();
        if (this.peek() === '}') {
          throw new ParseFailure('对象末尾多了一个逗号');
        }
        continue;
      }
      if (ch === '}') {
        this.pos += 1;
        return node;
      }
      throw new ParseFailure('第 ' + (this.pos + 1).toString() + ' 个字符处缺少逗号或右花括号');
    }
  }

  private parseArray(depth: number): JsonNode {
    const node: JsonNode = new JsonNode(J_ARRAY);
    this.pos += 1; // [
    this.skipSpace();
    if (this.peek() === ']') {
      this.pos += 1;
      return node;
    }
    while (true) {
      this.skipSpace();
      node.children.push(this.parseValue(depth + 1));
      this.skipSpace();
      const ch: string = this.peek();
      if (ch === ',') {
        this.pos += 1;
        this.skipSpace();
        if (this.peek() === ']') {
          throw new ParseFailure('数组末尾多了一个逗号');
        }
        continue;
      }
      if (ch === ']') {
        this.pos += 1;
        return node;
      }
      throw new ParseFailure('第 ' + (this.pos + 1).toString() + ' 个字符处缺少逗号或右方括号');
    }
  }

  private parseString(): string {
    this.pos += 1; // 开引号
    let out: string = '';
    while (this.pos < this.text.length) {
      const ch: string = this.text.charAt(this.pos);
      if (ch === '"') {
        this.pos += 1;
        return out;
      }
      if (ch === '\\') {
        this.pos += 1;
        out += this.parseEscape();
        continue;
      }
      const code: number = this.text.charCodeAt(this.pos);
      if (code < 0x20) {
        throw new ParseFailure('字符串中包含裸控制字符（U+' +
          code.toString(16).toUpperCase() + '）');
      }
      out += ch;
      this.pos += 1;
    }
    throw new ParseFailure('字符串缺少结束引号');
  }

  private parseEscape(): string {
    if (this.pos >= this.text.length) {
      throw new ParseFailure('转义序列不完整');
    }
    const ch: string = this.text.charAt(this.pos);
    this.pos += 1;
    if (ch === '"' || ch === '\\' || ch === '/') {
      return ch;
    }
    if (ch === 'b') {
      return '\b';
    }
    if (ch === 'f') {
      return '\f';
    }
    if (ch === 'n') {
      return '\n';
    }
    if (ch === 'r') {
      return '\r';
    }
    if (ch === 't') {
      return '\t';
    }
    if (ch === 'u') {
      if (this.pos + 4 > this.text.length) {
        throw new ParseFailure('\\u 转义不足 4 位');
      }
      const hex: string = this.text.substring(this.pos, this.pos + 4);
      for (let i: number = 0; i < 4; i++) {
        const c: string = hex.charAt(i).toLowerCase();
        const isHex: boolean = (c >= '0' && c <= '9') || (c >= 'a' && c <= 'f');
        if (!isHex) {
          throw new ParseFailure('\\u 转义含非法十六进制字符');
        }
      }
      this.pos += 4;
      return String.fromCharCode(parseInt(hex, 16));
    }
    throw new ParseFailure('未知转义 \\' + ch);
  }

  private parseLiteral(): JsonNode {
    if (this.text.startsWith('true', this.pos)) {
      this.pos += 4;
      const node: JsonNode = new JsonNode(J_BOOLEAN);
      node.text = 'true';
      return node;
    }
    if (this.text.startsWith('false', this.pos)) {
      this.pos += 5;
      const node: JsonNode = new JsonNode(J_BOOLEAN);
      node.text = 'false';
      return node;
    }
    if (this.text.startsWith('null', this.pos)) {
      this.pos += 4;
      return new JsonNode(J_NULL);
    }
    throw new ParseFailure('第 ' + (this.pos + 1).toString() + ' 个字符处的字面量非法');
  }

  /** 严格数字：禁止 `01`、`+1`、`.5`、`1.`、`NaN`、`Infinity`。 */
  private parseNumber(): JsonNode {
    const start: number = this.pos;
    if (this.peek() === '-') {
      this.pos += 1;
    }
    if (this.peek() === '0') {
      this.pos += 1;
      const next: string = this.peek();
      if (next >= '0' && next <= '9') {
        throw new ParseFailure('数字不允许前导零');
      }
    } else if (this.peek() >= '1' && this.peek() <= '9') {
      while (this.peek() >= '0' && this.peek() <= '9') {
        this.pos += 1;
      }
    } else {
      throw new ParseFailure('第 ' + (this.pos + 1).toString() + ' 个字符处数字非法');
    }
    if (this.peek() === '.') {
      this.pos += 1;
      if (!(this.peek() >= '0' && this.peek() <= '9')) {
        throw new ParseFailure('小数点后缺少数字');
      }
      while (this.peek() >= '0' && this.peek() <= '9') {
        this.pos += 1;
      }
    }
    if (this.peek() === 'e' || this.peek() === 'E') {
      this.pos += 1;
      if (this.peek() === '+' || this.peek() === '-') {
        this.pos += 1;
      }
      if (!(this.peek() >= '0' && this.peek() <= '9')) {
        throw new ParseFailure('指数部分缺少数字');
      }
      while (this.peek() >= '0' && this.peek() <= '9') {
        this.pos += 1;
      }
    }
    const node: JsonNode = new JsonNode(J_NUMBER);
    node.text = this.text.substring(start, this.pos);
    return node;
  }

  private skipSpace(): void {
    while (this.pos < this.text.length) {
      const ch: string = this.text.charAt(this.pos);
      if (ch === ' ' || ch === '\t' || ch === '\n' || ch === '\r') {
        this.pos += 1;
        continue;
      }
      return;
    }
  }

  private peek(): string {
    return this.pos < this.text.length ? this.text.charAt(this.pos) : '';
  }
}

export class JsonParseResult {
  ok: boolean = false;
  error: string = '';
  node: JsonNode = new JsonNode(J_NULL);
  /** 顶层形态，用于提示「对象 / 数组」。 */
  top: string = '';
}

/**
 * 解析 JSON。
 * 判定成功必须整段解析通过——只有前缀是 JSON 的值（如 `{"a":1} 追加日志`）
 * 不能算 JSON，否则界面会把后面的日志当成格式错误隐藏掉。
 */
export function parseJson(text: string): JsonParseResult {
  const result: JsonParseResult = new JsonParseResult();
  const trimmed: string = text.trim();
  if (trimmed.length === 0) {
    result.error = '内容为空';
    return result;
  }
  try {
    const parser: JsonParser = new JsonParser(trimmed);
    const node: JsonNode = parser.parse();
    result.ok = true;
    result.node = node;
    result.top = node.kind;
  } catch (err) {
    result.error = (err as Error).message;
  }
  return result;
}

/**
 * 解开「被写成 JSON 字符串字面量的 JSON」。
 *
 * 有些客户端先把对象 JSON.stringify 成字符串，再存进 Redis string，
 * 值就变成 `"{\"a\":1}"`：整段是一个 JSON 字符串，解开一层才是对象/数组。
 * 只有解开后确为对象或数组才算数——`"hello"` 这类普通字符串原样返回。
 * 返回 null 表示未命中这种双重编码。
 */
export function unwrapJsonString(text: string): JsonParseResult | null {
  let inner: string = '';
  const outer: JsonParseResult = parseJson(text);
  if (outer.ok && outer.node.kind === J_STRING) {
    // 合法的字符串字面量："{\"a\":1}"，parseJson 已经解开转义
    inner = outer.node.text.trim();
  } else if (text.length >= 2 && text.charAt(0) === '"' &&
    text.charAt(text.length - 1) === '"') {
    // 手工拼接的坏包装："{"a":1}"——内部引号没转义，标准解析会在第 4 个字符失败。
    // 只在首尾成对引号、中间是对象/数组时剥掉外壳，避免把普通带引号文本误判。
    inner = text.substring(1, text.length - 1).trim();
  } else {
    return null;
  }
  if (inner.length === 0 || (inner.charAt(0) !== '{' && inner.charAt(0) !== '[')) {
    return null;
  }
  const parsed: JsonParseResult = parseJson(inner);
  if (!parsed.ok || (parsed.top !== J_OBJECT && parsed.top !== J_ARRAY)) {
    return null;
  }
  return parsed;
}

function preview(node: JsonNode, width: number): string {
  if (node.kind === J_STRING) {
    const flat: string = node.text.split('\n').join('\\n');
    return '"' + (flat.length > width ? flat.substring(0, width) + '…' : flat) + '"';
  }
  if (node.kind === J_NULL) {
    return 'null';
  }
  return node.text;
}

/**
 * 展开成可渲染的行。对象成员的标签用键名，数组用 `[i]`；
 * 容器节点自身也占一行（显示元素个数），这样折叠后仍能看出结构。
 */
export function flattenJson(root: JsonNode, maxRows: number): FormatRow[] {
  const rows: FormatRow[] = [];
  if (root.kind !== J_OBJECT && root.kind !== J_ARRAY) {
    rows.push(new FormatRow('$', 0, '值', preview(root, 200), root.kind));
    return rows;
  }
  walk(root, '', 0, rows, maxRows);
  if (rows.length >= maxRows) {
    rows.push(new FormatRow('$more', 0, '…', '已达到 ' + maxRows.toString() + ' 行上限', 'note'));
  }
  return rows;
}

function containerLabel(node: JsonNode): string {
  return node.kind === J_OBJECT
    ? '{ ' + node.size().toString() + ' 个字段 }'
    : '[ ' + node.size().toString() + ' 项 ]';
}

function walk(node: JsonNode, path: string, depth: number, rows: FormatRow[], maxRows: number): void {
  if (rows.length >= maxRows) {
    return;
  }
  const isObject: boolean = node.kind === J_OBJECT;
  const count: number = node.size();
  for (let i: number = 0; i < count; i++) {
    if (rows.length >= maxRows) {
      return;
    }
    const child: JsonNode = node.children[i];
    const label: string = isObject ? node.keys[i] : '[' + i.toString() + ']';
    const childPath: string = isObject ? path + '/' + label : path + '/' + i.toString();
    const nested: boolean = child.kind === J_OBJECT || child.kind === J_ARRAY;
    rows.push(new FormatRow(childPath, depth, label,
      nested ? containerLabel(child) : preview(child, 200), child.kind));
    if (nested) {
      walk(child, childPath, depth + 1, rows, maxRows);
    }
  }
}
