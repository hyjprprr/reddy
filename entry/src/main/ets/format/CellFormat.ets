import { utf8Encode, utf8Decode, hasInvalidUtf8 } from '../common/utils/Utf8Text';
/**
 * 单元格值的结构化查看：把一段「已经拿到的字符串」渲染成可切格式的 FormatState。
 *
 * 与 FormatController 的区别：Controller 绑定 ValueSourceReader，会从网络读键，
 * 服务的是 string/json 这类整键值；这里输入是 hash 字段值 / list 元素 / stream
 * 字段这种已在内存里的片段，不发任何命令。两者共用 ProbePipeline、DecodeChain
 * 与 flattenJson，保证「同一段 JSON 在整键视图和表格单元格里长得一样」。
 */

import {
  Candidate, ChainStep, FormatRow, FormatState, RichLine,
  F_ASCII, F_BASE64, F_BINARY, F_HEX, F_JSON, F_TEXT, F_UNICODE, F_YAML, KIND_FALLBACK
} from './FormatTypes';
import { ProbePipeline, bestCandidate } from './Probe';
import { ChainResult, DecodeChain, stepLabel } from './DecodeChain';
import { parseJson, flattenJson, JsonParseResult, J_OBJECT, J_ARRAY } from './JsonTree';
import { codecUtf8, codecBase64 } from './Codec';
import { hexDump } from './Hex';
import { formatBytes } from './Limits';
import {
  asciiRichLines, binaryRichLines, hexRichLines, jsonRichLines,
  textRichLines, unicodeRichLines, yamlRichLines
} from './RichText';
import { jsonNodeToYaml, yamlTextToJson } from './YamlBridge';

/** 单元格片段不解码超大内容：值本身已经在内存里，上限只为防止 UI 卡死。 */
const CELL_DECODE_MAX: number = 2 * 1024 * 1024;
const CELL_VIEW_MAX: number = 64 * 1024;
const CELL_JSON_ROWS: number = 500;

/** 查看浮层固定的视图栏：和探测候选分开，任何值都能切过去看。 */
export const CELL_VIEWS: string[] = [
  F_TEXT, F_ASCII, F_BINARY, F_JSON, F_UNICODE, F_YAML, F_HEX, F_BASE64
];

export function cellViewLabel(id: string): string {
  if (id === F_TEXT) {
    return '文本';
  }
  if (id === F_ASCII) {
    return 'ASCII';
  }
  if (id === F_BINARY) {
    return '二进制';
  }
  if (id === F_JSON) {
    return 'JSON 视图';
  }
  if (id === F_UNICODE) {
    return 'Unicode';
  }
  if (id === F_YAML) {
    return 'YAML';
  }
  if (id === F_HEX) {
    return 'Hex';
  }
  if (id === F_BASE64) {
    return 'Base64';
  }
  return id;
}

const pipeline: ProbePipeline = new ProbePipeline();

/** 查看浮层里所有视图都可选：探测只决定默认打开哪个，不限制手动切换。 */
function suitable(format: string, candidates: Candidate[]): boolean {
  return CELL_VIEWS.indexOf(format) >= 0;
}

/**
 * 进入详情的默认格式：固定文本。
 *
 * 后台的编码/类型预判只做角标提示，不替用户决定看哪种视图——就算识别出
 * JSON / Base64，进详情仍先展示原始文本，想看结构由用户自己点格式按钮。
 * 参数保留是为了让调用方与探测结果同构，便于将来按需扩展，当前不参与决策。
 */
export function cellInitialFormat(_candidates: Candidate[]): string {
  return F_TEXT;
}

/**
 * 把一段字符串渲染为 FormatState。
 *
 * @param text 单元格原文（已经是解码后的可读字符串）
 * @param format 目标视图；传空串表示按探测结论
 * @param layer 解码链层级；默认最后一层
 */
export function renderCellValue(text: string, format: string, layer: number): FormatState {
  const state: FormatState = new FormatState();
  const bytes: Uint8Array = utf8Encode(text);
  const chain: ChainResult = new DecodeChain(6, CELL_DECODE_MAX).run(bytes);
  state.steps = chain.steps;
  state.failures = chain.failures;
  state.depthCapped = chain.depthCapped;
  state.total = bytes.length;
  state.loaded = bytes.length;

  const safeLayer: number = layer < 0 ? 0 :
    (layer >= chain.steps.length ? chain.steps.length - 1 : layer);
  const step: ChainStep = chain.steps[safeLayer];
  const candidates: Candidate[] = pipeline.probe(step.bytes, false);
  state.candidates = candidates;
  state.layer = safeLayer;
  state.total = step.bytes.length;

  const chosen: string = format.length === 0 ? cellInitialFormat(candidates) : format;
  state.format = suitable(chosen, candidates) ? chosen : F_TEXT;

  const notes: string[] = [];
  if (chain.failures.length > 0) {
    for (let i: number = 0; i < chain.failures.length; i++) {
      notes.push(chain.failures[i].label + ' 不可用：' + chain.failures[i].reason);
    }
  }
  if (chain.depthCapped) {
    notes.push('已达解码层数上限，剩余层未展开');
  }
  const limited: Uint8Array = step.bytes.length > CELL_VIEW_MAX
    ? step.bytes.subarray(0, CELL_VIEW_MAX) : step.bytes;
  if (limited.length < step.bytes.length) {
    notes.push('仅展示前 ' + formatBytes(CELL_VIEW_MAX) + '，完整值请用终端 GET');
  }

  if (state.format === F_HEX) {
    state.text = hexDump(limited, CELL_VIEW_MAX);
    state.lines = hexRichLines(limited, CELL_JSON_ROWS);
  } else if (state.format === F_BINARY) {
    state.lines = binaryRichLines(limited, CELL_JSON_ROWS);
    state.text = linesText(state.lines);
  } else if (state.format === F_ASCII) {
    state.lines = asciiRichLines(limited, CELL_JSON_ROWS);
    state.text = linesText(state.lines);
  } else if (state.format === F_UNICODE) {
    const decoded: string = codecUtf8(limited);
    state.text = decoded;
    state.lines = unicodeRichLines(decoded, CELL_JSON_ROWS);
  } else if (state.format === F_BASE64) {
    state.text = codecBase64(limited);
    state.lines = textRichLines(state.text, CELL_JSON_ROWS);
  } else if (state.format === F_JSON) {
    const decoded: string = codecUtf8(limited);
    let parsed: JsonParseResult = parseJson(decoded);
    let jsonText: string = decoded;
    if (!parsed.ok || (parsed.top !== J_OBJECT && parsed.top !== J_ARRAY)) {
      // JSON 视图不该只认 JSON 文本：YAML 本身就是 JSON 的超集式表达，
      // 源值是 YAML 时先转成标准 JSON，再复用同一套树渲染，不显示报错。
      const asJson: string = yamlTextToJson(decoded);
      if (asJson.length > 0) {
        const fromYaml: JsonParseResult = parseJson(asJson);
        if (fromYaml.ok && (fromYaml.top === J_OBJECT || fromYaml.top === J_ARRAY)) {
          parsed = fromYaml;
          jsonText = asJson;
        }
      }
    }
    state.text = jsonText;
    if (parsed.ok && (parsed.top === J_OBJECT || parsed.top === J_ARRAY)) {
      state.rows = flattenJson(parsed.node, CELL_JSON_ROWS);
      state.lines = jsonRichLines(parsed.node, CELL_JSON_ROWS);
      notes.push((jsonText !== decoded ? 'YAML 已转换为 JSON，' : '') +
        'JSON 树共 ' + parsed.node.size().toString() + ' 个顶层成员');
    } else {
      state.lines = textRichLines(decoded, CELL_JSON_ROWS);
      notes.push('无法按 JSON 展示：' + (parsed.ok ? '顶层不是对象或数组' : parsed.error));
    }
  } else if (state.format === F_YAML) {
    const decoded: string = codecUtf8(limited);
    const parsed: JsonParseResult = parseJson(decoded);
    if (parsed.ok && (parsed.top === J_OBJECT || parsed.top === J_ARRAY)) {
      const yaml: string = jsonNodeToYaml(parsed.node);
      if (yaml.length > 0) {
        state.text = yaml;
        state.lines = yamlRichLines(yaml, CELL_JSON_ROWS);
        notes.push('JSON 已转换为 YAML');
      } else {
        // 转换失败也要给出可读的结构化视图，而不是把值打回纯文本。
        state.text = decoded;
        state.lines = yamlRichLines(decoded, CELL_JSON_ROWS);
        notes.push('JSON 转 YAML 失败，已按原文着色');
      }
    } else {
      // YAML 视图是「按 YAML 语法着色」的视图，不是 JSON 的附赠品。
      // 源值本身是 YAML（或任意文本）时直接上色展示；强求先解析成 JSON
      // 会把合法 YAML 判成错误，也会把普通文本误报成「不是完整 JSON」。
      state.text = decoded;
      state.lines = yamlRichLines(decoded, CELL_JSON_ROWS);
      notes.push('YAML 原文着色');
    }
  } else {
    state.text = codecUtf8(limited);
    state.lines = textRichLines(state.text, CELL_JSON_ROWS);
  }

  const chainParts: string[] = [];
  for (let i: number = 0; i < chain.steps.length; i++) {
    chainParts.push(i === 0 ? '文本' : shortName(chain.steps[i].id));
  }
  state.chainText = chainParts.join(' → ');
  state.note = notes.join('\n');
  state.verdict = bestCandidate(candidates).label;
  return state;
}

function shortName(id: string): string {
  return stepLabel(id);
}

function linesText(lines: RichLine[]): string {
  const parts: string[] = [];
  for (let i: number = 0; i < lines.length; i++) {
    parts.push(lines[i].text());
  }
  return parts.join('\n');
}

/** 把多行文本压成一行摘要，避免表格单元格被换行撑高。 */
function oneLine(text: string): string {
  return text.split('\n').join('\\n').split('\r').join('');
}

/** 值是否值得给「查看结构」入口：文本证据不足时也给，反正能看十六进制。 */
export function cellHasStructure(text: string): boolean {
  const head: string = text.trimStart();
  if (head.length === 0) {
    return false;
  }
  return head.charAt(0) === '{' || head.charAt(0) === '[' ||
    head.indexOf('":') > 0 || head.indexOf('):') > 0;
}

/** 摘要：结构化值显示类型和成员数，别把 300 字符 JSON 铺在表格里。 */
export function cellSummary(text: string): string {
  const head: string = text.trimStart();
  if (head.length === 0) {
    return '（空）';
  }
  if (head.charAt(0) === '{' || head.charAt(0) === '[') {
    const parsed: JsonParseResult = parseJson(text);
    if (parsed.ok) {
      return head.charAt(0) === '{'
        ? '{ ' + parsed.node.size().toString() + ' 个字段 }'
        : '[ ' + parsed.node.size().toString() + ' 项 ]';
    }
  }
  return oneLine(text);
}
