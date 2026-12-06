/**
 * 脱敏测试用例。
 */

/** 命令参数脱敏：输入参数数组，期望输出参数数组（用 '|' 连接后比较）。 */
export class RedactArgCase {
  readonly name: string;
  readonly args: string[];
  readonly expected: string;

  constructor(name: string, args: string[], expected: string) {
    this.name = name;
    this.args = args;
    this.expected = expected;
  }
}

/** 文本脱敏：输入一行日志，期望输出。 */
export class RedactLineCase {
  readonly name: string;
  readonly input: string;
  readonly expected: string;

  constructor(name: string, input: string, expected: string) {
    this.name = name;
    this.input = input;
    this.expected = expected;
  }
}

const SECRET: string = 'hunter2';

export const REDACT_ARG_CASES: RedactArgCase[] = [
  new RedactArgCase('AUTH 单密码', ['AUTH', SECRET], 'AUTH|<redacted>'),
  new RedactArgCase('AUTH 用户名与密码', ['AUTH', 'default', SECRET], 'AUTH|default|<redacted>'),
  new RedactArgCase('HELLO 携带凭据', ['HELLO', '3', 'AUTH', 'default', SECRET],
    'HELLO|3|AUTH|default|<redacted>'),
  new RedactArgCase('CONFIG SET 密码项', ['CONFIG', 'SET', 'requirepass', SECRET],
    'CONFIG|SET|requirepass|<redacted>'),
  new RedactArgCase('CONFIG SET 普通项', ['CONFIG', 'SET', 'maxmemory', '2gb'],
    'CONFIG|SET|maxmemory|2gb'),
  new RedactArgCase('ACL SETUSER 凭据规则', ['ACL', 'SETUSER', 'app', '>' + SECRET, '~key:*', '+get'],
    'ACL|SETUSER|app|><redacted>|~key:*|+get'),
  new RedactArgCase('MIGRATE 携带 AUTH', ['MIGRATE', '10.0.0.2', '6379', 'k', '0', '5000', 'AUTH', SECRET],
    'MIGRATE|10.0.0.2|6379|k|0|5000|AUTH|<redacted>'),
  new RedactArgCase('普通命令不受影响', ['GET', 'user:1001'], 'GET|user:1001')
];

export const REDACT_LINE_CASES: RedactLineCase[] = [
  new RedactLineCase('键值形式', 'connect failed password=' + SECRET + ' host=10.0.0.1',
    'connect failed password=<redacted> host=10.0.0.1'),
  new RedactLineCase('JSON 形式', '{"user":"u","token":"abc123"}',
    '{"user":"u","token":"<redacted>"}'),
  new RedactLineCase('连接串形式', 'dial redis://default:' + SECRET + '@10.0.0.1:6379',
    'dial redis://default:<redacted>@10.0.0.1:6379'),
  new RedactLineCase('冒号形式', 'auth ok, token: xyz', 'auth ok, token: <redacted>'),
  new RedactLineCase('无敏感字段保持原样', 'GET user:1001 took 2ms', 'GET user:1001 took 2ms')
];

/** 断言日志中不得出现的明文。 */
export const SECRET_TEXT: string = SECRET;
