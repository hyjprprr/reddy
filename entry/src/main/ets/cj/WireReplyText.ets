import { CangjieWireNode } from './CangjieBridge';
import { bulkBytes, itemsOf, textOf } from '../data/RespRead';

/**
 * 供 UI 展示：把任意仓颉线格式回复压成一行文本。
 * 每种类型都必须给出「值」而不是类型名，数组只报长度，展开是界面的职责。
 */
export function replyText(value: CangjieWireNode): string {
  if (value.t === 'e') {
    return 'ERR ' + textOf(value);
  }
  if (value.t === 's' || value.t === 'i' || value.t === 'd' || value.t === 'bignum' ||
    value.t === 'verb' || value.t === 'bool') {
    return textOf(value);
  }
  if (value.t === 'b') {
    const bytes: Uint8Array = bulkBytes(value);
    const text: string = textOf(value);
    return text.length > 120
      ? text.substring(0, 120) + '…（共 ' + bytes.length.toString() + ' 字节）'
      : text;
  }
  if (value.t === 'n') {
    return '(nil)';
  }
  if (value.t === 'array') {
    return '数组[' + itemsOf(value).length.toString() + ']';
  }
  if (value.t === 'set') {
    return '集合[' + itemsOf(value).length.toString() + ']';
  }
  if (value.t === 'm') {
    return '映射[' + (itemsOf(value).length / 2).toString() + ']';
  }
  if (value.t === 'push') {
    return '推送[' + itemsOf(value).length.toString() + ']';
  }
  return value.t;
}
