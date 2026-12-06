/**
 * 递归解码链路。
 *
 * 「base64 里套 gzip，gzip 里是 JSON」在配置中心、消息队列的载荷里非常常见。
 * 用户要看到的是最终内容，但排查时又需要知道中间经过了哪几步——所以链路既是
 * 一份结果（最后一层的字节），也是一份证据（每一层的字节都留着，可单独查看）。
 *
 * 三条边界：
 * - 层数上限（默认 3）：防止 base64 套 base64 自我循环；
 * - 输出上限：解压炸弹在这里被挡住，而不是等到 OOM；
 * - 单层失败不影响链路：记入 `failures` 后继续尝试其它解码器，上一层结果保留。
 */

import { Candidate, ChainFailure, ChainStep, F_BASE64, F_GZIP, F_ZLIB } from './FormatTypes';
import { ProbePipeline } from './Probe';
import { base64Decode, Base64Result } from './Base64';
import { gunzip, zlibInflate, InflateResult } from './Inflate';

export class ChainResult {
  /** `steps[0]` 恒为原值。 */
  steps: ChainStep[] = [];
  failures: ChainFailure[] = [];
  /** 还有可解码的候选，但层数已达上限。 */
  depthCapped: boolean = false;
}

class DecodedBytes {
  ok: boolean = false;
  bytes: Uint8Array = new Uint8Array(0);
  note: string = '';
  error: string = '';
}

export function stepLabel(id: string): string {
  if (id === F_BASE64) {
    return 'Base64 解码';
  }
  if (id === F_GZIP) {
    return 'gzip 解压';
  }
  if (id === F_ZLIB) {
    return 'zlib 解压';
  }
  return id;
}

function decodeOnce(id: string, bytes: Uint8Array, limit: number): DecodedBytes {
  const out: DecodedBytes = new DecodedBytes();
  if (id === F_BASE64) {
    const decoded: Base64Result = base64Decode(utf8Of(bytes));
    if (!decoded.ok) {
      out.error = decoded.error;
      return out;
    }
    out.ok = true;
    out.bytes = decoded.bytes;
    out.note = '解码后 ' + decoded.bytes.length.toString() + ' 字节';
    return out;
  }
  if (id === F_GZIP) {
    const inflated: InflateResult = gunzip(bytes, limit);
    if (!inflated.ok) {
      out.error = inflated.error;
      return out;
    }
    out.ok = true;
    out.bytes = inflated.bytes;
    out.note = inflated.compressed.toString() + ' → ' + inflated.bytes.length.toString() +
      ' 字节，' + inflated.note;
    return out;
  }
  if (id === F_ZLIB) {
    const inflated: InflateResult = zlibInflate(bytes, limit);
    if (!inflated.ok) {
      out.error = inflated.error;
      return out;
    }
    out.ok = true;
    out.bytes = inflated.bytes;
    out.note = inflated.compressed.toString() + ' → ' + inflated.bytes.length.toString() +
      ' 字节，' + inflated.note;
    return out;
  }
  out.error = '未知解码器 ' + id;
  return out;
}

/** base64 的输入必须是文本，这里只做一次宽松的 UTF-8 还原。 */
function utf8Of(bytes: Uint8Array): string {
  let out: string = '';
  for (let i: number = 0; i < bytes.length; i++) {
    out += String.fromCharCode(bytes[i]);
  }
  return out;
}

export class DecodeChain {
  private readonly maxDepth: number;
  private readonly maxBytes: number;
  private readonly pipeline: ProbePipeline = new ProbePipeline();

  constructor(maxDepth: number, maxBytes: number) {
    this.maxDepth = maxDepth;
    this.maxBytes = maxBytes;
  }

  run(head: Uint8Array): ChainResult {
    const result: ChainResult = new ChainResult();
    result.steps.push(new ChainStep('raw', '文本', head));
    // 只记录「在当前这层失败过的解码器」：base64 套 base64 是合法链路，
    // 用一个全局 tried 会把第二层直接挡掉
    let tried: string[] = [];
    let current: Uint8Array = head;
    let decodes: number = 0;

    while (true) {
      const candidates: Candidate[] = this.pipeline.probe(current, false);
      let next: Candidate | null = null;
      for (let i: number = 0; i < candidates.length; i++) {
        const candidate: Candidate = candidates[i];
        if (candidate.decoder && candidate.confident() && tried.indexOf(candidate.id) < 0) {
          next = candidate;
          break;
        }
      }
      if (next === null) {
        break;
      }
      if (decodes >= this.maxDepth) {
        result.depthCapped = true;
        break;
      }
      tried.push(next.id);
      const decoded: DecodedBytes = decodeOnce(next.id, current, this.maxBytes);
      if (!decoded.ok) {
        result.failures.push(new ChainFailure(next.id, stepLabel(next.id), decoded.error));
        continue;
      }
      if (decoded.bytes.length === 0) {
        result.failures.push(new ChainFailure(next.id, stepLabel(next.id), '解码结果为空'));
        continue;
      }
      tried = [];
      current = decoded.bytes;
      const step: ChainStep = new ChainStep(next.id, stepLabel(next.id), current);
      step.note = decoded.note;
      result.steps.push(step);
      decodes += 1;
    }
    return result;
  }
}
