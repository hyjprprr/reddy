/**
 * 键列表的数据模型。
 *
 * 只管数据与「刷新后停在哪」，不碰 UI：`LazyForEach` 的数据源是薄薄一层包装，
 * 这样 10 万行的去重、分页、锚点恢复都能在 node 里跑单测，不用起模拟器。
 */

export const T_STRING: string = 'string';

export class KeyRow {
  key: string = '';
  type: string = T_STRING;
  /** 秒，-1 表示永久。 */
  ttl: number = -1;
  /** 元素个数或字节数，用于列表右侧的粗略提示。 */
  size: number = 0;

  constructor(key: string, type: string, ttl: number, size: number) {
    this.key = key;
    this.type = type;
    this.ttl = ttl;
    this.size = size;
  }

  /** 列表第二行的摘要文本：类型 + 规模，不放 TTL（TTL 在详情里更合适）。 */
  summary(): string {
    const unit: string = this.type === 'string' ? 'B' : ' 项';
    if (this.size <= 0) {
      return this.type;
    }
    return this.type + ' · ' + this.size.toString() + unit;
  }
}

export class KeyListModel {
  private items: KeyRow[] = [];
  private seen: Map<string, boolean> = new Map<string, boolean>();
  /** SCAN 游标；'0' 且 done 表示已经翻到底。 */
  cursor: string = '0';
  done: boolean = false;
  /** 已发出的 SCAN 轮次，用于「继续加载」提示与自检。 */
  pages: number = 0;
  /** 刷新前的首屏可见键，用于恢复滚动位置。 */
  private anchorKey: string = '';
  private anchorIndex: number = 0;

  reset(): void {
    this.items = [];
    this.seen = new Map<string, boolean>();
    this.cursor = '0';
    this.done = false;
    this.pages = 0;
    this.anchorKey = '';
    this.anchorIndex = 0;
  }

  /**
   * 用 staged 的内容整体替换当前模型，但保留当前对象身份。
   *
   * `KeyDataSource.model` 被 LazyForEach 长期持有，不能整个换对象；刷新时
   * 先在临时模型里攒齐新数据，成功后再一次性搬进来，列表才不会在 SCAN
   * 往返期间闪成空白。返回旧滚动锚点在新数据中的下标，供列表恢复位置。
   */
  replaceWith(staged: KeyListModel): number {
    const anchor: string = this.anchorKey;
    const fallback: number = this.anchorIndex;
    this.items = staged.items.slice();
    const copy: Map<string, boolean> = new Map<string, boolean>();
    staged.seen.forEach((value: boolean, key: string): void => {
      copy.set(key, value);
    });
    this.seen = copy;
    this.cursor = staged.cursor;
    this.done = staged.done;
    this.pages = staged.pages;
    this.anchorKey = staged.anchorKey;
    this.anchorIndex = staged.anchorIndex;
    if (anchor.length > 0) {
      const found: number = this.indexOfKey(anchor);
      if (found >= 0) {
        return found;
      }
    }
    if (this.items.length === 0) {
      return 0;
    }
    return fallback >= this.items.length ? this.items.length - 1 : fallback;
  }

  totalCount(): number {
    return this.items.length;
  }

  get(index: number): KeyRow {
    return this.items[index];
  }

  all(): KeyRow[] {
    return this.items;
  }

  /**
   * 本地子串过滤后的快照。只复制匹配行，不触碰原模型的游标与去重表：
   * 过滤是视图状态，不该影响已经扫描到第几页。
   */
  filteredBy(needle: string): KeyListModel {
    const out: KeyListModel = new KeyListModel();
    if (needle.length === 0) {
      out.append(this.items.slice(), this.cursor, this.done);
      return out;
    }
    const matched: KeyRow[] = [];
    for (let i: number = 0; i < this.items.length; i++) {
      if (this.items[i].key.indexOf(needle) >= 0) {
        matched.push(this.items[i]);
      }
    }
    out.append(matched, this.cursor, this.done);
    return out;
  }

  /**
   * 追加一页 SCAN 结果。
   *
   * SCAN 在 rehash 期间会重复返回同一个键，直接 concat 会让列表出现重复行
   * 而且 `ForEach` 的 key 冲突；这里按键去重并返回实际新增数，
   * 调用方据此决定是否 notifyDataAdd（新增 0 条就不该触发任何刷新）。
   */
  append(page: KeyRow[], nextCursor: string, done: boolean): number {
    let added: number = 0;
    for (let i: number = 0; i < page.length; i++) {
      const row: KeyRow = page[i];
      if (row.key.length === 0 || this.seen.has(row.key)) {
        continue;
      }
      this.seen.set(row.key, true);
      this.items.push(row);
      added += 1;
    }
    this.cursor = nextCursor;
    this.done = done;
    this.pages += 1;
    return added;
  }

  indexOfKey(key: string): number {
    if (key.length === 0) {
      return -1;
    }
    for (let i: number = 0; i < this.items.length; i++) {
      if (this.items[i].key === key) {
        return i;
      }
    }
    return -1;
  }

  /**
   * 删除一个键：摘掉行并清去重标记，返回它原来的下标（没找到返回 -1）。
   * 调用方按下标通知 LazyForEach 做最小范围刷新，而不是整表重载。
   */
  removeKey(key: string): number {
    const index: number = this.indexOfKey(key);
    if (index < 0) {
      return -1;
    }
    this.items.splice(index, 1);
    this.seen.delete(key);
    return index;
  }

  /** 记住首屏位置：只记「最上面那个仍存在的键 + 它的下标」两样。 */
  rememberAnchor(firstVisibleIndex: number): void {
    const index: number = firstVisibleIndex < 0 ? 0 : firstVisibleIndex;
    if (index >= this.items.length) {
      return;
    }
    this.anchorKey = this.items[index].key;
    this.anchorIndex = index;
  }

  /**
   * 刷新后该滚到哪一行。
   *
   * 优先按锚点键找：刷新期间前面插入了新键时，按下标恢复会让用户看到
   * 的内容整体下移（就是「跳动」）。键不在了（被删/被过滤）才退回原下标，
   * 并夹在当前长度内。
   */
  anchorAfterReload(): number {
    const found: number = this.indexOfKey(this.anchorKey);
    if (found >= 0) {
      return found;
    }
    if (this.items.length === 0) {
      return 0;
    }
    return this.anchorIndex >= this.items.length ? this.items.length - 1 : this.anchorIndex;
  }

  /** 顶部插入（新键出现在最前）——比 append 更接近刷新后的真实顺序。 */
  prepend(page: KeyRow[]): number {
    const fresh: KeyRow[] = [];
    for (let i: number = 0; i < page.length; i++) {
      const row: KeyRow = page[i];
      if (row.key.length === 0 || this.seen.has(row.key)) {
        continue;
      }
      this.seen.set(row.key, true);
      fresh.push(row);
    }
    if (fresh.length === 0) {
      return 0;
    }
    this.items = fresh.concat(this.items);
    return fresh.length;
  }

  /**
   * 造一批键用于长列表压测。
   *
   * 顶层前缀故意做得长短不一：等宽前缀时任何列表看着都不卡，
   * 只有真实键名前缀分散，才能暴露分组与省略号的问题。
   */
  generateDemo(count: number): void {
    const types: string[] = [T_STRING, 'hash', 'list', 'set', 'zset', 'stream'];
    const groups: string[] = ['user', 'order', 'cache', 'session', 'queue', 'cfg'];
    let i: number = 0;
    while (i < count) {
      const group: string = groups[i % groups.length];
      const n: number = i + 1;
      const key: string = group + ':' + n.toString() + ':' +
        (i % 3 === 0 ? 'profile' : (i % 3 === 1 ? 'detail' : 'index'));
      this.items.push(new KeyRow(key, types[i % types.length], i % 7 === 0 ? 3600 : -1,
        (i % 97) + 1));
      this.seen.set(key, true);
      i += 1;
    }
    this.done = false;
    this.cursor = 'demo';
  }
}
