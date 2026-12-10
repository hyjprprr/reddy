import {
  PageRequest, ValueView, ValueRow, WriteOp, W_SET, W_TTL,
  T_STRING, T_JSON, SIZE_BYTES
} from '../DataTypes';
import { RespValue, RespBulk } from '../../protocol/resp/RespValue';
import { at, intOf, textOf, errorText, isError } from '../RespRead';
import { ValueHandler } from '../Handler';
import { truncationHint } from '../../format/Limits';

/**
 * string 视图。
 *
 * 分页用 `GETRANGE` 而不是 `GET`：一个 100 MB 的字符串，`GET` 会把整块内容搬进内存，
 * 界面只为显示前几行却要先等几百兆。`STRLEN` 与 `GETRANGE` 都是 O(1)～O(片段)，
 * 代价稳定。
 *
 * 注意 `GETRANGE` 的偏移是字节而非字符：一页的边界可能切断一个多字节字符，
 * 界面显示会出现一个替换符，翻页时不会丢内容。这里不做对齐，
 * 因为对齐需要额外读一次并可能把整页缩得很短，得不偿失。
 */
export class StringHandler extends ValueHandler {
  id(): string {
    return T_STRING;
  }

  label(): string {
    return 'String';
  }

  sizeKind(): string {
    return SIZE_BYTES;
  }

  sizeCommand(key: string): string[] {
    return ['STRLEN', key];
  }

  readPlan(key: string, page: PageRequest): string[][] {
    const start: number = page.offset;
    const stop: number = page.offset + page.limit - 1;
    return [
      ['STRLEN', key],
      ['GETRANGE', key, start.toString(), stop.toString()]
    ];
  }

  decode(replies: RespValue[], page: PageRequest): ValueView {
    const view: ValueView = ValueView.empty(T_STRING);
    view.label = this.label();
    view.columns = ['值'];
    if (isError(replies[0])) {
      view.note = errorText(replies[0]);
      return view;
    }
    const total: number = intOf(replies[0]);
    view.total = total;
    const chunk: RespValue | null = at(replies, 1);
    view.text = chunk instanceof RespBulk ? (chunk as RespBulk).text() : textOf(chunk === null ? replies[0] : chunk);
    if (chunk !== null && isError(chunk)) {
      view.note = errorText(chunk);
      view.text = '';
    }
    view.hasMore = total > page.offset + page.limit;
    view.truncated = view.hasMore;
    view.cursor = view.hasMore ? (page.offset + page.limit).toString() : '';
    if (total > page.limit && page.offset === 0) {
      // 用统一的截断文案：`仅显示前 65536 字节，共 471171 字节` 这种原始字节数
      // 用户一眼读不出量级，`已截断，仅加载前 64 KB，共 460 KB` 才有意义。
      view.note = truncationHint(page.limit, total);
    }
    return view;
  }

  writePlan(op: WriteOp): string[][] {
    if (op.kind === W_SET) {
      return [['SET', op.key, op.value]];
    }
    if (op.kind === W_TTL) {
      return [op.ttlSeconds > 0 ? ['EXPIRE', op.key, op.ttlSeconds.toString()] : ['PERSIST', op.key]];
    }
    return [];
  }
}

/**
 * RedisJSON 模块类型。
 *
 * 只在模块存在时才会被注册表选中；`JSON.GET` 返回的是一段 JSON 文本，
 * 这里做一次缩进以提升可读性，但如果服务端返回的不是合法 JSON（例如路径表达式的结果集），
 * 就原样显示——格式化失败不能变成「内容丢失」。
 */
export class JsonHandler extends ValueHandler {
  id(): string {
    return T_JSON;
  }

  label(): string {
    return 'JSON';
  }

  sizeKind(): string {
    return SIZE_BYTES;
  }

  sizeCommand(key: string): string[] {
    return ['MEMORY', 'USAGE', key];
  }

  readPlan(key: string, page: PageRequest): string[][] {
    return [['JSON.GET', key]];
  }

  decode(replies: RespValue[], page: PageRequest): ValueView {
    const view: ValueView = ValueView.empty(T_JSON);
    view.label = this.label();
    view.columns = ['JSON'];
    const reply: RespValue | null = at(replies, 0);
    if (reply === null) {
      return view;
    }
    if (isError(reply)) {
      view.note = errorText(reply);
      return view;
    }
    const raw: string = textOf(reply);
    view.text = prettyJson(raw);
    view.total = raw.length;
    view.note = 'RedisJSON 模块键，写入使用 JSON.SET <key> $ <value>';
    return view;
  }

  writePlan(op: WriteOp): string[][] {
    if (op.kind === W_SET) {
      return [['JSON.SET', op.key, '$', op.value]];
    }
    if (op.kind === W_TTL) {
      return [op.ttlSeconds > 0 ? ['EXPIRE', op.key, op.ttlSeconds.toString()] : ['PERSIST', op.key]];
    }
    return [];
  }
}

/** 缩进失败就返回原文：宁可显示一行挤在一起的 JSON，也不能显示空。 */
function prettyJson(raw: string): string {
  try {
    const parsed: Object = JSON.parse(raw) as Object;
    return JSON.stringify(parsed, null, 2);
  } catch (err) {
    return raw;
  }
}
