/**
 * 命令分类与确认策略单测：写命令全集、只读拦截、非写命令不误拦、
 * 三档确认策略与会话豁免。用法：node tools/verify-policy.mjs
 */
import { mkdir, writeFile, readFile } from 'node:fs/promises';
import { join, dirname } from 'node:path';
import { fileURLToPath, pathToFileURL } from 'node:url';

const HERE = dirname(fileURLToPath(import.meta.url));
const ROOT = join(HERE, '..');
const OUT = join(ROOT, '.verify-policy');
await mkdir(OUT, { recursive: true });
const src = await readFile(join(ROOT, 'entry/src/main/ets/domain/policy/CommandPolicy.ets'), 'utf8');
await writeFile(join(OUT, 'CommandPolicy.ts'), src, 'utf8');
const p = await import(pathToFileURL(join(OUT, 'CommandPolicy.ts')).href);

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

const writes = ['SET', 'set', 'SETEX', 'SETNX', 'GETSET', 'GETDEL', 'GETEX', 'MSET', 'DEL', 'UNLINK', 'EXPIRE',
  'PERSIST', 'RENAME', 'MOVE', 'COPY', 'RESTORE', 'REPLICAOF', 'SLAVEOF', 'INCR', 'DECR', 'APPEND',
  'SETRANGE', 'BITFIELD', 'BITOP', 'HSET', 'HDEL', 'HINCRBYFLOAT',
  'RPUSH', 'LPUSH', 'LSET', 'LREM', 'LTRIM', 'SADD', 'SREM', 'SMOVE', 'SPOP',
  'SINTERSTORE', 'SUNIONSTORE', 'SDIFFSTORE',
  'ZADD', 'ZINCRBY', 'ZREM', 'ZREMRANGEBYSCORE', 'ZINTERSTORE', 'ZUNIONSTORE', 'ZDIFFSTORE',
  'ZRANGESTORE', 'XADD', 'XDEL', 'XACK', 'XGROUP', 'XREADGROUP', 'PFADD', 'PFMERGE', 'GEOADD',
  'GEOSEARCHSTORE', 'EVAL', 'EVALSHA', 'FCALL', 'FLUSHDB', 'FLUSHALL', 'SHUTDOWN', 'DEBUG'];
for (const cmd of writes) ok('写命令 ' + cmd, p.isWriteCommand([cmd, 'k', 'v']));
const reads = ['GET', 'MGET', 'TYPE', 'TTL', 'PTTL', 'PTTL', 'EXPIRETIME', 'PEXPIRETIME', 'OBJECT',
  'SCAN', 'KEYS', 'HGET', 'HGETALL', 'HSCAN', 'LRANGE', 'LLEN', 'LPOS', 'SMEMBERS', 'SSCAN',
  'SMISMEMBER', 'ZRANGE', 'ZSCORE', 'ZRANGEBYLEX', 'XRANGE', 'XINFO', 'XREAD',
  'PFCOUNT', 'GEOSEARCH', 'GEOPOS', 'BITCOUNT', 'BITFIELD_RO', 'LCS', 'INFO', 'PING', 'DBSIZE',
  'CLIENT', 'HELLO', 'CONFIG', 'SCRIPT', 'FUNCTION', 'MONITOR', 'SUBSCRIBE', 'WAIT'];
for (const cmd of reads) {
  // CONFIG/GET 这类由第二个参数决定，单参数时按只读处理
  ok('读命令不误拦 ' + cmd, !p.isWriteCommand([cmd]));
}
ok('CONFIG GET 只读', !p.isWriteCommand(['CONFIG', 'GET', 'maxmemory']));
ok('CONFIG SET 写', p.isWriteCommand(['CONFIG', 'SET', 'maxmemory', '1gb']));
ok('SCRIPT EXISTS 只读', !p.isWriteCommand(['SCRIPT', 'EXISTS', 'abc']));
ok('SCRIPT FLUSH 写', p.isWriteCommand(['SCRIPT', 'FLUSH']));
ok('FUNCTION LIST 只读', !p.isWriteCommand(['FUNCTION', 'LIST']));
ok('FUNCTION LOAD 写', p.isWriteCommand(['FUNCTION', 'LOAD', 'x']));
ok('SORT 只读', !p.isWriteCommand(['SORT', 'k', 'ALPHA']));
ok('SORT STORE 写', p.isWriteCommand(['SORT', 'k', 'ALPHA', 'STORE', 'dst']));
ok('CLIENT GETNAME 只读', !p.isWriteCommand(['CLIENT', 'GETNAME']));
ok('CLIENT SETNAME 写', p.isWriteCommand(['CLIENT', 'SETNAME', 'reddy']));
ok('ACL LIST 只读', !p.isWriteCommand(['ACL', 'LIST']));
ok('ACL SETUSER 写', p.isWriteCommand(['ACL', 'SETUSER', 'u', 'on']));
ok('MEMORY STATS 只读', !p.isWriteCommand(['MEMORY', 'STATS']));
ok('MEMORY PURGE 写', p.isWriteCommand(['MEMORY', 'PURGE']));
ok('空参数不是写命令', !p.isWriteCommand([]));

const danger = ['FLUSHDB', 'FLUSHALL', 'SHUTDOWN', 'DEBUG', 'MIGRATE', 'SWAPDB', 'REPLICAOF', 'SLAVEOF'];
for (const cmd of danger) ok('高危 ' + cmd, p.isDangerousCommand([cmd]));
ok('CONFIG SET 高危', p.isDangerousCommand(['CONFIG', 'SET', 'x', 'y']));
ok('SCRIPT FLUSH 高危', p.isDangerousCommand(['SCRIPT', 'FLUSH']));
ok('FUNCTION FLUSH 高危', p.isDangerousCommand(['FUNCTION', 'FLUSH']));
ok('CONFIG REWRITE 高危', p.isDangerousCommand(['CONFIG', 'REWRITE']));
ok('DEL 非高危', !p.isDangerousCommand(['DEL', 'k']));
for (const label of ['FLUSHDB', 'FLUSHALL', 'SHUTDOWN', 'DEBUG', 'CONFIG SET', 'SCRIPT FLUSH', 'FUNCTION FLUSH']) {
  ok('高危清单包含 ' + label, p.DANGEROUS_LABELS.includes(label));
}

eq('每次确认：DEL 需确认', p.needsConfirm(['DEL', 'k'], p.CONFIRM_ALWAYS, false), true);
eq('每次确认：GET 不确认', p.needsConfirm(['GET', 'k'], p.CONFIRM_ALWAYS, false), false);
eq('仅高危：DEL 直接执行', p.needsConfirm(['DEL', 'k'], p.CONFIRM_HIGH, false), false);
eq('仅高危：FLUSHDB 需确认', p.needsConfirm(['FLUSHDB'], p.CONFIRM_HIGH, false), true);
eq('关闭确认：FLUSHALL 不确认', p.needsConfirm(['FLUSHALL'], p.CONFIRM_OFF, false), false);
eq('会话豁免优先于策略', p.needsConfirm(['FLUSHALL'], p.CONFIRM_ALWAYS, true), false);

ok('FLUSHDB 范围含库号', p.confirmScope(['FLUSHDB'], 2, 42).includes('db2') &&
  p.confirmScope(['FLUSHDB'], 2, 42).includes('42'));
ok('FLUSHALL 范围说明全库', p.confirmScope(['FLUSHALL'], 0, 42).includes('全部逻辑库'));
ok('SHUTDOWN 范围说明全局', p.confirmScope(['SHUTDOWN'], 0, 0).includes('其他使用者'));
ok('命令名大小写归一', p.commandName(['  flushdb  ']) === 'FLUSHDB');

console.log(`命令策略单测：${failures.length === 0 ? '全部通过' : '失败 ' + failures.length + ' 项'}（${checks} 项断言）`);
for (const f of failures) console.log('  - ' + f);
if (failures.length > 0) process.exitCode = 1;
