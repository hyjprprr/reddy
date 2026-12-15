/**
 * 设置中心的纯逻辑层：默认值、三层解析、写入校验、schema 迁移链。
 *
 * 这里刻意不引用 @kit / UIAbility：取值规则必须能脱离设备逐条单测——
 * 「改应用默认会不会推着未覆盖的连接一起变」「非法阈值会不会把旧值改坏」
 * 这类问题在界面上只会表现为偶尔不对，复现成本远高于在这里断言。
 * 持久化与变更广播在 SettingsStore，它只调用本文件的纯函数。
 */
import { REFRESH_MAX_SECONDS } from './RefreshInterval';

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
export const KEY_ENGINE: string = 'connection.engine';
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

/** 默认值表：一份定义同时供解析、校验、设置页渲染使用。 */
export function settingDefs(): SettingDef[] {
  return [
    new SettingDef(KEY_THEME, SCOPE_APP, 'system', ['system', 'light', 'dark']),
    new SettingDef(KEY_MONO_FONT, SCOPE_APP, 'medium', ['small', 'medium', 'large']),
    new SettingDef(KEY_TIME_DISPLAY, SCOPE_APP, 'relative', ['relative', 'local', 'utc']),
    new SettingDef(KEY_BINARY_DISPLAY, SCOPE_APP, 'hex', ['hex', 'printable']),
    new SettingDef(KEY_DANGER_CONFIRM, SCOPE_APP, 'always', ['always', 'high', 'off']),
    // 刷新频率不锁死在预设档：值页下拉与设置页共用这里，自定义秒数同样合法。
    new SettingDef(KEY_REFRESH_INTERVAL, SCOPE_APP, '0', []),
    new SettingDef(KEY_PROBE_BYTES, SCOPE_APP, '4096', []),
    new SettingDef(KEY_VIEW_BYTES, SCOPE_APP, '65536', []),
    new SettingDef(KEY_HARD_BYTES, SCOPE_APP, '67108864', []),
    new SettingDef(KEY_READ_ONLY, SCOPE_CONNECTION, 'false', ['true', 'false']),
    new SettingDef(KEY_ENGINE, SCOPE_CONNECTION, 'arkts', ['arkts', 'cangjie']),
    new SettingDef(KEY_SESSION_EXEMPT, SCOPE_SESSION, 'false', ['true', 'false'])
  ];
}

export function findDef(key: string): SettingDef | undefined {
  const defs: SettingDef[] = settingDefs();
  for (let i = 0; i < defs.length; i++) {
    if (defs[i].key === key) {
      return defs[i];
    }
  }
  return undefined;
}

export function defaultValue(key: string): string {
  const def: SettingDef | undefined = findDef(key);
  return def === undefined ? '' : def.def;
}

export function emptyDocument(): SettingsDocument {
  return { schemaVersion: SETTINGS_SCHEMA_VERSION, app: [], connections: [] };
}

function valueOf(items: SettingValue[], key: string): string | undefined {
  for (let i = 0; i < items.length; i++) {
    if (items[i].key === key) {
      return items[i].value;
    }
  }
  return undefined;
}

function putValue(items: SettingValue[], key: string, value: string): void {
  for (let i = 0; i < items.length; i++) {
    if (items[i].key === key) {
      items[i].value = value;
      return;
    }
  }
  items.push({ key: key, value: value });
}

function connectionValues(doc: SettingsDocument, connId: string): SettingValue[] {
  for (let i = 0; i < doc.connections.length; i++) {
    if (doc.connections[i].connId === connId) {
      return doc.connections[i].values;
    }
  }
  const created: ConnectionSettings = { connId: connId, values: [] };
  doc.connections.push(created);
  return created.values;
}

/** 三层解析：会话 > 连接覆盖 > 应用 > 内置默认。 */
export function resolveValue(doc: SettingsDocument, key: string, connId: string,
  session: SettingValue[]): string {
  const fromSession: string | undefined = valueOf(session, key);
  if (fromSession !== undefined) {
    return fromSession;
  }
  const def: SettingDef | undefined = findDef(key);
  if (def === undefined) {
    return '';
  }
  if (connId.length > 0 && def.scope !== SCOPE_SESSION) {
    const fromConn: string | undefined = valueOf(doc.connections.length > 0 ? findConnValues(doc, connId) : [], key);
    if (fromConn !== undefined) {
      return fromConn;
    }
  }
  if (def.scope !== SCOPE_SESSION) {
    const fromApp: string | undefined = valueOf(doc.app, key);
    if (fromApp !== undefined) {
      return fromApp;
    }
  }
  return def.def;
}

function findConnValues(doc: SettingsDocument, connId: string): SettingValue[] {
  for (let i = 0; i < doc.connections.length; i++) {
    if (doc.connections[i].connId === connId) {
      return doc.connections[i].values;
    }
  }
  return [];
}

/** 连接级项是否处于「跟随应用默认」（没有任何连接覆盖）。 */
export function followsApp(doc: SettingsDocument, key: string, connId: string): boolean {
  return valueOf(findConnValues(doc, connId), key) === undefined;
}

/**
 * 写入校验：未知 key、非法枚举、非数字阈值、破坏单调关系一律拒绝，
 * 且调用方保证拒绝时不改 doc（先算后写）。
 */
export function validate(doc: SettingsDocument, key: string, value: string, connId: string,
  session: SettingValue[]): UpdateOutcome {
  const def: SettingDef | undefined = findDef(key);
  if (def === undefined) {
    return { ok: false, reason: '未知设置项：' + key, value: value };
  }
  if (def.allowed.length > 0 && def.allowed.indexOf(value) < 0) {
    return { ok: false, reason: '取值不在允许范围内：' + value, value: value };
  }
  if (key === KEY_REFRESH_INTERVAL) {
    const seconds: number = Number(value);
    if (value.trim().length === 0 || !Number.isInteger(seconds) ||
      seconds < 0 || seconds > REFRESH_MAX_SECONDS) {
      return {
        ok: false,
        reason: '刷新间隔需为 0（关闭）或 1–' + REFRESH_MAX_SECONDS.toString() + ' 秒的整数',
        value: value
      };
    }
  }
  if (key === KEY_PROBE_BYTES || key === KEY_VIEW_BYTES || key === KEY_HARD_BYTES) {
    const num: number = Number(value);
    if (!Number.isInteger(num) || num <= 0) {
      return { ok: false, reason: '阈值必须是正整数', value: value };
    }
    const probe: number = Number(resolveOverridden(doc, KEY_PROBE_BYTES, value, key, connId, session));
    const viewBytes: number = Number(resolveOverridden(doc, KEY_VIEW_BYTES, value, key, connId, session));
    const hard: number = Number(resolveOverridden(doc, KEY_HARD_BYTES, value, key, connId, session));
    if (!(probe > 0 && probe <= viewBytes && viewBytes <= hard)) {
      return {
        ok: false,
        reason: '需满足 探测上限 ≤ 展示上限 ≤ 硬上限',
        value: value
      };
    }
  }
  return { ok: true, reason: '', value: value };
}

function resolveOverridden(doc: SettingsDocument, key: string, pending: string, pendingKey: string,
  connId: string, session: SettingValue[]): string {
  if (key === pendingKey) {
    return pending;
  }
  return resolveValue(doc, key, connId, session);
}

/** 校验通过后写入：scope=session 只进内存，其余写 app 或连接覆盖。 */
export function applyUpdate(doc: SettingsDocument, key: string, value: string, connId: string,
  session: SettingValue[]): boolean {
  const outcome: UpdateOutcome = validate(doc, key, value, connId, session);
  if (!outcome.ok) {
    return false;
  }
  const def: SettingDef | undefined = findDef(key);
  if (def === undefined) {
    return false;
  }
  if (def.scope === SCOPE_SESSION) {
    putValue(session, key, value);
  } else if (connId.length > 0) {
    // 传了 connId 就是连接级覆盖：即使是应用级项（主题、阈值、策略）也
    // 允许按连接覆盖，未覆盖时通过 resolveValue 自动跟随应用默认
    putValue(connectionValues(doc, connId), key, value);
  } else {
    putValue(doc.app, key, value);
  }
  return true;
}

/** 删除连接覆盖，回到「跟随应用默认」。 */
export function clearOverride(doc: SettingsDocument, key: string, connId: string): void {
  for (let i = 0; i < doc.connections.length; i++) {
    if (doc.connections[i].connId !== connId) {
      continue;
    }
    const values: SettingValue[] = doc.connections[i].values;
    for (let j = values.length - 1; j >= 0; j--) {
      if (values[j].key === key) {
        values.splice(j, 1);
      }
    }
  }
}

/** 按分组恢复默认：只动传入的 key 集合，不碰其他分组与连接覆盖。 */
export function resetGroup(doc: SettingsDocument, keys: string[]): void {
  for (let i = 0; i < keys.length; i++) {
    const def: SettingDef | undefined = findDef(keys[i]);
    if (def === undefined || def.scope !== SCOPE_APP) {
      continue;
    }
    for (let j = doc.app.length - 1; j >= 0; j--) {
      if (doc.app[j].key === keys[i]) {
        doc.app.splice(j, 1);
      }
    }
  }
}

/** 旧结构 v1：扁平字符串表（ArkTS 用 Record 而非索引签名）。 */
export type LegacyV1 = Record<string, string>;

function v1ToV2(raw: LegacyV1): SettingsDocument {
  const doc: SettingsDocument = emptyDocument();
  doc.schemaVersion = 2;
  const keys: string[] = Object.keys(raw);
  for (let i = 0; i < keys.length; i++) {
    if (findDef(keys[i]) !== undefined) {
      putValue(doc.app, keys[i], raw[keys[i]]);
    }
  }
  return doc;
}

function v2ToV3(doc: SettingsDocument): SettingsDocument {
  doc.schemaVersion = 3;
  if (!Array.isArray(doc.connections)) {
    doc.connections = [];
  }
  return doc;
}

/** v1 → v3 的入口；v1 是扁平表，没有 app/connections 数组。 */
export function migrateLegacy(raw: LegacyV1): SettingsDocument {
  return v2ToV3(v1ToV2(raw));
}

/** 迁移函数链：v2 → v3；更高版本由调用方拒绝导入。 */
export function migrate(doc: SettingsDocument): SettingsDocument {
  if (doc.schemaVersion === 2) {
    return v2ToV3(doc);
  }
  doc.schemaVersion = SETTINGS_SCHEMA_VERSION;
  if (!Array.isArray(doc.app)) {
    doc.app = [];
  }
  if (!Array.isArray(doc.connections)) {
    doc.connections = [];
  }
  return doc;
}

export interface ParseResult {
  doc: SettingsDocument;
  damaged: boolean;
}

/** 解析磁盘 JSON；损坏一律回落默认值，并把原文交给调用方备份。 */
export function parseDocument(text: string): ParseResult {
  if (text.length === 0) {
    return { doc: emptyDocument(), damaged: false };
  }
  try {
    const parsed: Object = JSON.parse(text) as Object;
    if (parsed === null || typeof parsed !== 'object') {
      return { doc: emptyDocument(), damaged: true };
    }
    const doc: SettingsDocument = parsed as SettingsDocument;
    if (doc.schemaVersion === 1) {
      return { doc: migrateLegacy(parsed as LegacyV1), damaged: false };
    }
    // v1 扁平表没有 schemaVersion 字段：出现任一已知设置键就按 v1 迁移
    if (doc.schemaVersion === undefined) {
      const keys: string[] = Object.keys(parsed);
      for (let i = 0; i < keys.length; i++) {
        if (findDef(keys[i]) !== undefined) {
          return { doc: migrateLegacy(parsed as LegacyV1), damaged: false };
        }
      }
      return { doc: emptyDocument(), damaged: true };
    }
    if (typeof doc.schemaVersion !== 'number' || !Array.isArray(doc.app) ||
      doc.schemaVersion > SETTINGS_SCHEMA_VERSION) {
      return { doc: emptyDocument(), damaged: true };
    }
    return { doc: migrate(doc), damaged: false };
  } catch (err) {
    return { doc: emptyDocument(), damaged: true };
  }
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
  return [KEY_THEME, KEY_MONO_FONT, KEY_TIME_DISPLAY, KEY_BINARY_DISPLAY];
}

export function limitKeys(): string[] {
  return [KEY_PROBE_BYTES, KEY_VIEW_BYTES, KEY_HARD_BYTES];
}
