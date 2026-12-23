/**
 * 内容格式化的公共模型。
 *
 * 设计上的核心分离：**候选（Candidate）**是对「这段字节可能是什么」的猜测，
 * **链路（ChainStep）**是对字节做过一次真正变换后的结果。两者不能合并——
 * 一个 base64 候选在解码失败时仍要出现在列表里（并标明不可用），
 * 而一条成功的链路层则必须拿着解码后的字节供用户逐层查看。
 */

/** 格式标识。界面用它做单选、记忆偏好，因此必须是稳定字符串。 */
export const F_TEXT: string = 'text';
export const F_JSON: string = 'json';
export const F_XML: string = 'xml';
export const F_HEX: string = 'hex';
export const F_BASE64: string = 'base64';
export const F_GZIP: string = 'gzip';
export const F_ZLIB: string = 'zlib';
export const F_PNG: string = 'png';
export const F_JPEG: string = 'jpeg';
export const F_PDF: string = 'pdf';
export const F_JWT: string = 'jwt';
export const F_URL: string = 'url';
export const F_TIMESTAMP: string = 'timestamp';
export const F_BINARY: string = 'binary';
export const F_ASCII: string = 'ascii';
export const F_UNICODE: string = 'unicode';
export const F_YAML: string = 'yaml';

/** 所有可手动切换的格式，界面据此区分「格式候选」与「值类型视图」。 */
export const KNOWN_FORMATS: string[] = [
  F_TEXT, F_JSON, F_XML, F_HEX, F_BASE64, F_GZIP, F_ZLIB,
  F_PNG, F_JPEG, F_PDF, F_JWT, F_URL, F_TIMESTAMP, F_BINARY
];

/** 候选的类别：决定它在列表里的位置与是否算「类型结论」。 */
export const KIND_TEXT: string = 'text';
export const KIND_STRUCT: string = 'structured';
export const KIND_BINARY: string = 'binary';
export const KIND_ENCODED: string = 'encoded';
/** 兜底视图（十六进制）。不算结论，任何输入都会有。 */
export const KIND_FALLBACK: string = 'fallback';

/**
 * 置信度阈值。
 *
 * 只有过线的候选才会被当成「系统判定为 X」写进提示条；线下的候选仍会出现在
 * 「其他视图」里让用户手动选。宁可不猜，也不要让用户以为自己看到的就是真相。
 */
export const CONFIDENT: number = 0.6;

/** 一次探测的候选。 */
export class Candidate {
  id: string;
  label: string;
  kind: string;
  /** 0..1。留两位小数即可，界面不需要假精确。 */
  confidence: number;
  /** 判定依据，解释「为什么认为是它」。 */
  note: string = '';
  /** 该视图对应的字节数（解码类为解码后的长度）。 */
  bytes: number = 0;
  /** 可作为解码链的一层。 */
  decoder: boolean = false;

  constructor(id: string, label: string, kind: string, confidence: number) {
    this.id = id;
    this.label = label;
    this.kind = kind;
    this.confidence = confidence;
  }

  confident(): boolean {
    return this.confidence >= CONFIDENT;
  }
}

/** 解码链路中的一层。`bytes` 是该层解码后的结果，任一层都可单独查看。 */
export class ChainStep {
  id: string;
  label: string;
  bytes: Uint8Array;
  note: string = '';
  /** 该层解码是否成功；失败时保留 `bytes` 为上一层的字节。 */
  ok: boolean = true;

  constructor(id: string, label: string, bytes: Uint8Array) {
    this.id = id;
    this.label = label;
    this.bytes = bytes;
  }
}

/** 解码失败记录：不塞进链路，避免用户以为「失败也是一层」。 */
export class ChainFailure {
  id: string = '';
  label: string = '';
  reason: string = '';

  constructor(id: string, label: string, reason: string) {
    this.id = id;
    this.label = label;
    this.reason = reason;
  }
}

/** 结构化视图的一行（JSON 树 / 十六进制行）。 */
export class FormatRow {
  id: string;
  /** 缩进层级，仅结构化视图使用。 */
  depth: number;
  label: string;
  value: string;
  /** 值的类别，界面据此上色：string/number/boolean/null/object/array。 */
  kind: string;

  constructor(id: string, depth: number, label: string, value: string, kind: string) {
    this.id = id;
    this.depth = depth;
    this.label = label;
    this.value = value;
    this.kind = kind;
  }
}

/** 富文本片段：一段文字 + 语义色角色。JSON / Hex / ASCII / Binary 共用。 */
export class RichSegment {
  text: string;
  role: string;

  constructor(text: string, role: string) {
    this.text = text;
    this.role = role;
  }
}

/** 带行号、缩进与折叠信息的一行。行号按完全展开后的结构编号。 */
export class RichLine {
  no: number;
  depth: number;
  path: string;
  /** 祖先容器路径；UI 据此判断该行是否被某个折叠节点隐藏。 */
  parents: string[];
  collapsible: boolean;
  /** 折叠时显示的成员数；-1 表示不可折叠。 */
  foldedCount: number;
  segments: RichSegment[];

  constructor(no: number, depth: number, path: string, parents: string[],
    collapsible: boolean, foldedCount: number, segments: RichSegment[]) {
    this.no = no;
    this.depth = depth;
    this.path = path;
    this.parents = parents;
    this.collapsible = collapsible;
    this.foldedCount = foldedCount;
    this.segments = segments;
  }

  text(): string {
    let out: string = '';
    for (let i: number = 0; i < this.segments.length; i++) {
      out += this.segments[i].text;
    }
    return out;
  }
}

/** 一个键的格式化结果。界面只读这一个对象，不必知道探测细节。 */
export class FormatState {
  key: string = '';
  /** 按置信度降序排列，兜底视图在最后。判定（bestCandidate/verdict）只看它。 */
  candidates: Candidate[] = [];
  /**
   * 候选栏的展示顺序：文本固定在最前，其余保持 candidates 的相对顺序。
   * 判定仍用 candidates——「判定为 JSON」不能因为把文本挪到前面就变成文本。
   */
  viewCandidates: Candidate[] = [];
  /** 当前展示的链路层索引：0 是原始字节，1 起是解码结果。 */
  layer: number = 0;
  /** 链路各层，`steps[0]` 恒为原值。 */
  steps: ChainStep[] = [];
  /** 解码失败但被尝试过的候选。 */
  failures: ChainFailure[] = [];
  /** 当前视图格式。 */
  format: string = F_TEXT;
  /** 单值视图正文（文本/十六进制/原始 base64）。 */
  text: string = '';
  /** 结构化视图的行。 */
  rows: FormatRow[] = [];
  /** 带行号与语法色的富文本行，值查看浮层优先使用它。 */
  lines: RichLine[] = [];
  note: string = '';
  /** 值的总字节数（来自 STRLEN），不是已加载字节数。 */
  total: number = 0;
  loaded: number = 0;
  truncated: boolean = false;
  canLoadAll: boolean = false;
  hardBlocked: boolean = false;
  /** 链路的人类可读形式：`base64 → gzip → JSON`。 */
  chainText: string = '';
  /** 达到解码层数上限。 */
  depthCapped: boolean = false;
  /** 已过线的判定，供提示条使用；空串表示没有结论。 */
  verdict: string = '';
  /**
   * 探测到的结构化类型（如 json），供顶部类型 chip 使用。
   * 只有 string/json 这类单值键、且探测结论过线时才填；空串表示沿用底层类型。
   */
  detectedType: string = '';
}

/** 置信度格式化为整数百分比，避免界面上出现 0.9732 这种噪声。 */
export function confidenceText(confidence: number): string {
  return Math.round(confidence * 100).toString() + '%';
}
