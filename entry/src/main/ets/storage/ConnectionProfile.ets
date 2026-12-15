import { ConnectionOptions, normalizePem } from '../service/connection/ConnectionOptions';

/**
 * 一条可持久化的连接配置。
 *
 * 这里刻意**不含密码字段**：密码只在 `CredentialStore` 里，配置只保留一个引用标识。
 * 一旦让密码在这类「会被序列化、会被打印、会被复制进问题反馈」的对象上出现一次，
 * 后面每个 `JSON.stringify(profile)` 都是一次泄漏。
 */
export class ConnectionProfile {
  /** 稳定标识，同时作为安全存储里的凭据别名。 */
  id: string = '';
  /** 列表里显示的别名；留空时回退到 host:port。 */
  name: string = '';
  /** 用户自定义分组；留空时归入「未分组」。 */
  group: string = '';
  host: string = '';
  port: number = 6379;
  tls: boolean = false;
  /** 自定义 CA（PEM）；空串表示 TLS 使用系统 CA。 */
  caPem: string = '';
  username: string = '';
  db: number = 0;
  topology: string = 'standalone';
  masterName: string = '';
  /** 指向 `CredentialStore` 中的密码条目；空串表示该连接没有密码。 */
  credentialRef: string = '';
  /**
   * 凭据待补全：导入的配置只带「原来有没有密码」的标记，不带密码本身。
   * 这个标记把「导入时就知道要补」与「原本就没有密码」区分开——
   * 少了它，用户会以为能直接连，直到握手失败才发现。
   * 用户重新填写密码并保存后清空。
   */
  credentialPending: boolean = false;
  /**
   * 本地库别名：`dbN → 名称`。只影响展示与切换入口，不参与发往服务端的命令，
   * 也不进入连接稳定标识；缺省为空映射，旧配置读回自动兼容。
   */
  dbAliases: Record<string, string> = {};
  updatedAt: number = 0;

  static fromOptions(options: ConnectionOptions, id: string): ConnectionProfile {
    const profile: ConnectionProfile = new ConnectionProfile();
    profile.id = id;
    profile.name = connectionDisplayName('', options.host, options.port);
    profile.group = '';
    profile.host = options.host;
    profile.port = options.port;
    profile.tls = options.tls;
    profile.caPem = options.caPem;
    profile.username = options.username;
    profile.db = options.db;
    profile.topology = options.topology;
    profile.masterName = options.masterName;
    profile.updatedAt = Date.now();
    return profile;
  }

  /**
   * 把配置写回连接参数。
   *
   * 不碰 password：调用方拿到配置后必须显式去安全存储取密码，
   * 这样「有没有密码」就是一次明确的选择，而不是靠字段是否为空来猜。
   */
  applyTo(options: ConnectionOptions): void {
    options.host = this.host;
    options.port = this.port;
    options.tls = this.tls;
    options.caPem = normalizePem(this.caPem);
    options.username = this.username;
    options.db = this.db;
    options.topology = this.topology;
    options.masterName = this.masterName;
  }

  hasCredential(): boolean {
    return this.credentialRef.length > 0;
  }

  /** 能不能直接连：待补全凭据的连接在补全前不发握手。 */
  readyToConnect(): boolean {
    return !this.credentialPending;
  }

  /** 供界面展示的摘要，不含任何凭据。 */
  describe(): string {
    if (this.topology === 'sentinel') {
      return this.host + ':' + this.port.toString() + '/' + this.masterName;
    }
    const scheme: string = this.tls ? 'rediss' : 'redis';
    return scheme + '://' + this.host + ':' + this.port.toString() + '/' + this.db.toString();
  }

  isValid(): boolean {
    return this.id.length > 0 && this.host.length > 0 && this.port > 0 && this.port <= 65535;
  }
}

/** 序列化用的扁平结构。字段全部可选，因为磁盘上的旧数据可能缺键。 */
interface ProfileDto {
  id?: string;
  name?: string;
  group?: string;
  host?: string;
  port?: number;
  tls?: boolean;
  caPem?: string;
  username?: string;
  db?: number;
  topology?: string;
  masterName?: string;
  credentialRef?: string;
  credentialPending?: boolean;
  dbAliases?: Record<string, string>;
  updatedAt?: number;
}

/**
 * 文件夹记录：稳定 id + 显示名。
 *
 * 嵌套以后名字不再唯一（两个父文件夹下可以各有一个「测试」），
 * 所以连接与子文件夹的归属一律记 id，名字只是展示层数据。
 */
export class FolderRec {
  id: string = '';
  name: string = '';
}

/**
 * 树节点引用：谁（kind+id）挂在谁（parentId）下面。
 *
 * 层级与顺序由这份「节点全序表」统一表达：数组里的相对顺序就是同父
 * 兄弟的展示顺序，文件夹和连接可以自由穿插。不往每条记录里写 order
 * 字段——整数 order 在搬移时要给一堆节点重新编号还容易撞号，
 * 数组相对顺序只需 splice 一次。
 */
export class TreeNodeRef {
  kind: string = 'entry';
  id: string = '';
  parentId: string = '';
}

/** 文件夹 id 生成：时间戳 + 递增序号，同毫秒内也不重号。 */
let folderSeq: number = 0;

export function newFolderId(): string {
  folderSeq += 1;
  return 'f' + Date.now().toString(36) + '_' + folderSeq.toString(36);
}

export class ProfileDocument {
  schemaVersion: number = 2;
  profiles: ConnectionProfile[] = [];
  /** 处于展开状态的文件夹 id；不在列表里的文件夹默认折叠。 */
  expandedFolders: string[] = [];
  /** 文件夹实体（id + 名字）。层级与顺序在 nodes 上。 */
  folders: FolderRec[] = [];
  /** 节点全序表：文件夹与连接的父指针 + 全局顺序。 */
  nodes: TreeNodeRef[] = [];
}

/**
 * 旧版（schemaVersion 1）文档的形状，只为迁移时读取，新写入不再包含。
 * v1 的展开状态按分组名记录（`expandedGroups`），迁移时映射成文件夹 id。
 */
interface LegacyDocument {
  expandedGroups?: string[];
}

const TOPOLOGIES: string[] = ['standalone', 'sentinel', 'cluster'];
/**
 * 旧配置里可能写死的「未分组」字面量：展示层把它与空分组同等对待
 * （都平铺在顶层，不出现文件夹）。新写入的配置统一存空串。
 */
export const UNGROUPED: string = '未分组';
const MAX_NAME: number = 80;
const MAX_GROUP: number = 40;

/** 显示名默认用地址，用户改名后不会被 host/port 覆盖。 */
export function connectionDisplayName(name: string, host: string, port: number): string {
  const trimmed: string = name.trim();
  if (trimmed.length > 0) {
    return trimmed.length > MAX_NAME ? trimmed.substring(0, MAX_NAME) : trimmed;
  }
  return host + ':' + port.toString();
}

/**
 * 分组名统一在这里夹紧。空分组存空串而不是「未分组」字面量：
 * 顶层的连接不该在配置里留下一个假分组名。
 */
export function connectionGroupName(group: string): string {
  const trimmed: string = group.trim();
  if (trimmed.length === 0) {
    return '';
  }
  return trimmed.length > MAX_GROUP ? trimmed.substring(0, MAX_GROUP) : trimmed;
}

/**
 * 分组列表的规范化：去空白、去重、夹紧长度，并丢掉「未分组」字面量。
 *
 * 去重保留首次出现的顺序：用户先建的文件夹排在前面，这个顺序会被持久化。
 */
export function normalizeFolders(folders: string[]): string[] {
  const out: string[] = [];
  for (let i: number = 0; i < folders.length; i++) {
    const name: string = connectionGroupName(folders[i]);
    if (name.length === 0 || name === UNGROUPED) {
      continue;
    }
    if (out.indexOf(name) < 0) {
      out.push(name);
    }
  }
  return out;
}

function text(value: string | undefined): string {
  return value === undefined || value === null ? '' : value;
}

function int(value: number | undefined, fallback: number): number {
  if (value === undefined || value === null || !Number.isFinite(value)) {
    return fallback;
  }
  return Math.floor(value);
}

const MAX_DB_ALIAS: number = 24;

/**
 * 库别名清洗：只保留 `dbN` 形式的键与非空字符串值，去空白并夹长度。
 * 与 DbSwitch 的 normalizeDbAliases 保持一致；放在 storage 层是为了避免
 * 持久化模型反向依赖连接层。旧配置没有这个字段时返回空映射。
 */
export function normalizeAliases(raw: Object | undefined | null): Record<string, string> {
  const out: Record<string, string> = {};
  if (raw === undefined || raw === null) {
    return out;
  }
  const source = raw as Record<string, string>;
  const keys: string[] = Object.keys(source);
  for (let i: number = 0; i < keys.length; i++) {
    const key: string = keys[i];
    if (key.substring(0, 2) !== 'db' || key.length < 3) {
      continue;
    }
    const digits: string = key.substring(2);
    let valid: boolean = true;
    for (let n: number = 0; n < digits.length; n++) {
      const code: number = digits.charCodeAt(n);
      if (code < 0x30 || code > 0x39) {
        valid = false;
        break;
      }
    }
    if (!valid || (digits.length > 1 && digits.charAt(0) === '0')) {
      continue;
    }
    const value: string = typeof source[key] === 'string' ? source[key].trim() : '';
    if (value.length === 0) {
      continue;
    }
    out[key] = value.length > MAX_DB_ALIAS ? value.substring(0, MAX_DB_ALIAS) : value;
  }
  return out;
}

function toProfile(dto: ProfileDto): ConnectionProfile | null {
  const profile: ConnectionProfile = new ConnectionProfile();
  profile.id = text(dto.id);
  profile.host = text(dto.host);
  profile.port = int(dto.port, 0);
  // 老版本配置没有 name/group：用地址补出名称，分组留空表示顶层平铺，
  // 旧配置里写死的「未分组」字面量也按顶层处理
  profile.name = connectionDisplayName(text(dto.name), profile.host, profile.port);
  profile.group = connectionGroupName(text(dto.group));
  profile.tls = dto.tls === true;
  profile.caPem = text(dto.caPem);
  profile.username = text(dto.username);
  profile.db = int(dto.db, 0);
  profile.topology = text(dto.topology);
  if (TOPOLOGIES.indexOf(profile.topology) < 0) {
    profile.topology = 'standalone';
  }
  profile.masterName = text(dto.masterName);
  profile.credentialRef = text(dto.credentialRef);
  profile.credentialPending = dto.credentialPending === true && profile.credentialRef.length === 0;
  profile.dbAliases = normalizeAliases(dto.dbAliases);
  profile.updatedAt = int(dto.updatedAt, 0);
  // 单条坏记录只跳过自己：一条手改坏的配置不能让整份历史消失
  return profile.isValid() ? profile : null;
}

/**
 * 解析持久化的配置文档。
 *
 * 任何异常都退化成空列表：启动阶段为了读几条历史连接而崩掉整个应用，
 * 是比「看不到上次连接」严重得多的错误。返回值同时给出一条提示，
 * 让界面能说明「为什么没有恢复」，而不是装作从没存过。
 */
/** 解析文件夹实体：v2 存对象（id+名字），v1 存纯名字字符串。 */
function parseFolderRecs(raw: Object[]): FolderRec[] {
  const recs: FolderRec[] = [];
  const ids: string[] = [];
  const names: string[] = [];
  for (let i: number = 0; i < raw.length; i++) {
    let id: string = '';
    let name: string = '';
    const item: Object = raw[i];
    if (typeof item === 'string') {
      // v1：数组里直接是名字，id 在这里补发
      name = connectionGroupName(item as string);
      id = newFolderId();
    } else {
      const rec = item as FolderRec;
      id = text(rec.id);
      name = connectionGroupName(text(rec.name));
    }
    if (name.length === 0 || name === UNGROUPED) {
      continue;
    }
    if (id.length === 0 || ids.indexOf(id) >= 0 || names.indexOf(name) >= 0) {
      // id 缺失或撞号都不致命：名字才是去重依据，补一个新 id 即可
      if (names.indexOf(name) >= 0) {
        continue;
      }
      id = newFolderId();
    }
    const rec: FolderRec = new FolderRec();
    rec.id = id;
    rec.name = name;
    recs.push(rec);
    ids.push(id);
    names.push(name);
  }
  return recs;
}

/**
 * 解析持久化的配置文档。
 *
 * 任何异常都退化成空列表：启动阶段为了读几条历史连接而崩掉整个应用，
 * 是比「看不到上次连接」严重得多的错误。返回值同时给出一条提示，
 * 让界面能说明「为什么没有恢复」，而不是装作从没存过。
 *
 * 旧版本（schemaVersion 1）的「文件夹名字列表 + 连接上的 group 字段」
 * 在这里迁移成树：文件夹补发 id，节点全序表按旧版的展示顺序
 * （顶层连接 → 每个文件夹及其连接）生成。
 */
function nodesContainEntry(nodes: TreeNodeRef[]): boolean {
  for (let i: number = 0; i < nodes.length; i++) {
    if (nodes[i].kind === 'entry') {
      return true;
    }
  }
  return false;
}
export class ParsedProfiles {
  profiles: ConnectionProfile[] = [];
  /** 从磁盘读回的展开状态（文件夹 id）；缺省表示所有文件夹都折叠。 */
  expandedFolders: string[] = [];
  /** 从磁盘读回的文件夹实体；空分组也会保留。 */
  folders: FolderRec[] = [];
  /** 从磁盘读回的节点全序表；旧数据在这里完成迁移。 */
  nodes: TreeNodeRef[] = [];
  problem: string = '';
}

export function parseProfiles(raw: string): ParsedProfiles {
  const result: ParsedProfiles = new ParsedProfiles();
  if (raw.length === 0) {
    return result;
  }
  let parsed: Object;
  try {
    parsed = JSON.parse(raw) as Object;
  } catch (err) {
    result.problem = '已保存的连接配置无法解析，已忽略';
    return result;
  }
  const doc: ProfileDocument = parsed as ProfileDocument;
  const list: ConnectionProfile[] = doc.profiles === undefined ? [] : doc.profiles;
  for (let i: number = 0; i < list.length; i++) {
    const profile: ConnectionProfile | null = toProfile(list[i] as ProfileDto);
    if (profile !== null) {
      result.profiles.push(profile);
    } else {
      result.problem = '部分连接配置不完整，已跳过';
    }
  }

  // —— 文件夹实体：v2 对象数组 / v1 字符串数组 ——
  const rawFolders: Object[] = Array.isArray(doc.folders) ? doc.folders as Object[] : [];
  result.folders = parseFolderRecs(rawFolders);
  // 旧配置里连接 group 引用的名字也要有实体：folders 列表漏记的名字在这里补建
  // nameToId 是「名字 → id」（v1 迁移展开状态用）；folderIds 是合法文件夹 id 集合
  // （节点表校验用），两个方向都要，别混用——节点表里记的全是 id
  const nameToId: Map<string, string> = new Map<string, string>();
  const folderIds: string[] = [];
  for (let i: number = 0; i < result.folders.length; i++) {
    nameToId.set(result.folders[i].name, result.folders[i].id);
    folderIds.push(result.folders[i].id);
  }
  for (let i: number = 0; i < result.profiles.length; i++) {
    const legacy: string = connectionGroupName(result.profiles[i].group);
    if (legacy.length > 0 && legacy !== UNGROUPED && !nameToId.has(legacy)) {
      const rec: FolderRec = new FolderRec();
      rec.id = newFolderId();
      rec.name = legacy;
      result.folders.push(rec);
      nameToId.set(legacy, rec.id);
      folderIds.push(rec.id);
    }
  }

  // —— 节点全序表 ——
  const nodes: TreeNodeRef[] = [];
  const nodeIds: string[] = [];
  const rawNodes: Object[] = Array.isArray(doc.nodes) ? doc.nodes as Object[] : [];
  for (let i: number = 0; i < rawNodes.length; i++) {
    const dto = rawNodes[i] as TreeNodeRef;
    const kind: string = dto.kind === 'folder' ? 'folder' : 'entry';
    const id: string = text(dto.id);
    const parentId: string = text(dto.parentId);
    if (id.length === 0 || nodeIds.indexOf(id) >= 0) {
      continue;
    }
    if (kind === 'folder' && folderIds.indexOf(id) < 0) {
      continue; // 文件夹节点必须有实体
    }
    if (parentId.length > 0 && folderIds.indexOf(parentId) < 0) {
      continue; // 父文件夹不存在：挂回顶层会打乱顺序，这里直接丢弃坏行
    }
    const node: TreeNodeRef = new TreeNodeRef();
    node.kind = kind;
    node.id = id;
    node.parentId = parentId;
    nodes.push(node);
    nodeIds.push(id);
  }
  const hasEntryNode: boolean = nodesContainEntry(nodes);
  if (rawNodes.length === 0 || (!hasEntryNode && result.profiles.length > 0)) {
    // v1 迁移（或 v2 数据缺了连接节点）：按旧版展示顺序重建——
    // 顶层连接在前，随后每个文件夹依次带上自己的连接
    nodes.length = 0;
    nodeIds.length = 0;
    for (let i: number = 0; i < result.profiles.length; i++) {
      const legacy: string = connectionGroupName(result.profiles[i].group);
      if (legacy.length > 0 && legacy !== UNGROUPED) {
        continue;
      }
      const node: TreeNodeRef = new TreeNodeRef();
      node.kind = 'entry';
      node.id = result.profiles[i].id;
      node.parentId = '';
      nodes.push(node);
      nodeIds.push(node.id);
    }
    for (let i: number = 0; i < result.folders.length; i++) {
      const folder: FolderRec = result.folders[i];
      const folderNode: TreeNodeRef = new TreeNodeRef();
      folderNode.kind = 'folder';
      folderNode.id = folder.id;
      folderNode.parentId = '';
      nodes.push(folderNode);
      nodeIds.push(folder.id);
      for (let n: number = 0; n < result.profiles.length; n++) {
        const legacy: string = connectionGroupName(result.profiles[n].group);
        if (legacy !== folder.name) {
          continue;
        }
        const node: TreeNodeRef = new TreeNodeRef();
        node.kind = 'entry';
        node.id = result.profiles[n].id;
        node.parentId = folder.id;
        nodes.push(node);
        nodeIds.push(node.id);
      }
    }
  }
  result.nodes = nodes;

  // —— 展开状态：v2 记文件夹 id；v1 记分组名，映射成 id ——
  const rawExpanded: string[] = Array.isArray(doc.expandedFolders)
    ? doc.expandedFolders : [];
  if (rawExpanded.length > 0) {
    for (let i: number = 0; i < rawExpanded.length; i++) {
      const id: string = rawExpanded[i];
      if (id.length > 0 && nodeIds.indexOf(id) >= 0 && result.expandedFolders.indexOf(id) < 0) {
        result.expandedFolders.push(id);
      }
    }
  } else {
    // v1 的展开状态按分组名记，映射成 id；旧字段不在新文档类型里，走专用形状读
    const legacy = parsed as LegacyDocument;
    const legacyExpanded: string[] = Array.isArray(legacy.expandedGroups) ? legacy.expandedGroups : [];
    for (let i: number = 0; i < legacyExpanded.length; i++) {
      const id: string | undefined = nameToId.get(legacyExpanded[i]);
      if (id !== undefined && result.expandedFolders.indexOf(id) < 0) {
        result.expandedFolders.push(id);
      }
    }
  }

  // group 字段的信息已经全部转进树里，运行时不再读它；
  // 清空防止「字段里还留着旧分组名」造成两份真相
  for (let i: number = 0; i < result.profiles.length; i++) {
    result.profiles[i].group = '';
  }
  return result;
}

export function stringifyProfiles(profiles: ConnectionProfile[],
  expandedFolders: string[] = [], folders: FolderRec[] = [],
  nodes: TreeNodeRef[] = []): string {
  const doc: ProfileDocument = new ProfileDocument();
  doc.profiles = profiles;
  doc.expandedFolders = expandedFolders;
  doc.folders = folders;
  doc.nodes = nodes;
  return JSON.stringify(doc);
}
