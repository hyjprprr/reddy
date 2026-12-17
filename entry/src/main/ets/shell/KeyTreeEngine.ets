/**
 * 键树异步预计算出口。
 *
 * 目录折叠/展开后，由引擎把「全部键 + 展开路径」摊成可见行；ArkTS 只把
 * 结果写入 TreeDataSource。这样每次点击目录不再在 build 线程重建整棵树。
 */

import { KeyRow } from './KeyListModel';
import { TREE_ROW_GROUP, TREE_ROW_KEY, TreeRow } from './KeyTree';
import { engineAsync } from '../format/FormatEngine';
import { cjKeyTreeFlatValue } from '../cj/CangjieBridge';

interface RawTreeRow {
  kind: string;
  label: string;
  fullKey: string;
  path: string;
  depth: number;
  count: number;
}

interface RawTreeReply {
  ok: boolean;
  rows?: RawTreeRow[];
  errorCode?: string;
  errorMessage?: string;
}

export class KeyTreeEngine {
  private static seq: number = 0;

  private static nextId(): string {
    KeyTreeEngine.seq = KeyTreeEngine.seq + 1;
    return 'tree-' + Date.now().toString() + '-' + KeyTreeEngine.seq.toString();
  }

  static async flatten(rows: KeyRow[], expanded: string[]): Promise<TreeRow[]> {
    const keys: string[] = [];
    const types: string[] = [];
    const ttls: string[] = [];
    const sizes: string[] = [];
    const byKey: Map<string, KeyRow> = new Map<string, KeyRow>();
    for (let i: number = 0; i < rows.length; i++) {
      const row: KeyRow = rows[i];
      keys.push(row.key);
      types.push(row.type);
      ttls.push(row.ttl.toString());
      sizes.push(row.size.toString());
      byKey.set(row.key, row);
    }
    const requestId: string = KeyTreeEngine.nextId();
    const text: string = await engineAsync(requestId,
      (): string => cjKeyTreeFlatValue(requestId, keys, types, ttls, sizes, expanded), 20000);
    if (text.length === 0) {
      throw new Error('键树计算超时');
    }
    const raw: RawTreeReply = JSON.parse(text) as RawTreeReply;
    if (raw.ok !== true || raw.rows === undefined) {
      throw new Error(raw.errorMessage === undefined ? '键树计算失败' : raw.errorMessage);
    }
    const out: TreeRow[] = [];
    for (let i: number = 0; i < raw.rows.length; i++) {
      const item: RawTreeRow = raw.rows[i];
      const row: TreeRow = new TreeRow();
      row.kind = item.kind === TREE_ROW_GROUP ? TREE_ROW_GROUP : TREE_ROW_KEY;
      row.label = item.label;
      row.fullKey = item.fullKey;
      row.path = item.path;
      row.depth = item.depth;
      row.count = item.count;
      if (row.kind === TREE_ROW_KEY) {
        const source: KeyRow | undefined = byKey.get(item.fullKey);
        row.row = source === undefined ? null : source;
      }
      out.push(row);
    }
    return out;
  }
}
