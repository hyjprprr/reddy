/**
 * 命令行切分。
 *
 * 终端里一条命令最终要变成 `string[]` 交给协议层，而值里带空格是常态
 * （`SET k "hello world"`）。这里只做最小但明确的规则：空白分隔、
 * 双引号包裹、反斜杠转义；引号没闭合就报错而不是猜一个结果——
 * 猜错的代价是往服务端写进去一个截断的值。
 */
export class SplitResult {
  args: string[] = [];
  /** 非空表示这一行不能执行，内容即为原因。 */
  error: string = '';
}

export function splitCommand(line: string): SplitResult {
  const result: SplitResult = new SplitResult();
  let current: string = '';
  let quoted: boolean = false;
  let started: boolean = false;

  for (let i: number = 0; i < line.length; i++) {
    const ch: string = line.charAt(i);
    if (ch === '\\' && i + 1 < line.length) {
      const next: string = line.charAt(i + 1);
      if (next === '"' || next === '\\') {
        current += next;
        started = true;
        i += 1;
        continue;
      }
    }
    if (ch === '"') {
      quoted = !quoted;
      started = true;
      continue;
    }
    if (!quoted && (ch === ' ' || ch === '\t')) {
      if (started || current.length > 0) {
        result.args.push(current);
        current = '';
        started = false;
      }
      continue;
    }
    current += ch;
    started = true;
  }

  if (quoted) {
    // 丢弃已经切出来的半截参数：调用方即使漏判 error，也不会拿着
    // `['SET','k']` 去执行一条把值吞掉的命令
    result.args = [];
    result.error = '引号未闭合';
    return result;
  }
  if (started || current.length > 0) {
    result.args.push(current);
  }
  return result;
}

/**
 * 按当前光标位置生成补全候选。
 *
 * 第一个 token 补命令名，其余补键名；只做前缀匹配，不做模糊搜索——
 * 控制台里「输入一半突然跳到一个不相干的键」比没有补全更糟。
 */
export function completeInput(line: string, commands: string[], keys: string[]): string[] {
  const parts: string[] = line.split(/\s+/);
  const atFirst: boolean = parts.length <= 1;
  const prefix: string = parts.length === 0 ? '' : parts[parts.length - 1];
  const source: string[] = atFirst ? commands : keys;
  const out: string[] = [];
  for (let i: number = 0; i < source.length && out.length < 8; i++) {
    if (source[i].indexOf(prefix) === 0 && source[i] !== prefix) {
      out.push(source[i]);
    }
  }
  return out;
}

/** 用候选替换最后一个 token，保留前面已经输入好的参数。 */
export function replaceLastToken(line: string, candidate: string): string {
  const parts: string[] = line.split(/\s+/);
  if (parts.length <= 1) {
    return candidate + ' ';
  }
  parts[parts.length - 1] = candidate;
  return parts.join(' ') + ' ';
}
