import { KeyListModel, KeyRow } from './KeyListModel';

/**
 * `LazyForEach` 的数据源。
 *
 * 只是 `KeyListModel` 的一层薄包装：模型负责去重、分页与锚点，这里负责
 * 在数据变化时按最小范围通知框架刷新。整表 `onDataReloaded()` 会让列表
 * 把所有行当成新数据重建，滚动位置随之跳回顶部——所以只有在必须整表
 * 替换（切换连接、压测数据）时才用它。
 */
export class KeyDataSource implements IDataSource {
  readonly model: KeyListModel;
  private listeners: DataChangeListener[] = [];

  constructor(model?: KeyListModel) {
    this.model = model === undefined ? new KeyListModel() : model;
  }

  totalCount(): number {
    return this.model.totalCount();
  }

  getData(index: number): KeyRow {
    return this.model.get(index);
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

  /** 追加了 count 行，从 start 开始。 */
  notifyAdd(start: number, count: number): void {
    for (let i: number = 0; i < this.listeners.length; i++) {
      const listener: DataChangeListener = this.listeners[i];
      for (let n: number = 0; n < count; n++) {
        listener.onDataAdd(start + n);
      }
    }
  }

  notifyChange(index: number): void {
    for (let i: number = 0; i < this.listeners.length; i++) {
      this.listeners[i].onDataChange(index);
    }
  }

  /** 删除了 index 处的一行（左滑删键后做最小范围刷新，滚动位置不跳）。 */
  notifyRemove(index: number): void {
    for (let i: number = 0; i < this.listeners.length; i++) {
      this.listeners[i].onDataDelete(index);
    }
  }

  /** 整表替换：切连接、导入演示数据。 */
  notifyReload(): void {
    for (let i: number = 0; i < this.listeners.length; i++) {
      this.listeners[i].onDataReloaded();
    }
  }

  /** 顶部插入（刷新后新键出现在前面）。 */
  notifyPrepend(count: number): void {
    for (let i: number = 0; i < this.listeners.length; i++) {
      const listener: DataChangeListener = this.listeners[i];
      for (let n: number = 0; n < count; n++) {
        listener.onDataAdd(n);
      }
    }
  }
}
