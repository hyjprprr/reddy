/**
 * 大键分页实测（4.4 / 4.5）。
 *
 * 单测只能证明命令拼对了，证明不了「10 万字段的 hash 首屏能不能秒开」。
 * 这里对真实 Redis 造 10 万字段 hash 与 5 万元素 list，用数据层自己的读取路径计时，
 * 并把每页耗时打出来——数字比「体验流畅」这种说法可验证。
 *
 * 用法： node --experimental-strip-types --no-warnings tools/bench-data.mjs [port]
 */
import { mkdir, writeFile, readFile, readdir } from 'node:fs/promises';
import { join, dirname } from 'node:path';
import { fileURLToPath, pathToFileURL } from 'node:url';
import net from 'node:net';

const HERE = dirname(fileURLToPath(import.meta.url));
const ROOT = join(HERE, '..');
const OUT = join(ROOT, '.verify-bench');
const PORT = Number(process.argv[2] || 6379);
const HASH_FIELDS = 100000;
const LIST_ITEMS = 50000;

function rewriteImports(code) {
  return code.replace(/(\bfrom\s+['"])(\.[^'"]+)(['"])/g, (whole, pre, spec, post) => {
    if (/\.[A-Za-z0-9]+$/.test(spec)) return whole;
    return pre + spec + '.ts' + post;
  });
}

async function copyTree(srcRel, dstRel) {
  const src = join(ROOT, srcRel);
  await mkdir(join(OUT, dstRel), { recursive: true });
  for (const entry of await readdir(src, { withFileTypes: true })) {
    const childRel = join(srcRel, entry.name);
    if (entry.isDirectory()) {
      await copyTree(childRel, join(dstRel, entry.name));
      continue;
    }
    if (!entry.name.endsWith('.ets')) continue;
    const code = await readFile(join(ROOT, childRel), 'utf8');
    await writeFile(join(OUT, dstRel, entry.name.replace(/\.ets$/, '.ts')), rewriteImports(code), 'utf8');
  }
}

await copyTree('entry/src/main/ets/protocol/resp', 'protocol/resp');
await copyTree('entry/src/main/ets/data', 'data');

const load = (rel) => import(pathToFileURL(join(OUT, rel)).href);
const resp = await load('protocol/resp/RespValue.ts');
const parserMod = await load('protocol/resp/RespParser.ts');
const encoderMod = await load('protocol/resp/RespEncoder.ts');
const types = await load('data/DataTypes.ts');
const regMod = await load('data/HandlerRegistry.ts');
const metaMod = await load('data/KeyMetaReader.ts');
const readerMod = await load('data/ValueReader.ts');

const { RespErrorReply, RespInteger } = resp;
const { PageRequest } = types;

/** 极简客户端：只做「批量写出、按序收回」，够用来造数据与计时。 */
class Client {
  constructor(socket) {
    this.socket = socket;
    this.parser = new parserMod.RespStreamParser();
    this.waiters = [];
    this.errors = [];
  }

  static connect(port) {
    return new Promise((resolve, reject) => {
      const socket = net.connect(port, '127.0.0.1');
      const client = new Client(socket);
      socket.on('connect', () => resolve(client));
      socket.on('error', reject);
      socket.on('data', (chunk) => client.onData(chunk));
    });
  }

  onData(chunk) {
    this.parser.push(new Uint8Array(chunk));
    for (;;) {
      const result = this.parser.next();
      if (result.status === 'need-more') return;
      if (result.status === 'error') {
        this.errors.push(result.message);
        return;
      }
      const waiter = this.waiters.shift();
      if (!waiter) {
        this.errors.push('收到未预期的回复');
        return;
      }
      waiter(result.value);
    }
  }

  send(commands) {
    const replies = commands.map((args) => new Promise((resolve) => this.waiters.push(resolve)));
    const payload = Buffer.concat(commands.map((args) => Buffer.from(encoderMod.encodeCommand(args))));
    this.socket.write(payload);
    return Promise.all(replies);
  }

  async one(args) {
    const [reply] = await this.send([args]);
    return reply;
  }

  /** 与 ValueReader / ValueWriter 需要的执行能力对齐。 */
  executeBatch(commands) {
    return this.send(commands);
  }

  execute(args) {
    return this.one(args);
  }

  close() {
    this.socket.destroy();
  }
}

let checks = 0;
const failures = [];
function ok(label, pass, detail) {
  checks += 1;
  if (!pass) failures.push(label + (detail ? ' -> ' + detail : ''));
  console.log(`  ${pass ? 'PASS' : 'FAIL'}  ${label}${detail ? '  ' + detail : ''}`);
}

function ms(start) {
  return Math.round((performance.now() - start) * 10) / 10;
}

const hashKey = 'redis_easy:bench:hash';
const listKey = 'redis_easy:bench:list';

const client = await Client.connect(PORT);
const pong = await client.one(['PING']);
ok('连接 Redis:' + PORT, pong.kind === 'simple', 'reply=' + pong.kind);

try {
  await client.send([['DEL', hashKey], ['DEL', listKey]]);

  console.log('\n造数据：hash ' + HASH_FIELDS + ' 字段 / list ' + LIST_ITEMS + ' 元素');
  let seedStart = performance.now();
  for (let i = 0; i < HASH_FIELDS; i += 1000) {
    const batch = [];
    for (let j = i; j < Math.min(i + 1000, HASH_FIELDS); j++) {
      batch.push(['HSET', hashKey, 'field:' + j, 'value-' + j]);
    }
    await client.send(batch);
  }
  for (let i = 0; i < LIST_ITEMS; i += 1000) {
    const batch = [];
    batch.push(['RPUSH', listKey]);
    for (let j = i; j < Math.min(i + 1000, LIST_ITEMS); j++) {
      batch[batch.length - 1].push('item-' + j);
    }
    await client.send(batch);
  }
  const seedMs = ms(seedStart);
  console.log('  用时 ' + seedMs + ' ms');

  const registry = new regMod.HandlerRegistry(false);
  const reader = new readerMod.ValueReader(client, registry);

  async function metaOf(key) {
    const plan1 = metaMod.KeyMetaReader.phaseOnePlan([key]);
    const replies1 = await client.send(plan1.commands());
    const metas = metaMod.KeyMetaReader.decodePhaseOne(plan1, replies1, [key]);
    const plan2 = metaMod.KeyMetaReader.phaseTwoPlan(metas, registry);
    if (plan2.commands().length > 0) {
      const replies2 = await client.send(plan2.commands());
      metaMod.KeyMetaReader.decodePhaseTwo(plan2, replies2, metas, registry);
    }
    return metas[0];
  }

  // ---- hash 10 万字段 ----
  console.log('\nhash 分页（HSCAN COUNT 100）');
  const hashMeta = await metaOf(hashKey);
  ok('HLEN 读数', hashMeta.size === HASH_FIELDS, 'size=' + hashMeta.size + ' source=' + hashMeta.sizeSource);

  let t = performance.now();
  let page = await reader.read(hashMeta, PageRequest.first(100), '');
  const firstMs = ms(t);
  ok('首屏一批', page.rows.length > 0 && page.rows.length <= 200,
    page.rows.length + ' 行 / ' + firstMs + ' ms');
  ok('首屏在 300 ms 内', firstMs < 300, firstMs + ' ms');

  const seen = new Set();
  for (const row of page.rows) seen.add(row.id);
  let pages = 1;
  const pageCosts = [];
  while (page.hasMore && pages < 60) {
    const next = PageRequest.first(100);
    next.cursor = page.cursor;
    t = performance.now();
    page = await reader.read(hashMeta, next, '');
    pageCosts.push(ms(t));
    for (const row of page.rows) seen.add(row.id);
    pages += 1;
  }
  const avg = pageCosts.length > 0
    ? Math.round(pageCosts.reduce((a, b) => a + b, 0) / pageCosts.length * 10) / 10 : 0;
  ok('游标可持续翻页', pages > 5, pages + ' 批，累计 ' + seen.size + ' 个不重复字段');
  ok('单批平均耗时 < 100 ms', avg < 100, avg + ' ms（最大 ' + Math.max(...pageCosts) + ' ms）');
  ok('去重后字段数不超过总量', seen.size <= HASH_FIELDS, seen.size + ' / ' + HASH_FIELDS);

  // ---- list 5 万元素 ----
  console.log('\nlist 区间分页（LRANGE）');
  const listMeta = await metaOf(listKey);
  ok('LLEN 读数', listMeta.size === LIST_ITEMS, 'size=' + listMeta.size + ' source=' + listMeta.sizeSource);

  t = performance.now();
  const head = await reader.read(listMeta, PageRequest.first(100), '');
  const headMs = ms(t);
  ok('首屏 100 条', head.rows.length === 100, head.rows.length + ' 行 / ' + headMs + ' ms');
  ok('首行内容正确', head.rows[0].cells[1] === 'item-0', head.rows[0].cells[1]);

  const midPage = PageRequest.first(100);
  midPage.offset = 25000;
  t = performance.now();
  const mid = await reader.read(listMeta, midPage, '');
  const midMs = ms(t);
  ok('中部区间定位', mid.rows.length === 100 && mid.rows[0].cells[1] === 'item-25000',
    mid.rows[0].cells[1] + ' / ' + midMs + ' ms');
  ok('中部区间 < 100 ms', midMs < 100, midMs + ' ms');

  const tailPage = PageRequest.first(100);
  tailPage.offset = LIST_ITEMS - 50;
  const tail = await reader.read(listMeta, tailPage, '');
  ok('尾部不足一页', tail.rows.length === 50 && !tail.hasMore, tail.rows.length + ' 行，hasMore=' + tail.hasMore);

  // ---- 清理 ----
  const removed = await client.send([['DEL', hashKey], ['DEL', listKey]]);
  const total = removed.reduce((sum, r) => sum + (r instanceof RespInteger ? r.value : 0), 0);
  ok('清理自建键', total === 2, '删除 ' + total + ' 个');
} catch (err) {
  failures.push('异常：' + err.message);
  if (err instanceof RespErrorReply) console.error(err.message);
} finally {
  client.close();
}

console.log('');
if (failures.length > 0) {
  console.log(`FAILED  ${checks - failures.length}/${checks}`);
  for (const f of failures) console.log('  - ' + f);
  process.exitCode = 1;
} else {
  console.log(`PASS  ${checks}/${checks} 检查`);
}
