import { CangjieWireNode } from '../../cj/CangjieBridge';
import {
  PageRequest, ValueView, ValueRow, WriteOp, W_ADD, W_UPDATE, W_REMOVE, W_TTL,
  T_SET, SIZE_COUNT
} from '../DataTypes';
import { at, intOf, itemsOf, textOf, errorText, isError } from '../RespRead';
import { ValueHandler } from '../Handler';

/**
 * set 视图。
 *
 * 与 hash 同样用 `SSCAN` 分页，但 set 只有成员没有值，去重只需按成员名。
 * `SCARD` 是 O(1)，先取总数才能给「已加载 / 总数」的进度感——
 * 否则用户不知道还要往下滚多久。
 */
export class SetHandler extends ValueHandler {
  id(): string {
    return T_SET;
  }

  label(): string {
    return 'Set';
  }

  sizeKind(): string {
    return SIZE_COUNT;
  }

  sizeCommand(key: string): string[] {
    return ['SCARD', key];
  }

  readPlan(key: string, page: PageRequest): string[][] {
    const scan: string[] = ['SSCAN', key, page.cursor, 'COUNT', page.limit.toString()];
    if (page.match.length > 0) {
      scan.push('MATCH', page.match);
    }
    return [['SCARD', key], scan];
  }

  decode(replies: CangjieWireNode[], page: PageRequest): ValueView {
    const view: ValueView = ValueView.empty(T_SET);
    view.label = this.label();
    view.columns = ['成员'];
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
    const members: CangjieWireNode[] = parts.length > 1 ? itemsOf(parts[1]) : [];
    for (let i: number = 0; i < members.length; i++) {
      const member: string = textOf(members[i]);
      view.rows.push(new ValueRow(member, [member], true));
    }
    view.cursor = cursor;
    view.hasMore = cursor !== '0';
    return view;
  }

  writePlan(op: WriteOp): string[][] {
    if (op.kind === W_ADD) {
      return [['SADD', op.key, op.value]];
    }
    if (op.kind === W_UPDATE) {
      // set 没有改成员命令：先删旧成员再 add 新成员，两条命令缺一不可。
      if (op.field.length === 0 || op.value.length === 0 || op.field === op.value) {
        return [];
      }
      return [['SREM', op.key, op.field], ['SADD', op.key, op.value]];
    }
    if (op.kind === W_REMOVE) {
      return [['SREM', op.key, op.value]];
    }
    if (op.kind === W_TTL) {
      return [op.ttlSeconds > 0 ? ['EXPIRE', op.key, op.ttlSeconds.toString()] : ['PERSIST', op.key]];
    }
    return [];
  }
}
