import { BatchExecutor } from '../data/ValueReader';
import {
  RespValue, RespSimple, RespErrorReply, RespInteger, RespBulk, RespNull, RespArray, RespMap, RespMapEntry,
  RespSet, RespPush, RespDouble, RespBoolean, RespBigNumber, RespVerbatim
} from '../domain/resp/RespValue';
import { CommandExecutor } from '../data/ValueWriter';
import {
  cjSessionExecuteBatchValue, CangjieBatchReply, CangjieWireNode
} from './CangjieBridge';

function childrenOf(node: CangjieWireNode): RespValue[] {
  const out: RespValue[] = [];
  const nodes: CangjieWireNode[] | undefined = node.nodes;
  if (nodes === undefined) {
    return out;
  }
  for (let i: number = 0; i < nodes.length; i++) {
    out.push(nodeToResp(nodes[i]));
  }
  return out;
}

/** 把仓颉侧的结构化 RESP 节点还原成 ArkTS 的 RespValue 树。 */
export function nodeToResp(node: CangjieWireNode): RespValue {
  if (node.t === 'i') {
    const raw: string = node.v === undefined ? '0' : node.v;
    return new RespInteger(Number(raw), raw);
  }
  if (node.t === 's') {
    return new RespSimple(node.v === undefined ? '' : node.v);
  }
  if (node.t === 'e') {
    return new RespErrorReply(node.v === undefined ? '' : node.v);
  }
  if (node.t === 'n') {
    return new RespNull();
  }
  if (node.t === 'b') {
    return new RespBulk(new Uint8Array(node.b === undefined ? new ArrayBuffer(0) : node.b));
  }
  if (node.t === 'd') {
    const raw: string = node.v === undefined ? '0' : node.v;
    return new RespDouble(Number(raw), raw);
  }
  if (node.t === 'bool') {
    return new RespBoolean(node.v === 'true');
  }
  if (node.t === 'bignum') {
    return new RespBigNumber(node.v === undefined ? '' : node.v);
  }
  if (node.t === 'verb') {
    return new RespVerbatim('txt', node.v === undefined ? '' : node.v);
  }
  if (node.t === 'set') {
    return new RespSet(childrenOf(node));
  }
  if (node.t === 'push') {
    return new RespPush(childrenOf(node));
  }
  if (node.t === 'm') {
    const flat: RespValue[] = childrenOf(node);
    const entries: RespMapEntry[] = [];
    for (let i: number = 0; i + 1 < flat.length; i += 2) {
      entries.push(new RespMapEntry(flat[i], flat[i + 1]));
    }
    return new RespMap(entries);
  }
  return new RespArray(childrenOf(node));
}

export class CangjieBatchExecutor implements BatchExecutor {
  private readonly sessionId: string;
  private readonly timeoutMs: number;

  constructor(sessionId: string, timeoutMs: number = 8000) {
    this.sessionId = sessionId;
    this.timeoutMs = timeoutMs;
  }

  async executeBatch(commands: string[][], timeoutMs?: number): Promise<RespValue[]> {
    const limit: number = timeoutMs === undefined ? this.timeoutMs : timeoutMs;
    const reply: CangjieBatchReply = cjSessionExecuteBatchValue(this.sessionId, commands, limit);
    if (!reply.ok) {
      throw new Error('仓颉批量执行失败[' + reply.errorCode + '] ' + reply.errorMessage);
    }
    const out: RespValue[] = [];
    for (let i: number = 0; i < reply.nodes.length; i++) {
      out.push(nodeToResp(reply.nodes[i]));
    }
    return out;
  }
}

export class CangjieCommandExecutor implements CommandExecutor {
  private readonly sessionId: string;
  private readonly timeoutMs: number;

  constructor(sessionId: string, timeoutMs: number = 8000) {
    this.sessionId = sessionId;
    this.timeoutMs = timeoutMs;
  }

  async execute(args: string[], timeoutMs?: number): Promise<RespValue> {
    if (args.length === 0) {
      throw new Error('空命令');
    }
    const limit: number = timeoutMs === undefined ? this.timeoutMs : timeoutMs;
    // 走批量通道拿结构化节点：单命令也保留 RESP 类型（DBSIZE 的整数、
    // INFO 的 bulk 等），不能被压成一句简单字符串。
    const reply: CangjieBatchReply = cjSessionExecuteBatchValue(this.sessionId, [args], limit);
    if (!reply.ok) {
      if (reply.errorCode === 'server_error' || reply.errorCode === 'read_only' ||
        reply.errorCode === 'wrong_type' || reply.errorCode === 'auth_failed' ||
        reply.errorCode === 'invalid_argument') {
        return new RespErrorReply(reply.errorMessage);
      }
      throw new Error('仓颉命令失败[' + reply.errorCode + '] ' + reply.errorMessage);
    }
    if (reply.nodes.length === 0) {
      throw new Error('仓颉命令无返回');
    }
    return nodeToResp(reply.nodes[0]);
  }
}