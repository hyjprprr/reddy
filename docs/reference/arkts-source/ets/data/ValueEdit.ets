/**
 * 行编辑的纯逻辑：索引换算、当前页排序、写入成功后的就地更新。
 *
 * 这里刻意不依赖 UI 与连接：list 的界面索引就是写命令下标，这个约定一旦
 * 散落到组件里，分页之后「改索引 3」很容易打到第 103 个元素。把换算收在
 * 一个函数里，再用单测钉死，界面和写命令共用同一个来源。
 */
import { ValueRow, ValueView, W_ADD, W_UPDATE, W_REMOVE } from './DataTypes';

/** list 行 id 即绝对下标；hash 行 id 是字段名，返回 -1 表示不适用。 */
export function rowIndex(rowId: string): number {
  if (rowId.length === 0) {
    return -1;
  }
  const n: number = Number(rowId);
  return Number.isInteger(n) && n >= 0 ? n : -1;
}

/**
 * 当前页排序：hash 可按字段或值，list 可按索引或值。
 * 只排已加载的行，不越界改分页游标；入参不变。
 */
export function sortValueRows(rows: ValueRow[], by: string, desc: boolean): ValueRow[] {
  const out: ValueRow[] = rows.slice();
  const col: number = by === 'value' ? 1 : 0;
  out.sort((a: ValueRow, b: ValueRow): number => {
    let cmp: number = 0;
    if (by === 'index') {
      cmp = rowIndex(a.id) - rowIndex(b.id);
    } else {
      const av: string = a.cells.length > col ? a.cells[col] : '';
      const bv: string = b.cells.length > col ? b.cells[col] : '';
      cmp = av < bv ? -1 : (av > bv ? 1 : 0);
    }
    return desc ? -cmp : cmp;
  });
  return out;
}

/** 写入成功后就地更新视图；失败时不要调用，输入由界面原样保留。 */
export function applyWriteToView(view: ValueView, kind: string, field: string,
  value: string, index: number, rowId: string): ValueView {
  const next: ValueView = new ValueView();
  next.type = view.type;
  next.label = view.label;
  next.columns = view.columns.slice();
  next.text = view.text;
  next.cursor = view.cursor;
  next.hasMore = view.hasMore;
  next.note = view.note;
  next.truncated = view.truncated;
  next.total = view.total;
  next.rows = view.rows.slice();

  if (kind === W_ADD) {
    const id: string = view.type === 'list' ? Math.max(0, view.total).toString() : field;
    const cells: string[] = view.type === 'list' ? [id, value] : [field, value];
    next.rows.push(new ValueRow(id, cells, true));
    next.total = view.total >= 0 ? view.total + 1 : -1;
    return next;
  }
  if (kind === W_UPDATE) {
    for (let i: number = 0; i < next.rows.length; i++) {
      const row: ValueRow = next.rows[i];
      const hit: boolean = view.type === 'list'
        ? rowIndex(row.id) === index
        : row.id === rowId;
      if (hit) {
        const cells: string[] = row.cells.slice();
        cells[cells.length - 1] = value;
        next.rows[i] = new ValueRow(row.id, cells, true);
        break;
      }
    }
    return next;
  }
  if (kind === W_REMOVE) {
    const kept: ValueRow[] = [];
    for (let i: number = 0; i < next.rows.length; i++) {
      if (next.rows[i].id !== rowId) {
        kept.push(next.rows[i]);
      }
    }
    next.rows = kept;
    next.total = view.total > 0 ? view.total - 1 : 0;
  }
  return next;
}
