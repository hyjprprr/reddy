import { describe, it, expect } from '@ohos/hypium';
import { redactArgs, redactLine } from '../../main/ets/common/logger/Redact';
import {
  REDACT_ARG_CASES, REDACT_LINE_CASES, RedactArgCase, RedactLineCase, SECRET_TEXT
} from './cases/RedactCases';

export default function redactTest() {
  describe('redact', () => {

    it('redact_command_args', 0, () => {
      const failures: string[] = [];
      for (let i: number = 0; i < REDACT_ARG_CASES.length; i++) {
        const c: RedactArgCase = REDACT_ARG_CASES[i];
        const got: string = redactArgs(c.args).join('|');
        if (got !== c.expected) {
          failures.push(c.name + ' -> expected ' + c.expected + ' got ' + got);
        }
      }
      expect(failures.join(' | ')).assertEqual('');
    });

    it('redact_log_line', 0, () => {
      const failures: string[] = [];
      for (let i: number = 0; i < REDACT_LINE_CASES.length; i++) {
        const c: RedactLineCase = REDACT_LINE_CASES[i];
        const got: string = redactLine(c.input);
        if (got !== c.expected) {
          failures.push(c.name + ' -> expected ' + c.expected + ' got ' + got);
        }
      }
      expect(failures.join(' | ')).assertEqual('');
    });

    it('never_leak_plaintext_secret', 0, () => {
      const failures: string[] = [];
      for (let i: number = 0; i < REDACT_ARG_CASES.length; i++) {
        const joined: string = redactArgs(REDACT_ARG_CASES[i].args).join(' ');
        if (joined.indexOf(SECRET_TEXT) >= 0) {
          failures.push(REDACT_ARG_CASES[i].name + ' leaks secret');
        }
      }
      for (let i: number = 0; i < REDACT_LINE_CASES.length; i++) {
        const c: RedactLineCase = REDACT_LINE_CASES[i];
        const out: string = redactLine(c.input);
        if (c.input.indexOf(SECRET_TEXT) >= 0 && out.indexOf(SECRET_TEXT) >= 0) {
          failures.push(c.name + ' leaks secret');
        }
      }
      expect(failures.join(' | ')).assertEqual('');
    });
  });
}
