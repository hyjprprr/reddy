import {
  cjConsoleCompleteValue, cjConsoleReplaceLastValue, cjConsoleSplitValue
} from '../cj/CangjieBridge';

/**
 * 控制台命令行解析的薄适配。
 *
 * 引号、转义与补全规则在仓颉引擎的 `console_model.cj` 中实现；这里只把返回值
 * 还原成界面使用的 `SplitResult`/`string[]`。
 */
export class SplitResult {
  args: string[] = [];
  error: string = '';
}

interface RawSplit {
  args: string[];
  error: string;
}

export function splitCommand(line: string): SplitResult {
  const raw: RawSplit = JSON.parse(cjConsoleSplitValue(line)) as RawSplit;
  const result: SplitResult = new SplitResult();
  result.args = raw.args;
  result.error = raw.error;
  return result;
}

export function completeInput(line: string, commands: string[], keys: string[]): string[] {
  return cjConsoleCompleteValue(line, commands, keys);
}

export function replaceLastToken(line: string, candidate: string): string {
  return cjConsoleReplaceLastValue(line, candidate);
}
