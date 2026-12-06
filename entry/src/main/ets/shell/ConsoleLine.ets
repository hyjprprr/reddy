/**
 * 控制台输出行模型。
 *
 * 控制台保留结构化信息而不是把回复压成一行：数组要带序号，映射要能看出
 * 键值关系，nil 与空数组要有不同提示。渲染层只按 kind 上色和缩进，
 * 不在这里拼 HTML 或依赖任何 UI API。
 */
import {
  RespValue, RespErrorReply, RespArray, RespSet, RespPush, RespMap, RespNull, RespBulk
} from '../protocol/resp/RespValue';
import { textOf } from '../data/RespRead';

export class ConsoleLine {
  text: string = '';
  kind: string = 'value';
  indent: number = 0;

  constructor(text: string, kind: string = 'value', indent: number = 0) {
    this.text = text;
    this.kind = kind;
    this.indent = indent;
  }
}

const MAX_CHILDREN: number = 200;

/** 把任意 RESP 值展开成带缩进的行；超过上限只展开前若干项并给出提示。 */
export function replyLines(reply: RespValue, indent: number = 0): ConsoleLine[] {
  const out: ConsoleLine[] = [];
  if (reply instanceof RespErrorReply) {
    out.push(new ConsoleLine((reply as RespErrorReply).message, 'err', indent));
    return out;
  }
  if (reply instanceof RespNull) {
    out.push(new ConsoleLine('(nil)', 'nil', indent));
    return out;
  }
  if (reply instanceof RespArray || reply instanceof RespSet || reply instanceof RespPush) {
    const items: RespValue[] = reply instanceof RespArray ? (reply as RespArray).items
      : (reply instanceof RespSet ? (reply as RespSet).items : (reply as RespPush).items);
    if (items.length === 0) {
      out.push(new ConsoleLine('空列表', 'empty', indent));
      return out;
    }
    out.push(new ConsoleLine('数组[' + items.length.toString() + ']', 'meta', indent));
    const limit: number = Math.min(items.length, MAX_CHILDREN);
    for (let i: number = 0; i < limit; i++) {
      const child: ConsoleLine[] = replyLines(items[i], indent + 1);
      if (child.length > 0) {
        child[0].text = (i + 1).toString() + '. ' + child[0].text;
        for (let c: number = 0; c < child.length; c++) {
          out.push(child[c]);
        }
      }
    }
    if (items.length > limit) {
      out.push(new ConsoleLine('… 已省略 ' + (items.length - limit).toString() + ' 项',
        'note', indent + 1));
    }
    return out;
  }
  if (reply instanceof RespMap) {
    const entries = (reply as RespMap).entries;
    if (entries.length === 0) {
      out.push(new ConsoleLine('空映射', 'empty', indent));
      return out;
    }
    out.push(new ConsoleLine('映射[' + entries.length.toString() + ']', 'meta', indent));
    const limit: number = Math.min(entries.length, MAX_CHILDREN);
    for (let i: number = 0; i < limit; i++) {
      const key: string = textOf(entries[i].key);
      const valueLines: ConsoleLine[] = replyLines(entries[i].value, indent + 1);
      if (valueLines.length > 0) {
        valueLines[0].text = key + ': ' + valueLines[0].text;
        for (let v: number = 0; v < valueLines.length; v++) {
          out.push(valueLines[v]);
        }
      }
    }
    if (entries.length > limit) {
      out.push(new ConsoleLine('… 已省略 ' + (entries.length - limit).toString() + ' 项',
        'note', indent + 1));
    }
    return out;
  }
  const text: string = reply instanceof RespBulk ? (reply as RespBulk).text() : textOf(reply);
  const parts: string[] = text.split('\n');
  for (let i: number = 0; i < parts.length; i++) {
    out.push(new ConsoleLine(parts[i], 'value', indent));
  }
  if (out.length === 0) {
    out.push(new ConsoleLine('', 'value', indent));
  }
  return out;
}

/** 命令回显与错误提示也统一成行，便于输出上限按同一套规则统计。 */
export function textLine(text: string, kind: string = 'value'): ConsoleLine {
  return new ConsoleLine(text, kind, 0);
}
