import { CangjieWireNode } from '../cj/CangjieBridge';
import { KeyMeta, PageRequest, ValueView } from './DataTypes';
import { HandlerRegistry, TypeSample } from './HandlerRegistry';
import { ValueHandler } from './Handler';
import { canSwitchView } from './ValueActions';

/** 只暴露数据层需要的执行能力，便于用假执行器做单测。 */
export interface BatchExecutor {
  executeBatch(commands: string[][], timeoutMs?: number): Promise<CangjieWireNode[]>;
}

/**
 * 读取一页内容。
 *
 * 这里不做缓存：详情页可能开着自动刷新，缓存会让「刷新」变成「显示上次的旧值」。
 * 需要减少请求的是「同一行问多个属性」这类场景，那由 `executeBatch` 合并往返解决，
 * 而不是靠缓存牺牲新鲜度。
 */
export class ValueReader {
  private readonly executor: BatchExecutor;
  private readonly registry: HandlerRegistry;
  private readonly timeoutMs: number;

  constructor(executor: BatchExecutor, registry: HandlerRegistry, timeoutMs: number = 8000) {
    this.executor = executor;
    this.registry = registry;
    this.timeoutMs = timeoutMs;
  }

  /**
   * `override` 是用户手动选择的视图类型（空串表示按自动判定）。
   * 手动切换必须绕过自动判定，否则 bitmap 误判时用户永远切不回文本视图。
   *
   * 没有手动选择时优先用 `meta.type`：它是 `KeyMetaReader` 拿着值头部样本判定出来的
   * 逻辑类型（HLL / bitmap）。如果在这里用空样本重新推断，`TYPE` 只会说 string，
   * 于是 HLL 会被当成普通字符串读——`PFCOUNT` 的调用被换成了 `GETRANGE`，
   * 界面上出现的是一屏 `HYLL…` 的二进制头。
   */
  async read(meta: KeyMeta, page: PageRequest, override: string): Promise<ValueView> {
    // override 是「同族字节的另一种看法」，不是任意改写底层类型的开关。
    // 若与 TYPE 冲突（例如 stale 的偏好让 hash 键走 string），宁可忽略它——
    // 否则会向服务端发 WRONGTYPE 命令，解码层拆错误回复还有越界风险。
    const safeOverride: string = override.length > 0 && canSwitchView(meta.rawType, override)
      ? override : '';
    const resolved: string = safeOverride.length > 0
      ? safeOverride
      : (meta.type !== meta.rawType ? meta.type : '');
    const handler: ValueHandler = this.registry.resolve(meta.rawType, meta.encoding, new TypeSample(), resolved);
    const commands: string[][] = handler.readPlan(meta.key, page);
    if (commands.length === 0) {
      const view: ValueView = ValueView.empty(handler.id());
      view.label = handler.label();
      view.note = '该类型暂无内容视图';
      return view;
    }
    const replies: CangjieWireNode[] = await this.executor.executeBatch(commands, this.timeoutMs);
    const view: ValueView = handler.decode(replies, page);
    view.type = handler.id();
    return view;
  }
}
