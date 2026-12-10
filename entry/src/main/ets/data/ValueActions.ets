/**
 * 值详情的操作能力矩阵。
 *
 * 顶栏的「复制 / 编辑」和表格里的行操作不能按「有没有值」一刀切：
 * - string / json 才有单一整值，可以整值复制、整值覆盖；
 * - hash / list / set / stream / zset / geo / bitmap / hll 的新增与行编辑都
 *   收口到全局弹窗，按需提供字段名、位偏移、分值、经纬度等额外输入框；
 * - bitmap / hll 没有可列出的成员，但 SETBIT / PFADD 仍然能写，所以开放新增；
 * - 只有命令确实支持的动作才摆入口，避免点了报 unsupported。
 *
 * 这里是纯函数，不碰 UI 与连接：真机和 Node 单测共用同一张表，避免界面说能编辑、
 * 写入层却返回 unsupported。
 */

import {
  ValueRow, W_ADD, W_UPDATE, T_STRING, T_JSON, T_HASH, T_LIST, T_SET, T_STREAM,
  T_ZSET, T_GEO, T_BITMAP, T_HLL, T_UNKNOWN
} from './DataTypes';

/** 值页顶部的十种基础类型视图，顺序即界面展示顺序。 */
export const VIEW_TYPES: string[] = [
  T_STRING, T_JSON, T_HASH, T_LIST, T_SET, T_ZSET, T_STREAM, T_BITMAP, T_HLL, T_GEO
];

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
    caps.addNeedsField = true;
    // 改成员 = SREM 旧值 + SADD 新值，全局弹窗能一次收齐两个值。
    caps.rowEdit = true;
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
    caps.add = true;
    caps.addLabel = '成员';
    caps.addNeedsField = true;
    // 分值走全局弹窗的纯文本框，写命令用 op.score 承载，不能拿行 id 当分值。
    caps.rowEdit = true;
    caps.rowRemove = true;
    return caps;
  }
  if (type === T_GEO) {
    caps.add = true;
    caps.addLabel = '位置';
    caps.addNeedsField = true;
    // 全局弹窗同时收经度与纬度，GEOADD 的 W_UPDATE 已可用。
    caps.rowEdit = true;
    caps.rowRemove = true;
    return caps;
  }
  if (type === T_BITMAP) {
    caps.add = true;
    caps.addLabel = '位';
    // 位偏移 + 0/1 两个字段在全局弹窗里收齐。
    caps.rowEdit = true;
    caps.rowRemove = true;
    return caps;
  }
  if (type === T_HLL) {
    caps.add = true;
    caps.addLabel = '元素';
    // PFADD 只能加，不能列成员/改成员/删成员。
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
  // set 只有一列，成员本身就是值且类型不固定（可能是 JSON / YAML / hex …），
  // 首列不能像 hash/list 那样按「序号或身份」跳过，必须给查看入口让浮层预判格式。
  if (type === T_SET) {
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

/**
 * 给定底层类型（Redis TYPE 命令结果），哪些基础类型视图可以切换。
 *
 * TYPE 是强证据：hash 键只能走 HSCAN、list 只能走 LRANGE。让用户把它切到
 * string/bitmap 会发 GETRANGE/BITCOUNT，服务端直接回 WRONGTYPE；解码层拿到
 * 错误回复再按正常结构拆包，轻则显示乱码，重则数组越界闪退。所以集合类型
 * 只认自己，不给「手动纠正」的出口——TYPE 不会判错，也不需要纠正。
 *
 * 只有底层的确是 string / zset 时才开放同族视图：bitmap、hll 的读写命令
 * （GETRANGE / BITCOUNT / PFCOUNT）都作用于 string 字节；geo 的命令
 * （ZCARD / ZRANGE WITHSCORES）作用于 zset。这些是「同一份字节的另一种看法」，
 * 切换安全。RedisJSON 是独立模块类型，只在 TYPE 明确是 rejson 时才给 json。
 *
 * unknown 是兜底：模块键（Search / TimeSeries）TYPE 不认识，仍开放全部入口
 * 让用户逐个试，总比锁死成「点不动」好。
 */
export function allowedViewTypes(rawType: string): string[] {
  if (rawType === T_HASH || rawType === T_LIST || rawType === T_SET || rawType === T_STREAM) {
    return [rawType];
  }
  if (rawType === T_ZSET) {
    return [T_ZSET, T_GEO];
  }
  if (rawType === T_STRING) {
    return [T_STRING, T_BITMAP, T_HLL];
  }
  const lowered: string = rawType.toLowerCase();
  if (lowered === 'rejson-rl' || lowered === 'rejson' || lowered === 'json') {
    return [T_JSON];
  }
  if (rawType === T_UNKNOWN || rawType.length === 0) {
    return VIEW_TYPES.slice();
  }
  return VIEW_TYPES.slice();
}

/** 某个基础类型视图对当前底层类型是否合法。 */
export function canSwitchView(rawType: string, target: string): boolean {
  return allowedViewTypes(rawType).indexOf(target) >= 0;
}
