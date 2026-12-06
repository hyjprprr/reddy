/**
 * 数据层单测：十类结构的命令拼装、回复解码、类型分派与写入失败的三条分支。
 *
 * 这一层全是纯逻辑，没有网络也没有 UI，适合把边界一次性钉死：
 * RESP2 与 RESP3 的 WITHSCORES 形状差异、HSCAN 的游标、TTL 的 -1/-2、
 * 只读模式与 WRONGTYPE 的区分。这些在真机上要复现得先造数据、再造故障，成本高到不会做。
 *
 * 用法： node --experimental-strip-types --no-warnings tools/verify-data.mjs
 */
import { mkdir, writeFile, readFile, readdir } from 'node:fs/promises';
import { join, dirname } from 'node:path';
import { fileURLToPath, pathToFileURL } from 'node:url';

const HERE = dirname(fileURLToPath(import.meta.url));
const ROOT = join(HERE, '..');
const OUT = join(ROOT, '.verify-data');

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
    const code = await readFile(join(ROOT, childRel), 'utf8');
    const target = join(OUT, dstRel, entry.name.replace(/\.ets$/, '.ts'));
    await writeFile(target, rewriteImports(code), 'utf8');
  }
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

function near(label, actual, expected, tolerance) {
  checks += 1;
  if (!(Math.abs(actual - expected) <= tolerance)) {
    failures.push(label + ' -> expected ~' + expected + ' got ' + actual);
  }
}

function group(name) {
  return (count, total) => {
    console.log(`  ${count === total ? 'PASS' : 'FAIL'}  ${name}  ${count}/${total}`);
  };
}

await copyTree('entry/src/main/ets/protocol/resp', 'protocol/resp');
await copyTree('entry/src/main/ets/data', 'data');
// StringHandler 现在用 format/Limits 的 truncationHint 统一截断文案，拷贝清单要跟上
await copyTree('entry/src/main/ets/format', 'format');

const load = (rel) => import(pathToFileURL(join(OUT, rel)).href);

const resp = await load('protocol/resp/RespValue.ts');
const types = await load('data/DataTypes.ts');
const detect = await load('data/Detect.ts');
const read = await load('data/RespRead.ts');
const metaMod = await load('data/KeyMetaReader.ts');
const regMod = await load('data/HandlerRegistry.ts');
const readerMod = await load('data/ValueReader.ts');
const writerMod = await load('data/ValueWriter.ts');
const stringMod = await load('data/handlers/StringHandler.ts');
const hashMod = await load('data/handlers/HashHandler.ts');
const listMod = await load('data/handlers/ListHandler.ts');
const setMod = await load('data/handlers/SetHandler.ts');
const zsetMod = await load('data/handlers/ZsetHandler.ts');
const streamMod = await load('data/handlers/StreamHandler.ts');
const bitmapMod = await load('data/handlers/BitmapHandler.ts');
const editMod = await load('data/ValueEdit.ts');
const actionsMod = await load('data/ValueActions.ts');

const { RespBulk, RespSimple, RespErrorReply, RespInteger, RespArray, RespMap, RespMapEntry, RespPush } = resp;
const { PageRequest } = types;

// ---- RESP 构造小工具 -------------------------------------------------------
const B = (text) => new RespBulk(new TextEncoder().encode(text));
const RAW = (bytes) => new RespBulk(new Uint8Array(bytes));
const I = (n) => new RespInteger(n, String(n));
const A = (...items) => new RespArray(items);
const S = (text) => new RespSimple(text);
const ERR = (text) => new RespErrorReply(text);
const MAP = (pairs) => new RespMap(pairs.map((p) => new RespMapEntry(p[0], p[1])));

const page = (limit, extra = {}) => Object.assign(PageRequest.first(limit), extra);
/** 用真 WriteOp 构造写入参数，避免字段名写错时被静默当成空值。 */
const wo = (o) => Object.assign(new types.WriteOp(o.kind, o.key), o);
const joined = (commands) => commands.map((c) => c.join(' '));

// ---- 1. 类型分派 -----------------------------------------------------------
{
  const g = group('十类键命中正确 handler');
  const reg = new regMod.HandlerRegistry(true);
  const empty = new regMod.TypeSample();
  const head = (text) => {
    const s = new regMod.TypeSample();
    s.headBytes = new TextEncoder().encode(text);
    return s;
  };
  const headBytes = (bytes) => {
    const s = new regMod.TypeSample();
    s.headBytes = new Uint8Array(bytes);
    return s;
  };
  eq('string', reg.resolve('string', 'embstr', head('hello'), '').id(), 'string');
  eq('hash', reg.resolve('hash', 'listpack', empty, '').id(), 'hash');
  eq('list', reg.resolve('list', 'quicklist', empty, '').id(), 'list');
  eq('set', reg.resolve('set', 'hashtable', empty, '').id(), 'set');
  eq('zset', reg.resolve('zset', 'listpack', empty, '').id(), 'zset');
  eq('stream', reg.resolve('stream', 'stream', empty, '').id(), 'stream');
  eq('hll 认 HYLL 魔数', reg.resolve('string', 'raw', head('HYLLxxxx'), '').id(), 'hll');
  eq('bitmap 认控制字节', reg.resolve('string', 'raw', head('\u0000\u0001'), '').id(), 'bitmap');
  eq('bitmap 认非法 UTF-8 起始续字节不匹配', reg.resolve('string', 'raw', headBytes([0xdb, 0x6d, 0x0d, 0x0a]), '').id(), 'bitmap');
  eq('bitmap 认孤立续字节', reg.resolve('string', 'raw', headBytes([0x80, 0x41]), '').id(), 'bitmap');
  eq('bitmap 认 overlong 编码', reg.resolve('string', 'raw', headBytes([0xc0, 0xaf]), '').id(), 'bitmap');
  eq('合法中文不算二进制', reg.resolve('string', 'raw', head('中文值'), '').id(), 'string');
  eq('合法 emoji 四字节不算二进制', reg.resolve('string', 'raw', head('🙂ok'), '').id(), 'string');
  eq('末尾截断的多字节不算二进制', reg.resolve('string', 'raw', headBytes([0xe4, 0xb8]), '').id(), 'string');
  eq('geo 显式入口', reg.byId('geo').id(), 'geo');
  eq('json 模块存在', reg.resolve('ReJSON-RL', 'raw', empty, '').id(), 'json');
  eq('json 模块缺失降级', new regMod.HandlerRegistry(false).resolve('ReJSON-RL', 'raw', empty, '').id(), 'unknown');
  eq('手动覆盖优先于魔数', reg.resolve('string', 'raw', head('HYLLxxxx'), 'string').id(), 'string');
  eq('未知类型兜底', reg.resolve('mymodule-type', '', empty, '').id(), 'unknown');
  ok('空样本不误判为 HLL', reg.resolve('string', 'embstr', empty, '').id() === 'string');
  g(22, 22);
}

// ---- 2. 体积命令 -----------------------------------------------------------
{
  const g = group('体积估算使用低成本命令');
  const reg = new regMod.HandlerRegistry(true);
  const sizeOf = (id, key = 'k') => reg.byId(id).sizeCommand(key).join(' ');
  eq('string', sizeOf('string'), 'STRLEN k');
  eq('bitmap', sizeOf('bitmap'), 'STRLEN k');
  eq('hll', sizeOf('hll'), 'STRLEN k');
  eq('hash', sizeOf('hash'), 'HLEN k');
  eq('list', sizeOf('list'), 'LLEN k');
  eq('set', sizeOf('set'), 'SCARD k');
  eq('zset', sizeOf('zset'), 'ZCARD k');
  eq('geo', sizeOf('geo'), 'ZCARD k');
  eq('stream', sizeOf('stream'), 'XLEN k');
  eq('json', sizeOf('json'), 'MEMORY USAGE k');
  eq('string 体积含义为字节', reg.byId('string').sizeKind(), 'bytes');
  eq('hash 体积含义为个数', reg.byId('hash').sizeKind(), 'count');
  g(12, 12);
}

// ---- 3. string / json ------------------------------------------------------
{
  const g = group('string 读写');
  const h = new stringMod.StringHandler();
  eq('读取用 STRLEN + GETRANGE', joined(h.readPlan('k', page(100))).join(' | '),
    'STRLEN k | GETRANGE k 0 99');
  const view = h.decode([I(500), B('hello')], page(100));
  eq('总数来自 STRLEN', view.total, 500);
  eq('正文来自 GETRANGE', view.text, 'hello');
  eq('还有更多', view.hasMore, true);
  ok('截断提示含总字节', view.note.includes('500'));
  const short = h.decode([I(3), B('abc')], page(100));
  eq('短值不提示截断', short.hasMore, false);
  eq('SET 写入', joined(h.writePlan(wo({ kind: 'set', key: 'k', value: 'v' })))[0], 'SET k v');
  eq('EXPIRE', joined(h.writePlan(wo({ kind: 'ttl', key: 'k', ttlSeconds: 60 })))[0], 'EXPIRE k 60');
  eq('PERSIST', joined(h.writePlan(wo({ kind: 'ttl', key: 'k', ttlSeconds: 0 })))[0], 'PERSIST k');
  eq('不支持的操作返回空', h.writePlan(wo({ kind: 'add', key: 'k' })).length, 0);
  const errored = h.decode([ERR('WRONGTYPE bad'), B('')], page(10));
  ok('读取错误原文回传', errored.note.includes('WRONGTYPE'));
  g(11, 11);

  const g2 = group('json 读写');
  const j = new stringMod.JsonHandler();
  eq('读取 JSON.GET', joined(j.readPlan('j', page(10)))[0], 'JSON.GET j');
  const jv = j.decode([B('{"a":1}')], page(10));
  ok('格式化后带换行', jv.text.includes('\n'));
  ok('格式化失败不丢内容', j.decode([B('not-json')], page(10)).text === 'not-json');
  eq('JSON.SET 用根路径', joined(j.writePlan(wo({ kind: 'set', key: 'j', value: '{}' })))[0], 'JSON.SET j $ {}');
  g2(4, 4);
}

// ---- 4. hash ---------------------------------------------------------------
{
  const g = group('hash 分页与增删');
  const h = new hashMod.HashHandler();
  const plan = joined(h.readPlan('h', page(50, { match: 'a*' })));
  eq('HLEN + HSCAN 带 MATCH', plan.join(' | '), 'HLEN h | HSCAN h 0 COUNT 50 MATCH a*');
  const view = h.decode([I(2), A(B('7'), A(B('f1'), B('v1'), B('f2'), B('v2')))], page(50));
  eq('字段行数', view.rows.length, 2);
  eq('字段名作行身份', view.rows[0].id, 'f1');
  eq('值在第二列', view.rows[1].cells[1], 'v2');
  eq('游标来自服务端', view.cursor, '7');
  eq('游标未归零则仍有下一页', view.hasMore, true);
  const last = h.decode([I(2), A(B('0'), A(B('f1'), B('v1')))], page(50));
  eq('游标归零结束', last.hasMore, false);
  eq('HSET', joined(h.writePlan(wo({ kind: 'update', key: 'h', field: 'f', value: 'v' })))[0], 'HSET h f v');
  eq('HDEL', joined(h.writePlan(wo({ kind: 'remove', key: 'h', field: 'f' })))[0], 'HDEL h f');
  eq('HSET 也用于新增', joined(h.writePlan(wo({ kind: 'add', key: 'h', field: 'f', value: 'v' })))[0], 'HSET h f v');
  g(10, 10);
}

// ---- 5. list ---------------------------------------------------------------
{
  const g = group('list 区间分页与改写');
  const h = new listMod.ListHandler();
  eq('LLEN + LRANGE 闭区间', joined(h.readPlan('l', page(50, { offset: 100 }))).join(' | '),
    'LLEN l | LRANGE l 100 149');
  const view = h.decode([I(5000), A(B('a'), B('b'))], page(50, { offset: 100 }));
  eq('行身份为绝对下标', view.rows[0].id, '100');
  eq('第二行下标连续', view.rows[1].cells[0], '101');
  eq('仍有下一页', view.hasMore, true);
  eq('游标为下一个下标', view.cursor, '102');
  const tail = h.decode([I(2), A(B('a'), B('b'))], page(50, { offset: 0 }));
  eq('取满即结束', tail.hasMore, false);
  eq('RPUSH 追加', joined(h.writePlan(wo({ kind: 'add', key: 'l', value: 'x' })))[0], 'RPUSH l x');
  eq('LSET 按下标改', joined(h.writePlan(wo({ kind: 'update', key: 'l', index: 3, value: 'x' })))[0], 'LSET l 3 x');
  eq('无下标的 LSET 被拒', h.writePlan(wo({ kind: 'update', key: 'l', value: 'x' })).length, 0);
  eq('LREM 需要值', joined(h.writePlan(wo({ kind: 'remove', key: 'l', value: 'x' })))[0], 'LREM l 0 x');
  eq('LTRIM 用区间', joined(h.writePlan(wo({ kind: 'trim', key: 'l', value: '0,9' })))[0], 'LTRIM l 0 9');
  eq('空区间被拒', h.writePlan(wo({ kind: 'trim', key: 'l', value: '0' })).length, 0);
  g(11, 11);
}

// ---- 6. set ----------------------------------------------------------------
{
  const g = group('set 分页与增删');
  const h = new setMod.SetHandler();
  eq('SCARD + SSCAN', joined(h.readPlan('s', page(20))).join(' | '), 'SCARD s | SSCAN s 0 COUNT 20');
  const view = h.decode([I(3), A(B('0'), A(B('a'), B('b')))], page(20));
  eq('成员行数', view.rows.length, 2);
  eq('成员作行身份', view.rows[1].id, 'b');
  eq('游标归零', view.hasMore, false);
  eq('SADD', joined(h.writePlan(wo({ kind: 'add', key: 's', value: 'm' })))[0], 'SADD s m');
  eq('SREM', joined(h.writePlan(wo({ kind: 'remove', key: 's', value: 'm' })))[0], 'SREM s m');
  eq('改成员先删旧再新增', joined(h.writePlan(wo({
    kind: 'update', key: 's', field: 'old', value: 'new'
  }))).join(' | '), 'SREM s old | SADD s new');
  eq('同成员改名被拒', h.writePlan(wo({
    kind: 'update', key: 's', field: 'm', value: 'm'
  })).length, 0);
  g(8, 8);
}

// ---- 7. zset / geo ---------------------------------------------------------
{
  const g = group('zset 双维度排序与改分');
  const h = new zsetMod.ZsetHandler();
  eq('按分值升序', joined(h.readPlan('z', page(20))).join(' | '), 'ZCARD z | ZRANGE z 0 19 WITHSCORES');
  eq('倒序带 REV', joined(h.readPlan('z', page(20, { desc: true })))[1], 'ZRANGE z 0 19 WITHSCORES REV');
  eq('按成员用 BYLEX', joined(h.readPlan('z', page(20, { order: 'member' })))[1], 'ZRANGEBYLEX z - + LIMIT 0 20');

  const flat = h.decode([I(2), A(B('m1'), B('2'), B('m2'), B('10'))], page(20));
  eq('RESP2 扁平对解析', flat.rows.length, 2);
  eq('分值去尾零', flat.rows[0].cells[2], '2');
  eq('排名从 1 起', flat.rows[1].cells[0], '2');

  const nested = h.decode([I(2), A(A(B('m1'), I(2)), A(B('m2'), I(10)))], page(20));
  eq('RESP3 嵌套对解析', nested.rows.length, 2);
  eq('嵌套形态分值正确', nested.rows[1].cells[2], '10');

  const desc = h.decode([I(100), A(B('a'), B('9'), B('b'), B('8'))], page(2, { desc: true }));
  eq('倒序排名从总数起', desc.rows[0].cells[0], '100');
  eq('倒序第二名递减', desc.rows[1].cells[0], '99');

  const member = h.decode([I(5), A(B('a'), B('b'))], page(20, { order: 'member' }));
  eq('成员序行数', member.rows.length, 2);
  ok('成员序说明前提', member.note.includes('分值相同'));

  eq('ZADD 用成员+分值', joined(h.writePlan(wo({ kind: 'update', key: 'z', field: 'm', score: '3.5' })))[0], 'ZADD z 3.5 m');
  eq('缺少分值被拒', h.writePlan(wo({ kind: 'add', key: 'z', field: 'm' })).length, 0);
  eq('ZINCRBY', joined(h.writePlan(wo({ kind: 'incr', key: 'z', field: 'm', value: '2' })))[0], 'ZINCRBY z 2 m');
  eq('ZREM', joined(h.writePlan(wo({ kind: 'remove', key: 'z', field: 'm' })))[0], 'ZREM z m');
  g(15, 15);

  const g2 = group('geo 坐标解码');
  const geo = new zsetMod.GeoHandler();
  eq('GEOADD 参数顺序 经度 纬度 成员',
    joined(geo.writePlan(wo({ kind: 'add', key: 'g', field: 'Palermo', value: '13.361389', lat: '38.115556' })))[0],
    'GEOADD g 13.361389 38.115556 Palermo');
  // Redis 文档示例：Palermo 的 ZSCORE 为 3479099956230698，GEOPOS 为 13.36138934, 38.11555640
  const palermo = detect.decodeGeoScore(3479099956230698);
  near('经度还原', palermo.lon, 13.36138934, 1e-5);
  near('纬度还原', palermo.lat, 38.11555640, 1e-5);
  const gview = geo.decode([I(1), A(B('Palermo'), B('3479099956230698'))], page(10));
  eq('经度格式化 6 位', gview.rows[0].cells[1], '13.361389');
  eq('纬度格式化 6 位', gview.rows[0].cells[2], '38.115556');
  ok('不加载在线底图', gview.note.includes('不加载在线底图'));
  eq('ZREM 删除 geo 成员', joined(geo.writePlan(wo({ kind: 'remove', key: 'g', field: 'Palermo' })))[0], 'ZREM g Palermo');
  eq('GEOSEARCH 计划', joined(geo.searchPlan('g', 'Palermo', 200))[0],
    'GEOSEARCH g FROMMEMBER Palermo BYRADIUS 200 km ASC WITHCOORD');
  const found = geo.decodeSearch([A(A(B('Palermo'), A(B('13.361389'), B('38.115556'))))]);
  eq('GEOSEARCH 解析成员', found.rows[0].id, 'Palermo');
  eq('GEOSEARCH 解析坐标', found.rows[0].cells[1] + ',' + found.rows[0].cells[2], '13.361389,38.115556');
  g2(10, 10);
}

// ---- 8. stream -------------------------------------------------------------
{
  const g = group('stream 倒序与消费组');
  const h = new streamMod.StreamHandler();
  eq('XLEN + XREVRANGE 倒序 + XINFO',
    joined(h.readPlan('st', page(100))).join(' | '),
    'XLEN st | XREVRANGE st + - COUNT 100 | XINFO GROUPS st');
  const groups = A(A(B('name'), B('g1'), B('consumers'), I(2), B('pending'), I(3), B('lag'), I(5)));
  const view = h.decode([I(2), A(A(B('1700-0'), A(B('f'), B('v')))), groups], page(100));
  eq('消息行数', view.rows.length, 1);
  eq('消息 ID 作行身份', view.rows[0].id, '1700-0');
  eq('字段拼成 k=v', view.rows[0].cells[1], 'f=v');
  ok('消费组含名字', view.note.includes('g1'));
  ok('消费组含 lag', view.note.includes('lag 5'));
  ok('消费组含 pending', view.note.includes('pending 3'));
  const mapGroups = MAP([[B('name'), B('g2')], [B('consumers'), I(1)], [B('pending'), I(0)], [B('lag'), I(7)]]);
  const v3 = h.decode([I(0), A(), A(mapGroups)], page(10));
  ok('RESP3 map 形态消费组', v3.note.includes('g2') && v3.note.includes('lag 7'));
  const noGroup = h.decode([I(0), A(), A()], page(10));
  eq('无消费组提示', noGroup.note, '无消费组');
  eq('XADD 用服务端生成 ID', joined(h.writePlan(wo({ kind: 'add', key: 'st', field: 'f', value: 'v' })))[0], 'XADD st * f v');
  eq('XDEL 按 ID', joined(h.writePlan(wo({ kind: 'remove', key: 'st', value: '1700-0' })))[0], 'XDEL st 1700-0');
  g(12, 12);
}

// ---- 9. bitmap / HLL -------------------------------------------------------
{
  const g = group('bitmap 位矩阵');
  const h = new bitmapMod.BitmapHandler();
  eq('STRLEN + BITCOUNT + 头部字节',
    joined(h.readPlan('b', page(10))).join(' | '),
    'STRLEN b | BITCOUNT b | GETRANGE b 0 9');
  const view = h.decode([I(2), I(3), RAW([1, 160])], page(10));
  eq('每字节一行', view.rows.length, 2);
  eq('位序高位在左', view.rows[0].cells[1], '00000001');
  eq('第二字节位串', view.rows[1].cells[1], '10100000');
  ok('置位总数来自 BITCOUNT', view.note.includes('置位总数 3'));
  eq('SETBIT 指定位', joined(h.writePlan(wo({ kind: 'update', key: 'b', index: 5, value: '1' })))[0], 'SETBIT b 5 1');
  eq('SETBIT 支持清零', joined(h.writePlan(wo({ kind: 'update', key: 'b', index: 5, value: '0' })))[0], 'SETBIT b 5 0');
  eq('删除一位就是清零', joined(h.writePlan(wo({ kind: 'remove', key: 'b', index: 5 })))[0], 'SETBIT b 5 0');
  eq('无位偏移的清除被拒', h.writePlan(wo({ kind: 'remove', key: 'b' })).length, 0);
  g(9, 9);

  const g2 = group('HLL 只给估算');
  const hll = new bitmapMod.HllHandler();
  eq('PFCOUNT + STRLEN', joined(hll.readPlan('h', page(10))).join(' | '), 'PFCOUNT h | STRLEN h');
  const hv = hll.decode([I(1234), I(12)], page(10));
  eq('估算基数', hv.text, '1234');
  ok('说明不可逐项读取', hv.note.includes('不可逐项读取'));
  ok('说明误差', hv.note.includes('0.81'));
  eq('PFADD', joined(hll.writePlan(wo({ kind: 'add', key: 'h', value: 'x' })))[0], 'PFADD h x');
  eq('HLL 不支持删除成员', hll.writePlan(wo({ kind: 'remove', key: 'h', value: 'x' })).length, 0);
  g2(6, 6);
}

// ---- 10. 键元信息 ----------------------------------------------------------
{
  const g = group('键元信息两轮批量');
  const reg = new regMod.HandlerRegistry(true);
  const p1 = metaMod.KeyMetaReader.phaseOnePlan(['a', 'b']);
  eq('第一轮每键三条命令', p1.commands().length, 6);
  eq('第一条是 TYPE', p1.commands()[0].join(' '), 'TYPE a');
  const metas = metaMod.KeyMetaReader.decodePhaseOne(p1,
    [B('string'), B('embstr'), I(-1), B('none'), ERR('ERR no such key'), I(-2)], ['a', 'b']);
  eq('解析底层类型', metas[0].rawType, 'string');
  eq('解析编码', metas[0].encoding, 'embstr');
  eq('永久键 TTL -1', metas[0].ttl, -1);
  eq('不存在的键被识别', metas[1].exists, false);
  eq('不存在的键类型置未知', metas[1].rawType, 'unknown');
  ok('不存在的键不再发体积命令', metaMod.KeyMetaReader.phaseTwoPlan(metas, reg).commands().length === 2);
  const p2 = metaMod.KeyMetaReader.phaseTwoPlan([metas[0]], reg);
  eq('string 第二轮为 STRLEN + 头部', joined(p2.commands()).join(' | '), 'STRLEN a | GETRANGE a 0 15');
  const done = metaMod.KeyMetaReader.decodePhaseTwo(p2, [I(12), B('HYLL-data')], [metas[0]], reg);
  eq('体积写入元信息', done[0].size, 12);
  eq('体积来源记录', done[0].sizeSource, 'STRLEN');
  eq('头部魔数改写逻辑类型', done[0].type, 'hll');
  eq('体积含义为字节', done[0].sizeKind, 'bytes');

  const zmeta = new types.KeyMeta();
  zmeta.key = 'z';
  zmeta.rawType = 'zset';
  zmeta.exists = true;
  const pz = metaMod.KeyMetaReader.phaseTwoPlan([zmeta], reg);
  eq('zset 第二轮为 ZCARD + 分值样本', joined(pz.commands()).join(' | '),
    'ZCARD z | ZRANGE z 0 2 WITHSCORES');
  const zdone = metaMod.KeyMetaReader.decodePhaseTwo(pz, [I(1), A(B('Beijing'), B('4069143385368154'))], [zmeta], reg);
  eq('zset 体积为成员数', zdone[0].size, 1);
  eq('geo 只作建议', zdone[0].suggestGeo, true);
  eq('不自动改类型', zdone[0].type, 'zset');
  g(19, 19);
}

// ---- 11. 写入的三条分支 ----------------------------------------------------
{
  const g = group('写入失败可区分');
  const records = [];
  const executor = {
    async execute(args) {
      records.push(args.join(' '));
      return records.length === 1 && records[0].includes('HSET') ? ERR('WRONGTYPE Operation against a key holding the wrong kind of value') : S('OK');
    }
  };
  const hash = new hashMod.HashHandler();

  const ro = new writerMod.ValueWriter(executor, true);
  const blocked = await ro.apply(hash, wo({ kind: 'add', key: 'k', field: 'f', value: 'v' }));
  eq('只读模式被拦', blocked.ok, false);
  eq('只读模式标记 blocked', blocked.blocked, true);
  eq('只读模式不发命令', records.length, 0);
  ok('只读提示说明未发送', blocked.message.includes('未发送'));

  const writer = new writerMod.ValueWriter(executor, false);
  const bad = await writer.apply(hash, wo({ kind: 'incr', key: 'k', field: 'f', value: '1' }));
  eq('不支持的操作失败', bad.ok, false);
  eq('不支持标记 unsupported', bad.unsupported, true);
  eq('不支持同样不发命令', records.length, 0);

  const wrong = await writer.apply(hash, wo({ kind: 'add', key: 'k', field: 'f', value: 'v' }));
  eq('服务端拒绝不算成功', wrong.ok, false);
  ok('保留服务端原文', wrong.message.includes('WRONGTYPE'));
  eq('服务端确实收到命令', records.length, 1);

  const good = await writer.apply(new stringMod.StringHandler(), wo({ kind: 'set', key: 'k', value: 'v' }));
  eq('成功路径', good.ok, true);
  ok('成功提示描述动作', good.effect.includes('k'));
  eq('成功只发一条', records.length, 2);
  g(10, 10);
}

// ---- 12. 读取执行器 --------------------------------------------------------
{
  const g = group('读取执行器按计划执行');
  const sent = [];
  const executor = {
    async executeBatch(commands) {
      sent.push(joined(commands));
      return [I(3), B('abc')];
    }
  };
  const reader = new readerMod.ValueReader(executor, new regMod.HandlerRegistry(true));
  const meta = new types.KeyMeta();
  meta.key = 'k';
  meta.rawType = 'string';
  meta.encoding = 'embstr';
  const view = await reader.read(meta, page(100), '');
  eq('执行了计划的命令', sent[0].join(' | '), 'STRLEN k | GETRANGE k 0 99');
  eq('视图类型', view.type, 'string');
  eq('视图正文', view.text, 'abc');
  eq('视图总数', view.total, 3);
  const forced = await reader.read(meta, page(100), 'bitmap');
  eq('手动覆盖视图类型', forced.type, 'bitmap');

  // 回归：meta 已判定为 hll 时，读取必须走 PFCOUNT，而不是用空样本重新推断成 string
  const hllMeta = new types.KeyMeta();
  hllMeta.key = 'h';
  hllMeta.rawType = 'string';
  hllMeta.encoding = 'raw';
  hllMeta.type = 'hll';
  const sent2 = [];
  const hllReader = new readerMod.ValueReader({
    async executeBatch(commands) {
      sent2.push(joined(commands));
      return [I(42), I(12)];
    }
  }, new regMod.HandlerRegistry(true));
  const hv = await hllReader.read(hllMeta, page(10), '');
  eq('按 meta 逻辑类型取 handler', sent2[0].join(' | '), 'PFCOUNT h | STRLEN h');
  eq('HLL 视图文本', hv.text, '42');
  eq('HLL 视图类型', hv.type, 'hll');

  // 回归：TYPE 是强证据，stale 的 override 若与底层冲突必须忽略，不能发 WRONGTYPE 命令。
  const hashMeta = new types.KeyMeta();
  hashMeta.key = 'hkey';
  hashMeta.rawType = 'hash';
  hashMeta.type = 'hash';
  hashMeta.encoding = 'hashtable';
  const sent3 = [];
  const hashReader = new readerMod.ValueReader({
    async executeBatch(commands) {
      sent3.push(joined(commands));
      return [I(2), B('field'), B('value')];
    }
  }, new regMod.HandlerRegistry(true));
  const badOverride = await hashReader.read(hashMeta, page(10), 'string');
  ok('hash 键的非法 override 不发 GETRANGE',
    sent3[0].join(' | ').indexOf('GETRANGE') < 0);
  ok('hash 键的非法 override 回退到 HSCAN',
    sent3[0].join(' | ').indexOf('HSCAN') >= 0);
  eq('hash 键回退后视图类型', badOverride.type, 'hash');
  // string 底层的合法 override 必须照旧放行（手动纠正误判的安全阀）。
  const sent4 = [];
  const stringReader = new readerMod.ValueReader({
    async executeBatch(commands) {
      sent4.push(joined(commands));
      return [I(7), B('abc')];
    }
  }, new regMod.HandlerRegistry(true));
  const okOverride = await stringReader.read(meta, page(10), 'bitmap');
  eq('string→bitmap 合法 override 仍生效', okOverride.type, 'bitmap');
  ok('string→bitmap 走 BITCOUNT 而非 GETRANGE',
    sent4[0].join(' | ').indexOf('BITCOUNT') >= 0);
  g(14, 14);
}

// ---- 值视图行编辑：索引同源、排序、就地更新 --------------------------------
{
  const g = group('值视图行编辑纯函数');
  const { rowIndex, sortValueRows, applyWriteToView } = editMod;
  eq('list 行 id 转写命令下标', rowIndex('3'), 3);
  eq('分页后仍是绝对下标', rowIndex('103'), 103);
  eq('hash 字段名不是下标', rowIndex('field:3'), -1);
  eq('负数下标拒绝', rowIndex('-1'), -1);

  const rows = [
    new types.ValueRow('f2', ['f2', 'b'], true),
    new types.ValueRow('f1', ['f1', 'a'], true)
  ];
  const byField = sortValueRows(rows, 'field', false);
  eq('按字段升序', byField[0].id, 'f1');
  eq('排序不改原数组', rows[0].id, 'f2');
  const byValueDesc = sortValueRows(rows, 'value', true);
  eq('按值降序', byValueDesc[0].id, 'f2');
  const lrows = [new types.ValueRow('103', ['103', 'x'], true), new types.ValueRow('101', ['101', 'a'], true)];
  eq('按索引升序', sortValueRows(lrows, 'index', false)[0].id, '101');

  const view = Object.assign(new types.ValueView(), {
    type: 'hash', columns: ['字段', '值'], rows: rows.slice(), total: 2
  });
  const updated = applyWriteToView(view, types.W_UPDATE, 'f2', 'z', -1, 'f2');
  eq('hash 就地改值', updated.rows[0].cells[1], 'z');
  eq('原视图不被改动', view.rows[0].cells[1], 'b');
  const added = applyWriteToView(view, types.W_ADD, 'f3', 'c', -1, '');
  eq('hash 新增行', added.rows.length, 3);
  eq('hash 新增后 total', added.total, 3);
  const removed = applyWriteToView(view, types.W_REMOVE, '', '', -1, 'f1');
  eq('hash 删除行', removed.rows.length, 1);
  eq('hash 删除后 total', removed.total, 1);

  const listView = Object.assign(new types.ValueView(), {
    type: 'list', columns: ['#', '值'],
    rows: [new types.ValueRow('103', ['103', 'x'], true)], total: 500, hasMore: true
  });
  const listUpdated = applyWriteToView(listView, types.W_UPDATE, '', 'y', 103, '103');
  eq('list LSET 下标与界面索引同源', listUpdated.rows[0].cells[1], 'y');
  const listAdded = applyWriteToView(listView, types.W_ADD, '', 'new', -1, '');
  eq('list 追加行索引取 total', listAdded.rows[1].id, '500');
  const listRemoved = applyWriteToView(listView, types.W_REMOVE, '', 'x', 103, '103');
  eq('list 按值删除行', listRemoved.rows.length, 0);
  eq('list 删除后 total', listRemoved.total, 499);
  g(18, 18);
}

// ---- 值详情操作能力矩阵 ----------------------------------------------------
{
  const {
    actionsForType, canCopyWhole, canEditWhole, canAdd, addLabel,
    canEditRow, canRemoveRow, rowRemoveValue, rowEditValue, isScoreEdit, canInspectCell
  } = actionsMod;
  const gMatrix = group('值详情操作能力矩阵');
  eq('string 可整值复制', canCopyWhole('string'), true);
  eq('string 可整值编辑', canEditWhole('string'), true);
  eq('json 可整值复制', canCopyWhole('json'), true);
  eq('json 可整值编辑', canEditWhole('json'), true);
  eq('hash 不显示整值复制', canCopyWhole('hash'), false);
  eq('hash 不显示整值编辑', canEditWhole('hash'), false);
  eq('hash 可新增字段', canAdd('hash'), true);
  eq('hash 新增文案', addLabel('hash'), '字段');
  eq('list 新增文案', addLabel('list'), '元素');
  eq('set 新增文案', addLabel('set'), '成员');
  eq('set 开放改成员', canEditRow('set', new types.ValueRow('m', ['m'], true)), true);
  eq('stream 新增文案', addLabel('stream'), '消息');
  eq('zset 开放一键新增', canAdd('zset'), true);
  eq('zset 新增文案', addLabel('zset'), '成员');
  eq('zset 行内改分值', canEditRow('zset', new types.ValueRow('m', ['1', 'm', '2.5'], true)), true);
  eq('zset 行内删除', canRemoveRow('zset', new types.ValueRow('m', ['1', 'm', '2.5'], true)), true);
  eq('geo 开放行内改坐标', canEditRow('geo', new types.ValueRow('m', ['m', '1', '2'], true)), true);
  eq('geo 开放新增位置', canAdd('geo'), true);
  eq('geo 开放删除成员', canRemoveRow('geo', new types.ValueRow('m', ['m', '1', '2'], true)), true);
  ok('bitmap 整值不可复制但位可写', !canCopyWhole('bitmap') &&
    actionsForType('bitmap').rowEdit && actionsForType('bitmap').rowRemove &&
    actionsForType('bitmap').add);
  ok('hll 只能 PFADD，没有可写行', !canCopyWhole('hll') &&
    !actionsForType('hll').rowEdit && !actionsForType('hll').rowRemove &&
    actionsForType('hll').add);
  eq('stream 删除用消息 id', rowRemoveValue('stream', new types.ValueRow('id-1', ['id-1', 'f=v'], true)), 'id-1');
  eq('zset 删除用成员', rowRemoveValue('zset', new types.ValueRow('m', ['1', 'm', '2.5'], true)), 'm');
  eq('list 删除用行尾值', rowRemoveValue('list', new types.ValueRow('3', ['3', 'v'], true)), 'v');
  eq('zset 编辑取行尾分值', rowEditValue('zset', new types.ValueRow('m', ['1', 'm', '2.5'], true)), '2.5');
  eq('不可编辑行不给出编辑入口', canEditRow('hash', new types.ValueRow('f', ['f', 'v'], false)), false);
  eq('不可删除行不给出删除入口', canRemoveRow('set', new types.ValueRow('m', ['m'], false)), false);
  eq('zset 更新显示分值标签', isScoreEdit('zset', types.W_UPDATE), true);
  eq('hash 新增不显示分值标签', isScoreEdit('hash', types.W_ADD), false);
  eq('zset 成员列可查看', canInspectCell('zset', 1, 'a'), true);
  eq('zset 分值列不查看', canInspectCell('zset', 2, '2.5'), false);
  eq('序号列不查看', canInspectCell('hash', 0, '1'), false);
  eq('空单元格不查看', canInspectCell('hash', 1, ''), false);
  eq('hash 字段值可查看', canInspectCell('hash', 1, '{"a":1}'), true);
  eq('geo 成员列可查看', canInspectCell('geo', 0, '上海'), true);
  eq('geo 经纬度列不查看', canInspectCell('geo', 1, '121.4737'), false);
  eq('geo 纬度列不查看', canInspectCell('geo', 2, '31.2304'), false);
  eq('bitmap 字节列可查看', canInspectCell('bitmap', 1, '00000110'), true);
  eq('bitmap 置位数不查看', canInspectCell('bitmap', 2, '2'), false);
  eq('hll 估算基数不查看', canInspectCell('hll', 0, '5'), false);
  gMatrix(36, 36);
}

// ---- mock-redis 的 zset 存储模型 -------------------------------------------
{
  const gMock = group('mock zset 成员与分值');
  const m = await import('./mock-zset.mjs');
  const pairs = m.zaddPairs([], ['1', 'a', '2', 'b']);
  eq('ZADD 按成员分值成对存储', JSON.stringify(pairs), JSON.stringify([['a', 1], ['b', 2]]));
  eq('ZRANGE WITHSCORES 成员在前分值在后',
    m.zrangePairs(pairs, 0, -1, false, true).join('|'), 'a|1|b|2');
  eq('ZRANGE REV 按分值倒序',
    m.zrangePairs(pairs, 0, -1, true, false).join('|'), 'b|a');
  eq('ZRANGEBYLEX 按成员字典序',
    m.zrangebylexPairs(pairs, 0, 10).join('|'), 'a|b');
  eq('重复 ZADD 覆盖分值', JSON.stringify(m.zaddPairs(pairs, ['7', 'a'])),
    JSON.stringify([['a', 7], ['b', 2]]));
  eq('ZREM 按成员删除', m.zremPairs(pairs, ['a']).removed, 1);
  eq('ZREM 保留的分值对', JSON.stringify(m.zremPairs(pairs, ['a']).kept),
    JSON.stringify([['b', 2]]));
  gMock(7, 7);
}

// ---- 汇总 ------------------------------------------------------------------
console.log('');
if (failures.length > 0) {
  console.log(`FAILED  ${checks - failures.length}/${checks}`);
  for (const f of failures) console.log('  - ' + f);
  process.exitCode = 1;
} else {
  console.log(`PASS  ${checks}/${checks} 断言`);
}
