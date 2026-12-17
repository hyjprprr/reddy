import {
  cjAdd, cjEcho, cjCmdConfirmScope, cjCmdDangerousLabels, cjCmdIsWrite, cjCmdNeedsConfirm, cjInteropArray, cjInteropBool, cjInteropBytes, cjPing, cjRedisPing, cjRedisTlsPing, cjConnClose,
  cjHostInit, cjHostProbe, cjHostAdapterProbe, cjAsyncSetCallback, cjAsyncBegin,
  cjFormatOpen, cjFormatSwitch, cjFormatLayer, cjFormatLoadAll, cjFormatRemember, cjFormatClose, cjFormatCell,
  cjFormatSelfCheck, cjValueProfile, cjValueWrite, cjValueSelfCheck, cjValueMeta, cjValuePage, cjServerProbe, cjConnSelect, cjConsoleRun, cjKeyTreeFlat,
  cjConnDrainStates, cjCmdExecute, cjCmdExecuteBatch, cjConnOpen,
  cjValueKeyMeta, cjConnOpenMode, cjConnOpenModeTls, cjConnOpenTls, cjValueReadPage, cjKeyScanAllKeys, cjKeyScanPage, cjConnSetReadOnly, cjConnState,
  cjSubAwait, cjSubClose, cjSubCreate, cjSubCreateMode, cjSubCreateModeTls, cjSubCreateTls, cjSubOpen, cjSubOpenCallback, cjSubOpenPattern, cjSubSubscribe,
  cjSubUnsubscribe,
  cjKeyScanMatch, cjKeyTreeDefaultExpanded, cjKeyTreeIsExpanded, cjKeyTreeAccordion, cjKeyTreePrefix,
  cjConsoleSplit, cjConsoleComplete, cjConsoleReplaceLast,
  cjThemeNormalize, cjThemeResolveDark, cjThemeLabel, cjThemeNext, cjFontScale,
  cjRefreshParse, cjRefreshLabel, cjRefreshPreset, cjRefreshCountdown,
  cjDbNormalizeAliases, cjDbAliasesToRecord, cjDbBuildEntries, cjDbParseKeyspace, cjDbSelectSucceeded,
  cjConnNormalizePem,
  cjProfileNewFolderId, cjProfileDisplayName, cjProfileGroupName, cjProfileNormalizeFolders,
  cjProfileNormalizeAliases,
  cjRedactArgs, cjRedactLine, cjLogCategoryLabel, cjLogNormalizeCategory,
  CangjieCommandResult, CangjieBatchResult, CangjieKeyMeta, CangjieKeyMetaPage, CangjieRespNode, CangjieScanPage,
  CangjieSessionEvent, CangjieSessionStatus, CangjieStateListener, CangjieSubEvent, CangjieValuePage,
  CangjieAsyncListener
} from 'libohos_app_cangjie_entry.so';

export class CangjieSelfCheckItem {
  name: string = "";
  ok: boolean = false;
  detail: string = "";
  category: string = "";
}

export class CangjieValueSelfCheckResult {
  ok: boolean = false;
  items: CangjieSelfCheckItem[] = [];
  summary: string = "";
  errorCode: string = "";
  errorMessage: string = "";
}

export interface CangjieSessionState {
  ok: boolean;
  state: string;
  errorCode: string;
  errorMessage: string;
}

export interface CangjieCommandReply {
  ok: boolean;
  type: string;
  value: string;
  errorCode: string;
  errorMessage: string;
}

export interface CangjieScanReply {
  ok: boolean;
  cursor: string;
  keys: string[];
  errorCode: string;
  errorMessage: string;
}

function toSessionState(raw: CangjieSessionStatus): CangjieSessionState {
  return {
    ok: raw.ok,
    state: raw.state,
    errorCode: raw.errorCode,
    errorMessage: raw.errorMessage
  };
}

function toCommandReply(raw: CangjieCommandResult): CangjieCommandReply {
  return {
    ok: raw.ok,
    type: raw.type,
    value: raw.value,
    errorCode: raw.errorCode,
    errorMessage: raw.errorMessage
  };
}

export interface CangjieWireNode {
  t: string;
  v?: string;
  nodes?: CangjieWireNode[];
  b?: ArrayBuffer;
}

export interface CangjieBatchReply {
  ok: boolean;
  nodes: CangjieWireNode[];
  errorCode: string;
  errorMessage: string;
}

export interface CangjieSessionEventItem {
  state: string;
  errorCode: string;
  errorMessage: string;
}

export interface CangjieSubMessage {
  ok: boolean;
  kind: string;
  channel: string;
  message: string;
  errorCode: string;
  errorMessage: string;
}

export interface CangjieKeyMetaItem {
  key: string;
  type: string;
  ttl: number;
}

export interface CangjieKeyMetaReply {
  ok: boolean;
  items: CangjieKeyMetaItem[];
  errorCode: string;
  errorMessage: string;
}

export interface CangjieValueReply {
  ok: boolean;
  type: string;
  cursor: string;
  values: string[];
  truncated: boolean;
  errorCode: string;
  errorMessage: string;
}

function toWireNode(raw: CangjieRespNode): CangjieWireNode {
  const node: CangjieWireNode = { t: raw.t };
  if (raw.v !== undefined) {
    node.v = raw.v;
  }
  if (raw.b !== undefined) {
    node.b = raw.b;
  }
  if (raw.nodes !== undefined) {
    const children: CangjieWireNode[] = [];
    for (let i: number = 0; i < raw.nodes.length; i++) {
      children.push(toWireNode(raw.nodes[i]));
    }
    node.nodes = children;
  }
  return node;
}

function toBatchReply(raw: CangjieBatchResult): CangjieBatchReply {
  const nodes: CangjieWireNode[] = [];
  for (let i: number = 0; i < raw.nodes.length; i++) {
    nodes.push(toWireNode(raw.nodes[i]));
  }
  return {
    ok: raw.ok,
    nodes: nodes,
    errorCode: raw.errorCode,
    errorMessage: raw.errorMessage
  };
}

function toKeyMetaReply(raw: CangjieKeyMetaPage): CangjieKeyMetaReply {
  const items: CangjieKeyMetaItem[] = [];
  for (let i: number = 0; i < raw.items.length; i++) {
    const item: CangjieKeyMeta = raw.items[i];
    items.push({ key: item.key, type: item.type, ttl: item.ttl });
  }
  return {
    ok: raw.ok,
    items: items,
    errorCode: raw.errorCode,
    errorMessage: raw.errorMessage
  };
}

function toValueReply(raw: CangjieValuePage): CangjieValueReply {
  return {
    ok: raw.ok,
    type: raw.type,
    cursor: raw.cursor,
    values: raw.values,
    truncated: raw.truncated,
    errorCode: raw.errorCode,
    errorMessage: raw.errorMessage
  };
}

function toScanReply(raw: CangjieScanPage): CangjieScanReply {
  return {
    ok: raw.ok,
    cursor: raw.cursor,
    keys: raw.keys,
    errorCode: raw.errorCode,
    errorMessage: raw.errorMessage
  };
}

export function cjAddValue(a: number, b: number): number {
  return cjAdd(a, b);
}

export function cjEchoValue(text: string): string {
  return cjEcho(text);
}

export function cjPingValue(): string {
  return cjPing();
}

export function cjRedisPingValue(host: string, port: number, password: string): string {
  return cjRedisPing(host, port, password);
}

export function cjRedisTlsPingValue(host: string, port: number, verifyName: string, ca: string,
  password: string): string {
  return cjRedisTlsPing(host, port, verifyName, ca, password);
}

export function cjCmdIsWriteValue(args: string[]): boolean {
  return cjCmdIsWrite(args);
}

export function cjCmdNeedsConfirmValue(args: string[], strategy: string, sessionExempt: boolean): boolean {
  return cjCmdNeedsConfirm(args, strategy, sessionExempt);
}

export function cjCmdConfirmScopeValue(args: string[], db: number, keyCount: number): string {
  return cjCmdConfirmScope(args, db, keyCount);
}

export function cjCmdDangerousLabelsValue(): string[] {
  return cjCmdDangerousLabels();
}

export function cjInteropBoolValue(value: boolean): boolean {
  return cjInteropBool(value);
}

export function cjInteropArrayValue(values: string[]): string[] {
  return cjInteropArray(values);
}

export function cjInteropBytesValue(data: ArrayBuffer): ArrayBuffer {
  return cjInteropBytes(data);
}

export function cjConnOpenValue(sessionId: string, host: string, port: number, password: string, db: number,
  timeoutMs: number, onState?: CangjieStateListener): CangjieSessionState {
  return toSessionState(cjConnOpen(sessionId, host, port, password, db, timeoutMs, onState));
}

export function cjConnOpenModeValue(sessionId: string, mode: string, host: string, port: number,
  masterName: string, password: string, db: number, timeoutMs: number,
  onState?: CangjieStateListener): CangjieSessionState {
  return toSessionState(cjConnOpenMode(sessionId, mode, host, port, masterName, password, db, timeoutMs, onState));
}

export function cjConnOpenModeTlsValue(sessionId: string, mode: string, host: string, port: number,
  masterName: string, verifyName: string, ca: string, password: string, db: number,
  timeoutMs: number, onState?: CangjieStateListener): CangjieSessionState {
  return toSessionState(cjConnOpenModeTls(sessionId, mode, host, port, masterName,
    verifyName, ca, password, db, timeoutMs, onState));
}

export function cjConnOpenTlsValue(sessionId: string, host: string, port: number, verifyName: string, ca: string,
  password: string, db: number, timeoutMs: number, onState?: CangjieStateListener): CangjieSessionState {
  return toSessionState(cjConnOpenTls(sessionId, host, port, verifyName, ca, password, db, timeoutMs, onState));
}

export function cjConnCloseValue(sessionId: string): CangjieSessionState {
  return toSessionState(cjConnClose(sessionId));
}

export function cjConnStateValue(sessionId: string): CangjieSessionState {
  return toSessionState(cjConnState(sessionId));
}

export function cjCmdExecuteValue(sessionId: string, commandName: string, args: string[],
  timeoutMs: number): CangjieCommandReply {
  return toCommandReply(cjCmdExecute(sessionId, commandName.toUpperCase(), args, timeoutMs));
}

export function cjKeyScanPageValue(sessionId: string, cursor: string, count: number, pattern: string,
  timeoutMs: number): CangjieScanReply {
  return toScanReply(cjKeyScanPage(sessionId, cursor, count, pattern, timeoutMs));
}

export function cjKeyScanAllKeysValue(sessionId: string, pattern: string, count: number,
  timeoutMs: number): CangjieScanReply {
  return toScanReply(cjKeyScanAllKeys(sessionId, pattern, count, timeoutMs));
}

export function cjCmdExecuteBatchValue(sessionId: string, commands: string[][],
  timeoutMs: number): CangjieBatchReply {
  return toBatchReply(cjCmdExecuteBatch(sessionId, commands, timeoutMs));
}

export function cjSubOpenValue(sessionId: string, host: string, port: number, password: string,
  channel: string): CangjieSessionState {
  return toSessionState(cjSubOpen(sessionId, host, port, password, channel));
}

export function cjSubCreateValue(sessionId: string, host: string, port: number, password: string,
  callback: (kind: string, channel: string, message: string) => void): CangjieSessionState {
  return toSessionState(cjSubCreate(sessionId, host, port, password, callback));
}

export function cjSubCreateTlsValue(sessionId: string, host: string, port: number, verifyName: string,
  caPem: string, password: string,
  callback: (kind: string, channel: string, message: string) => void): CangjieSessionState {
  return toSessionState(cjSubCreateTls(sessionId, host, port, verifyName, caPem, password, callback));
}

export function cjSubCreateModeValue(sessionId: string, mode: string, host: string, port: number,
  masterName: string, password: string,
  callback: (kind: string, channel: string, message: string) => void): CangjieSessionState {
  return toSessionState(cjSubCreateMode(sessionId, mode, host, port, masterName, password, callback));
}

export function cjSubCreateModeTlsValue(sessionId: string, mode: string, host: string, port: number,
  masterName: string, verifyName: string, caPem: string, password: string,
  callback: (kind: string, channel: string, message: string) => void): CangjieSessionState {
  return toSessionState(cjSubCreateModeTls(sessionId, mode, host, port, masterName, verifyName, caPem,
    password, callback));
}

export function cjSubSubscribeValue(sessionId: string, kind: string, name: string): CangjieSessionState {
  return toSessionState(cjSubSubscribe(sessionId, kind, name));
}

export function cjSubUnsubscribeValue(sessionId: string, kind: string, name: string): CangjieSessionState {
  return toSessionState(cjSubUnsubscribe(sessionId, kind, name));
}

export function cjSubOpenPatternValue(sessionId: string, host: string, port: number, password: string,
  pattern: string): CangjieSessionState {
  return toSessionState(cjSubOpenPattern(sessionId, host, port, password, pattern));
}

export function cjSubOpenCallbackValue(sessionId: string, host: string, port: number, password: string,
  channel: string, callback: (kind: string, channel: string, message: string) => void): CangjieSessionState {
  return toSessionState(cjSubOpenCallback(sessionId, host, port, password, channel, callback));
}

export function cjSubAwaitValue(sessionId: string, timeoutMs: number): CangjieSubMessage {
  const raw: CangjieSubEvent = cjSubAwait(sessionId, timeoutMs);
  return {
    ok: raw.ok,
    kind: raw.kind,
    channel: raw.channel,
    message: raw.message,
    errorCode: raw.errorCode,
    errorMessage: raw.errorMessage
  };
}

export function cjSubCloseValue(sessionId: string): CangjieSessionState {
  return toSessionState(cjSubClose(sessionId));
}

export function cjValueKeyMetaValue(sessionId: string, keys: string[], timeoutMs: number): CangjieKeyMetaReply {
  return toKeyMetaReply(cjValueKeyMeta(sessionId, keys, timeoutMs));
}

export function cjValueReadPageValue(sessionId: string, key: string, cursor: string, count: number,
  timeoutMs: number): CangjieValueReply {
  return toValueReply(cjValueReadPage(sessionId, key, cursor, count, timeoutMs));
}

export function cjConnSetReadOnlyValue(sessionId: string, readOnly: boolean): CangjieSessionState {
  return toSessionState(cjConnSetReadOnly(sessionId, readOnly));
}

/** 拉取兜底：回调可能因 App 未就绪而丢失，重连流程可主动取一次积压事件。 */
export function cjConnDrainStatesValue(sessionId: string): CangjieSessionEventItem[] {
  const raw: CangjieSessionEvent[] = cjConnDrainStates(sessionId);
  const items: CangjieSessionEventItem[] = [];
  for (let i: number = 0; i < raw.length; i++) {
    const event: CangjieSessionEvent = raw[i];
    items.push({ state: event.state, errorCode: event.errorCode, errorMessage: event.errorMessage });
  }
  return items;
}

export function cjHostInitValue(context: Object): string {
  return cjHostInit(context);
}

export function cjHostProbeValue(): string {
  return cjHostProbe();
}

export function cjAsyncSetCallbackValue(listener: CangjieAsyncListener): string {
  return cjAsyncSetCallback(listener);
}

export function cjAsyncBeginValue(requestId: string, payload: string): string {
  return cjAsyncBegin(requestId, payload);
}

export function cjHostAdapterProbeValue(): string {
  return cjHostAdapterProbe();
}

export function cjFormatOpenValue(requestId: string, sessionId: string, key: string, override: string,
  prefsJson: string, probeBytes: number, viewBytes: number, hardBytes: number, maxDepth: number,
  maxDecodeBytes: number): string {
  return cjFormatOpen(requestId, sessionId, key, override, prefsJson, probeBytes, viewBytes,
    hardBytes, maxDepth, maxDecodeBytes);
}

export function cjFormatSwitchValue(requestId: string, format: string): string {
  return cjFormatSwitch(requestId, format);
}

export function cjFormatLayerValue(requestId: string, layer: number): string {
  return cjFormatLayer(requestId, layer);
}

export function cjFormatLoadAllValue(requestId: string): string {
  return cjFormatLoadAll(requestId);
}

export function cjFormatRememberValue(requestId: string, scope: string): string {
  return cjFormatRemember(requestId, scope);
}

export function cjFormatCloseValue(requestId: string): string {
  return cjFormatClose(requestId);
}

export function cjFormatCellValue(requestId: string, text: string, format: string, layer: number): string {
  return cjFormatCell(requestId, text, format, layer);
}

export function cjFormatSelfCheckValue(requestId: string): string {
  return cjFormatSelfCheck(requestId);
}

export function cjValueProfileValue(text: string): string {
  return cjValueProfile(text);
}

export function cjValueWriteValue(sessionId: string, handlerId: string, kind: string, key: string,
  field: string, value: string, index: number, score: string, lat: string, ttlSeconds: number,
  readOnly: boolean): string {
  return cjValueWrite(sessionId, handlerId, kind, key, field, value, index, score, lat, ttlSeconds, readOnly);
}

export function cjValueSelfCheckValue(sessionId: string, hasJson: boolean, prefix: string): CangjieValueSelfCheckResult {
  return JSON.parse(cjValueSelfCheck(sessionId, hasJson, prefix)) as CangjieValueSelfCheckResult;
}

export function cjValueMetaValue(requestId: string, sessionId: string, keys: string[], hasJson: boolean): string {
  return cjValueMeta(requestId, sessionId, keys, hasJson);
}

export function cjValuePageValue(requestId: string, sessionId: string, hasJson: boolean, key: string,
  rawType: string, typeId: string, encoding: string, cursor: string, offset: number, limit: number,
  pattern: string, order: string, desc: boolean, override: string): string {
  return cjValuePage(requestId, sessionId, hasJson, key, rawType, typeId, encoding, cursor, offset, limit,
    pattern, order, desc, override);
}
export function cjServerProbeValue(requestId: string, sessionId: string, cluster: boolean): string {
  return cjServerProbe(requestId, sessionId, cluster);
}
export function cjConnSelectValue(requestId: string, sessionId: string, db: number): string {
  return cjConnSelect(requestId, sessionId, db);
}

export function cjConsoleRunValue(requestId: string, sessionId: string, line: string, readOnly: boolean): string {
  return cjConsoleRun(requestId, sessionId, line, readOnly);
}

export function cjKeyTreeFlatValue(requestId: string, keys: string[], types: string[], ttls: string[], sizes: string[], expanded: string[]): string {
  return cjKeyTreeFlat(requestId, keys, types, ttls, sizes, expanded);
}

export function cjKeyScanMatchValue(filter: string): string {
  return cjKeyScanMatch(filter);
}

export function cjKeyTreeDefaultExpandedValue(keys: string[], types: string[], ttls: string[],
  sizes: string[]): string[] {
  return JSON.parse(cjKeyTreeDefaultExpanded(keys, types, ttls, sizes)) as string[];
}

export function cjKeyTreeIsExpandedValue(expanded: string[], path: string): boolean {
  return cjKeyTreeIsExpanded(expanded, path);
}

export function cjKeyTreeAccordionValue(expanded: string[], path: string): string[] {
  return JSON.parse(cjKeyTreeAccordion(expanded, path)) as string[];
}

export function cjKeyTreePrefixValue(path: string): string {
  return cjKeyTreePrefix(path);
}

export function cjConsoleSplitValue(line: string): string {
  return cjConsoleSplit(line);
}

export function cjConsoleCompleteValue(line: string, commands: string[], keys: string[]): string[] {
  return JSON.parse(cjConsoleComplete(line, commands, keys)) as string[];
}

export function cjConsoleReplaceLastValue(line: string, candidate: string): string {
  return cjConsoleReplaceLast(line, candidate);
}

export function cjThemeNormalizeValue(mode: string): string {
  return cjThemeNormalize(mode);
}

export function cjThemeResolveDarkValue(mode: string, systemDark: boolean): boolean {
  return cjThemeResolveDark(mode, systemDark);
}

export function cjThemeLabelValue(mode: string): string {
  return cjThemeLabel(mode);
}

export function cjThemeNextValue(mode: string): string {
  return cjThemeNext(mode);
}

export function cjFontScaleValue(pref: string): number {
  return cjFontScale(pref);
}

export function cjRefreshParseValue(raw: string): number {
  return cjRefreshParse(raw);
}

export function cjRefreshLabelValue(seconds: number): string {
  return cjRefreshLabel(seconds);
}

export function cjRefreshPresetValue(seconds: number): boolean {
  return cjRefreshPreset(seconds);
}

export function cjRefreshCountdownValue(seconds: number, left: number, paused: boolean): string {
  return cjRefreshCountdown(seconds, left, paused);
}

export function cjDbNormalizeAliasesValue(keys: string[], values: string[]): string {
  return cjDbNormalizeAliases(keys, values);
}

export function cjDbAliasesToRecordValue(dbs: string[], aliases: string[]): string {
  return cjDbAliasesToRecord(dbs, aliases);
}

export function cjDbBuildEntriesValue(aliasDbs: string[], aliasValues: string[], countDbs: string[],
  counts: string[], currentDb: number, maxDb: number): string {
  return cjDbBuildEntries(aliasDbs, aliasValues, countDbs, counts, currentDb, maxDb);
}

export function cjDbParseKeyspaceValue(line: string): string {
  return cjDbParseKeyspace(line);
}

export function cjDbSelectSucceededValue(replyText: string, isError: boolean): boolean {
  return cjDbSelectSucceeded(replyText, isError);
}

export function cjConnNormalizePemValue(pem: string): string {
  return cjConnNormalizePem(pem);
}

export function cjProfileNewFolderIdValue(): string {
  return cjProfileNewFolderId();
}

export function cjProfileDisplayNameValue(name: string, host: string, port: number): string {
  return cjProfileDisplayName(name, host, port);
}

export function cjProfileGroupNameValue(group: string): string {
  return cjProfileGroupName(group);
}

export function cjProfileNormalizeFoldersValue(folders: string[]): string[] {
  return JSON.parse(cjProfileNormalizeFolders(folders)) as string[];
}

export function cjProfileNormalizeAliasesValue(keys: string[], values: string[]): string {
  return cjProfileNormalizeAliases(keys, values);
}

export function cjRedactArgsValue(args: string[]): string[] {
  return JSON.parse(cjRedactArgs(args)) as string[];
}

export function cjRedactLineValue(text: string): string {
  return cjRedactLine(text);
}

export function cjLogCategoryLabelValue(category: string): string {
  return cjLogCategoryLabel(category);
}

export function cjLogNormalizeCategoryValue(category: string): string {
  return cjLogNormalizeCategory(category);
}
