// TLS 错误文案单测：证书类、超时、未知三类必须给出不同且可操作的结论。
// 顺带钉住「底层只回 SSL is null 时不要把它甩给用户」这条约定。
// 与其他单测一致：把 .ets 抄成 .ts 再 import（Node 的类型剥离只认 .ts）。
import { mkdir, writeFile, readFile } from 'node:fs/promises';
import { join, dirname } from 'node:path';
import { fileURLToPath, pathToFileURL } from 'node:url';

const HERE = dirname(fileURLToPath(import.meta.url));
const ROOT = join(HERE, '..');
const OUT = join(ROOT, '.verify-tls');

await mkdir(OUT, { recursive: true });
const SRC = 'entry/src/main/ets/protocol/transport/TlsErrors.ets';
await writeFile(join(OUT, 'TlsErrors.ts'), await readFile(join(ROOT, SRC), 'utf8'), 'utf8');
const { tlsErrorText } = await import(pathToFileURL(join(OUT, 'TlsErrors.ts')).href);

let passed = 0;
let failed = 0;

function check(name, condition, detail) {
  if (condition) {
    passed += 1;
  } else {
    failed += 1;
    console.log('FAIL ' + name + (detail ? ' → ' + detail : ''));
  }
}

const certBase = 'TLS 握手失败：证书校验不通过（自签名 / 主机名不匹配 / 证书链不完整）';

// 1. 空错误
check('null 给未知错误', tlsErrorText(null) === 'TLS 连接失败：未知错误', tlsErrorText(null));
check('undefined 给未知错误', tlsErrorText(undefined) === 'TLS 连接失败：未知错误');

// 2. 证书类：带 cert 细节时附原文
const peer = tlsErrorText({ message: 'SSL peer certificate or SSH remote key was not OK' });
check('peer certificate 归类为证书失败', peer.startsWith(certBase), peer);
check('peer certificate 保留原文', peer.includes('SSL peer certificate'), peer);

const zhCert = tlsErrorText({ message: '证书已过期' });
check('中文证书错误同样归类', zhCert.startsWith(certBase), zhCert);
check('中文证书错误保留原文', zhCert.includes('证书已过期'), zhCert);

// 3. 只回一句 SSL is null：归类但不把内部话术甩给用户
const bare = tlsErrorText({ message: 'SSL is null' });
check('SSL is null 归类为证书失败', bare === certBase, bare);
check('SSL is null 不出现内部文案', !bare.includes('is null'), bare);
check('SSL is null 不带分隔符尾巴', !bare.endsWith(' ·'), bare);

// 4. 超时
const timeout = tlsErrorText({ message: 'connect timeout 5000ms' });
check('超时给单独文案', timeout === 'TLS 连接超时：确认端口是 TLS 端口（rediss://）且网络可达', timeout);
const zhTimeout = tlsErrorText({ message: '连接超时' });
check('中文超时也走超时文案', zhTimeout.startsWith('TLS 连接超时'), zhTimeout);
check('超时不被判成证书问题', !zhTimeout.includes('证书'), zhTimeout);

// 5. 其它失败原样带出
const other = tlsErrorText({ message: 'Connection refused' });
check('其它失败前缀正确', other === 'TLS 连接失败：Connection refused', other);

// 6. 空 message
const emptyMsg = tlsErrorText({ message: '' });
check('空 message 兜底为网络错误', emptyMsg === 'TLS 连接失败：网络错误', emptyMsg);

console.log(`verify-tls: ${passed}/${passed + failed} passed`);
if (failed > 0) {
  process.exit(1);
}
