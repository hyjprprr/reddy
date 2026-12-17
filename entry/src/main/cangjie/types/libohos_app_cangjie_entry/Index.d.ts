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

export declare function cjConnOpen(sessionId: string, host: string, port: number, password: string, db: number,
  timeoutMs: number, onState?: CangjieStateListener): CangjieSessionStatus

export declare function cjConnOpenMode(sessionId: string, mode: string, host: string, port: number,
  masterName: string, password: string, db: number, timeoutMs: number,
  onState?: CangjieStateListener): CangjieSessionStatus

export declare function cjConnOpenModeTls(sessionId: string, mode: string, host: string, port: number,
  masterName: string, verifyName: string, ca: string, password: string, db: number,
  timeoutMs: number, onState?: CangjieStateListener): CangjieSessionStatus

export declare function cjConnOpenTls(sessionId: string, host: string, port: number, verifyName: string, ca: string,
  password: string, db: number, timeoutMs: number, onState?: CangjieStateListener): CangjieSessionStatus

export declare function cjConnClose(sessionId: string): CangjieSessionStatus

export declare function cjConnState(sessionId: string): CangjieSessionStatus

export interface CangjieScanPage {
  ok: boolean
  cursor: string
  keys: string[]
  errorCode: string
  errorMessage: string
}

export declare function cjCmdExecute(sessionId: string, commandName: string, args: string[],
  timeoutMs: number): CangjieCommandResult

export declare function cjKeyScanPage(sessionId: string, cursor: string, count: number, pattern: string,
  timeoutMs: number): CangjieScanPage

export declare function cjKeyScanAllKeys(sessionId: string, pattern: string, count: number,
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

export declare function cjValueReadPage(sessionId: string, key: string, cursor: string, count: number,
  timeoutMs: number): CangjieValuePage

export declare function cjConnSetReadOnly(sessionId: string, readOnly: boolean): CangjieSessionStatus

export interface CangjieSessionEvent {
  state: string
  errorCode: string
  errorMessage: string
}

export declare function cjConnDrainStates(sessionId: string): CangjieSessionEvent[]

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

export declare function cjValueKeyMeta(sessionId: string, keys: string[], timeoutMs: number): CangjieKeyMetaPage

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

export declare function cjCmdExecuteBatch(sessionId: string, commands: string[][],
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

export declare function cjCmdIsWrite(args: string[]): boolean

export declare function cjCmdNeedsConfirm(args: string[], strategy: string, sessionExempt: boolean): boolean

export declare function cjCmdConfirmScope(args: string[], db: number, keyCount: number): string

export declare function cjCmdDangerousLabels(): string[]

export declare function cjInteropBool(value: boolean): boolean

export declare function cjInteropArray(values: string[]): string[]

export declare function cjInteropBytes(data: ArrayBuffer): ArrayBuffer

export declare function cjHostInit(context: Object): string

export declare function cjHostProbe(): string

export type CangjieAsyncListener = (requestId: string, result: string) => void

export declare function cjAsyncSetCallback(listener: CangjieAsyncListener): string

export declare function cjAsyncBegin(requestId: string, payload: string): string

export declare function cjHostAdapterProbe(): string

// 跨域 DTO 族：统一扁平结构，数值一律以原文字符串承载（保证 int64 与大数精度），
// 二进制仅在确实需要时用 ArrayBuffer；调用方不得假设对象引用共享。

export interface CangjieFormatRow {
  indent: number
  label: string
  value: string
  kind: string
}

export interface CangjieFormatState {
  ok: boolean
  format: string
  layer: number
  truncated: boolean
  loadedBytes: string
  totalBytes: string
  rows: CangjieFormatRow[]
  notice: string
  errorCode: string
  errorMessage: string
}

export interface CangjieValueRow {
  type: string
  name: string
  value: string
  meta: string
}

export interface CangjieValuePage {
  ok: boolean
  key: string
  type: string
  total: string
  cursor: string
  hasMore: boolean
  rows: CangjieValueRow[]
  notice: string
  errorCode: string
  errorMessage: string
}

export interface CangjieKeyMetaItem {
  key: string
  type: string
  encoding: string
  ttl: string
  size: string
  missing: boolean
}

export interface CangjieKeyMetaPage {
  ok: boolean
  items: CangjieKeyMetaItem[]
  errorCode: string
  errorMessage: string
}

export interface CangjieTreeRow {
  kind: string
  path: string
  label: string
  count: string
}

export interface CangjieTreePage {
  ok: boolean
  rows: CangjieTreeRow[]
  errorCode: string
  errorMessage: string
}

export interface CangjieConsoleLine {
  kind: string
  text: string
  detail: string
  elapsedMs: string
  isError: boolean
}

export interface CangjieConsoleResult {
  ok: boolean
  lines: CangjieConsoleLine[]
  errorCode: string
  errorMessage: string
}

export declare function cjFormatOpen(requestId: string, sessionId: string, key: string, override: string,
  prefsJson: string, probeBytes: number, viewBytes: number, hardBytes: number, maxDepth: number,
  maxDecodeBytes: number): string

export declare function cjFormatSwitch(requestId: string, format: string): string

export declare function cjFormatLayer(requestId: string, layer: number): string

export declare function cjFormatLoadAll(requestId: string): string

export declare function cjFormatRemember(requestId: string, scope: string): string

export declare function cjFormatClose(requestId: string): string

export declare function cjFormatCell(requestId: string, text: string, format: string, layer: number): string
export declare function cjFormatSelfCheck(requestId: string): string

export declare function cjValueProfile(text: string): string

export declare function cjRedactArgs(args: string[]): string
export declare function cjRedactLine(text: string): string
export declare function cjLogCategoryLabel(category: string): string
export declare function cjLogNormalizeCategory(category: string): string
export declare function cjProfileNewFolderId(): string
export declare function cjProfileDisplayName(name: string, host: string, port: number): string
export declare function cjProfileGroupName(group: string): string
export declare function cjProfileNormalizeFolders(folders: string[]): string
export declare function cjProfileNormalizeAliases(keys: string[], values: string[]): string
export declare function cjConnNormalizePem(pem: string): string
export declare function cjDbNormalizeAliases(keys: string[], values: string[]): string
export declare function cjDbAliasesToRecord(dbs: string[], aliases: string[]): string
export declare function cjDbBuildEntries(aliasDbs: string[], aliasValues: string[], countDbs: string[], counts: string[], currentDb: number, maxDb: number): string
export declare function cjDbParseKeyspace(line: string): string
export declare function cjDbSelectSucceeded(replyText: string, isError: boolean): boolean
export declare function cjThemeNormalize(mode: string): string
export declare function cjThemeResolveDark(mode: string, systemDark: boolean): boolean
export declare function cjThemeLabel(mode: string): string
export declare function cjThemeNext(mode: string): string
export declare function cjFontScale(pref: string): number
export declare function cjRefreshParse(raw: string): number
export declare function cjRefreshLabel(seconds: number): string
export declare function cjRefreshPreset(seconds: number): boolean
export declare function cjRefreshCountdown(seconds: number, left: number, paused: boolean): string
export declare function cjKeyScanMatch(filter: string): string

export declare function cjKeyTreeDefaultExpanded(keys: string[], types: string[], ttls: string[], sizes: string[]): string

export declare function cjKeyTreeIsExpanded(expanded: string[], path: string): boolean

export declare function cjKeyTreeAccordion(expanded: string[], path: string): string

export declare function cjKeyTreePrefix(path: string): string

export declare function cjConsoleSplit(line: string): string

export declare function cjConsoleComplete(line: string, commands: string[], keys: string[]): string

export declare function cjConsoleReplaceLast(line: string, candidate: string): string
export declare function cjValueWrite(sessionId: string, handlerId: string, kind: string, key: string,
  field: string, value: string, index: number, score: string, lat: string, ttlSeconds: number,
  readOnly: boolean): string

export interface CangjieSelfCheckItem {
  name: string
  ok: boolean
  detail: string
  category: string
}

export interface CangjieValueSelfCheckResult {
  ok: boolean
  items: CangjieSelfCheckItem[]
  summary: string
  errorCode: string
  errorMessage: string
}

export declare function cjValueSelfCheck(sessionId: string, hasJson: boolean, prefix: string): string

export declare function cjValueMeta(requestId: string, sessionId: string, keys: string[], hasJson: boolean): string

export declare function cjServerProbe(requestId: string, sessionId: string, cluster: boolean): string

export declare function cjConnSelect(requestId: string, sessionId: string, db: number): string

export declare function cjConsoleRun(requestId: string, sessionId: string, line: string, readOnly: boolean): string

export declare function cjKeyTreeFlat(requestId: string, keys: string[], types: string[], ttls: string[],
  sizes: string[], expanded: string[]): string

export declare function cjValuePage(requestId: string, sessionId: string, hasJson: boolean, key: string,
  rawType: string, typeId: string, encoding: string, cursor: string, offset: number, limit: number,
  pattern: string, order: string, desc: boolean, override: string): string

export declare function cjFormatRememberMessage(requestId: string): string