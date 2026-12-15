import {
  cjAdd, cjEcho, cjInteropArray, cjInteropBool, cjInteropBytes, cjPing, cjRedisPing, cjRedisTlsPing, cjSessionClose,
  cjSessionExecute, cjSessionExecuteBatch, cjSessionOpen,
  cjSessionKeyMeta, cjSessionOpenMode, cjSessionOpenModeTls, cjSessionOpenTls, cjSessionReadValue, cjSessionScanPage, cjSessionSetReadOnly, cjSessionState,
  cjSubAwait, cjSubClose, cjSubCreate, cjSubCreateTls, cjSubOpen, cjSubOpenCallback, cjSubOpenPattern, cjSubSubscribe,
  cjSubUnsubscribe,
  CangjieCommandResult, CangjieBatchResult, CangjieKeyMeta, CangjieKeyMetaPage, CangjieRespNode, CangjieScanPage,
  CangjieSessionStatus, CangjieSubEvent, CangjieValuePage
} from 'libohos_app_cangjie_entry.so';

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

export function cjInteropBoolValue(value: boolean): boolean {
  return cjInteropBool(value);
}

export function cjInteropArrayValue(values: string[]): string[] {
  return cjInteropArray(values);
}

export function cjInteropBytesValue(data: ArrayBuffer): ArrayBuffer {
  return cjInteropBytes(data);
}

export function cjSessionOpenValue(sessionId: string, host: string, port: number, password: string, db: number,
  timeoutMs: number): CangjieSessionState {
  return toSessionState(cjSessionOpen(sessionId, host, port, password, db, timeoutMs));
}

export function cjSessionOpenModeValue(sessionId: string, mode: string, host: string, port: number,
  masterName: string, password: string, db: number, timeoutMs: number): CangjieSessionState {
  return toSessionState(cjSessionOpenMode(sessionId, mode, host, port, masterName, password, db, timeoutMs));
}

export function cjSessionOpenModeTlsValue(sessionId: string, mode: string, host: string, port: number,
  masterName: string, verifyName: string, ca: string, password: string, db: number,
  timeoutMs: number): CangjieSessionState {
  return toSessionState(cjSessionOpenModeTls(sessionId, mode, host, port, masterName,
    verifyName, ca, password, db, timeoutMs));
}

export function cjSessionOpenTlsValue(sessionId: string, host: string, port: number, verifyName: string, ca: string,
  password: string, db: number, timeoutMs: number): CangjieSessionState {
  return toSessionState(cjSessionOpenTls(sessionId, host, port, verifyName, ca, password, db, timeoutMs));
}

export function cjSessionCloseValue(sessionId: string): CangjieSessionState {
  return toSessionState(cjSessionClose(sessionId));
}

export function cjSessionStateValue(sessionId: string): CangjieSessionState {
  return toSessionState(cjSessionState(sessionId));
}

export function cjSessionExecuteValue(sessionId: string, commandName: string, args: string[],
  timeoutMs: number): CangjieCommandReply {
  return toCommandReply(cjSessionExecute(sessionId, commandName.toUpperCase(), args, timeoutMs));
}

export function cjSessionScanPageValue(sessionId: string, cursor: string, count: number, pattern: string,
  timeoutMs: number): CangjieScanReply {
  return toScanReply(cjSessionScanPage(sessionId, cursor, count, pattern, timeoutMs));
}

export function cjSessionExecuteBatchValue(sessionId: string, commands: string[][],
  timeoutMs: number): CangjieBatchReply {
  return toBatchReply(cjSessionExecuteBatch(sessionId, commands, timeoutMs));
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

export function cjSessionKeyMetaValue(sessionId: string, keys: string[], timeoutMs: number): CangjieKeyMetaReply {
  return toKeyMetaReply(cjSessionKeyMeta(sessionId, keys, timeoutMs));
}

export function cjSessionReadValueValue(sessionId: string, key: string, cursor: string, count: number,
  timeoutMs: number): CangjieValueReply {
  return toValueReply(cjSessionReadValue(sessionId, key, cursor, count, timeoutMs));
}

export function cjSessionSetReadOnlyValue(sessionId: string, readOnly: boolean): CangjieSessionState {
  return toSessionState(cjSessionSetReadOnly(sessionId, readOnly));
}
