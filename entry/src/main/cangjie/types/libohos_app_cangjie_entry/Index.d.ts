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

export type CangjieStateListener = (state: string, errorCode: string, errorMessage: string) => void

export declare function cjSessionOpen(sessionId: string, host: string, port: number, password: string, db: number,
  timeoutMs: number, onState?: CangjieStateListener): CangjieSessionStatus

export declare function cjSessionOpenMode(sessionId: string, mode: string, host: string, port: number,
  masterName: string, password: string, db: number, timeoutMs: number,
  onState?: CangjieStateListener): CangjieSessionStatus

export declare function cjSessionOpenModeTls(sessionId: string, mode: string, host: string, port: number,
  masterName: string, verifyName: string, ca: string, password: string, db: number,
  timeoutMs: number, onState?: CangjieStateListener): CangjieSessionStatus

export declare function cjSessionOpenTls(sessionId: string, host: string, port: number, verifyName: string, ca: string,
  password: string, db: number, timeoutMs: number, onState?: CangjieStateListener): CangjieSessionStatus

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

export declare function cjSessionScanAllKeys(sessionId: string, pattern: string, count: number,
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

export interface CangjieSessionEvent {
  state: string
  errorCode: string
  errorMessage: string
}

export declare function cjSessionDrainStates(sessionId: string): CangjieSessionEvent[]

export interface CangjieKeyMeta {
  key: string
  type: string
  ttl: number
}

export interface CangjieKeyMetaPage {
  ok: boolean
  items: CangjieKeyMeta[]
  errorCode: string
  errorMessage: string
}

export declare function cjSessionKeyMeta(sessionId: string, keys: string[], timeoutMs: number): CangjieKeyMetaPage

export interface CangjieRespNode {
  t: string
  v?: string
  nodes?: CangjieRespNode[]
  b?: ArrayBuffer
}

export interface CangjieBatchResult {
  ok: boolean
  nodes: CangjieRespNode[]
  errorCode: string
  errorMessage: string
}

export declare function cjSessionExecuteBatch(sessionId: string, commands: string[][],
  timeoutMs: number): CangjieBatchResult

export interface CangjieSubEvent {
  ok: boolean
  kind: string
  channel: string
  message: string
  errorCode: string
  errorMessage: string
}

export declare function cjSubOpen(sessionId: string, host: string, port: number, password: string,
  channel: string): CangjieSessionStatus

export declare function cjSubOpenPattern(sessionId: string, host: string, port: number, password: string,
  pattern: string): CangjieSessionStatus

export declare function cjSubCreate(sessionId: string, host: string, port: number, password: string,
  callback: (kind: string, channel: string, message: string) => void): CangjieSessionStatus

export declare function cjSubCreateTls(sessionId: string, host: string, port: number, verifyName: string,
  caPem: string, password: string,
  callback: (kind: string, channel: string, message: string) => void): CangjieSessionStatus

export declare function cjSubCreateMode(sessionId: string, mode: string, host: string, port: number,
  masterName: string, password: string,
  callback: (kind: string, channel: string, message: string) => void): CangjieSessionStatus

export declare function cjSubCreateModeTls(sessionId: string, mode: string, host: string, port: number,
  masterName: string, verifyName: string, caPem: string, password: string,
  callback: (kind: string, channel: string, message: string) => void): CangjieSessionStatus

export declare function cjSubSubscribe(sessionId: string, kind: string, name: string): CangjieSessionStatus

export declare function cjSubUnsubscribe(sessionId: string, kind: string, name: string): CangjieSessionStatus

export declare function cjSubOpenCallback(sessionId: string, host: string, port: number, password: string,
  channel: string, callback: (kind: string, channel: string, message: string) => void): CangjieSessionStatus

export declare function cjSubAwait(sessionId: string, timeoutMs: number): CangjieSubEvent

export declare function cjSubClose(sessionId: string): CangjieSessionStatus

export declare function cjInteropBool(value: boolean): boolean

export declare function cjInteropArray(values: string[]): string[]

export declare function cjInteropBytes(data: ArrayBuffer): ArrayBuffer
