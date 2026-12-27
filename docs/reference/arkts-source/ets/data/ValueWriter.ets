import { CangjieWireNode, cjValueWriteValue } from '../cj/CangjieBridge';
import { WriteOp, WriteOutcome } from './DataTypes';
import { errorText, isError } from './RespRead';

/** 暴露写回需要的会话标识；命令编排本身在仓颉引擎内完成。 */
export interface CommandExecutor {
  execute(args: string[], timeoutMs?: number): Promise<CangjieWireNode>;
  engineId(): string;
}

interface RawWriteOutcome {
  ok: boolean;
  blocked: boolean;
  unsupported: boolean;
  message: string;
  effect: string;
}

/**
 * 写入执行器：ArkTS 只把操作摊平成参数，只读拦截、命令拼装、服务端错误归一
 * 与成功提示都由仓颉引擎返回，界面不再自己决定「写什么命令」。
 */
export class ValueWriter {
  private readonly executor: CommandExecutor;
  private readonly readOnly: boolean;

  constructor(executor: CommandExecutor, readOnly: boolean) {
    this.executor = executor;
    this.readOnly = readOnly;
  }

  isReadOnly(): boolean {
    return this.readOnly;
  }

  async apply(handlerId: string, op: WriteOp): Promise<WriteOutcome> {
    const raw: RawWriteOutcome = JSON.parse(cjValueWriteValue(this.executor.engineId(), handlerId,
      op.kind, op.key, op.field, op.value, op.index, op.score, op.lat, op.ttlSeconds,
      this.readOnly)) as RawWriteOutcome;
    const outcome: WriteOutcome = new WriteOutcome();
    outcome.ok = raw.ok;
    outcome.blocked = raw.blocked;
    outcome.unsupported = raw.unsupported;
    outcome.message = raw.message;
    outcome.effect = raw.effect;
    return outcome;
  }
}

/**
 * 读取结果的错误归一：模板里到处写 `if (isError(reply))` 容易漏。
 * 返回空串表示没有错误。
 */
export function replyProblem(reply: CangjieWireNode): string {
  return isError(reply) ? errorText(reply) : '';
}
