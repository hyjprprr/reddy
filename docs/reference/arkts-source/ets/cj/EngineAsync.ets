import { cjAsyncSetCallbackValue } from './CangjieBridge';

/**
 * 仓颉工作线程计算 → 主线程回调的通用异步通道。
 *
 * 各域适配器只负责把参数摊平成桥接参数并解析返回 JSON；requestId 的唯一性、
 * 回调和超时的配对以及「超时返回空串」的约定都收敛在这里，避免每个域各写一套。
 */
class EngineAsyncHub {
  private static pending: Map<string, (text: string) => void> = new Map<string, (text: string) => void>();
  private static seq: number = 0;
  private static bound: boolean = false;

  static nextId(prefix: string): string {
    EngineAsyncHub.seq = EngineAsyncHub.seq + 1;
    return prefix + '-' + Date.now().toString() + '-' + EngineAsyncHub.seq.toString();
  }

  static ensureBound(): void {
    if (EngineAsyncHub.bound) {
      return;
    }
    EngineAsyncHub.bound = true;
    cjAsyncSetCallbackValue((requestId: string, result: string): void => {
      const callback: ((text: string) => void) | undefined = EngineAsyncHub.pending.get(requestId);
      if (callback !== undefined) {
        EngineAsyncHub.pending.delete(requestId);
        callback(result);
      }
    });
  }

  static sendRaw(requestId: string, start: () => string, timeoutMs: number): Promise<string> {
    EngineAsyncHub.ensureBound();
    return new Promise<string>((resolve: (text: string) => void) => {
      const timer: number = setTimeout(() => {
        EngineAsyncHub.pending.delete(requestId);
        resolve('');
      }, timeoutMs);
      EngineAsyncHub.pending.set(requestId, (text: string): void => {
        clearTimeout(timer);
        resolve(text);
      });
      start();
    });
  }
}

export function nextRequestId(prefix: string): string {
  return EngineAsyncHub.nextId(prefix);
}

export function ensureAsyncBound(): void {
  EngineAsyncHub.ensureBound();
}

/**
 * 发起一次异步引擎调用。超时返回空串，由调用方决定降级文案。
 */
export function engineAsync(requestId: string, start: () => string, timeoutMs: number): Promise<string> {
  return EngineAsyncHub.sendRaw(requestId, start, timeoutMs);
}
