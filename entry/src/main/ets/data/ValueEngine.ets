/**
 * 值页/键元信息的异步出口。
 *
 * 命令编排、类型判定与解码全部在仓颉引擎内完成；这里只负责把 ArkTS 的
 * KeyMeta / PageRequest 摊平成桥参数，并把返回 JSON 还原成现有 UI 模型。
 * 同一会话的请求用 requestId 隔离，过期结果由调用方按序号丢弃。
 */

import { KeyMeta, PageRequest, ValueRow, ValueView } from '../data/DataTypes';
import { engineAsync } from '../format/FormatEngine';
import { cjSessionSelectValue, cjValueMetaValue, cjValuePageValue } from '../cj/CangjieBridge';

interface RawMeta {
  key: string;
  rawType: string;
  type: string;
  encoding: string;
  ttl: number;
  size: number;
  sizeKind: string;
  sizeSource: string;
  exists: boolean;
  suggestGeo: boolean;
}

interface RawMetaReply {
  ok: boolean;
  items?: RawMeta[];
  errorCode?: string;
  errorMessage?: string;
}

interface RawRow {
  id: string;
  cells: string[];
  editable: boolean;
}

interface RawView {
  type: string;
  label: string;
  columns: string[];
  rows: RawRow[];
  text: string;
  cursor: string;
  hasMore: boolean;
  total: number;
  truncated: boolean;
  note: string;
}

interface RawSelectReply {
  ok: boolean;
  success: boolean;
  errorCode?: string;
  errorMessage?: string;
}

interface RawPageReply {
  ok: boolean;
  view?: RawView;
  errorCode?: string;
  errorMessage?: string;
}

export class ValueEngine {
  private static seq: number = 0;

  private static nextId(): string {
    ValueEngine.seq = ValueEngine.seq + 1;
    return 'val-' + Date.now().toString() + '-' + ValueEngine.seq.toString();
  }

  static async readMeta(sessionId: string, hasJson: boolean, keys: string[]): Promise<KeyMeta[]> {
    const requestId: string = ValueEngine.nextId();
    const text: string = await engineAsync(requestId,
      (): string => cjValueMetaValue(requestId, sessionId, keys, hasJson), 15000);
    if (text.length === 0) {
      throw new Error('键元信息请求超时');
    }
    const raw: RawMetaReply = JSON.parse(text) as RawMetaReply;
    if (raw.ok !== true || raw.items === undefined) {
      throw new Error(raw.errorMessage === undefined ? '键元信息读取失败' : raw.errorMessage);
    }
    const out: KeyMeta[] = [];
    for (let i: number = 0; i < raw.items.length; i++) {
      const item: RawMeta = raw.items[i];
      const meta: KeyMeta = new KeyMeta();
      meta.key = item.key;
      meta.rawType = item.rawType;
      meta.type = item.type;
      meta.encoding = item.encoding;
      meta.ttl = item.ttl;
      meta.size = item.size;
      meta.sizeKind = item.sizeKind;
      meta.sizeSource = item.sizeSource;
      meta.exists = item.exists;
      meta.suggestGeo = item.suggestGeo;
      out.push(meta);
    }
    return out;
  }

  static async readPage(sessionId: string, hasJson: boolean, meta: KeyMeta, page: PageRequest,
    override: string): Promise<ValueView> {
    const requestId: string = ValueEngine.nextId();
    const text: string = await engineAsync(requestId,
      (): string => cjValuePageValue(requestId, sessionId, hasJson, meta.key, meta.rawType, meta.type,
        meta.encoding, page.cursor, page.offset, page.limit, page.match, page.order, page.desc, override),
      20000);
    if (text.length === 0) {
      throw new Error('值读取请求超时');
    }
    const raw: RawPageReply = JSON.parse(text) as RawPageReply;
    if (raw.ok !== true || raw.view === undefined) {
      throw new Error(raw.errorMessage === undefined ? '值读取失败' : raw.errorMessage);
    }
    return ValueEngine.viewOf(raw.view);
  }

  /** 执行 SELECT 并只认 +OK：失败时界面保持原状，不假装切过去。 */
  static async select(sessionId: string, db: number): Promise<boolean> {
    const requestId: string = ValueEngine.nextId();
    const text: string = await engineAsync(requestId,
      (): string => cjSessionSelectValue(requestId, sessionId, db), 8000);
    if (text.length === 0) {
      throw new Error("切换库请求超时");
    }
    const raw: RawSelectReply = JSON.parse(text) as RawSelectReply;
    if (raw.ok !== true) {
      throw new Error(raw.errorMessage === undefined ? "切换库失败" : raw.errorMessage);
    }
    return raw.success === true;
  }

  private static viewOf(raw: RawView): ValueView {
    const view: ValueView = new ValueView();
    view.type = raw.type;
    view.label = raw.label;
    const columns: string[] = [];
    for (let i: number = 0; i < raw.columns.length; i++) {
      columns.push(raw.columns[i]);
    }
    view.columns = columns;
    const rows: ValueRow[] = [];
    for (let r: number = 0; r < raw.rows.length; r++) {
      const item: RawRow = raw.rows[r];
      const cells: string[] = [];
      for (let c: number = 0; c < item.cells.length; c++) {
        cells.push(item.cells[c]);
      }
      rows.push(new ValueRow(item.id, cells, item.editable));
    }
    view.rows = rows;
    view.text = raw.text;
    view.cursor = raw.cursor;
    view.hasMore = raw.hasMore;
    view.total = raw.total;
    view.truncated = raw.truncated;
    view.note = raw.note;
    return view;
  }
}
