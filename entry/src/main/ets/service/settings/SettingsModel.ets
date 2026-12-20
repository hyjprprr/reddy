/**
 * 设置中心的纯逻辑层。
 *
 * 默认值表、三层解析、写入校验与 schema 迁移链在仓颉引擎的
 * `settings_model.cj` 中实现；这里只保留 DTO、常量与对象映射。
 */
import {
  CangjieSettingDefRaw, CangjieSettingValueRaw, CangjieSettingsApplyRaw,
  CangjieSettingsDocRaw, CangjieSettingsParseRaw, CangjieSettingsValidateRaw,
  cjSettingsApplyValue, cjSettingsClearOverrideValue, cjSettingsDefsValue,
  cjSettingsDefaultValueOf, cjSettingsEmptyValue, cjSettingsFollowsValue, cjSettingsKeysValue,
  cjSettingsMigrateValue, cjSettingsParseValue, cjSettingsResetGroupValue,
  cjSettingsResolveValue, cjSettingsValidateValue
} from '../../cj/CangjieBridge';

export const SETTINGS_SCHEMA_VERSION: number = 3;
export const SETTINGS_DOC_KEY: string = 'settings.v1';
export const SETTINGS_BAK_KEY: string = 'settings.bak';

/** 设置项的归属层。连接级项处于「未覆盖」时跟随应用默认。 */
export const SCOPE_APP: string = 'app';
export const SCOPE_CONNECTION: string = 'connection';
export const SCOPE_SESSION: string = 'session';

export const KEY_THEME: string = 'theme.mode';
export const KEY_MONO_FONT: string = 'display.monoFont';
export const KEY_TIME_DISPLAY: string = 'display.time';
export const KEY_BINARY_DISPLAY: string = 'display.binary';
export const KEY_DANGER_CONFIRM: string = 'danger.confirm';
export const KEY_REFRESH_INTERVAL: string = 'refresh.interval';
export const KEY_PROBE_BYTES: string = 'limit.probeBytes';
export const KEY_VIEW_BYTES: string = 'limit.viewBytes';
export const KEY_HARD_BYTES: string = 'limit.hardBytes';
export const KEY_READ_ONLY: string = 'connection.readOnly';
export const KEY_SESSION_EXEMPT: string = 'session.confirmExempt';

export interface SettingValue {
  key: string;
  value: string;
}

export interface ConnectionSettings {
  connId: string;
  values: SettingValue[];
}

/** 内存快照：只含已持久化的两层，会话层单独放在内存里不落盘。 */
export interface SettingsDocument {
  schemaVersion: number;
  app: SettingValue[];
  connections: ConnectionSettings[];
}

export interface UpdateOutcome {
  ok: boolean;
  reason: string;
  value: string;
}

export class SettingDef {
  key: string;
  scope: string;
  def: string;
  allowed: string[];

  constructor(key: string, scope: string, def: string, allowed: string[] = []) {
    this.key = key;
    this.scope = scope;
    this.def = def;
    this.allowed = allowed;
  }
}

function toValues(raw: CangjieSettingValueRaw[]): SettingValue[] {
  const out: SettingValue[] = [];
  for (let i: number = 0; i < raw.length; i++) {
    out.push({ key: raw[i].key, value: raw[i].value });
  }
  return out;
}

function copyValues(target: SettingValue[], raw: CangjieSettingValueRaw[]): void {
  target.length = 0;
  for (let i: number = 0; i < raw.length; i++) {
    target.push({ key: raw[i].key, value: raw[i].value });
  }
}

function toDocument(raw: CangjieSettingsDocRaw): SettingsDocument {
  const connections: ConnectionSettings[] = [];
  for (let i: number = 0; i < raw.connections.length; i++) {
    connections.push({ connId: raw.connections[i].connId, values: toValues(raw.connections[i].values) });
  }
  return { schemaVersion: raw.schemaVersion, app: toValues(raw.app), connections: connections };
}

function copyDocument(target: SettingsDocument, raw: CangjieSettingsDocRaw): void {
  target.schemaVersion = raw.schemaVersion;
  copyValues(target.app, raw.app);
  const connections: ConnectionSettings[] = [];
  for (let i: number = 0; i < raw.connections.length; i++) {
    connections.push({ connId: raw.connections[i].connId, values: toValues(raw.connections[i].values) });
  }
  target.connections = connections;
}

function flattenSession(session: SettingValue[]): string[] {
  const out: string[] = [];
  for (let i: number = 0; i < session.length; i++) {
    out.push(session[i].key);
    out.push(session[i].value);
  }
  return out;
}

/** 默认值表：一份定义同时供解析、校验、设置页渲染使用。 */
export function settingDefs(): SettingDef[] {
  const raw: CangjieSettingDefRaw[] = cjSettingsDefsValue();
  const out: SettingDef[] = [];
  for (let i: number = 0; i < raw.length; i++) {
    out.push(new SettingDef(raw[i].key, raw[i].scope, raw[i].def, raw[i].allowed));
  }
  return out;
}

export function findDef(key: string): SettingDef | undefined {
  const defs: SettingDef[] = settingDefs();
  for (let i: number = 0; i < defs.length; i++) {
    if (defs[i].key === key) {
      return defs[i];
    }
  }
  return undefined;
}

export function defaultValue(key: string): string {
  return cjSettingsDefaultValueOf(key);
}

export function emptyDocument(): SettingsDocument {
  return toDocument(cjSettingsEmptyValue());
}

/** 三层解析：会话 > 连接覆盖 > 应用 > 内置默认。 */
export function resolveValue(doc: SettingsDocument, key: string, connId: string,
  session: SettingValue[]): string {
  return cjSettingsResolveValue(JSON.stringify(doc), key, connId, flattenSession(session));
}

/** 连接级项是否处于「跟随应用默认」（没有任何连接覆盖）。 */
export function followsApp(doc: SettingsDocument, key: string, connId: string): boolean {
  return cjSettingsFollowsValue(JSON.stringify(doc), key, connId);
}

/**
 * 写入校验：未知 key、非法枚举、非数字阈值、破坏单调关系一律拒绝，
 * 且调用方保证拒绝时不改 doc（先算后写）。
 */
export function validate(doc: SettingsDocument, key: string, value: string, connId: string,
  session: SettingValue[]): UpdateOutcome {
  const raw: CangjieSettingsValidateRaw = cjSettingsValidateValue(JSON.stringify(doc), key, value,
    connId, flattenSession(session));
  return { ok: raw.ok, reason: raw.reason, value: raw.value };
}

/** 校验通过后写入：scope=session 只进内存，其余写 app 或连接覆盖。 */
export function applyUpdate(doc: SettingsDocument, key: string, value: string, connId: string,
  session: SettingValue[]): boolean {
  const raw: CangjieSettingsApplyRaw = cjSettingsApplyValue(JSON.stringify(doc), key, value, connId,
    flattenSession(session));
  if (!raw.applied) {
    return false;
  }
  copyDocument(doc, raw.doc);
  copyValues(session, raw.session);
  return true;
}

/** 删除连接覆盖，回到「跟随应用默认」。 */
export function clearOverride(doc: SettingsDocument, key: string, connId: string): void {
  copyDocument(doc, cjSettingsClearOverrideValue(JSON.stringify(doc), key, connId));
}

/** 按分组恢复默认：只动传入的 key 集合，不碰其他分组与连接覆盖。 */
export function resetGroup(doc: SettingsDocument, keys: string[]): void {
  copyDocument(doc, cjSettingsResetGroupValue(JSON.stringify(doc), keys));
}

/** 旧结构 v1：扁平字符串表（ArkTS 用 Record 而非索引签名）。 */
export type LegacyV1 = Record<string, string>;

/** v1 → v3 的入口；v1 是扁平表，没有 app/connections 数组。 */
export function migrateLegacy(raw: LegacyV1): SettingsDocument {
  return toDocument(cjSettingsMigrateValue(JSON.stringify(raw)));
}

/** 迁移函数链：v2 → v3；更高版本由调用方拒绝导入。 */
export function migrate(doc: SettingsDocument): SettingsDocument {
  const migrated: CangjieSettingsDocRaw = cjSettingsMigrateValue(JSON.stringify(doc));
  copyDocument(doc, migrated);
  return doc;
}

export interface ParseResult {
  doc: SettingsDocument;
  damaged: boolean;
}

/** 解析磁盘 JSON；损坏一律回落默认值，并把原文交给调用方备份。 */
export function parseDocument(text: string): ParseResult {
  const raw: CangjieSettingsParseRaw = cjSettingsParseValue(text);
  return { doc: toDocument(raw.doc), damaged: raw.damaged };
}

/** 会话层在进程重启后清空；其余两层序列化落盘。 */
export function serializeDocument(doc: SettingsDocument): string {
  return JSON.stringify({
    schemaVersion: SETTINGS_SCHEMA_VERSION,
    app: doc.app,
    connections: doc.connections
  });
}

export function appearanceKeys(): string[] {
  return cjSettingsKeysValue('appearance');
}

export function limitKeys(): string[] {
  return cjSettingsKeysValue('limit');
}
