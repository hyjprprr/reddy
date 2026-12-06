/**
 * mock-redis 的 zset 内存模型。
 *
 * 之前 ZADD 直接把 `ZADD k 1 a 2 b` 的参数整串 push 成扁平数组，
 * ZRANGE 再按 `[分值, 成员]` 配对返回——界面上就出现「成员 1 / 分值 nan」。
 * 这里把 (成员, 分值) 显式成对存储，按分值排序或按成员字典序都从同一份数据出。
 * 纯函数、无副作用，verify-data 直接跑同一套实现。
 */

/** ZADD：新增或覆盖成员分值，返回新的成员列表。 */
export function zaddPairs(pairs, args) {
  const next = pairs.map((p) => [p[0], p[1]]);
  for (let i = 0; i + 1 < args.length; i += 2) {
    const score = Number(args[i]);
    if (!Number.isFinite(score)) {
      continue;
    }
    const member = String(args[i + 1]);
    const found = next.findIndex((p) => p[0] === member);
    if (found >= 0) {
      next[found][1] = score;
    } else {
      next.push([member, score]);
    }
  }
  return next;
}

/** 按分值升序（同分按成员字典序）；desc 时整体反转。WITHSCORES 返回扁平 RESP2 形状。 */
export function zrangePairs(pairs, start, stop, desc, withScores) {
  let sorted = pairs.slice().sort((x, y) =>
    x[1] - y[1] || String(x[0]).localeCompare(String(y[0])));
  if (desc) {
    sorted.reverse();
  }
  const len = sorted.length;
  const from = start < 0 ? Math.max(len + start, 0) : start;
  const to = stop < 0 ? len + stop : stop;
  const slice = sorted.slice(from, to + 1);
  if (!withScores) {
    return slice.map((p) => p[0]);
  }
  const items = [];
  for (const p of slice) {
    items.push(p[0], String(p[1]));
  }
  return items;
}

/** ZRANGEBYLEX：按成员字典序，返回成员；只在成员分值相同时有定义。 */
export function zrangebylexPairs(pairs, start, count) {
  return pairs.slice()
    .sort((x, y) => String(x[0]).localeCompare(String(y[0])))
    .slice(start, start + count)
    .map((p) => p[0]);
}

/** ZREM：按成员删除，返回保留列表与删除数量。 */
export function zremPairs(pairs, members) {
  const targets = new Set(members.map(String));
  const kept = [];
  let removed = 0;
  for (const p of pairs) {
    if (targets.has(p[0])) {
      removed += 1;
    } else {
      kept.push(p);
    }
  }
  return { kept, removed };
}
