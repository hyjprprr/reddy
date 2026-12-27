import type { KeyRow } from './KeyListModel';
import {
  cjKeyTreeAccordionValue, cjKeyTreeDefaultExpandedValue, cjKeyTreeIsExpandedValue,
  cjKeyTreePrefixValue
} from '../cj/CangjieBridge';

/**
 * 键树行的展示模型；树构建、展开路径与手风琴规则在仓颉引擎的 `key_tree.cj` 中。
 */
export const TREE_ROW_GROUP: string = 'group';
export const TREE_ROW_KEY: string = 'key';

export class TreeRow {
  kind: string = TREE_ROW_KEY;
  label: string = '';
  fullKey: string = '';
  path: string = '';
  depth: number = 0;
  count: number = 0;
  row: KeyRow | null = null;
}

export function isExpanded(expanded: string[], path: string): boolean {
  return cjKeyTreeIsExpandedValue(expanded, path);
}

export function accordionToggle(expanded: string[], path: string): string[] {
  return cjKeyTreeAccordionValue(expanded, path);
}

export function keyPrefixOf(path: string): string {
  return cjKeyTreePrefixValue(path);
}

export function defaultExpanded(rows: KeyRow[]): string[] {
  const keys: string[] = [];
  const types: string[] = [];
  const ttls: string[] = [];
  const sizes: string[] = [];
  for (let i: number = 0; i < rows.length; i++) {
    keys.push(rows[i].key);
    types.push(rows[i].type);
    ttls.push(rows[i].ttl.toString());
    sizes.push(rows[i].size.toString());
  }
  return cjKeyTreeDefaultExpandedValue(keys, types, ttls, sizes);
}
