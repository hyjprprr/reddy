import { CangjieWireNode } from '../../cj/CangjieBridge';
import {
  PageRequest, ValueView, ValueRow, WriteOp, W_ADD, W_REMOVE, W_TTL,
  T_STREAM, SIZE_COUNT
} from '../DataTypes';
import { at, intOf, itemsOf, mapEntriesOf, textOf, errorText, isError, pairsOf } from '../RespRead';
import { ValueHandler } from '../Handler';

/**
 * stream 视图。
 *
 * 时间线倒序：`XREVRANGE key + - COUNT n`。新消息在写入侧追加，读的人关心最新的，
 * 正序需要读完整个 stream 才知道末尾在哪，代价随长度线性增长。
 *
 * `XREVRANGE` 不支持 offset，所以「翻页」只能多取 `offset + limit` 条再切片。
 * 这对第一页没有代价，深翻页会重复读取已有部分；stream 的实际使用中深翻页很少，
 * 与其为它引入游标状态（stream 的游标是消息 ID，需要与 `END` 配合且会在并发写入时漏消息），
 * 不如把代价留在可预期的一侧。
 */
export class StreamHandler extends ValueHandler {
  id(): string {
    return T_STREAM;
  }

  label(): string {
    return 'Stream';
  }

  sizeKind(): string {
    return SIZE_COUNT;
  }

  sizeCommand(key: string): string[] {
    return ['XLEN', key];
  }

  readPlan(key: string, page: PageRequest): string[][] {
    const want: number = page.offset + page.limit;
    return [
      ['XLEN', key],
      ['XREVRANGE', key, '+', '-', 'COUNT', want.toString()],
      ['XINFO', 'GROUPS', key]
    ];
  }

  decode(replies: CangjieWireNode[], page: PageRequest): ValueView {
    const view: ValueView = ValueView.empty(T_STREAM);
    view.label = this.label();
    view.columns = ['消息 ID', '字段'];
    if (isError(replies[0])) {
      view.note = errorText(replies[0]);
      return view;
    }
    const total: number = intOf(replies[0]);
    view.total = total;

    const range: CangjieWireNode | null = at(replies, 1);
    if (range !== null && !isError(range)) {
      const messages: CangjieWireNode[] = itemsOf(range);
      for (let i: number = page.offset; i < messages.length && view.rows.length < page.limit; i++) {
        const pair: CangjieWireNode[] = itemsOf(messages[i]);
        const id: string = textOf(pair.length > 0 ? pair[0] : messages[i]);
        const fields: CangjieWireNode[] = pair.length > 1 ? itemsOf(pair[1]) : [];
        view.rows.push(new ValueRow(id, [id, joinFields(fields)], true));
      }
      view.hasMore = total > page.offset + view.rows.length;
    } else if (range !== null) {
      view.note = errorText(range);
    }

    const groups: CangjieWireNode | null = at(replies, 2);
    view.note = this.describeGroups(groups, view.note);
    return view;
  }

  /**
   * 消费组摘要。
   *
   * `lag` 与 `pending` 是判断「有没有积压」的唯一依据，比消息总数有用得多。
   * RESP2 下 `XINFO GROUPS` 返回字段值扁平数组，RESP3 下是 map；两种都解，
   * 否则换个协议版本整段摘要就变成空白。
   */
  private describeGroups(reply: CangjieWireNode | null, prefix: string): string {
    if (reply === null) {
      return prefix;
    }
    if (isError(reply)) {
      // 键不是 stream 时这里会是 WRONGTYPE，把原文带回上层更利于定位
      return prefix.length > 0 ? prefix + ' · ' + errorText(reply) : errorText(reply);
    }
    const groups: CangjieWireNode[] = itemsOf(reply);
    if (groups.length === 0) {
      return prefix.length > 0 ? prefix : '无消费组';
    }
    const lines: string[] = [];
    for (let i: number = 0; i < groups.length; i++) {
      const entry: CangjieWireNode = groups[i];
      const flat: CangjieWireNode[] = entry.t === 'm' ? mapEntriesOf(entry) : itemsOf(entry);
      const pairs: CangjieWireNode[][] = pairsOf(flat);
      let name: string = '';
      let consumers: number = 0;
      let pending: number = 0;
      let lag: number = -1;
      for (let p: number = 0; p < pairs.length; p++) {
        const field: string = textOf(pairs[p][0]);
        if (field === 'name') {
          name = textOf(pairs[p][1]);
        } else if (field === 'consumers') {
          consumers = intOf(pairs[p][1]);
        } else if (field === 'pending') {
          pending = intOf(pairs[p][1]);
        } else if (field === 'lag') {
          lag = intOf(pairs[p][1]);
        }
      }
      lines.push(name + '（消费者 ' + consumers.toString() + '，pending ' + pending.toString() +
        '，lag ' + (lag < 0 ? '未知' : lag.toString()) + '）');
    }
    const summary: string = '消费组：' + lines.join('；');
    return prefix.length > 0 ? prefix + ' · ' + summary : summary;
  }

  writePlan(op: WriteOp): string[][] {
    if (op.kind === W_ADD) {
      // `*` 让服务端生成毫秒时间戳 ID：客户端本地时钟可能回拨，自己发 ID 会产生乱序
      return [['XADD', op.key, '*', op.field, op.value]];
    }
    if (op.kind === W_REMOVE) {
      return op.value.length > 0 ? [['XDEL', op.key, op.value]] : [];
    }
    if (op.kind === W_TTL) {
      return [op.ttlSeconds > 0 ? ['EXPIRE', op.key, op.ttlSeconds.toString()] : ['PERSIST', op.key]];
    }
    return [];
  }
}

/** stream 消息的字段是扁平 [名, 值, 名, 值…]，拼成 `a=1 b=2`。 */
function joinFields(fields: CangjieWireNode[]): string {
  const pairs: CangjieWireNode[][] = pairsOf(fields);
  const parts: string[] = [];
  for (let i: number = 0; i < pairs.length; i++) {
    parts.push(textOf(pairs[i][0]) + '=' + textOf(pairs[i][1]));
  }
  return parts.join('  ');
}

/** 供单测直接验证扁平/映射两种消费组形态。 */
export function decodeGroupEntry(entry: CangjieWireNode): string {
  const flat: CangjieWireNode[] = (entry.t === 'array' || entry.t === 'm')
    ? (entry.t === 'm' ? mapEntriesOf(entry) : itemsOf(entry)) : [];
  const pairs: CangjieWireNode[][] = pairsOf(flat);
  const parts: string[] = [];
  for (let i: number = 0; i < pairs.length; i++) {
    parts.push(textOf(pairs[i][0]) + '=' + textOf(pairs[i][1]));
  }
  return parts.join(',');
}
