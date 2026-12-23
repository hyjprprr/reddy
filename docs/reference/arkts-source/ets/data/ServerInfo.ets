/**
 * Redis INFO 的解析与语义分组（纯逻辑，不依赖 UI 与设备 API）。
 *
 * INFO 原文直接铺在界面上既难读又容易漏掉关键指标；这里把它按 `# Section`
 * 切成组，再派生出身份、内存、命中率、Keyspace、复制与持久化几组字段。
 * 所有数值缺失都返回 -1，界面据此显示「—」而不是把 0 误读成真实取值。
 */

export class InfoField {
  key: string = '';
  value: string = '';

  constructor(key: string, value: string) {
    this.key = key;
    this.value = value;
  }
}

export class InfoGroup {
  name: string = '';
  fields: InfoField[] = [];

  constructor(name: string) {
    this.name = name;
  }

  get(key: string): string {
    for (let i: number = 0; i < this.fields.length; i++) {
      if (this.fields[i].key === key) {
        return this.fields[i].value;
      }
    }
    return '';
  }
}

export class KeyspaceStat {
  db: string = '';
  keys: number = -1;
  expires: number = -1;
  avgTtl: number = -1;

  constructor(db: string) {
    this.db = db;
  }
}

export class DbDistribution {
  db: string = "";
  groups: InfoField[] = [];

  constructor(db: string) {
    this.db = db;
  }
}

export class ServerSnapshot {
  groups: InfoGroup[] = [];
  keyspaces: KeyspaceStat[] = [];
  /** Redis 8 的 dbN_distrib_* 分组。 */
  distributions: DbDistribution[] = [];
  version: string = '';
  mode: string = '';
  role: string = '';
  port: string = '';
  os: string = '';
  uptimeSeconds: number = -1;
  usedMemory: number = -1;
  maxMemory: number = -1;
  memFragmentation: number = -1;
  hits: number = -1;
  misses: number = -1;
  hitRate: number = -1;
  connectedClients: number = -1;
  replicas: number = -1;
  rdbLastSave: number = -1;
  rdbChanges: number = -1;
  aofEnabled: boolean = false;

  group(name: string): InfoGroup {
    for (let i: number = 0; i < this.groups.length; i++) {
      if (this.groups[i].name === name) {
        return this.groups[i];
      }
    }
    return new InfoGroup(name);
  }

  value(section: string, key: string): string {
    return this.group(section).get(key);
  }
}

export function numeric(text: string): number {
  if (text.length === 0) {
    return -1;
  }
  const parsed: number = Number(text);
  return Number.isFinite(parsed) ? parsed : -1;
}

function parseKeyspaceValue(name: string, value: string): KeyspaceStat {
  const stat: KeyspaceStat = new KeyspaceStat(name);
  const parts: string[] = value.split(',');
  for (let i: number = 0; i < parts.length; i++) {
    const pair: string[] = parts[i].split('=');
    if (pair.length !== 2) {
      continue;
    }
    if (pair[0] === 'keys') {
      stat.keys = numeric(pair[1]);
    } else if (pair[0] === 'expires') {
      stat.expires = numeric(pair[1]);
    } else if (pair[0] === 'avg_ttl') {
      stat.avgTtl = numeric(pair[1]);
    }
  }
  return stat;
}

/** 解析 INFO 文本；空输入返回空快照而不是抛错。 */
export function parseInfo(text: string): ServerSnapshot {
  const snapshot: ServerSnapshot = new ServerSnapshot();
  const lines: string[] = text.split('\n');
  let current: string = 'Server';
  let group: InfoGroup = new InfoGroup(current);
  snapshot.groups.push(group);

  for (let i: number = 0; i < lines.length; i++) {
    const line: string = lines[i].trim();
    if (line.length === 0) {
      continue;
    }
    if (line.charAt(0) === '#') {
      const name: string = line.replace(/^#+\s*/, '').trim();
      if (name.length > 0) {
        current = name;
        // INFO 常以 `# Server` 开头，默认组也是 Server；空组改名而不是再压一个，
        // 否则 snapshot.group('Server') 会先命中那个空组，所有身份字段都取不到。
        if (group.fields.length === 0) {
          group.name = current;
        } else {
          group = new InfoGroup(current);
          snapshot.groups.push(group);
        }
      }
      continue;
    }
    const at: number = line.indexOf(':');
    if (at <= 0) {
      continue;
    }
    const key: string = line.substring(0, at);
    const value: string = line.substring(at + 1);
    group.fields.push(new InfoField(key, value));
    if (key.indexOf('db') === 0) {
      snapshot.keyspaces.push(parseKeyspaceValue(key, value));
    }
  }

  snapshot.version = snapshot.group('Server').get('redis_version');
  snapshot.mode = snapshot.group('Server').get('redis_mode');
  snapshot.role = snapshot.group('Replication').get('role');
  if (snapshot.role.length === 0) {
    snapshot.role = snapshot.group('Server').get('redis_mode');
  }
  snapshot.port = snapshot.group('Server').get('tcp_port');
  snapshot.os = snapshot.group('Server').get('os');
  snapshot.uptimeSeconds = numeric(snapshot.group('Server').get('uptime_in_seconds'));

  snapshot.usedMemory = numeric(snapshot.group('Memory').get('used_memory'));
  snapshot.maxMemory = numeric(snapshot.group('Memory').get('maxmemory'));
  snapshot.memFragmentation = numeric(snapshot.group('Memory').get('mem_fragmentation_ratio'));
  snapshot.hits = numeric(snapshot.group('Stats').get('keyspace_hits'));
  snapshot.misses = numeric(snapshot.group('Stats').get('keyspace_misses'));
  if (snapshot.hits >= 0 && snapshot.misses >= 0 && snapshot.hits + snapshot.misses > 0) {
    snapshot.hitRate = snapshot.hits / (snapshot.hits + snapshot.misses);
  }
  snapshot.connectedClients = numeric(snapshot.group('Clients').get('connected_clients'));
  snapshot.replicas = numeric(snapshot.group('Replication').get('connected_slaves'));
  snapshot.rdbLastSave = numeric(snapshot.group('Persistence').get('rdb_last_save_time'));
  snapshot.rdbChanges = numeric(snapshot.group('Persistence').get('rdb_changes_since_last_save'));
  snapshot.aofEnabled = snapshot.group('Persistence').get('aof_enabled') === '1';
  return snapshot;
}

export class ClusterNodeView {
  id: string = '';
  address: string = '';
  role: string = '';
  slots: string = '';
  master: string = '';

  constructor(id: string) {
    this.id = id;
  }
}

/** 解析 `CLUSTER NODES`：只取界面需要的地址、角色、槽位与主节点。 */
export function parseClusterNodes(text: string): ClusterNodeView[] {
  const nodes: ClusterNodeView[] = [];
  const lines: string[] = text.split('\n');
  for (let i: number = 0; i < lines.length; i++) {
    const line: string = lines[i].trim();
    if (line.length === 0) {
      continue;
    }
    const cols: string[] = line.split(/\s+/);
    if (cols.length < 8) {
      continue;
    }
    const node: ClusterNodeView = new ClusterNodeView(cols[0]);
    const addressParts: string[] = cols[1].split('@');
    node.address = addressParts[0];
    const flags: string[] = cols[2].split(',');
    const roles: string[] = [];
    for (let f: number = 0; f < flags.length; f++) {
      if (flags[f] !== 'myself') {
        roles.push(flags[f]);
      }
    }
    node.role = roles.length === 0 ? '—' : roles.join(',');
    node.master = cols[3] === '-' ? '—' : cols[3];
    const slots: string[] = [];
    for (let c: number = 8; c < cols.length; c++) {
      slots.push(cols[c]);
    }
    node.slots = slots.length === 0 ? '—' : slots.join(' ');
    nodes.push(node);
  }
  return nodes;
}

/** INFO 被禁用 / 无权限时返回可读原因，其他错误返回空串。 */
export function infoBlockReason(error: string): string {
  const lower: string = error.toLowerCase();
  if (lower.indexOf('unknown command') >= 0 || lower.indexOf('err unknown') >= 0) {
    return '服务端未开放 INFO（可能被 rename-command 禁用）';
  }
  if (lower.indexOf('noauth') >= 0 || lower.indexOf('noperm') >= 0 ||
    lower.indexOf('permission') >= 0) {
    return '当前账号无权执行 INFO';
  }
  return '';
}

/** 从 INFO 的库名（如 db2）解析出库号；解析不出返回 -1。 */
export function dbNumber(db: string): number {
  if (db.length <= 2 || db.charAt(0) !== 'd' || db.charAt(1) !== 'b') {
    return -1;
  }
  const value: number = numeric(db.substring(2));
  return value;
}

/**
 * 概览展示用的全部逻辑库：按库号升序，空库保留（keys=0 照常显示）。
 * INFO 里 key 为 dbN 的行都算一个逻辑库，当前库高亮由视图按 activeDb 判断。
 */
export function allKeyspaces(stats: KeyspaceStat[]): KeyspaceStat[] {
  const out: KeyspaceStat[] = stats.slice();
  out.sort((a: KeyspaceStat, b: KeyspaceStat): number => dbNumber(a.db) - dbNumber(b.db));
  return out;
}

/** 空库折叠：只保留非空库，空库数量单独给出。 */
export function visibleKeyspaces(stats: KeyspaceStat[]): KeyspaceStat[] {
  const out: KeyspaceStat[] = [];
  for (let i: number = 0; i < stats.length; i++) {
    if (stats[i].keys > 0) {
      out.push(stats[i]);
    }
  }
  return out;
}

export function emptyKeyspaceCount(stats: KeyspaceStat[]): number {
  let count: number = 0;
  for (let i: number = 0; i < stats.length; i++) {
    if (stats[i].keys <= 0) {
      count += 1;
    }
  }
  return count;
}
