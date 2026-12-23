import {
  SCREEN_CONNS, SCREEN_KEYS, SCREEN_VALUE, SCREEN_PUBSUB
} from './Breakpoints';
import {
  CangjieNavStateRaw, cjNavDescribeValue, cjNavPopValue, cjNavPushValue
} from '../cj/CangjieBridge';

/**
 * 窄屏导航栈。
 *
 * 只维护「当前看到第几层」，不管怎么画——层级推进/截断与面包屑文本规则
 * 在仓颉引擎的 `shell_nav.cj` 中实现；这里保留栈与选中项这两个 UI 状态。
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
    const raw: CangjieNavStateRaw = cjNavPushValue(this.stack, screen);
    this.stack = raw.stack;
    return raw.current;
  }

  /** 返回上一层；已经在根上则返回空串，调用方据此决定是否退出应用。 */
  pop(): string {
    if (this.stack.length <= 1) {
      return '';
    }
    const raw: CangjieNavStateRaw = cjNavPopValue(this.stack);
    this.stack = raw.stack;
    return raw.current;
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
    return cjNavDescribeValue(this.stack, this.selectedKey, connName);
  }
}
