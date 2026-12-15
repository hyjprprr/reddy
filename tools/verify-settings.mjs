/**
 * 设置中心纯逻辑单测：三层解析、覆盖跟随、阈值校验、迁移链、损坏回落。
 * 用法：node tools/verify-settings.mjs
 */
import { mkdir, writeFile, readFile, readdir } from 'node:fs/promises';
import { join, dirname } from 'node:path';
import { fileURLToPath, pathToFileURL } from 'node:url';

const HERE = dirname(fileURLToPath(import.meta.url));
const ROOT = join(HERE, '..');
const OUT = join(ROOT, '.verify-settings');

function rewriteImports(code) {
  return code.replace(/(\bfrom\s+['"])(\.[^'"]+)(['"])/g, (whole, pre, spec, post) => {
    if (/\.[A-Za-z0-9]+$/.test(spec)) return whole;
    return pre + spec + '.ts' + post;
  });
}

await mkdir(join(OUT, 'service/settings'), { recursive: true });
for (const name of ['SettingsModel', 'SettingsStore', 'RefreshInterval']) {
  const code = await readFile(join(ROOT, 'entry/src/main/ets/service/settings', name + '.ets'), 'utf8');
  await writeFile(join(OUT, 'service/settings', name + '.ts'), rewriteImports(code), 'utf8');
}
const m = await import(pathToFileURL(join(OUT, 'service/settings/SettingsModel.ts')).href);
const r = await import(pathToFileURL(join(OUT, 'service/settings/RefreshInterval.ts')).href);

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
function group(name, fn) {
  const start = checks;
  fn();
  const total = checks - start;
  console.log(`  ${failures.length === 0 ? 'PASS' : 'FAIL'}  ${name}  ${total} 断言`);
}

group('默认值表完整', () => {
  const defs = m.settingDefs();
  eq('设置项数量', defs.length, 12);
  eq('引擎默认 ArkTS', m.defaultValue(m.KEY_ENGINE), 'arkts');
  eq('主题默认跟随系统', m.defaultValue(m.KEY_THEME), 'system');
  eq('探测默认 4KB', m.defaultValue(m.KEY_PROBE_BYTES), '4096');
  eq('展示默认 64KB', m.defaultValue(m.KEY_VIEW_BYTES), '65536');
  eq('硬上限默认 64MB', m.defaultValue(m.KEY_HARD_BYTES), '67108864');
  eq('刷新默认关闭', m.defaultValue(m.KEY_REFRESH_INTERVAL), '0');
  eq('危险确认默认每次', m.defaultValue(m.KEY_DANGER_CONFIRM), 'always');
  eq('未知项默认空串', m.defaultValue('no.such.key'), '');
  eq('未知项查找失败', m.findDef('no.such.key'), undefined);
  ok('scope 表齐全', defs.every(d => [m.SCOPE_APP, m.SCOPE_CONNECTION, m.SCOPE_SESSION].includes(d.scope)));
  ok('同一 key 只定义一次', new Set(defs.map(d => d.key)).size === defs.length);
  eq('外观分组四项', m.appearanceKeys().length, 4);
  eq('阈值分组三项', m.limitKeys().length, 3);
});

group('三层解析顺序', () => {
  const doc = m.emptyDocument();
  const session = [];
  eq('空文档取默认', m.resolveValue(doc, m.KEY_THEME, 'c1', session), 'system');
  m.applyUpdate(doc, m.KEY_THEME, 'dark', '', session);
  eq('应用级生效', m.resolveValue(doc, m.KEY_THEME, 'c1', session), 'dark');
  m.applyUpdate(doc, m.KEY_THEME, 'light', 'c1', session);
  eq('连接覆盖优先', m.resolveValue(doc, m.KEY_THEME, 'c1', session), 'light');
  eq('其他连接不受影响', m.resolveValue(doc, m.KEY_THEME, 'c2', session), 'dark');
  ok('c1 不再跟随应用', !m.followsApp(doc, m.KEY_THEME, 'c1'));
  ok('c2 仍跟随应用', m.followsApp(doc, m.KEY_THEME, 'c2'));
  m.applyUpdate(doc, m.KEY_THEME, 'system', '', session);
  eq('应用默认变化不推走覆盖值', m.resolveValue(doc, m.KEY_THEME, 'c1', session), 'light');
  eq('未覆盖连接跟随新默认', m.resolveValue(doc, m.KEY_THEME, 'c2', session), 'system');
  m.clearOverride(doc, m.KEY_THEME, 'c1');
  eq('清覆盖回落应用默认', m.resolveValue(doc, m.KEY_THEME, 'c1', session), 'system');
  m.applyUpdate(doc, m.KEY_SESSION_EXEMPT, 'true', '', session);
  eq('会话级生效', m.resolveValue(doc, m.KEY_SESSION_EXEMPT, 'c1', session), 'true');
  ok('会话级不进文档', !doc.app.some(v => v.key === m.KEY_SESSION_EXEMPT));
  const fresh = m.emptyDocument();
  eq('重启后会话消失', m.resolveValue(fresh, m.KEY_SESSION_EXEMPT, 'c1', []), 'false');
});

group('写入校验与旧值保留', () => {
  const doc = m.emptyDocument();
  const session = [];
  ok('未知 key 被拒绝', !m.applyUpdate(doc, 'no.key', 'x', '', session));
  ok('非法枚举被拒绝', !m.applyUpdate(doc, m.KEY_THEME, 'purple', '', session));
  eq('拒绝后旧值不变', m.resolveValue(doc, m.KEY_THEME, '', session), 'system');
  ok('非数字阈值被拒绝', !m.applyUpdate(doc, m.KEY_VIEW_BYTES, 'abc', '', session));
  ok('负数阈值被拒绝', !m.applyUpdate(doc, m.KEY_PROBE_BYTES, '-1', '', session));
  ok('破坏单调关系被拒绝', !m.applyUpdate(doc, m.KEY_VIEW_BYTES, '100', '', session));
  eq('拒绝后阈值仍 64KB', m.resolveValue(doc, m.KEY_VIEW_BYTES, '', session), '65536');
  ok('合法阈值通过', m.applyUpdate(doc, m.KEY_VIEW_BYTES, '16384', '', session));
  eq('合法阈值生效', m.resolveValue(doc, m.KEY_VIEW_BYTES, '', session), '16384');
  ok('连接级覆盖更小阈值通过', m.applyUpdate(doc, m.KEY_VIEW_BYTES, '8192', 'c1', session));
  eq('连接级阈值独立', m.resolveValue(doc, m.KEY_VIEW_BYTES, 'c1', session), '8192');
  ok('覆盖值不能破坏与硬上限关系', !m.applyUpdate(doc, m.KEY_HARD_BYTES, '100', 'c1', session));
  eq('失败不影响其他连接', m.resolveValue(doc, m.KEY_HARD_BYTES, 'c2', session), '67108864');
});

group('自定义刷新频率', () => {
  eq('预设档含关闭与常用秒数', r.REFRESH_PRESETS.join(','), '0,1,3,5,10');
  eq('上限一小时', r.REFRESH_MAX_SECONDS, 3600);
  eq('空串按关闭', r.parseRefreshSeconds(''), 0);
  eq('非法文本按关闭', r.parseRefreshSeconds('abc'), 0);
  eq('负数按关闭', r.parseRefreshSeconds('-3'), 0);
  eq('超限按关闭', r.parseRefreshSeconds('3601'), 0);
  eq('小数按关闭', r.parseRefreshSeconds('1.5'), 0);
  eq('自定义 45 秒', r.parseRefreshSeconds('45'), 45);
  eq('关闭文案', r.refreshLabel(0), '关闭');
  eq('预设文案', r.refreshLabel(10), '10s');
  eq('自定义文案', r.refreshLabel(45), '45s');
  ok('0 是预设', r.isPreset(0));
  ok('10 是预设', r.isPreset(10));
  ok('45 不是预设', !r.isPreset(45));
  eq('关闭时按钮显示手动', r.countdownText(0, 0, false), '手动');
  eq('倒计时显示剩余秒数', r.countdownText(5, 3, false), '3s');
  eq('暂停时冻结', r.countdownText(5, 3, true), '暂停');
  const doc = m.emptyDocument();
  const session = [];
  ok('设置接受自定义秒数', m.applyUpdate(doc, m.KEY_REFRESH_INTERVAL, '45', '', session));
  eq('自定义秒数读回', m.resolveValue(doc, m.KEY_REFRESH_INTERVAL, '', session), '45');
  ok('设置拒绝超限秒数', !m.applyUpdate(doc, m.KEY_REFRESH_INTERVAL, '9999', '', session));
  eq('拒绝后保留原值', m.resolveValue(doc, m.KEY_REFRESH_INTERVAL, '', session), '45');
  ok('设置拒绝小数', !m.applyUpdate(doc, m.KEY_REFRESH_INTERVAL, '2.5', '', session));
  ok('设置接受关闭', m.applyUpdate(doc, m.KEY_REFRESH_INTERVAL, '0', '', session));
});

group('迁移链与损坏回落', () => {
  const v1 = m.parseDocument(JSON.stringify({ 'theme.mode': 'dark', 'display.monoFont': 'large' }));
  ok('v1 识别为旧结构', v1.doc.schemaVersion === 3);
  eq('v1 主题保留', m.resolveValue(v1.doc, m.KEY_THEME, '', []), 'dark');
  eq('v1 字号保留', m.resolveValue(v1.doc, m.KEY_MONO_FONT, '', []), 'large');
  const v2 = m.parseDocument(JSON.stringify({ schemaVersion: 2, app: [{ key: m.KEY_THEME, value: 'light' }] }));
  ok('v2 迁移到 v3', v2.doc.schemaVersion === 3);
  eq('v2 取值保留', m.resolveValue(v2.doc, m.KEY_THEME, '', []), 'light');
  eq('v2 无 connections 补数组', Array.isArray(v2.doc.connections), true);
  const bad = m.parseDocument('{ broken json');
  ok('损坏数据标记', bad.damaged);
  eq('损坏回落到默认', m.resolveValue(bad.doc, m.KEY_THEME, '', []), 'system');
  const future = m.parseDocument(JSON.stringify({ schemaVersion: 99, app: [] }));
  ok('未来版本拒绝使用', future.damaged);
  const empty = m.parseDocument('');
  ok('空串不算损坏', !empty.damaged);
  const round = m.parseDocument(m.serializeDocument(v1.doc));
  eq('序列化往返主题不变', m.resolveValue(round.doc, m.KEY_THEME, '', []), 'dark');
  ok('序列化不含会话层', m.serializeDocument(v1.doc).indexOf('session.confirmExempt') < 0);
});

group('恢复默认按分组', () => {
  const doc = m.emptyDocument();
  const session = [];
  m.applyUpdate(doc, m.KEY_THEME, 'dark', '', session);
  m.applyUpdate(doc, m.KEY_MONO_FONT, 'large', '', session);
  m.applyUpdate(doc, m.KEY_DANGER_CONFIRM, 'off', '', session);
  m.applyUpdate(doc, m.KEY_READ_ONLY, 'true', 'c1', session);
  m.resetGroup(doc, m.appearanceKeys());
  eq('外观主题回默认', m.resolveValue(doc, m.KEY_THEME, '', session), 'system');
  eq('外观字号回默认', m.resolveValue(doc, m.KEY_MONO_FONT, '', session), 'medium');
  eq('危险策略不受影响', m.resolveValue(doc, m.KEY_DANGER_CONFIRM, '', session), 'off');
  eq('连接覆盖不受影响', m.resolveValue(doc, m.KEY_READ_ONLY, 'c1', session), 'true');
});

console.log(`\n设置中心单测：${failures.length === 0 ? '全部通过' : '失败 ' + failures.length + ' 项'}（${checks} 项断言）`);
for (const f of failures) console.log('  - ' + f);
if (failures.length > 0) process.exitCode = 1;
