import type { TreeRow } from './KeyTree';

/**
 * 树视图的 `LazyForEach` 数据源。
 *
 * 与平铺列表分开：树行是「展开状态 + 全部键」的一次性投影，不能拿原
 * KeyDataSource 顶替——否则折叠目录时通知的是整表重载，滚动位置必跳。
 */
export class TreeDataSource implements IDataSource {
  private rows: TreeRow[] = [];
  private listeners: DataChangeListener[] = [];

  totalCount(): number {
    return this.rows.length;
  }

  getData(index: number): TreeRow {
    return this.rows[index];
  }

  registerDataChangeListener(listener: DataChangeListener): void {
    if (this.listeners.indexOf(listener) < 0) {
      this.listeners.push(listener);
    }
  }

  unregisterDataChangeListener(listener: DataChangeListener): void {
    const at: number = this.listeners.indexOf(listener);
    if (at >= 0) {
      this.listeners.splice(at, 1);
    }
  }

  /** 只在 build 的求值过程中换数据：此时通知监听会触发重入，直接把主线程卡死。 */
  replaceSilent(rows: TreeRow[]): void {
    this.rows = rows;
  }

  /** 由点击回调延后一帧调用，LazyForEach 这时才真正重新读取行数。 */
  reload(): void {
    for (let i: number = 0; i < this.listeners.length; i++) {
      this.listeners[i].onDataReloaded();
    }
  }
}
