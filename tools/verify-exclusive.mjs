/**
 * 独占连接的本地校验：命令白名单、推送帧解析、队列对「无槽位回复」的容忍。
 *
 * 订阅无法在本地起一个真 Redis 来测（设备端已经端到端验过），但最容易出错的三处
 * 都可以脱离 socket 验证：哪些命令算独占、message/pmessage 的字段位置、
 * 以及普通连接收到无槽位回复时会不会静默掩盖协议错位。
 *
 * 用法： node --experimental-strip-types --no-warnings tools/verify-exclusive.mjs
 */
import { mkdir, rm, writeFile, readFile, readdir } from 'node:fs/promises';
import { join, dirname } from 'node:path';
import { fileURLToPath, pathToFileURL } from 'node:url';

const HERE = dirname(fileURLToPath(import.meta.url));
const ROOT = join(HERE, '..');
const OUT = join(ROOT, '.verify-exclusive');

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
  if (!value) failures.push(label + ' -> expected truthy, got ' + JSON.stringify(value));
}

function group(name) {
  return (count, total) => {
    console.log(`  ${count === total ? 'PASS' : 'FAIL'}  ${name}  ${count}/${total}`);
  };
}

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
  await copyOne('entry/src/main/ets/service/connection/CommandQueue.ets',
    'service/connection/CommandQueue.ts');
  await copyOne('entry/src/main/ets/service/connection/ExclusiveCommand.ets',
    'service/connection/ExclusiveCommand.ts');

  const mod = (rel) => import(pathToFileURL(join(OUT, rel)).href);
  const resp = await mod('protocol/resp/RespValue.ts');
  const exclusiveMod = await mod('service/connection/ExclusiveCommand.ts');
  const queueMod = await mod('service/connection/CommandQueue.ts');

  const { RespBulk, RespArray, RespPush, RespSimple } = resp;
  const { isExclusiveCommand, parsePushFrame } = exclusiveMod;
  const { CommandQueue } = queueMod;

  const encoder = new TextEncoder();
  const bulk = (s) => new RespBulk(encoder.encode(s));
  const simple = (s) => new RespSimple(s);
  const array = (...items) => new RespArray(items);
  const push = (...items) => new RespPush(items);

  // 1. 白名单
  {
    ok('[SUBSCRIBE]', isExclusiveCommand(['SUBSCRIBE', 'news']));
    ok('[小写 subscribe]', isExclusiveCommand(['subscribe', 'news']));
    ok('[MONITOR]', isExclusiveCommand(['MONITOR']));
    ok('[BLPOP]', isExclusiveCommand(['BLPOP', 'q', '1']));
    ok('[XREAD 不算]', !isExclusiveCommand(['XREAD', 'COUNT', '1', 'STREAMS', 's', '0']));
    ok('[PING 不算]', !isExclusiveCommand(['PING']));
    ok('[空参数不算]', !isExclusiveCommand([]));
    group('独占命令白名单')(7, 7);
  }

  // 2. 推送帧解析
  {
    const resp3 = parsePushFrame(push(bulk('message'), bulk('news'), bulk('hello')));
    eq('[RESP3 message] channel', resp3.channel, 'news');
    eq('[RESP3 message] payload', resp3.payload, 'hello');
    eq('[RESP3 message] kind', resp3.kind, 'message');

    const resp2 = parsePushFrame(array(bulk('message'), bulk('news'), bulk('hi')));
    eq('[RESP2 数组 message] payload', resp2.payload, 'hi');

    const pattern = parsePushFrame(array(bulk('pmessage'), bulk('news.*'), bulk('news.tech'), bulk('x')));
    eq('[pmessage] 频道取第 3 项而不是模式', pattern.channel, 'news.tech');
    eq('[pmessage] payload', pattern.payload, 'x');

    eq('[subscribe 确认不算消息]', parsePushFrame(array(bulk('subscribe'), bulk('news'), bulk(1))), null);
    eq('[普通 bulk 不算消息]', parsePushFrame(bulk('PONG')), null);
    eq('[字段不足不算消息]', parsePushFrame(array(bulk('message'), bulk('news'))), null);
    group('推送帧解析')(8, 8);
  }

  // 3. 队列对无槽位回复的处理
  {
    const strict = new CommandQueue(async () => {});
    // 没有槽位却收到一个数组：普通连接必须判死，否则下一条命令会认领别人的回复
    strict.accept(array(bulk('message'), bulk('c'), bulk('x')));
    const message = await strict.execute(['PING'], 50).then(() => '', (err) => err.message);
    ok('[严格模式] 无槽位回复后连接失效', message.indexOf('连接已失效') >= 0);
    group('普通连接不吞无槽位回复')(1, 1);
  }

  {
    const loose = new CommandQueue(async () => {
      setTimeout(() => loose.accept(simple('PONG')), 0);
    });
    const seen = [];
    loose.onPush((value) => seen.push(value));
    loose.allowStrayReplies();
    // 订阅确认在 RESP2 下是普通数组，没有槽位；独占连接应把它交给推送回调而不是判死
    loose.accept(array(bulk('subscribe'), bulk('c'), bulk(1)));
    loose.accept(array(bulk('message'), bulk('c'), bulk('hi')));
    eq('[独占模式] 两帧都交给推送回调', seen.length, 2);
    const pong = await loose.execute(['PING'], 500);
    eq('[独占模式] 后续命令仍可配对', pong.kind, 'simple');
    group('独占连接容忍无槽位帧')(2, 2);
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
