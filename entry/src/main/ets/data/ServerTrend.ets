/**
 * 服务端趋势序列。
 *
 * 只在客户端内存里维护，绝不写回服务端。长度固定，视图不可见时由调用方
 * 停掉定时器；每次采样只发一条 INFO，命令数不随键数量增长。
 */

export class TrendSample {
  memory: number = -1;
  ops: number = -1;
  at: number = 0;

  constructor(memory: number, ops: number, at: number) {
    this.memory = memory;
    this.ops = ops;
    this.at = at;
  }
}

export class ServerTrend {
  private samples: TrendSample[] = [];
  readonly limit: number;

  constructor(limit: number = 30) {
    this.limit = limit > 0 ? limit : 30;
  }

  push(sample: TrendSample): void {
    this.samples.push(sample);
    while (this.samples.length > this.limit) {
      this.samples.shift();
    }
  }

  all(): TrendSample[] {
    return this.samples;
  }

  size(): number {
    return this.samples.length;
  }

  clear(): void {
    this.samples = [];
  }

  /** 归一化到 0..1，供条形图使用；全为无效值时返回 0。 */
  ratioAt(index: number, field: 'memory' | 'ops'): number {
    if (this.samples.length === 0 || index < 0 || index >= this.samples.length) {
      return 0;
    }
    let max: number = 0;
    for (let i: number = 0; i < this.samples.length; i++) {
      const value: number = field === 'memory' ? this.samples[i].memory : this.samples[i].ops;
      if (value > max) {
        max = value;
      }
    }
    if (max <= 0) {
      return 0;
    }
    const current: number = field === 'memory'
      ? this.samples[index].memory : this.samples[index].ops;
    return current > 0 ? current / max : 0;
  }
}
