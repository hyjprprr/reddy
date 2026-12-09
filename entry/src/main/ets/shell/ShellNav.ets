import {
  SCREEN_CONNS, SCREEN_KEYS, SCREEN_VALUE, SCREEN_PUBSUB
} from './Breakpoints';

/**
 * 窄屏导航栈。
 *
 * 只维护「当前看到第几层」，不管怎么画——单栏靠它逐级进出，双栏/三栏
 * 只读它的栈顶来决定选中态。把它单独拆出来是因为 ArkUI 的 NavPathStack
 * 是 UI 对象，在单测里造不出来，而「重复 push」「返回到某一层」这类
 * 顺序问题恰恰是最容易写错的部分。
 */
export class ShellNav {
  private stack: string[] = [];
  /** 当前选中的连接 id 与键名；切连接时一起清掉。 */
  connectionId: string = '';
  selectedKey: string = '';

  constructor() {
    this.stack.push(SCREEN_CONNS);
  }

  reset(screen: string): void {
    this.stack = [screen];
  }

  depth(): number {
    return this.stack.length;
  }

  current(): string {
    return this.stack[this.stack.length - 1];
  }

  root(): string {
    return this.stack[0];
  }

  /** 栈里是否已有这一层：宽屏三栏同时展示，返回操作要跳回而不是再叠一层。 */
  contains(screen: string): boolean {
    for (let i: number = 0; i < this.stack.length; i++) {
      if (this.stack[i] === screen) {
        return true;
      }
    }
    return false;
  }

  /**
   * 进入某一层。
   *
   * 已经在栈里就先截断到那一层再返回：从值详情点面包屑回键列表，
   * 语义是「回到键列表」，不是「在值详情上面再盖一个键列表」。
   */
  push(screen: string): string {
    const at: number = this.indexOf(screen);
    if (at >= 0) {
      this.stack = this.stack.slice(0, at + 1);
      return this.current();
    }
    this.stack.push(screen);
    return this.current();
  }

  /** 返回上一层；已经在根上则返回空串，调用方据此决定是否退出应用。 */
  pop(): string {
    if (this.stack.length <= 1) {
      return '';
    }
    this.stack.pop();
    return this.current();
  }

  private indexOf(screen: string): number {
    for (let i: number = 0; i < this.stack.length; i++) {
      if (this.stack[i] === screen) {
        return i;
      }
    }
    return -1;
  }

  /**
   * 选中一个键。
   *
   * 单栏要多进一层值详情；宽屏值栏本来就在旁边，栈不动，只换选中项——
   * 否则在 PC 上每点一个键都往栈里塞一层，返回键行为会变得无法预期。
   */
  selectKey(key: string, singleColumn: boolean): string {
    this.selectedKey = key;
    if (singleColumn) {
      return this.push(SCREEN_VALUE);
    }
    return this.current();
  }

  /**
   * 切换连接：键列表与选中状态必须一起清空，避免跨实例展示错误数据。
   *
   * 栈保持「连接 → 键」两层而不是直接把键当根：单栏下用户从连接列表进来，
   * 返回就该回到连接列表；把键设成根会让返回键直接退出应用。
   */
  switchConnection(connectionId: string): void {
    this.connectionId = connectionId;
    this.selectedKey = '';
    this.reset(SCREEN_CONNS);
    this.push(SCREEN_KEYS);
  }

  /**
   * 进入消息工作台：先把栈收回到连接列表，再压一层工作台。
   * 从终端/设置反复进来不会叠出多层，窄屏返回也只退一层。
   */
  openWorkbench(): string {
    this.reset(SCREEN_CONNS);
    return this.push(SCREEN_PUBSUB);
  }

  /** 离开消息工作台：栈回到根，避免下次进入残留订阅页。 */
  closeWorkbench(): string {
    this.reset(SCREEN_CONNS);
    return this.current();
  }

  /** 面包屑文本，例如「prod-cache › user:1001 › 值」。 */
  describe(connName: string): string {
    const parts: string[] = [connName.length > 0 ? connName : '未选择连接'];
    if (this.contains(SCREEN_PUBSUB)) {
      parts.push('订阅 / 发布');
      return parts.join(' › ');
    }
    if (this.contains(SCREEN_KEYS)) {
      parts.push('键');
    }
    if (this.contains(SCREEN_VALUE) && this.selectedKey.length > 0) {
      parts.push(this.selectedKey);
    }
    return parts.join(' › ');
  }
}
