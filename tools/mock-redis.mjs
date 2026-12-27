#!/usr/bin/env node
/**
 * mock-redis —— 可注入故障的 RESP 服务，用于验证客户端在「真 Redis 很难复现」的场景下的行为。
 *
 * 用法：
 *   node tools/mock-redis.mjs [--port 6380]
 *
 * 支持的命令（足够跑通键浏览与终端，不做真实语义）：
 *   PING / ECHO / INFO / COMMAND / SELECT / CLIENT
 *   SELECT 按连接切换 db0..db15，各库键空间彼此隔离（与真 Redis 一致）
 *   SET / GET / DEL / EXISTS / TYPE / TTL / KEYS / DBSIZE / SCAN / INCR
 *   HSET / HGET / HGETALL / HSCAN / LPUSH / LRANGE / SADD / SMEMBERS
 *   ZADD / ZRANGE / ZRANGEBYLEX / ZREM / ZCARD / XADD / XLEN / CLUSTER SLOTS
 *   zset 按 (成员, 分值) 成对存储，WITHSCORES 按真 Redis 的 RESP2 扁平形状返回
 *
 * 故障注入（客户端主动发才触发，避免影响正常用例）：
 *   MOCK FRAGMENT <n>    把下一条回复拆成每次 1 字节发送，验证半包重组
 *   MOCK MOVED           下一条回复返回 MOVED 重定向，验证路由改道
 *   MOCK ASK             下一条回复返回 ASK 重定向
 *   SUBSCRIBE / PSUBSCRIBE / UNSUBSCRIBE / PUNSUBSCRIBE / PUBLISH   简化 pub/sub\n *   MOCK KILLSUBS        断开所有订阅连接，用于验证订阅断线恢复\n *   MOCK SUBSCOUNT       返回当前订阅连接数，用于核对重连后是否重新订阅\n *   MOCK SILENT <ms>     下一条命令不回复，用于验证超时
 *   MOCK DROP            下一条命令直接断开连接，用于验证断线与重连
 *   MOCK GARBAGE         下一条回复写入非法字节，用于验证协议错误处理
 *   MOCK RESET           清除上述所有注入
 *
 * 数据种子：
 *   MOCK_SEED=1          在 db0 预置一组键
 *   MOCK_SEED_DB=5       额外在 db5 预置一个探针键（验证 SELECT 真的切库）
 */
import net from 'node:net';
import { zaddPairs, zrangePairs, zrangebylexPairs, zremPairs } from './mock-zset.mjs';

const argv = process.argv.slice(2);
const portArg = argv.indexOf('--port');
const PORT = portArg >= 0 ? Number(argv[portArg + 1]) : 6380;

/**
 * 每个库一份键空间。以前这里只有一个全局 store，SELECT 只回 OK，
 * 客户端切到 db5 后 SCAN/GET 仍然落在 db0——界面显示「已切换」但数据是假的。
 */
const databases = new Map();

function dbStore(db) {
  let store = databases.get(db);
  if (!store) {
    store = new Map();
    databases.set(db, store);
  }
  return store;
}

/** 每个连接一份状态：故障注入 + 当前库（SELECT 是连接级副作用）。 */
function newState() {
  return { db: 0, fragment: 0, moved: false, ask: false, silent: 0, drop: false, garbage: false };
}

/** 解析一段缓冲区里的完整命令数组；返回 {args, rest}，不足一帧时返回 null。 */
function parseCommand(buf) {
  if (buf.length === 0) return null;
  if (buf[0] !== 0x2a) {
    // inline 命令（telnet/redis-cli 的 --pipe 之外很少见），按行切分即可
    const nl = buf.indexOf('\r\n');
    if (nl < 0) return null;
    const line = buf.subarray(0, nl).toString('utf8').trim();
    return { args: line.length === 0 ? [] : line.split(/\s+/), rest: buf.subarray(nl + 2) };
  }
  const headerEnd = buf.indexOf('\r\n');
  if (headerEnd < 0) return null;
  const count = Number(buf.subarray(1, headerEnd).toString());
  let pos = headerEnd + 2;
  const args = [];
  for (let i = 0; i < count; i++) {
    if (pos >= buf.length) return null;
    if (buf[pos] !== 0x24) throw new Error('expected bulk string');
    const lineEnd = buf.indexOf('\r\n', pos);
    if (lineEnd < 0) return null;
    const len = Number(buf.subarray(pos + 1, lineEnd).toString());
    const start = lineEnd + 2;
    if (start + len + 2 > buf.length) return null;
    args.push(buf.subarray(start, start + len).toString('utf8'));
    pos = start + len + 2;
  }
  return { args, rest: buf.subarray(pos) };
}

const bulkBytes = (b) => Buffer.concat([Buffer.from(`$${b.length}\r\n`), b, Buffer.from('\r\n')]);
const bulk = (s) => bulkBytes(Buffer.from(String(s), 'utf8'));
const simple = (s) => Buffer.from(`+${s}\r\n`);
const integer = (n) => Buffer.from(`:${n}\r\n`);
const error = (s) => Buffer.from(`-${s}\r\n`);
// 数组编码支持嵌套（CLUSTER SLOTS 是「数组套数组套数组」）
const array = (items) => Buffer.concat([Buffer.from(`*${items.length}\r\n`), ...items.map((it) => (Array.isArray(it) ? array(it) : it))]);
/** 简化版 pub/sub：足够验证订阅、模式订阅与断线恢复。 */
const pubsubClients = new Set();
function globToRegExp(pattern) {
  const escaped = pattern.replace(/[.+^${}()|[\]\\]/g, '\\$&').replace(/\*/g, '.*').replace(/\?/g, '.');
  return new RegExp('^' + escaped + '$');
}
function pubsubCount(client) {
  return client.channels.size + client.patterns.size;
}

function hashOf(store, key) {
  const entry = store.get(key);
  if (!entry || entry.type !== 'hash') return null;
  return entry.value;
}

/**
 * 字符串键的原始字节。bitmap 样例用 MOCKSETBITS 写入 latin1 字节（0-255），
 * 若仍按 utf8 解释，高位字节会被扩成两字节，STRLEN / GETRANGE / BITCOUNT 全部错位。
 */
function stringBytes(entry) {
  if (!entry) return Buffer.alloc(0);
  return Buffer.from(entry.value, entry.raw === true ? 'latin1' : 'utf8');
}

/** Redis GEO 的 52 位分值：偶数位放纬度、奇数位放经度，必须是整数且用 BigInt 避免 32 位截断。 */
const GEO_LAT_MAX = 85.05112878;
const GEO_LON_MIN = -180;
const GEO_BITS = 26n;
const GEO_CELLS = 2 ** 26;
function geoScore(lon, lat) {
  const latStep = (GEO_LAT_MAX * 2) / GEO_CELLS;
  const lonStep = 360 / GEO_CELLS;
  const clamp = (v) => Math.max(0, Math.min(GEO_CELLS - 1, Math.floor(v)));
  let latBits = BigInt(clamp((lat + GEO_LAT_MAX) / latStep));
  let lonBits = BigInt(clamp((lon - GEO_LON_MIN) / lonStep));
  let score = 0n;
  for (let i = 0n; i < GEO_BITS; i++) {
    score |= ((latBits >> i) & 1n) << (i * 2n);
    score |= ((lonBits >> i) & 1n) << (i * 2n + 1n);
  }
  return Number(score);
}
function geoDecode(score) {
  const whole = BigInt(Math.floor(score));
  let latBits = 0n;
  let lonBits = 0n;
  for (let i = 0n; i < GEO_BITS; i++) {
    latBits |= ((whole >> (i * 2n)) & 1n) << i;
    lonBits |= ((whole >> (i * 2n + 1n)) & 1n) << i;
  }
  return {
    lon: GEO_LON_MIN + (Number(lonBits) + 0.5) / GEO_CELLS * 360,
    lat: -GEO_LAT_MAX + (Number(latBits) + 0.5) / GEO_CELLS * (GEO_LAT_MAX * 2)
  };
}
function distanceKm(a, b) {
  const rad = Math.PI / 180;
  const dLat = (b.lat - a.lat) * rad;
  const dLon = (b.lon - a.lon) * rad;
  const h = Math.sin(dLat / 2) ** 2 +
    Math.cos(a.lat * rad) * Math.cos(b.lat * rad) * Math.sin(dLon / 2) ** 2;
  return 6371 * 2 * Math.asin(Math.min(1, Math.sqrt(h)));
}

/** INFO 的 Keyspace 段：真实反映各库键数，并始终带上当前库（即使是空库）。 */
function keyspaceLines(currentDb) {
  const present = new Set([currentDb]);
  for (const [db, store] of databases) {
    if (store.size > 0) {
      present.add(db);
    }
  }
  return [...present].sort((a, b) => a - b)
    .map((db) => `db${db}:keys=${dbStore(db).size},expires=0,avg_ttl=0`);
}

function handle(args, state) {
  const cmd = (args[0] || '').toUpperCase();
  const a = args.slice(1);
  const store = dbStore(state.db);

  switch (cmd) {
    case 'PING':
      return a.length > 0 ? bulk(a[0]) : simple('PONG');
    case 'ECHO':
      return bulk(a[0] ?? '');
    case 'SELECT': {
      const db = Number(a[0]);
      if (!Number.isInteger(db) || db < 0 || db > 15) {
        return error('ERR DB index is out of range');
      }
      state.db = db;
      return simple('OK');
    }
    case 'CLIENT':
      return simple('OK');
    case 'COMMAND':
      return array([]);
    case 'DBSIZE':
      return integer(store.size);
    case 'INFO': {
      const text = [
        '# Server',
        'redis_version:7.0.11',
        'redis_mode:standalone',
        'os:mock',
        'tcp_port:' + PORT,
        'uptime_in_days:1',
        '',
        '# Clients',
        'connected_clients:1',
        '',
        '# Memory',
        'used_memory:1048576',
        'used_memory_human:1.00M',
        '',
        '# Keyspace',
        ...keyspaceLines(state.db),
        '',
      ].join('\r\n');
      return bulk(text);
    }
    case 'SET': {
      store.set(a[0], { type: 'string', value: a[1] ?? '' });
      return simple('OK');
    }
    // 测试专用：按字节写入字符串键，避免命令行转义把 bitmap 的高位字节弄坏。
    case 'MOCKSETBITS': {
      const bytes = a.slice(1).map((x) => ((Number(x) % 256) + 256) % 256);
      store.set(a[0], { type: 'string', value: bytes.map((n) => String.fromCharCode(n)).join(''), raw: true });
      return integer(bytes.length);
    }
    case 'GET': {
      const entry = store.get(a[0]);
      return entry && entry.type === 'string' ? bulkBytes(stringBytes(entry)) : Buffer.from('$-1\r\n');
    }
    case 'INCR': {
      const entry = store.get(a[0]);
      const next = entry && entry.type === 'string' ? Number(entry.value) + 1 : 1;
      store.set(a[0], { type: 'string', value: String(next) });
      return integer(next);
    }
    case 'DEL': {
      let removed = 0;
      for (const key of a) {
        if (store.delete(key)) removed += 1;
      }
      return integer(removed);
    }
    case 'EXISTS':
      return integer(a.filter((key) => store.has(key)).length);
    case 'TYPE': {
      const entry = store.get(a[0]);
      // RedisJSON 的真实 TYPE 是模块名，注册表据此选中 JSON handler。
      return simple(entry ? (entry.type === 'json' ? 'ReJSON-RL' : entry.type) : 'none');
    }
    case 'TTL':
      return integer(-1);
    case 'KEYS': {
      const keys = [...store.keys()].map(bulk);
      return array(keys);
    }
    case 'STRLEN': {
      const entry = store.get(a[0]);
      return integer(entry && entry.type === 'string' ? stringBytes(entry).length : 0);
    }
    case 'GETRANGE': {
      const buf = stringBytes(store.get(a[0]));
      let start = Number(a[1]);
      let end = Number(a[2]);
      if (!Number.isFinite(start)) start = 0;
      if (!Number.isFinite(end) || end < 0) end = buf.length - 1;
      if (start < 0) start = Math.max(0, buf.length + start);
      if (end < 0) end = buf.length - 1;
      if (start > end) return bulk('');
      return bulkBytes(buf.subarray(start, Math.min(end + 1, buf.length)));
    }
    case 'BITCOUNT': {
      const buf = stringBytes(store.get(a[0]));
      const from = a.length > 2 ? Math.max(0, Number(a[1]) || 0) : 0;
      const to = a.length > 2 ? Math.min(buf.length - 1, Number(a[2]) >= 0 ? Number(a[2]) : buf.length - 1) : buf.length - 1;
      let count = 0;
      for (let i = from; i <= to; i++) {
        for (let bit = 0; bit < 8; bit++) {
          if ((buf[i] >> bit) & 1) count += 1;
        }
      }
      return integer(count);
    }
    case 'SETBIT': {
      const buf = stringBytes(store.get(a[0]));
      const offset = Number(a[1]);
      const bit = Number(a[2]) === 0 ? 0 : 1;
      if (!Number.isInteger(offset) || offset < 0 || offset >= buf.length * 8) {
        return error('ERR bit offset is out of range');
      }
      const byteAt = Math.floor(offset / 8);
      const old = (buf[byteAt] >> (7 - offset % 8)) & 1;
      if (bit) {
        buf[byteAt] |= 1 << (7 - offset % 8);
      } else {
        buf[byteAt] &= ~(1 << (7 - offset % 8));
      }
      store.set(a[0], { type: 'string', value: buf.toString('latin1'), raw: true });
      return integer(old);
    }
    case 'PFADD': {
      const entry = store.get(a[0]);
      if (!entry || entry.type !== 'string') {
        return error('WRONGTYPE Key is not a HyperLogLog string');
      }
      const items = entry.hllItems instanceof Set ? entry.hllItems : new Set();
      let added = 0;
      for (const v of a.slice(1)) {
        if (!items.has(v)) {
          items.add(v);
          added += 1;
        }
      }
      entry.hllItems = items;
      return integer(added);
    }
    case 'PFCOUNT': {
      const entry = store.get(a[0]);
      return integer(entry && entry.hllItems instanceof Set ? entry.hllItems.size : 0);
    }
    case 'SCAN': {
      const keys = [...store.keys()].map(bulk);
      return array([bulk('0'), array(keys)]);
    }
    case 'HSET': {
      const map = hashOf(store, a[0]) || new Map();
      for (let i = 1; i + 1 < a.length; i += 2) map.set(a[i], a[i + 1]);
      store.set(a[0], { type: 'hash', value: map });
      return integer(map.size);
    }
    case 'HGET': {
      const map = hashOf(store, a[0]);
      return map && map.has(a[1]) ? bulk(map.get(a[1])) : Buffer.from('$-1\r\n');
    }
    case 'HGETALL': {
      const map = hashOf(store, a[0]) || new Map();
      const out = [];
      for (const [k, v] of map) out.push(bulk(k), bulk(v));
      return array(out);
    }
    case 'HSCAN': {
      // 真 Redis 的游标是桶编号，这里用「已返回条数」当游标：分页行为一致，
      // 关键是必须遵守 COUNT，否则 10 万字段的 hash 会一条回复整包吐出去，
      // 客户端的分页路径根本没被走到，大键实测就成了假通过。
      const map = hashOf(store, a[0]) || new Map();
      const cursor = Number(a[1] || 0);
      const countAt = a.findIndex((x) => String(x).toUpperCase() === 'COUNT');
      const count = countAt >= 0 && Number(a[countAt + 1]) > 0 ? Number(a[countAt + 1]) : 10;
      const all = [...map.entries()];
      const start = Number.isFinite(cursor) && cursor < all.length ? cursor : 0;
      const slice = all.slice(start, start + count);
      const ended = start + slice.length >= all.length;
      const items = [];
      for (const [k, v] of slice) items.push(bulk(k), bulk(v));
      return array([bulk(ended ? '0' : String(start + slice.length)), array(items)]);
    }
    case 'HDEL': {
      const map = hashOf(store, a[0]);
      if (!map) return integer(0);
      let removed = 0;
      for (const field of a.slice(1)) {
        if (map.delete(field)) removed += 1;
      }
      return integer(removed);
    }
    case 'JSON.GET': {
      const entry = store.get(a[0]);
      return entry && entry.type === 'json' ? bulk(entry.value)
        : error('WRONGTYPE Key is not a RedisJSON key');
    }
    case 'JSON.SET': {
      store.set(a[0], { type: 'json', value: a[2] ?? '' });
      return simple('OK');
    }
    case 'MEMORY': {
      const entry = store.get(a[1]);
      const size = entry ? Buffer.byteLength(String(entry.value), 'utf8') + 64 : 0;
      return integer(size);
    }
    case 'LPUSH':
    case 'RPUSH':
    case 'SADD':
    case 'ZADD': {
      if (cmd === 'ZADD') {
        const entry = store.get(a[0]);
        const pairs = entry && entry.type === 'zset' ? entry.value : [];
        const next = zaddPairs(pairs, a.slice(1));
        store.set(a[0], { type: 'zset', value: next });
        return integer(next.length);
      }
      const type = cmd === 'SADD' ? 'set' : 'list';
      const entry = store.get(a[0]);
      const list = entry && entry.type === type ? entry.value : [];
      // LPUSH 往表头插（后来的在最前），RPUSH 往表尾追加
      if (cmd === 'LPUSH') {
        list.unshift(...a.slice(1));
      } else {
        list.push(...a.slice(1));
      }
      store.set(a[0], { type, value: list });
      return integer(list.length);
    }
    case 'ZREM': {
      const entry = store.get(a[0]);
      if (!entry || entry.type !== 'zset') {
        return integer(0);
      }
      const result = zremPairs(entry.value, a.slice(1));
      store.set(a[0], { type: 'zset', value: result.kept });
      return integer(result.removed);
    }
    case 'ZRANGEBYLEX': {
      const entry = store.get(a[0]);
      const pairs = entry && entry.type === 'zset' ? entry.value : [];
      const limitAt = a.findIndex((x) => String(x).toUpperCase() === 'LIMIT');
      const start = limitAt >= 0 ? Number(a[limitAt + 1] || 0) : 0;
      const count = limitAt >= 0 ? Number(a[limitAt + 2] || pairs.length) : pairs.length;
      return array(zrangebylexPairs(pairs, start, count).map((v) => bulk(v)));
    }
    case 'LRANGE':
    case 'ZRANGE': {
      // 与真 Redis 一致：闭区间，支持负数下标。忽略 start/stop 会把 5 万元素整包吐回去，
      // 客户端「按可见范围取」的分页路径就永远走不到。
      const entry = store.get(a[0]);
      if (cmd === 'ZRANGE') {
        const pairs = entry && entry.type === 'zset' ? entry.value : [];
        const rawStart = Number(a[1] ?? 0);
        const rawStop = Number(a[2] ?? pairs.length - 1);
        const desc = a.some((x) => String(x).toUpperCase() === 'REV');
        const withScores = a.some((x) => String(x).toUpperCase() === 'WITHSCORES');
        return array(zrangePairs(pairs, rawStart, rawStop, desc, withScores)
          .map((v) => bulk(String(v))));
      }
      const list = entry ? entry.value : [];
      const total = list.length;
      const rawStart = Number(a[1] ?? 0);
      const rawStop = Number(a[2] ?? total - 1);
      const start = rawStart < 0 ? Math.max(total + rawStart, 0) : rawStart;
      const stop = rawStop < 0 ? total + rawStop : rawStop;
      const slice = list.slice(start, stop + 1);
      return array(slice.map((v) => bulk(String(v))));
    }
    case 'SMEMBERS': {
      const entry = store.get(a[0]);
      const list = entry ? entry.value : [];
      return array(list.map((v) => bulk(String(v))));
    }
    case 'SSCAN': {
      const entry = store.get(a[0]);
      const values = entry && entry.type === 'set' ? entry.value : [];
      const cursor = Number(a[1] || 0);
      const countAt = a.findIndex((x) => String(x).toUpperCase() === 'COUNT');
      const count = countAt >= 0 && Number(a[countAt + 1]) > 0 ? Number(a[countAt + 1]) : 10;
      const start = Number.isFinite(cursor) && cursor < values.length ? cursor : 0;
      const slice = values.slice(start, start + count);
      const ended = start + slice.length >= values.length;
      return array([bulk(ended ? '0' : String(start + slice.length)), array(slice.map((v) => bulk(String(v))))]);
    }
    case 'SREM': {
      const entry = store.get(a[0]);
      if (!entry || entry.type !== 'set') return integer(0);
      const targets = new Set(a.slice(1));
      let removed = 0;
      for (let i = entry.value.length - 1; i >= 0; i--) {
        if (targets.has(entry.value[i])) {
          entry.value.splice(i, 1);
          removed += 1;
        }
      }
      return integer(removed);
    }
    case 'LSET': {
      const entry = store.get(a[0]);
      if (!entry || entry.type !== 'list') return error('WRONGTYPE Key is not a list');
      const index = Number(a[1]);
      if (index < 0 || index >= entry.value.length) return error('ERR index out of range');
      entry.value[index] = a[2] ?? '';
      return simple('OK');
    }
    case 'LREM': {
      const entry = store.get(a[0]);
      if (!entry || entry.type !== 'list') return integer(0);
      const count = Number(a[1] || 0);
      const value = a[2];
      let removed = 0;
      for (let i = entry.value.length - 1; i >= 0; i--) {
        if (entry.value[i] !== value || (count > 0 && removed >= count)) continue;
        entry.value.splice(i, 1);
        removed += 1;
      }
      return integer(removed);
    }
    case 'LTRIM': {
      const entry = store.get(a[0]);
      if (!entry || entry.type !== 'list') return simple('OK');
      const start = Math.max(0, Number(a[1]) || 0);
      const stop = Number(a[2]) >= 0 ? Number(a[2]) : entry.value.length - 1;
      entry.value = entry.value.slice(start, stop + 1);
      return simple('OK');
    }
    case 'HLEN': {
      const map = hashOf(store, a[0]);
      return integer(map ? map.size : 0);
    }
    case 'ZCARD': {
      const entry = store.get(a[0]);
      return integer(entry && entry.type === 'zset' ? entry.value.length : 0);
    }
    case 'ZINCRBY': {
      const entry = store.get(a[0]);
      if (!entry || entry.type !== 'zset') return error('WRONGTYPE Key is not a sorted set');
      const member = a[2];
      const found = entry.value.find((p) => p[0] === member);
      const nextScore = (found ? found[1] : 0) + (Number(a[1]) || 0);
      entry.value = zaddPairs(entry.value, [String(nextScore), member]);
      return bulk(String(nextScore));
    }
    case 'LLEN':
    case 'SCARD': {
      const entry = store.get(a[0]);
      return integer(entry && entry.value ? entry.value.length : 0);
    }
    case 'XADD': {
      const entry = store.get(a[0]);
      const list = entry && entry.type === 'stream' ? entry.value : [];
      const groups = entry && entry.groups ? entry.groups : [];
      const ms = Date.now();
      let seq = 0;
      while (list.some((item) => item[0] === `${ms}-${seq}`)) seq += 1;
      // handle() 已切掉命令名，a[0] 是 key、a[1] 才是消息 ID。
      const id = a[1] === '*' ? `${ms}-${seq}` : (a[1] || `${ms}-${seq}`);
      const fields = [];
      for (let i = 2; i + 1 < a.length; i += 2) fields.push(a[i], a[i + 1]);
      list.push([id, fields]);
      store.set(a[0], { type: 'stream', value: list, groups });
      return bulk(id);
    }
    case 'XLEN': {
      const entry = store.get(a[0]);
      return integer(entry && entry.type === 'stream' ? entry.value.length : 0);
    }
    case 'XREVRANGE': {
      const entry = store.get(a[0]);
      const list = entry && entry.type === 'stream' ? entry.value : [];
      const countAt = a.findIndex((x) => String(x).toUpperCase() === 'COUNT');
      const count = countAt >= 0 ? Number(a[countAt + 1]) || list.length : list.length;
      const slice = list.slice().reverse().slice(0, count);
      return array(slice.map((item) => array([bulk(item[0]), array(item[1].map((v) => bulk(v)))])));
    }
    case 'XINFO': {
      const entry = store.get(a[1]);
      const groups = entry && entry.groups ? entry.groups : [];
      if (String(a[0] || '').toUpperCase() !== 'GROUPS') return array([]);
      return array(groups.map((g) => array([
        bulk('name'), bulk(g.name),
        bulk('consumers'), integer(g.consumers),
        bulk('pending'), integer(g.pending),
        bulk('lag'), integer(g.lag)
      ])));
    }
    case 'XGROUP': {
      // a[0] 是子命令，a[1] 才是 key；按完整命令数下标会把组名写进 key 里。
      const entry = store.get(a[1]);
      if (!entry || entry.type !== 'stream') return error('NOGROUP Key is not a stream');
      const groups = entry.groups instanceof Array ? entry.groups : [];
      if (String(a[0] || '').toUpperCase() === 'CREATE') {
        if (!groups.some((g) => g.name === a[2])) {
          groups.push({ name: a[2], consumers: 0, pending: 0, lag: 0 });
        }
        entry.groups = groups;
        return simple('OK');
      }
      return integer(groups.length);
    }
    case 'XDEL': {
      const entry = store.get(a[0]);
      if (!entry || entry.type !== 'stream') return integer(0);
      const before = entry.value.length;
      const ids = new Set(a.slice(1));
      entry.value = entry.value.filter((item) => !ids.has(item[0]));
      return integer(before - entry.value.length);
    }
    case 'GEOADD': {
      const entry = store.get(a[0]);
      const pairs = entry && entry.type === 'zset' ? entry.value : [];
      const next = [...pairs];
      // GEOADD 的参数顺序是 经度 纬度 成员，解码端按偶数位纬度/奇数位经度还原。
      for (let i = 1; i + 2 < a.length; i += 3) {
        const score = geoScore(Number(a[i]), Number(a[i + 1]));
        const found = next.findIndex((p) => p[0] === a[i + 2]);
        if (found >= 0) next[found][1] = score;
        else next.push([a[i + 2], score]);
      }
      store.set(a[0], { type: 'zset', value: next });
      return integer(a.length >= 4 ? Math.floor((a.length - 1) / 3) : 0);
    }
    case 'GEOSEARCH': {
      const entry = store.get(a[0]);
      const pairs = entry && entry.type === 'zset' ? entry.value : [];
      const memberAt = a.findIndex((x) => String(x).toUpperCase() === 'FROMMEMBER');
      const radiusAt = a.findIndex((x) => String(x).toUpperCase() === 'BYRADIUS');
      const member = memberAt >= 0 ? a[memberAt + 1] : '';
      const radius = radiusAt >= 0 ? Number(a[radiusAt + 1]) : 0;
      const centerPair = pairs.find((p) => p[0] === member);
      if (!centerPair) return array([]);
      const center = geoDecode(centerPair[1]);
      const hits = [];
      for (const p of pairs) {
        const point = geoDecode(p[1]);
        if (distanceKm(center, point) <= radius) {
          hits.push(array([bulk(p[0]), array([bulk(point.lon.toFixed(6)), bulk(point.lat.toFixed(6))])]));
        }
      }
      return array(hits);
    }
    case 'CLUSTER': {
      // 单节点集群视图：默认所有槽归自己。
      // 需要验证「按槽建立第二条连接」时用环境变量造出两段：
      //   MOCK_SELF_HOST  本节点对外地址（模拟器里 127.0.0.1 是设备自身，必须显式给 10.0.2.2）
      //   MOCK_SPLIT      第一段结束槽位（默认 16383，即只有一段）
      //   MOCK_SLOT_HOST / MOCK_SLOT_PORT  第二段槽位归属的假节点
      const selfHost = process.env.MOCK_SELF_HOST || '127.0.0.1';
      const splitRaw = Number(process.env.MOCK_SPLIT);
      const split = Number.isFinite(splitRaw) ? Math.max(-1, Math.min(16383, splitRaw)) : 16383;
      const slotHost = process.env.MOCK_SLOT_HOST || selfHost;
      const slotPort = Number(process.env.MOCK_SLOT_PORT || PORT);
      const ranges = [];
      if (split >= 0) {
        ranges.push([integer(0), integer(split), [bulk(selfHost), integer(PORT), bulk('mock-node-0')]]);
      }
      if (split < 16383) {
        ranges.push([integer(split + 1), integer(16383), [bulk(slotHost), integer(slotPort), bulk('mock-node-1')]]);
      }
      return array(ranges);
    }
    case 'MOCK': {
      const kind = (a[0] || '').toUpperCase();
      globalThis.__mockPending = kind;
      globalThis.__mockArg = a[1];
      // 第三个参数限定只对某条命令生效：集群会话有后台轮询（INFO/DBSIZE/CLUSTER NODES），
      // 不限定的注入会被这些轮询抢走，永远轮不到用户真正想测的那一条
      globalThis.__mockOnly = a[2] ? a[2].toUpperCase() : undefined;
      globalThis.__mockSlot = a[3] ? Number(a[3]) : 12345;
      return simple('OK');
    }
    default:
      return error(`ERR unknown command '${cmd}'`);
  }
}

const server = net.createServer((socket) => {
  const state = newState();
  let buffer = Buffer.alloc(0);
  const client = { socket, channels: new Set(), patterns: new Set() };
  // MOCK_TRACE=1 时把每条命令连同连接号打出来，
  // 用来确认「这条命令到底走了哪个连接、哪个节点」
  const sid = (globalThis.__mockSid = (globalThis.__mockSid || 0) + 1);
  if (process.env.MOCK_TRACE) {
    console.log(`[${PORT}] +conn #${sid}`);
    socket.on('close', () => console.log(`[${PORT}] -conn #${sid}`));
  }

  socket.on('data', (chunk) => {
    buffer = Buffer.concat([buffer, chunk]);
    for (;;) {
      let parsed;
      try {
        parsed = parseCommand(buffer);
      } catch (err) {
        console.error(`[${PORT}]#${sid} 解析失败：${err.message} 原始=${JSON.stringify(buffer.toString('utf8').slice(0, 120))}`);
        socket.write(error('ERR Protocol error: ' + err.message));
        socket.destroy();
        return;
      }
      if (!parsed) return;
      buffer = parsed.rest;

      const subCmd = (parsed.args[0] || '').toUpperCase();
      if (subCmd === 'SUBSCRIBE' || subCmd === 'PSUBSCRIBE' || subCmd === 'UNSUBSCRIBE' ||
        subCmd === 'PUNSUBSCRIBE') {
        const isPattern = subCmd.startsWith('P');
        const adding = !subCmd.includes('UNSUB');
        const store = isPattern ? client.patterns : client.channels;
        for (const name of parsed.args.slice(1)) {
          if (adding) {
            store.add(name);
          } else {
            store.delete(name);
          }
          pubsubClients.add(client);
          socket.write(array([bulk(subCmd.toLowerCase()), bulk(name), integer(pubsubCount(client))]));
        }
        if (pubsubCount(client) === 0) {
          pubsubClients.delete(client);
        }
        continue;
      }
      if (subCmd === 'PUBLISH') {
        const channel = parsed.args[1] ?? '';
        const payload = parsed.args[2] ?? '';
        let receivers = 0;
        for (const sub of pubsubClients) {
          if (sub.channels.has(channel)) {
            sub.socket.write(array([bulk('message'), bulk(channel), bulk(payload)]));
            receivers += 1;
          }
          for (const pattern of sub.patterns) {
            if (globToRegExp(pattern).test(channel)) {
              sub.socket.write(array([bulk('pmessage'), bulk(pattern), bulk(channel), bulk(payload)]));
              receivers += 1;
            }
          }
        }
        socket.write(integer(receivers));
        continue;
      }
      if (subCmd === 'MOCK' && (parsed.args[1] || '').toUpperCase() === 'SUBSCOUNT') {
        socket.write(integer(pubsubClients.size));
        continue;
      }
      if (subCmd === 'MOCK' && (parsed.args[1] || '').toUpperCase() === 'KILLSUBS') {
        for (const sub of pubsubClients) {
          sub.socket.destroy();
        }
        pubsubClients.clear();
        socket.write(simple('OK'));
        continue;
      }

      // 先取走上一条 MOCK 设置的注入，再执行本命令：
      // 否则 MOCK 会把自己的 +OK 也按注入规则处理，注入永远作用在错误的那一条上
      const pending = globalThis.__mockPending;
      const pendingArg = globalThis.__mockArg;
      const onlyFor = globalThis.__mockOnly; // 只对指定命令生效，避免被后台轮询的 INFO/DBSIZE 抢走
      const pendingSlot = Number(globalThis.__mockSlot || 12345);
      const cmdName = (parsed.args[0] || '').toUpperCase();
      const applies = pending !== null && pending !== undefined &&
        (onlyFor === null || onlyFor === undefined || onlyFor === cmdName);
      if (applies) {
        globalThis.__mockPending = null;
        globalThis.__mockArg = undefined;
        globalThis.__mockOnly = undefined;
      }

      let reply = handle(parsed.args, state);
      if (process.env.MOCK_TRACE) {
        console.log(`[${PORT}]#${sid} << ${parsed.args.join(' ')}` + (applies ? ` (pending=${pending})` : ''));
      }
      if (!applies) {
        socket.write(reply);
        continue;
      }

      if (pending === 'FRAGMENT') {
        const size = Math.max(1, Number(pendingArg) || 1);
        // 故意拆包：模拟 TCP 在任意字节处切断
        for (let i = 0; i < reply.length; i += size) {
          socket.write(reply.subarray(i, Math.min(i + size, reply.length)));
        }
        continue;
      }
      if (pending === 'MOVED') {
        // 可用 `MOCK MOVED 10.0.2.2:6381 SET 5061` 指定改道目标与槽位，
        // 槽位对上真实键槽位时才能验证「更新表之后同一键直达新节点」
        const target = typeof pendingArg === 'string' && pendingArg.includes(':')
          ? pendingArg : '127.0.0.1:7001';
        reply = error('MOVED ' + pendingSlot + ' ' + target);
      } else if (pending === 'ASK') {
        const target = typeof pendingArg === 'string' && pendingArg.includes(':')
          ? pendingArg : '127.0.0.1:7002';
        reply = error('ASK ' + pendingSlot + ' ' + target);
      } else if (pending === 'GARBAGE') {
        reply = Buffer.concat([Buffer.from('@not-a-resp-frame\r\n')]);
      } else if (pending === 'SILENT') {
        continue; // 永不回复，等客户端超时
      } else if (pending === 'DROP') {
        socket.destroy();
        return;
      }
      socket.write(reply);
    }
  });

  socket.on('error', () => {});
  socket.on('close', () => pubsubClients.delete(client));
});

// 预置一组键：验证「断线重连后自动补扫」时，数据必须在重连成功之前就存在，
// 否则重连先成功、数据后写入，客户端扫到 0 个键是正确行为，测出来的却是假失败。
if (process.env.MOCK_SEED === '1') {
  const seed = dbStore(0);
  seed.set('user:1:name', { type: 'string', value: 'Ada' });
  seed.set('user:2:name', { type: 'string', value: 'Bob' });
  seed.set('cfg:theme', { type: 'string', value: 'dark' });
  seed.set('cfg:limits', { type: 'hash', value: new Map([['maxclients', '10000']]) });
  seed.set('queue:jobs', { type: 'list', value: ['job-1', 'job-2'] });
}
// MOCK_SEED_DB=5 额外给 db5 放一个探针键，方便验证切库后键列表真的换了。
const seedDb = Number(process.env.MOCK_SEED_DB);
if (Number.isInteger(seedDb) && seedDb > 0 && seedDb <= 15) {
  dbStore(seedDb).set('db:' + seedDb.toString() + ':probe', { type: 'string', value: 'seeded' });
}

server.listen(PORT, '0.0.0.0', () => {
  console.log(`mock-redis 监听 0.0.0.0:${PORT}`);
});
