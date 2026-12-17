import { CangjieWireNode } from '../../cj/CangjieBridge';
import {
  PageRequest, ValueView, ValueRow, WriteOp, W_ADD, W_UPDATE, W_REMOVE, W_TRIM, W_TTL,
  T_LIST, SIZE_COUNT
} from '../DataTypes';
import { at, intOf, itemsOf, textOf, errorText, isError } from '../RespRead';
import { ValueHandler } from '../Handler';

/**
 * list 视图。
 *
 * `LRANGE` 的区间是闭区间且支持负数下标，正好匹配「按可见范围取」。`LLEN` 先取总数，
 * 界面才知道还有没有下一页——只靠「这一页返回不满」判断是不可靠的：
 * 恰好整页取完时返回就是满的，但后面可能还有元素。
 */
export class ListHandler extends ValueHandler {
  id(): string {
    return T_LIST;
  }

  label(): string {
    return 'List';
  }

  sizeKind(): string {
    return SIZE_COUNT;
  }

  sizeCommand(key: string): string[] {
    return ['LLEN', key];
  }

  readPlan(key: string, page: PageRequest): string[][] {
    const start: number = page.offset;
    const stop: number = page.offset + page.limit - 1;
    return [
      ['LLEN', key],
      ['LRANGE', key, start.toString(), stop.toString()]
    ];
  }

  decode(replies: CangjieWireNode[], page: PageRequest): ValueView {
    const view: ValueView = ValueView.empty(T_LIST);
    view.label = this.label();
    view.columns = ['#', '值'];
    if (isError(replies[0])) {
      view.note = errorText(replies[0]);
      return view;
    }
    const total: number = intOf(replies[0]);
    view.total = total;
    const slice: CangjieWireNode | null = at(replies, 1);
    if (slice === null) {
      return view;
    }
    if (isError(slice)) {
      view.note = errorText(slice);
      return view;
    }
    const items: CangjieWireNode[] = itemsOf(slice);
    for (let i: number = 0; i < items.length; i++) {
      const index: number = page.offset + i;
      view.rows.push(new ValueRow(index.toString(), [index.toString(), textOf(items[i])], true));
    }
    view.hasMore = page.offset + items.length < total;
    view.cursor = view.hasMore ? (page.offset + items.length).toString() : '';
    if (page.offset > 0 && view.rows.length === 0) {
      view.note = '该区间无元素（可能已被裁剪），总长 ' + total.toString();
    }
    return view;
  }

  writePlan(op: WriteOp): string[][] {
    if (op.kind === W_ADD) {
      // 追加到尾部：Redis 的 list 是双端队列，界面默认把新元素放在末尾更符合阅读顺序
      return [['RPUSH', op.key, op.value]];
    }
    if (op.kind === W_UPDATE) {
      return op.index >= 0 ? [['LSET', op.key, op.index.toString(), op.value]] : [];
    }
    if (op.kind === W_REMOVE) {
      /**
       * Redis 没有「按下标删除」：`LREM` 按值删。这里沿用值的语义，
       * 调用方必须把该行当前的值一并传进来；只传下标会被拒绝，而不是删错别的行。
       */
      return op.value.length > 0 ? [['LREM', op.key, '0', op.value]] : [];
    }
    if (op.kind === W_TRIM) {
      // value 承载「起始下标,结束下标」，避免再给 WriteOp 加两个只用一次的字段
      const bounds: string[] = op.value.split(',');
      return bounds.length === 2 ? [['LTRIM', op.key, bounds[0], bounds[1]]] : [];
    }
    if (op.kind === W_TTL) {
      return [op.ttlSeconds > 0 ? ['EXPIRE', op.key, op.ttlSeconds.toString()] : ['PERSIST', op.key]];
    }
    return [];
  }
}
