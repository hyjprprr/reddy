/**
 * GitHub Issue 列表的纯数据层：URL 构造、响应解析、排序、缓存新鲜判定。
 *
 * 这里刻意不 import 任何 ArkUI / NetworkKit / preferences——保持纯函数，
 * Node 侧 verify-issues.mjs 可以直接把 .ets 当 .ts import 做单测。
 * HTTP 与沙箱缓存放在 service/feedback/IssueService.ets。
 */

/** Issue 仓库坐标。 */
export const ISSUE_OWNER: string = 'hyjprprr';
export const ISSUE_REPO: string = 'reddy';
/** 反馈页现有的 GitHub Issues 跳转链接（失败降级时保留）。 */
export const ISSUES_URL: string = 'https://github.com/' + ISSUE_OWNER + '/' + ISSUE_REPO + '/issues';

/** 匿名限额 60 次/小时，每 30 分钟缓存一次足够省。 */
export const ISSUE_CACHE_TTL_MS: number = 30 * 60 * 1000;
/** preferences 文档与键。 */
export const ISSUE_STORE_NAME: string = 'issue_feed.v1';
export const ISSUE_CACHE_KEY: string = 'list';
export const ISSUE_CACHED_AT_KEY: string = 'cachedAt';

/** GitHub REST 原始 Issue 条目的字段（只取需要的，避免 any）。 */
interface RawIssue {
  number?: number;
  title?: string;
  state?: string;
  updated_at?: string;
  labels?: RawLabel[];
  comments?: number;
  html_url?: string;
  pull_request?: Object;
}

/** GitHub REST 原始标签。 */
interface RawLabel {
  name?: string;
}

/** 一条 Issue 的展示模型。 */
export interface IssueItem {
  number: number;
  title: string;
  /** open / closed。 */
  state: string;
  /** ISO8601 字符串（原样保留，展示时格式化）。 */
  updatedAt: string;
  /** 标签名数组（可为空）。 */
  labels: string[];
  comments: number;
  /** 详情页 URL。 */
  url: string;
}

/** 一次拉取的结果：数据 + 来源，供 UI 区分缓存/网络/失败。 */
export interface IssueFeedResult {
  ok: boolean;
  items: IssueItem[];
  /** network / cache / none。 */
  source: string;
  /** 失败原因（限额耗尽/网络错误/解析失败）。 */
  reason: string;
}

/** 构造 REST 请求 URL：全部状态、按更新时间倒序、取 20 条。 */
export function issuesApiUrl(): string {
  return 'https://api.github.com/repos/' + ISSUE_OWNER + '/' + ISSUE_REPO +
    '/issues?state=all&sort=updated&direction=desc&per_page=20';
}

/** 缓存是否仍在有效期内。now 用毫秒时间戳。 */
export function cacheFresh(cachedAt: number, now: number): boolean {
  if (!Number.isFinite(cachedAt) || cachedAt <= 0 || !Number.isFinite(now)) {
    return false;
  }
  return now - cachedAt < ISSUE_CACHE_TTL_MS && now >= cachedAt;
}

/**
 * 解析 GitHub REST 的 issues 响应。非数组或非法 JSON 返回空数组，
 * 单条字段缺失用安全默认，绝不抛异常（界面降级判断依赖 ok 标志）。
 */
export function parseIssues(json: string): IssueItem[] {
  let raw: Object;
  try {
    raw = JSON.parse(json) as Object;
  } catch (err) {
    return [];
  }
  if (!Array.isArray(raw)) {
    return [];
  }
  const arr: Object[] = raw as Object[];
  const items: IssueItem[] = [];
  for (const entry of arr) {
    if (entry === null || typeof entry !== 'object') {
      continue;
    }
    const obj: RawIssue = entry as RawIssue;
    // PR 也是 issues 接口的返回项，过滤掉——反馈只看 Issue。
    if (obj.pull_request !== undefined) {
      continue;
    }
    const num: number = typeof obj.number === 'number' ? obj.number : 0;
    if (num <= 0) {
      continue;
    }
    const labels: string[] = [];
    if (Array.isArray(obj.labels)) {
      for (const label of obj.labels) {
        if (label !== null && typeof label === 'object' && typeof label.name === 'string'
          && (label.name as string).length > 0) {
          labels.push(label.name as string);
        }
      }
    }
    items.push({
      number: num,
      title: typeof obj.title === 'string' ? obj.title : '(无标题)',
      state: obj.state === 'closed' ? 'closed' : 'open',
      updatedAt: typeof obj.updated_at === 'string' ? obj.updated_at : '',
      labels: labels,
      comments: typeof obj.comments === 'number' ? obj.comments : 0,
      url: typeof obj.html_url === 'string' ? obj.html_url : ISSUES_URL + '/' + num
    });
  }
  // 接口已按 updated 倒序，这里再排一次兜底：缓存/代理乱序时也保证倒序。
  items.sort((a: IssueItem, b: IssueItem) => {
    const ta: number = Date.parse(a.updatedAt);
    const tb: number = Date.parse(b.updatedAt);
    const sa: number = Number.isFinite(ta) ? ta : 0;
    const sb: number = Number.isFinite(tb) ? tb : 0;
    return sb - sa;
  });
  return items;
}

/** ISO8601 → `MM-DD HH:mm`，展示用；非法时间原样返回空串。 */
export function formatIssueTime(iso: string): string {
  const ms: number = Date.parse(iso);
  if (!Number.isFinite(ms) || ms <= 0) {
    return '';
  }
  const d: Date = new Date(ms);
  const mm: string = (d.getMonth() + 1).toString().padStart(2, '0');
  const dd: string = d.getDate().toString().padStart(2, '0');
  const hh: string = d.getHours().toString().padStart(2, '0');
  const mi: string = d.getMinutes().toString().padStart(2, '0');
  return mm + '-' + dd + ' ' + hh + ':' + mi;
}

/** HTTP 状态码 → 人类可读的失败原因。 */
export function failureReason(status: number): string {
  if (status === 403 || status === 429) {
    return 'GitHub 匿名访问限额已耗尽，稍后再试';
  }
  if (status <= 0) {
    return '网络不可用';
  }
  return '请求失败（HTTP ' + status.toString() + '）';
}
