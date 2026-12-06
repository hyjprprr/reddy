/**
 * 键名过滤的纯逻辑。
 *
 * 普通关键字只在本地已加载的键里做子串匹配，不发任何命令；
 * 只有真正包含通配符的输入才转成服务端 `SCAN MATCH`，重新扫一遍键空间。
 * 两者混在一起会让「随手打个关键字就重扫 80 万键」变成常态。
 */

/** 是否含 Redis glob 通配符。反斜杠也按服务端模式处理，避免本地误判。 */
export function hasWildcard(text: string): boolean {
  return text.indexOf('*') >= 0 || text.indexOf('?') >= 0 || text.indexOf('[') >= 0 ||
    text.indexOf('\\') >= 0;
}

/** 本地子串匹配：大小写敏感，与 Redis 键名语义一致。 */
export function matchesLocal(key: string, filter: string): boolean {
  return filter.length === 0 || key.indexOf(filter) >= 0;
}

/** 给 `SCAN MATCH` 用的模式；普通关键字返回空串，表示不做服务端过滤。 */
export function scanMatch(filter: string): string {
  return hasWildcard(filter) ? filter : '';
}
