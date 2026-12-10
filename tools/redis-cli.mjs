// 一条命令的小客户端，用来核对 mock / 真 Redis 的状态。
// 用法：node tools/redis-cli.mjs 6379 HLEN big:hash
//       node tools/redis-cli.mjs 6379 HSCAN big:hash 0 COUNT 3
//       node tools/redis-cli.mjs 6379 LRANGE big:list 0 2
// 输出原始 RESP（带引号），够看清类型和长度，不做美化。
import net from 'node:net';

const port = Number(process.argv[2] || 6379);
const args = process.argv.slice(3);
const host = process.env.REDIS_HOST || '127.0.0.1';

const socket = net.connect({ host, port });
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
socket.on('close', () => {
  // 长回复只打印头尾，避免刷屏
  const text = buffer.length > 400 ? buffer.slice(0, 200) + ' … ' + buffer.slice(-120) : buffer;
  console.log(JSON.stringify(text));
});
socket.on('error', (err) => {
  console.error(err.message);
  process.exit(1);
});
