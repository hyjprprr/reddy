// TLS 版假 Redis：只用来自签名证书把「证书不被信任」的失败路径跑出来。
// 证书由 `openssl req -x509 ... -addext "subjectAltName=IP:10.0.2.2"` 现场生成，
// 设备上没有任何 CA 签过它，所以握手必须失败——这正是要验证的那条路。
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
const server = tls.createServer({
  key: fs.readFileSync(keyPath),
  cert: fs.readFileSync(certPath)
}, (socket) => {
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
  // 真跑起来的话就是个只会回 PONG 的假服务端；证书不被信任时握手就到不了这里
  socket.on('data', () => socket.write('+PONG\r\n'));
  socket.on('error', () => {});
});

server.on('tlsClientError', (err) => {
  console.log('客户端证书校验失败（预期）：' + err.message);
});

server.listen(port, '0.0.0.0', () => {
  console.log('mock-tls 监听 0.0.0.0:' + port + '（自签名证书）');
});
