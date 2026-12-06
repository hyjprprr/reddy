/**
 * 值详情的操作能力矩阵。
 *
 * 顶栏的「复制 / 编辑」和表格里的行操作不能按「有没有值」一刀切：
 * - string / json 才有单一整值，可以整值复制、整值覆盖；
 * - hash / list / set / stream 是集合，整值复制会得到空串，新增的是字段/成员/消息；
 * - zset / geo 的「改」需要额外维度（分值 / 经纬度），当前编辑框只收一个值，
 *   所以只开放删除，不把必然会失败的编辑入口摆出来；
 * - bitmap / hll 没有可逐项编辑的行，也不能整值覆盖。
 *
 * 这里是纯函数，不碰 UI 与连接：真机和 Node 单测共用同一张表，避免界面说能编辑、
 * 写入层却返回 unsupported。
 */

import {
  ValueRow, W_ADD, W_UPDATE, T_STRING, T_JSON, T_HASH, T_LIST, T_SET, T_STREAM,
  T_ZSET, T_GEO, T_BITMAP, T_HLL
} from './DataTypes';

/** 一个类型的可用操作。字段显式列出，避免调用方猜「addLabel 非空就算可新增」。 */
export class ValueActionCaps {
  /** 顶栏整值复制：只有 string / json 有真正的一整段值。 */
  copyWhole: boolean = false;
  /** 顶栏整值编辑：只有 string / json 支持 SET / JSON.SET 覆盖。 */
  editWhole: boolean = false;
  /** 顶部新增入口。 */
  add: boolean = false;
  /** 新增按钮文案：字段 / 元素 / 成员 / 消息。 */
  addLabel: string = '';
  /** 新增时是否需要额外的名字输入框（hash 字段、stream 字段名）。 */
  addNeedsField: boolean = false;
  /** 行内编辑。zset 的编辑框承载分值，geo 需要经纬度所以不开放。 */
  rowEdit: boolean = false;
  /** 行内删除。 */
  rowRemove: boolean = false;
}

export function actionsForType(type: string): ValueActionCaps {
  const caps: ValueActionCaps = new ValueActionCaps();
  if (type === T_STRING || type === T_JSON) {
    caps.copyWhole = true;
    caps.editWhole = true;
    return caps;
  }
  if (type === T_HASH) {
    caps.add = true;
    caps.addLabel = '字段';
    caps.addNeedsField = true;
    caps.rowEdit = true;
    caps.rowRemove = true;
    return caps;
  }
  if (type === T_LIST) {
    caps.add = true;
    caps.addLabel = '元素';
    caps.rowEdit = true;
    caps.rowRemove = true;
    return caps;
  }
  if (type === T_SET) {
    caps.add = true;
    caps.addLabel = '成员';
    caps.rowRemove = true;
    return caps;
  }
  if (type === T_STREAM) {
    caps.add = true;
    caps.addLabel = '消息';
    caps.addNeedsField = true;
    caps.rowRemove = true;
    return caps;
  }
  if (type === T_ZSET) {
    // 分值走单行输入框，写命令用 op.score 承载，不能拿行 id 当分值。
    caps.rowEdit = true;
    caps.rowRemove = true;
    return caps;
  }
  if (type === T_GEO) {
    // GEOADD 需要经度 + 纬度，当前编辑框只有一格，宁可不提供「改」。
    caps.rowRemove = true;
    return caps;
  }
  return caps;
}

export function canCopyWhole(type: string): boolean {
  return actionsForType(type).copyWhole;
}

export function canEditWhole(type: string): boolean {
  return actionsForType(type).editWhole;
}

/**
 * 单元格是否值得打开「查看」浮层。
 * 首列是序号 / 成员身份，不展开；zset 的分值列是固定浮点数字，展开八视图没有信息量，
 * 只有成员可能是结构化内容。其它类型仍按「非空即可能含结构」处理。
 */
export function canInspectCell(type: string, columnIndex: number, cell: string): boolean {
  if (cell.length === 0) {
    return false;
  }
  // geo 没有序号列，成员就在第 0 列；经纬度是固定数字，展开八视图没有意义。
  if (type === T_GEO) {
    return columnIndex === 0;
  }
  // bitmap 只有字节内容可能带结构；置位数与字节偏移都是数字。
  if (type === T_BITMAP) {
    return columnIndex === 1;
  }
  if (type === T_HLL) {
    return false;
  }
  if (columnIndex <= 0) {
    return false;
  }
  // zset 的分值是固定浮点数字，只有成员可能需要展开。
  if (type === T_ZSET) {
    return columnIndex === 1;
  }
  return true;
}

export function canAdd(type: string): boolean {
  return actionsForType(type).add;
}

export function addLabel(type: string): string {
  return actionsForType(type).addLabel;
}

export function canEditRow(type: string, row: ValueRow): boolean {
  return actionsForType(type).rowEdit && row.editable;
}

export function canRemoveRow(type: string, row: ValueRow): boolean {
  return actionsForType(type).rowRemove && row.editable;
}

/** 删除时真正要交给写命令的值：stream / zset / geo 用成员或消息 id，不是行尾单元格。 */
export function rowRemoveValue(type: string, row: ValueRow): string {
  const last: string = row.cells.length > 0 ? row.cells[row.cells.length - 1] : '';
  if (type === T_STREAM || type === T_ZSET || type === T_GEO || type === T_HASH || type === T_SET) {
    return row.id;
  }
  return last;
}

/** 编辑时输入框里的初始值：zset 是分值，其它类型取行尾单元格。 */
export function rowEditValue(type: string, row: ValueRow): string {
  return row.cells.length > 0 ? row.cells[row.cells.length - 1] : '';
}

/** zset 的分值编辑需要在输入框上方标出语义，否则用户不知道自己在改什么。 */
export function isScoreEdit(type: string, kind: string): boolean {
  return type === T_ZSET && (kind === W_ADD || kind === W_UPDATE);
}
