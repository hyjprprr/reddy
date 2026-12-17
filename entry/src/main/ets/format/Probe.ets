import { utf8Encode, utf8Decode, hasInvalidUtf8 } from '../common/utils/Utf8Text';
/**
 * 探测管线。
 *
 * 输入只有值的头部字节（默认 ≤ 4 KB），输出一组按置信度排序的候选。
 * 三条约束贯穿全文件：
 *
 * 1) **不猜**。只有解析成功才给高置信度；解析失败仍列出候选但压到 0.3 以下，
 *    并写清失败原因。用户看到「JSON 40%」比看到「无效 JSON」更困惑。
 * 2) **兜底恒在**。任何输入都至少有十六进制视图，因此界面永远有东西可画。
 * 3) **只做只读判断**。这里不碰网络、不碰服务端，纯字节进纯候选出。
 */

import {
  Candidate, KIND_BINARY, KIND_ENCODED, KIND_FALLBACK, KIND_STRUCT, KIND_TEXT,
  F_TEXT, F_JSON, F_XML, F_HEX, F_BASE64, F_JWT, F_URL, F_TIMESTAMP, F_BINARY
} from './FormatTypes';
import {
  magicId, magicLabel, M_GZIP, M_ZLIB, M_PNG, M_JPEG, M_PDF,
  checkXml, inspectJwt, isUrl, timestampNote, JwtParts, XmlCheck
} from './Magic';
import { isBase64Text, base64Decode, Base64Result } from './Base64';
import { parseJson, JsonParseResult, unwrapJsonString } from './JsonTree';
import { hexPreview, printableRatio } from './Hex';

/** 控制字符与非法 UTF-8 判定：与数据层的 `Detect.looksBinary` 同义，但本层不依赖 data/。 */
export function looksBinary(bytes: Uint8Array): boolean {
  for (let i: number = 0; i < bytes.length; i++) {
    const b: number = bytes[i];
    if (b === 0 || b < 9 || (b > 13 && b < 32) || b === 127) {
      return true;
    }
  }
  return hasInvalidUtf8(bytes);
}

function rankOf(kind: string): number {
  if (kind === KIND_STRUCT) {
    return 0;
  }
  if (kind === KIND_ENCODED) {
    return 1;
  }
  if (kind === KIND_BINARY) {
    return 2;
  }
  if (kind === KIND_TEXT) {
    return 3;
  }
  return 4;
}

function stripBom(text: string): string {
  return text.length > 0 && text.charCodeAt(0) === 0xfeff ? text.substring(1) : text;
}

export class ProbePipeline {
  /**
   * @param bytes 值头部字节（可能被 `probeBytes` 截断）
   * @param truncated 头部是否被截断。截断会显著降低结构化解析的可信度：
   *        一个被切断的 JSON 一定解析失败，不能因此断定「它不是 JSON」。
   */
  probe(bytes: Uint8Array, truncated: boolean): Candidate[] {
    const candidates: Candidate[] = [];
    if (bytes.length === 0) {
      const empty: Candidate = new Candidate(F_HEX, '十六进制', KIND_FALLBACK, 0);
      empty.note = '值为空';
      candidates.push(empty);
      return candidates;
    }

    const magic: string = magicId(bytes);
    const binary: boolean = looksBinary(bytes);
    const text: string = binary ? '' : utf8Decode(bytes);
    // 有些客户端会把 BOM 一起写进去；不剥掉的话 `{` 前面多一个不可见字符，JSON 就被判成文本
    const trimmed: string = stripBom(text).trim();

    // ---- 魔数：命中即高置信度，且不再对二进制内容做文本类猜测 ----
    if (magic === M_GZIP || magic === M_ZLIB) {
      const candidate: Candidate = new Candidate(
        magic, magicLabel(magic), KIND_ENCODED, magic === M_GZIP ? 0.99 : 0.92);
      candidate.note = '魔数 ' + hexPreview(bytes, 4);
      candidate.decoder = true;
      candidates.push(candidate);
    } else if (magic === M_PNG || magic === M_JPEG || magic === M_PDF) {
      const candidate: Candidate = new Candidate(
        magic, magicLabel(magic), KIND_BINARY, 1.0);
      candidate.note = '魔数 ' + hexPreview(bytes, 8) + '，按十六进制查看';
      candidates.push(candidate);
    }

    if (!binary && trimmed.length > 0) {
      if (magic.length === 0) {
        this.probeText(trimmed, bytes, truncated, candidates);
      }
    }

    if (magic.length === 0) {
      if (binary) {
        const bin: Candidate = new Candidate(F_BINARY, '二进制', KIND_BINARY, 0.55);
        bin.note = '含控制字节，未匹配已知魔数';
        candidates.push(bin);
      } else {
        const plain: Candidate = new Candidate(F_TEXT, '文本', KIND_TEXT, 0.5);
        plain.note = '可打印文本，未匹配结构化格式';
        candidates.push(plain);
      }
    }

    const hex: Candidate = new Candidate(F_HEX, '十六进制', KIND_FALLBACK, 0.05);
    hex.note = '按 ' + bytes.length.toString() + ' 字节展示';
    candidates.push(hex);

    candidates.sort((a: Candidate, b: Candidate): number => {
      if (b.confidence !== a.confidence) {
        return b.confidence - a.confidence;
      }
      return rankOf(a.kind) - rankOf(b.kind);
    });
    return candidates;
  }

  /** 文本类信号。顺序有意为之：结构化格式先判，轻量识别其次，base64 最后。 */
  private probeText(trimmed: string, bytes: Uint8Array, truncated: boolean,
    candidates: Candidate[]): void {
    const head: string = trimmed.charAt(0);

    if (head === '{' || head === '[') {
      const parsed: JsonParseResult = parseJson(trimmed);
      const candidate: Candidate = new Candidate(F_JSON, 'JSON', KIND_STRUCT, 0);
      if (parsed.ok) {
        candidate.confidence = 0.98;
        candidate.note = parsed.top === 'object'
          ? '解析成功，对象 ' + parsed.node.size().toString() + ' 个字段'
          : '解析成功，数组 ' + parsed.node.size().toString() + ' 项';
        candidate.bytes = bytes.length;
      } else {
        candidate.confidence = 0.3;
        candidate.note = (truncated ? '头部被截断，' : '') + '解析失败：' + parsed.error;
      }
      candidates.push(candidate);
    } else if (head === '"') {
      // 值整体被写成 JSON 字符串字面量：`"{\"a\":1}"`。
      // 客户端常把对象 JSON.stringify 后再存进 string 键，字节以 `"` 开头，
      // 上面按 `{`/`[` 判定的分支进不来，界面就只剩「文本」。
      // 解开这一层，只有解出来仍是合法对象/数组才认；`"hello"` 不会被误判。
      const unwrapped: JsonParseResult | null = unwrapJsonString(trimmed);
      if (unwrapped !== null) {
        const candidate: Candidate = new Candidate(F_JSON, 'JSON', KIND_STRUCT, 0.96);
        candidate.note = 'JSON 字符串解包，' +
          (unwrapped.top === 'object'
            ? '对象 ' + unwrapped.node.size().toString() + ' 个字段'
            : '数组 ' + unwrapped.node.size().toString() + ' 项');
        candidate.bytes = bytes.length;
        candidates.push(candidate);
      }
    }

    if (head === '<') {
      const check: XmlCheck = checkXml(trimmed);
      const candidate: Candidate = new Candidate(F_XML, 'XML', KIND_STRUCT, 0);
      if (check.ok) {
        candidate.confidence = check.confidence;
        candidate.note = '根元素 <' + check.root + '>，' + check.elements.toString() + ' 个标签';
      } else {
        candidate.confidence = 0.25;
        candidate.note = (truncated ? '头部被截断，' : '') + '结构不完整：' + check.error;
      }
      candidates.push(candidate);
    }

    const jwt: JwtParts = inspectJwt(trimmed);
    if (jwt.valid) {
      const candidate: Candidate = new Candidate(F_JWT, 'JWT', KIND_STRUCT, 0.95);
      candidate.note = jwt.note;
      candidate.bytes = bytes.length;
      candidates.push(candidate);
    }

    if (isUrl(trimmed)) {
      const candidate: Candidate = new Candidate(F_URL, 'URL', KIND_TEXT, 0.9);
      candidate.note = '单行链接，' + trimmed.length.toString() + ' 字符';
      candidates.push(candidate);
    }

    const stamp: string = timestampNote(trimmed);
    if (stamp.length > 0) {
      const candidate: Candidate = new Candidate(F_TIMESTAMP, '时间戳', KIND_TEXT, 0.85);
      candidate.note = stamp;
      candidates.push(candidate);
    }

    if (isBase64Text(trimmed, false)) {
      this.probeBase64(trimmed, candidates);
    }
  }

  /**
   * base64 判定。
   *
   * 字符集合法只说明「可能是 base64」——`test`、`aaaa` 这类普通单词同样合法。
   * 因此必须解码后看内容：解出已知魔数或可读文本才算数，
   * 解出随机二进制则只列候选、不判定，避免把短单词误标成编码数据。
   */
  private probeBase64(trimmed: string, candidates: Candidate[]): void {
    const decoded: Base64Result = base64Decode(trimmed);
    if (!decoded.ok || decoded.bytes.length === 0) {
      return;
    }
    const candidate: Candidate = new Candidate(F_BASE64, 'Base64', KIND_ENCODED, 0);
    candidate.bytes = decoded.bytes.length;
    candidate.decoder = true;
    const innerMagic: string = magicId(decoded.bytes);
    if (innerMagic.length > 0) {
      candidate.confidence = 0.9;
      candidate.note = '解码后是 ' + magicLabel(innerMagic) + '（' +
        decoded.bytes.length.toString() + ' 字节）';
      candidates.push(candidate);
      return;
    }
    if (!looksBinary(decoded.bytes) && printableRatio(decoded.bytes) >= 0.9) {
      const inner: string = utf8Decode(decoded.bytes).trim();
      candidate.confidence = 0.78;
      candidate.note = '解码后为 ' + decoded.bytes.length.toString() + ' 字节' +
        (inner.startsWith('{') || inner.startsWith('[') ? '，内容像 JSON' : '文本');
      candidates.push(candidate);
      return;
    }
    candidate.confidence = 0.3;
    candidate.note = '字符集合法，但解码结果不是文本';
    candidates.push(candidate);
  }
}

/**
 * 候选栏的展示顺序：文本固定在最前，其余保持探测顺序。
 *
 * 只用于界面排列，不参与判定——`bestCandidate` 仍取 candidates[0]，
 * 所以「判定为 JSON（96%）」不会因为把文本挪到前面就退化成文本。
 * 用户要的是「默认看文本、JSON 是一个可点入口」，文本排在第一个
 * 正好对应这个预期；十六进制兜底天然留在最后。
 */
export function displayOrder(candidates: Candidate[]): Candidate[] {
  const ordered: Candidate[] = [];
  for (let i: number = 0; i < candidates.length; i++) {
    if (candidates[i].id === F_TEXT) {
      ordered.push(candidates[i]);
    }
  }
  for (let i: number = 0; i < candidates.length; i++) {
    if (candidates[i].id !== F_TEXT) {
      ordered.push(candidates[i]);
    }
  }
  return ordered;
}

/** 最高置信度的候选；空输入时返回兜底项。 */
export function bestCandidate(candidates: Candidate[]): Candidate {
  if (candidates.length === 0) {
    return new Candidate(F_HEX, '十六进制', KIND_FALLBACK, 0);
  }
  return candidates[0];
}

/** 是否有候选过了置信度线。 */
export function hasVerdict(candidates: Candidate[]): boolean {
  for (let i: number = 0; i < candidates.length; i++) {
    if (candidates[i].confident() && candidates[i].kind !== KIND_FALLBACK) {
      return true;
    }
  }
  return false;
}

/** 提示条文案：`判定为 JSON（98%）`，没有结论时返回空串。 */
export function verdictText(candidates: Candidate[]): string {
  if (candidates.length === 0) {
    return '';
  }
  const best: Candidate = candidates[0];
  if (best.kind === KIND_FALLBACK || !best.confident()) {
    return '';
  }
  return '判定为 ' + best.label + '（' + Math.round(best.confidence * 100).toString() + '%）';
}
