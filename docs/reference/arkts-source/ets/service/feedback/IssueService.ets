/**
 * GitHub Issue 拉取与沙箱缓存。
 *
 * - 缓存走 preferences（应用沙箱），30 分钟 TTL，带时间戳；命中不发请求。
 * - 网络失败/403/429 一律降级为 `ok:false`，绝不抛异常给 UI。
 * - 数据解析与排序复用纯函数层 IssueFeed，便于 Node 侧单测。
 */
import common from '@ohos.app.ability.common';
import { http } from '@kit.NetworkKit';
import { preferences } from '@kit.ArkData';
import { Logger } from '../../common/logger/Logger';
import {
  IssueItem, IssueFeedResult, ISSUE_STORE_NAME, ISSUE_CACHE_KEY, ISSUE_CACHED_AT_KEY,
  issuesApiUrl, parseIssues, cacheFresh, failureReason
} from '../../data/IssueFeed';

const TAG: string = 'feedback';

/** 缓存序列化用的中间结构（ArkTS 不允许匿名对象字面量）。 */
interface CachedLabel {
  name: string;
}
interface CachedIssue {
  number: number;
  title: string;
  state: string;
  updated_at: string;
  labels: CachedLabel[];
  comments: number;
  html_url: string;
}

/** 读取缓存：新鲜则返回，过期/损坏返回 none。 */
async function readCache(context: common.UIAbilityContext): Promise<IssueFeedResult> {
  try {
    const store: preferences.Preferences = await preferences.getPreferences(context, {
      name: ISSUE_STORE_NAME
    });
    const raw: string = store.getSync(ISSUE_CACHE_KEY, '') as string;
    const cachedAt: number = store.getSync(ISSUE_CACHED_AT_KEY, 0) as number;
    if (raw.length === 0 || !cacheFresh(cachedAt, Date.now())) {
      return { ok: false, items: [], source: 'none', reason: '' };
    }
    const items: IssueItem[] = parseIssues(raw);
    if (items.length === 0) {
      return { ok: false, items: [], source: 'none', reason: '' };
    }
    return { ok: true, items: items, source: 'cache', reason: '' };
  } catch (err) {
    Logger.warn('Issue 缓存读取失败：' + (err as Error).message, TAG);
    return { ok: false, items: [], source: 'none', reason: '' };
  }
}

/** 写入缓存：失败不影响本次拉取结果呈现。 */
async function writeCache(context: common.UIAbilityContext, items: IssueItem[]): Promise<void> {
  try {
    const store: preferences.Preferences = await preferences.getPreferences(context, {
      name: ISSUE_STORE_NAME
    });
    // 存成 GitHub 原始字段名，读缓存时复用 parseIssues 同一套解析逻辑。
    const cached: CachedIssue[] = items.map((it: IssueItem): CachedIssue => ({
      number: it.number,
      title: it.title,
      state: it.state,
      updated_at: it.updatedAt,
      labels: it.labels.map((name: string): CachedLabel => ({ name: name })),
      comments: it.comments,
      html_url: it.url
    }));
    const raw: string = JSON.stringify(cached);
    store.putSync(ISSUE_CACHE_KEY, raw);
    store.putSync(ISSUE_CACHED_AT_KEY, Date.now());
    await store.flush();
  } catch (err) {
    Logger.warn('Issue 缓存写入失败：' + (err as Error).message, TAG);
  }
}

/**
 * 拉取 Issue 列表。优先命中缓存；否则走 REST，失败返回降级结果。
 * force=true 用于「刷新」按钮：跳过缓存但成功后仍更新缓存。
 */
export async function fetchIssues(context: common.UIAbilityContext, force: boolean): Promise<IssueFeedResult> {
  if (!force) {
    const cached: IssueFeedResult = await readCache(context);
    if (cached.ok) {
      return cached;
    }
  }
  let req: http.HttpRequest | null = null;
  try {
    req = http.createHttp();
    const resp: http.HttpResponse = await req.request(issuesApiUrl(), {
      method: http.RequestMethod.GET,
      header: {
        'Accept': 'application/vnd.github+json',
        'User-Agent': 'reddy-harmonyos'
      },
      expectDataType: http.HttpDataType.STRING,
      connectTimeout: 8000,
      readTimeout: 8000
    });
    const status: number = resp.responseCode;
    if (status < 200 || status >= 300) {
      return { ok: false, items: [], source: 'none', reason: failureReason(status) };
    }
    const text: string = typeof resp.result === 'string' ? resp.result : '';
    const items: IssueItem[] = parseIssues(text);
    if (items.length === 0) {
      return { ok: false, items: [], source: 'none', reason: '暂无 Issue 或数据格式异常' };
    }
    await writeCache(context, items);
    return { ok: true, items: items, source: 'network', reason: '' };
  } catch (err) {
    Logger.warn('Issue 拉取失败：' + (err as Error).message, TAG);
    return { ok: false, items: [], source: 'none', reason: failureReason(0) };
  } finally {
    if (req !== null) {
      req.destroy();
    }
  }
}
