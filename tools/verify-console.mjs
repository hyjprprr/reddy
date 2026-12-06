/**
 * 控制台增强单测：参数切分/补全、结构化回复渲染。
 * 用法：node tools/verify-console.mjs
 */
import { mkdir, writeFile, readFile } from 'node:fs/promises';
import { join, dirname } from 'node:path';
import { fileURLToPath, pathToFileURL } from 'node:url';

const HERE = dirname(fileURLToPath(import.meta.url));
const ROOT = join(HERE, '..');
const OUT = join(ROOT, '.verify-console');

async function load(name) {
  const src = await readFile(join(ROOT, name), 'utf8');
  const target = join(OUT, name.replace(/\.ets$/, '.ts'));
  await mkdir(dirname(target), { recursive: true });
  // Node 的 ESM 解析不像 ArkTS 那样自动补扩展名，复制时统一补 .ts。
  const patched = src.replace(/from '(\.[^']+)'/g,
    (whole, spec) => spec.endsWith('.ts') ? whole : "from '" + spec + ".ts'");
  await writeFile(target, patched, 'utf8');
  return await import(pathToFileURL(target).href);
}

const cmd = await load('entry/src/main/ets/shell/ConsoleCommand.ets');
await load('entry/src/main/ets/protocol/resp/Utf8.ets');
const resp = await load('entry/src/main/ets/protocol/resp/RespValue.ets');
await load('entry/src/main/ets/data/RespRead.ets');
const line = await load('entry/src/main/ets/shell/ConsoleLine.ets');

const failures = [];
let checks = 0;
function ok(label, value) {
  checks += 1;
  if (!value) failures.push(label + ' -> expected truthy, got ' + JSON.stringify(value));
}
function eq(label, actual, expected) {
  checks += 1;
  if (actual !== expected) failures.push(label + ' -> expected ' + JSON.stringify(expected) + ' got ' + JSON.stringify(actual));
}

// ---- 参数切分回归 ----
eq('引号内空格不拆', cmd.splitCommand('SET k "hello world"').args.join('|'), 'SET|k|hello world');
eq('空串参数保留', cmd.splitCommand('SET k ""').args.length, 3);
ok('未闭合引号报错', cmd.splitCommand('SET k "oops').error.length > 0);

// ---- 补全 ----
const commands = ['GET', 'GETSET', 'SET', 'SCAN'];
const keys = ['user:1', 'user:2', 'order:1'];
eq('命令前缀补全', cmd.completeInput('GE', commands, keys).join(','), 'GET,GETSET');
eq('参数位补键名', cmd.completeInput('GET user:', commands, keys).join(','), 'user:1,user:2');
eq('完整命令不重复候选', cmd.completeInput('GET', commands, keys).length, 1);
eq('最后一个 token 被替换', cmd.replaceLastToken('GET user:1', 'user:2'), 'GET user:2 ');
eq('首 token 替换补空格', cmd.replaceLastToken('GE', 'GET'), 'GET ');

// ---- 结构化回复渲染 ----
const utf8 = (text) => new TextEncoder().encode(text);
const bulk = (text) => new resp.RespBulk(utf8(text));
let lines = line.replyLines(bulk('line1\nline2'));
eq('多行 bulk 拆行', lines.length, 2);
eq('第二行内容', lines[1].text, 'line2');
eq('空值提示', line.replyLines(new resp.RespNull())[0].text, '(nil)');
eq('空数组提示', line.replyLines(new resp.RespArray([]))[0].text, '空列表');

lines = line.replyLines(new resp.RespArray([bulk('a'), new resp.RespInteger(2, '2')]));
eq('数组首行标题', lines[0].text, '数组[2]');
eq('数组成员带序号', lines[1].text, '1. a');
eq('嵌套成员缩进', lines[1].indent, 1);
eq('整数成员', lines[2].text, '2. 2');

const map = new resp.RespMap([
  new resp.RespMapEntry(bulk('f1'), bulk('v1')),
  new resp.RespMapEntry(bulk('f2'), new resp.RespArray([bulk('a'), bulk('b')]))
]);
lines = line.replyLines(map);
eq('映射首行标题', lines[0].text, '映射[2]');
eq('映射键值同行', lines[1].text, 'f1: v1');
eq('映射嵌套数组标题', lines[2].text, 'f2: 数组[2]');
eq('映射嵌套缩进', lines[3].indent, 2);
eq('映射嵌套序号', lines[3].text, '1. a');

lines = line.replyLines(new resp.RespErrorReply('WRONGTYPE bad'));
eq('错误原样保留', lines[0].text, 'WRONGTYPE bad');
eq('错误类型标记', lines[0].kind, 'err');

const many = [];
for (let i = 0; i < 205; i++) many.push(bulk('v' + i.toString()));
lines = line.replyLines(new resp.RespArray(many));
ok('超长数组给出截断提示', lines[lines.length - 1].text.includes('已省略 5 项'));
eq('超长数组行数上限', lines.length, 202);

console.log(`控制台单测：${failures.length === 0 ? '全部通过' : '失败 ' + failures.length + ' 项'}（${checks} 项断言）`);
for (const f of failures) console.log('  - ' + f);
if (failures.length > 0) process.exitCode = 1;
