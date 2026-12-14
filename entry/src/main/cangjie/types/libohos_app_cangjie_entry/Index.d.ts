export declare function cjAdd(a: number, b: number): number

export declare function cjEcho(text: string): string

export declare function cjPing(): string

export declare function cjRedisPing(host: string, port: number, password: string): string

export declare function cjRedisTlsPing(host: string, port: number, verifyName: string, ca: string, password: string): string

export interface CangjieSessionStatus {
  ok: boolean
  state: string
  errorCode: string
  errorMessage: string
}

export interface CangjieCommandResult {
  ok: boolean
  type: string
  value: string
  errorCode: string
  errorMessage: string
}

export declare function cjSessionOpen(sessionId: string, host: string, port: number, password: string, db: number,
  timeoutMs: number): CangjieSessionStatus

export declare function cjSessionOpenTls(sessionId: string, host: string, port: number, verifyName: string, ca: string,
  password: string, db: number, timeoutMs: number): CangjieSessionStatus

export declare function cjSessionClose(sessionId: string): CangjieSessionStatus

export declare function cjSessionState(sessionId: string): CangjieSessionStatus

export interface CangjieScanPage {
  ok: boolean
  cursor: string
  keys: string[]
  errorCode: string
  errorMessage: string
}

export declare function cjSessionExecute(sessionId: string, commandName: string, args: string[],
  timeoutMs: number): CangjieCommandResult

export declare function cjSessionScanPage(sessionId: string, cursor: string, count: number, pattern: string,
  timeoutMs: number): CangjieScanPage

export interface CangjieValuePage {
  ok: boolean
  type: string
  cursor: string
  values: string[]
  truncated: boolean
  errorCode: string
  errorMessage: string
}

export declare function cjSessionReadValue(sessionId: string, key: string, cursor: string, count: number,
  timeoutMs: number): CangjieValuePage

export declare function cjSessionSetReadOnly(sessionId: string, readOnly: boolean): CangjieSessionStatus

export declare function cjInteropBool(value: boolean): boolean

export declare function cjInteropArray(values: string[]): string[]

export declare function cjInteropBytes(data: ArrayBuffer): ArrayBuffer
