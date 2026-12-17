/**
 * 控制台执行出口。
 *
 * 命令切分、只读拦截、RESP 展开与 SELECT 提示都在仓颉引擎内完成；
 * ArkTS 只把返回的行模型交给终端渲染，不再解析 RespValue。
 */

import { ConsoleLine } from '../shell/ConsoleLine';
import { engineAsync } from '../format/FormatEngine';
import { cjConsoleRunValue } from '../cj/CangjieBridge';

interface RawConsoleLine {
  text: string;
  kind: string;
  indent: number;
}

interface RawConsoleReply {
  ok: boolean;
  lines?: RawConsoleLine[];
  elapsedMs?: number;
  errorCode?: string;
  errorMessage?: string;
}

export class ConsoleExecution {
  ok: boolean = false;
  lines: ConsoleLine[] = [];
  elapsedMs: number = 0;
  errorCode: string = '';
  errorMessage: string = '';

  static fail(message: string): ConsoleExecution {
    const result: ConsoleExecution = new ConsoleExecution();
    result.errorCode = 'command_failed';
    result.errorMessage = message;
    result.lines = [new ConsoleLine(message, 'err', 0)];
    return result;
  }
}

export class ConsoleEngine {
  private static seq: number = 0;

  private static nextId(): string {
    ConsoleEngine.seq = ConsoleEngine.seq + 1;
    return 'con-' + Date.now().toString() + '-' + ConsoleEngine.seq.toString();
  }

  static async run(sessionId: string, line: string, readOnly: boolean): Promise<ConsoleExecution> {
    const requestId: string = ConsoleEngine.nextId();
    const text: string = await engineAsync(requestId,
      (): string => cjConsoleRunValue(requestId, sessionId, line, readOnly), 60000);
    if (text.length === 0) {
      return ConsoleExecution.fail('命令执行超时');
    }
    const raw: RawConsoleReply = JSON.parse(text) as RawConsoleReply;
    const result: ConsoleExecution = new ConsoleExecution();
    result.ok = raw.ok === true;
    result.elapsedMs = raw.elapsedMs === undefined ? 0 : raw.elapsedMs;
    result.errorCode = raw.errorCode === undefined ? '' : raw.errorCode;
    result.errorMessage = raw.errorMessage === undefined ? '' : raw.errorMessage;
    const lines: ConsoleLine[] = [];
    if (raw.lines !== undefined) {
      for (let i: number = 0; i < raw.lines.length; i++) {
        const item: RawConsoleLine = raw.lines[i];
        lines.push(new ConsoleLine(item.text, item.kind, item.indent));
      }
    }
    result.lines = lines;
    return result;
  }
}
