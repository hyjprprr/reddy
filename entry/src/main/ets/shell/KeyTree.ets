import type { KeyRow } from './KeyListModel';

/**
 * 按 `:` 把键名折成目录树。
 *
 * 只建「目录桶」而不是每个目录一个完整节点对象：桶里存子目录计数与叶子键，
 * 只有真正展开的路径才会被摊平成界面行。10 万个键默认只显示顶层分组，
 * 否则光是把 10 万个二级目录铺成 TreeRow 就会把主线程堵死。
 */

export const TREE_ROW_GROUP: string = 'group';
export const TREE_ROW_KEY: string = 'key';
/** 内部路径分隔符，不会与键名里的 `:` 混淆。 */
const PATH_SEP: string = '\u0001';

export class TreeBucket {
  path: string = '';
  depth: number = 0;
  /** 该目录下的键总数（含所有子目录）。 */
  count: number = 0;
  /** 子目录名 → 键数。 */
  children: Map<string, number> = new Map<string, number>();
  /** 子目录的首次出现顺序。 */
  childOrder: string[] = [];
  keys: KeyRow[] = [];
  keyMap: Map<string, KeyRow> = new Map<string, KeyRow>();
}

export class KeyTreeIndex {
  root: TreeBucket = new TreeBucket();
  /** 内部路径 → 桶；根目录的 key 是空串。 */
  buckets: Map<string, TreeBucket> = new Map<string, TreeBucket>();
}

export class TreeRow {
  kind: string = TREE_ROW_KEY;
  /** 目录名或键名的最后一段。 */
  label: string = '';
  /** 键的完整名字，打开值时用它。 */
  fullKey: string = '';
  /** 目录行的内部路径，展开/折叠用它。 */
  path: string = '';
  depth: number = 0;
  count: number = 0;
  row: KeyRow | null = null;
}

function leafLabel(key: string): string {
  const at: number = key.lastIndexOf(':');
  return at >= 0 ? key.substring(at + 1) : key;
}

export function isExpanded(expanded: string[], path: string): boolean {
  for (let i: number = 0; i < expanded.length; i++) {
    if (expanded[i] === path) {
      return true;
    }
  }
  return false;
}

export function toggleExpanded(expanded: string[], path: string): string[] {
  const next: string[] = [];
  let found: boolean = false;
  for (let i: number = 0; i < expanded.length; i++) {
    if (expanded[i] === path) {
      found = true;
    } else {
      next.push(expanded[i]);
    }
  }
  if (!found) {
    next.push(path);
  }
  return next;
}

/** 取路径的父级；顶层目录的父级是空串。 */
function parentOf(path: string): string {
  const at: number = path.lastIndexOf(PATH_SEP);
  return at < 0 ? '' : path.substring(0, at);
}

/**
 * 内部路径转回键名前缀（带尾部 `:`），供目录行的右键菜单复制/过滤用。
 * 顶层目录没有路径，返回空串（表示不过滤）。
 */
export function keyPrefixOf(path: string): string {
  if (path.length === 0) {
    return '';
  }
  return path.split(PATH_SEP).join(':') + ':';
}

/**
 * 手风琴展开：同一层只留一个展开的分支。
 *
 * 点开一个目录时收起它的同级兄弟（parent 相同），但保留祖先——祖先一收起
 * 当前目录就被遮住了。再点一次自己则收起自己，并连带收起它的子孙，否则
 * 重新展开时会冒出上次的旧状态。祖先链 + 单层单开，就是树的手风琴语义。
 */
export function accordionToggle(expanded: string[], path: string): string[] {
  if (isExpanded(expanded, path)) {
    const collapsed: string[] = [];
    for (let i: number = 0; i < expanded.length; i++) {
      const item: string = expanded[i];
      if (item !== path && item.indexOf(path + PATH_SEP) !== 0) {
        collapsed.push(item);
      }
    }
    return collapsed;
  }
  const parent: string = parentOf(path);
  const next: string[] = [];
  for (let i: number = 0; i < expanded.length; i++) {
    const item: string = expanded[i];
    // 同层的其它分支收起，但它们 deeper 的子孙也一并清掉，避免残留
    if (parentOf(item) === parent || item.indexOf(path + PATH_SEP) === 0) {
      continue;
    }
    next.push(item);
  }
  next.push(path);
  return next;
}

/**
 * 默认一层都不展开。
 *
 * 顶层目录行本身始终可见，用户点一下才会铺开它的子目录；这样 10 万个键
 * 的首帧只有六行，而不是十万行。
 */
export function defaultExpanded(rows: KeyRow[]): string[] {
  return [];
}

export function buildKeyIndex(rows: KeyRow[]): KeyTreeIndex {
  const index: KeyTreeIndex = new KeyTreeIndex();
  index.buckets.set('', index.root);
  const seen: Map<string, boolean> = new Map<string, boolean>();

  for (let i: number = 0; i < rows.length; i++) {
    const row: KeyRow = rows[i];
    const key: string = row.key;
    if (seen.has(key)) {
      continue;
    }
    seen.set(key, true);

    const parts: string[] = key.split(':');
    let bucket: TreeBucket = index.root;
    bucket.count += 1;
    let path: string = '';

    for (let n: number = 0; n < parts.length - 1; n++) {
      const label: string = parts[n];
      if (label.length === 0) {
        continue;
      }
      const childPath: string = path.length === 0 ? label : path + PATH_SEP + label;
      const oldCount: number | undefined = bucket.children.get(label);
      if (oldCount === undefined) {
        bucket.children.set(label, 1);
        bucket.childOrder.push(label);
        const created: TreeBucket = new TreeBucket();
        created.path = childPath;
        created.depth = bucket.depth + 1;
        index.buckets.set(childPath, created);
      } else {
        bucket.children.set(label, oldCount + 1);
      }
      const next: TreeBucket | undefined = index.buckets.get(childPath);
      if (next === undefined) {
        break;
      }
      bucket = next;
      bucket.count += 1;
      path = childPath;
    }

    if (!bucket.keyMap.has(key)) {
      bucket.keys.push(row);
      bucket.keyMap.set(key, row);
    }
  }
  return index;
}

function emitBucket(target: TreeRow[], index: KeyTreeIndex, bucket: TreeBucket,
  expanded: string[]): void {
  for (let i: number = 0; i < bucket.childOrder.length; i++) {
    const label: string = bucket.childOrder[i];
    const path: string = bucket.path.length === 0 ? label : bucket.path + PATH_SEP + label;
    const count: number | undefined = bucket.children.get(label);
    const group: TreeRow = new TreeRow();
    group.kind = TREE_ROW_GROUP;
    group.label = label;
    group.path = path;
    group.depth = bucket.depth;
    group.count = count === undefined ? 0 : count;
    target.push(group);
    if (!isExpanded(expanded, path)) {
      continue;
    }
    const child: TreeBucket | undefined = index.buckets.get(path);
    if (child !== undefined) {
      emitBucket(target, index, child, expanded);
    }
  }

  for (let i: number = 0; i < bucket.keys.length; i++) {
    const source: KeyRow = bucket.keys[i];
    const leaf: TreeRow = new TreeRow();
    leaf.kind = TREE_ROW_KEY;
    leaf.label = leafLabel(source.key);
    leaf.fullKey = source.key;
    leaf.depth = bucket.depth;
    leaf.row = source;
    target.push(leaf);
  }
}

export function flattenIndex(index: KeyTreeIndex, expanded: string[]): TreeRow[] {
  const rows: TreeRow[] = [];
  emitBucket(rows, index, index.root, expanded);
  return rows;
}
