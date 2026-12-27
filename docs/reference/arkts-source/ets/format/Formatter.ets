/**
 * 格式化控制器（ArkTS 薄适配）。
 *
 * 真正的探测、解码链、富文本行生成都在仓颉引擎工作线程完成；这里只负责：
 * - 生成请求标识、把当前阈值与偏好序列化给引擎；
 * - 用递增序号隔离过期结果（快速连续切换时旧结果不得覆盖新结果）；
 * - 把引擎返回的整屏 FormatState 原样交给界面。
 *
 * 视图切换与选层只读引擎内缓存的字节，不会产生任何 Redis 命令。
 */

import { FormatLimits } from './Limits';
import { LoadProgress } from './SourceReader';
import { FormatState } from './FormatTypes';
import { ViewPreferences } from './ViewPreferences';
import {
  closeFormat, FormatReply, layerFormat, loadAllFormat, openFormat, rememberFormat, switchFormat
} from './FormatEngine';

/** 键前缀：截到最后一个 `:` 或 `/`（含分隔符）。 */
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

function raise(reply: FormatReply): FormatState {
  if (!reply.ok && reply.state.note.length === 0) {
    throw new Error(reply.errorMessage.length > 0 ? reply.errorMessage : reply.errorCode);
  }
  return reply.state;
}

export class FormatController {
  private readonly sessionId: string;
  private readonly limits: FormatLimits;
  private readonly prefs: ViewPreferences;
  private requestId: string = '';
  private seq: number = 0;
  private current: FormatState = new FormatState();

  constructor(sessionId: string, limits: FormatLimits, prefs: ViewPreferences) {
    this.sessionId = sessionId;
    this.limits = limits;
    this.prefs = prefs;
  }

  async open(key: string, override: string): Promise<FormatState> {
    this.close();
    this.requestId = 'fmt-' + Date.now().toString() + '-' + Math.random().toString(36).substring(2);
    const ticket: number = ++this.seq;
    const reply: FormatReply = await openFormat(this.requestId, this.sessionId, key, override,
      this.prefs.toJson(), this.limits.probeBytes, this.limits.viewBytes, this.limits.hardBytes,
      this.limits.maxDecodeDepth, this.limits.maxDecodeBytes);
    const state: FormatState = raise(reply);
    if (ticket === this.seq) {
      this.current = state;
    }
    return this.current;
  }

  /** 用户切换格式：只改本地渲染，不发命令。 */
  async switchTo(formatId: string): Promise<FormatState> {
    if (this.requestId.length === 0) {
      return this.current;
    }
    const ticket: number = ++this.seq;
    const reply: FormatReply = await switchFormat(this.requestId, formatId);
    const state: FormatState = raise(reply);
    if (ticket === this.seq) {
      this.current = state;
    }
    return this.current;
  }

  /** 用户切到链路某一层：同样只读本地字节。 */
  async selectLayer(layer: number): Promise<FormatState> {
    if (this.requestId.length === 0) {
      return this.current;
    }
    const ticket: number = ++this.seq;
    const reply: FormatReply = await layerFormat(this.requestId, layer);
    const state: FormatState = raise(reply);
    if (ticket === this.seq) {
      this.current = state;
    }
    return this.current;
  }

  /** 记住当前格式。`scope` 为 `prefix` 时记到键前缀上。 */
  async remember(scope: string): Promise<string> {
    if (this.requestId.length === 0) {
      return '当前没有可记忆的格式';
    }
    return rememberFormat(this.requestId, scope);
  }

  /** 全量加载：重新对完整字节跑一遍链路，再返回新视图。 */
  async loadAll(progress: LoadProgress): Promise<FormatState> {
    if (this.requestId.length === 0) {
      return this.current;
    }
    const ticket: number = ++this.seq;
    const reply: FormatReply = await loadAllFormat(this.requestId);
    const state: FormatState = raise(reply);
    progress.total = state.total;
    progress.loaded = state.loaded;
    if (ticket === this.seq) {
      this.current = state;
    }
    return this.current;
  }

  currentState(): FormatState {
    return this.current;
  }

  close(): void {
    if (this.requestId.length > 0) {
      closeFormat(this.requestId);
      this.requestId = '';
    }
  }
}
