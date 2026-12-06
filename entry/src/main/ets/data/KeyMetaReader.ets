import { KeyMeta, T_UNKNOWN, SIZE_UNKNOWN, SIZE_BYTES } from './DataTypes';
import { RespValue, RespBulk } from '../protocol/resp/RespValue';
import { at, intOf, itemsOf, numOf, textOf, errorText, isError } from './RespRead';
import { HandlerRegistry, TypeSample } from './HandlerRegistry';

/** 一批命令中的一条，带标签以便解码时按语义取值而不靠下标硬编码。 */
export class PlanStep {
  index: number;
  label: string;
  command: string[];

  constructor(index: number, label: string, command: string[]) {
    this.index = index;
    this.label = label;
    this.command = command;
  }
}

/** 一次批量读取计划：命令顺序发送，解码时按 `steps` 的同一顺序消费回复。 */
export class BatchPlan {
  steps: PlanStep[] = [];

  commands(): string[][] {
    const out: string[][] = [];
    for (let i: number = 0; i < this.steps.length; i++) {
      out.push(this.steps[i].command);
    }
    return out;
  }

  add(index: number, label: string, command: string[]): void {
    this.steps.push(new PlanStep(index, label, command));
  }
}

/**
 * 键元信息读取。
 *
 * 分两轮而不是一轮：想知道「用哪条命令估算体积」必须先知道 TYPE，想知道「是不是 HLL」
 * 必须先拿到值头部。硬凑成一轮只能对所有键盲发所有命令，其中大半会返回 WRONGTYPE，
 * 既浪费往返也让日志充满噪声。两轮仍然是批量流水线，10 个键是 6 条命令/轮，
 * 不是 10 次串行往返。
 *
 * 体积一律走低成本命令，绝不为了估算而取值：`STRLEN`、`HLEN`、`LLEN`、`SCARD`、`ZCARD`、`XLEN`
 * 都是 O(1)；`MEMORY USAGE` 只在没有更便宜的选择时使用（JSON）。
 */
export class KeyMetaReader {
  /**
   * 第一轮：类型、编码、TTL。
   * TTL 返回 -2 表示键已不存在——这是并发删除的信号，必须让上层知道，
   * 否则界面会继续显示一个已经被别人删掉的键。
   */
  static phaseOnePlan(keys: string[]): BatchPlan {
    const plan: BatchPlan = new BatchPlan();
    for (let i: number = 0; i < keys.length; i++) {
      plan.add(i, 'type', ['TYPE', keys[i]]);
      plan.add(i, 'encoding', ['OBJECT', 'ENCODING', keys[i]]);
      plan.add(i, 'ttl', ['TTL', keys[i]]);
    }
    return plan;
  }

  static decodePhaseOne(plan: BatchPlan, replies: RespValue[], keys: string[]): KeyMeta[] {
    const metas: KeyMeta[] = [];
    for (let i: number = 0; i < keys.length; i++) {
      const meta: KeyMeta = new KeyMeta();
      meta.key = keys[i];
      metas.push(meta);
    }
    for (let s: number = 0; s < plan.steps.length; s++) {
      const step: PlanStep = plan.steps[s];
      const meta: KeyMeta = metas[step.index];
      const reply: RespValue | null = at(replies, s);
      if (reply === null) {
        continue;
      }
      if (step.label === 'type') {
        const raw: string = textOf(reply);
        meta.rawType = raw.length > 0 ? raw.toLowerCase() : T_UNKNOWN;
        meta.type = meta.rawType;
      } else if (step.label === 'encoding') {
        meta.encoding = isError(reply) ? '' : textOf(reply);
      } else if (step.label === 'ttl') {
        const ttl: number = intOf(reply);
        meta.ttl = ttl;
        if (ttl === -2) {
          meta.exists = false;
          meta.rawType = T_UNKNOWN;
          meta.type = T_UNKNOWN;
        }
      }
    }
    return metas;
  }

  /**
   * 第二轮：按类型的体积命令，以及判定用的极小样本。
   * 样本只有 16 字节（string）或 3 个分值（zset），与「不得为估算拉全量值」不冲突。
   */
  static phaseTwoPlan(metas: KeyMeta[], registry: HandlerRegistry): BatchPlan {
    const plan: BatchPlan = new BatchPlan();
    for (let i: number = 0; i < metas.length; i++) {
      const meta: KeyMeta = metas[i];
      if (!meta.exists) {
        continue;
      }
      const handler = registry.resolve(meta.rawType, meta.encoding, new TypeSample(), '');
      const sizeCommand: string[] = handler.sizeCommand(meta.key);
      if (sizeCommand.length > 0) {
        plan.add(i, 'size', sizeCommand);
      }
      if (meta.rawType === 'string') {
        plan.add(i, 'head', ['GETRANGE', meta.key, '0', '15']);
      } else if (meta.rawType === 'zset') {
        plan.add(i, 'score', ['ZRANGE', meta.key, '0', '2', 'WITHSCORES']);
      }
    }
    return plan;
  }

  /**
   * 解第二轮并回填元信息。
   *
   * `OBJECT ENCODING` 对不存在的键会报错，此时 encoding 留空——
   * 界面显示「—」比显示一条 ERR 更有用，错误本身已经由 `exists=false` 表达了。
   */
  static decodePhaseTwo(plan: BatchPlan, replies: RespValue[], metas: KeyMeta[],
    registry: HandlerRegistry): KeyMeta[] {
    for (let s: number = 0; s < plan.steps.length; s++) {
      const step: PlanStep = plan.steps[s];
      const meta: KeyMeta = metas[step.index];
      const reply: RespValue | null = at(replies, s);
      if (reply === null) {
        continue;
      }
      if (step.label === 'size') {
        if (isError(reply)) {
          meta.size = -1;
          meta.sizeKind = SIZE_UNKNOWN;
        } else {
          meta.size = intOf(reply);
          meta.sizeKind = registry.resolve(meta.rawType, meta.encoding, new TypeSample(), '').sizeKind();
          meta.sizeSource = step.command[0];
        }
        continue;
      }
      if (step.label === 'head') {
        const bytes: Uint8Array = reply instanceof RespBulk ? (reply as RespBulk).bytes : new Uint8Array(0);
        const sample: TypeSample = new TypeSample();
        sample.headBytes = bytes;
        meta.type = registry.resolve(meta.rawType, meta.encoding, sample, '').id();
        continue;
      }
      if (step.label === 'score') {
        const scores: number[] = scoresOf(reply);
        const sample: TypeSample = new TypeSample();
        sample.scores = scores;
        meta.type = registry.resolve(meta.rawType, meta.encoding, sample, '').id();
        meta.suggestGeo = HandlerRegistry.geoSuggestion(sample);
      }
    }
    // 没有体积命令的类型（未知类型）也不能留着 -1 被误读成「0 字节」
    for (let i: number = 0; i < metas.length; i++) {
      const meta: KeyMeta = metas[i];
      if (meta.exists && meta.sizeSource.length === 0) {
        meta.sizeKind = SIZE_UNKNOWN;
        if (meta.rawType === 'string') {
          meta.sizeKind = SIZE_BYTES;
        }
      }
    }
    return metas;
  }
}

function scoresOf(reply: RespValue): number[] {
  const out: number[] = [];
  const items: RespValue[] = itemsOf(reply);
  if (items.length > 0 && items[0].kind === 'array') {
    for (let i: number = 0; i < items.length; i++) {
      const pair: RespValue[] = itemsOf(items[i]);
      if (pair.length >= 2) {
        out.push(numOf(pair[1]));
      }
    }
    return out;
  }
  for (let i: number = 1; i < items.length; i += 2) {
    out.push(numOf(items[i]));
  }
  return out;
}
/** 供单测断言「体积命令是否与类型匹配」。 */
export function sizeCommandOf(meta: KeyMeta, registry: HandlerRegistry): string {
  return registry.resolve(meta.rawType, meta.encoding, new TypeSample(), '').sizeCommand(meta.key).join(' ');
}

/** 错误文本透传（体积命令失败时用）。 */
export function sizeError(reply: RespValue): string {
  return isError(reply) ? errorText(reply) : '';
}
