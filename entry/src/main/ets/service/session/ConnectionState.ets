/**
 * 连接状态词汇表。
 *
 * 状态字符串单独成文件，是因为它同时被三处使用：连接对象自己、会话层（Sentinel）、
 * 以及界面。若其中一处写成 `'connected'`、另一处写成 `'CONNECTED'`，
 * 界面就会在某些路径上「连上了却显示未连接」——这种 bug 用类型检查抓不到。
 */

export const CONN_IDLE: string = 'idle';
export const CONN_CONNECTING: string = 'connecting';
export const CONN_CONNECTED: string = 'connected';
export const CONN_RECONNECTING: string = 'reconnecting';
export const CONN_CLOSED: string = 'closed';
export const CONN_FAILED: string = 'failed';

/**
 * 状态变化回调。
 *
 * `detail` 是给人看的一句话，不是一个错误码：状态栏、诊断信息、日志末尾
 * 都直接显示它，因此每个调用点都必须给出「为什么」，而不是「出错了」。
 */
export type StateListener = (state: string, detail: string) => void;

/** 状态的中文短标签，供界面上的徽标使用。 */
export function stateLabel(state: string): string {
  if (state === CONN_CONNECTING) {
    return '连接中';
  }
  if (state === CONN_CONNECTED) {
    return '已连接';
  }
  if (state === CONN_RECONNECTING) {
    return '重连中';
  }
  if (state === CONN_CLOSED) {
    return '已断开';
  }
  if (state === CONN_FAILED) {
    return '连接失败';
  }
  return '未连接';
}
