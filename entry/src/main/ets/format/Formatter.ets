/**
 * 格式化控制器：把「读字节 → 探测 → 解码链路 → 渲染」串起来，并保证切换视图不发命令。
 *
 * 关键点是**字节只读一次，之后所有切换都是本地重渲染**。用户在同一份内容上
 * 来回点「文本 / JSON / 十六进制」时，服务端不应该看到任何命令——
 * 否则一个开着自动刷新的详情页，会因为用户点了几下视图而多出几十次往返。
 *
 * 另一点是**探测只取 4 KB，展示取 64 KB**：两个上限各管一件事，
 * 前者决定「我认为它是什么」，后者决定「给你看多少」。混用会导致
 * 一个 460 KB 的 JSON 因为只看 4 KB 就被判成「解析失败」。
 */

import type { BatchExecutor } from '../data/ValueReader';
import { RespValue } from '../protocol/resp/RespValue';
import { utf8Decode } from '../protocol/resp/Utf8';
import {
  Candidate, ChainStep, FormatRow, FormatState, F_BASE64, F_BINARY, F_GZIP, F_HEX,
  F_JSON, F_JPEG, F_JWT, F_PDF, F_PNG, F_TEXT, F_TIMESTAMP, F_URL, F_XML, F_ZLIB,
  KIND_FALLBACK, KIND_STRUCT
} from './FormatTypes';
import { bestCandidate, displayOrder, ProbePipeline, verdictText } from './Probe';
import { DecodeChain, ChainResult } from './DecodeChain';
import { ValueSourceReader, SourceChunk, LoadProgress } from './SourceReader';
import { FormatLimits, planLoad, LoadPolicy, depthHint, formatBytes } from './Limits';
import { ViewPreferences } from './ViewPreferences';
import { binaryDump, hexDump } from './Hex';
import { parseJson, flattenJson, JsonParseResult, JsonNode, J_OBJECT, J_ARRAY, unwrapJsonString } from './JsonTree';
import { base64Encode } from './Base64';
import { inspectJwt, JwtParts } from './Magic';
import { jsonRichLines } from './RichText';
import { yamlTextToJson } from './YamlBridge';

/** 已知的视图格式，用于校验手动/记忆的格式是否可渲染。 */
const KNOWN_FORMATS: string[] = [
  F_TEXT, F_JSON, F_XML, F_HEX, F_BASE64, F_GZIP, F_ZLIB,
  F_PNG, F_JPEG, F_PDF, F_JWT, F_URL, F_TIMESTAMP, F_BINARY
];

function isKnownFormat(id: string): boolean {
  return KNOWN_FORMATS.indexOf(id) >= 0;
}

/** 链路一层的短名，用于 `base64 → gzip → JSON` 这种一行摘要。 */
function shortName(id: string): string {
  if (id === F_BASE64) {
    return 'base64';
  }
  if (id === F_GZIP) {
    return 'gzip';
  }
  if (id === F_ZLIB) {
    return 'zlib';
  }
  return id;
}

/**
 * 键前缀：截到最后一个 `:` 或 `/`（含分隔符）。
 * `cache:page:home` → `cache:page:`；没有分隔符时返回空串（不提供前缀记忆）。
 */
export function prefixOfKey(key: string): string {
  let cut: number = -1;
  for (let i: number = key.length - 1; i >= 0; i--) {
    const ch: string = key.charAt(i);
    if (ch === ':' || ch === '/') {
      cut = i;
      break;
    }
  }
  return cut < 0 ? '' : key.substring(0, cut + 1);
}

export class FormatController {
  private readonly reader: ValueSourceReader;
  private readonly limits: FormatLimits;
  private readonly prefs: ViewPreferences;
  private readonly pipeline: ProbePipeline = new ProbePipeline();
  private state: FormatState = new FormatState();
  /** 当前展示层的字节；切换视图只读它，不再访问网络。 */
  private layerBytes: Uint8Array = new Uint8Array(0);
  private key: string = '';
  /** 打开/加载时算出的基础提示（判定、截断、解码失败），每次渲染从这里重新拼。 */
  private baseNote: string = '';

  constructor(executor: BatchExecutor, limits: FormatLimits, prefs: ViewPreferences) {
    this.reader = new ValueSourceReader(executor, limits);
    this.limits = limits;
    this.prefs = prefs;
  }

  /**
   * 打开一个键。
   *
   * @param key 键名
   * @param override 用户刚刚手动选择的格式；空串表示按「记忆 → 探测结论」决定
   */
  async open(key: string, override: string): Promise<FormatState> {
    this.key = key;
    const head: SourceChunk = await this.reader.head(key);
    if (head.error.length > 0) {
      const failed: FormatState = new FormatState();
      failed.key = key;
      failed.note = head.error;
      failed.steps.push(new ChainStep('raw', '文本', new Uint8Array(0)));
      this.state = failed;
      this.baseNote = head.error;
      return failed;
    }

    // 探测严格只用头部：这里传入的 truncated 会写进提示，解释「为什么判定不完整」
    const probeCandidates: Candidate[] = this.pipeline.probe(head.bytes, head.truncated);

    // 展示字节：值不超过探测上限时两者同一份，省掉一次往返
    let displayBytes: Uint8Array = head.bytes;
    let displayChunk: SourceChunk = head;
    if (head.total > head.bytes.length) {
      displayChunk = await this.reader.slice(key, this.limits.viewBytes);
      if (displayChunk.error.length === 0) {
        displayBytes = displayChunk.bytes;
      }
    }

    // 压缩数据必须整段解码；超过解码上限就只展示不解码，并说明原因
    const top: Candidate = bestCandidate(probeCandidates);
    let decodeBytes: Uint8Array = displayBytes;
    let needsFullForDecode: boolean = false;
    if ((top.id === F_GZIP || top.id === F_ZLIB) && head.total > displayBytes.length) {
      if (head.total <= this.limits.maxDecodeBytes) {
        const whole: SourceChunk = await this.reader.full(key, null);
        if (whole.error.length === 0) {
          decodeBytes = whole.bytes;
        }
      } else {
        needsFullForDecode = true;
      }
    }

    const chain: ChainResult = new DecodeChain(this.limits.maxDecodeDepth, this.limits.maxDecodeBytes)
      .run(decodeBytes);

    const state: FormatState = new FormatState();
    state.key = key;
    // 展示字节通常是 64 KB：判定用它而不是 4 KB 探测样本，
    // 否则一个 8 KB 的 JSON 会因为「只看了 4 KB」被判成解析失败
    state.candidates = this.pipeline.probe(decodeBytes, head.total > decodeBytes.length);
    state.viewCandidates = displayOrder(state.candidates);
    state.steps = chain.steps;
    state.failures = chain.failures;
    state.depthCapped = chain.depthCapped;
    state.total = head.total;
    state.loaded = displayBytes.length;

    const policy: LoadPolicy = planLoad(head.total, this.limits);
    state.truncated = head.total > displayBytes.length;
    state.canLoadAll = state.truncated && policy.allowAll;
    state.hardBlocked = !policy.allowAll;

    const notes: string[] = [];
    const verdict: string = verdictText(state.candidates);
    if (verdict.length > 0) {
      notes.push(verdict);
    }
    if (state.truncated && policy.hint.length > 0) {
      notes.push(policy.hint);
    }
    if (needsFullForDecode) {
      notes.push('压缩数据共 ' + formatBytes(head.total) + '，超过单次解码上限，未展开');
    }
    if (head.truncated && head.total > head.bytes.length && head.bytes.length > 0) {
      notes.push('探测仅取前 ' + formatBytes(head.bytes.length) + '，结构化判定可能不完整');
    }
    for (let i: number = 0; i < chain.failures.length; i++) {
      notes.push(chain.failures[i].label + ' 不可用：' + chain.failures[i].reason);
    }
    if (chain.depthCapped) {
      notes.push(depthHint(this.limits.maxDecodeDepth));
    }
    state.note = notes.join('\n');
    state.verdict = verdict;
    // 顶部类型 chip：探测出过线的结构化类型时上浮，让「内容是 JSON」一眼可见。
    // 只认最后一层字节的结论（解码链可能把 base64/gzip 解开后再露出 JSON），
    // 且只接受结构化类型——base64、gzip 这类编码只是外壳，不该盖掉底层类型。
    const typeBest: Candidate = bestCandidate(
      this.pipeline.probe(state.steps[state.steps.length - 1].bytes, false));
    state.detectedType = (typeBest.confident() && typeBest.kind === KIND_STRUCT)
      ? typeBest.id : '';
    state.chainText = this.chainTextOf(state.steps);
    this.baseNote = state.note;

    this.state = state;
    // 初始视图要按「链路最后一层的字节」决定：base64(gzip(json)) 的首候选是 base64，
    // 但用户要看的是解出来的 JSON；拿原始字节的候选选格式，只会把 JSON 再 base64 一遍
    const lastBytes: Uint8Array = state.steps[state.steps.length - 1].bytes;
    const lastCandidates: Candidate[] = this.pipeline.probe(lastBytes, false);
    const remembered: string = override.length > 0 ? override : this.prefs.resolve(key);
    const chosen: boolean = remembered.length > 0 && isKnownFormat(remembered) &&
      this.suitable(remembered, lastCandidates);
    let initial: string = chosen ? remembered : this.pickFormat('', lastCandidates);
    // 原始字节本身就是 JSON 时，识别只用来「挂徽章 + 给一个 JSON 入口」，
    // 默认仍然显示原文；用户没要求替他换视图。解码链解出来的 JSON 例外：
    // 那时原文是 base64 / gzip，按既有行为停在最有用的一层。
    // 用户显式记住过 JSON 视图时不插手，否则「记住」就失效了。
    if (!chosen && initial === F_JSON && state.steps.length === 1) {
      initial = F_TEXT;
    }
    return this.render(initial, state.steps.length - 1);
  }

  /** 用户切换格式：只改本地渲染，不发命令。 */
  switchTo(formatId: string): FormatState {
    return this.render(formatId, this.state.layer);
  }

  /** 用户切到链路某一层：同样只读本地字节。 */
  selectLayer(layer: number): FormatState {
    const safe: number = layer < 0 ? 0 : (layer >= this.state.steps.length ? this.state.steps.length - 1 : layer);
    const candidates: Candidate[] = this.pipeline.probe(this.state.steps[safe].bytes, false);
    let format: string = this.state.format;
    if (!this.suitable(format, candidates)) {
      // 上一层是 JSON、这一层是 gzip 字节时，继续用 JSON 视图只会显示「解析失败」
      format = this.pickFormat('', candidates);
    }
    return this.render(format, safe);
  }

  /**
   * 该格式在这一层是否有意义。
   *
   * 只有文本与十六进制是「任何字节都能看」的视图；其余格式都要求这一层确实
   * 有对应候选。否则从 JSON 层切到 gzip 字节层时，界面会继续用 JSON 视图
   * 显示一段压缩数据，用户看到的是「解析失败」，而不是「这是压缩数据」。
   */
  private suitable(format: string, candidates: Candidate[]): boolean {
    if (format === F_TEXT || format === F_HEX) {
      return true;
    }
    for (let i: number = 0; i < candidates.length; i++) {
      if (candidates[i].id === format) {
        return true;
      }
    }
    return false;
  }

  /** 记住当前格式。`prefix` 为 true 时记到键前缀上。 */
  remember(scope: string): string {
    const format: string = this.state.format;
    if (scope === 'prefix') {
      const prefix: string = prefixOfKey(this.key);
      if (prefix.length === 0) {
        return '该键没有前缀分隔符，无法按前缀记忆';
      }
      this.prefs.rememberPrefix(prefix, format);
      return '已记住前缀 ' + prefix + ' 的视图：' + format;
    }
    this.prefs.rememberKey(this.key, format);
    return '已记住该键的视图：' + format;
  }

  /**
   * 全量加载：用于截断提示里的「加载全部」。
   * 重新对完整字节跑一遍链路——半截的 base64 解出来的东西不能当作最终内容。
   */
  async loadAll(progress: LoadProgress): Promise<FormatState> {
    const chunk: SourceChunk = await this.reader.full(this.key, progress);
    if (chunk.error.length > 0) {
      this.state.note = (this.state.note.length > 0 ? this.state.note + '\n' : '') + chunk.error;
      return this.state;
    }
    const chain: ChainResult = new DecodeChain(this.limits.maxDecodeDepth, this.limits.maxDecodeBytes)
      .run(chunk.bytes);
    const state: FormatState = new FormatState();
    state.key = this.key;
    state.candidates = this.pipeline.probe(chunk.bytes, false);
    state.viewCandidates = displayOrder(state.candidates);
    state.steps = chain.steps;
    state.failures = chain.failures;
    state.depthCapped = chain.depthCapped;
    state.total = chunk.total;
    state.loaded = chunk.bytes.length;
    state.truncated = false;
    state.canLoadAll = false;
    state.verdict = verdictText(state.candidates);
    const notes: string[] = [];
    if (state.verdict.length > 0) {
      notes.push(state.verdict);
    }
    notes.push('已加载全部 ' + formatBytes(chunk.bytes.length));
    for (let i: number = 0; i < chain.failures.length; i++) {
      notes.push(chain.failures[i].label + ' 不可用：' + chain.failures[i].reason);
    }
    if (chain.depthCapped) {
      notes.push(depthHint(this.limits.maxDecodeDepth));
    }
    state.note = notes.join('\n');
    state.verdict = verdictText(state.candidates);
    const typeBest: Candidate = bestCandidate(
      this.pipeline.probe(state.steps[state.steps.length - 1].bytes, false));
    state.detectedType = (typeBest.confident() && typeBest.kind === KIND_STRUCT)
      ? typeBest.id : '';
    state.chainText = this.chainTextOf(state.steps);
    this.baseNote = state.note;
    this.state = state;
    return this.render(this.state.format, state.steps.length - 1);
  }

  current(): FormatState {
    return this.state;
  }

  /** 当前层可用的候选；界面据此渲染格式切换条。 */
  availableFormats(): Candidate[] {
    return this.pipeline.probe(this.layerBytes, false);
  }

  /**
   * 链路摘要：`文本 → base64 → gzip → JSON`。
   * 最后一环是「最后一层解出来是什么」，而不是又一次解码——
   * 它是链路的目的，不是链路的一步。
   */
  private chainTextOf(steps: ChainStep[]): string {
    const parts: string[] = [];
    for (let i: number = 0; i < steps.length; i++) {
      parts.push(i === 0 ? '文本' : shortName(steps[i].id));
    }
    if (steps.length > 0) {
      const last: Uint8Array = steps[steps.length - 1].bytes;
      const best: Candidate = bestCandidate(this.pipeline.probe(last, false));
      if (best.kind !== KIND_FALLBACK && best.confident()) {
        parts.push(best.label);
      }
    }
    return parts.join(' → ');
  }

  private pickFormat(remembered: string, candidates: Candidate[]): string {
    if (remembered.length > 0 && isKnownFormat(remembered)) {
      return remembered;
    }
    const best: Candidate = bestCandidate(candidates);
    if (best.kind === KIND_FALLBACK) {
      return F_TEXT;
    }
    if (!best.confident()) {
      return best.id === F_BINARY ? F_HEX : F_TEXT;
    }
    return best.id;
  }

  /** 渲染指定层的指定格式。所有分支都从 `steps[layer].bytes` 出发。 */
  private render(formatId: string, layer: number): FormatState {
    const state: FormatState = this.state;
    if (state.steps.length === 0) {
      // 读取失败的键没有链路；补一层空字节，视图仍然可用而不是直接崩在这里
      state.steps.push(new ChainStep('raw', '文本', new Uint8Array(0)));
    }
    const safeLayer: number = layer < 0 ? 0 : (layer >= state.steps.length ? state.steps.length - 1 : layer);
    const step: ChainStep = state.steps[safeLayer];
    this.layerBytes = step.bytes;
    state.layer = safeLayer;
    state.format = isKnownFormat(formatId) ? formatId : F_HEX;
    state.text = '';
    state.rows = [];
    state.lines = [];
    state.note = this.baseNote;

    const bytes: Uint8Array = step.bytes;
    const viewLimit: number = this.limits.viewBytes;
    const limitedBytes: Uint8Array = bytes.length > viewLimit ? bytes.subarray(0, viewLimit) : bytes;

    if (state.format === F_HEX ||
      state.format === F_PNG || state.format === F_JPEG || state.format === F_PDF ||
      state.format === F_GZIP || state.format === F_ZLIB) {
      state.text = hexDump(limitedBytes, viewLimit);
      if (state.format === F_PNG || state.format === F_JPEG || state.format === F_PDF) {
        state.note = appendNote(state.note, '图片/文档不在客户端解码，按字节展示');
      }
      return state;
    }

    if (state.format === F_BINARY) {
      state.text = binaryDump(limitedBytes, viewLimit);
      return state;
    }

    if (state.format === F_BASE64) {
      state.text = base64Encode(limitedBytes, true);
      return state;
    }

    if (state.format === F_JSON) {
      const text: string = utf8Decode(limitedBytes);
      // 值可能是被 JSON.stringify 两遍的字符串字面量：`"{\"a\":1}"`。
      // 直接按对象解析会失败，先试一次解包，解不开再退回原文。
      const unwrapped: JsonParseResult | null = unwrapJsonString(text);
      let parsed: JsonParseResult = unwrapped !== null ? unwrapped : parseJson(text);
      let fromYaml: boolean = false;
      if (!parsed.ok || (parsed.top !== J_OBJECT && parsed.top !== J_ARRAY)) {
        // 源值是 YAML 时先转成标准 JSON，再复用同一套树渲染，不显示报错。
        const asJson: string = yamlTextToJson(text);
        if (asJson.length > 0) {
          const fromYamlParsed: JsonParseResult = parseJson(asJson);
          if (fromYamlParsed.ok &&
            (fromYamlParsed.top === J_OBJECT || fromYamlParsed.top === J_ARRAY)) {
            parsed = fromYamlParsed;
            fromYaml = true;
          }
        }
      }
      if (parsed.ok && (parsed.top === J_OBJECT || parsed.top === J_ARRAY)) {
        // 与 hash 单元格的 JSON 视图同源：jsonRichLines 生成带行号、缩进、
        // 折叠点与语义分色的富文本树，界面直接用 cellRichContent 同款渲染。
        state.rows = flattenJson(parsed.node, 2000);
        state.lines = jsonRichLines(parsed.node, 2000);
        state.note = appendNote(state.note,
          (unwrapped !== null ? 'JSON 字符串解包，' : '') +
          (fromYaml ? 'YAML 已转换为 JSON，' : '') +
          'JSON 树共 ' + parsed.node.size().toString() + ' 个顶层成员');
      } else {
        state.text = text;
        state.note = appendNote(state.note, '无法按 JSON 展示：' +
          (parsed.ok ? '顶层不是对象或数组' : parsed.error));
      }
      return state;
    }

    if (state.format === F_JWT) {
      const jwt: JwtParts = inspectJwt(utf8Decode(limitedBytes));
      if (jwt.valid) {
        state.rows = jwtRows(jwt.payload);
        state.note = appendNote(state.note, '头段：' + oneLine(jwt.header));
      } else {
        state.text = utf8Decode(limitedBytes);
        state.note = appendNote(state.note, '无法按 JWT 展示：不是三段式令牌');
      }
      return state;
    }

    // 文本 / XML / URL / 时间戳：原样显示，附上识别依据
    state.text = utf8Decode(limitedBytes);
    if (state.format === F_URL) {
      state.note = appendNote(state.note, '单行链接，点击可复制');
    } else if (state.format === F_TIMESTAMP) {
      const best: Candidate = bestCandidate(state.candidates);
      if (best.id === F_TIMESTAMP) {
        state.note = appendNote(state.note, best.note);
      }
    } else if (state.format === F_XML) {
      const best: Candidate = bestCandidate(state.candidates);
      if (best.id === F_XML && best.confident()) {
        state.note = appendNote(state.note, best.note);
      }
    }
    return state;
  }
}

function oneLine(text: string): string {
  const flat: string = text.split('\n').join(' ');
  return flat.length > 120 ? flat.substring(0, 120) + '…' : flat;
}

function appendNote(existing: string, addition: string): string {
  if (addition.length === 0) {
    return existing;
  }
  if (existing.length === 0) {
    return addition;
  }
  if (existing.indexOf(addition) >= 0) {
    return existing;
  }
  return existing + '\n' + addition;
}

/** JWT 载荷展开成行：声明名 + 值，嵌套对象继续下钻。 */
function jwtRows(payloadText: string): FormatRow[] {
  const parsed: JsonParseResult = parseJson(payloadText);
  if (!parsed.ok) {
    return [new FormatRow('payload', 0, '载荷', oneLine(payloadText), 'string')];
  }
  const node: JsonNode = parsed.node;
  if (node.kind !== J_OBJECT && node.kind !== J_ARRAY) {
    return [new FormatRow('payload', 0, '载荷', payloadText, node.kind)];
  }
  return flattenJson(node, 500);
}
