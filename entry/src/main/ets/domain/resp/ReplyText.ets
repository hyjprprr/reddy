import {
  RespValue, RespSimple, RespErrorReply, RespBulk, RespInteger, RespNull, RespArray, RespSet, RespMap, RespPush,
  RespBoolean, RespDouble, RespBigNumber, RespVerbatim
} from './RespValue';

/**
 * 供 UI 展示：把任意回复压成一行文本。
 *
 * 每种类型都必须给出**值**而不是类型名：一个数据库工具如果对 `DEL` 显示
 * 「integer」，用户就只能靠猜。数组只报长度，展开是界面的职责。
 */
export function replyText(value: RespValue): string {
  if (value instanceof RespSimple) {
    return value.text;
  }
  if (value instanceof RespErrorReply) {
    return 'ERR ' + value.message;
  }
  if (value instanceof RespBulk) {
    const text: string = value.text();
    return text.length > 120 ? text.substring(0, 120) + '…（共 ' + value.byteLength().toString() + ' 字节）' : text;
  }
  if (value instanceof RespInteger) {
    return value.raw;
  }
  if (value instanceof RespNull) {
    return '(nil)';
  }
  if (value instanceof RespArray) {
    return '数组[' + value.size().toString() + ']';
  }
  if (value instanceof RespSet) {
    return '集合[' + value.items.length.toString() + ']';
  }
  if (value instanceof RespMap) {
    return '映射[' + value.size().toString() + ']';
  }
  if (value instanceof RespPush) {
    return '推送[' + value.size().toString() + ']';
  }
  if (value instanceof RespBoolean) {
    return value.value ? 'true' : 'false';
  }
  if (value instanceof RespDouble) {
    return value.raw;
  }
  if (value instanceof RespBigNumber) {
    return value.digits;
  }
  if (value instanceof RespVerbatim) {
    return value.text;
  }
  return value.kind;
}
