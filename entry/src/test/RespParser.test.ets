import { describe, it, expect } from '@ohos/hypium';
import {
  RespStreamParser, ParseResult, STATUS_VALUE, STATUS_NEED_MORE, STATUS_ERROR
} from '../../main/ets/protocol/resp/RespParser';
import { debugValue } from '../../main/ets/protocol/resp/RespDebug';
import { utf8Encode } from '../../main/ets/protocol/resp/Utf8';
import {
  PARSE_CASES, BINARY_PARSE_CASES, FAULT_CASES, SPLIT_CASES, ParseCase, BinaryParseCase,
  FaultCase, SplitCase, deepNesting
} from './cases/RespCases';

/**
 * 表驱动断言：把每个用例的失败原因收集成字符串，最后一次性断言为空。
 * 这样一次运行就能看到全部不一致，而不是在第一个失败处停下。
 */
function describeValue(result: ParseResult): string {
  if (result.value === null) {
    return '<null>';
  }
  return debugValue(result.value);
}

export default function respParserTest() {
  describe('respParser', () => {

    it('parse_each_type_single_chunk', 0, () => {
      const failures: string[] = [];
      for (let i: number = 0; i < PARSE_CASES.length; i++) {
        const c: ParseCase = PARSE_CASES[i];
        const parser: RespStreamParser = new RespStreamParser();
        for (let k: number = 0; k < c.chunks.length; k++) {
          parser.push(utf8Encode(c.chunks[k]));
        }
        const result: ParseResult = parser.next();
        if (result.status !== STATUS_VALUE) {
          failures.push(c.name + ' -> status=' + result.status + ' (' + result.message + ')');
          continue;
        }
        const got: string = describeValue(result);
        if (got !== c.expected) {
          failures.push(c.name + ' -> expected ' + c.expected + ' got ' + got);
        }
        if (parser.pending() !== 0) {
          failures.push(c.name + ' -> leftover ' + parser.pending().toString() + ' bytes');
        }
      }
      expect(failures.join(' | ')).assertEqual('');
    });

    it('parse_binary_bulk', 0, () => {
      const failures: string[] = [];
      for (let i: number = 0; i < BINARY_PARSE_CASES.length; i++) {
        const c: BinaryParseCase = BINARY_PARSE_CASES[i];
        const parser: RespStreamParser = new RespStreamParser();
        parser.push(new Uint8Array(c.payload));
        const result: ParseResult = parser.next();
        const got: string = result.status === STATUS_VALUE ? describeValue(result) : result.status;
        if (got !== c.expected) {
          failures.push(c.name + ' -> expected ' + c.expected + ' got ' + got);
        }
      }
      expect(failures.join(' | ')).assertEqual('');
    });

    it('parse_split_at_every_byte', 0, () => {
      const failures: string[] = [];
      for (let c: number = 0; c < SPLIT_CASES.length; c++) {
        const sc: SplitCase = SPLIT_CASES[c];
        const bytes: Uint8Array = utf8Encode(sc.frame);
        const parser: RespStreamParser = new RespStreamParser();

        for (let i: number = 0; i < bytes.length - 1; i++) {
          parser.push(new Uint8Array([bytes[i]]));
          const early: ParseResult = parser.next();
          if (early.status !== STATUS_NEED_MORE) {
            failures.push(sc.name + ' 前缀 ' + i.toString() + ' -> status=' + early.status);
          }
        }
        parser.push(new Uint8Array([bytes[bytes.length - 1]]));
        const result: ParseResult = parser.next();
        const got: string = result.status === STATUS_VALUE ? describeValue(result) : result.status;
        if (got !== sc.expected) {
          failures.push(sc.name + ' -> expected ' + sc.expected + ' got ' + got);
        }
      }
      expect(failures.join(' | ')).assertEqual('');
    });

    it('parse_pipelined_two_values', 0, () => {
      const parser: RespStreamParser = new RespStreamParser();
      parser.push(utf8Encode('+OK\r\n:7\r\n'));
      const first: ParseResult = parser.next();
      const second: ParseResult = parser.next();
      const third: ParseResult = parser.next();
      expect(describeValue(first)).assertEqual('+OK');
      expect(describeValue(second)).assertEqual(':7');
      expect(third.status).assertEqual(STATUS_NEED_MORE);
    });

    it('reject_malformed_input', 0, () => {
      const failures: string[] = [];
      for (let i: number = 0; i < FAULT_CASES.length; i++) {
        const c: FaultCase = FAULT_CASES[i];
        const parser: RespStreamParser = new RespStreamParser();
        parser.push(utf8Encode(c.bytes));
        const result: ParseResult = parser.next();
        if (result.status !== STATUS_ERROR) {
          failures.push(c.name + ' -> status=' + result.status);
          continue;
        }
        if (result.message.indexOf(c.fragment) < 0) {
          failures.push(c.name + ' -> message "' + result.message + '" lacks "' + c.fragment + '"');
        }
        if (parser.pending() !== 0) {
          failures.push(c.name + ' -> buffer not cleared');
        }
      }
      expect(failures.join(' | ')).assertEqual('');
    });

    it('reject_deep_nesting', 0, () => {
      const parser: RespStreamParser = new RespStreamParser();
      parser.push(utf8Encode(deepNesting(100)));
      const result: ParseResult = parser.next();
      expect(result.status).assertEqual(STATUS_ERROR);
      expect(result.message.indexOf('nesting depth') >= 0).assertTrue();
    });

    it('respect_configured_bulk_limit', 0, () => {
      const parser: RespStreamParser = new RespStreamParser(8);
      parser.push(utf8Encode('$9\r\n123456789\r\n'));
      const result: ParseResult = parser.next();
      expect(result.status).assertEqual(STATUS_ERROR);
      expect(result.message.indexOf('exceeds limit') >= 0).assertTrue();
    });
  });
}
