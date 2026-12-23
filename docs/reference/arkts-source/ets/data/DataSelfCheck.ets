/**
 * 数据自检（诊断页入口）。
 *
 * 判定与执行都已在仓颉引擎内完成：这里只把会话 id 交给桥，取回逐项结果并转成
 * 诊断页可读的文本。连接不可达、单项失败都不会抛异常，报告始终完整返回。
 */

import { RedisSession } from '../service/session/Session';
import { CangjieSession } from '../service/session/CangjieSession';
import { cjValueSelfCheckValue, CangjieSelfCheckItem, CangjieValueSelfCheckResult } from '../cj/CangjieBridge';



export class DataSelfCheck {
  private readonly session: RedisSession;
  private readonly prefix: string;
  private readonly hasJson: boolean;

  constructor(session: RedisSession, prefix: string, hasJson: boolean) {
    this.session = session;
    this.prefix = prefix;
    this.hasJson = hasJson;
  }

  async run(): Promise<string[]> {
    const engineId: string = this.engineId();
    if (engineId.length === 0) {
      return ['数据自检需要仓颉会话，当前会话不可用'];
    }
    const result: CangjieValueSelfCheckResult = cjValueSelfCheckValue(engineId, this.hasJson, this.prefix);
    if (!result.ok) {
      return ['数据自检失败：' + result.errorMessage];
    }
    const lines: string[] = [];
    for (let i: number = 0; i < result.items.length; i++) {
      const item: CangjieSelfCheckItem = result.items[i];
      let text: string = (item.ok ? '✓ ' : '✗ ') + item.name;
      if (item.detail.length > 0) {
        text = text + '：' + item.detail;
      }
      if (!item.ok && item.category.length > 0) {
        text = text + '（' + item.category + '）';
      }
      lines.push(text);
    }
    lines.push(result.summary);
    return lines;
  }

  private engineId(): string {
    if (this.session instanceof CangjieSession) {
      return this.session.engineId();
    }
    return '';
  }
}
