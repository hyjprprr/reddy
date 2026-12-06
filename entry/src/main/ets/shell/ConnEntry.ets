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

export class ConnEntry {
  profile: ConnectionProfile;
  status: string = CS_IDLE;
  /** 失败原因或握手摘要，只在 failed/ok 时有内容。 */
  detail: string = '';

  constructor(profile: ConnectionProfile) {
    this.profile = profile;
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
