import type { ConnEntry } from './ConnEntry';
import { FolderRec, TreeNodeRef } from '../storage/ConnectionProfile';
import {
  CangjieConnMutationRaw, CangjieConnNodeRaw, CangjieConnRowRaw,
  cjConnAddFolderValue, cjConnDeleteFolderValue, cjConnFolderNameValue, cjConnIsExpandedValue,
  cjConnMoveValue, cjConnRemoveEntryValue, cjConnRenameFolderValue, cjConnSubtreeValue,
  cjConnToggleValue, cjConnTreeRowsValue
} from '../cj/CangjieBridge';

/**
 * 连接列表的树形分组模型。
 *
 * 树展开、分组平铺与结构变更规则在仓颉引擎的 `conn_tree.cj` 中实现；
 * 这里只保留 DTO 类型与「引擎节点 → 界面对象」的映射。
 */

export const TREE_FOLDER: string = 'folder';
export const TREE_ENTRY: string = 'entry';
/** 旧配置里写死的「未分组」字面量：迁移时按顶层处理。 */
export const UNGROUPED_LABEL: string = '未分组';

/** 树能嵌套的最大层数：太深了缩进会把标题挤没，拖拽落点也难点中。 */
export const MAX_DEPTH: number = 6;

/** 平铺后的一行。文件夹行带名字/深度/展开态/子节点数；连接行带原始 ConnEntry。 */
export class TreeRow {
  kind: string = TREE_ENTRY;
  id: string = '';
  parentId: string = '';
  name: string = '';
  /** 嵌套深度：顶层 0，每进一层 +1。 */
  depth: number = 0;
  expanded: boolean = false;
  /** 文件夹的直接子节点数（文件夹 + 连接）。 */
  count: number = 0;
  /**
   * entry 行指向原始 ConnEntry，不复制：连接状态会在原对象上更新，
   * 复制一份会让状态栏永远停在渲染那一刻。
   */
  entry: ConnEntry | null = null;
}

/** 树结构变更的结果。@State 数组要整体替换才能触发刷新，所以都返回新数组。 */
export class TreeMutation {
  nodes: TreeNodeRef[] = [];
  folders: FolderRec[] = [];
  /** false 表示这次调用什么都没改（重名/空名/非法落点），调用方不必写盘。 */
  changed: boolean = false;
  /**
   * 本次被删除的连接 id（仅「连同链接删除」模式会非空）。
   * 连接实体（配置与凭据）的删除由调用方执行，这里只报告名单。
   */
  removedEntries: string[] = [];
}

/** 显示名缺省时回退到地址；与悬浮卡片共用 ConnEntry 的同一份实现。 */
export function nameOf(entry: ConnEntry): string {
  return entry.displayName();
}

function nodeKinds(nodes: TreeNodeRef[]): string[] {
  const out: string[] = [];
  for (let i: number = 0; i < nodes.length; i++) {
    out.push(nodes[i].kind);
  }
  return out;
}

function nodeIds(nodes: TreeNodeRef[]): string[] {
  const out: string[] = [];
  for (let i: number = 0; i < nodes.length; i++) {
    out.push(nodes[i].id);
  }
  return out;
}

function nodeParents(nodes: TreeNodeRef[]): string[] {
  const out: string[] = [];
  for (let i: number = 0; i < nodes.length; i++) {
    out.push(nodes[i].parentId);
  }
  return out;
}

function folderIds(folders: FolderRec[]): string[] {
  const out: string[] = [];
  for (let i: number = 0; i < folders.length; i++) {
    out.push(folders[i].id);
  }
  return out;
}

function folderNames(folders: FolderRec[]): string[] {
  const out: string[] = [];
  for (let i: number = 0; i < folders.length; i++) {
    out.push(folders[i].name);
  }
  return out;
}

function toNodes(raw: CangjieConnNodeRaw[]): TreeNodeRef[] {
  const out: TreeNodeRef[] = [];
  for (let i: number = 0; i < raw.length; i++) {
    const node: TreeNodeRef = new TreeNodeRef();
    node.kind = raw[i].kind;
    node.id = raw[i].id;
    node.parentId = raw[i].parentId;
    out.push(node);
  }
  return out;
}

function toMutation(raw: CangjieConnMutationRaw): TreeMutation {
  const result: TreeMutation = new TreeMutation();
  result.nodes = toNodes(raw.nodes);
  const folders: FolderRec[] = [];
  for (let i: number = 0; i < raw.folders.length; i++) {
    const rec: FolderRec = new FolderRec();
    rec.id = raw.folders[i].id;
    rec.name = raw.folders[i].name;
    folders.push(rec);
  }
  result.folders = folders;
  result.changed = raw.changed;
  result.removedEntries = raw.removedEntries;
  return result;
}

// ---------------------------------------------------------------- 查询

export function folderNameOf(folders: FolderRec[], id: string): string {
  return cjConnFolderNameValue(folderIds(folders), folderNames(folders), id);
}

export function isExpanded(expanded: string[], id: string): boolean {
  return cjConnIsExpandedValue(expanded, id);
}

/** 展开状态切换：各文件夹独立展开收起，互不挤占（嵌套树下单开一个说不通）。 */
export function toggleExpanded(expanded: string[], id: string): string[] {
  return cjConnToggleValue(expanded, id);
}

/**
 * folderId 与它的全部后代文件夹 id（含自己）。
 *
 * 搬移前的环检查靠它：文件夹不能搬进自己或自己的后代，
 * 那样树会断成一个环，平铺渲染时整棵子树直接消失。
 */
export function folderSubtreeIds(nodes: TreeNodeRef[], folderId: string): string[] {
  return cjConnSubtreeValue(nodeKinds(nodes), nodeIds(nodes), nodeParents(nodes), folderId);
}

// ---------------------------------------------------------------- 平铺渲染

/**
 * 把树摊成平铺行。
 *
 * 数据坏掉也不能让界面消失：孤儿收容、缺名文件夹跳过、残节点跳过与
 * 重号去重都在引擎内完成；这里只把行映射回 DTO，并挂回原始 ConnEntry。
 */
export function treeRows(nodes: TreeNodeRef[], folders: FolderRec[], entries: ConnEntry[],
  expanded: string[]): TreeRow[] {
  const entryById: Map<string, ConnEntry> = new Map<string, ConnEntry>();
  const entryIds: string[] = [];
  const entryNames: string[] = [];
  const entryHosts: string[] = [];
  const entryPorts: string[] = [];
  for (let i: number = 0; i < entries.length; i++) {
    const entry: ConnEntry = entries[i];
    entryById.set(entry.profile.id, entry);
    entryIds.push(entry.profile.id);
    entryNames.push(entry.displayName());
    entryHosts.push(entry.profile.host);
    entryPorts.push(entry.profile.port.toString());
  }
  const raw: CangjieConnRowRaw[] = cjConnTreeRowsValue(nodeKinds(nodes), nodeIds(nodes),
    nodeParents(nodes), folderIds(folders), folderNames(folders), entryIds, entryNames,
    entryHosts, entryPorts, expanded);
  const rows: TreeRow[] = [];
  for (let i: number = 0; i < raw.length; i++) {
    const item: CangjieConnRowRaw = raw[i];
    const row: TreeRow = new TreeRow();
    row.kind = item.kind;
    row.id = item.id;
    row.parentId = item.parentId;
    row.name = item.name;
    row.depth = item.depth;
    row.expanded = item.expanded;
    row.count = item.count;
    if (row.kind === TREE_ENTRY) {
      const entry: ConnEntry | undefined = entryById.get(item.id);
      row.entry = entry === undefined ? null : entry;
    }
    rows.push(row);
  }
  return rows;
}

// ---------------------------------------------------------------- 结构变更

/**
 * 搬移一个节点（连接或文件夹）：换父 + 插到 beforeId 之前。
 * 非法落点（搬文件夹进自己/自己的后代、目标父不存在、超层）原样返回。
 */
export function moveNode(nodes: TreeNodeRef[], dragId: string, targetParentId: string,
  beforeId: string): TreeNodeRef[] {
  const raw = cjConnMoveValue(nodeKinds(nodes), nodeIds(nodes), nodeParents(nodes), dragId,
    targetParentId, beforeId);
  return raw.changed ? toNodes(raw.nodes) : nodes;
}

/**
 * 新建文件夹：补发 id、挂到 parentId 下（空串 = 顶层）。
 * 重名只限制在同父兄弟之间——嵌套以后不同父下允许同名。
 */
export function addFolder(nodes: TreeNodeRef[], folders: FolderRec[], parentId: string,
  name: string, id: string): TreeMutation {
  return toMutation(cjConnAddFolderValue(nodeKinds(nodes), nodeIds(nodes), nodeParents(nodes),
    folderIds(folders), folderNames(folders), parentId, name, id));
}

/** 重命名文件夹：连接与子文件夹记的是 id，什么都不用跟着改。 */
export function renameFolder(folders: FolderRec[], id: string, name: string): TreeMutation {
  return toMutation(cjConnRenameFolderValue(folderIds(folders), folderNames(folders), id, name));
}

/**
 * 删除文件夹：整棵子树（含嵌套的子文件夹）的文件夹节点一起消失。
 *
 * 子树里的连接按 withChildren 分流：
 * - false（保留）：改挂到被删文件夹的父级（同级目录），相对顺序不变；
 * - true（一并删除）：entry 节点直接移除，id 名单放进 removedEntries，
 *   由调用方删除连接实体（配置、凭据、会话）。
 */
export function deleteFolder(nodes: TreeNodeRef[], folders: FolderRec[], id: string,
  withChildren: boolean): TreeMutation {
  return toMutation(cjConnDeleteFolderValue(nodeKinds(nodes), nodeIds(nodes), nodeParents(nodes),
    folderIds(folders), folderNames(folders), id, withChildren));
}

/** 删除连接时清掉它的节点。 */
export function removeEntryNode(nodes: TreeNodeRef[], id: string): TreeNodeRef[] {
  return toNodes(cjConnRemoveEntryValue(nodeKinds(nodes), nodeIds(nodes), nodeParents(nodes), id));
}
