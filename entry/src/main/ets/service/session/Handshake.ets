/**
 * 握手结果与错误类型。
 * 真正的握手、认证与选库已由仓颉引擎完成；ArkTS 只保留界面需要的分类与文案。
 */

export const ERR_AUTH_REQUIRED: string = 'auth_required';
export const ERR_AUTH_FAILED: string = 'auth_failed';
export const ERR_SELECT_FAILED: string = 'select_failed';
export const ERR_PROTOCOL: string = 'protocol';

/** 带分类码的握手错误：界面据此决定是弹密码框、提示版本过低，还是显示服务端原文。 */
export class HandshakeError extends Error {
  readonly code: string;

  constructor(code: string, message: string) {
    super(message);
    this.code = code;
  }
}

export class HandshakeResult {
  /** `'3'` 或 `'2'`，即实际生效的 RESP 版本。 */
  readonly protocol: string;
  readonly serverVersion: string;
  readonly authenticated: boolean;
  readonly db: number;
  /** 协商过程中值得告知用户的事实（回退原因等），非错误。 */
  readonly notes: string[];

  constructor(protocol: string, serverVersion: string, authenticated: boolean, db: number, notes: string[]) {
    this.protocol = protocol;
    this.serverVersion = serverVersion;
    this.authenticated = authenticated;
    this.db = db;
    this.notes = notes;
  }

  describe(): string {
    const parts: string[] = ['RESP' + this.protocol];
    if (this.serverVersion.length > 0) {
      parts.push('Redis ' + this.serverVersion);
    }
    if (this.authenticated) {
      parts.push('已认证');
    }
    parts.push('db' + this.db.toString());
    let text: string = parts.join(' · ');
    if (this.notes.length > 0) {
      text = text + '（' + this.notes.join('；') + '）';
    }
    return text;
  }
}
