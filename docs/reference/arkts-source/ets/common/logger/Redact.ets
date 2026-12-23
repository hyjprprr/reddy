/**
 * 日志脱敏。
 *
 * 只要连接配置、命令与错误消息进入日志，就有把密码写进磁盘的风险。
 * 这里做两件事：
 * 1) 按命令结构脱敏（AUTH / HELLO AUTH / CONFIG SET requirepass / ACL SETUSER / MIGRATE AUTH）；
 * 2) 按文本模式脱敏（`password=xxx`、`"token":"xxx"`、`redis://user:pass@host`）。
 *
 * 宁可多遮一处，也不要少遮一处——日志是排查问题时最容易被直接粘贴到聊天窗口的东西。
 */

export const REDACTED: string = '<redacted>';

const SENSITIVE_FIELDS: string[] = [
  'password', 'passwd', 'pwd', 'token', 'secret', 'requirepass', 'masterauth', 'authorization'
];

/**
 * 按命令语义脱敏参数，保留命令名与非敏感参数，便于排查。
 */
export function redactArgs(args: string[]): string[] {
  if (args.length === 0) {
    return [];
  }
  const out: string[] = [];
  for (let i: number = 0; i < args.length; i++) {
    out.push(args[i]);
  }
  const command: string = args[0].toUpperCase();

  if (command === 'AUTH') {
    // AUTH <password> | AUTH <username> <password>
    if (out.length === 2) {
      out[1] = REDACTED;
    } else if (out.length >= 3) {
      out[2] = REDACTED;
    }
    return out;
  }

  if (command === 'HELLO') {
    // HELLO <ver> [AUTH <username> <password>] [SETNAME <name>]
    const authAt: number = indexOfUpper(out, 'AUTH');
    if (authAt >= 0 && authAt + 2 < out.length) {
      out[authAt + 2] = REDACTED;
    }
    return out;
  }

  if (command === 'CONFIG' && out.length >= 4 && out[1].toUpperCase() === 'SET') {
    if (isSensitiveField(out[2])) {
      out[3] = REDACTED;
    }
    return out;
  }

  if (command === 'ACL' && out.length >= 3 && out[1].toUpperCase() === 'SETUSER') {
    for (let i: number = 2; i < out.length; i++) {
      const token: string = out[i];
      // >password 与 #hash 是 ACL 规则里的凭据写法
      if (token.startsWith('>') || token.startsWith('#') || token.startsWith('<')) {
        out[i] = token.charAt(0) + REDACTED;
      }
    }
    return out;
  }

  if (command === 'MIGRATE') {
    const authAt: number = indexOfUpper(out, 'AUTH');
    if (authAt >= 0 && authAt + 1 < out.length) {
      out[authAt + 1] = REDACTED;
    }
    const auth2At: number = indexOfUpper(out, 'AUTH2');
    if (auth2At >= 0 && auth2At + 2 < out.length) {
      out[auth2At + 2] = REDACTED;
    }
    return out;
  }

  return out;
}

/**
 * 按文本模式脱敏，用于日志消息、错误消息与导出的诊断信息。
 */
export function redactLine(text: string): string {
  if (text.length === 0) {
    return text;
  }
  let result: string = text;

  // key=value / "key":"value" / key: value
  const pairPattern: RegExp =
    /("?)(password|passwd|pwd|token|secret|requirepass|masterauth|authorization)("?)(\s*[:=]\s*)("?)([^"\s,;}\]]+)/gi;
  result = result.replace(pairPattern,
    (match: string, openQuote: string, key: string, closeQuote: string,
     separator: string, valueOpenQuote: string): string => {
      return openQuote + key + closeQuote + separator + valueOpenQuote + REDACTED;
    });

  // redis://user:password@host:port
  const urlPattern: RegExp = /(redis[s]?:\/\/[^:\/\s@]+:)([^@\s\/]+)(@)/gi;
  result = result.replace(urlPattern,
    (match: string, prefix: string, password: string, suffix: string): string => {
      return prefix + REDACTED + suffix;
    });

  return result;
}

function indexOfUpper(args: string[], word: string): number {
  for (let i: number = 0; i < args.length; i++) {
    if (args[i].toUpperCase() === word) {
      return i;
    }
  }
  return -1;
}

function isSensitiveField(name: string): boolean {
  const lower: string = name.toLowerCase();
  for (let i: number = 0; i < SENSITIVE_FIELDS.length; i++) {
    if (SENSITIVE_FIELDS[i] === lower) {
      return true;
    }
  }
  return false;
}
