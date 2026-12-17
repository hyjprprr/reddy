import { CangjieWireNode } from '../../cj/CangjieBridge';
import {
  PageRequest, ValueView, ValueRow, WriteOp, W_ADD, W_UPDATE, W_REMOVE, W_TTL,
  T_HASH, SIZE_COUNT
} from '../DataTypes';
import { at, intOf, itemsOf, textOf, errorText, isError, pairsOf } from '../RespRead';
import { ValueHandler } from '../Handler';

/**
 * hash 视图。
 *
 * 用 `HSCAN` 而不是 `HGETALL`：十万字段的 hash，`HGETALL` 一次就是几十兆，
 * 而且是一个不可中断的原子操作，服务端会把这段时间的其余请求全部堵在单线程里。
 * `HSCAN` 每次只走一小段字典，代价可控，也能中途停下。
 *
 * `HSCAN` 的已知语义：同一元素可能在不同批次里被返回多次（rehash 期间），
 * 因此追加结果时必须按字段名去重，否则列表里会出现两行同名但内容不同的字段，
 * 用户改其中一行时无法预期哪一行生效。
 */
export class HashHandler extends ValueHandler {
  id(): string {
    return T_HASH;
  }

  label(): string {
    return 'Hash';
  }

  sizeKind(): string {
    return SIZE_COUNT;
  }

  sizeCommand(key: string): string[] {
    return ['HLEN', key];
  }

  readPlan(key: string, page: PageRequest): string[][] {
    const scan: string[] = ['HSCAN', key, page.cursor, 'COUNT', page.limit.toString()];
    if (page.match.length > 0) {
      scan.push('MATCH', page.match);
    }
    return [['HLEN', key], scan];
  }

  decode(replies: CangjieWireNode[], page: PageRequest): ValueView {
    const view: ValueView = ValueView.empty(T_HASH);
    view.label = this.label();
    view.columns = ['字段', '值'];
    if (isError(replies[0])) {
      view.note = errorText(replies[0]);
      return view;
    }
    view.total = intOf(replies[0]);

    const scan: CangjieWireNode | null = at(replies, 1);
    if (scan === null) {
      return view;
    }
    if (isError(scan)) {
      view.note = errorText(scan);
      return view;
    }
    const parts: CangjieWireNode[] = itemsOf(scan);
    const cursor: string = textOf(parts.length > 0 ? parts[0] : scan);
    const flat: CangjieWireNode[] = parts.length > 1 ? itemsOf(parts[1]) : [];
    const pairs: CangjieWireNode[][] = pairsOf(flat);
    for (let i: number = 0; i < pairs.length; i++) {
      const field: string = textOf(pairs[i][0]);
      view.rows.push(new ValueRow(field, [field, textOf(pairs[i][1])], true));
    }
    view.cursor = cursor;
    view.hasMore = cursor !== '0';
    if (view.hasMore && view.rows.length === 0) {
      // 游标未归零但这一批没有字段（MATCH 过滤掉了），如实提示，避免看起来像卡住
      view.note = '本批无匹配字段，可继续加载';
    }
    return view;
  }

  writePlan(op: WriteOp): string[][] {
    if (op.kind === W_ADD || op.kind === W_UPDATE) {
      return [['HSET', op.key, op.field, op.value]];
    }
    if (op.kind === W_REMOVE) {
      return [['HDEL', op.key, op.field]];
    }
    if (op.kind === W_TTL) {
      return [op.ttlSeconds > 0 ? ['EXPIRE', op.key, op.ttlSeconds.toString()] : ['PERSIST', op.key]];
    }
    return [];
  }
}
