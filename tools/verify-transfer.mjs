/**
 * 导出导入与诊断信息单测：脱敏、日志尾部截断、版本闸门、凭据不入文件。
 * 用法：node tools/verify-transfer.mjs
 */
import { mkdir, writeFile, readFile } from 'node:fs/promises';
import { join, dirname } from 'node:path';
import { fileURLToPath, pathToFileURL } from 'node:url';

const HERE = dirname(fileURLToPath(import.meta.url));
const ROOT = join(HERE, '..');
const OUT = join(ROOT, '.verify-transfer');

async function load(name) {
  const src = await readFile(join(ROOT, name), 'utf8');
  const target = join(OUT, name.replace(/\.ets$/, '.ts'));
  await mkdir(dirname(target), { recursive: true });
  const patched = src.replace(/from '(\.[^']+)'/g,
    (whole, spec) => spec.endsWith('.ts') ? whole : "from '" + spec + ".ts'");
  await writeFile(target, patched, 'utf8');
  return await import(pathToFileURL(target).href);
}

await load('entry/src/main/ets/common/logger/Redact.ets');
const diag = await load('entry/src/main/ets/format/Diagnostics.ets');
await load('entry/src/main/ets/service/connection/ConnectionOptions.ets');
const profileMod = await load('entry/src/main/ets/storage/ConnectionProfile.ets');
const transfer = await load('entry/src/main/ets/storage/ProfileTransfer.ets');

const failures = [];
let checks = 0;
function ok(label, value) {
  checks += 1;
  if (!value) failures.push(label + ' -> expected truthy, got ' + JSON.stringify(value));
}
function eq(label, actual, expected) {
  checks += 1;
  if (actual !== expected) {
    failures.push(label + ' -> expected ' + JSON.stringify(expected) + ' got ' + JSON.stringify(actual));
  }
}

// ---------------------------------------------------------------- 主机打码
eq('IPv4 保留两段', diag.maskHost('10.20.31.47'), '10.20.*.*');
eq('IPv4 单段主机', diag.maskHost('192.168.1.9'), '192.168.*.*');
eq('域名保留首段', diag.maskHost('redis-prod.internal'), 'red***');
ok('IPv6 不暴露分组', diag.maskHost('fe80::1c2d:3e4f:5a6b:7c8d').indexOf(':****') > 0);
eq('空主机占位', diag.maskHost('   '), '-');
eq('拓扑标签 standalone', diag.topologyLabel('standalone'), '单机');
eq('拓扑标签 sentinel', diag.topologyLabel('sentinel'), 'Sentinel');
eq('拓扑标签未知', diag.topologyLabel(''), '未连接');

// ---------------------------------------------------------------- 日志尾部
const many = [];
for (let i = 0; i < 260; i++) {
  many.push('line ' + i);
}
const tail = diag.tailLogs(many, 200);
eq('只保留 200 行', tail.lines.length, 200);
eq('省略 60 行', tail.omitted, 60);
eq('保留最后一行', tail.lines[199], 'line 259');
eq('短日志不截断', diag.tailLogs(many.slice(0, 5), 200).omitted, 0);
eq('limit 0 全部省略', diag.tailLogs(many, 0).lines.length, 0);

// ---------------------------------------------------------------- 诊断文本
const input = new diag.DiagnosticInput();
input.appVersion = '1.0.0';
input.buildTime = '2026-12-04 20:00';
input.buildId = 'local';
input.targetApi = '26';
input.deviceModel = 'HarmonyOS Phone';
input.osVersion = '6.0.0';
input.sdkApi = '26';
input.networkType = 'WiFi';
input.topology = 'standalone';
input.host = '10.20.31.47';
input.port = 6379;
input.db = 0;
input.connected = true;
input.profileCount = 3;
input.logLines = ['token=abc123 连接成功', 'password: hunter2 握手完成', '普通日志一行'];
const text = diag.buildDiagnostics(input, 1764858000000);
ok('含版本行', text.indexOf('版本：1.0.0') >= 0);
ok('含设备型号', text.indexOf('型号：HarmonyOS Phone') >= 0);
ok('含网络类型', text.indexOf('网络：WiFi') >= 0);
ok('主机已打码', text.indexOf('10.20.*.*:6379') >= 0);
ok('不含完整主机', text.indexOf('10.20.31.47') < 0);
ok('token 被替换', text.indexOf('abc123') < 0 && text.indexOf('<redacted>') >= 0);
ok('password 被替换', text.indexOf('hunter2') < 0);
ok('普通日志保留', text.indexOf('普通日志一行') >= 0);
ok('未连接不写地址', diag.buildDiagnostics(Object.assign(new diag.DiagnosticInput(), { connected: false }),
  1764858000000).indexOf('地址：') < 0);

// ---------------------------------------------------------------- 导出
function makeProfile(id, host, port, passwordLike, pending) {
  const p = new profileMod.ConnectionProfile();
  p.id = id;
  p.name = host + ':' + port;
  p.host = host;
  p.port = port;
  p.db = 0;
  p.topology = 'standalone';
  p.credentialRef = passwordLike ? id : '';
  p.credentialPending = pending === true;
  p.updatedAt = 1;
  return p;
}
const p1 = makeProfile('standalone|10.20.31.47|6379|0|-', '10.20.31.47', 6379, true, false);
const p2 = makeProfile('standalone|10.20.31.48|6379|0|-', '10.20.31.48', 6379, false, false);
const folders = [];
const folder = new profileMod.FolderRec();
folder.id = 'f1';
folder.name = '生产';
folders.push(folder);
const nodes = [];
const nodeA = new profileMod.TreeNodeRef();
nodeA.kind = 'folder';
nodeA.id = 'f1';
nodeA.parentId = '';
nodes.push(nodeA);
const nodeB = new profileMod.TreeNodeRef();
nodeB.kind = 'entry';
nodeB.id = p1.id;
nodeB.parentId = 'f1';
nodes.push(nodeB);
const nodeC = new profileMod.TreeNodeRef();
nodeC.kind = 'entry';
nodeC.id = p2.id;
nodeC.parentId = '';
nodes.push(nodeC);

const exported = transfer.exportProfiles([p1, p2], folders, nodes, '1.0.0', 1764858000000);
ok('导出带 schema', exported.indexOf('"schema":"reddy.profiles"') >= 0);
ok('导出带版本', exported.indexOf('"schemaVersion":1') >= 0);
ok('导出不含 credentialRef 字段', exported.indexOf('credentialRef') < 0);
ok('导出不含密码明文', exported.indexOf('hunter2') < 0);
ok('导出保留「是否有密码」标记', exported.indexOf('"hasCredential":true') >= 0);
ok('导出保留文件夹', exported.indexOf('"name":"生产"') >= 0);
ok('导出保留树关系', exported.indexOf('"parentId":"f1"') >= 0);

// ---------------------------------------------------------------- 导入
const imported = transfer.importProfiles(exported);
ok('导入成功', imported.ok);
eq('导入两条连接', imported.profiles.length, 2);
eq('导入一个文件夹', imported.folders.length, 1);
eq('导入节点三条', imported.nodes.length, 3);
const first = imported.profiles[0];
eq('导入后无凭据引用', first.credentialRef, '');
ok('原来有密码的标记为待补全', first.credentialPending);
ok('原来无密码的不待补全', !imported.profiles[1].credentialPending);
ok('待补全连接不可直接连', !first.readyToConnect());
ok('无密码连接可直接连', imported.profiles[1].readyToConnect());

const badVersion = JSON.parse(exported);
badVersion.schemaVersion = 2;
const rejected = transfer.importProfiles(JSON.stringify(badVersion));
ok('高版本被拒绝', !rejected.ok);
ok('拒绝说明所需版本', rejected.reason.indexOf('v2') >= 0 && rejected.reason.indexOf('升级') >= 0);

ok('非 JSON 拒绝', !transfer.importProfiles('not json').ok);
ok('缺 schema 拒绝', !transfer.importProfiles('{"profiles":[]}').ok);
ok('空内容拒绝', !transfer.importProfiles('   ').ok);

const partial = JSON.parse(exported);
partial.profiles.push({ id: 'x', host: '', port: 0 });
const skipped = transfer.importProfiles(JSON.stringify(partial));
ok('坏记录被跳过', skipped.ok && skipped.skipped === 1);

const brokenTree = JSON.parse(exported);
brokenTree.nodes = [{ kind: 'entry', id: 'ghost', parentId: '' }];
const repaired = transfer.importProfiles(JSON.stringify(brokenTree));
eq('悬空节点被丢弃', repaired.nodes.length, 2);
ok('连接仍在树里', repaired.nodes.every((n) => n.kind === 'entry'));

// ---------------------------------------------------------------- 持久化往返
const doc = profileMod.stringifyProfiles([first], ['f1'], folders, nodes);
const roundTrip = profileMod.parseProfiles(doc);
ok('待补全标记可持久化', roundTrip.profiles[0].credentialPending);
eq('凭据引用仍为空', roundTrip.profiles[0].credentialRef, '');

// ---------------------------------------------------------------- 结果
if (checks === 0) {
  failures.push('没有任何断言被执行');
}
for (const failure of failures) {
  console.error('FAIL ' + failure);
}
console.log('verify-transfer: ' + (checks - failures.length) + '/' + checks + ' passed');
if (failures.length > 0) {
  process.exit(1);
}
