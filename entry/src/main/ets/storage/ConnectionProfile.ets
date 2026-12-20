import { ConnectionOptions, normalizePem } from '../service/session/ConnectionOptions';
import {
  CangjieProfileNodeRaw, CangjieProfileParseRaw, CangjieProfileRaw,
  cjProfileDisplayNameValue, cjProfileGroupNameValue, cjProfileNewFolderIdValue,
  cjProfileNormalizeAliasesValue, cjProfileNormalizeFoldersValue, cjProfileParseValue
} from '../cj/CangjieBridge';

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

export function newFolderId(): string {
  return cjProfileNewFolderIdValue();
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
 * 旧配置里可能写死的「未分组」字面量：展示层把它与空分组同等对待
 * （都平铺在顶层，不出现文件夹）。新写入的配置统一存空串。
 */
export const UNGROUPED: string = '未分组';

/** 显示名默认用地址，用户改名后不会被 host/port 覆盖。 */
export function connectionDisplayName(name: string, host: string, port: number): string {
  return cjProfileDisplayNameValue(name, host, port);
}

/** 分组名统一在这里夹紧。空分组存空串而不是「未分组」字面量。 */
export function connectionGroupName(group: string): string {
  return cjProfileGroupNameValue(group);
}

/** 分组列表的规范化：去空白、去重、夹紧长度，并丢掉「未分组」字面量。 */
export function normalizeFolders(folders: string[]): string[] {
  return cjProfileNormalizeFoldersValue(folders);
}

/**
 * 库别名清洗：只保留 `dbN` 形式的键与非空字符串值，去空白并夹长度。
 */
export function normalizeAliases(raw: Object | undefined | null): Record<string, string> {
  if (raw === undefined || raw === null) {
    return {};
  }
  const source = raw as Record<string, string>;
  const keys: string[] = Object.keys(source);
  const values: string[] = [];
  for (let i: number = 0; i < keys.length; i++) {
    const value = source[keys[i]];
    values.push(typeof value === 'string' ? value : '');
  }
  return JSON.parse(cjProfileNormalizeAliasesValue(keys, values)) as Record<string, string>;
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

export function profileFromRaw(raw: CangjieProfileRaw): ConnectionProfile {
  const profile: ConnectionProfile = new ConnectionProfile();
  profile.id = raw.id;
  profile.name = raw.name;
  profile.group = raw.group;
  profile.host = raw.host;
  profile.port = raw.port;
  profile.tls = raw.tls;
  profile.caPem = raw.caPem;
  profile.username = raw.username;
  profile.db = raw.db;
  profile.topology = raw.topology;
  profile.masterName = raw.masterName;
  profile.credentialRef = raw.credentialRef;
  profile.credentialPending = raw.credentialPending;
  profile.dbAliases = raw.dbAliases === undefined ? {} : raw.dbAliases;
  profile.updatedAt = raw.updatedAt;
  return profile;
}

export function nodeFromRaw(raw: CangjieProfileNodeRaw): TreeNodeRef {
  const node: TreeNodeRef = new TreeNodeRef();
  node.kind = raw.kind;
  node.id = raw.id;
  node.parentId = raw.parentId;
  return node;
}

/**
 * 解析持久化的配置文档。
 *
 * 任何异常都退化成空列表：启动阶段为了读几条历史连接而崩掉整个应用，
 * 是比「看不到上次连接」严重得多的错误。解析、迁移与坏行过滤规则在
 * 仓颉引擎的 `profile_model.cj` 中实现。
 */
export function parseProfiles(raw: string): ParsedProfiles {
  const result: ParsedProfiles = new ParsedProfiles();
  const parsed: CangjieProfileParseRaw = cjProfileParseValue(raw);
  for (let i: number = 0; i < parsed.profiles.length; i++) {
    result.profiles.push(profileFromRaw(parsed.profiles[i]));
  }
  result.expandedFolders = parsed.expandedFolders;
  for (let i: number = 0; i < parsed.folders.length; i++) {
    const rec: FolderRec = new FolderRec();
    rec.id = parsed.folders[i].id;
    rec.name = parsed.folders[i].name;
    result.folders.push(rec);
  }
  for (let i: number = 0; i < parsed.nodes.length; i++) {
    result.nodes.push(nodeFromRaw(parsed.nodes[i]));
  }
  result.problem = parsed.problem;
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
