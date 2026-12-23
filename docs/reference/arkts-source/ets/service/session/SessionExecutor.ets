import { CangjieWireNode } from '../../cj/CangjieBridge';
import { RedisSession } from './Session';
import { BatchExecutor } from '../../data/DataTypes';
import { CommandExecutor } from '../../data/ValueWriter';

/**
 * 会话到数据层的显式适配器。
 *
 * 数据层只读 execute/executeBatch 两个方法，但 ArkTS 不允许把 RedisSession
 * 接口对象直接当成另一个接口使用（禁止结构化类型）。这里用类实现目标接口，
 * 既保留数据层的纯逻辑单测能力，也让编译期类型关系显式可见。
 */
export class SessionBatchExecutor implements BatchExecutor {
  private readonly session: RedisSession;

  constructor(session: RedisSession) {
    this.session = session;
  }

  executeBatch(commands: string[][], timeoutMs?: number): Promise<CangjieWireNode[]> {
    return this.session.executeBatch(commands, timeoutMs);
  }
}

/** 写命令适配器，语义与 SessionBatchExecutor 相同。 */
export class SessionCommandExecutor implements CommandExecutor {
  private readonly session: RedisSession;

  constructor(session: RedisSession) {
    this.session = session;
  }

  engineId(): string {
    return this.session.engineId();
  }

  execute(args: string[], timeoutMs?: number): Promise<CangjieWireNode> {
    return this.session.execute(args, timeoutMs);
  }
}
