// 给 mock / 真 Redis 造大键，用于 10.2（大键与大集合无 ANR）实测。
//
// 用法：node tools/seed-big.mjs [port] [host]
// 默认 127.0.0.1:6379。
//
// 造出来的是三类最容易把 UI 拖死的形态：
//   big:text   460 KB 单值——考验值视图的截断与行渲染
//   big:hash   10 万字段——考验 HSCAN 分页与列表虚拟化
//   big:list   5 万元素——考验 LRANGE 区间取数与滚动加载
import net from 'node:net';

const PORT = Number(process.argv[2] || 6379);
const HOST = process.argv[3] || '127.0.0.1';

const HASH_FIELDS = 100000;
const LIST_ITEMS = 50000;
const TEXT_BYTES = 460 * 1024;
const BATCH = 500;

function encode(args) {
  let out = '*' + args.length + '\r\n';
  for (const arg of args) {
    const s = String(arg);
    out += '$' + Buffer.byteLength(s) + '\r\n' + s + '\r\n';
  }
  return out;
}

const socket = net.connect({ host: HOST, port: PORT });
socket.setNoDelay(true);
let pending = 0;
let failed = 0;
let buffer = '';
let waiters = [];

socket.on('data', (chunk) => {
  buffer += chunk.toString('utf8');
  // 只关心「有没有报错」，这里做最简计数：每个顶层回复吃掉一个 pending
  let consumed = 0;
  let i = 0;
  while (i < buffer.length) {
    const nl = buffer.indexOf('\r\n', i);
    if (nl < 0) { break; }
    const head = buffer[i];
    i = nl + 2;
    if (head === '-' || head === '+' || head === ':') {
      if (head === '-') { failed += 1; }
    } else if (head === '$') {
      const len = Number(buffer.slice(0, nl).slice(1));
      if (len >= 0) {
        if (i + len + 2 > buffer.length) { i = buffer.length; break; }
        i += len + 2;
      }
    } else if (head === '*') {
      // 本脚本不会收到数组回复
    }
    consumed += 1;
  }
  if (consumed > 0) {
    buffer = buffer.slice(i);
    pending -= consumed;
  }
  if (pending <= 0) {
    for (const w of waiters.splice(0)) { w(); }
  }
});

socket.on('error', (err) => {
  console.error('连接出错：' + err.message);
  process.exit(1);
});

function drain() {
  return new Promise((resolve) => {
    if (pending <= 0) { resolve(); return; }
    waiters.push(resolve);
  });
}

function send(args) {
  pending += 1;
  socket.write(encode(args));
}

async function main() {
  await new Promise((resolve) => socket.once('connect', resolve));

  // 460 KB 单值：长行会让「按行折行」的实现卡顿，所以刻意做成多行
  const line = 'x'.repeat(220);
  const lines = Math.ceil(TEXT_BYTES / (line.length + 1));
  const text = Array.from({ length: lines }, (_, i) => line.slice(0, -6) + String(i).padStart(6, '0')).join('\n');
  send(['SET', 'big:text', text]);
  await drain();
  console.log('big:text  ' + Buffer.byteLength(text) + ' B');

  // 10 万字段 hash：HSET 批量喂，单批 500 字段
  for (let i = 0; i < HASH_FIELDS; i += BATCH) {
    const args = ['HSET', 'big:hash'];
    for (let j = i; j < Math.min(i + BATCH, HASH_FIELDS); j += 1) {
      args.push('field' + String(j).padStart(6, '0'), 'value-' + j);
    }
    send(args);
    if (pending > 40) { await drain(); }
  }
  await drain();
  console.log('big:hash  ' + HASH_FIELDS + ' 字段');

  // 5 万元素 list：RPUSH 批量喂
  for (let i = 0; i < LIST_ITEMS; i += BATCH) {
    const args = ['RPUSH', 'big:list'];
    for (let j = i; j < Math.min(i + BATCH, LIST_ITEMS); j += 1) {
      args.push('item-' + String(j).padStart(6, '0'));
    }
    send(args);
    if (pending > 40) { await drain(); }
  }
  await drain();
  console.log('big:list  ' + LIST_ITEMS + ' 元素');

  if (failed > 0) { console.error('有 ' + failed + ' 条命令返回错误'); }
  socket.end();
}

main().catch((err) => {
  console.error(err.message);
  process.exit(1);
});
