// TLS 版测试服务端：自签名证书，用来验证「证书不被信任」的失败路径，
// 以及在域名连接时服务端实际收到的 SNI。
// 证书现场生成：openssl req -x509 ... -addext "subjectAltName=IP:10.0.2.2"
//
// 用法：
//   node tools/mock-tls.mjs [port]
//   MOCK_TLS_UPSTREAM=127.0.0.1:6382 node tools/mock-tls.mjs 6383
//
// SNI 回显：应用侧（仓颉 TLS 探针）会发 `SNI` 命令，服务端用握手时
// 收到的 servername 回复，便于端到端断言「域名连接携带 SNI」。
import tls from 'node:tls';
import net from 'node:net';
import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

const here = path.dirname(fileURLToPath(import.meta.url));
const port = Number(process.argv[2] || 6379);

const certPath = process.env.MOCK_TLS_CERT || path.join(here, 'tls/cert.pem');
const keyPath = process.env.MOCK_TLS_KEY || path.join(here, 'tls/key.pem');
const upstream = process.env.MOCK_TLS_UPSTREAM || '';

function bulk(text) {
  const body = Buffer.from(text, 'utf8');
  return Buffer.concat([Buffer.from('$' + body.length + '\r\n'), body, Buffer.from('\r\n')]);
}

const server = tls.createServer({
  key: fs.readFileSync(keyPath),
  cert: fs.readFileSync(certPath)
}, (socket) => {
  const servername = socket.servername || '';
  console.log('SNI:' + servername);

  if (upstream.length > 0) {
    const parts = upstream.split(':');
    const target = net.connect(Number(parts[1] || 6379), parts[0] || '127.0.0.1', () => {
      socket.pipe(target);
      target.pipe(socket);
    });
    target.on('error', () => socket.destroy());
    socket.on('error', () => target.destroy());
    socket.on('close', () => target.destroy());
    target.on('close', () => socket.destroy());
    return;
  }

  // 无上游时是最小 RESP 假服务端：PING 回 PONG，SNI 回握手名。
  let buffered = Buffer.alloc(0);
  socket.on('data', (chunk) => {
    buffered = Buffer.concat([buffered, chunk]);
    const text = buffered.toString('latin1');
    // 至少收到一条完整的 RESP 命令再回；否则半包会被当成未知命令。
    if (!text.includes('\r\n') || !/\$(\d+)\r\n/.test(text)) {
      return;
    }
    const match = text.match(/\$(\d+)\r\n([\s\S]*?)\r\n/);
    const command = match ? match[2].toUpperCase() : '';
    if (command === 'SNI') {
      socket.write(bulk(servername));
    } else if (command === 'PING') {
      socket.write('+PONG\r\n');
    } else if (command === 'AUTH' || command === 'SELECT' || command === 'CLIENT') {
      socket.write('+OK\r\n');
    } else {
      // HELLO/其它：快速拒绝，避免客户端一直等回复导致主线程卡死。
      socket.write('-ERR unsupported by mock-tls\r\n');
    }
    buffered = Buffer.alloc(0);
  });
  socket.on('error', () => {});
});

server.on('tlsClientError', (err) => {
  console.log('客户端证书校验失败（预期）：' + err.message);
});

server.listen(port, '0.0.0.0', () => {
  console.log('mock-tls 监听 0.0.0.0:' + port + '（自签名证书）');
});
