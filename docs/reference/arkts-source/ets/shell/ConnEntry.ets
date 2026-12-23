import type { ConnectionProfile } from '../storage/ConnectionProfile';

/**
 * 连接列表里的一行：配置 + 本次会话的运行状态。
 *
 * 状态不落盘：上次连上了不代表这次也能连上，把 `ok` 存下来只会在启动后
 * 显示一个「已连接」的假状态。
 */
export const CS_IDLE: string = 'idle';
export const CS_CONNECTING: string = 'connecting';
export const CS_OK: string = 'ok';
export const CS_FAILED: string = 'failed';
/** 握手成功过、但现在连不上、正在按退避重连——与「已连接」不是一回事。 */
export const CS_RECONNECTING: string = 'reconnecting';

/** 连接悬浮卡片里的一行，label/value 分开是为了让各列右端对齐。 */
export class ConnTipRow {
  label: string = '';
  value: string = '';

  constructor(label: string, value: string) {
    this.label = label;
    this.value = value;
  }
}

/** 还没连过、或 INFO 不可用时，按用户配置里的拓扑给出模式兜底。 */
export function topologyModeLabel(topology: string): string {
  if (topology === 'sentinel') {
    return 'Sentinel';
  }
  if (topology === 'cluster') {
    return 'Cluster';
  }
  if (topology === 'standalone') {
    return '单机';
  }
  return '—';
}

export class ConnEntry {
  profile: ConnectionProfile;
  status: string = CS_IDLE;
  /** 失败原因或握手摘要，只在 failed/ok 时有内容。 */
  detail: string = '';
  /**
   * 悬浮卡片的实时信息缓存。只在会话握手成功 / INFO 成功后写；
   * 不落盘，连接断开或重新连接时清零，避免把上次连上时的服务版本当成当前事实。
   */
  serverVersion: string = '';
  serverRole: string = '';
  serverMode: string = '';

  constructor(profile: ConnectionProfile) {
    this.profile = profile;
  }

  /** 列表与悬浮卡片共用的显示名，空别名回退到 host:port。 */
  displayName(): string {
    const value: string = this.profile.name.trim();
    if (value.length > 0) {
      return value;
    }
    return this.profile.host + ':' + this.profile.port.toString();
  }

  /** 连接身份变化或重新连接时清掉实时信息，不拿旧快照冒充新服务。 */
  clearServerInfo(): void {
    this.serverVersion = '';
    this.serverRole = '';
    this.serverMode = '';
  }

  /**
   * 合并握手 / INFO 得到的服务信息。返回 true 表示显示内容真的变了，
   * 调用方据此刷新列表；INFO 没给版本时保留握手阶段拿到的版本。
   */
  applyServerInfo(version: string, role: string, mode: string): boolean {
    const nextVersion: string = version.trim().length > 0 ? version.trim() : this.serverVersion;
    const nextRole: string = role.trim();
    const nextMode: string = mode.trim();
    if (nextVersion === this.serverVersion && nextRole === this.serverRole &&
      nextMode === this.serverMode) {
      return false;
    }
    this.serverVersion = nextVersion;
    this.serverRole = nextRole;
    this.serverMode = nextMode;
    return true;
  }

  /** 角色是更贴近运行态的事实；没有 INFO 时退到拓扑模式。 */
  roleModeHint(): string {
    if (this.serverRole.length > 0 && this.serverMode.length > 0) {
      return this.serverRole + ' · ' + this.serverMode;
    }
    if (this.serverRole.length > 0) {
      return this.serverRole;
    }
    if (this.serverMode.length > 0) {
      return this.serverMode;
    }
    return topologyModeLabel(this.profile.topology);
  }

  versionHint(): string {
    return this.serverVersion.length > 0 ? this.serverVersion : '—';
  }

  /** URL 已含主机与端口，悬浮卡片不再重复列这两项。 */
  tooltipRows(): ConnTipRow[] {
    return [
      new ConnTipRow('名称', this.displayName()),
      new ConnTipRow('URL', this.profile.describe()),
      new ConnTipRow('角色/模式', this.roleModeHint()),
      new ConnTipRow('服务端版本', this.versionHint())
    ];
  }

  tooltipKey(): string {
    return this.serverVersion + '|' + this.serverRole + '|' + this.serverMode;
  }

  isOk(): boolean {
    return this.status === CS_OK;
  }

  isFailed(): boolean {
    return this.status === CS_FAILED;
  }

  isReconnecting(): boolean {
    return this.status === CS_RECONNECTING;
  }

  statusLabel(): string {
    if (this.status === CS_CONNECTING) {
      return '连接中…';
    }
    if (this.status === CS_RECONNECTING) {
      return '重连中';
    }
    if (this.status === CS_OK) {
      return '已连接';
    }
    if (this.status === CS_FAILED) {
      return '失败';
    }
    return '未连接';
  }
}
