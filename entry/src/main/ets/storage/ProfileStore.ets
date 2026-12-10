import { preferences } from '@kit.ArkData';
import { common } from '@kit.AbilityKit';
import {
  ConnectionProfile, FolderRec, ParsedProfiles, TreeNodeRef, parseProfiles, stringifyProfiles
} from './ConnectionProfile';
import { removeEntryNode } from '../shell/ConnGroup';
import { loadPassword, removePassword, savePassword } from './CredentialStore';
import { Logger } from '../common/logger/Logger';

/**
 * 连接配置的持久化。
 *
 * 全部配置存在单个 preferences 文档里（`profiles.v1`），而不是一条连接一个键：
 * 一条连接需要「列表顺序 + 最近使用 + 凭据引用」三处保持一致，分散存储时
 * 任意一次写入失败都会留下互相矛盾的残留。
 */
const STORE_NAME: string = 'redis_easy_connections';
const KEY_PROFILES: string = 'profiles.v1';
const KEY_LAST: string = 'last.id';
/** 历史上限。超过后淘汰最久未用的，并同步删掉它的密码，避免安全存储无限增长。 */
const MAX_PROFILES: number = 20;

export class ProfileStore {
  /**
   * 全应用共用同一个 preferences 实例。
   *
   * 每次 `getPreferences` 都可能拿到各自独立的内存副本：一个实例把新值写进
   * 磁盘，另一个实例的缓存里还是旧值，读回来就成了「上一次的配置」。
   * 症状是刚保存的改动在界面上不生效，重启应用才看见。
   *
   * 这不只是显示问题：`save`/`remove` 是「读出来改一处再整份写回」，
   * 读到旧副本就会把分组列表和展开状态一起覆盖回旧值。
   */
  private static instance: preferences.Preferences | null = null;

  private static async open(context: common.UIAbilityContext): Promise<preferences.Preferences> {
    if (ProfileStore.instance === null) {
      ProfileStore.instance = await preferences.getPreferences(context, STORE_NAME);
    }
    return ProfileStore.instance;
  }

  /** 读取全部配置。解析失败时返回空列表 + 一条可展示的提示。 */
  static async list(context: common.UIAbilityContext): Promise<ParsedProfiles> {
    try {
      const pref: preferences.Preferences = await ProfileStore.open(context);
      const raw: string = pref.getSync(KEY_PROFILES, '') as string;
      return parseProfiles(raw);
    } catch (err) {
      Logger.warn('连接配置读取失败：' + (err as Error).message, 'data');
      const empty: ParsedProfiles = new ParsedProfiles();
      empty.problem = '连接配置读取失败';
      return empty;
    }
  }

  /**
   * 保存一条配置。
   *
   * 顺序是「先密码、后配置」：反过来的话，配置里已经出现凭据引用而密码还没落盘，
   * 此刻进程被杀就会留下一条永远认证失败、又看不出原因的记录。
   */
  static async save(context: common.UIAbilityContext, profile: ConnectionProfile,
    password: string): Promise<void> {
    if (password.length > 0) {
      profile.credentialRef = profile.id;
      // 用户重新填了密码，「待补全」的标记到这里才算真正解除
      profile.credentialPending = false;
      await savePassword(profile.id, password);
    } else {
      await savePassword(profile.id, '');
      profile.credentialRef = '';
      // 不碰 credentialPending：只改地址/名字时，不能把「还缺密码」悄悄擦掉
    }
    profile.updatedAt = Date.now();

    const pref: preferences.Preferences = await ProfileStore.open(context);
    const raw: string = pref.getSync(KEY_PROFILES, '') as string;
    const parsed: ParsedProfiles = parseProfiles(raw);
    const next: ConnectionProfile[] = [];
    let replaced: boolean = false;
    for (let i: number = 0; i < parsed.profiles.length; i++) {
      const item: ConnectionProfile = parsed.profiles[i];
      if (item.id === profile.id) {
        next.push(profile);
        replaced = true;
      } else {
        next.push(item);
      }
    }
    if (!replaced) {
      next.unshift(profile);
      // 新连接要有自己的节点（挂顶层、排在最前），否则树里没有它，界面上不出现
      const node: TreeNodeRef = new TreeNodeRef();
      node.kind = 'entry';
      node.id = profile.id;
      node.parentId = '';
      parsed.nodes.unshift(node);
    }
    while (next.length > MAX_PROFILES) {
      const dropped: ConnectionProfile | undefined = next.pop();
      if (dropped !== undefined) {
        // 被淘汰的连接节点也要从树里摘掉，否则留下一个渲染不出来的残节点
        parsed.nodes = removeEntryNode(parsed.nodes, dropped.id);
        if (dropped.hasCredential()) {
          await removePassword(dropped.id);
        }
      }
    }
    await pref.put(KEY_PROFILES,
      stringifyProfiles(next, parsed.expandedFolders, parsed.folders, parsed.nodes));
    await pref.put(KEY_LAST, profile.id);
    await pref.flush();
    Logger.info('已保存连接配置 ' + profile.id + '（' + profile.describe() + '，密码=' +
      (profile.hasCredential() ? '安全存储' : '无') + '）', 'data');
  }

  /** 最近一次成功连接的配置；没有则返回 null。 */
  static async last(context: common.UIAbilityContext): Promise<ConnectionProfile | null> {
    const parsed: ParsedProfiles = await ProfileStore.list(context);
    if (parsed.profiles.length === 0) {
      return null;
    }
    try {
      const pref: preferences.Preferences = await ProfileStore.open(context);
      const lastId: string = pref.getSync(KEY_LAST, '') as string;
      for (let i: number = 0; i < parsed.profiles.length; i++) {
        if (parsed.profiles[i].id === lastId) {
          return parsed.profiles[i];
        }
      }
    } catch (err) {
      Logger.warn('读取最近连接标识失败：' + (err as Error).message, 'data');
    }
    // 标识丢了就按更新时间取最新的，总比什么都不恢复好
    let newest: ConnectionProfile = parsed.profiles[0];
    for (let i: number = 1; i < parsed.profiles.length; i++) {
      if (parsed.profiles[i].updatedAt > newest.updatedAt) {
        newest = parsed.profiles[i];
      }
    }
    return newest;
  }

  /**
   * 整表写回：拖动排序/搬移只改树结构与顺序，不碰凭据。
   *
   * 不能复用 save()——save 是「按 id 替换一条」且会把新条目 unshift 到最前，
   * 排序结果会被它冲掉。这里按调用方给的树与顺序原样落盘，并保留展开状态。
   */
  static async saveAll(context: common.UIAbilityContext, profiles: ConnectionProfile[],
    expandedFolders: string[], folders: FolderRec[], nodes: TreeNodeRef[]): Promise<void> {
    try {
      const pref: preferences.Preferences = await ProfileStore.open(context);
      await pref.put(KEY_PROFILES, stringifyProfiles(profiles, expandedFolders, folders, nodes));
      await pref.flush();
    } catch (err) {
      Logger.warn('保存连接顺序失败：' + (err as Error).message, 'data');
    }
  }

  /** 持久化哪些文件夹处于展开状态；缺省空列表表示全部默认折叠。 */
  static async setExpandedFolders(context: common.UIAbilityContext, ids: string[]): Promise<void> {
    try {
      const pref: preferences.Preferences = await ProfileStore.open(context);
      const raw: string = pref.getSync(KEY_PROFILES, '') as string;
      const parsed: ParsedProfiles = parseProfiles(raw);
      await pref.put(KEY_PROFILES,
        stringifyProfiles(parsed.profiles, ids, parsed.folders, parsed.nodes));
      await pref.flush();
    } catch (err) {
      Logger.warn('保存文件夹展开状态失败：' + (err as Error).message, 'data');
    }
  }

  /**
   * 持久化文件夹实体与树结构（新建/重命名/删除/嵌套文件夹）。
   *
   * 文件夹是独立实体：它可以先于连接存在（空文件夹），也可以在连接全部
   * 移走后继续留着，所以它的存在与否不能由连接反推。
   */
  static async setTree(context: common.UIAbilityContext, folders: FolderRec[],
    nodes: TreeNodeRef[]): Promise<void> {
    try {
      const pref: preferences.Preferences = await ProfileStore.open(context);
      const raw: string = pref.getSync(KEY_PROFILES, '') as string;
      const parsed: ParsedProfiles = parseProfiles(raw);
      await pref.put(KEY_PROFILES,
        stringifyProfiles(parsed.profiles, parsed.expandedFolders, folders, nodes));
      await pref.flush();
    } catch (err) {
      Logger.warn('保存文件夹结构失败：' + (err as Error).message, 'data');
    }
  }

  /** 读取某条配置对应的密码。 */
  static async password(profile: ConnectionProfile): Promise<string> {
    return await loadPassword(profile.credentialRef);
  }

  /** 删除配置及其密码，树里对应的节点一并摘掉。 */
  static async remove(context: common.UIAbilityContext, id: string): Promise<void> {
    const pref: preferences.Preferences = await ProfileStore.open(context);
    const raw: string = pref.getSync(KEY_PROFILES, '') as string;
    const parsed: ParsedProfiles = parseProfiles(raw);
    const next: ConnectionProfile[] = [];
    for (let i: number = 0; i < parsed.profiles.length; i++) {
      if (parsed.profiles[i].id !== id) {
        next.push(parsed.profiles[i]);
      }
    }
    await removePassword(id);
    await pref.put(KEY_PROFILES, stringifyProfiles(next,
      parsed.expandedFolders, parsed.folders, removeEntryNode(parsed.nodes, id)));
    await pref.flush();
  }
}

/**
 * 连接的稳定标识。
 *
 * 用「拓扑 + 地址 + 库号」而不是时间戳：用户重复连同一台机器时应该更新那条记录，
 * 而不是每次连接都攒出一条新的历史。含用户名是为了区分同一实例上的不同 ACL 用户——
 * 它们指向不同权限，合并会让人以为权限莫名其妙变了。
 */
export function profileId(topology: string, host: string, port: number, db: number,
  username: string): string {
  const user: string = username.length > 0 ? username : '-';
  return topology + '|' + host + '|' + port.toString() + '|' + db.toString() + '|' + user;
}
