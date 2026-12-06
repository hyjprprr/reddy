#!/usr/bin/env node
/**
 * mock-redis 十类样例数据的协议级验证。
 *
 * 用法：node tools/verify-mock.mjs
 *
 * 子进程起一个临时端口的真实 mock 服务，再用 mock-seed.mjs 灌数据，
 * 所有断言都走 RESP；这样 UI 上看到的每个字段都能追到服务端回复。
 */
import { spawn } from 'node:child_process';
import net from 'node:net';

const ROOT = new URL('..', import.meta.url).pathname.replace(/^\/([A-Za-z]:)/, '$1');
const PORT = 20000 + Math.floor(Math.random() * 20000);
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

function request(args) {
  return new Promise((resolve, reject) => {
    const socket = net.connect({ host: '127.0.0.1', port: PORT });
    let buffer = '';
    socket.on('connect', () => {
      const payload = '*' + args.length + '\r\n' +
        args.map((a) => '$' + Buffer.byteLength(a) + '\r\n' + a + '\r\n').join('');
      socket.write(payload);
    });
    socket.on('data', (chunk) => {
      buffer += chunk.toString('utf8');
      socket.end();
    });
    socket.on('close', () => resolve(buffer));
    socket.on('error', reject);
  });
}

function run(script, args, env = {}) {
  return new Promise((resolve, reject) => {
    const child = spawn(process.execPath, [script, ...args], {
      cwd: ROOT,
      env: { ...process.env, ...env },
      stdio: ['ignore', 'pipe', 'pipe']
    });
    let out = '';
    child.stdout.on('data', (c) => { out += c.toString('utf8'); });
    child.stderr.on('data', (c) => { out += c.toString('utf8'); });
    child.on('close', (code) => code === 0 ? resolve(out) : reject(new Error(out)));
  });
}

async function waitReady() {
  for (let i = 0; i < 30; i++) {
    try {
      if ((await request(['PING'])).includes('PONG')) return;
    } catch (err) {
      // 进程还没监听，继续等
    }
    await new Promise((resolve) => setTimeout(resolve, 50));
  }
  throw new Error('mock 服务未就绪');
}

const server = spawn(process.execPath, ['tools/mock-redis.mjs', '--port', String(PORT)], {
  cwd: ROOT,
  env: { ...process.env, MOCK_SELF_HOST: '10.0.2.2' },
  stdio: ['ignore', 'pipe', 'pipe']
});

try {
  await waitReady();
  await run('tools/mock-seed.mjs', [String(PORT)]);

  eq('JSON 键回真实模块 TYPE', (await request(['TYPE', 'demo:json'])).trim(), '+ReJSON-RL');
  ok('JSON.GET 回缩进后的服务配置', (await request(['JSON.GET', 'demo:json'])).includes('checkout-api'));
  ok('MEMORY USAGE 给 JSON 一个正数', /^:\d+/m.test(await request(['MEMORY', 'USAGE', 'demo:json'])));

  ok('hash 字段可逐项读取', (await request(['HGET', 'demo:hash', 'env'])).includes('prod'));
  const hscan = await request(['HSCAN', 'demo:hash', '0', 'COUNT', '2']);
  ok('HSCAN 遵守 COUNT 且游标未提前归零', (hscan.match(/\$[0-9]+\r\n/g) || []).length > 2 && !hscan.includes('$0\r\n*'));
  ok('HDEL 能删字段', (await request(['HDEL', 'demo:hash', 'env'])).trim() === ':1');

  const list = await request(['LRANGE', 'demo:list', '0', '-1']);
  ok('list 三条作业顺序正确', list.indexOf('job:2041') < list.indexOf('job:2042') &&
    list.indexOf('job:2042') < list.indexOf('job:2043'));
  ok('LSET 改写指定下标', (await request(['LSET', 'demo:list', '0', 'job:9000'])).trim() === '+OK');

  const set = await request(['SSCAN', 'demo:set', '0', 'COUNT', '2']);
  ok('SSCAN 遵守 COUNT', (set.match(/\$[0-9]+\r\n/g) || []).length > 2);
  ok('SREM 按成员删除', (await request(['SREM', 'demo:set', 'payments'])).trim() === ':1');

  const zset = await request(['ZRANGE', 'demo:zset', '0', '-1', 'WITHSCORES']);
  ok('zset 成员与分值成对返回', zset.includes('alice') && zset.includes('1280') &&
    zset.indexOf('dave') < zset.indexOf('720') &&
    zset.indexOf('bob') < zset.indexOf('960') &&
    zset.indexOf('carol') < zset.indexOf('1540') &&
    zset.indexOf('720') < zset.indexOf('960'));
  ok('ZINCRBY 改的是指定成员', (await request(['ZINCRBY', 'demo:zset', '5', 'dave'])).includes('725'));

  eq('stream 长度', (await request(['XLEN', 'demo:stream'])).trim(), ':3');
  const stream = await request(['XREVRANGE', 'demo:stream', '+', '-', 'COUNT', '1']);
  ok('stream 倒序首条是最新事件且字段配对正确',
    stream.includes('shipment.queued') && stream.includes('carrier') && stream.includes('sf-express'));
  ok('XINFO GROUPS 回消费组摘要', (await request(['XINFO', 'GROUPS', 'demo:stream'])).includes('fulfillment'));

  eq('bitmap 字节数', (await request(['STRLEN', 'demo:bitmap'])).trim(), ':16');
  eq('bitmap 置位数', (await request(['BITCOUNT', 'demo:bitmap'])).trim(), ':39');
  ok('SETBIT 返回旧值', (await request(['SETBIT', 'demo:bitmap', '0', '0'])).trim() === ':0');

  eq('HLL 底层字符串长度', (await request(['STRLEN', 'demo:hll'])).trim(), ':20');
  eq('HLL 估算基数', (await request(['PFCOUNT', 'demo:hll'])).trim(), ':5');

  const geo = await request(['GEOSEARCH', 'demo:geo', 'FROMMEMBER', '上海', 'BYRADIUS', '1200', 'km', 'ASC', 'WITHCOORD']);
  ok('GEO 半径查询包含上海与北京', geo.includes('上海') && geo.includes('北京'));
  ok('GEO 坐标落在合法范围且不全是 85.051128',
    geo.includes('121.47') && geo.includes('31.23') && !geo.includes('85.051128'));

  const keys = await request(['SCAN', '0']);
  ok('样例键齐全', ['demo:string', 'demo:json', 'demo:hash', 'demo:list', 'demo:set',
    'demo:zset', 'demo:stream', 'demo:bitmap', 'demo:hll', 'demo:geo']
    .every((key) => keys.includes(key)));
} finally {
  server.kill();
}

console.log('');
if (failures.length === 0) {
  console.log('mock 十类样例数据验证通过：' + checks + ' 项断言');
} else {
  console.log('失败 ' + failures.length + ' / ' + checks + '：');
  for (const failure of failures) console.log('  - ' + failure);
  process.exitCode = 1;
}
