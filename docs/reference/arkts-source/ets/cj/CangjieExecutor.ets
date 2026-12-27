import {
  CangjieBatchReply, CangjieWireNode, cjCmdExecuteBatchValue
} from './CangjieBridge';
import { BatchExecutor } from '../data/DataTypes';
import { CommandExecutor } from '../data/ValueWriter';

/**
 * 命令执行器：直接把仓颉的线格式节点交给上层，不再在 ArkTS 侧还原 RESP 类树。
 * 单命令也走批量通道，保留整数 / bulk 等类型信息。
 */
export class CangjieBatchExecutor implements BatchExecutor {
  private readonly sessionId: string;
  private readonly timeoutMs: number;

  constructor(sessionId: string, timeoutMs: number = 8000) {
    this.sessionId = sessionId;
    this.timeoutMs = timeoutMs;
  }

  async executeBatch(commands: string[][], timeoutMs?: number): Promise<CangjieWireNode[]> {
    const limit: number = timeoutMs === undefined ? this.timeoutMs : timeoutMs;
    const reply: CangjieBatchReply = cjCmdExecuteBatchValue(this.sessionId, commands, limit);
    if (!reply.ok) {
      throw new Error('仓颉批量执行失败[' + reply.errorCode + '] ' + reply.errorMessage);
    }
    return reply.nodes;
  }
}

export class CangjieCommandExecutor implements CommandExecutor {
  private readonly sessionId: string;
  private readonly timeoutMs: number;

  constructor(sessionId: string, timeoutMs: number = 8000) {
    this.sessionId = sessionId;
    this.timeoutMs = timeoutMs;
  }

  engineId(): string {
    return this.sessionId;
  }

  async execute(args: string[], timeoutMs?: number): Promise<CangjieWireNode> {
    if (args.length === 0) {
      throw new Error('空命令');
    }
    const limit: number = timeoutMs === undefined ? this.timeoutMs : timeoutMs;
    const reply: CangjieBatchReply = cjCmdExecuteBatchValue(this.sessionId, [args], limit);
    if (!reply.ok) {
      if (reply.errorCode === 'server_error' || reply.errorCode === 'read_only' ||
        reply.errorCode === 'wrong_type' || reply.errorCode === 'auth_failed' ||
        reply.errorCode === 'invalid_argument') {
        const errorNode: CangjieWireNode = { t: 'e', v: reply.errorMessage };
        return errorNode;
      }
      throw new Error('仓颉命令失败[' + reply.errorCode + '] ' + reply.errorMessage);
    }
    if (reply.nodes.length === 0) {
      throw new Error('仓颉命令无返回');
    }
    return reply.nodes[0];
  }
}
