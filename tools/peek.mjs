// 直连某个节点读一个键，用来核对集群路由把键写到了哪个节点。
// 用法：node tools/peek.mjs 6380 foo
import net from 'node:net';

function request(port, args) {
  return new Promise((resolve, reject) => {
    const socket = net.connect({ host: '127.0.0.1', port });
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

const port = Number(process.argv[2]);
const key = process.argv[3] || 'foo';
request(port, ['GET', key]).then((reply) => {
  console.log('node ' + port + ' GET ' + key + ' -> ' + JSON.stringify(reply));
});
