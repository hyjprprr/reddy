/**
 * 编辑弹窗里的纯文本格式化：JSON / YAML / 原文互相切换。
 *
 * 与查看页的 FormatController 刻意分开：查看链路是「读字节 → 探测 → 解码 →
 * 渲染」，编辑只需要对当前这段文本做一次可逆的字符串变换，不碰连接、不发
 * 命令、也不改变 ValueView。切完点保存才写回 Redis。
 *
 * 成功返回转换后的文本；失败返回原文本 + 一句可读原因，让弹窗就地提示，
 * 不要把用户正在编辑的内容清空。
 */

import { parseJson, JsonParseResult, JsonNode, J_ARRAY, J_OBJECT, J_STRING } from './JsonTree';
import { yamlTextToJson, jsonNodeToYaml } from './YamlBridge';
import { RichSegment } from './FormatTypes';
import {
  R_KEY, R_STRING, R_NUMBER, R_BOOL, R_NULL, R_PUNCT, R_BRACE,
  R_INDEX, R_COMMENT, R_TEXT, yamlScalarRole
} from './RichText';

/** 格式化结果：ok=false 时 text 保持原文，message 说明为什么没转成。 */
export class EditorFormatResult {
  ok: boolean = false;
  text: string = '';
  message: string = '';
}

/** 原始文本：不做变换，用于把格式化后的内容还原回编辑时的原文。 */
export const EF_RAW: string = 'raw';
/** 缩进 JSON 文本。 */
export const EF_JSON: string = 'json';
/** YAML 文本。 */
export const EF_YAML: string = 'yaml';

/**
 * 原文结构基线：保存时把草稿还原成打开前的结构再提交。
 * compact-json 指紧凑 JSON（无缩进），pretty-json 指缩进 JSON，yaml 指 YAML，
 * raw 指无法判定为结构化数据的普通字符串。
 */
export const BASE_COMPACT_JSON: string = 'compact-json';
export const BASE_PRETTY_JSON: string = 'pretty-json';
export const BASE_YAML: string = 'yaml';
export const BASE_RAW: string = 'raw';

/** 探测原文的结构基线：JSON 看是否含缩进空白区分紧凑/缩进，其次认 YAML。 */
export function detectBaseFormat(text: string): string {
  const trimmed: string = text.trim();
  if (trimmed.length === 0) {
    return BASE_RAW;
  }
  const strict: JsonParseResult = parseJson(trimmed);
  if (strict.ok && (strict.top === J_OBJECT || strict.top === J_ARRAY)) {
    // 内容里有换行/制表符说明是缩进排版，否则保持紧凑。
    return /[\r\n\t]/.test(trimmed) ? BASE_PRETTY_JSON : BASE_COMPACT_JSON;
  }
  const asJson: string = yamlTextToJson(trimmed);
  if (asJson.length > 0) {
    return BASE_YAML;
  }
  return BASE_RAW;
}

/** 把解析树序列化成紧凑 JSON（无空白），用于还原紧凑基线。 */
function compactJson(root: JsonNode): string {
  if (root.kind === J_OBJECT) {
    const parts: string[] = [];
    for (let i: number = 0; i < root.children.length; i++) {
      parts.push(JSON.stringify(root.keys[i]) + ':' + compactJson(root.children[i]));
    }
    return '{' + parts.join(',') + '}';
  }
  if (root.kind === J_ARRAY) {
    const parts: string[] = [];
    for (let i: number = 0; i < root.children.length; i++) {
      parts.push(compactJson(root.children[i]));
    }
    return '[' + parts.join(',') + ']';
  }
  if (root.kind === J_STRING) {
    return JSON.stringify(root.text);
  }
  return root.text;
}

/** 把解析树序列化成缩进 JSON（两空格），用于还原缩进基线。 */
function prettyJson(root: JsonNode, indent: number): string {
  const pad: string = ' '.repeat(indent);
  const padInner: string = ' '.repeat(indent + 2);
  if (root.kind === J_OBJECT) {
    if (root.children.length === 0) {
      return '{}';
    }
    const parts: string[] = [];
    for (let i: number = 0; i < root.children.length; i++) {
      parts.push(padInner + JSON.stringify(root.keys[i]) + ': ' +
        prettyJson(root.children[i], indent + 2));
    }
    return '{\n' + parts.join(',\n') + '\n' + pad + '}';
  }
  if (root.kind === J_ARRAY) {
    if (root.children.length === 0) {
      return '[]';
    }
    const parts: string[] = [];
    for (let i: number = 0; i < root.children.length; i++) {
      parts.push(padInner + prettyJson(root.children[i], indent + 2));
    }
    return '[\n' + parts.join(',\n') + '\n' + pad + ']';
  }
  if (root.kind === J_STRING) {
    return JSON.stringify(root.text);
  }
  return root.text;
}

/**
 * 严格保存归一化：格式化视图下，草稿必须能转回打开时的基线格式。
 *
 * 与 serializeForSave 的关键差异：宽松版转换失败时 `return draft` 兜底，
 * 一旦用户在 YAML 视图里的输入没通过 YAML 解析，草稿就会被原样落库——
 * 表现为「用 YAML 格式化编辑，保存后值也变成了 YAML」。严格版在转换失败时
 * 返回 ok=false，由浮层拒绝保存并提示，绝不把视图格式写成库的格式。
 *
 * 原文视图（EF_RAW）没有格式约束，草稿就是基线文本，原样通过。
 */
export function serializeForSaveStrict(
  draft: string, base: string, format: string): EditorFormatResult {
  if (format === EF_RAW || base === BASE_RAW) {
    return done(draft, '');
  }
  const trimmed: string = draft.trim();
  if (trimmed.length === 0) {
    return fail(draft, '内容为空，无法按原格式保存');
  }
  // 视图格式 → 解析树：YAML 视图先转成 JSON 文本，JSON 视图直接严格解析。
  let source: string = trimmed;
  if (format === EF_YAML) {
    source = yamlTextToJson(trimmed);
    if (source.length === 0) {
      return fail(draft, 'YAML 格式有误，无法还原为原格式保存');
    }
  }
  const parsed: JsonParseResult = parseJson(source);
  if (!parsed.ok || (parsed.top !== J_OBJECT && parsed.top !== J_ARRAY)) {
    return fail(draft, format === EF_YAML
      ? 'YAML 内容不是有效的键值结构，无法还原为原格式保存'
      : 'JSON 格式有误，无法按原格式保存');
  }
  // 解析树 → 基线格式：格式化只是编辑视图，落库永远是打开时的格式。
  if (base === BASE_COMPACT_JSON) {
    return done(compactJson(parsed.node), '');
  }
  if (base === BASE_PRETTY_JSON) {
    return done(prettyJson(parsed.node, 0), '');
  }
  if (base === BASE_YAML) {
    const yaml: string = jsonNodeToYaml(parsed.node);
    return yaml.length > 0 ? done(yaml, '') : fail(draft, 'YAML 转换失败');
  }
  return done(draft, '');
}

/**
 * 保存归一化：把草稿按打开时的基线结构输出，格式化只是编辑期的视图。
 *
 * 失败一律保留草稿原文，绝不因为归一化失败而吞掉用户编辑的内容。
 */
export function serializeForSave(draft: string, base: string): string {
  if (base === BASE_RAW) {
    return draft;
  }
  // 保存必须忠于打开时的结构：JSON 基线只接受严格 JSON，不能让 toPrettyJson
  // 的 YAML 兜底把用户写坏的 JSON 重新解释成另一棵树。否则一次手误就会把
  // `{"a":1,X}` 这类文本变成畸形键名落库，用户还看不出是怎么改出来的。
  if (base === BASE_COMPACT_JSON || base === BASE_PRETTY_JSON) {
    const trimmed: string = draft.trim();
    const strict: JsonParseResult = parseJson(trimmed);
    if (strict.ok && (strict.top === J_OBJECT || strict.top === J_ARRAY)) {
      if (base === BASE_COMPACT_JSON) {
        return compactJson(strict.node);
      }
      // BASE_PRETTY_JSON：用标准 JSON.stringify 重排缩进，内容不变。
      return yamlTextToJson(trimmed) || draft;
    }
    // 文本以 {/[ 开头说明用户在 JSON 视图内写坏了结构：保持原文，绝不按 YAML
    // 重新解释。切到 YAML 视图后的文本是 key: value 行，仍允许转回原 JSON 结构。
    if (trimmed.startsWith('{') || trimmed.startsWith('[')) {
      return draft;
    }
    const asJson: string = yamlTextToJson(trimmed);
    if (asJson.length === 0) {
      return draft;
    }
    const converted: JsonParseResult = parseJson(asJson);
    if (!converted.ok) {
      return draft;
    }
    return base === BASE_COMPACT_JSON
      ? compactJson(converted.node) : asJson;
  }
  const json: EditorFormatResult = toPrettyJson(draft);
  if (!json.ok) {
    return draft;
  }
  const parsed: JsonParseResult = parseJson(json.text);
  if (!parsed.ok) {
    return draft;
  }
  if (base === BASE_YAML) {
    const yaml: string = jsonNodeToYaml(parsed.node);
    return yaml.length > 0 ? yaml : draft;
  }
  return draft;
}

function fail(original: string, message: string): EditorFormatResult {
  const result: EditorFormatResult = new EditorFormatResult();
  result.ok = false;
  result.text = original;
  result.message = message;
  return result;
}

function done(text: string, message: string): EditorFormatResult {
  const result: EditorFormatResult = new EditorFormatResult();
  result.ok = true;
  result.text = text;
  result.message = message;
  return result;
}

/** 把一段文本归一成缩进 JSON：本身是 JSON 就严格解析后重排，否则按 YAML 解析。 */
function toPrettyJson(text: string): EditorFormatResult {
  const trimmed: string = text.trim();
  if (trimmed.length === 0) {
    return fail(text, '内容为空');
  }
  const strict: JsonParseResult = parseJson(trimmed);
  if (strict.ok && (strict.top === J_OBJECT || strict.top === J_ARRAY)) {
    // 严格解析树已经确认整段是对象/数组，这里只借 JSON.stringify 做缩进输出。
    // 不走 JSON.parse：那会把注释、尾逗号等非法内容也吞掉，破坏"严格"约定。
    const normalized: string = yamlTextToJson(trimmed);
    if (normalized.length > 0) {
      return done(normalized, '已格式化为 JSON');
    }
  }
  // 不是 JSON 就再按 YAML 试一次；YAML 标量不算结构化，交由调用方保留原文。
  const fromYaml: string = yamlTextToJson(trimmed);
  if (fromYaml.length > 0) {
    return done(fromYaml, '已按 YAML 转成 JSON');
  }
  return fail(text, '不是合法的 JSON 或 YAML');
}

/**
 * 按目标格式转换文本。
 *
 * raw 不需要校验：原文可能是任意字符串或二进制文本，切换回原文永远成功。
 */
export function formatForEdit(text: string, target: string): EditorFormatResult {
  if (target === EF_RAW) {
    return done(text, '');
  }
  const json: EditorFormatResult = toPrettyJson(text);
  if (!json.ok) {
    return json;
  }
  if (target === EF_JSON) {
    return json;
  }
  if (target === EF_YAML) {
    const parsed: JsonParseResult = parseJson(json.text);
    if (!parsed.ok) {
      return fail(text, 'JSON 转换失败：' + parsed.error);
    }
    const yaml: string = jsonNodeToYaml(parsed.node);
    if (yaml.length === 0) {
      return fail(text, 'YAML 转换失败');
    }
    return done(yaml, '已格式化为 YAML');
  }
  return fail(text, '未知格式');
}

/**
 * 可编辑着色区的分段：与查看页的 RichLine 不同，这里必须覆盖原文的每一个字符
 * （包括换行和缩进），因为 StyledString 的文本和样式按同一组下标套用，丢一个
 * 字符就会让后面的配色整体错位。解析失败按纯文本分段，绝不为着色改写草稿。
 */
export function editorHighlightSegments(text: string, format: string): RichSegment[] {
  if (format === EF_JSON) {
    const parsed: JsonParseResult = parseJson(text.trim());
    if (parsed.ok && (parsed.top === J_OBJECT || parsed.top === J_ARRAY)) {
      return segmentsFromJsonText(text);
    }
  }
  if (format === EF_YAML) {
    return segmentsFromYamlText(text);
  }
  return [new RichSegment(text, R_TEXT)];
}

function appendSegment(out: RichSegment[], text: string, role: string): void {
  if (text.length === 0) {
    return;
  }
  const last: RichSegment | undefined = out.length > 0 ? out[out.length - 1] : undefined;
  if (last !== undefined && last.role === role) {
    last.text += text;
  } else {
    out.push(new RichSegment(text, role));
  }
}

/** JSON 逐字符扫描：只判角色，不重排任何字符。 */
function segmentsFromJsonText(text: string): RichSegment[] {
  const out: RichSegment[] = [];
  let i: number = 0;
  while (i < text.length) {
    const ch: string = text.charAt(i);
    if (ch === '"') {
      const start: number = i;
      let escaped: boolean = false;
      i++;
      while (i < text.length) {
        const c: string = text.charAt(i);
        if (escaped) {
          escaped = false;
        } else if (c === '\\') {
          escaped = true;
        } else if (c === '"') {
          i++;
          break;
        }
        i++;
      }
      let after: number = i;
      while (after < text.length && (text.charAt(after) === ' ' || text.charAt(after) === '\t')) {
        after++;
      }
      const role: string = after < text.length && text.charAt(after) === ':' ? R_KEY : R_STRING;
      appendSegment(out, text.substring(start, i), role);
      continue;
    }
    if (ch === '{' || ch === '}' || ch === '[' || ch === ']') {
      appendSegment(out, ch, R_BRACE);
      i++;
      continue;
    }
    if (ch === ',' || ch === ':') {
      appendSegment(out, ch, R_PUNCT);
      i++;
      continue;
    }
    if (ch === '\n' || ch === '\r' || ch === ' ' || ch === '\t') {
      appendSegment(out, ch, R_PUNCT);
      i++;
      continue;
    }
    if ((ch >= '0' && ch <= '9') || ch === '-') {
      const rest: string = text.substring(i);
      const found: RegExpExecArray | null = /^-?(?:0|[1-9]\d*)(?:\.\d+)?(?:[eE][+-]?\d+)?/.exec(rest);
      if (found !== null && found[0].length > 0) {
        appendSegment(out, found[0], R_NUMBER);
        i += found[0].length;
        continue;
      }
    }
    if (text.startsWith('true', i) || text.startsWith('false', i)) {
      const word: string = text.startsWith('true', i) ? 'true' : 'false';
      appendSegment(out, word, R_BOOL);
      i += word.length;
      continue;
    }
    if (text.startsWith('null', i)) {
      appendSegment(out, 'null', R_NULL);
      i += 4;
      continue;
    }
    appendSegment(out, ch, R_TEXT);
    i++;
  }
  return out;
}

/** YAML 按行着色：保留原文的空行、缩进与换行，只替换角色。 */
function segmentsFromYamlText(text: string): RichSegment[] {
  const out: RichSegment[] = [];
  const lines: string[] = text.split('\n');
  for (let i: number = 0; i < lines.length; i++) {
    appendYamlLine(out, lines[i]);
    if (i < lines.length - 1) {
      appendSegment(out, '\n', R_PUNCT);
    }
  }
  return out;
}

function appendYamlLine(out: RichSegment[], line: string): void {
  if (line.length === 0) {
    return;
  }
  let start: number = 0;
  while (start < line.length && (line.charAt(start) === ' ' || line.charAt(start) === '\t')) {
    start++;
  }
  const trimmed: string = line.substring(start);
  if (trimmed.length === 0) {
    appendSegment(out, line, R_PUNCT);
    return;
  }
  if (trimmed.startsWith('#')) {
    appendSegment(out, line, R_COMMENT);
    return;
  }
  if (trimmed.startsWith('---') || trimmed.startsWith('...')) {
    appendSegment(out, line, R_PUNCT);
    return;
  }
  if (trimmed === '-' || trimmed.startsWith('- ')) {
    appendSegment(out, line.substring(0, start + 1), R_INDEX);
    appendYamlValue(out, line.substring(start + 1));
    return;
  }
  const colon: number = trimmed.indexOf(':');
  if (colon > 0) {
    appendSegment(out, line.substring(0, start + colon + 1), R_KEY);
    appendYamlValue(out, line.substring(start + colon + 1));
    return;
  }
  appendSegment(out, line, R_TEXT);
}

/** YAML 值部分：标量按类型着色，行尾注释单独着色，空格原样保留。 */
function appendYamlValue(out: RichSegment[], value: string): void {
  let quote: string = '';
  let commentAt: number = -1;
  for (let i: number = 0; i < value.length; i++) {
    const ch: string = value.charAt(i);
    if (quote.length > 0) {
      if (ch === quote) {
        quote = '';
      }
      continue;
    }
    if (ch === '"' || ch === '\'') {
      quote = ch;
    } else if (ch === '#' && i > 0 && value.charAt(i - 1) === ' ') {
      commentAt = i;
      break;
    }
  }
  const body: string = commentAt >= 0 ? value.substring(0, commentAt) : value;
  let lead: number = 0;
  while (lead < body.length && (body.charAt(lead) === ' ' || body.charAt(lead) === '\t')) {
    lead++;
  }
  let tail: number = body.length;
  while (tail > lead && (body.charAt(tail - 1) === ' ' || body.charAt(tail - 1) === '\t')) {
    tail--;
  }
  if (lead > 0) {
    appendSegment(out, body.substring(0, lead), R_PUNCT);
  }
  const core: string = body.substring(lead, tail);
  if (core.length > 0) {
    appendSegment(out, core, yamlScalarRole(core));
  }
  if (tail < body.length) {
    appendSegment(out, body.substring(tail), R_PUNCT);
  }
  if (commentAt >= 0) {
    appendSegment(out, value.substring(commentAt), R_COMMENT);
  }
}
