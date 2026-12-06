/**
 * 服务端信息解析与趋势单测。用法：node tools/verify-server.mjs
 */
import { mkdir, writeFile, readFile } from 'node:fs/promises';
import { join, dirname } from 'node:path';
import { fileURLToPath, pathToFileURL } from 'node:url';

const HERE = dirname(fileURLToPath(import.meta.url));
const ROOT = join(HERE, '..');
const OUT = join(ROOT, '.verify-server');
await mkdir(OUT, { recursive: true });

async function load(name) {
  const src = await readFile(join(ROOT, name), 'utf8');
  const target = join(OUT, name.split('/').pop().replace(/\.ets$/, '.ts'));
  await writeFile(target, src, 'utf8');
  return await import(pathToFileURL(target).href);
}

const info = await load('entry/src/main/ets/data/ServerInfo.ets');
const trendMod = await load('entry/src/main/ets/data/ServerTrend.ets');

const failures = [];
let checks = 0;
function ok(label, value) {
  checks += 1;
  if (!value) failures.push(label + ' -> expected truthy, got ' + JSON.stringify(value));
}
function eq(label, actual, expected) {
  checks += 1;
  if (actual !== expected) failures.push(label + ' -> expected ' + JSON.stringify(expected) + ' got ' + JSON.stringify(actual));
}

const sample = [
  '# Server',
  'redis_version:7.0.11',
  'redis_mode:standalone',
  'tcp_port:6379',
  'os:Linux',
  'uptime_in_seconds:86400',
  '',
  '# Clients',
  'connected_clients:3',
  '',
  '# Memory',
  'used_memory:1048576',
  'maxmemory:2097152',
  'mem_fragmentation_ratio:1.25',
  '',
  '# Stats',
  'keyspace_hits:75',
  'keyspace_misses:25',
  'instantaneous_ops_per_sec:12',
  '',
  '# Replication',
  'role:master',
  'connected_slaves:2',
  '',
  '# Persistence',
  'rdb_last_save_time:1700000000',
  'rdb_changes_since_last_save:7',
  'aof_enabled:1',
  '',
  '# Keyspace',
  'db0:keys=10,expires=2,avg_ttl=3600',
  'db1:keys=0,expires=0,avg_ttl=0',
  'db2:keys=5,expires=1,avg_ttl=120'
].join('\r\n');

const snapshot = info.parseInfo(sample);
eq('版本', snapshot.version, '7.0.11');
eq('模式', snapshot.mode, 'standalone');
eq('角色', snapshot.role, 'master');
eq('端口', snapshot.port, '6379');
eq('系统', snapshot.os, 'Linux');
eq('运行时长', snapshot.uptimeSeconds, 86400);
eq('已用内存', snapshot.usedMemory, 1048576);
eq('最大内存', snapshot.maxMemory, 2097152);
eq('碎片率', snapshot.memFragmentation, 1.25);
eq('命中数', snapshot.hits, 75);
eq('未命中数', snapshot.misses, 25);
eq('命中率', snapshot.hitRate, 0.75);
eq('连接数', snapshot.connectedClients, 3);
eq('副本数', snapshot.replicas, 2);
eq('RDB 时间', snapshot.rdbLastSave, 1700000000);
eq('RDB 待写入', snapshot.rdbChanges, 7);
ok('AOF 开启', snapshot.aofEnabled);
eq('分组数', snapshot.groups.length, 7);
eq('按组取值', snapshot.value('Stats', 'instantaneous_ops_per_sec'), '12');
eq('Keyspace 条数', snapshot.keyspaces.length, 3);
eq('Keyspace keys', snapshot.keyspaces[0].keys, 10);
eq('Keyspace expires', snapshot.keyspaces[0].expires, 2);
eq('Keyspace avg_ttl', snapshot.keyspaces[0].avgTtl, 3600);
eq('非空库折叠结果', info.visibleKeyspaces(snapshot.keyspaces).length, 2);
eq('空库计数', info.emptyKeyspaceCount(snapshot.keyspaces), 1);
// 概览展示全部逻辑库（含空库）
eq('全部库含空库', info.allKeyspaces(snapshot.keyspaces).length, 3);
eq('空库 keys 保留为 0（不折叠）', info.allKeyspaces(snapshot.keyspaces)[1].keys, 0);
eq('库号解析 db2', info.dbNumber('db2'), 2);
eq('库号解析 db0', info.dbNumber('db0'), 0);
eq('库号解析非法返回 -1', info.dbNumber('x9'), -1);
// 乱序库按库号升序
const shuffled = [info.allKeyspaces(snapshot.keyspaces)[2], snapshot.keyspaces[0], snapshot.keyspaces[1]];
const sorted = info.allKeyspaces(shuffled);
eq('排序后首库 db0', sorted[0].db, 'db0');
eq('排序后末库 db2', sorted[2].db, 'db2');

const empty = info.parseInfo('');
eq('空 INFO 不崩溃', empty.groups.length, 1);
eq('缺失指标为 -1', empty.usedMemory, -1);
eq('无命中数据时命中率为 -1', empty.hitRate, -1);
ok('未开放 INFO', info.infoBlockReason("ERR unknown command 'INFO'").includes('rename-command'));
ok('无权限 INFO', info.infoBlockReason('NOAUTH Authentication required').includes('无权'));
eq('其他错误不误判', info.infoBlockReason('ERR busy'), '');

const nodes = info.parseClusterNodes([
  'aaa 127.0.0.1:7000@17000 master,myself - 0 1700000000000 1 connected 0-5460',
  'bbb 127.0.0.1:7001@17001 master - 0 1700000000000 2 connected 5461-10922',
  'ccc 127.0.0.1:7003@17003 slave aaa 0 1700000000000 4 connected'
].join('\n'));
eq('节点数', nodes.length, 3);
eq('节点地址去掉 gossip 端口', nodes[0].address, '127.0.0.1:7000');
eq('本节点角色去掉 myself', nodes[0].role, 'master');
eq('从节点主地址', nodes[2].master, 'aaa');
eq('槽位范围', nodes[0].slots, '0-5460');

const trend = new trendMod.ServerTrend(3);
trend.push(new trendMod.TrendSample(100, 5, 1));
trend.push(new trendMod.TrendSample(200, 10, 2));
trend.push(new trendMod.TrendSample(400, 20, 3));
trend.push(new trendMod.TrendSample(800, 40, 4));
eq('固定长度', trend.size(), 3);
eq('最早样本被淘汰', trend.all()[0].memory, 200);
eq('内存比例按最大值归一', trend.ratioAt(2, 'memory'), 1);
eq('每秒命令比例', trend.ratioAt(0, 'ops'), 0.25);
trend.clear();
eq('清空后可复用', trend.size(), 0);
eq('空序列比例为 0', trend.ratioAt(0, 'memory'), 0);

console.log(`服务端信息单测：${failures.length === 0 ? '全部通过' : '失败 ' + failures.length + ' 项'}（${checks} 项断言）`);
for (const f of failures) console.log('  - ' + f);
if (failures.length > 0) process.exitCode = 1;
