/**
 * 连接层本地校验：握手协商 / 认证 / 选库 / 单机路由。
 *
 * 这些逻辑的正确性完全取决于「服务端返回了哪条错误」，而错误分类是纯判断。
 * 所以这里用一个假服务端把 Redis 5、requirepass、ACL、无密码却给了密码、
 * 库号越界等组合全部覆盖一遍，不必为每种情况真的起一个实例——
 * 真机验证留一条「连真 Redis 7.0.11」即可，其余靠这里。
 *
 * 用法： node --experimental-strip-types --no-warnings tools/verify-connection.mjs
 */
import { mkdir, rm, writeFile, readFile, readdir } from 'node:fs/promises';
import { join, dirname } from 'node:path';
import { fileURLToPath, pathToFileURL } from 'node:url';

const HERE = dirname(fileURLToPath(import.meta.url));
const ROOT = join(HERE, '..');
const OUT = join(ROOT, '.verify-conn');

function rewriteImports(code) {
  return code.replace(/(\bfrom\s+['"])(\.[^'"]+)(['"])/g, (whole, pre, spec, post) => {
    if (/\.[A-Za-z0-9]+$/.test(spec)) return whole;
    return pre + spec + '.ts' + post;
  });
}

async function copyTree(srcRel, dstRel) {
  const src = join(ROOT, srcRel);
  const dst = join(OUT, dstRel);
  await mkdir(dst, { recursive: true });
  for (const entry of await readdir(src, { withFileTypes: true })) {
    const childRel = join(srcRel, entry.name);
    if (entry.isDirectory()) {
      await copyTree(childRel, join(dstRel, entry.name));
      continue;
    }
    if (!entry.name.endsWith('.ets')) continue;
    await copyOne(childRel, join(dstRel, entry.name.replace(/\.ets$/, '.ts')));
  }
}

async function copyOne(srcRel, dstRel) {
  const code = await readFile(join(ROOT, srcRel), 'utf8');
  const target = join(OUT, dstRel);
  await mkdir(dirname(target), { recursive: true });
  await writeFile(target, rewriteImports(code), 'utf8');
}

const failures = [];
let checks = 0;

function eq(label, actual, expected) {
  checks += 1;
  if (actual !== expected) {
    failures.push(label + ' -> expected ' + JSON.stringify(expected) + ' got ' + JSON.stringify(actual));
  }
}

function ok(label, value) {
  checks += 1;
  if (!value) failures.push(label + ' -> expected truthy');
}

function group(name) {
  return (count, total) => {
    console.log(`  ${count === total ? 'PASS' : 'FAIL'}  ${name}  ${count}/${total}`);
  };
}

/** HELLO 的真实回复形态：RESP3 用映射。 */
function helloMap(version, proto = 3) {
  return '%3\r\n$6\r\nserver\r\n$5\r\nredis\r\n$7\r\nversion\r\n$' +
    Buffer.byteLength(version) + '\r\n' + version + '\r\n$5\r\nproto\r\n:' + proto + '\r\n';
}

const E_NOAUTH_HELLO = '-NOAUTH HELLO must be called with the client already authenticated, ' +
  'otherwise the HELLO <proto> AUTH <user> <pass> option can be used to authenticate the client ' +
  'and select the RESP protocol version at the same time\r\n';
const E_UNKNOWN_HELLO = "-ERR unknown command 'HELLO', with args beginning with: '3' \r\n";
const E_NO_PASSWORD = '-ERR Client sent AUTH, but no password is set. ' +
  'Did you mean AUTH <username> <password>?\r\n';
const E_WRONGPASS = '-WRONGPASS invalid username-password pair or user is disabled.\r\n';

async function main() {
  await rm(OUT, { recursive: true, force: true });
  await mkdir(OUT, { recursive: true });
  await writeFile(join(OUT, 'package.json'), '{"type":"module"}', 'utf8');
  await writeFile(join(OUT, 'tsconfig.json'), JSON.stringify({
    compilerOptions: {
      target: 'ES2022', module: 'ESNext', moduleResolution: 'Bundler', strict: true,
      noEmit: true, skipLibCheck: true, allowImportingTsExtensions: true, types: []
    },
    include: ['**/*.ts']
  }, null, 2), 'utf8');

  await copyTree('entry/src/main/ets/protocol/resp', 'protocol/resp');
  await copyOne('entry/src/main/ets/service/connection/ConnectionOptions.ets',
    'service/connection/ConnectionOptions.ts');
  await copyOne('entry/src/main/ets/service/connection/Handshake.ets', 'service/connection/Handshake.ts');
  await copyOne('entry/src/main/ets/service/connection/Router.ets', 'service/connection/Router.ts');
  // Router 里所有执行路径都会调 assertWritable，这个依赖也得一起拷，
  // 否则 Router.ts 会 import 一个不存在的路径（ERR_MODULE_NOT_FOUND）
  await copyOne('entry/src/main/ets/domain/policy/CommandPolicy.ets', 'domain/policy/CommandPolicy.ts');

  const mod = (rel) => import(pathToFileURL(join(OUT, rel)).href);
  const parserMod = await mod('protocol/resp/RespParser.ts');
  const optMod = await mod('service/connection/ConnectionOptions.ts');
  const hsMod = await mod('service/connection/Handshake.ts');
  const routerMod = await mod('service/connection/Router.ts');

  const { RespStreamParser, STATUS_VALUE } = parserMod;
  const { ConnectionOptions, RESP2, RESP3, RESP_AUTO } = optMod;
  const { performHandshake, HandshakeError, ERR_AUTH_REQUIRED, ERR_AUTH_FAILED,
    ERR_SELECT_FAILED, ERR_PROTOCOL, helloArgsWithoutAuth } = hsMod;
  const { StandaloneRouter, parseDbIndex, TOPO_STANDALONE } = routerMod;

  /** 把一段 RESP 文本解析成一个值；失败直接抛出，避免假服务端悄悄返回空。 */
  function parseOne(text) {
    const parser = new RespStreamParser();
    parser.push(new TextEncoder().encode(text));
    const result = parser.next();
    if (result.status !== STATUS_VALUE) {
      throw new Error('假服务端返回了无法解析的帧：' + JSON.stringify(text));
    }
    return result.value;
  }

  /** 用 handler 驱动的假服务端：记录收到的每条命令，返回 RESP 文本。 */
  async function handshake(options, handler) {
    const log = [];
    const exec = async (args) => {
      log.push(args.join(' '));
      const text = handler(args);
      if (text === null) throw new Error('假服务端未定义该命令：' + args.join(' '));
      return parseOne(text);
    };
    try {
      return { result: await performHandshake(options, exec), log, error: null };
    } catch (err) {
      return { result: null, log, error: err };
    }
  }

  function opts(host, port = 6379) {
    const o = new ConnectionOptions(host, port);
    o.clientName = 'reddy';
    return o;
  }

  /** Redis 7 无认证：HELLO / PING / SELECT / 数据命令齐备。 */
  function redis7(args) {
    const cmd = args[0].toUpperCase();
    if (cmd === 'HELLO') return helloMap('7.0.11');
    if (cmd === 'PING') return '+PONG\r\n';
    if (cmd === 'SELECT') return '+OK\r\n';
    if (cmd === 'SET') return '+OK\r\n';
    if (cmd === 'GET') return '$5\r\nhello\r\n';
    if (cmd === 'DBSIZE') return ':17\r\n';
    return '-ERR unknown command\r\n';
  }

  console.log('\nredis_easy · 连接层本地校验\n');

  // 1. HELLO 3 成功路径
  {
    const r = await handshake(opts('cache-01'), redis7);
    eq('[7.x] 协议版本', r.result.protocol, '3');
    eq('[7.x] 服务端版本', r.result.serverVersion, '7.0.11');
    eq('[7.x] 是否认证', r.result.authenticated, false);
    eq('[7.x] 首条命令', r.log[0], 'HELLO 3 SETNAME reddy');
    eq('[7.x] HELLO 成功即不再探测', r.log.length, 1);
    group('HELLO 3 成功（Redis 7 无认证）')(1, 1);
  }

  // 2. Redis 5 回落 RESP2
  {
    const r = await handshake(opts('legacy'), (args) => {
      const cmd = args[0].toUpperCase();
      if (cmd === 'HELLO') return E_UNKNOWN_HELLO;
      if (cmd === 'PING') return '+PONG\r\n';
      return null;
    });
    eq('[5.x] 回落协议', r.result.protocol, '2');
    eq('[5.x] 无版本信息', r.result.serverVersion, '');
    ok('[5.x] 回落原因被记录', r.result.notes.join('').includes('HELLO'));
    eq('[5.x] 第二条命令是探测', r.log[1], 'PING');
    group('Redis 5 无 HELLO，回落 RESP2')(1, 1);
  }

  // 3. 服务端返回 NOPROTO
  {
    const r = await handshake(opts('proto6'), (args) => {
      const cmd = args[0].toUpperCase();
      if (cmd === 'HELLO') return '-NOPROTO unsupported protocol version\r\n';
      if (cmd === 'PING') return '+PONG\r\n';
      return null;
    });
    eq('[NOPROTO] 协议', r.result.protocol, '2');
    group('服务端拒绝 RESP3（NOPROTO）')(1, 1);
  }

  // 4. 强制 RESP3 但服务端不支持 -> 必须报错，不能静默降级
  {
    const o = opts('legacy');
    o.respMode = RESP3;
    const r = await handshake(o, (args) => (args[0].toUpperCase() === 'HELLO' ? E_UNKNOWN_HELLO : null));
    eq('[强制3] 错误分类', r.error && r.error.code, ERR_PROTOCOL);
    ok('[强制3] 明确说明原因', r.error && r.error.message.includes('RESP3'));
    group('强制 RESP3 而服务端不支持时失败')(1, 1);
  }

  // 5. requirepass 且未提供密码 -> 提示需要密码，而不是「协议错误」
  {
    const r = await handshake(opts('locked'), (args) => {
      const cmd = args[0].toUpperCase();
      if (cmd === 'HELLO') return E_NOAUTH_HELLO;
      return null;
    });
    eq('[无密码] 错误分类', r.error && r.error.code, ERR_AUTH_REQUIRED);
    ok('[无密码] 不尝试 AUTH', !r.log.some((line) => line.startsWith('AUTH')));
    group('requirepass 且未填密码 -> auth_required')(1, 1);
  }

  // 6. requirepass + 密码内联在 HELLO 里
  {
    const o = opts('locked');
    o.password = 's3cret';
    const r = await handshake(o, (args) => {
      const cmd = args[0].toUpperCase();
      if (cmd === 'HELLO') return helloMap('7.2.4');
      return null;
    });
    eq('[内联认证] 首条命令', r.log[0], 'HELLO 3 AUTH default s3cret SETNAME reddy');
    eq('[内联认证] 已认证', r.result.authenticated, true);
    eq('[内联认证] 一次往返完成', r.log.length, 1);
    group('密码内联在 HELLO 中（省一次往返）')(1, 1);
  }

  // 7. 老服务端 + 密码：先回落，再单独 AUTH
  {
    const o = opts('legacy-locked');
    o.password = 's3cret';
    const r = await handshake(o, (args) => {
      const cmd = args[0].toUpperCase();
      if (cmd === 'HELLO') return E_UNKNOWN_HELLO;
      if (cmd === 'AUTH') return '+OK\r\n';
      if (cmd === 'PING') return '+PONG\r\n';
      return null;
    });
    eq('[旧服务端] 协议', r.result.protocol, '2');
    eq('[旧服务端] 认证命令', r.log[1], 'AUTH s3cret');
    eq('[旧服务端] 已认证', r.result.authenticated, true);
    group('旧服务端回落 RESP2 后单独 AUTH')(1, 1);
  }

  // 8. NOAUTH 后先认证再重试 HELLO
  {
    const o = opts('locked-6');
    o.password = 's3cret';
    let helloCount = 0;
    const r = await handshake(o, (args) => {
      const cmd = args[0].toUpperCase();
      if (cmd === 'HELLO') {
        helloCount += 1;
        return helloCount === 1 ? E_NOAUTH_HELLO : helloMap('6.2.14');
      }
      if (cmd === 'AUTH') return '+OK\r\n';
      return null;
    });
    eq('[重试] 协议', r.result.protocol, '3');
    eq('[重试] 版本', r.result.serverVersion, '6.2.14');
    eq('[重试] 重试时不再带密码', r.log[2], 'HELLO 3 SETNAME reddy');
    eq('[重试] 命令序列', r.log.join(' | '), 'HELLO 3 AUTH default s3cret SETNAME reddy | AUTH s3cret | HELLO 3 SETNAME reddy');
    group('NOAUTH 后认证并重试 HELLO')(1, 1);
  }

  // 9. 密码错误
  {
    const o = opts('locked');
    o.password = 'wrong';
    const r = await handshake(o, (args) => (args[0].toUpperCase() === 'HELLO' ? E_WRONGPASS : null));
    eq('[错密码] 错误分类', r.error && r.error.code, ERR_AUTH_FAILED);
    ok('[错密码] 带出服务端原文', r.error && r.error.message.includes('WRONGPASS'));
    group('密码错误 -> auth_failed')(1, 1);
  }

  // 10. 服务端无密码却提供了密码
  {
    const o = opts('open');
    o.password = 's3cret';
    const r = await handshake(o, (args) => (args[0].toUpperCase() === 'HELLO' ? E_NO_PASSWORD : null));
    eq('[多余密码] 错误分类', r.error && r.error.code, ERR_AUTH_FAILED);
    ok('[多余密码] 指明原因', r.error && r.error.message.includes('未启用密码'));
    group('服务端无密码但配置给了密码')(1, 1);
  }

  // 11. SELECT db
  {
    const o = opts('cache-01');
    o.db = 2;
    const r = await handshake(o, redis7);
    eq('[选库] 结果库号', r.result.db, 2);
    eq('[选库] 命令', r.log[1], 'SELECT 2');
    group('连接时 SELECT db')(1, 1);
  }

  // 12. SELECT 失败（库号越界 / 集群）
  {
    const o = opts('cluster');
    o.db = 5;
    const r = await handshake(o, (args) => {
      const cmd = args[0].toUpperCase();
      if (cmd === 'HELLO') return helloMap('7.0.11');
      if (cmd === 'SELECT') return '-ERR SELECT is not allowed in cluster mode\r\n';
      return null;
    });
    eq('[选库失败] 错误分类', r.error && r.error.code, ERR_SELECT_FAILED);
    group('SELECT 失败 -> select_failed')(1, 1);
  }

  // 13. 描述文本绝不能带密码
  {
    const o = opts('cache-01');
    o.password = 'topsecret';
    o.username = 'app';
    o.db = 3;
    const text = o.describe();
    ok('[脱敏] 不含密码', !text.includes('topsecret'));
    eq('[脱敏] 形式', text, 'redis://app@cache-01:6379/3');
    group('连接描述不含密码')(1, 1);
  }

  // 14. HELLO 参数形态
  {
    const o = opts('h');
    eq('[参数] 无凭据', o.helloArgs().join(' '), 'HELLO 3 SETNAME reddy');
    o.username = 'app';
    o.password = 'pw';
    eq('[参数] ACL 形式', o.helloArgs().join(' '), 'HELLO 3 AUTH app pw SETNAME reddy');
    eq('[参数] 重试用', helloArgsWithoutAuth(o).join(' '), 'HELLO 3 SETNAME reddy');
    group('HELLO / AUTH 参数拼装')(1, 1);
  }

  // 15. 单机路由：SELECT 跟踪
  {
    const sent = [];
    const fake = {
      execute: async (args) => {
        sent.push(args.join(' '));
        if (args[0].toUpperCase() === 'SELECT' && args[1] === '9') {
          return parseOne('-ERR DB index is out of range\r\n');
        }
        return parseOne('+OK\r\n');
      }
    };
    const router = new StandaloneRouter(fake, 0);
    eq('[路由] 拓扑', router.topology(), TOPO_STANDALONE);
    eq('[路由] 初始库', router.currentDb(), 0);

    await router.execute(['SET', 'k', 'v'], 1000);
    eq('[路由] 普通命令不改库号', router.currentDb(), 0);

    await router.execute(['SELECT', '3'], 1000);
    eq('[路由] SELECT 后跟随', router.currentDb(), 3);

    await router.execute(['SELECT', '9'], 1000);
    eq('[路由] 失败的 SELECT 不跟随', router.currentDb(), 3);

    await router.execute(['SELECT', '7'], 1000);
    eq('[路由] 再次跟随', router.currentDb(), 7);

    router.reset();
    eq('[路由] reset 不清库号', router.currentDb(), 7);
    eq('[路由] 命令按序下发', sent.length, 4);
    group('单机路由跟踪 SELECT')(1, 1);
  }

  // 16. 库号解析边界
  {
    eq('[库号] 常规', parseDbIndex('3'), 3);
    eq('[库号] 零', parseDbIndex('0'), 0);
    eq('[库号] 前导零', parseDbIndex('007'), 7);
    eq('[库号] 负数拒绝', parseDbIndex('-1'), -1);
    eq('[库号] 小数拒绝', parseDbIndex('1.0'), -1);
    eq('[库号] 十六进制拒绝', parseDbIndex('0x10'), -1);
    eq('[库号] 空串拒绝', parseDbIndex(''), -1);
    eq('[库号] 空白拒绝', parseDbIndex(' 1'), -1);
    group('库号解析边界')(8, 8);
  }

  console.log('');
  if (failures.length === 0) {
    console.log(`全部通过：${checks} 项断言`);
    if (!process.env.KEEP) await rm(OUT, { recursive: true, force: true });
    return;
  }
  console.log(`失败 ${failures.length} 项：`);
  for (const line of failures) console.log('  - ' + line);
  process.exitCode = 1;
}

main().catch((err) => {
  console.error(err);
  process.exitCode = 1;
});
