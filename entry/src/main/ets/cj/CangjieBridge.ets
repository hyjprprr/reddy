import {
  cjAdd, cjEcho, cjInteropArray, cjInteropBool, cjInteropBytes, cjPing, cjRedisPing, cjRedisTlsPing, cjSessionClose,
  cjSessionExecute, cjSessionOpen,
  cjSessionOpenTls, cjSessionReadValue, cjSessionScanPage, cjSessionSetReadOnly, cjSessionState,
  CangjieCommandResult, CangjieScanPage, CangjieSessionStatus, CangjieValuePage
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

export interface CangjieValueReply {
  ok: boolean;
  type: string;
  cursor: string;
  values: string[];
  truncated: boolean;
  errorCode: string;
  errorMessage: string;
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

export function cjSessionReadValueValue(sessionId: string, key: string, cursor: string, count: number,
  timeoutMs: number): CangjieValueReply {
  return toValueReply(cjSessionReadValue(sessionId, key, cursor, count, timeoutMs));
}

export function cjSessionSetReadOnlyValue(sessionId: string, readOnly: boolean): CangjieSessionState {
  return toSessionState(cjSessionSetReadOnly(sessionId, readOnly));
}
