/**
 * 控制台输出行模型。
 * 控制台保留结构化信息而不是把回复压成一行：数组要带序号，映射要能看出
 * 键值关系，nil 与空数组要有不同提示。渲染层只按 kind 上色和缩进。
 */
import { CangjieWireNode } from '../cj/CangjieBridge';
import { itemsOf, textOf } from '../data/RespRead';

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

/** 把任意仓颉线格式回复展开成带缩进的行；超过上限只展开前若干项并给出提示。 */
export function replyLines(reply: CangjieWireNode, indent: number = 0): ConsoleLine[] {
  const out: ConsoleLine[] = [];
  if (reply.t === 'e') {
    out.push(new ConsoleLine(textOf(reply), 'err', indent));
    return out;
  }
  if (reply.t === 'n') {
    out.push(new ConsoleLine('(nil)', 'nil', indent));
    return out;
  }
  if (reply.t === 'array' || reply.t === 'set' || reply.t === 'push') {
    const items: CangjieWireNode[] = itemsOf(reply);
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
  if (reply.t === 'm') {
    const flat: CangjieWireNode[] = itemsOf(reply);
    const entries: number = Math.floor(flat.length / 2);
    if (entries === 0) {
      out.push(new ConsoleLine('空映射', 'empty', indent));
      return out;
    }
    out.push(new ConsoleLine('映射[' + entries.toString() + ']', 'meta', indent));
    const limit: number = Math.min(entries, MAX_CHILDREN);
    for (let i: number = 0; i < limit; i++) {
      const key: string = textOf(flat[i * 2]);
      const valueLines: ConsoleLine[] = replyLines(flat[i * 2 + 1], indent + 1);
      if (valueLines.length > 0) {
        valueLines[0].text = key + ': ' + valueLines[0].text;
        for (let v: number = 0; v < valueLines.length; v++) {
          out.push(valueLines[v]);
        }
      }
    }
    if (entries > limit) {
      out.push(new ConsoleLine('… 已省略 ' + (entries - limit).toString() + ' 项',
        'note', indent + 1));
    }
    return out;
  }
  const text: string = textOf(reply);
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
