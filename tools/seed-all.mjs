/**
 * 给真 Redis 灌一套「类型全家桶」种子数据，覆盖值页所有视图类型与 JSON/YAML 格式。
 *
 * 用法：node tools/seed-all.mjs [port] [host]
 * 默认 127.0.0.1:6379。会先 FLUSHDB，再灌入约 60 个键。
 *
 * 分组与形态：
 *   type:*     Redis 九种基础类型（string/hash/list/set/zset/stream/bitmap/hll/geo）
 *   string:*   纯文本 / 紧凑 JSON / 缩进 JSON / JSON 数组 / YAML 原文 / 二进制 / 长文本
 *   config:*   hash 字段值存 JSON 字符串（json + raw 双字段）
 *   profile:*  嵌套 JSON（address 对象 + roles 数组）
 *   event:*    对象数组
 *   yamlconf:* / yamlprofile:* / yamlevent:*  hash 字段值存 YAML 原文
 *   compare:*  同 hash 内 json / yaml 两字段 A/B 对比
 *   edge:*     JSON / YAML 边界形态
 *   ttl:*      带过期时间的键
 */
import net from 'node:net';

const PORT = Number(process.argv[2] || 6379);
const HOST = process.argv[3] || '127.0.0.1';

const compactJson = JSON.stringify({
  service: 'checkout-api', version: '2.8.1', replicas: 3,
  endpoints: [{ name: 'primary', url: 'https://api.internal/v2' }],
  features: { trace: true, retry: 3 }
});
const prettyJson = JSON.stringify({
  name: 'reddy', version: '2.8.1', tags: ['redis', 'client', 'harmonyos'],
  server: { host: '10.0.2.2', port: 6379, tls: false },
  limits: { maxKeys: 1000, timeout: 2000 }
}, null, 2);
const arrayJson = JSON.stringify([
  { id: 1, name: 'alpha', ok: true },
  { id: 2, name: 'beta', ok: false },
  { id: 3, name: 'gamma', ok: true }
], null, 2);
const yamlSource = [
  '# 应用配置',
  '---',
  'name: reddy',
  'version: 2.8.1',
  'server:',
  '  host: 10.0.2.2',
  '  port: 6379',
  '  tls: false   # 本机明文',
  'tags:',
  '  - redis',
  '  - client',
  'enabled: TRUE',
  'ratio: 0.75',
  'empty: ~'
].join('\n');

const commands = [['FLUSHDB']];

// ---- 1. 九种基础类型 ----
commands.push(['SET', 'type:string', 'Redis 7.0.11 · 明文单机 · 手机端演示']);
commands.push(['HSET', 'type:hash', 'name', 'checkout-api', 'env', 'prod', 'region', 'cn-east-2', 'version', '2.8.1']);
commands.push(['RPUSH', 'type:list', 'job:2041:index', 'job:2042:index', 'job:2043:index', 'job:2044:index']);
commands.push(['SADD', 'type:set', 'payments', 'search', 'identity', 'recommendation', 'audit']);
commands.push(['ZADD', 'type:zset', '1280', 'alice', '960', 'bob', '1540', 'carol', '720', 'dave']);
commands.push(['XADD', 'type:stream', '*', 'event', 'checkout.created', 'order', 'SO-20261207-0001', 'amount', '268.00']);
commands.push(['XADD', 'type:stream', '*', 'event', 'payment.captured', 'order', 'SO-20261207-0001', 'method', 'card']);
commands.push(['XADD', 'type:stream', '*', 'event', 'shipment.queued', 'order', 'SO-20261207-0001', 'carrier', 'sf-express']);
commands.push(['SETBIT', 'type:bitmap', '6', '1', '19', '1', '32', '1', '141', '1', '200', '1']);
commands.push(['PFADD', 'type:hll', 'user:1001', 'user:1002', 'user:1003', 'user:1004', 'user:1005']);
commands.push(['GEOADD', 'type:geo', '121.4737', '31.2304', '上海', '116.4074', '39.9042', '北京',
  '114.0579', '22.5431', '深圳', '104.0665', '30.5723', '成都']);

// ---- 2. string 各种格式 ----
commands.push(['SET', 'string:plain', '这是一段普通 UTF-8 文本，用来验证文本视图与十六进制视图。']);
commands.push(['SET', 'string:json:compact', compactJson]);
commands.push(['SET', 'string:json:pretty', prettyJson]);
commands.push(['SET', 'string:json:array', arrayJson]);
commands.push(['SET', 'string:yaml', yamlSource]);
commands.push(['SET', 'string:number', '42']);
commands.push(['SET', 'string:hex', Buffer.from([0x00, 0x01, 0x06, 0x13, 0x20, 0x7f, 0x80, 0xff, 0xfe])]);
commands.push(['SET', 'string:long', '长文本行。\n'.repeat(80) + 'END']);

// ---- 3. hash 存 JSON 字段值 ----
const configJsons = {
  app: JSON.stringify({ name: 'reddy', version: '2.8.1', debug: false }, null, 2),
  redis: JSON.stringify({ host: '10.0.2.2', port: 6379, db: 0, pool: 8 }, null, 2),
  ui: JSON.stringify({ theme: 'light', fontScale: 1, dock: true }, null, 2),
  feature: JSON.stringify({ yamlView: true, jsonView: true, cluster: true }, null, 2),
  limits: JSON.stringify({ maxRows: 500, timeoutMs: 2000, retry: 3 }, null, 2)
};
for (const [name, json] of Object.entries(configJsons)) {
  commands.push(['HSET', 'config:' + name, 'json', json, 'raw', 'PLAIN_' + name.toUpperCase()]);
}
commands.push(['HSET', 'profile:01',
  'name', '张三', 'age', '28',
  'address', JSON.stringify({ city: '上海', district: '浦东', zip: '200120' }, null, 2),
  'roles', JSON.stringify(['admin', 'editor', 'viewer'], null, 2)]);
commands.push(['HSET', 'profile:02',
  'name', '李四', 'age', '31',
  'address', JSON.stringify({ city: '北京', district: '海淀', zip: '100080' }),
  'roles', JSON.stringify(['viewer'])]);

// ---- 4. event 对象数组 ----
commands.push(['HSET', 'event:01',
  'json', JSON.stringify([
    { id: 'E001', type: 'click', ts: 1765000001, user: 'alice' },
    { id: 'E002', type: 'view', ts: 1765000002, user: 'bob' },
    { id: 'E003', type: 'buy', ts: 1765000003, user: 'carol' }
  ], null, 2),
  'count', '3']);
commands.push(['SET', 'event:02', JSON.stringify([
  { event: 'deploy', status: 'ok', at: '2026-12-07T09:00:00+08:00' },
  { event: 'backup', status: 'skip', at: '2026-12-07T08:00:00+08:00' }
], null, 2)]);

// ---- 5. hash 存 YAML 原文 ----
commands.push(['HSET', 'yamlconf:app', 'yaml', yamlSource, 'note', 'YAML 原文，切 JSON 视图会现场转换']);
commands.push(['HSET', 'yamlconf:db',
  'yaml', ['---', 'host: 10.0.2.2', 'port: 6379', 'db: 0', 'pool: 8', 'tls: false'].join('\n'),
  'note', '数据库连接配置']);
commands.push(['HSET', 'yamlprofile:01',
  'yaml', ['name: 张三', 'age: 28', 'address:', '  city: 上海', '  zip: 200120',
    'roles:', '  - admin', '  - editor'].join('\n'),
  'note', 'YAML 用户资料']);
commands.push(['HSET', 'yamlevent:01',
  'yaml', ['- id: E001', '  type: click', '  ts: 1765000001', '- id: E002',
    '  type: view', '  ts: 1765000002'].join('\n'),
  'note', '顶层序列 YAML']);
commands.push(['HSET', 'yamledge:yaml',
  'doc', '---', 'comment', '# 这是一行注释', 'flowmap', '{a: 1, b: 2}',
  'flowseq', '[1, 2, 3]', 'null1', 'null', 'null2', '~', 'bool', 'FALSE',
  'block1', '|\n  行一\n  行二', 'block2', '>\n  折叠\n  文本']);

// ---- 6. json / yaml 同hash A/B 对比 ----
commands.push(['HSET', 'compare:same-data',
  'json', JSON.stringify({ name: 'reddy', version: '2.8.1', tags: ['redis', 'client'], enabled: true }, null, 2),
  'yaml', ['name: reddy', 'version: 2.8.1', 'tags:', '  - redis', '  - client', 'enabled: TRUE'].join('\n'),
  'note', '等价数据：json 字段走 JSON 视图，yaml 字段走 YAML 视图']);

// ---- 7. 边界形态 ----
commands.push(['HSET', 'edge:json',
  'object', JSON.stringify({ a: 1, b: 'two' }),
  'array', JSON.stringify([1, 2, 3]),
  'string', JSON.stringify('hello'),
  'number', JSON.stringify(42),
  'boolean', JSON.stringify(true),
  'null', JSON.stringify(null),
  'emptyObject', '{}',
  'emptyArray', '[]']);
commands.push(['SET', 'manifest:demo', JSON.stringify({
  name: 'reddy', version: '2.8.1', description: 'HarmonyOS Redis 客户端',
  author: 'hyjprprr', license: 'MIT',
  platforms: ['phone', 'tablet', '2in1'],
  deps: { yaml: '1.10.2', hvigor: 'local' },
  features: { jsonView: true, yamlView: true, treeMode: true },
  count: 12, ok: true
}, null, 2)]);

// ---- 8. TTL ----
commands.push(['SET', 'ttl:soon', '30 秒后过期', 'EX', '30']);
commands.push(['SET', 'ttl:long', '1 小时后过期', 'EX', '3600']);

function frame(args) {
  const parts = args.map((arg) => {
    const buf = Buffer.isBuffer(arg) ? arg : Buffer.from(String(arg), 'utf8');
    return Buffer.concat([Buffer.from('$' + buf.length + '\r\n'), buf, Buffer.from('\r\n')]);
  });
  return Buffer.concat([Buffer.from('*' + args.length + '\r\n'), ...parts]);
}

const socket = net.connect({ host: HOST, port: PORT });
socket.setNoDelay(true);
socket.on('connect', () => {
  socket.write(commands.map(frame).reduce((a, b) => Buffer.concat([a, b])));
  socket.end();
});
socket.on('error', (err) => {
  console.error('灌数失败：' + err.message);
  process.exitCode = 1;
});
socket.on('close', () => {
  if (!process.exitCode) console.log(`已向 ${HOST}:${PORT} 写入 ${commands.length} 条命令`);
});
