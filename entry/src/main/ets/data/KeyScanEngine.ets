/**
 * 键扫描的异步出口。
 *
 * SCAN 与 TYPE/TTL 的编排在仓颉引擎内完成，这里只负责投递请求并把返回的
 * JSON 还原成行模型。必须走异步通道：同步封装会阻塞 UI 线程直到整页元数据
 * 回来，在十万键的真库上实测超过 4 秒，直接触发「应用无响应」。
 */

import { engineAsync, nextRequestId } from '../cj/EngineAsync';
import { cjKeyScanPageAsyncValue, cjValueKeyMetaAsyncValue } from '../cj/CangjieBridge';

export class ScanPage {
  ok: boolean = false;
  cursor: string = '0';
  keys: string[] = [];
  errorCode: string = '';
  errorMessage: string = '';
}

export class ScanKeyMeta {
  key: string = '';
  type: string = 'string';
  ttl: number = -1;
}

interface RawScanPage {
  ok: boolean;
  cursor?: string;
  keys?: string[];
  errorCode?: string;
  errorMessage?: string;
}

interface RawMetaItem {
  key: string;
  type: string;
  ttl: number;
}

interface RawMetaPage {
  ok: boolean;
  items?: RawMetaItem[];
  errorCode?: string;
  errorMessage?: string;
}

export async function scanKeyPage(sessionId: string, cursor: string, count: number,
  pattern: string, timeoutMs: number): Promise<ScanPage> {
  const requestId: string = nextRequestId('keyscan');
  const text: string = await engineAsync(requestId,
    (): string => cjKeyScanPageAsyncValue(requestId, sessionId, cursor, count, pattern, timeoutMs),
    timeoutMs + 1000);
  const page: ScanPage = new ScanPage();
  if (text.length === 0) {
    page.errorCode = 'timeout';
    page.errorMessage = '扫描请求超时';
    return page;
  }
  const raw: RawScanPage = JSON.parse(text) as RawScanPage;
  page.ok = raw.ok === true;
  page.cursor = raw.cursor === undefined ? '0' : raw.cursor;
  page.keys = raw.keys === undefined ? [] : raw.keys;
  page.errorCode = raw.errorCode === undefined ? '' : raw.errorCode;
  page.errorMessage = raw.errorMessage === undefined ? '' : raw.errorMessage;
  return page;
}

export async function readKeyMeta(sessionId: string, keys: string[],
  timeoutMs: number): Promise<ScanKeyMeta[]> {
  if (keys.length === 0) {
    return [];
  }
  const requestId: string = nextRequestId('keymeta');
  const text: string = await engineAsync(requestId,
    (): string => cjValueKeyMetaAsyncValue(requestId, sessionId, keys, timeoutMs),
    timeoutMs + 1000);
  if (text.length === 0) {
    throw new Error('键元信息请求超时');
  }
  const raw: RawMetaPage = JSON.parse(text) as RawMetaPage;
  if (raw.ok !== true || raw.items === undefined) {
    const detail: string = raw.errorMessage === undefined ? '键元信息读取失败' : raw.errorMessage;
    throw new Error('仓颉 TYPE/TTL 失败：' + detail);
  }
  const out: ScanKeyMeta[] = [];
  for (let i: number = 0; i < raw.items.length; i++) {
    const item: RawMetaItem = raw.items[i];
    const meta: ScanKeyMeta = new ScanKeyMeta();
    meta.key = item.key;
    meta.type = item.type.length > 0 ? item.type : 'string';
    meta.ttl = item.ttl;
    out.push(meta);
  }
  return out;
}
