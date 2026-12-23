import {
  ConnectionProfile, FolderRec, TreeNodeRef, nodeFromRaw, profileFromRaw
} from './ConnectionProfile';
import {
  CangjieProfileImportRaw, cjProfileExportValue, cjProfileImportValue, cjProfileSummaryValue
} from '../cj/CangjieBridge';

/**
 * 连接配置的导出与导入。
 *
 * 导出的是一份「可公开」的配置：地址、库号、拓扑、文件夹结构，加上一个
 * 「原来是否有密码」的布尔标记。凭据本身永远不进来——导出文件经常被
 * 顺手贴进聊天窗口，一旦带上密码，任何脱敏规则都救不回来。
 *
 * 导入后的连接一律标记为「待补全凭据」：文件里本来就没有密码，
 * 假装能直接连只会让用户在握手失败时一头雾水。
 *
 * 过滤、版本拒绝与坏行跳过规则在仓颉引擎的 `profile_transfer.cj` 中实现；
 * 这里只构建导出输入 DTO 并把结果映射回界面对象。
 */

export const EXPORT_SCHEMA: string = 'reddy.profiles';
/** 当前支持的最高导出格式版本。 */
export const EXPORT_VERSION: number = 1;

/** 导出输入：与配置文档同形，交由引擎完成过滤与脱敏序列化。 */
class ExportInput {
  profiles: ConnectionProfile[] = [];
  folders: FolderRec[] = [];
  nodes: TreeNodeRef[] = [];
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
  const input: ExportInput = new ExportInput();
  input.profiles = profiles;
  input.folders = folders;
  input.nodes = nodes;
  return cjProfileExportValue(JSON.stringify(input), appVersion, nowMs);
}

/**
 * 解析导入文本。
 *
 * 版本高于当前支持值时整体拒绝：新版可能带着旧版不认识的字段语义，
 * 挑着读会把一份配置读成另一份配置，比直接说「请升级应用」危险得多。
 */
export function importProfiles(raw: string): ImportResult {
  const result: ImportResult = new ImportResult();
  const parsed: CangjieProfileImportRaw = cjProfileImportValue(raw, Date.now());
  result.ok = parsed.ok;
  result.reason = parsed.reason;
  result.skipped = parsed.skipped;
  for (let i: number = 0; i < parsed.profiles.length; i++) {
    result.profiles.push(profileFromRaw(parsed.profiles[i]));
  }
  for (let i: number = 0; i < parsed.folders.length; i++) {
    const rec: FolderRec = new FolderRec();
    rec.id = parsed.folders[i].id;
    rec.name = parsed.folders[i].name;
    result.folders.push(rec);
  }
  for (let i: number = 0; i < parsed.nodes.length; i++) {
    result.nodes.push(nodeFromRaw(parsed.nodes[i]));
  }
  return result;
}

/** 导出条数摘要，供界面提示使用。 */
export function exportSummary(profileCount: number, folderCount: number): string {
  return cjProfileSummaryValue(profileCount, folderCount);
}
