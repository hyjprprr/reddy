package reddy_engine

/**
 * 键名过滤的纯逻辑。
 *
 * 普通关键字只在本地已加载的键里做子串匹配，不发任何命令；
 * 只有真正包含通配符的输入才转成服务端 `SCAN MATCH`，重新扫一遍键空间。
 */

/** 是否含 Redis glob 通配符。反斜杠也按服务端模式处理，避免本地误判。 */
public func hasWildcard(text: String): Bool {
    return text.contains("*") || text.contains("?") || text.contains("[") || text.contains("\\")
}

/** 本地子串匹配：大小写敏感，与 Redis 键名语义一致。 */
public func matchesLocal(key: String, filter: String): Bool {
    return filter.size == 0 || key.contains(filter)
}

/** 给 `SCAN MATCH` 用的模式；普通关键字返回空串，表示不做服务端过滤。 */
public func scanMatch(filter: String): String {
    return if (hasWildcard(filter)) { filter } else { "" }
}
