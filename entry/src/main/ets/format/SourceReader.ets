import { CangjieWireNode } from '../cj/CangjieBridge';
/**
 * 从 Redis 读取用于探测/展示的字节。
 *
 * 这一层唯一重要的事情是：**只发读命令**。探测一个值不应该在服务端留下任何痕迹，
 * 也不该为了「看看是不是 JSON」而把 100 MB 的字符串拉到手机上。
 * 因此：
 * - 头部探测固定 `STRLEN` + `GETRANGE 0 (probeBytes-1)`；
 * - 全量加载分块读取（512 KB/块），中途可取消，超硬上限直接拒绝且不发 `GETRANGE`；
 * - 所有发出的命令都记录在 `commands` 里，自检据此断言「没有写命令」。
 */

import type { BatchExecutor } from '../data/ValueReader';
import { bulkBytes, intOf, isError, errorText } from '../data/RespRead';
import { FormatLimits, formatBytes } from './Limits';

export class SourceChunk {
  key: string = '';
  bytes: Uint8Array = new Uint8Array(0);
  /** 服务端报告的完整长度（STRLEN）。 */
  total: number = 0;
  truncated: boolean = false;
  error: string = '';
  /** 本次读取实际发出的命令。 */
  commands: string[][] = [];

  loaded(): number {
    return this.bytes.length;
  }
}

/** 分块加载的进度与取消开关。界面把同一个对象传进来即可读进度、置取消。 */
export class LoadProgress {
  loaded: number = 0;
  total: number = 0;
  cancelled: boolean = false;

  percent(): number {
    if (this.total <= 0) {
      return 0;
    }
    const value: number = Math.round(this.loaded * 100 / this.total);
    return value > 100 ? 100 : value;
  }
}

const CHUNK: number = 512 * 1024;

function bytesOf(reply: CangjieWireNode | null): Uint8Array {
  return reply === null ? new Uint8Array(0) : bulkBytes(reply);
}

/** `intOf` 只接非空回复；这里统一把「没有回复」折成 -1，调用方按「未知长度」处理。 */
function lengthOf(reply: CangjieWireNode | null): number {
  return reply === null ? -1 : intOf(reply);
}

export class ValueSourceReader {
  private readonly executor: BatchExecutor;
  private readonly limits: FormatLimits;

  constructor(executor: BatchExecutor, limits: FormatLimits) {
    this.executor = executor;
    this.limits = limits;
  }

  /** 只读头部。命中上限时 `truncated=true`，调用方据此降低结构化解析的置信度。 */
  async head(key: string): Promise<SourceChunk> {
    return this.slice(key, this.limits.probeBytes);
  }

  /**
   * 读取一段用于展示的字节（默认 64 KB）。
   *
   * 与 `head` 是同一条命令形状，差别只在长度；单独留一个方法是为了让调用点
   * 说清意图——「这是一次探测」和「这是给用户看的」是两件事，
   * 只是恰好都从偏移 0 开始。
   */
  async slice(key: string, maxBytes: number): Promise<SourceChunk> {
    const chunk: SourceChunk = new SourceChunk();
    chunk.key = key;
    const commands: string[][] = [
      ['STRLEN', key],
      ['GETRANGE', key, '0', Math.max(0, maxBytes - 1).toString()]
    ];
    chunk.commands = commands;
    try {
      const replies: CangjieWireNode[] = await this.executor.executeBatch(commands, 8000);
      const lenReply: CangjieWireNode | null = replies.length > 0 ? replies[0] : null;
      if (lenReply !== null && isError(lenReply)) {
        chunk.error = errorText(lenReply);
        return chunk;
      }
      chunk.total = lengthOf(lenReply);
      const body: CangjieWireNode | null = replies.length > 1 ? replies[1] : null;
      if (body !== null && isError(body)) {
        chunk.error = errorText(body);
        return chunk;
      }
      chunk.bytes = bytesOf(body);
      chunk.truncated = chunk.total > chunk.bytes.length;
    } catch (err) {
      chunk.error = (err as Error).message;
    }
    return chunk;
  }

  /**
   * 全量加载。
   *
   * 先 `STRLEN` 再决定要不要读：超过硬上限时连第一块都不发，
   * 否则「拒绝加载」这件事本身就要先把几十兆搬过来。
   */
  async full(key: string, progress: LoadProgress | null): Promise<SourceChunk> {
    const chunk: SourceChunk = new SourceChunk();
    chunk.key = key;
    const lengthCommand: string[][] = [['STRLEN', key]];
    chunk.commands = lengthCommand;
    try {
      const lengthReply: CangjieWireNode[] = await this.executor.executeBatch(lengthCommand, 8000);
      const first: CangjieWireNode | null = lengthReply.length > 0 ? lengthReply[0] : null;
      if (first !== null && isError(first)) {
        chunk.error = errorText(first);
        return chunk;
      }
      const total: number = lengthOf(first);
      chunk.total = total;
      if (progress !== null) {
        progress.total = total;
      }
      if (total > this.limits.hardBytes) {
        chunk.error = '值体积 ' + formatBytes(total) + ' 超过安全上限 ' +
          formatBytes(this.limits.hardBytes) + '，已拒绝全量加载';
        return chunk;
      }
      if (total <= 0) {
        chunk.bytes = new Uint8Array(0);
        return chunk;
      }
      const buffer: Uint8Array = new Uint8Array(total);
      let offset: number = 0;
      while (offset < total) {
        if (progress !== null && progress.cancelled) {
          chunk.error = '已取消加载';
          return chunk;
        }
        const stop: number = Math.min(offset + CHUNK, total) - 1;
        const commands: string[][] = [['GETRANGE', key, offset.toString(), stop.toString()]];
        chunk.commands.push(commands[0]);
        const replies: CangjieWireNode[] = await this.executor.executeBatch(commands, 15000);
        const reply: CangjieWireNode | null = replies.length > 0 ? replies[0] : null;
        if (reply !== null && isError(reply)) {
          chunk.error = errorText(reply);
          return chunk;
        }
        const part: Uint8Array = bytesOf(reply);
        if (part.length === 0) {
          // 服务端长度与实际不一致（并发写短了）：按已读部分收尾，不假装读全
          chunk.bytes = buffer.slice(0, offset);
          chunk.total = total;
          chunk.truncated = true;
          return chunk;
        }
        buffer.set(part, offset);
        offset += part.length;
        if (progress !== null) {
          progress.loaded = offset;
        }
      }
      chunk.bytes = buffer;
      chunk.total = total;
      chunk.truncated = offset < total;
    } catch (err) {
      chunk.error = (err as Error).message;
    }
    return chunk;
  }
}
