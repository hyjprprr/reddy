#!/usr/bin/env node
/**
 * 给 mock-redis 写入一套「像真的」样例键，覆盖值页十种类型。
 *
 * 用法：node tools/mock-seed.mjs 6380
 *
 * 为什么不在 mock-redis 进程里写死：种子数据要能随时重建，
 * 且写操作走的是真实 RESP 命令，顺带把新增命令的编码/解析路径跑一遍。
 */
import net from 'node:net';

const port = Number(process.argv[2] || 6380);
const json = JSON.stringify({
  service: 'checkout-api',
  version: '2.8.1',
  replicas: 3,
  endpoints: [
    { name: 'primary', url: 'https://api.internal/v2' },
    { name: 'replica', url: 'https://api-replica.internal/v2' }
  ],
  features: { trace: true, retry: 3, circuitBreaker: 'closed' }
}, null, 2);

const commands = [
  ['DEL', 'demo:string', 'demo:json', 'demo:hash', 'demo:list', 'demo:set', 'demo:zset',
    'demo:stream', 'demo:bitmap', 'demo:hll', 'demo:geo'],
  ['SET', 'demo:string', 'Redis 7.0.11 · 只读副本，连接超时 2s'],
  ['JSON.SET', 'demo:json', '$', json],
  ['HSET', 'demo:hash', 'name', 'checkout-api', 'env', 'prod', 'region', 'cn-east-2',
    'version', '2.8.1', 'replicas', '3', 'last_deploy', '2026-12-05T21:14:00+08:00'],
  ['RPUSH', 'demo:list', 'job:2041:index', 'job:2042:index', 'job:2043:index'],
  ['SADD', 'demo:set', 'payments', 'search', 'identity', 'recommendation', 'audit'],
  ['ZADD', 'demo:zset', '1280', 'alice', '960', 'bob', '1540', 'carol', '720', 'dave'],
  ['XADD', 'demo:stream', '*', 'event', 'checkout.created', 'order', 'SO-20261205-1842', 'amount', '268.00'],
  ['XADD', 'demo:stream', '*', 'event', 'payment.captured', 'order', 'SO-20261205-1842', 'method', 'card'],
  ['XADD', 'demo:stream', '*', 'event', 'shipment.queued', 'order', 'SO-20261205-1842', 'carrier', 'sf-express'],
  ['XGROUP', 'CREATE', 'demo:stream', 'fulfillment', '0'],
  // 6 与 0 是控制字节，触发 bitmap 判定；高位字节不能走 utf8，否则位宽会被撑大。
  ['MOCKSETBITS', 'demo:bitmap', '6', '141', '32', '19', '200', '7', '64',
    '155', '12', '88', '3', '224', '17', '42', '129', '0'],
  ['SET', 'demo:hll', 'HYLL' + String.fromCharCode(1, 2, 3, 0, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15)],
  ['PFADD', 'demo:hll', 'user:1001', 'user:1002', 'user:1003', 'user:1004', 'user:1005'],
  ['GEOADD', 'demo:geo', '121.4737', '31.2304', '上海', '116.4074', '39.9042', '北京',
    '114.0579', '22.5431', '深圳', '104.0665', '30.5723', '成都']
];

function frame(args) {
  const parts = args.map((arg) => {
    const buf = Buffer.isBuffer(arg) ? arg : Buffer.from(String(arg), 'utf8');
    return Buffer.concat([Buffer.from('$' + buf.length + '\r\n'), buf, Buffer.from('\r\n')]);
  });
  return Buffer.concat([Buffer.from('*' + args.length + '\r\n'), ...parts]);
}

const socket = net.connect({ host: '127.0.0.1', port });
socket.on('connect', () => {
  socket.write(commands.map(frame).reduce((a, b) => Buffer.concat([a, b])));
  socket.end();
});
socket.on('error', (err) => {
  console.error('种子写入失败：' + err.message);
  process.exitCode = 1;
});
socket.on('close', () => {
  if (!process.exitCode) console.log(`已向 ${port} 写入 ${commands.length} 条种子命令`);
});
