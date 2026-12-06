import type { ConnEntry } from './ConnEntry';
import { FolderRec, TreeNodeRef } from '../storage/ConnectionProfile';

/**
 * 连接列表的树形分组模型。
 *
 * 文件夹是独立实体（FolderRec：id + 名字），层级与顺序由 nodes 这张
 * 「节点全序表」表达：每个节点带 kind/parentId，数组里的相对顺序就是
 * 同父兄弟的展示顺序——文件夹和连接可以自由穿插，一个数组同时表达
 * 「嵌套」和「排序」。连接上的 group 字段已经废弃（迁移后一律空串）。
 *
 * 界面不递归渲染树：treeRows 把树摊成带 depth 的平铺行，List 里
 * 一个 ForEach 就能画完，拖拽与展开状态也都按行 id 记。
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

/** 显示名缺省时回退到地址；配置层已经补过一次，这里防的是内存里手工改空的情况。 */
export function nameOf(entry: ConnEntry): string {
  const value: string = entry.profile.name.trim();
  if (value.length > 0) {
    return value;
  }
  return entry.profile.host + ':' + entry.profile.port.toString();
}

// ---------------------------------------------------------------- 查询

export function folderNameOf(folders: FolderRec[], id: string): string {
  for (let i: number = 0; i < folders.length; i++) {
    if (folders[i].id === id) {
      return folders[i].name;
    }
  }
  return '';
}

export function isExpanded(expanded: string[], id: string): boolean {
  return expanded.indexOf(id) >= 0;
}

/** 展开状态切换：各文件夹独立展开收起，互不挤占（嵌套树下单开一个说不通）。 */
export function toggleExpanded(expanded: string[], id: string): string[] {
  if (expanded.indexOf(id) >= 0) {
    const next: string[] = [];
    for (let i: number = 0; i < expanded.length; i++) {
      if (expanded[i] !== id) {
        next.push(expanded[i]);
      }
    }
    return next;
  }
  const next: string[] = expanded.slice();
  next.push(id);
  return next;
}

/**
 * folderId 与它的全部后代文件夹 id（含自己）。
 *
 * 搬移前的环检查靠它：文件夹不能搬进自己或自己的后代，
 * 那样树会断成一个环，平铺渲染时整棵子树直接消失。
 */
export function folderSubtreeIds(nodes: TreeNodeRef[], folderId: string): string[] {
  const out: string[] = [folderId];
  let frontier: string[] = [folderId];
  while (frontier.length > 0) {
    const next: string[] = [];
    for (let i: number = 0; i < nodes.length; i++) {
      const node: TreeNodeRef = nodes[i];
      if (node.kind !== TREE_FOLDER) {
        continue;
      }
      if (frontier.indexOf(node.parentId) >= 0 && out.indexOf(node.id) < 0) {
        out.push(node.id);
        next.push(node.id);
      }
    }
    frontier = next;
  }
  return out;
}

// ---------------------------------------------------------------- 平铺渲染

/**
 * 把树摊成平铺行。
 *
 * 数据坏掉也不能让界面消失：
 * - 父链断裂、成环、父不是文件夹的节点一律挂回顶层（孤儿收容）；
 * - 没有名字记录的文件夹节点整棵跳过（它的子节点会被收容到顶层）；
 * - 找不到对应连接的 entry 节点跳过（连接已被删除的残节点）；
 * - 重号节点只认第一个。
 */
export function treeRows(nodes: TreeNodeRef[], folders: FolderRec[], entries: ConnEntry[],
  expanded: string[]): TreeRow[] {
  const entryById: Map<string, ConnEntry> = new Map<string, ConnEntry>();
  for (let i: number = 0; i < entries.length; i++) {
    entryById.set(entries[i].profile.id, entries[i]);
  }
  const nameById: Map<string, string> = new Map<string, string>();
  for (let i: number = 0; i < folders.length; i++) {
    nameById.set(folders[i].id, folders[i].name);
  }
  const nodeById: Map<string, TreeNodeRef> = new Map<string, TreeNodeRef>();
  for (let i: number = 0; i < nodes.length; i++) {
    if (!nodeById.has(nodes[i].id)) {
      nodeById.set(nodes[i].id, nodes[i]);
    }
  }

  // 某节点离顶层的层数；-1 表示父链有问题（孤儿，挂回顶层）
  const depthOf = (startId: string): number => {
    let current: string = startId;
    const seen: string[] = [startId];
    let depth: number = 0;
    for (;;) {
      const node: TreeNodeRef | undefined = nodeById.get(current);
      if (node === undefined) {
        return -1;
      }
      const parentId: string = node.parentId;
      if (parentId.length === 0) {
        return depth;
      }
      if (seen.indexOf(parentId) >= 0) {
        return -1; // 环
      }
      const parent: TreeNodeRef | undefined = nodeById.get(parentId);
      if (parent === undefined || parent.kind !== TREE_FOLDER) {
        return -1; // 父不存在或父不是文件夹
      }
      if (!nameById.has(parentId)) {
        return -1; // 父文件夹没有名字记录
      }
      seen.push(parentId);
      current = parentId;
      depth += 1;
    }
  };

  // 按有效父分组。组的顺序就是数组顺序（filter 保序），同父兄弟不会乱
  const kids: Map<string, TreeNodeRef[]> = new Map<string, TreeNodeRef[]>();
  const claimed: string[] = [];
  for (let i: number = 0; i < nodes.length; i++) {
    const node: TreeNodeRef = nodes[i];
    if (claimed.indexOf(node.id) >= 0) {
      continue; // 重号只认第一个
    }
    claimed.push(node.id);
    let parentId: string = node.parentId;
    if (parentId.length > 0 && depthOf(node.id) < 0) {
      parentId = '';
    }
    let list: TreeNodeRef[] | undefined = kids.get(parentId);
    if (list === undefined) {
      list = [];
      kids.set(parentId, list);
    }
    list.push(node);
  }

  const countOf = (parentId: string): number => {
    const list: TreeNodeRef[] | undefined = kids.get(parentId);
    return list === undefined ? 0 : list.length;
  };

  const rows: TreeRow[] = [];
  const emit = (parentId: string, depth: number): void => {
    const list: TreeNodeRef[] | undefined = kids.get(parentId);
    if (list === undefined) {
      return;
    }
    for (let i: number = 0; i < list.length; i++) {
      const node: TreeNodeRef = list[i];
      if (node.kind === TREE_FOLDER) {
        const name: string | undefined = nameById.get(node.id);
        if (name === undefined || name.length === 0) {
          continue; // 没有名字记录的文件夹不展示
        }
        const row: TreeRow = new TreeRow();
        row.kind = TREE_FOLDER;
        row.id = node.id;
        row.parentId = parentId;
        row.name = name;
        row.depth = depth;
        row.expanded = isExpanded(expanded, node.id);
        row.count = countOf(node.id);
        rows.push(row);
        if (row.expanded) {
          emit(node.id, depth + 1);
        }
      } else {
        const entry: ConnEntry | undefined = entryById.get(node.id);
        if (entry === undefined) {
          continue; // 连接已被删除的残节点
        }
        const row: TreeRow = new TreeRow();
        row.kind = TREE_ENTRY;
        row.id = node.id;
        row.parentId = parentId;
        row.depth = depth;
        row.entry = entry;
        rows.push(row);
      }
    }
  };
  emit('', 0);
  return rows;
}

// ---------------------------------------------------------------- 结构变更

function findNode(nodes: TreeNodeRef[], id: string): TreeNodeRef | null {
  for (let i: number = 0; i < nodes.length; i++) {
    if (nodes[i].id === id) {
      return nodes[i];
    }
  }
  return null;
}

function hasFolderNode(nodes: TreeNodeRef[], id: string): boolean {
  for (let i: number = 0; i < nodes.length; i++) {
    if (nodes[i].kind === TREE_FOLDER && nodes[i].id === id) {
      return true;
    }
  }
  return false;
}

/** 节点离顶层的层数：父链断裂按顶层算（结构校验已在别处做过）。 */
function nodeDepth(nodes: TreeNodeRef[], id: string): number {
  let current: string | null = id;
  let depth: number = 0;
  const seen: string[] = [];
  while (current !== null && current.length > 0) {
    if (seen.indexOf(current) >= 0) {
      return depth;
    }
    seen.push(current);
    const node: TreeNodeRef | null = findNode(nodes, current);
    if (node === null) {
      return depth;
    }
    current = node.parentId;
    depth += 1;
  }
  return depth;
}

/** 文件夹子树的高度（自身算 1 层），用于层级上限检查。 */
function subtreeHeight(nodes: TreeNodeRef[], folderId: string): number {
  let height: number = 1;
  for (let i: number = 0; i < nodes.length; i++) {
    if (nodes[i].parentId !== folderId) {
      continue;
    }
    const child: TreeNodeRef = nodes[i];
    const childHeight: number = child.kind === TREE_FOLDER
      ? 1 + subtreeHeight(nodes, child.id)
      : 1;
    if (childHeight > height) {
      height = childHeight;
    }
  }
  return height;
}

/**
 * 搬移一个节点（连接或文件夹）：换父 + 插到 beforeId 之前。
 *
 * 落点约定与界面对齐：
 * - beforeId 为空 → 追加到目标父的子节点末尾；
 * - beforeId 非空 → 插到它前面，但 beforeId 必须是目标父的直接子节点，
 *   不是的话退化为追加（拖影落进了一个已经滚动走了的行上）。
 *
 * 非法落点（搬文件夹进自己/自己的后代、目标父不存在、超层）原样返回
 * 同一个引用——调用方用引用相等判断「什么都没发生」。
 */
export function moveNode(nodes: TreeNodeRef[], dragId: string, targetParentId: string,
  beforeId: string): TreeNodeRef[] {
  const dragged: TreeNodeRef | null = findNode(nodes, dragId);
  if (dragged === null || dragId === beforeId) {
    return nodes;
  }
  if (dragged.kind === TREE_FOLDER && targetParentId.length > 0) {
    // 环检查：目标父在自己（含自己）的子树里，搬过去会断成环
    if (folderSubtreeIds(nodes, dragId).indexOf(targetParentId) >= 0) {
      return nodes;
    }
  }
  // 摘掉源节点
  const rest: TreeNodeRef[] = [];
  for (let i: number = 0; i < nodes.length; i++) {
    if (nodes[i].id !== dragId) {
      rest.push(nodes[i]);
    }
  }
  // 目标父必须是真实存在的文件夹（空串 = 顶层）
  if (targetParentId.length > 0 && !hasFolderNode(rest, targetParentId)) {
    return nodes;
  }
  // 层级上限：拖进深层文件夹会把缩进挤没，最多嵌 MAX_DEPTH 层
  if (targetParentId.length > 0) {
    const targetDepth: number = nodeDepth(rest, targetParentId);
    const span: number = dragged.kind === TREE_FOLDER
      ? subtreeHeight(rest, dragId)
      : 1;
    if (targetDepth + span > MAX_DEPTH) {
      return nodes;
    }
  }
  const moved: TreeNodeRef = new TreeNodeRef();
  moved.kind = dragged.kind;
  moved.id = dragged.id;
  moved.parentId = targetParentId;

  // 落点优先：插到指定兄弟之前
  if (beforeId.length > 0) {
    for (let i: number = 0; i < rest.length; i++) {
      const sibling: TreeNodeRef = rest[i];
      if (sibling.id === beforeId && sibling.parentId === targetParentId) {
        rest.splice(i, 0, moved);
        return rest;
      }
    }
  }
  // 追加到目标父最后一个孩子之后；没有孩子就追加到数组末尾
  // （兄弟顺序只看相对顺序，放数组末尾等价于排在兄弟最后）
  let last: number = -1;
  for (let i: number = 0; i < rest.length; i++) {
    if (rest[i].parentId === targetParentId) {
      last = i;
    }
  }
  rest.splice(last + 1, 0, moved);
  return rest;
}

/**
 * 新建文件夹：补发 id、挂到 parentId 下（空串 = 顶层）。
 *
 * 重名只限制在同父兄弟之间——嵌套以后不同父下允许同名，
 * 顶层不许出现两个「华东」就够了。
 */
export function addFolder(nodes: TreeNodeRef[], folders: FolderRec[], parentId: string,
  name: string, id: string): TreeMutation {
  const result: TreeMutation = new TreeMutation();
  result.nodes = nodes.slice();
  result.folders = folders.slice();
  const trimmed: string = name.trim();
  if (trimmed.length === 0 || trimmed === UNGROUPED_LABEL) {
    return result;
  }
  // 父必须是真实文件夹；坏掉的父当顶层处理
  let parent: string = parentId;
  if (parent.length > 0 && !hasFolderNode(nodes, parent)) {
    parent = '';
  }
  // 同父重名检查
  for (let i: number = 0; i < nodes.length; i++) {
    if (nodes[i].parentId !== parent || nodes[i].kind !== TREE_FOLDER) {
      continue;
    }
    if (folderNameOf(folders, nodes[i].id) === trimmed) {
      return result;
    }
  }
  // 层级上限
  if (parent.length > 0 && nodeDepth(nodes, parent) + 1 >= MAX_DEPTH) {
    return result;
  }
  const rec: FolderRec = new FolderRec();
  rec.id = id;
  rec.name = trimmed;
  result.folders.push(rec);
  const node: TreeNodeRef = new TreeNodeRef();
  node.kind = TREE_FOLDER;
  node.id = id;
  node.parentId = parent;
  result.nodes.push(node);
  result.changed = true;
  return result;
}

/** 重命名文件夹：连接与子文件夹记的是 id，什么都不用跟着改。 */
export function renameFolder(folders: FolderRec[], id: string, name: string): TreeMutation {
  const result: TreeMutation = new TreeMutation();
  result.nodes = [];
  result.folders = folders.slice();
  const trimmed: string = name.trim();
  if (trimmed.length === 0 || trimmed === UNGROUPED_LABEL) {
    return result;
  }
  let changed: boolean = false;
  for (let i: number = 0; i < result.folders.length; i++) {
    if (result.folders[i].id === id && result.folders[i].name !== trimmed) {
      const rec: FolderRec = new FolderRec();
      rec.id = result.folders[i].id;
      rec.name = trimmed;
      result.folders[i] = rec;
      changed = true;
    }
  }
  result.changed = changed;
  return result;
}

/**
 * 删除文件夹：整棵子树（含嵌套的子文件夹）的文件夹节点一起消失。
 *
 * 子树里的连接按 withChildren 分流：
 * - false（保留）：改挂到被删文件夹的父级（同级目录），相对顺序不变——
 *   释放到「同级」而不是顶层，用户在深层文件夹里清理时子连接不会
 *   意外飞到列表最外层；
 * - true（一并删除）：entry 节点直接移除，id 名单放进 removedEntries，
 *   由调用方删除连接实体（配置、凭据、会话）。
 */
export function deleteFolder(nodes: TreeNodeRef[], folders: FolderRec[], id: string,
  withChildren: boolean): TreeMutation {
  const result: TreeMutation = new TreeMutation();
  const doomed: string[] = folderSubtreeIds(nodes, id);
  // 保留模式下的收容父级：被删文件夹自己的父（顶层文件夹的父就是顶层）
  let rescueTo: string = '';
  const self: TreeNodeRef | null = findNode(nodes, id);
  if (self !== null && self.kind === TREE_FOLDER) {
    rescueTo = self.parentId;
  }
  result.nodes = [];
  for (let i: number = 0; i < nodes.length; i++) {
    const node: TreeNodeRef = nodes[i];
    if (node.kind === TREE_FOLDER && doomed.indexOf(node.id) >= 0) {
      continue; // 子树里的文件夹节点直接移除
    }
    if (node.kind === TREE_ENTRY && doomed.indexOf(node.parentId) >= 0) {
      if (withChildren) {
        result.removedEntries.push(node.id);
        continue; // 连同连接一起删，节点不留
      }
      // 保留连接：挂到被删文件夹的同级，保留在数组里的相对顺序
      const rescued: TreeNodeRef = new TreeNodeRef();
      rescued.kind = TREE_ENTRY;
      rescued.id = node.id;
      rescued.parentId = rescueTo;
      result.nodes.push(rescued);
      continue;
    }
    result.nodes.push(node);
  }
  result.folders = [];
  for (let i: number = 0; i < folders.length; i++) {
    if (doomed.indexOf(folders[i].id) < 0) {
      result.folders.push(folders[i]);
    }
  }
  result.changed = true;
  return result;
}

/** 删除连接时清掉它的节点。 */
export function removeEntryNode(nodes: TreeNodeRef[], id: string): TreeNodeRef[] {
  const next: TreeNodeRef[] = [];
  for (let i: number = 0; i < nodes.length; i++) {
    if (nodes[i].id !== id) {
      next.push(nodes[i]);
    }
  }
  return next;
}
