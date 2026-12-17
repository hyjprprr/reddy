import {
  cjAsyncSetCallbackValue, cjFormatOpenValue, cjFormatSwitchValue, cjFormatLayerValue,
  cjFormatLoadAllValue, cjFormatRememberValue, cjFormatCloseValue, cjFormatCellValue,
  cjFormatSelfCheckValue
} from '../cj/CangjieBridge';
import {
  Candidate, ChainFailure, ChainStep, FormatRow, FormatState, RichLine, RichSegment
} from './FormatTypes';

interface RawCandidate {
  id: string;
  label: string;
  kind: string;
  confidence: number;
  note: string;
  bytes: number;
  decoder: boolean;
}

interface RawStep {
  id: string;
  label: string;
  note: string;
  ok: boolean;
}

interface RawFailure {
  id: string;
  label: string;
  reason: string;
}

interface RawRow {
  id: string;
  depth: number;
  label: string;
  value: string;
  kind: string;
}

interface RawSegment {
  text: string;
  role: string;
}

interface RawLine {
  no: number;
  depth: number;
  path: string;
  parents: string[];
  collapsible: boolean;
  foldedCount: number;
  segments: RawSegment[];
}

interface RawState {
  key: string;
  candidates: RawCandidate[];
  viewCandidates: RawCandidate[];
  layer: number;
  steps: RawStep[];
  failures: RawFailure[];
  format: string;
  text: string;
  rows: RawRow[];
  lines: RawLine[];
  note: string;
  total: number;
  loaded: number;
  truncated: boolean;
  canLoadAll: boolean;
  hardBlocked: boolean;
  chainText: string;
  depthCapped: boolean;
  verdict: string;
  detectedType: string;
}

interface RawReply {
  ok: boolean;
  state: RawState | null;
  errorCode: string;
  errorMessage: string;
}

export class FormatReply {
  ok: boolean = false;
  state: FormatState = new FormatState();
  errorCode: string = '';
  errorMessage: string = '';
}

function candidatesOf(raw: RawCandidate[]): Candidate[] {
  const out: Candidate[] = [];
  for (let i: number = 0; i < raw.length; i++) {
    const item: RawCandidate = raw[i];
    const candidate: Candidate = new Candidate(item.id, item.label, item.kind, item.confidence);
    candidate.note = item.note;
    candidate.bytes = item.bytes;
    candidate.decoder = item.decoder;
    out.push(candidate);
  }
  return out;
}

function stepsOf(raw: RawStep[], bytes: Uint8Array): ChainStep[] {
  const out: ChainStep[] = [];
  for (let i: number = 0; i < raw.length; i++) {
    const item: RawStep = raw[i];
    const step: ChainStep = new ChainStep(item.id, item.label, bytes);
    step.note = item.note;
    step.ok = item.ok;
    out.push(step);
  }
  return out;
}

function failuresOf(raw: RawFailure[]): ChainFailure[] {
  const out: ChainFailure[] = [];
  for (let i: number = 0; i < raw.length; i++) {
    out.push(new ChainFailure(raw[i].id, raw[i].label, raw[i].reason));
  }
  return out;
}

function rowsOf(raw: RawRow[]): FormatRow[] {
  const out: FormatRow[] = [];
  for (let i: number = 0; i < raw.length; i++) {
    const item: RawRow = raw[i];
    out.push(new FormatRow(item.id, item.depth, item.label, item.value, item.kind));
  }
  return out;
}

function linesOf(raw: RawLine[]): RichLine[] {
  const out: RichLine[] = [];
  for (let i: number = 0; i < raw.length; i++) {
    const item: RawLine = raw[i];
    const segments: RichSegment[] = [];
    for (let k: number = 0; k < item.segments.length; k++) {
      segments.push(new RichSegment(item.segments[k].text, item.segments[k].role));
    }
    out.push(new RichLine(item.no, item.depth, item.path, item.parents, item.collapsible,
      item.foldedCount, segments));
  }
  return out;
}

function stateOf(raw: RawState): FormatState {
  const state: FormatState = new FormatState();
  state.key = raw.key;
  state.candidates = candidatesOf(raw.candidates);
  state.viewCandidates = candidatesOf(raw.viewCandidates);
  state.layer = raw.layer;
  const emptyBytes: Uint8Array = new Uint8Array(0);
  state.steps = stepsOf(raw.steps, emptyBytes);
  state.failures = failuresOf(raw.failures);
  state.format = raw.format;
  state.text = raw.text;
  state.rows = rowsOf(raw.rows);
  state.lines = linesOf(raw.lines);
  state.note = raw.note;
  state.total = raw.total;
  state.loaded = raw.loaded;
  state.truncated = raw.truncated;
  state.canLoadAll = raw.canLoadAll;
  state.hardBlocked = raw.hardBlocked;
  state.chainText = raw.chainText;
  state.depthCapped = raw.depthCapped;
  state.verdict = raw.verdict;
  state.detectedType = raw.detectedType;
  return state;
}

function parseReply(text: string): FormatReply {
  const reply: FormatReply = new FormatReply();
  const raw: RawReply = JSON.parse(text) as RawReply;
  reply.ok = raw.ok;
  reply.errorCode = raw.errorCode;
  reply.errorMessage = raw.errorMessage;
  if (raw.state !== null) {
    reply.state = stateOf(raw.state);
  } else {
    reply.state = new FormatState();
    reply.state.note = raw.errorMessage;
  }
  return reply;
}

class FormatAsyncHub {
  private static pending: Map<string, (text: string) => void> = new Map<string, (text: string) => void>();
  private static seq: number = 0;
  private static bound: boolean = false;

  static nextId(): string {
    FormatAsyncHub.seq = FormatAsyncHub.seq + 1;
    return 'fmt-' + Date.now().toString() + '-' + FormatAsyncHub.seq.toString();
  }

  static ensureBound(): void {
    if (FormatAsyncHub.bound) {
      return;
    }
    FormatAsyncHub.bound = true;
    cjAsyncSetCallbackValue((requestId: string, result: string): void => {
      const callback: ((text: string) => void) | undefined = FormatAsyncHub.pending.get(requestId);
      if (callback !== undefined) {
        FormatAsyncHub.pending.delete(requestId);
        callback(result);
      }
    });
  }

  static sendRaw(requestId: string, start: () => string, timeoutMs: number): Promise<string> {
    FormatAsyncHub.ensureBound();
    return new Promise<string>((resolve: (text: string) => void) => {
      const timer: number = setTimeout(() => {
        FormatAsyncHub.pending.delete(requestId);
        resolve('');
      }, timeoutMs);
      FormatAsyncHub.pending.set(requestId, (text: string): void => {
        clearTimeout(timer);
        resolve(text);
      });
      start();
    });
  }

  static send(requestId: string, start: () => string, timeoutMs: number): Promise<FormatReply> {
    return FormatAsyncHub.sendRaw(requestId, start, timeoutMs).then((text: string): FormatReply => {
      if (text.length === 0) {
        const reply: FormatReply = new FormatReply();
        reply.errorCode = 'timeout';
        reply.errorMessage = '格式化请求超时';
        return reply;
      }
      return parseReply(text);
    });
  }
}

/** 异步打开整键格式：字节读取与解析都在引擎工作线程完成。 */
export function openFormat(requestId: string, sessionId: string, key: string, override: string,
  prefsJson: string, probeBytes: number, viewBytes: number, hardBytes: number, maxDepth: number,
  maxDecodeBytes: number): Promise<FormatReply> {
  return FormatAsyncHub.send(requestId, (): string => {
    return cjFormatOpenValue(requestId, sessionId, key, override, prefsJson, probeBytes, viewBytes,
      hardBytes, maxDepth, maxDecodeBytes);
  }, 20000);
}

export function switchFormat(requestId: string, format: string): Promise<FormatReply> {
  return FormatAsyncHub.send(requestId, (): string => cjFormatSwitchValue(requestId, format), 15000);
}

export function layerFormat(requestId: string, layer: number): Promise<FormatReply> {
  return FormatAsyncHub.send(requestId, (): string => cjFormatLayerValue(requestId, layer), 15000);
}

export function loadAllFormat(requestId: string): Promise<FormatReply> {
  return FormatAsyncHub.send(requestId, (): string => cjFormatLoadAllValue(requestId), 60000);
}

export function rememberFormat(requestId: string, scope: string): string {
  return cjFormatRememberValue(requestId, scope);
}

export function closeFormat(requestId: string): void {
  FormatAsyncHub.ensureBound();
  cjFormatCloseValue(requestId);
}

/** 单元格值渲染也走引擎，返回整屏 FormatState。 */
export function renderCellFormat(requestId: string, text: string, format: string,
  layer: number): Promise<FormatReply> {
  return FormatAsyncHub.send(requestId, (): string => {
    return cjFormatCellValue(requestId, text, format, layer);
  }, 20000);
}

interface RawSelfCheckItem {
  name: string;
  ok: boolean;
  detail: string;
}

interface RawSelfCheckReply {
  ok: boolean;
  items: RawSelfCheckItem[];
  errorCode: string;
  errorMessage: string;
}

export class FormatSelfCheckItem {
  name: string = '';
  ok: boolean = false;
  detail: string = '';
}

/** 离线格式化自检：引擎逐项返回通过/失败，单项失败不影响其余项。 */
export function runFormatSelfCheck(): Promise<FormatSelfCheckItem[]> {
  const requestId: string = FormatAsyncHub.nextId();
  return FormatAsyncHub.sendRaw(requestId, (): string => cjFormatSelfCheckValue(requestId), 20000)
    .then((text: string): FormatSelfCheckItem[] => {
      const out: FormatSelfCheckItem[] = [];
      if (text.length === 0) {
        return out;
      }
      const raw: RawSelfCheckReply = JSON.parse(text) as RawSelfCheckReply;
      for (let i: number = 0; i < raw.items.length; i++) {
        const item: FormatSelfCheckItem = new FormatSelfCheckItem();
        item.name = raw.items[i].name;
        item.ok = raw.items[i].ok;
        item.detail = raw.items[i].detail;
        out.push(item);
      }
      return out;
    });
}

/** 通用异步通道：与格式化共用 requestId → 回调映射，值页/元信息也走同一条路。 */
export function engineAsync(requestId: string, start: () => string, timeoutMs: number): Promise<string> {
  return FormatAsyncHub.sendRaw(requestId, start, timeoutMs);
}