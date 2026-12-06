import { describe, it, expect } from '@ohos/hypium';
import { encodeCommand, encodeCommandBinary } from '../../main/ets/protocol/resp/RespEncoder';
import { RespStreamParser, ParseResult, STATUS_VALUE } from '../../main/ets/protocol/resp/RespParser';
import { debugValue } from '../../main/ets/protocol/resp/RespDebug';
import { utf8Decode, utf8Encode } from '../../main/ets/protocol/resp/Utf8';
import {
  ENCODE_CASES, EncodeCase, BINARY_ARGS, BINARY_ARGS_EXPECTED
} from './cases/RespCases';

export default function respEncoderTest() {
  describe('respEncoder', () => {

    it('encode_matches_wire_format', 0, () => {
      const failures: string[] = [];
      for (let i: number = 0; i < ENCODE_CASES.length; i++) {
        const c: EncodeCase = ENCODE_CASES[i];
        const wire: string = utf8Decode(encodeCommand(c.args));
        if (wire !== c.expected) {
          failures.push(c.name + ' -> expected ' + visible(c.expected) + ' got ' + visible(wire));
        }
      }
      expect(failures.join(' | ')).assertEqual('');
    });

    it('encode_binary_round_trip', 0, () => {
      const encoderFailures: string[] = [];
      const parser: RespStreamParser = new RespStreamParser();
      parser.push(encodeCommandBinary(BINARY_ARGS));
      const result: ParseResult = parser.next();
      if (result.status !== STATUS_VALUE) {
        encoderFailures.push('parse status=' + result.status + ' (' + result.message + ')');
      } else if (result.value === null) {
        encoderFailures.push('parse returned null value');
      } else {
        const got: string = debugValue(result.value);
        if (got !== BINARY_ARGS_EXPECTED) {
          encoderFailures.push('expected ' + BINARY_ARGS_EXPECTED + ' got ' + got);
        }
      }
      expect(encoderFailures.join(' | ')).assertEqual('');
    });

    it('encode_utf8_length_is_byte_length', 0, () => {
      const wire: Uint8Array = encodeCommand(['SET', '名称', '值']);
      const text: string = utf8Decode(wire);
      expect(text.indexOf('$4\r\n名称\r\n') >= 0).assertTrue();
      expect(text.indexOf('$3\r\n值\r\n') >= 0).assertTrue();
      expect(utf8Encode('名称').length).assertEqual(6);
    });
  });
}

function visible(text: string): string {
  return text.replace(/\r/g, '\\r').replace(/\n/g, '\\n');
}
