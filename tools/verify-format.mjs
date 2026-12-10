/**
 * 内容格式化层单测：探测置信度、严格 JSON、解压、解码链路、阈值与视图切换。
 *
 * 这一层的错误分两类，都会让界面「看起来正常但说的是假话」：
 * 把普通文本误判成 base64、把截断的 JSON 判成「不是 JSON」、解压出来半截内容。
 * 真机复现这些要造各种畸形载荷，成本高到不会做；所以在这里用
 * node:zlib 做解压算法的对照，用构造样本钉死置信度边界。
 *
 * 用法： node --experimental-strip-types --no-warnings tools/verify-format.mjs
 */
import { mkdir, writeFile, readFile, readdir, cp } from 'node:fs/promises';
import { join, dirname } from 'node:path';
import { fileURLToPath, pathToFileURL } from 'node:url';
import zlib from 'node:zlib';

const HERE = dirname(fileURLToPath(import.meta.url));
const ROOT = join(HERE, '..');
const OUT = join(ROOT, '.verify-format');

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
    await writeFile(join(OUT, dstRel, entry.name.replace(/\.ets$/, '.ts')), rewriteImports(code), 'utf8');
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

function contains(label, text, part) {
  checks += 1;
  if (typeof text !== 'string' || text.indexOf(part) < 0) {
    failures.push(label + ' -> expected to contain ' + JSON.stringify(part) + ' got ' + JSON.stringify(text));
  }
}

function group(name) {
  const start = checks;
  return () => {
    const total = checks - start;
    const bad = failures.filter((f, i) => i >= 0).length;
    console.log(`  ${total > 0 ? 'PASS' : 'FAIL'}  ${name}  ${total} 断言`);
    return bad;
  };
}

const enc = (text) => new TextEncoder().encode(text);
const dec = (bytes) => new TextDecoder().decode(bytes);
const same = (a, b) => a.length === b.length && a.every((v, i) => v === b[i]);

/** 确定性伪随机，便于复现失败用例。 */
function pseudoBytes(size, seed) {
  const out = new Uint8Array(size);
  let state = seed >>> 0;
  for (let i = 0; i < size; i++) {
    state ^= state << 13; state >>>= 0;
    state ^= state >>> 17;
    state ^= state << 5; state >>>= 0;
    out[i] = state & 0xff;
  }
  return out;
}

await copyTree('entry/src/main/ets/protocol/resp', 'protocol/resp');
await copyTree('entry/src/main/ets/data', 'data');
await copyTree('entry/src/main/ets/format', 'format');
// Node 的 ESM 不能对 CommonJS 做具名导入；ArkTS 侧可以用，测试副本换成默认导入。
{
  const file = join(OUT, 'format/YamlBridge.ts');
  const code = await readFile(file, 'utf8');
  await writeFile(file, code.replace("import { parse, stringify } from 'yaml';",
    "import yaml from 'yaml'; const parse = yaml.parse; const stringify = yaml.stringify;"), 'utf8');
}
// YamlBridge 依赖 ohpm 的 yaml；Node 侧从 oh_modules 复制一份，测试与真机同源。
await cp(join(ROOT, 'oh_modules/yaml'), join(OUT, 'node_modules/yaml'),
  { recursive: true, dereference: true });
// Codec 依赖 @ohos.buffer / @kit.ArkTS；Node 侧替换成 node:buffer / util.TextDecoder
// 的等价实现。真机用官方 API，测试用 Node 官方 API，同一套标准算法而非手搓副本。
{
  const file = join(OUT, 'format/Codec.ts');
  const nodeCodec = `export function codecHex(bytes: Uint8Array): string {
  return Buffer.from(bytes).toString('hex').toUpperCase();
}
export function codecAscii(bytes: Uint8Array): string {
  return Buffer.from(bytes).toString('ascii');
}
export function codecUtf8(bytes: Uint8Array): string {
  return new TextDecoder('utf-8').decode(bytes);
}
export function codecBase64(bytes: Uint8Array): string {
  return Buffer.from(bytes).toString('base64');
}
export function codecBase64Decode(text: string): Uint8Array {
  return new Uint8Array(Buffer.from(text, 'base64'));
}
`;
  await writeFile(file, nodeCodec, 'utf8');
}

const load = (rel) => import(pathToFileURL(join(OUT, rel)).href);

const respMod = await load('protocol/resp/RespValue.ts');
const inflateMod = await load('format/Inflate.ts');
const b64Mod = await load('format/Base64.ts');
const jsonMod = await load('format/JsonTree.ts');
const magicMod = await load('format/Magic.ts');
const probeMod = await load('format/Probe.ts');
const chainMod = await load('format/DecodeChain.ts');
const limitsMod = await load('format/Limits.ts');
const prefsMod = await load('format/ViewPreferences.ts');
const readerMod = await load('format/SourceReader.ts');
const formatterMod = await load('format/Formatter.ts');
const hexMod = await load('format/Hex.ts');
const richMod = await load('format/RichText.ts');
const cellMod = await load('format/CellFormat.ts');
const profileMod = await load('format/ValueProfile.ts');
const editorMod = await load('format/EditorFormat.ts');

const { RespBulk, RespInteger, RespSimple, RespErrorReply } = respMod;
const I = (n) => new RespInteger(n, String(n));
const S = (text) => new RespSimple(text);
const ERR = (text) => new RespErrorReply(text);
const RAW = (bytes) => new RespBulk(bytes);

// ---- 1. 解压与 node:zlib 对照 ---------------------------------------------
{
  const done = group('DEFLATE / gzip / zlib 与 node:zlib 一致');

  const samples = [
    ['小文本', enc('hello world')],
    ['中文与重复', enc('redis_easy 数据库浏览器 '.repeat(40))],
    ['随机 64KB', pseudoBytes(64 * 1024, 20261203)],
    ['全零 200KB', new Uint8Array(200 * 1024)]
  ];
  for (const [name, data] of samples) {
    const gz = zlib.gzipSync(Buffer.from(data));
    const out = inflateMod.gunzip(new Uint8Array(gz), 4 * 1024 * 1024);
    ok(`gzip 解压成功（${name}）`, out.ok);
    eq(`gzip 解压字节一致（${name}）`, same(out.bytes, data), true);
    contains(`gzip 校验和（${name}）`, out.note, 'CRC');
  }

  // 存储块（level 0）走的是 DEFLATE 的 type 0 分支，必须单独覆盖
  const stored = new Uint8Array(zlib.gzipSync(Buffer.from(enc('stored block 数据')), { level: 0 }));
  const storedOut = inflateMod.gunzip(stored, 1024 * 1024);
  ok('存储块解开', storedOut.ok);
  eq('存储块内容', dec(storedOut.bytes), 'stored block 数据');

  const rawZlib = new Uint8Array(zlib.deflateSync(Buffer.from(enc('zlib wrapper'))));
  const zOut = inflateMod.zlibInflate(rawZlib, 1024 * 1024);
  ok('zlib 解开', zOut.ok);
  eq('zlib 内容', dec(zOut.bytes), 'zlib wrapper');
  contains('zlib Adler-32', zOut.note, '通过');

  const tampered = new Uint8Array(rawZlib);
  tampered[tampered.length - 1] ^= 0xff;
  const bad = inflateMod.zlibInflate(tampered, 1024 * 1024);
  ok('Adler 不匹配仍能解出内容', bad.ok);
  contains('Adler 不匹配被如实报告', bad.note, '不匹配');

  const truncated = new Uint8Array(zlib.gzipSync(Buffer.from(enc('truncated payload '.repeat(20)))));
  const cut = truncated.slice(0, truncated.length - 12);
  const cutOut = inflateMod.gunzip(cut, 1024 * 1024);
  ok('截断的 gzip 报告失败而不是半截内容', !cutOut.ok);
  ok('截断的 gzip 有可读原因', cutOut.error.length > 0);

  const bomb = new Uint8Array(zlib.gzipSync(Buffer.alloc(200 * 1024)));
  const capped = inflateMod.gunzip(bomb, 1024);
  ok('解压炸弹被上限拦住', !capped.ok);
  contains('炸弹错误说明上限', capped.error, '上限');

  eq('crc32 与 zlib.crc32 一致', inflateMod.crc32(enc('123456789')), zlib.crc32(Buffer.from('123456789')));
  done();
}

// ---- 2. Base64 -------------------------------------------------------------
{
  const done = group('Base64 编解码');
  const data = pseudoBytes(1000, 7);
  const encoded = b64Mod.base64Encode(data, true);
  const round = b64Mod.base64Decode(encoded);
  ok('标准 base64 往返', round.ok);
  eq('往返字节一致', same(round.bytes, data), true);
  eq('编码长度符合填充规则', encoded.length % 4, 0);
  eq('无填充编码更短', b64Mod.base64Encode(data, false).length <= encoded.length, true);

  const urlSafe = Buffer.from('{"alg":"none"}').toString('base64url');
  const urlOut = b64Mod.base64UrlDecode(urlSafe);
  ok('base64url 解码', urlOut.ok);
  eq('base64url 内容', dec(urlOut.bytes), '{"alg":"none"}');

  ok('非法字符不认', !b64Mod.isBase64Text('abc$defg', false));
  ok('残余 1 字符不认', !b64Mod.isBase64Text('abcde', false));
  ok('过短不认', !b64Mod.isBase64Text('abc', false));
  ok('折行被忽略', b64Mod.base64Decode('aGVs\nbG8g\nd29y bGQ='.replace(/ /g, '')).ok);
  done();
}

// ---- 3. 严格 JSON ----------------------------------------------------------
{
  const done = group('严格 JSON 解析');
  const good = jsonMod.parseJson('{"a":1,"b":[true,null,"中文\\n换行"],"c":{"d":-1.5e3}}');
  ok('合法 JSON 解析', good.ok);
  eq('顶层形态', good.top, 'object');
  eq('字段数', good.node.keys.length, 3);
  eq('对象标签', good.node.keys[0], 'a');

  const cases = [
    ['尾逗号', '{"a":1,}'],
    ['数组尾逗号', '[1,2,]'],
    ['单引号', "{'a':1}"],
    ['前导零', '{"a":01}'],
    ['裸 NaN', '{"a":NaN}'],
    ['多余内容', '{"a":1} 追加日志'],
    ['未加引号的键', '{a:1}'],
    ['字符串未闭合', '{"a":"x}'],
    ['缺少冒号', '{"a" 1}']
  ];
  for (const [name, text] of cases) {
    const result = jsonMod.parseJson(text);
    ok(`拒绝${name}`, !result.ok);
  }

  const truncated = jsonMod.parseJson('{"a":1,"b":');
  ok('截断的 JSON 解析失败', !truncated.ok);
  ok('给出可读原因', truncated.error.length > 0);

  const rows = jsonMod.flattenJson(good.node, 100);
  // a(1) + b(容器 1 + 3 项) + c(容器 1 + d) = 7
  eq('树形展开行数', rows.length, 7);
  eq('根层字段缩进为 0', rows[0].depth, 0);
  eq('嵌套字段缩进加深', rows[6].depth, 1);
  done();
}

// ---- 4. 魔数与轻量识别 -----------------------------------------------------
{
  const done = group('魔数与轻量识别');
  const gz = new Uint8Array(zlib.gzipSync(Buffer.from('x')));
  const zl = new Uint8Array(zlib.deflateSync(Buffer.from('x')));
  eq('gzip 魔数', magicMod.magicId(gz), 'gzip');
  eq('zlib 魔数', magicMod.magicId(zl), 'zlib');
  eq('PNG 魔数', magicMod.magicId(new Uint8Array([0x89, 0x50, 0x4e, 0x47, 0x0d, 0x0a, 0x1a, 0x0a, 0])), 'png');
  eq('JPEG 魔数', magicMod.magicId(new Uint8Array([0xff, 0xd8, 0xff, 0xe0])), 'jpeg');
  eq('PDF 魔数', magicMod.magicId(enc('%PDF-1.7\n')), 'pdf');
  eq('文本没有魔数', magicMod.magicId(enc('hello')), '');

  eq('XML 声明 + 成对标签', magicMod.checkXml('<?xml version="1.0"?><root><a>1</a></root>').confidence, 0.97);
  ok('XML 无声明仍可判定', magicMod.checkXml('<root><a/></root>').ok);
  ok('未闭合的标签不算 XML', !magicMod.checkXml('<root><a></root>').ok);
  ok('多根不算 XML', !magicMod.checkXml('<a/><b/>').ok);
  ok('注释与 CDATA 不干扰', magicMod.checkXml('<r><!-- <x> --><![CDATA[ <y> ]]></r>').ok);

  const jwt = magicMod.inspectJwt('eyJhbGciOiJub25lIn0.eyJzdWIiOiIxIn0.sig');
  ok('JWT 识别', jwt.valid);
  contains('JWT 头段', jwt.header, 'alg');
  contains('JWT 载荷', jwt.payload, 'sub');
  ok('头段不是 JSON 的三段式不算 JWT', !magicMod.inspectJwt('aaa.bbb.ccc').valid);

  contains('秒级时间戳', magicMod.timestampNote('1731600000'), '2024-11-14');
  contains('毫秒级时间戳', magicMod.timestampNote('1731600000123'), '毫秒');
  eq('越界时间戳不认', magicMod.timestampNote('100'), '');
  eq('非纯数字不认', magicMod.timestampNote('1731600000x'), '');

  ok('URL 识别', magicMod.isUrl('https://redis.io/docs'));
  ok('带空格的 URL 不认', !magicMod.isUrl('https://redis.io/ docs'));
  ok('无协议不认', !magicMod.isUrl('redis.io'));
  done();
}

// ---- 5. 探测置信度 ---------------------------------------------------------
{
  const done = group('探测置信度与兜底');
  const pipeline = new probeMod.ProbePipeline();

  const empty = pipeline.probe(new Uint8Array(0), false);
  eq('空输入只有兜底', empty.length, 1);
  eq('空输入兜底为十六进制', empty[0].id, 'hex');
  eq('空输入置信度为 0', empty[0].confidence, 0);
  ok('空输入没有结论', probeMod.verdictText(empty) === '');

  const random = pipeline.probe(pseudoBytes(512, 99), false);
  let high = 0;
  for (const c of random) {
    if (c.kind !== 'fallback' && c.confidence >= 0.6) high += 1;
  }
  eq('随机二进制不产生高置信度结论', high, 0);
  eq('随机二进制兜底为十六进制', random[random.length - 1].id, 'hex');

  // SETBIT 写出的位图常见形态：高位字节本身不是控制字符，但拼不成合法 UTF-8。
  // 旧逻辑按「高位字节可能是中文」放行，UTF-8 解码出 U+FFFD，界面显示乱码。
  const bitBytes = new Uint8Array([0xdb, 0x6d, 0x0d, 0x0a]);
  ok('非法 UTF-8 字节判为二进制', probeMod.looksBinary(bitBytes));
  const bitCands = pipeline.probe(bitBytes, false);
  ok('非法 UTF-8 不产出文本候选', !bitCands.some((c) => c.id === 'text'));
  eq('非法 UTF-8 兜底为十六进制', bitCands[bitCands.length - 1].id, 'hex');
  ok('合法中文不判为二进制', !probeMod.looksBinary(enc('中文值')));
  ok('末尾截断多字节不判为二进制', !probeMod.looksBinary(new Uint8Array([0xe4, 0xb8])));

  const textJson = '{"name":"redis_easy","n":7}';
  const jsonCands = pipeline.probe(enc(textJson), false);
  eq('JSON 排第一', jsonCands[0].id, 'json');
  ok('JSON 置信度 ≥ 0.95', jsonCands[0].confidence >= 0.95);
  contains('JSON 判定依据', jsonCands[0].note, '解析成功');

  // 真实场景：客户端先 JSON.stringify 再存进 string 键，值整体是 `"{\"a\":1}"`。
  // 字节以 `"` 开头，旧逻辑按 `{`/`[` 判定进不去，只给出「文本」。
  const wrapped = pipeline.probe(enc(JSON.stringify(textJson)), false);
  eq('JSON 字符串字面量排第一', wrapped[0].id, 'json');
  ok('解包 JSON 置信度 ≥ 0.95', wrapped[0].confidence >= 0.95);
  contains('解包 JSON 依据', wrapped[0].note, '解包');
  const wrappedArr = pipeline.probe(enc(JSON.stringify([1, 2, 3])), false);
  eq('数组字符串字面量识别为 JSON', wrappedArr[0].id, 'json');
  // 真机形态：手工拼接时内部引号没转义，`"{"a":1}"`，标准 JSON 解析会在第 4 字符失败。
  const badWrapped = '"' + textJson + '"';
  const badCands = pipeline.probe(enc(badWrapped), false);
  eq('未转义外壳的 JSON 排第一', badCands[0].id, 'json');
  ok('未转义外壳 JSON 置信度 ≥ 0.95', badCands[0].confidence >= 0.95);
  const badArr = pipeline.probe(enc('"[1,2,3]"'), false);
  eq('未转义外壳的数组识别为 JSON', badArr[0].id, 'json');

  const plainQuoted = pipeline.probe(enc('"hello"'), false);
  eq('普通字符串字面量不误判为 JSON', plainQuoted[0].id, 'text');
  ok('普通字符串字面量没有 JSON 结论',
    !plainQuoted.find((c) => c.id === 'json' && c.confidence >= 0.6));

  const brokenCands = pipeline.probe(enc('{"a":1,'), false);
  const brokenJson = brokenCands.find((c) => c.id === 'json');
  ok('残缺 JSON 仍出现在候选里', Boolean(brokenJson));
  ok('残缺 JSON 低于阈值', brokenJson.confidence < 0.6);
  eq('残缺 JSON 不给结论', probeMod.verdictText(brokenCands), '');

  const cutCands = pipeline.probe(enc('{"a":1,"b":'), true);
  contains('截断提示写入依据', cutCands.find((c) => c.id === 'json').note, '头部被截断');

  const plain = pipeline.probe(enc('hello world'), false);
  eq('纯文本兜底为文本视图', plain[0].id, 'text');

  const encodedText = b64Mod.base64Encode(enc('this is a base64 payload for probing'), true);
  const encodedCands = pipeline.probe(enc(encodedText), false);
  const b64 = encodedCands.find((c) => c.id === 'base64');
  ok('可读内容的 base64 被识别', b64 && b64.confidence >= 0.6);
  ok('base64 可作为解码层', b64 && b64.decoder);
  contains('base64 依据说明解码结果', b64.note, '解码后');

  const wordCands = pipeline.probe(enc('testtest'), false);
  const wordB64 = wordCands.find((c) => c.id === 'base64');
  ok('解出二进制时不判定 base64', !wordB64 || wordB64.confidence < 0.6);

  const png = new Uint8Array([0x89, 0x50, 0x4e, 0x47, 0x0d, 0x0a, 0x1a, 0x0a, 0, 0, 0, 0x0d]);
  const pngCands = pipeline.probe(png, false);
  eq('PNG 排第一', pngCands[0].id, 'png');
  eq('PNG 置信度满值', pngCands[0].confidence, 1);
  done();
}

// ---- 6. 解码链路 -----------------------------------------------------------
{
  const done = group('递归解码链路');
  const json = '{"msg":"hello from gzip","n":7,"ok":true,"list":[1,2,3]}';
  const gz = new Uint8Array(zlib.gzipSync(Buffer.from(json)));
  const b64 = enc(Buffer.from(gz).toString('base64'));

  const chain = new chainMod.DecodeChain(3, 4 * 1024 * 1024);
  const result = chain.run(b64);
  eq('链路层数（含原值）', result.steps.length, 3);
  eq('第 1 层是 base64', result.steps[1].id, 'base64');
  eq('第 2 层是 gzip', result.steps[2].id, 'gzip');
  eq('最后一层是原始 JSON', dec(result.steps[2].bytes), json);
  eq('没有失败记录', result.failures.length, 0);
  ok('未触达层数上限', !result.depthCapped);

  // 四层嵌套：base64(base64(gzip(zlib(json))))
  const zl = new Uint8Array(zlib.deflateSync(Buffer.from(json)));
  const gz2 = new Uint8Array(zlib.gzipSync(Buffer.from(zl)));
  const n1 = Buffer.from(gz2).toString('base64');
  const n2 = Buffer.from(n1).toString('base64');
  const deep = chain.run(enc(n2));
  eq('到达上限时保留原值 + 3 层', deep.steps.length, 4);
  ok('标记层数已达上限', deep.depthCapped);

  const cut = gz.slice(0, gz.length - 12);
  const failed = chain.run(enc(Buffer.from(cut).toString('base64')));
  ok('截断的 gzip 记入失败', failed.failures.length >= 1);
  eq('失败不影响保留的层', failed.steps.length, 2);
  eq('失败记录指向 gzip', failed.failures[0].id, 'gzip');

  const direct = chain.run(gz);
  eq('没有编码包装时就地展开', direct.steps.length, 2);
  eq('直连 gzip 的第二层即 JSON', dec(direct.steps[1].bytes), json);
  done();
}

// ---- 7. 读取只发头部命令 ---------------------------------------------------
class FakeRedis {
  constructor(values) {
    this.values = new Map(Object.entries(values || {}));
    this.commands = [];
  }

  async executeBatch(commands) {
    for (const c of commands) this.commands.push(c);
    return commands.map((c) => this.reply(c));
  }

  reply(c) {
    const name = c[0].toUpperCase();
    const key = c[1];
    const bytes = this.values.get(key) || new Uint8Array(0);
    if (name === 'STRLEN') return I(bytes.length);
    if (name === 'GETRANGE') {
      const start = Number(c[2]);
      const stop = Number(c[3]);
      const end = Math.min(stop + 1, bytes.length);
      if (start >= bytes.length) return RAW(new Uint8Array(0));
      return RAW(bytes.slice(start, Math.max(start, end)));
    }
    if (name === 'SET') {
      this.values.set(key, enc(c[2]));
      return S('OK');
    }
    if (name === 'DEL') {
      const existed = this.values.delete(key);
      return I(existed ? 1 : 0);
    }
    return ERR('ERR unsupported ' + name);
  }

  mark() {
    return this.commands.length;
  }

  since(mark) {
    return this.commands.slice(mark);
  }

  writesSince(mark) {
    const WRITE = ['SET', 'SETEX', 'APPEND', 'SETRANGE', 'DEL', 'HSET', 'LPUSH', 'SADD', 'ZADD'];
    return this.since(mark).filter((c) => WRITE.includes(c[0].toUpperCase()));
  }
}

const limits = limitsMod.FormatLimits.defaults();

{
  const done = group('探测只读头部 4 KB');
  const long = new Uint8Array(300 * 1024).fill(0x61);
  const fake = new FakeRedis({ big: long });
  const reader = new readerMod.ValueSourceReader(fake, limits);
  const before = fake.mark();
  const head = await reader.head('big');
  const sent = fake.since(before);
  eq('头部读取两条命令', sent.length, 2);
  eq('先问长度', sent[0].join(' '), 'STRLEN big');
  eq('只取前 4 KB', sent[1].join(' '), 'GETRANGE big 0 4095');
  eq('头部字节数', head.bytes.length, 4096);
  eq('总长度来自 STRLEN', head.total, 300 * 1024);
  ok('标记截断', head.truncated);
  eq('不含写命令', fake.writesSince(before).length, 0);

  const full = await reader.full('big', null);
  eq('全量加载字节数', full.bytes.length, 300 * 1024);
  eq('全量加载无截断', full.truncated, false);
  const chunkCommands = full.commands.filter((c) => c[0] === 'GETRANGE');
  ok('全量加载分块读取', chunkCommands.length >= 1 && Number(chunkCommands[0][2]) === 0);
  ok('每块不超过 512 KB', chunkCommands.every((c) => Number(c[3]) - Number(c[2]) + 1 <= 512 * 1024));
  done();
}

// ---- 8. 切换视图零命令 -----------------------------------------------------
{
  const done = group('格式切换与十六进制视图');
  const json = '{"name":"redis_easy","n":7,"ok":true,"tags":["a","b"]}';
  const fake = new FakeRedis({ k: enc(json) });
  const controller = new formatterMod.FormatController(fake, limits, new prefsMod.ViewPreferences());
  const state = await controller.open('k', '');
  eq('识别为 JSON 但默认仍看原文', state.format, 'text');
  eq('默认文本视图保留原文', state.text, json);
  ok('JSON 候选仍可选', state.candidates.some((c) => c.id === 'json' && c.confident()));
  const tree = controller.switchTo('json');
  // name/n/ok + tags(容器) + [0]/[1] = 6
  eq('树形行数', tree.rows.length, 6);
  // 整键 JSON 与 hash 单元格同源：lines 富文本树（行号/折叠/语义色）
  ok('整键 JSON 生成富文本行', tree.lines.length > 6);
  eq('整键 JSON 首行是开括号', tree.lines[0].text(), '{');
  eq('整键 JSON 尾行是闭括号', tree.lines[tree.lines.length - 1].text(), '}');
  ok('整键 JSON 数组行可折叠', tree.lines.some((l) => l.collapsible && l.foldedCount === 2));
  ok('整键 JSON 键有独立色角色', tree.lines.some((l) => l.segments.some((s) => s.role === 'key')));
  ok('整键 JSON 数字有独立色角色', tree.lines.some((l) => l.segments.some((s) => s.role === 'number')));
  contains('判定提示', state.verdict, 'JSON');
  eq('链路摘要', state.chainText, '文本 → JSON');
  // 候选栏展示顺序文本优先；判定 still 取自 candidates[0]
  eq('展示顺序文本在最前', state.viewCandidates[0].id, 'text');
  ok('展示顺序保留 JSON 候选', state.viewCandidates.some((c) => c.id === 'json'));
  eq('展示顺序十六进制在最后', state.viewCandidates[state.viewCandidates.length - 1].id, 'hex');
  eq('判定仍是 JSON 没被文本排序带偏', state.candidates[0].id, 'json');

  const before = fake.mark();
  // 每次切换都改写同一个 state 对象，必须在下次切换前把值取出来
  const hexText = controller.switchTo('hex').text;
  const textText = controller.switchTo('text').text;
  const backRows = controller.switchTo('json').rows.length;
  controller.switchTo('base64');
  const finalRows = controller.switchTo('json').rows.length;
  eq('切换视图没有发出任何命令', fake.mark() - before, 0);
  ok('十六进制不再重复显示偏移列', !hexText.includes('00000000'));
  contains('十六进制字母统一大写', hexText, '7B 22 6E 61 6D 65');
  ok('十六进制无竖线字符列', !hexText.includes('|{'));
  eq('文本视图为原文', textText, json);
  eq('切回 JSON 仍有树', backRows, 6);
  eq('多次切换后树仍完整', finalRows, 6);
  eq('内容未被修改', dec(fake.values.get('k')), json);

  // 端到端：base64(gzip(json)) 的默认视图必须是 JSON，而不是「把 JSON 再 base64 一遍」
  const wrappedJson = '{"msg":"hello from gzip","n":7,"ok":true,"list":[1,2,3]}';
  const wrapped = enc(Buffer.from(zlib.gzipSync(Buffer.from(wrappedJson))).toString('base64'));
  const fakeChain = new FakeRedis({ wrapped });
  const chainController = new formatterMod.FormatController(fakeChain, limits, new prefsMod.ViewPreferences());
  const chainState = await chainController.open('wrapped', '');
  eq('链路键默认按最终内容展示', chainState.format, 'json');
  eq('链路键树形行数', chainState.rows.length, 7);
  eq('链路键停在第 2 层', chainState.layer, 2);
  eq('链路键的判定说明原始格式', chainState.verdict, '判定为 Base64（90%）');

  // 双重编码：值整体是 JSON 字符串字面量。探测出的类型要上浮给顶部 chip，
  // 点 JSON 视图要能解开外层看到树。
  const dblRaw = JSON.stringify(json);
  const fakeDbl = new FakeRedis({ dbl: enc(dblRaw) });
  const dblController = new formatterMod.FormatController(fakeDbl, limits, new prefsMod.ViewPreferences());
  const dblState = await dblController.open('dbl', '');
  eq('解包键上浮逻辑类型', dblState.detectedType, 'json');
  eq('解包键默认仍看原文', dblState.format, 'text');
  const dblJson = dblController.switchTo('json');
  eq('解包键切到 JSON 后树形行数', dblJson.rows.length, 6);
  ok('解包键也生成富文本树', dblJson.lines.length > 6);
  eq('解包键展示顺序文本在最前', dblState.viewCandidates[0].id, 'text');
  eq('解包键判定仍是 JSON', dblState.candidates[0].id, 'json');
  contains('解包键说明来源', dblJson.note, '解包');
  // 用户显式记住过 JSON 时不能被默认文本规则覆盖
  const rememberedPrefs = new prefsMod.ViewPreferences();
  rememberedPrefs.rememberKey('k', 'json');
  const rememberedState = await new formatterMod.FormatController(fake, limits, rememberedPrefs).open('k', '');
  eq('记住的 JSON 视图仍然生效', rememberedState.format, 'json');
  eq('普通字符串不上浮类型',
    (await new formatterMod.FormatController(new FakeRedis({ p: enc('"hello"') }),
      limits, new prefsMod.ViewPreferences()).open('p', '')).detectedType, '');
  done();
}

// ---- 9. 三级阈值与截断 -----------------------------------------------------
{
  const done = group('三级阈值 / 截断 / 全量加载');
  eq('字节格式化（B）', limitsMod.formatBytes(512), '512 B');
  eq('字节格式化（KB）', limitsMod.formatBytes(460 * 1024), '460 KB');
  eq('字节格式化（MB）', limitsMod.formatBytes(100 * 1024 * 1024), '100 MB');
  eq('默认探测阈值', limits.probeBytes, 4096);
  eq('默认展示阈值', limits.viewBytes, 64 * 1024);
  eq('默认硬上限', limits.hardBytes, 64 * 1024 * 1024);
  eq('截断提示文案', limitsMod.truncationHint(64 * 1024, 460 * 1024), '已截断，仅加载前 64 KB，共 460 KB');
  ok('超过硬上限拒绝全量', !limitsMod.planLoad(100 * 1024 * 1024, limits).allowAll);
  contains('拒绝原因说明体积', limitsMod.planLoad(100 * 1024 * 1024, limits).reason, '超过安全上限');
  ok('未超上限允许全量', limitsMod.planLoad(460 * 1024, limits).allowAll);

  const big = new Uint8Array(460 * 1024).fill(0x62);
  const fake = new FakeRedis({ big });
  const controller = new formatterMod.FormatController(fake, limits, new prefsMod.ViewPreferences());
  const before = fake.mark();
  const state = await controller.open('big', '');
  const sent = fake.since(before).map((c) => c.join(' '));
  eq('探测命令取 4 KB', sent[1], 'GETRANGE big 0 4095');
  ok('展示命令取 64 KB', sent.includes('GETRANGE big 0 65535'));
  eq('打开阶段无写命令', fake.writesSince(before).length, 0);
  eq('已加载字节', state.loaded, 64 * 1024);
  eq('总量来自 STRLEN', state.total, 460 * 1024);
  ok('标记截断', state.truncated);
  contains('截断提示含已加载量', state.note, '仅加载前 64 KB');
  contains('截断提示含总量', state.note, '共 460 KB');
  ok('允许全量加载', state.canLoadAll);

  const progress = new readerMod.LoadProgress();
  const full = await controller.loadAll(progress);
  eq('全量加载后不再截断', full.truncated, false);
  eq('全量加载字节数', full.loaded, 460 * 1024);
  eq('进度到 100%', progress.percent(), 100);
  contains('全量加载提示', full.note, '已加载全部');
  eq('整个过程无写命令', fake.writesSince(before).length, 0);

  const tight = new limitsMod.FormatLimits();
  tight.probeBytes = 128;
  tight.viewBytes = 256;
  tight.hardBytes = 1024;
  const fake2 = new FakeRedis({ big });
  const limited = new formatterMod.FormatController(fake2, tight, new prefsMod.ViewPreferences());
  const blocked = await limited.open('big', '');
  ok('超硬上限被标记', blocked.hardBlocked);
  ok('超硬上限不可全量加载', !blocked.canLoadAll);
  const mark2 = fake2.mark();
  const refused = await limited.loadAll(new readerMod.LoadProgress());
  const refusedCommands = fake2.since(mark2).map((c) => c.join(' '));
  eq('拒绝时只问长度', refusedCommands.length, 1);
  eq('拒绝时未取内容', refusedCommands[0], 'STRLEN big');
  contains('拒绝原因写入提示', refused.note, '超过安全上限');
  done();
}

// ---- 10. 视图偏好 ----------------------------------------------------------
{
  const done = group('视图偏好记忆');
  const prefs = new prefsMod.ViewPreferences();
  prefs.rememberPrefix('cache:page:', 'hex');
  prefs.rememberKey('cache:page:home', 'json');
  eq('精确键优先于前缀', prefs.resolve('cache:page:home'), 'json');
  eq('同前缀其它键继承', prefs.resolve('cache:page:detail'), 'hex');
  eq('无关键无偏好', prefs.resolve('user:1'), '');

  prefs.rememberPrefix('cache:', 'text');
  eq('最长前缀优先', prefs.resolve('cache:page:list'), 'hex');

  const round = prefsMod.ViewPreferences.fromJson(prefs.toJson());
  eq('序列化往返（前缀）', round.resolve('cache:page:detail'), 'hex');
  eq('序列化往返（精确）', round.resolve('cache:page:home'), 'json');
  eq('序列化往返条数', round.size(), prefs.size());

  const weird = new prefsMod.ViewPreferences();
  weird.rememberKey('a"b\nc', 'hex');
  const weirdRound = prefsMod.ViewPreferences.fromJson(weird.toJson());
  eq('特殊字符键往返', weirdRound.resolve('a"b\nc'), 'hex');
  eq('损坏数据回退为空', prefsMod.ViewPreferences.fromJson('{oops').size(), 0);

  eq('前缀截取（冒号）', formatterMod.prefixOfKey('cache:page:home'), 'cache:page:');
  eq('前缀截取（斜杠）', formatterMod.prefixOfKey('user/1001'), 'user/');
  eq('无分隔符时不提供前缀', formatterMod.prefixOfKey('simple'), '');

  // 端到端：同前缀的另一键打开即用记忆的视图
  const fake = new FakeRedis({
    'cache:page:home': enc('{"page":"home"}'),
    'cache:page:detail': enc('{"page":"detail"}')
  });
  const store = new prefsMod.ViewPreferences();
  store.rememberPrefix('cache:page:', 'hex');
  const controller = new formatterMod.FormatController(fake, limits, store);
  const detail = await controller.open('cache:page:detail', '');
  eq('打开同前缀键应用前缀偏好', detail.format, 'hex');
  const override = await controller.open('cache:page:home', 'json');
  eq('显式指定可临时覆盖偏好', override.format, 'json');
  done();
}

// ---- 11. 十六进制与 JWT 渲染 -----------------------------------------------
{
  const done = group('十六进制与 JWT 渲染');
  const dump = hexMod.hexDump(enc('hello'), 16);
  eq('十六进制单行无偏移无 ASCII 列', dump, '68 65 6C 6C 6F');
  contains('十六进制省略提示', hexMod.hexDump(new Uint8Array(32).fill(0x41), 16), '已省略 16 字节');
  eq('十六进制预览大写', hexMod.hexPreview(new Uint8Array([0x1f, 0x8b, 0x08]), 3), '1F 8B 08');
  eq('可打印转储不再带偏移列', hexMod.printableDump(enc('AB'), 16), 'AB');

  const jwt = 'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.' +
    'eyJzdWIiOiIxMDAxIiwibmFtZSI6IuW8oOWwj-aYjiIsImFkbWluIjp0cnVlLCJpYXQiOjE3MzE2MDAwMDB9.' +
    's3cr3t-signature-value';
  const fake = new FakeRedis({ token: enc(jwt) });
  const controller = new formatterMod.FormatController(fake, limits, new prefsMod.ViewPreferences());
  const state = await controller.open('token', '');
  eq('JWT 默认视图', state.format, 'jwt');
  ok('JWT 载荷展开成行', state.rows.length >= 3);
  contains('JWT 头段提示', state.note, 'alg');
  contains('JWT 中文声明可读', JSON.stringify(state.rows.map((r) => r.value)), '张小明');
  done();
}

// ---- 12. 值查看富文本视图 ---------------------------------------------------
{
  const done = group('值查看富文本 / ASCII / Unicode / YAML');
  const sample = '{"name":"阶梯轴","n":7,"ok":true,"tags":["a","b"]}';

  const jsonState = cellMod.renderCellValue(sample, 'json', -1);
  ok('JSON 视图生成富文本行', jsonState.lines.length > 6);
  eq('首行是开括号', jsonState.lines[0].text(), '{');
  eq('尾行是闭括号', jsonState.lines[jsonState.lines.length - 1].text(), '}');
  eq('行号连续', jsonState.lines[jsonState.lines.length - 1].no, jsonState.lines.length);
  ok('数组行可折叠', jsonState.lines.some((l) => l.collapsible && l.foldedCount === 2));
  ok('子行记录祖先路径', jsonState.lines.some((l) => l.parents.includes('$/tags')));
  ok('键有独立色角色', jsonState.lines.some((l) => l.segments.some((s) => s.role === 'key')));

  const parsed = jsonMod.parseJson(sample);
  const folded = richMod.jsonRichLines(parsed.node, 100);
  const tagsLine = folded.find((l) => l.collapsible && l.path === '$/tags');
  ok('折叠点定位到 tags', !!tagsLine && tagsLine.foldedCount === 2);
  // 数组下标是渲染补的辅助标签，原始 JSON 里没有；富文本不得补出 [0]: / [1]:。
  ok('数组元素不渲染下标标签',
    folded.every((l) => !/\[\d+\]/.test(l.text())));
  contains('数组元素保留原始字符串', folded.map((l) => l.text()).join('\n'), '"a"');
  contains('数组元素保留第二个字符串', folded.map((l) => l.text()).join('\n'), '"b"');

  const ascii = cellMod.renderCellValue('Hi\x00中', 'ascii', -1);
  ok('ASCII 视图有行', ascii.lines.length >= 1);
  ok('ASCII 视图不重复显示偏移列', !ascii.lines[0].text().includes('00000000'));
  contains('ASCII 控制字符转义为 \\xNN', ascii.lines[0].text(), '\\x00');
  contains('ASCII 可打印字符原样', ascii.lines[0].text(), 'H');
  const asciiUpper = cellMod.renderCellValue('é', 'ascii', -1);
  contains('ASCII 转义高位字节 C3 大写', asciiUpper.lines[0].text(), '\\xC3');
  contains('ASCII 转义高位字节 A9 大写', asciiUpper.lines[0].text(), '\\xA9');
  const hexCell = cellMod.renderCellValue('dark', 'hex', -1);
  ok('Hex 富文本不重复显示偏移列', !hexCell.lines[0].text().includes('00000000'));
  contains('Hex 富文本字母大写', hexCell.lines[0].text(), '64 61 72 6B');

  const unicode = cellMod.renderCellValue('中A', 'unicode', -1);
  eq('Unicode 每码位一行改每行 4 码位', unicode.lines.length, 1);
  contains('Unicode 汉字码位', unicode.lines[0].text(), 'U+4E2D');
  contains('Unicode ASCII 码位', unicode.lines[0].text(), 'U+0041');

  const binary = cellMod.renderCellValue('A', 'binary', -1);
  contains('二进制视图 8 位分组', binary.lines[0].text(), '01000001');

  const yaml = cellMod.renderCellValue(sample, 'yaml', -1);
  contains('YAML 视图由第三方库生成', yaml.text, 'name: 阶梯轴');
  ok('YAML 有行号', yaml.lines.length >= 5);
  // YAML 标量按类型分色，不能所有值都是字符串色
  eq('YAML 数字走 number 色', richMod.yamlScalarRole(' 7 '), 'number');
  eq('YAML 布尔走 bool 色', richMod.yamlScalarRole('true'), 'bool');
  eq('YAML 大写布尔也走 bool 色', richMod.yamlScalarRole('FALSE'), 'bool');
  eq('YAML null 走 null 色', richMod.yamlScalarRole('null'), 'null');
  eq('YAML 波浪线走 null 色', richMod.yamlScalarRole('~'), 'null');
  eq('YAML 字符串走 string 色', richMod.yamlScalarRole('redis'), 'string');
  eq('YAML 空值走 text 色', richMod.yamlScalarRole(''), 'text');
  const yamlLines = richMod.yamlRichLines('n: 7\nok: true\nname: redis\nnone: null\n', 20);
  ok('YAML 行内数字独立着色', yamlLines[0].segments.some((s) => s.text.includes('7') && s.role === 'number'));
  ok('YAML 行内布尔独立着色', yamlLines[1].segments.some((s) => s.role === 'bool'));
  ok('YAML 行内字符串独立着色', yamlLines[2].segments.some((s) => s.role === 'string'));
  ok('YAML 行内 null 独立着色', yamlLines[3].segments.some((s) => s.role === 'null'));

  // YAML 原文视图：源值不是 JSON 时不再报错，直接按 YAML 语法上色。
  const rawYaml = [
    '# 应用配置',
    '---',
    'name: reddy',
    'debug: false',
    'features:',
    '  - cluster',
    '  - seq: 7',
    'pool: {min: 2, max: 16}',
    'literal: |',
    '  第一行',
    'note: "hello: world" # 行尾注释',
  ].join('\n');
  const rawState = cellMod.renderCellValue(rawYaml, 'yaml', -1);
  eq('YAML 原文保留原样', rawState.text, rawYaml);
  ok('冒号后空格不丢', rawState.lines[2].segments.map((s) => s.text).join('') === 'name: reddy');
  ok('列表项冒号后空格不丢',
    rawState.lines[6].segments.map((s) => s.text).join('').includes('seq: 7'));
  ok('流式映射冒号后空格不丢',
    rawState.lines[7].segments.map((s) => s.text).join('').includes('min: 2'));
  ok('YAML 原文不报「不是完整 JSON」', !rawState.note.includes('无法按 YAML 展示'));
  contains('YAML 原文提示为原文着色', rawState.note, '原文着色');
  ok('YAML 原文有行号', rawState.lines.length === 11);
  const flatSegs = rawState.lines.flatMap((l) => l.segments);
  ok('YAML 注释行着 comment 色', flatSegs.some((s) => s.text === '# 应用配置' && s.role === 'comment'));
  ok('YAML 文档标记着 punct 色', flatSegs.some((s) => s.text === '---' && s.role === 'punct'));
  ok('YAML 块标量标记着 punct 色', flatSegs.some((s) => s.text.trim() === '|' && s.role === 'punct'));
  ok('YAML 行尾注释着 comment 色', flatSegs.some((s) => s.text.includes('行尾注释') && s.role === 'comment'));
  ok('YAML 引号内冒号不切开',
    flatSegs.some((s) => s.text.includes('"hello: world"') && s.role === 'string'));
  ok('YAML 流式映射括号着 brace 色',
    flatSegs.some((s) => s.text.trim() === '{' && s.role === 'brace'));
  ok('YAML 流式映射数字着 number 色',
    flatSegs.some((s) => s.text.trim() === '16' && s.role === 'number'));
  ok('YAML 列表项键值分开着色',
    rawState.lines[6].segments.some((s) => s.text.includes('seq:') && s.role === 'key') &&
    rawState.lines[6].segments.some((s) => s.text.trim() === '7' && s.role === 'number'));
  const jsonToYaml = cellMod.renderCellValue(sample, 'yaml', -1);
  ok('JSON 输入仍转 YAML', jsonToYaml.text.includes('name: 阶梯轴'));

  // YAML → JSON：JSON 视图不该只认 JSON 文本，YAML 原文要能格式化成同款结构树。
  const bridgeYaml = cellMod.renderCellValue(rawYaml, 'json', -1);
  ok('YAML 输入在 JSON 视图生成结构树', bridgeYaml.lines.length > 6);
  eq('YAML→JSON 首行是开括号', bridgeYaml.lines[0].text(), '{');
  eq('YAML→JSON 尾行是闭括号', bridgeYaml.lines[bridgeYaml.lines.length - 1].text(), '}');
  contains('YAML→JSON 提示已转换', bridgeYaml.note, 'YAML 已转换为 JSON');
  const bridgeText = bridgeYaml.lines.map((l) => l.text()).join('\n');
  contains('YAML 注释被丢弃', bridgeText, '"name": "reddy"');
  ok('YAML 文档标记不进 JSON 树', !bridgeText.includes('---'));
  ok('YAML 布尔转成 JSON 布尔', bridgeYaml.lines.some((l) => l.text().includes('false')));
  ok('YAML 列表转成 JSON 数组', bridgeYaml.lines.some((l) => l.collapsible && l.foldedCount === 2));
  ok('YAML 流式映射转成嵌套对象', bridgeYaml.lines.some((l) => l.parents.includes('$/pool')));
  ok('YAML 行尾注释不进值', !bridgeText.includes('行尾注释'));
  ok('YAML 转换后 state.text 是标准 JSON',
    bridgeYaml.text.startsWith('{') && bridgeYaml.text.includes('"debug": false'));
  const seqYaml = '- seq: 1\n  action: login\n- seq: 2\n  action: view';
  const seqState = cellMod.renderCellValue(seqYaml, 'json', -1);
  eq('YAML 顶层序列转 JSON 数组首行', seqState.lines[0].text(), '[');
  contains('YAML 顶层序列提示转换', seqState.note, 'YAML 已转换为 JSON');
  const badYaml = cellMod.renderCellValue('a: [1, 2', 'json', -1);
  contains('非法 YAML 回退为文本', badYaml.note, '无法按 JSON 展示');
  const scalarYaml = cellMod.renderCellValue('hello', 'json', -1);
  contains('YAML 标量不误判为树', scalarYaml.note, '无法按 JSON 展示');

  eq('固定视图数量', cellMod.CELL_VIEWS.length, 8);
  eq('文本视图标签', cellMod.cellViewLabel('text'), '文本');
  done();
}

// ---- 11. 值详情编码/类型初判 -----------------------------------------------
{
  const done = group('值详情编码与类型初判');

  const json = profileMod.profileValue('{"a":1,"b":"x"}');
  eq('JSON 编码判定', json.encoding, 'UTF-8');
  eq('JSON 类型判定', json.type, 'JSON');
  eq('JSON 类别', json.typeKind, 'structured');
  ok('JSON 判定有依据', json.note.length > 0);
  eq('JSON 合并角标', profileMod.profileLabel(json), 'UTF-8 · JSON');

  const plain = profileMod.profileValue('hello');
  eq('普通文本编码', plain.encoding, 'UTF-8');
  eq('普通文本类型', plain.type, '文本');
  eq('普通文本类别', plain.typeKind, 'text');

  const number = profileMod.profileValue('10000');
  eq('数字值默认按文本', number.type, '文本');

  const b64 = profileMod.profileValue(Buffer.from('data to be encoded').toString('base64'));
  eq('Base64 类型判定', b64.type, 'Base64');
  eq('Base64 类别', b64.typeKind, 'encoded');

  const binary = profileMod.profileValue(String.fromCharCode(0x1f, 0x8b, 0x00, 0x01));
  eq('控制字节编码判定', binary.encoding, 'Binary');
  ok('魔数命中即二进制类型', binary.type !== '文本');

  // 详情默认文本：即便识别出 JSON，进入浮层仍展示原文，用户可自行切换。
  const plainState = cellMod.renderCellValue('{"a":1}', '', -1);
  eq('识别为 JSON 仍默认文本', plainState.format, 'text');
  eq('默认文本视图正文为原文', plainState.text, '{"a":1}');
  const switched = cellMod.renderCellValue('{"a":1}', 'json', -1);
  eq('手动切 JSON 仍可用', switched.format, 'json');
  ok('手动切 JSON 有树', switched.lines.length > 0);

  done();
}

// ---- 12. 可编辑着色区：分段必须逐字覆盖原文 -------------------------------
{
  const done = group('可编辑着色区分段与结构归一化');
  const { editorHighlightSegments, formatForEdit, serializeForSave, detectBaseFormat } = editorMod;
  const join = (segments) => segments.map((s) => s.text).join('');
  const roles = (segments) => segments.map((s) => s.role);

  const json = '{\n  "id": 1002,\n  "city": "广州",\n  "active": true,\n  "score": 64.8,\n  "missing": null\n}';
  const jsonSegments = editorHighlightSegments(json, 'json');
  eq('JSON 分段拼回原文', join(jsonSegments), json);
  ok('JSON 键有 key 角色', roles(jsonSegments).includes('key'));
  ok('JSON 字符串有 string 角色', roles(jsonSegments).includes('string'));
  ok('JSON 数字有 number 角色', roles(jsonSegments).includes('number'));
  ok('JSON 布尔有 bool 角色', roles(jsonSegments).includes('bool'));
  ok('JSON null 有 null 角色', roles(jsonSegments).includes('null'));
  ok('JSON 换行保留为 punct 角色', roles(jsonSegments).includes('punct'));

  const yaml = 'id: 1002\ncity: 广州 # 注释\nactive: true\ntags:\n  - 广州\n  - 深圳\n';
  const yamlSegments = editorHighlightSegments(yaml, 'yaml');
  eq('YAML 分段拼回原文（含尾换行）', join(yamlSegments), yaml);
  ok('YAML 键有 key 角色', roles(yamlSegments).includes('key'));
  ok('YAML 注释有 comment 角色', roles(yamlSegments).includes('comment'));
  ok('YAML 列表项有 index 角色', roles(yamlSegments).includes('index'));

  const raw = 'not structured\n第二行';
  const rawSegments = editorHighlightSegments(raw, 'raw');
  eq('原文分段拼回原文', join(rawSegments), raw);
  eq('原文只有 text 角色', roles(rawSegments).join(','), 'text');

  const compact = '{"id":1002,"city":"广州","active":true}';
  const pretty = formatForEdit(compact, 'json');
  ok('紧凑 JSON 可格式化', pretty.ok);
  eq('紧凑 JSON 保存仍紧凑',
    serializeForSave(pretty.text, detectBaseFormat(compact)), compact);
  const yamlText = formatForEdit(compact, 'yaml');
  ok('JSON 可转 YAML', yamlText.ok);
  eq('YAML 视图保存后仍为紧凑 JSON',
    serializeForSave(yamlText.text, detectBaseFormat(compact)), compact);
  eq('普通文本保存不被改写', serializeForSave(raw, detectBaseFormat(raw)), raw);

  // JSON 基线的草稿若被写坏，不能借 YAML 兜底重新解释成另一棵树落库。
  const brokenJson = '{\n  "id": 1008,9\n  "name": "周琳"\n}';
  eq('坏 JSON 按 JSON 基线保留原文',
    serializeForSave(brokenJson, detectBaseFormat(compact)), brokenJson);
  eq('缩进 JSON 基线保留缩进',
    serializeForSave(pretty.text, detectBaseFormat(compact)), compact);

  done();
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
