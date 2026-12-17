/**
 * 格式化自检（诊断页入口）。
 *
 * 断言全部在仓颉引擎内用本地样本执行，离线可跑，不依赖当前连接；
 * 这里只把逐项结果转成诊断页可读的文本。
 */

import { RedisSession } from '../service/session/Session';
import { FormatSelfCheckItem, runFormatSelfCheck } from './FormatEngine';

export class FormatSelfCheck {
  private readonly session: RedisSession | null;
  private readonly prefix: string;

  constructor(session: RedisSession | null, prefix: string) {
    this.session = session;
    this.prefix = prefix;
  }

  async run(): Promise<string[]> {
    const items: FormatSelfCheckItem[] = await runFormatSelfCheck();
    const lines: string[] = [];
    let passed: number = 0;
    for (let i: number = 0; i < items.length; i++) {
      const item: FormatSelfCheckItem = items[i];
      if (item.ok) {
        passed += 1;
      }
      lines.push((item.ok ? '✓ ' : '✗ ') + item.name +
        (item.detail.length > 0 ? '：' + item.detail : ''));
    }
    lines.push('格式化自检 ' + passed.toString() + ' 通过 / ' +
      (items.length - passed).toString() + ' 失败');
    return lines;
  }
}
