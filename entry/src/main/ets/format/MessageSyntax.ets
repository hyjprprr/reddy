/**
 * 消息详情的词法着色。
 *
 * 只做展示层分段，不修改原文：JSON 先由调用方格式化，YAML 按行切成
 * 缩进 / 键 / 标量 / 列表项几类。分段拼回去必须与输入逐字一致，否则
 * 「复制原始内容」和查看详情就会看到两套文本。
 */

export const SYN_PLAIN: string = 'plain';
export const SYN_KEY: string = 'key';
export const SYN_STRING: string = 'string';
export const SYN_NUMBER: string = 'number';
export const SYN_BOOLEAN: string = 'boolean';
export const SYN_LIST: string = 'list';

export class SyntaxToken {
  text: string;
  kind: string;

  constructor(text: string, kind: string) {
    this.text = text;
    this.kind = kind;
  }
}

function pushToken(tokens: SyntaxToken[], text: string, kind: string): void {
  if (text.length > 0) {
    tokens.push(new SyntaxToken(text, kind));
  }
}

/** JSON：字符串键 / 字符串值 / 数字 / 布尔与 null，其余原样保留。 */
export function tokenizeJson(text: string): SyntaxToken[] {
  const tokens: SyntaxToken[] = [];
  const pattern = /("(?:\\.|[^"\\])*")(\s*:)?|(-?\d+(?:\.\d+)?(?:[eE][+-]?\d+)?)|(true|false|null)/g;
  let last: number = 0;
  let match: RegExpExecArray | null = pattern.exec(text);
  while (match !== null) {
    pushToken(tokens, text.substring(last, match.index), SYN_PLAIN);
    if (match[1] !== undefined) {
      if (match[2] !== undefined) {
        pushToken(tokens, match[1] + match[2], SYN_KEY);
      } else {
        pushToken(tokens, match[1], SYN_STRING);
      }
    } else if (match[3] !== undefined) {
      pushToken(tokens, match[3], SYN_NUMBER);
    } else if (match[4] !== undefined) {
      pushToken(tokens, match[4], SYN_BOOLEAN);
    }
    last = pattern.lastIndex;
    match = pattern.exec(text);
  }
  pushToken(tokens, text.substring(last), SYN_PLAIN);
  return tokens;
}

/** YAML 行内标量：引号串、布尔/null、数字分色，空白保持原样。 */
function tokenizeScalar(text: string, tokens: SyntaxToken[]): void {
  const pattern = /("(?:\\.|[^"\\])*"|'(?:''|[^'])*'|\btrue\b|\bfalse\b|\bnull\b|-?\d+(?:\.\d+)?(?:[eE][+-]?\d+)?)/g;
  let last: number = 0;
  let match: RegExpExecArray | null = pattern.exec(text);
  while (match !== null) {
    pushToken(tokens, text.substring(last, match.index), SYN_PLAIN);
    const value: string = match[1];
    if (value.startsWith('"') || value.startsWith("'")) {
      pushToken(tokens, value, SYN_STRING);
    } else if (value === 'true' || value === 'false' || value === 'null') {
      pushToken(tokens, value, SYN_BOOLEAN);
    } else {
      pushToken(tokens, value, SYN_NUMBER);
    }
    last = pattern.lastIndex;
    match = pattern.exec(text);
  }
  pushToken(tokens, text.substring(last), SYN_PLAIN);
}

/**
 * YAML：按行保留缩进，识别 `key:` 映射与 `- ` 列表项。
 * 不引完整 parser：详情只需要看得清结构，原文本身始终可取。
 */
export function tokenizeYaml(text: string): SyntaxToken[] {
  const tokens: SyntaxToken[] = [];
  const lines: string[] = text.split('\n');
  for (let i: number = 0; i < lines.length; i++) {
    if (i > 0) {
      pushToken(tokens, '\n', SYN_PLAIN);
    }
    const line: string = lines[i];
    const leadMatch: RegExpExecArray | null = /^\s*/.exec(line);
    const lead: string = leadMatch === null ? '' : leadMatch[0];
    pushToken(tokens, lead, SYN_PLAIN);
    const rest: string = line.substring(lead.length);
    if (rest.length === 0) {
      continue;
    }
    if (rest === '-' || rest.startsWith('- ')) {
      pushToken(tokens, '-', SYN_LIST);
      if (rest.length > 1) {
        tokenizeScalar(rest.substring(1), tokens);
      }
      continue;
    }
    const kv: RegExpExecArray | null = /^([\w.-]+)(:)(.*)$/.exec(rest);
    if (kv !== null) {
      pushToken(tokens, kv[1] + kv[2], SYN_KEY);
      tokenizeScalar(kv[3], tokens);
      continue;
    }
    tokenizeScalar(rest, tokens);
  }
  return tokens;
}

/** 按格式取分段；未知格式只返回一段原文，交给调用方直接展示。 */
export function syntaxTokens(text: string, format: string): SyntaxToken[] {
  if (format === 'json') {
    return tokenizeJson(text);
  }
  if (format === 'yaml') {
    return tokenizeYaml(text);
  }
  return [new SyntaxToken(text, SYN_PLAIN)];
}
