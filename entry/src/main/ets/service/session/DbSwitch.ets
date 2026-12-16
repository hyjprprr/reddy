/**
 * 库切换的纯逻辑。
 *
 * 这一层不碰网络也不碰 UI，只回答三件事：
 *   1. 某个库号的展示名是什么（别名优先，缺省 `dbN`）；
 *   2. 选择器该列出哪些库（当前库、有键的库、有别名配置的库都要在）；
 *   3. 一次 SELECT 的结果算不算切换成功。
 *
 * 抽出来是为了让「切库四处同步」能被单测钉死：UI 只消费这里的结论，
 * 不再各自解析别名或判断成功，避免提示符说成功、键列表却没重扫的分裂。
 */

/** 库条目：选择器与提示符共用同一种形状。 */
export class DbEntry {
  /** 库号，发往服务端的 SELECT 参数。 */
  db: number = 0;
  /** 本地别名；空串表示未配置。 */
  alias: string = '';
  /** 键数；-1 表示未知（概览快照还没拿到）。 */
  keys: number = -1;
  /** 是否为当前库。 */
  active: boolean = false;

  /** 展示文案：有别名时「别名（dbN）」，否则「dbN」。 */
  label(): string {
    return this.alias.length > 0 ? this.alias + '（db' + this.db.toString() + '）'
      : 'db' + this.db.toString();
  }

  /** 紧凑文案：用于顶栏胶囊，别名太长时只显示别名。 */
  shortLabel(): string {
    return this.alias.length > 0 ? this.alias : 'db' + this.db.toString();
  }
}

const MAX_ALIAS: number = 24;

/** 别名清洗：去空白、夹长度，非法库号键直接丢弃。 */
export function normalizeDbAliases(raw: Object | undefined | null): Map<number, string> {
  const out: Map<number, string> = new Map<number, string>();
  if (raw === undefined || raw === null) {
    return out;
  }
  const source = raw as Record<string, string>;
  const keys: string[] = Object.keys(source);
  for (let i: number = 0; i < keys.length; i++) {
    const key: string = keys[i];
    const db: number = parseDbKey(key);
    if (db < 0) {
      continue;
    }
    const value: string = typeof source[key] === 'string' ? source[key].trim() : '';
    if (value.length === 0) {
      continue;
    }
    out.set(db, value.length > MAX_ALIAS ? value.substring(0, MAX_ALIAS) : value);
  }
  return out;
}

/** 只接受 `dbN` 形式的键；`db0` / `0` / `db01` 中只有前两者里的合法形式被接受。 */
function parseDbKey(key: string): number {
  if (key.length < 3 || key.substring(0, 2) !== 'db') {
    return -1;
  }
  const digits: string = key.substring(2);
  for (let i: number = 0; i < digits.length; i++) {
    const code: number = digits.charCodeAt(i);
    if (code < 0x30 || code > 0x39) {
      return -1;
    }
  }
  // 前导零会造成 db0 与 db00 两份别名争同一个库，统一拒绝
  if (digits.length > 1 && digits.charAt(0) === '0') {
    return -1;
  }
  const value: number = Number(digits);
  return isFinite(value) ? value : -1;
}

/** 序列化用的普通对象；空映射写空对象，旧配置仍可读。 */
export function aliasesToRecord(aliases: Map<number, string>): Record<string, string> {
  const out: Record<string, string> = {};
  aliases.forEach((alias: string, db: number) => {
    out['db' + db.toString()] = alias;
  });
  return out;
}

/**
 * 构造选择器列表。
 *
 * 至少列出 0..maxDb 的全部库（与概览的「全库」口径一致），再补上别名库
 * 和键数快照里出现过的库——否则用户配了别名 db7 却看不到它。
 * 去重后按库号升序，当前库排在最前（胶囊展开第一眼就能看到所在库）。
 */
export function buildDbEntries(aliases: Map<number, string>, keyCounts: Map<number, number>,
  currentDb: number, maxDb: number = 15): DbEntry[] {
  const present: number[] = [];
  for (let db: number = 0; db <= maxDb; db++) {
    present.push(db);
  }
  aliases.forEach((_alias: string, db: number) => {
    if (present.indexOf(db) < 0) {
      present.push(db);
    }
  });
  keyCounts.forEach((_count: number, db: number) => {
    if (present.indexOf(db) < 0) {
      present.push(db);
    }
  });
  present.sort((a: number, b: number) => a - b);

  const out: DbEntry[] = [];
  for (let i: number = 0; i < present.length; i++) {
    const db: number = present[i];
    const entry: DbEntry = new DbEntry();
    entry.db = db;
    const alias: string | undefined = aliases.get(db);
    entry.alias = alias === undefined ? '' : alias;
    const count: number | undefined = keyCounts.get(db);
    entry.keys = count === undefined ? -1 : count;
    entry.active = db === currentDb;
    out.push(entry);
  }
  // 当前库置顶：展开列表时不用在十几行里找自己
  const idx: number = out.findIndex((e: DbEntry) => e.active);
  if (idx > 0) {
    const mine: DbEntry = out[idx];
    out.splice(idx, 1);
    out.unshift(mine);
  }
  return out;
}

/** 从 `db0: 3` 这样的 Keyspace 行提取库号与键数；非 Keyspace 行返回 null。 */
export function parseKeyspaceLine(line: string): DbEntry | null {
  const trimmed: string = line.trim();
  if (trimmed.substring(0, 2) !== 'db' || trimmed.indexOf(':') < 0) {
    return null;
  }
  const colon: number = trimmed.indexOf(':');
  const dbText: string = trimmed.substring(2, colon);
  if (dbText.length === 0) {
    return null;
  }
  for (let i: number = 0; i < dbText.length; i++) {
    const code: number = dbText.charCodeAt(i);
    if (code < 0x30 || code > 0x39) {
      return null;
    }
  }
  const rest: string = trimmed.substring(colon + 1);
  const match: RegExpMatchArray | null = rest.match(/keys=(\d+)/);
  const db: number = Number(dbText);
  if (!isFinite(db) || match === null) {
    return null;
  }
  const entry: DbEntry = new DbEntry();
  entry.db = db;
  entry.keys = Number(match[1]);
  return entry;
}

/**
 * SELECT 回复是否代表切换成功。
 *
 * 只认 +OK：错误回复、整数回复、半吊子的字符串都不是成功。
 * 失败时调用方必须保持提示符/键列表/概览原状，不许"假装切过去"。
 */
export function selectSucceeded(replyText: string, isError: boolean): boolean {
  return !isError && replyText.trim().toUpperCase() === 'OK';
}
