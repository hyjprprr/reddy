import {
  cjDbAliasesToRecordValue, cjDbBuildEntriesValue, cjDbNormalizeAliasesValue,
  cjDbParseKeyspaceValue, cjDbSelectSucceededValue
} from '../../cj/CangjieBridge';

/**
 * 库切换的薄适配；别名校验、选择器构造与 SELECT 判定都在仓颉引擎的
 * `db_switch.cj` 中完成，这里只保留 UI 使用的 DTO。
 */
export class DbEntry {
  db: number = 0;
  alias: string = '';
  keys: number = -1;
  active: boolean = false;

  label(): string {
    return this.alias.length > 0 ? this.alias + '（db' + this.db.toString() + '）'
      : 'db' + this.db.toString();
  }

  shortLabel(): string {
    return this.alias.length > 0 ? this.alias : 'db' + this.db.toString();
  }
}

interface RawDbEntry {
  db: number;
  alias: string;
  keys: number;
  active: boolean;
}

function entriesOf(raw: RawDbEntry[]): DbEntry[] {
  const out: DbEntry[] = [];
  for (let i: number = 0; i < raw.length; i++) {
    const entry: DbEntry = new DbEntry();
    entry.db = raw[i].db;
    entry.alias = raw[i].alias;
    entry.keys = raw[i].keys;
    entry.active = raw[i].active;
    out.push(entry);
  }
  return out;
}

export function normalizeDbAliases(raw: Object | undefined | null): Map<number, string> {
  const out: Map<number, string> = new Map<number, string>();
  if (raw === undefined || raw === null) {
    return out;
  }
  const source = raw as Record<string, string>;
  const keys: string[] = Object.keys(source);
  const values: string[] = [];
  for (let i: number = 0; i < keys.length; i++) {
    const value = source[keys[i]];
    values.push(typeof value === 'string' ? value : '');
  }
  const parsed: Record<string, string> =
    JSON.parse(cjDbNormalizeAliasesValue(keys, values)) as Record<string, string>;
  const normalized: string[] = Object.keys(parsed);
  for (let i: number = 0; i < normalized.length; i++) {
    const db: number = Number(normalized[i].substring(2));
    if (Number.isFinite(db)) {
      out.set(db, parsed[normalized[i]]);
    }
  }
  return out;
}

export function aliasesToRecord(aliases: Map<number, string>): Record<string, string> {
  const dbs: string[] = [];
  const values: string[] = [];
  aliases.forEach((alias: string, db: number) => {
    dbs.push(db.toString());
    values.push(alias);
  });
  return JSON.parse(cjDbAliasesToRecordValue(dbs, values)) as Record<string, string>;
}

export function buildDbEntries(aliases: Map<number, string>, keyCounts: Map<number, number>,
  currentDb: number, maxDb: number = 15): DbEntry[] {
  const aliasDbs: string[] = [];
  const aliasValues: string[] = [];
  aliases.forEach((alias: string, db: number) => {
    aliasDbs.push(db.toString());
    aliasValues.push(alias);
  });
  const countDbs: string[] = [];
  const counts: string[] = [];
  keyCounts.forEach((count: number, db: number) => {
    countDbs.push(db.toString());
    counts.push(count.toString());
  });
  const raw: RawDbEntry[] = JSON.parse(cjDbBuildEntriesValue(aliasDbs, aliasValues, countDbs,
    counts, currentDb, maxDb)) as RawDbEntry[];
  return entriesOf(raw);
}

export function parseKeyspaceLine(line: string): DbEntry | null {
  const text: string = cjDbParseKeyspaceValue(line);
  if (text === 'null') {
    return null;
  }
  return entriesOf([JSON.parse(text) as RawDbEntry])[0];
}

export function selectSucceeded(replyText: string, isError: boolean): boolean {
  return cjDbSelectSucceededValue(replyText, isError);
}
