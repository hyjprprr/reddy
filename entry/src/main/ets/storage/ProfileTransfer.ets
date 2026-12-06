import {
  ConnectionProfile, FolderRec, TreeNodeRef, connectionDisplayName, connectionGroupName, newFolderId,
  normalizeAliases
} from './ConnectionProfile';

/**
 * 连接配置的导出与导入。
 *
 * 导出的是一份「可公开」的配置：地址、库号、拓扑、文件夹结构，加上一个
 * 「原来是否有密码」的布尔标记。凭据本身永远不进来——导出文件经常被
 * 顺手贴进聊天窗口，一旦带上密码，任何脱敏规则都救不回来。
 *
 * 导入后的连接一律标记为「待补全凭据」：文件里本来就没有密码，
 * 假装能直接连只会让用户在握手失败时一头雾水。
 */

export const EXPORT_SCHEMA: string = 'reddy.profiles';
/** 当前支持的最高导出格式版本。 */
export const EXPORT_VERSION: number = 1;

class ExportedProfile {
  id: string = '';
  name: string = '';
  host: string = '';
  port: number = 0;
  tls: boolean = false;
  username: string = '';
  db: number = 0;
  topology: string = 'standalone';
  masterName: string = '';
  /** 仅标记「原本有密码」，不含任何凭据内容。 */
  hasCredential: boolean = false;
  /** 本地库别名；缺省空对象，旧导出文件可读。 */
  dbAliases: Record<string, string> = {};
}

class ExportDocument {
  schema: string = EXPORT_SCHEMA;
  schemaVersion: number = EXPORT_VERSION;
  exportedAt: number = 0;
  appVersion: string = '';
  profiles: ExportedProfile[] = [];
  folders: FolderRec[] = [];
  nodes: TreeNodeRef[] = [];
}

class TransferDto {
  schema?: string;
  schemaVersion?: number;
  exportedAt?: number;
  appVersion?: string;
  profiles?: ExportedProfile[];
  folders?: FolderRec[];
  nodes?: TreeNodeRef[];
}

export class ImportResult {
  ok: boolean = false;
  reason: string = '';
  profiles: ConnectionProfile[] = [];
  folders: FolderRec[] = [];
  nodes: TreeNodeRef[] = [];
  /** 被跳过的坏记录条数（缺 host/port 等）。 */
  skipped: number = 0;
}

/** 导出为 JSON 文本。调用方负责落盘或写剪贴板。 */
export function exportProfiles(profiles: ConnectionProfile[], folders: FolderRec[],
  nodes: TreeNodeRef[], appVersion: string, nowMs: number): string {
  const doc: ExportDocument = new ExportDocument();
  doc.exportedAt = nowMs;
  doc.appVersion = appVersion;
  for (let i: number = 0; i < profiles.length; i++) {
    const item: ConnectionProfile = profiles[i];
    if (!item.isValid()) {
      continue;
    }
    const dto: ExportedProfile = new ExportedProfile();
    dto.id = item.id;
    dto.name = item.name;
    dto.host = item.host;
    dto.port = item.port;
    dto.tls = item.tls;
    dto.username = item.username;
    dto.db = item.db;
    dto.topology = item.topology;
    dto.masterName = item.masterName;
    // 「有这个连接当时要不要密码」是复现问题必需的信息，密码本身不是
    dto.hasCredential = item.hasCredential() || item.credentialPending;
    dto.dbAliases = item.dbAliases;
    doc.profiles.push(dto);
  }
  doc.folders = folders;
  doc.nodes = nodes;
  return JSON.stringify(doc);
}

function textOf(value: string | undefined): string {
  return value === undefined || value === null ? '' : value;
}

function intOf(value: number | undefined, fallback: number): number {
  if (value === undefined || value === null || !Number.isFinite(value)) {
    return fallback;
  }
  return Math.floor(value);
}

function toProfile(dto: ExportedProfile): ConnectionProfile | null {
  const profile: ConnectionProfile = new ConnectionProfile();
  profile.id = textOf(dto.id);
  profile.host = textOf(dto.host);
  profile.port = intOf(dto.port, 0);
  profile.name = connectionDisplayName(textOf(dto.name), profile.host, profile.port);
  profile.group = '';
  profile.tls = dto.tls === true;
  profile.username = textOf(dto.username);
  profile.db = intOf(dto.db, 0);
  profile.topology = textOf(dto.topology);
  if (profile.topology !== 'standalone' && profile.topology !== 'sentinel' &&
    profile.topology !== 'cluster') {
    profile.topology = 'standalone';
  }
  profile.masterName = textOf(dto.masterName);
  // 文件里没有密码，也不该有；这里只把「原来有密码」转成待补全标记
  profile.credentialRef = '';
  profile.credentialPending = dto.hasCredential === true;
  profile.dbAliases = normalizeAliases(dto.dbAliases);
  profile.updatedAt = Date.now();
  if (profile.id.length === 0) {
    profile.id = profile.topology + '|' + profile.host + '|' + profile.port.toString() +
      '|' + profile.db.toString() + '|' + (profile.username.length > 0 ? profile.username : '-');
  }
  return profile.isValid() ? profile : null;
}

/**
 * 解析导入文本。
 *
 * 版本高于当前支持值时整体拒绝：新版可能带着旧版不认识的字段语义，
 * 挑着读会把一份配置读成另一份配置，比直接说「请升级应用」危险得多。
 */
export function importProfiles(raw: string): ImportResult {
  const result: ImportResult = new ImportResult();
  const trimmed: string = raw.trim();
  if (trimmed.length === 0) {
    result.reason = '导入内容为空';
    return result;
  }
  let parsed: Object;
  try {
    parsed = JSON.parse(trimmed) as Object;
  } catch (err) {
    result.reason = '不是合法的 JSON，请确认复制的是完整的导出文件';
    return result;
  }
  const doc: TransferDto = parsed as TransferDto;
  if (textOf(doc.schema) !== EXPORT_SCHEMA) {
    result.reason = '文件不是 Reddy 连接配置（缺少 schema 标记）';
    return result;
  }
  const version: number = intOf(doc.schemaVersion, 0);
  if (version <= 0) {
    result.reason = '导出文件缺少格式版本，无法安全导入';
    return result;
  }
  if (version > EXPORT_VERSION) {
    result.reason = '该文件使用格式 v' + version.toString() + '，当前应用最高支持 v' +
      EXPORT_VERSION.toString() + '，请升级应用后再导入';
    return result;
  }
  const list: ExportedProfile[] = Array.isArray(doc.profiles) ? doc.profiles : [];
  for (let i: number = 0; i < list.length; i++) {
    const profile: ConnectionProfile | null = toProfile(list[i]);
    if (profile === null) {
      result.skipped += 1;
      continue;
    }
    result.profiles.push(profile);
  }

  // —— 文件夹与树：只接受引用得到的条目，其余一律重建 ——
  const folderIds: string[] = [];
  const rawFolders: FolderRec[] = Array.isArray(doc.folders) ? doc.folders : [];
  for (let i: number = 0; i < rawFolders.length; i++) {
    const name: string = connectionGroupName(textOf(rawFolders[i].name));
    if (name.length === 0) {
      continue;
    }
    const rec: FolderRec = new FolderRec();
    rec.id = textOf(rawFolders[i].id);
    if (rec.id.length === 0 || folderIds.indexOf(rec.id) >= 0) {
      rec.id = newFolderId();
    }
    rec.name = name;
    result.folders.push(rec);
    folderIds.push(rec.id);
  }

  const profileIds: string[] = [];
  for (let i: number = 0; i < result.profiles.length; i++) {
    profileIds.push(result.profiles[i].id);
  }
  const rawNodes: TreeNodeRef[] = Array.isArray(doc.nodes) ? doc.nodes : [];
  const seen: string[] = [];
  for (let i: number = 0; i < rawNodes.length; i++) {
    const kind: string = rawNodes[i].kind === 'folder' ? 'folder' : 'entry';
    const id: string = textOf(rawNodes[i].id);
    const parentId: string = textOf(rawNodes[i].parentId);
    if (id.length === 0 || seen.indexOf(id) >= 0) {
      continue;
    }
    if (kind === 'folder' ? folderIds.indexOf(id) < 0 : profileIds.indexOf(id) < 0) {
      continue;
    }
    if (parentId.length > 0 && folderIds.indexOf(parentId) < 0) {
      continue;
    }
    const node: TreeNodeRef = new TreeNodeRef();
    node.kind = kind;
    node.id = id;
    node.parentId = parentId;
    result.nodes.push(node);
    seen.push(id);
  }
  // 有连接却没出现在节点表里：这些连接会从树上消失，补成顶层节点
  for (let i: number = 0; i < profileIds.length; i++) {
    if (seen.indexOf(profileIds[i]) >= 0) {
      continue;
    }
    const node: TreeNodeRef = new TreeNodeRef();
    node.kind = 'entry';
    node.id = profileIds[i];
    node.parentId = '';
    result.nodes.push(node);
    seen.push(profileIds[i]);
  }

  result.ok = true;
  return result;
}

/** 导出条数摘要，供界面提示使用。 */
export function exportSummary(profileCount: number, folderCount: number): string {
  return profileCount.toString() + ' 条连接 / ' + folderCount.toString() + ' 个文件夹';
}
