import {
  PageRequest, ValueView, ValueRow, WriteOp, W_ADD, W_UPDATE, W_REMOVE, W_TTL,
  T_BITMAP, T_HLL, SIZE_BYTES
} from '../DataTypes';
import { RespValue, RespBulk } from '../../protocol/resp/RespValue';
import { at, intOf, errorText, isError, textOf } from '../RespRead';
import { ValueHandler } from '../Handler';

/** 位矩阵单次最多渲染的字节数：256 字节 = 2048 个位，足够看清结构，又不至于刷屏。 */
const BITMAP_SAMPLE_BYTES: number = 256;

/**
 * bitmap 视图（底层 string）。
 *
 * 位图没有独立的类型，`TYPE` 只会说 string。真正的判定在 `Detect.looksBinary`：
 * 含控制字节的串才自动按位图展示，纯文本误判成位图的话，用户看到的是满屏方块，
 * 比「没识别出来」更糟。
 *
 * 渲染的是「字节 → 8 位」的矩阵，而不是把整串拉下来算位偏移：
 * 一个 1 MB 的位图有 800 万位，全画出来没有意义，也无法交互。
 * 置位总数用 `BITCOUNT` 直接问服务端，不自己数——自己数就等于把整串读一遍。
 */
export class BitmapHandler extends ValueHandler {
  id(): string {
    return T_BITMAP;
  }

  label(): string {
    return 'Bitmap（底层 string）';
  }

  sizeKind(): string {
    return SIZE_BYTES;
  }

  sizeCommand(key: string): string[] {
    return ['STRLEN', key];
  }

  readPlan(key: string, page: PageRequest): string[][] {
    const bytes: number = Math.min(page.limit > 0 ? page.limit : BITMAP_SAMPLE_BYTES, BITMAP_SAMPLE_BYTES);
    return [
      ['STRLEN', key],
      ['BITCOUNT', key],
      ['GETRANGE', key, '0', (bytes - 1).toString()]
    ];
  }

  decode(replies: RespValue[], page: PageRequest): ValueView {
    const view: ValueView = ValueView.empty(T_BITMAP);
    view.label = this.label();
    view.columns = ['字节偏移', '位（高位在左）', '置位数'];
    if (isError(replies[0])) {
      view.note = errorText(replies[0]);
      return view;
    }
    const bytes: number = intOf(replies[0]);
    view.total = bytes * 8;
    const countReply: RespValue | null = at(replies, 1);
    const setBits: number = countReply === null || isError(countReply) ? -1 : intOf(countReply);

    const chunk: RespValue | null = at(replies, 2);
    if (chunk === null || isError(chunk)) {
      view.note = chunk === null ? '' : errorText(chunk);
      return view;
    }
    const raw: Uint8Array = chunk instanceof RespBulk ? (chunk as RespBulk).bytes : new Uint8Array(0);
    let ones: number = 0;
    for (let i: number = 0; i < raw.length; i++) {
      const bits: string = binaryOf(raw[i]);
      let count: number = 0;
      for (let b: number = 0; b < bits.length; b++) {
        if (bits.charAt(b) === '1') {
          count += 1;
        }
      }
      ones += count;
      view.rows.push(new ValueRow(i.toString(), [i.toString(), bits, count.toString()], false));
    }
    view.truncated = bytes > raw.length;
    view.note = '置位总数 ' + (setBits >= 0 ? setBits.toString() : '未知') +
      (view.truncated ? '；矩阵仅显示前 ' + raw.length.toString() + ' 字节，共 ' + bytes.toString() + ' 字节' : '');
    if (setBits >= 0 && ones !== setBits && bytes === raw.length) {
      // 采样完整却与 BITCOUNT 不符，说明解码或取值有问题，如实报告而不是假装正常
      view.note += '（采样计数 ' + ones.toString() + '，与服务端不一致）';
    }
    return view;
  }

  writePlan(op: WriteOp): string[][] {
    if (op.kind === W_UPDATE || op.kind === W_ADD) {
      // 位图写的是单个位：index 为位偏移，value 为 0/1，缺省按置位处理
      const bit: string = op.value === '0' ? '0' : '1';
      return op.index >= 0 ? [['SETBIT', op.key, op.index.toString(), bit]] : [];
    }
    if (op.kind === W_REMOVE) {
      // 删除一位就是清零；不能删整行，否则行号与位偏移不再同源。
      return op.index >= 0 ? [['SETBIT', op.key, op.index.toString(), '0']] : [];
    }
    if (op.kind === W_TTL) {
      return [op.ttlSeconds > 0 ? ['EXPIRE', op.key, op.ttlSeconds.toString()] : ['PERSIST', op.key]];
    }
    return [];
  }
}

function binaryOf(byte: number): string {
  let text: string = '';
  for (let i: number = 7; i >= 0; i--) {
    text += ((byte >> i) & 1) === 1 ? '1' : '0';
  }
  return text;
}

/**
 * HyperLogLog 视图（底层 string）。
 *
 * HLL 是概率结构，只能回答「大约有多少个不同元素」，无法列出成员。
 * 界面必须把这一点说清楚：显示一个估算数字却不说明不可逐项读取，
 * 用户会反复尝试「展开看看」，然后以为功能坏了。
 * 识别依据是值头部的 `HYLL` 魔数，这是唯一可靠的信号。
 */
export class HllHandler extends ValueHandler {
  id(): string {
    return T_HLL;
  }

  label(): string {
    return 'HyperLogLog（底层 string）';
  }

  sizeKind(): string {
    return SIZE_BYTES;
  }

  sizeCommand(key: string): string[] {
    return ['STRLEN', key];
  }

  readPlan(key: string, page: PageRequest): string[][] {
    return [
      ['PFCOUNT', key],
      ['STRLEN', key]
    ];
  }

  decode(replies: RespValue[], page: PageRequest): ValueView {
    const view: ValueView = ValueView.empty(T_HLL);
    view.label = this.label();
    view.columns = ['估算基数'];
    if (isError(replies[0])) {
      view.note = errorText(replies[0]);
      return view;
    }
    const count: number = intOf(replies[0]);
    const bytesReply: RespValue | null = at(replies, 1);
    const bytes: number = bytesReply === null ? -1 : intOf(bytesReply);
    view.text = count.toString();
    view.total = count;
    view.rows.push(new ValueRow('card', ['约 ' + count.toString()], false));
    view.note = 'PFCOUNT 估算基数，标准误差约 0.81%' +
      (bytes >= 0 ? '；占用 ' + bytes.toString() + ' 字节' : '') +
      '。HyperLogLog 不可逐项读取，只能估算去重数量';
    return view;
  }

  writePlan(op: WriteOp): string[][] {
    if (op.kind === W_ADD) {
      return [['PFADD', op.key, op.value]];
    }
    if (op.kind === W_TTL) {
      return [op.ttlSeconds > 0 ? ['EXPIRE', op.key, op.ttlSeconds.toString()] : ['PERSIST', op.key]];
    }
    return [];
  }
}

/** 供单测取文本用（避免测试里重复实现取值逻辑）。 */
export function bitmapByteText(byte: number): string {
  return binaryOf(byte);
}

export function firstBytes(reply: RespValue): number {
  return reply instanceof RespBulk ? (reply as RespBulk).byteLength() : textOf(reply).length;
}
