/**
 * 应用外壳纯逻辑单测：断点布局、导航栈、长列表模型、主题解析、快捷键、命令行切分。
 *
 * 这几块都有一个共同点：出问题时界面不会报错，只会「看起来还行但行为不对」——
 * 双栏里点键没反应、刷新后列表跳回顶部、Ctrl+K 没反应、引号里的空格把值拆成两段。
 * 在模拟器上逐一复现这些要反复拖动窗口和敲键盘，所以把判断逻辑抽出来在这里钉死。
 *
 * 用法： node --experimental-strip-types --no-warnings tools/verify-shell.mjs
 */
import { mkdir, writeFile, readFile, readdir } from 'node:fs/promises';
import { join, dirname } from 'node:path';
import { fileURLToPath, pathToFileURL } from 'node:url';

const HERE = dirname(fileURLToPath(import.meta.url));
const ROOT = join(HERE, '..');
const OUT = join(ROOT, '.verify-shell');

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

function group(name) {
  const start = checks;
  return () => {
    const total = checks - start;
    console.log(`  ${total > 0 ? 'PASS' : 'FAIL'}  ${name}  ${total} 断言`);
  };
}

await copyTree('entry/src/main/ets/shell', 'shell');
await copyTree('entry/src/main/ets/theme', 'theme');
// 连接配置解析与显示名兜底也做纯逻辑断言：只加载 ConnectionProfile，
// 它只依赖同样纯 TS 的 ConnectionOptions，不会碰到 @kit 模块。
await copyTree('entry/src/main/ets/storage', 'storage');
await copyTree('entry/src/main/ets/service/connection', 'service/connection');
// 格式层的时间换算为纯逻辑，发布/订阅消息时间码要逐条断言
await copyTree('entry/src/main/ets/format', 'format');
// 弹窗几何纯函数与共享 bottomInset 常量来自 view/UiMetrics：本组只加载该文件，
// 其余 ArkUI 组件不会被 Node 引入。
await copyTree('entry/src/main/ets/view', 'view');

const load = (rel) => import(pathToFileURL(join(OUT, rel)).href);

const bp = await load('shell/Breakpoints.ts');
const navMod = await load('shell/ShellNav.ts');
const listMod = await load('shell/KeyListModel.ts');
const themeMod = await load('theme/ThemeMode.ts');
const scMod = await load('shell/Shortcuts.ts');
const cmdMod = await load('shell/ConsoleCommand.ts');
const shortcutMod = await load('shell/ConsoleShortcuts.ts');
const groupMod = await load('shell/ConnGroup.ts');
const entryMod = await load('shell/ConnEntry.ts');
const profileMod = await load('storage/ConnectionProfile.ts');
const dbSwitchMod = await load('service/connection/DbSwitch.ts');
const treeMod = await load('shell/KeyTree.ts');
const pubSubMod = await load('shell/PubSubModel.ts');
const streamMod = await load('shell/StreamModel.ts');
const timeDisplayMod = await load('format/TimeDisplay.ts');
const syntaxMod = await load('format/MessageSyntax.ts');

// ---------------------------------------------------------------- 断点
{
  const done = group('断点与布局');
  eq('599 是单栏', bp.breakpointOf(599), bp.BP_COMPACT);
  eq('600 进双栏', bp.breakpointOf(600), bp.BP_MEDIUM);
  eq('839 仍是双栏', bp.breakpointOf(839), bp.BP_MEDIUM);
  eq('840 进三栏', bp.breakpointOf(840), bp.BP_EXPANDED);
  eq('0 宽按单栏处理', bp.breakpointOf(0), bp.BP_COMPACT);

  const phone = bp.planFor(430, bp.SCREEN_VALUE);
  eq('手机只有一栏', phone.columns, 1);
  ok('手机只显示值详情', phone.showValue && !phone.showKeys && !phone.showConns);
  ok('手机不是抽屉式连接', !phone.connsAsDrawer);

  const phoneConns = bp.planFor(430, bp.SCREEN_CONNS);
  ok('手机在连接层只看连接', phoneConns.showConns && !phoneConns.showKeys && !phoneConns.showValue);

  const tablet = bp.planFor(700, bp.SCREEN_KEYS);
  eq('平板两栏', tablet.columns, 2);
  ok('平板并排键与值', tablet.showKeys && tablet.showValue && !tablet.showConns);
  ok('平板连接走抽屉', tablet.connsAsDrawer);
  ok('平板分隔条不可拖', !tablet.splittable);
  ok('平板侧边轨无文字', !tablet.railLabels);

  const pc = bp.planFor(1280, bp.SCREEN_CONNS);
  eq('PC 三栏', pc.columns, 3);
  ok('PC 三栏全显示', pc.showConns && pc.showKeys && pc.showValue);
  ok('PC 分隔条可拖', pc.splittable);
  ok('PC 侧边轨带文字', pc.railLabels);

  eq('断点文案', bp.breakpointLabel(bp.BP_EXPANDED), '三栏');
  const phonePubsub = bp.planFor(430, bp.SCREEN_PUBSUB);
  eq('手机工作台仍按单栏算', phonePubsub.columns, 1);
  eq('工作台屏幕标识独立', bp.SCREEN_PUBSUB, 'pubsub');
  eq('频道分段标识', bp.PUBSUB_SEG_CHANNEL, 'channel');
  eq('Stream 分段标识', bp.PUBSUB_SEG_STREAM, 'stream');

  // 拖拽夹紧：值栏必须留够 320
  eq('连接栏下限', bp.clampConnsWidth(100, 1280, 320), bp.PANE_CONNS_MIN);
  eq('连接栏上限', bp.clampConnsWidth(500, 1280, 320), bp.PANE_CONNS_MAX);
  eq('连接栏被总值约束', bp.clampConnsWidth(500, 1000, 400), 280);
  eq('键栏下限', bp.clampKeysWidth(100, 1280, 216), bp.PANE_KEYS_MIN);
  eq('键栏上限', bp.clampKeysWidth(900, 1280, 216), bp.PANE_KEYS_MAX);
  eq('键栏被总值约束', bp.clampKeysWidth(900, 1000, 216), 464);
  done();
}

// ---------------------------------------------------------------- 导航
{
  const done = group('导航栈');
  const nav = new navMod.ShellNav();
  eq('初始在连接层', nav.current(), 'conns');
  eq('初始深度 1', nav.depth(), 1);

  nav.push('keys');
  eq('进入键列表', nav.current(), 'keys');
  eq('深度 2', nav.depth(), 2);

  nav.push('value');
  eq('进入值详情', nav.current(), 'value');

  eq('重复 push 键列表会截断', nav.push('keys'), 'keys');
  eq('截断后深度 2', nav.depth(), 2);
  ok('值层已出栈', !nav.contains('value'));

  eq('返回键列表仍有一层', nav.pop(), 'conns');
  eq('根上再返回给空串', nav.pop(), '');

  // 单栏点键要多进一层
  const single = new navMod.ShellNav();
  single.push('keys');
  single.selectKey('user:1', true);
  eq('单栏选键进值层', single.current(), 'value');
  eq('选中记录', single.selectedKey, 'user:1');

  // 宽屏点键不推进栈，否则 PC 上返回行为不可预期
  const wide = new navMod.ShellNav();
  wide.push('keys');
  wide.selectKey('user:2', false);
  eq('宽屏选键不推进', wide.current(), 'keys');
  eq('宽屏选中记录', wide.selectedKey, 'user:2');

  wide.switchConnection('prod');
  eq('切连接回到键列表', wide.current(), 'keys');
  eq('切连接清空选中', wide.selectedKey, '');
  eq('切连接记录 id', wide.connectionId, 'prod');
  eq('切连接深度 2', wide.depth(), 2);

  const crumb = new navMod.ShellNav();
  crumb.push('keys');
  crumb.selectKey('order:9', true);
  eq('面包屑', crumb.describe('prod-cache'), 'prod-cache › 键 › order:9');
  const bare = new navMod.ShellNav();
  eq('未选连接的面包屑', bare.describe(''), '未选择连接');

  const workbench = new navMod.ShellNav();
  eq('进入工作台落在 pubsub 层', workbench.openWorkbench(), 'pubsub');
  eq('进入工作台深度 2', workbench.depth(), 2);
  eq('重复进入工作台不叠层', workbench.openWorkbench(), 'pubsub');
  eq('重复进入后仍深度 2', workbench.depth(), 2);
  eq('工作台面包屑', workbench.describe('prod'), 'prod › 订阅 / 发布');
  eq('离开工作台回到根', workbench.closeWorkbench(), 'conns');
  eq('离开后深度 1', workbench.depth(), 1);
  done();
}

// ---------------------------------------------------------------- 长列表
{
  const done = group('长列表模型');
  const model = new listMod.KeyListModel();
  eq('初始为空', model.totalCount(), 0);

  const page1 = [new listMod.KeyRow('a:1', 'string', -1, 3), new listMod.KeyRow('a:2', 'hash', 60, 5)];
  eq('追加首页', model.append(page1, '17', false), 2);
  eq('总数 2', model.totalCount(), 2);
  eq('游标更新', model.cursor, '17');
  ok('未到底', !model.done);

  // SCAN 在 rehash 期间会重复返回同一个键
  const page2 = [new listMod.KeyRow('a:2', 'hash', 60, 5), new listMod.KeyRow('b:1', 'list', -1, 9)];
  eq('重复键只算新增', model.append(page2, '0', true), 1);
  eq('去重后总数 3', model.totalCount(), 3);
  ok('到底标记', model.done);
  eq('翻页次数', model.pages, 2);

  eq('按键找下标', model.indexOfKey('b:1'), 2);
  eq('找不到返回 -1', model.indexOfKey('zzz'), -1);

  // 刷新后按锚点键恢复，而不是按下标
  model.rememberAnchor(1);
  eq('锚点未变时回到原位', model.anchorAfterReload(), 1);
  model.prepend([new listMod.KeyRow('a:0', 'string', -1, 1), new listMod.KeyRow('a:00', 'string', -1, 1)]);
  eq('顶部插入后总数 5', model.totalCount(), 5);
  eq('锚点键现在下标 3', model.anchorAfterReload(), 3);
  eq('锚点键内容未变', model.get(3).key, 'a:2');

  // 锚点被删：退回原下标并夹紧
  const shrink = new listMod.KeyListModel();
  shrink.append([new listMod.KeyRow('k1', 'string', -1, 1), new listMod.KeyRow('k2', 'string', -1, 1),
    new listMod.KeyRow('k3', 'string', -1, 1)], '0', true);
  shrink.rememberAnchor(2);
  shrink.reset();
  shrink.append([new listMod.KeyRow('k1', 'string', -1, 1)], '0', true);
  eq('锚点丢失后夹紧到末尾', shrink.anchorAfterReload(), 0);

  // 刷新整体替换：旧模型身份不变，锚点键跟着搬到新位置
  const live = new listMod.KeyListModel();
  live.append([new listMod.KeyRow('k1', 'string', -1, 1), new listMod.KeyRow('k2', 'hash', -1, 2),
    new listMod.KeyRow('k3', 'list', -1, 3)], '9', false);
  live.rememberAnchor(1);
  const staged = new listMod.KeyListModel();
  staged.append([new listMod.KeyRow('fresh', 'string', -1, 1), new listMod.KeyRow('k2', 'hash', -1, 2),
    new listMod.KeyRow('k3', 'list', -1, 3)], '0', true);
  eq('整体替换后锚点键下标', live.replaceWith(staged), 1);
  eq('整体替换后行数', live.totalCount(), 3);
  eq('整体替换后首行', live.get(0).key, 'fresh');
  eq('整体替换后游标', live.cursor, '0');
  ok('整体替换后到底标记', live.done);
  eq('整体替换后翻页次数', live.pages, 1);
  eq('新去重表生效', live.append([new listMod.KeyRow('fresh', 'string', -1, 1)], '0', true), 0);

  // 10 万行压测数据
  const stress = new listMod.KeyListModel();
  const startedAt = Date.now();
  stress.generateDemo(100000);
  const cost = Date.now() - startedAt;
  eq('压测行数', stress.totalCount(), 100000);
  eq('首行键名', stress.get(0).key, 'user:1:profile');
  eq('末行键名', stress.get(99999).key, 'session:100000:profile');
  ok('生成 10 万行在 500ms 内', cost < 500);
  ok('压测数据不算到底', !stress.done);
  // 去重表必须跟着填满，否则后续 append 会把同一批键再加一遍
  eq('压测数据可去重', stress.append([new listMod.KeyRow('user:1:profile', 'string', -1, 1)], '0', false), 0);
  done();
}

// ---------------------------------------------------------------- 主题
{
  const done = group('主题解析');
  eq('脏数据回落跟随系统', themeMod.normalizeThemeMode('blue'), 'system');
  eq('空串回落跟随系统', themeMod.normalizeThemeMode(''), 'system');
  eq('合法值保留', themeMod.normalizeThemeMode('dark'), 'dark');

  eq('系统深色 + 跟随 = 深色', themeMod.resolveDark('system', true), true);
  eq('系统浅色 + 跟随 = 浅色', themeMod.resolveDark('system', false), false);
  eq('跟随系统但选浅色', themeMod.resolveDark('light', true), false);
  eq('跟随系统但选深色', themeMod.resolveDark('dark', false), true);

  eq('循环 跟随→浅色', themeMod.nextThemeMode('system'), 'light');
  eq('循环 浅色→深色', themeMod.nextThemeMode('light'), 'dark');
  eq('循环 深色→跟随', themeMod.nextThemeMode('dark'), 'system');
  eq('脏值循环后回浅色', themeMod.nextThemeMode('nope'), 'light');

  eq('文案 跟随', themeMod.themeModeLabel('system'), '跟随系统');
  eq('文案 浅色', themeMod.themeModeLabel('light'), '浅色');
  eq('三档顺序', themeMod.themeModes().join(','), 'system,light,dark');
  done();
}

// ---------------------------------------------------------------- 顶栏品牌与主题按钮
{
  const done = group('顶栏品牌与主题按钮');
  const indexSrc = await readFile(join(ROOT, 'entry/src/main/ets/pages/Index.ets'), 'utf8');
  const shellSrc = await readFile(join(ROOT, 'entry/src/main/ets/view/ShellParts.ets'), 'utf8');

  ok('顶栏不渲染 Reddy 文字标，兔子图标保留',
    !/Text\('Reddy'\)/.test(shellSrc) &&
    /Image\(\$r\('app\.media\.reddy_mark'\)\)/.test(shellSrc));
  ok('顶栏按钮显示实际生效档位而非底层档',
    /private activeThemeMode\(\): string \{[\s\S]{0,120}resolveDark\(this\.themeMode, this\.systemDark\(\)\)/.test(indexSrc) &&
    /themeGlyph: themeGlyph\(this\.activeThemeMode\(\)\)/.test(indexSrc) &&
    /themeModeLabel\(this\.activeThemeMode\(\)\)/.test(indexSrc));
  ok('顶栏点击只在浅深两档翻转，不再经过跟随系统',
    /private cycleTheme\(\): void \{[\s\S]{0,320}const current: string = this\.activeThemeMode\(\)/.test(indexSrc) &&
    /current === THEME_DARK \? THEME_LIGHT : THEME_DARK/.test(indexSrc) &&
    !/nextThemeMode\(this\.themeMode\)/.test(indexSrc));
  ok('设置页三档与跟随系统默认值保持不动',
    /ForEach\(themeModes\(\), \(mode: string\) =>/.test(
      await readFile(join(ROOT, 'entry/src/main/ets/view/SettingsPane.ets'), 'utf8')) &&
    /new SettingDef\(KEY_THEME, SCOPE_APP, 'system', \['system', 'light', 'dark'\]\)/.test(
      await readFile(join(ROOT, 'entry/src/main/ets/service/settings/SettingsModel.ets'), 'utf8')));
  done();
}

// ---------------------------------------------------------------- 连接悬浮信息
{
  const done = group('连接悬浮信息');
  const profile = new profileMod.ConnectionProfile();
  profile.id = 'p1';
  profile.name = 'Redis_n4t9';
  profile.host = '172.17.40.82';
  profile.port = 36895;
  profile.topology = 'standalone';
  profile.tls = false;
  const entry = new entryMod.ConnEntry(profile);

  const rows = entry.tooltipRows();
  eq('悬浮卡片四行', rows.length, 4);
  eq('字段顺序', rows.map((r) => r.label).join(','), '名称,URL,角色/模式,服务端版本');
  eq('名称取别名', rows[0].value, 'Redis_n4t9');
  eq('URL 含地址', rows[1].value, 'redis://172.17.40.82:36895/0');
  eq('未连接时按拓扑兜底', rows[2].value, '单机');
  eq('版本缺省', rows[3].value, '—');
  eq('不重复列主机与端口', rows.some((r) => r.label === '主机' || r.label === 'Port'), false);

  ok('合并新信息', entry.applyServerInfo('7.0.11', 'master', 'standalone'));
  eq('角色优先于模式', entry.roleModeHint(), 'master · standalone');
  eq('版本写入', entry.versionHint(), '7.0.11');
  eq('重复值不刷新', entry.applyServerInfo('7.0.11', 'master', 'standalone'), false);
  eq('INFO 无版本时保留握手版本', entry.applyServerInfo('', 'master', 'standalone'), false);
  ok('清掉历史快照', entry.clearServerInfo() === undefined && entry.versionHint() === '—');
  eq('清空后回到拓扑兜底', entry.roleModeHint(), '单机');
  eq('信息进入重建 key', entry.tooltipKey(), '||');
  done();
}

// ---------------------------------------------------------------- 快捷键
{
  const done = group('快捷键');
  eq('Ctrl+K 终端', scMod.shortcutOf(scMod.KEY_K, true, false, false), 'terminal');
  eq('Cmd+K 终端', scMod.shortcutOf(scMod.KEY_K, false, true, false), 'terminal');
  eq('裸 K 不是快捷键', scMod.shortcutOf(scMod.KEY_K, false, false, false), '');
  eq('Ctrl+F 搜索', scMod.shortcutOf(scMod.KEY_F, true, false, false), 'search');
  eq('Ctrl+R 刷新', scMod.shortcutOf(scMod.KEY_R, true, false, false), 'refresh');
  eq('Ctrl+Shift+R 不是刷新', scMod.shortcutOf(scMod.KEY_R, true, false, true), '');
  eq('Esc 返回', scMod.shortcutOf(scMod.KEY_ESCAPE, false, false, false), 'back');
  eq('Ctrl+Esc 仍是返回', scMod.shortcutOf(scMod.KEY_ESCAPE, true, false, false), 'back');
  eq('其他组合忽略', scMod.shortcutOf(2017, true, false, false), '');
  eq('提示文案', scMod.shortcutHint('terminal'), 'Ctrl+K');
  eq('未知动作无提示', scMod.shortcutHint('nope'), '');
  done();
}

// ---------------------------------------------------------------- 键名树形分组
{
  const done = group('键名树形分组');

  const keyRow = (key) => new listMod.KeyRow(key, 'string', -1, 12);
  const rows = [
    keyRow('user:1001:profile'),
    keyRow('user:1001:detail'),
    keyRow('user:1002:profile'),
    keyRow('order:9:index'),
    keyRow('standalone')
  ];
  const SEP = '\u0001';

  eq('默认不展开二级', treeMod.defaultExpanded(rows).length, 0);

  const index = treeMod.buildKeyIndex(rows);
  eq('根桶计数', index.root.count, 5);
  eq('顶层目录数', index.root.childOrder.length, 2);
  eq('user 下键数', index.root.children.get('user'), 3);
  eq('order 下键数', index.root.children.get('order'), 1);
  eq('无冒号键直接挂根', index.root.keys.length, 1);

  const collapsed = treeMod.flattenIndex(index, []);
  eq('折叠时只显示顶层目录', collapsed.length, 3);
  eq('第一层目录行', collapsed[0].label, 'user');
  eq('目录计数', collapsed[0].count, 3);
  eq('散键仍在', collapsed[2].fullKey, 'standalone');

  const expanded = ['user', 'user' + SEP + '1001', 'user' + SEP + '1002', 'order', 'order' + SEP + '9'];
  const flat = treeMod.flattenIndex(index, expanded);
  // user(1) + 1001(1)+2 键 + 1002(1)+1 键 + order(1) + 9(1)+1 键 + 散键(1) = 10
  eq('展开后行数=目录+键+散键', flat.length, 10);
  eq('叶节点只显示末段', flat.find((r) => r.fullKey === 'user:1001:profile').label, 'profile');
  eq('键行保留完整名字', flat.find((r) => r.fullKey === 'order:9:index').fullKey, 'order:9:index');
  eq('1001 下两个键', flat.filter((r) => r.kind === 'key' && r.fullKey.indexOf('user:1001:') === 0).length, 2);

  eq('展开 user', treeMod.isExpanded([], 'user'), false);
  const toggled = treeMod.toggleExpanded([], 'user');
  eq('切换后展开', treeMod.isExpanded(toggled, 'user'), true);
  eq('再点折叠', treeMod.isExpanded(treeMod.toggleExpanded(toggled, 'user'), 'user'), false);

  // 手风琴：同一层只留一个展开分支，祖先保留、兄弟收起
  const acc0 = treeMod.accordionToggle([], 'user');
  eq('手风琴展开 user', treeMod.isExpanded(acc0, 'user'), true);
  const accSibling = treeMod.accordionToggle(acc0, 'order');
  eq('开兄弟收起 user', treeMod.isExpanded(accSibling, 'user'), false);
  eq('开兄弟展开 order', treeMod.isExpanded(accSibling, 'order'), true);
  const accChild = treeMod.accordionToggle(['user', 'user' + SEP + '1001'], 'user' + SEP + '1002');
  eq('开子层兄弟保留祖先 user', treeMod.isExpanded(accChild, 'user'), true);
  eq('开子层兄弟收起 1001', treeMod.isExpanded(accChild, 'user' + SEP + '1001'), false);
  eq('开子层兄弟展开 1002', treeMod.isExpanded(accChild, 'user' + SEP + '1002'), true);
  const accCollapse = treeMod.accordionToggle(['user', 'user' + SEP + '1001'], 'user');
  eq('折叠父连带清子孙', accCollapse.length, 0);

  // 10 万键：首帧只铺顶层，绝对不能把 10 万个二级目录一次做成界面行
  const big = [];
  for (let i = 0; i < 100000; i++) {
    big.push(keyRow('user:' + (i % 1000) + ':profile:' + i));
  }
  const started = Date.now();
  const bigIndex = treeMod.buildKeyIndex(big);
  const firstFrame = treeMod.flattenIndex(bigIndex, []);
  const cost = Date.now() - started;
  eq('10 万键首帧只有顶层目录', firstFrame.length, 1);
  eq('顶层目录计数', firstFrame[0].count, 100000);
  eq('展开顶层后是 1000 个二级目录', treeMod.flattenIndex(bigIndex, ['user']).length, 1001);
  ok('10 万键建索引 + 首帧 < 2000ms（实测 ' + cost + 'ms）', cost < 2000);
  done();
}

// ---------------------------------------------------------------- 树形分组与名称
{
  const done = group('树形分组与名称');

  const make = (id, name, host, port) => {
    const p = new profileMod.ConnectionProfile();
    p.id = id;
    p.name = name;
    p.host = host;
    p.port = port;
    return new entryMod.ConnEntry(p);
  };

  const east1 = make('1', '生产缓存', '10.0.1.1', 6379);
  const east2 = make('2', '', '10.0.1.2', 6380);
  const plain = make('3', 'local', '127.0.0.1', 6379);
  const entries = [east1, east2, plain];

  eq('缺省名称回退到地址', groupMod.nameOf(east2), '10.0.1.2:6380');
  eq('自定义名称优先', groupMod.nameOf(east1), '生产缓存');

  // 两个顶层文件夹 + 一个空文件夹
  const folders = [
    { id: 'fa', name: '华东' },
    { id: 'fb', name: '空分组' }
  ];
  const nodes = [
    { kind: 'folder', id: 'fa', parentId: '' },
    { kind: 'entry', id: '1', parentId: 'fa' },
    { kind: 'entry', id: '2', parentId: 'fa' },
    { kind: 'folder', id: 'fb', parentId: '' },
    { kind: 'entry', id: '3', parentId: '' }
  ];

  const collapsed = groupMod.treeRows(nodes, folders, entries, []);
  eq('折叠时 文件夹2+顶层1', collapsed.length, 3);
  // 顶层顺序=节点数组顺序：文件夹与连接可以穿插，不再固定「连接在前」
  eq('第一个文件夹', collapsed[0].name, '华东');
  eq('华东计数 2', collapsed[0].count, 2);
  eq('空文件夹计数 0', collapsed[1].count, 0);
  eq('空文件夹也出标题行', collapsed[1].kind, groupMod.TREE_FOLDER);
  eq('顶层连接保留原对象', collapsed[2].entry === plain, true);
  eq('顶层深度 0', collapsed[2].depth, 0);

  const expanded = groupMod.toggleExpanded([], 'fa');
  eq('展开记录 id', expanded.join(','), 'fa');
  const openRows = groupMod.treeRows(nodes, folders, entries, expanded);
  eq('展开后 华东+连接2+空文件夹+顶层1', openRows.length, 5);
  eq('华东第一条连接', openRows[1].entry === east1, true);
  eq('组内连接深度 1', openRows[1].depth, 1);
  eq('展开状态保留原对象', openRows[1].entry === east1, true);
  eq('再点收起', groupMod.isExpanded(groupMod.toggleExpanded(expanded, 'fa'), 'fa'), false);
  // 各文件夹独立开合：开另一个不收起先前的
  const both = groupMod.toggleExpanded(expanded, 'fb');
  eq('独立开合保留先前的', groupMod.isExpanded(both, 'fa'), true);
  eq('独立开合展开新的', groupMod.isExpanded(both, 'fb'), true);

  // —— 搬移：插入落点 / 移入文件夹 / 回顶层 ——
  // 拖 2（华东内）到顶层连接 3 之前：跨父搬移 + 插到 3 前面
  const cross = groupMod.moveNode(nodes, '2', '', '3');
  const crossNode = cross.find((n) => n.id === '2');
  eq('跨父搬移换父', crossNode.parentId, '');
  const crossRows = groupMod.treeRows(cross, folders, entries, []);
  eq('搬移后插到 3 前面', crossRows[2].id, '2');
  eq('搬移后 3 在最后', crossRows[3].id, '3');
  eq('华东计数随之变 1', crossRows.find((r) => r.id === 'fa').count, 1);

  // 同父排序：把 1 排到 2 前面
  const reorder = groupMod.moveNode(nodes, '1', 'fa', '2');
  const pair = groupMod.treeRows(reorder, folders, entries, ['fa']).filter((r) => r.parentId === 'fa');
  eq('同父排序 1 在 2 前', pair[0].id, '1');

  // 回到华东末尾（beforeId 空 = 追加）
  const append = groupMod.moveNode(nodes, '3', 'fa', '');
  eq('移入文件夹换父', append.find((n) => n.id === '3').parentId, 'fa');
  const appRows = groupMod.treeRows(append, folders, entries, ['fa'])
    .filter((r) => r.parentId === 'fa');
  eq('追加在华东末尾', appRows[appRows.length - 1].id, '3');

  // beforeId 不是目标父的直接子节点：退化为追加，不能把节点弄丢
  const stray = groupMod.moveNode(nodes, '3', '', '2');
  eq('越父落点退化追加', stray.find((n) => n.id === '3').parentId, '');
  eq('越父落点不丢节点', stray.length, 5);

  // 文件夹搬移 + 环拒绝
  const movedFolder = groupMod.moveNode(nodes, 'fb', 'fa', '');
  eq('文件夹可以搬进文件夹', movedFolder.find((n) => n.id === 'fb').parentId, 'fa');
  const intoSelf = groupMod.moveNode(nodes, 'fa', 'fa', '');
  eq('搬进自己被拒绝', intoSelf.find((n) => n.id === 'fa').parentId, '');
  const nested = groupMod.moveNode(movedFolder, 'fa', 'fb', '');
  eq('搬进自己的后代被拒绝', nested.find((n) => n.id === 'fa').parentId, '');
  const missing = groupMod.moveNode(nodes, 'nope', '', '');
  eq('找不到的 id 原样返回', missing === nodes, true);
  eq('目标父不存在被拒绝', groupMod.moveNode(nodes, '3', 'ghost', '') === nodes, true);

  // 层级上限：MAX_DEPTH 层以后拒绝继续加深
  let deepNodes = nodes.slice();
  let prevParent = 'fa';
  for (let i = 0; i < groupMod.MAX_DEPTH + 2; i++) {
    const id = 'd' + i;
    deepNodes.push({ kind: 'folder', id, parentId: prevParent });
    prevParent = id;
  }
  const deepFolders = folders.concat([{ id: 'fc', name: '深层' }]);
  const deepTry = groupMod.moveNode(deepNodes.concat([{ kind: 'entry', id: 'x', parentId: '' }]),
    'x', prevParent, '');
  eq('超过层级上限被拒绝', deepTry.find((n) => n.id === 'x').parentId, '');

  // —— 新建 / 重命名 / 删除 ——
  const created = groupMod.addFolder(nodes, folders, '', '华北', 'fc');
  ok('新建文件夹 changed', created.changed);
  eq('新建实体进列表', created.folders.map((f) => f.name).join(','), '华东,空分组,华北');
  eq('新建节点挂顶层', created.nodes.find((n) => n.id === 'fc').parentId, '');
  eq('重名忽略', groupMod.addFolder(nodes, folders, '', '华东', 'fd').changed, false);
  // 同父重名挡住、不同父放行
  const childNamed = groupMod.addFolder(nodes, folders, 'fa', '华东', 'fd');
  ok('不同父下允许同名', childNamed.changed);
  eq('空名忽略', groupMod.addFolder(nodes, folders, '', '   ', 'fd').changed, false);
  const srcNodes = nodes.slice();
  const srcFolders = folders.slice();
  groupMod.addFolder(srcNodes, srcFolders, '', '华北', 'fe');
  eq('新建不改动原数组', srcFolders.length, 2);

  const renamed = groupMod.renameFolder(folders, 'fa', '东南');
  ok('重命名生效', renamed.changed);
  eq('改名后名字', renamed.folders[0].name, '东南');
  eq('重命名为空忽略', groupMod.renameFolder(folders, 'fa', '  ').changed, false);

  // 删除文件夹（保留链接）：子树连接释放到被删文件夹的同级目录
  const nestedTree = [
    { kind: 'folder', id: 'fa', parentId: '' },
    { kind: 'folder', id: 'fsub', parentId: 'fa' },
    { kind: 'entry', id: '1', parentId: 'fa' },
    { kind: 'entry', id: '2', parentId: 'fsub' },
    { kind: 'entry', id: '3', parentId: '' }
  ];
  const nestedFolders = [
    { id: 'fa', name: '华东' },
    { id: 'fsub', name: '子机房' }
  ];
  const deleted = groupMod.deleteFolder(nestedTree, nestedFolders, 'fa', false);
  ok('删除 changed', deleted.changed);
  eq('子文件夹实体一起删', deleted.folders.map((f) => f.name).join(','), '');
  eq('子树文件夹节点全部移除', deleted.nodes.every((n) => n.id !== 'fsub'), true);
  const rescued = deleted.nodes.filter((n) => n.kind === 'entry');
  // fa 是顶层文件夹，同级 = 顶层
  eq('顶层文件夹的子链接释放到顶层', rescued.every((n) => n.parentId === ''), true);
  eq('保留模式不删连接', rescued.map((n) => n.id).sort().join(','), '1,2,3');
  eq('删除时节点也清掉', groupMod.removeEntryNode(nestedTree, '1').length, 4);

  // 删除文件夹（保留）嵌套场景：子文件夹里的链接释放到被删文件夹的父级
  const deepTree = [
    { kind: 'folder', id: 'root', parentId: '' },
    { kind: 'folder', id: 'mid', parentId: 'root' },
    { kind: 'folder', id: 'leaf', parentId: 'mid' },
    { kind: 'entry', id: 'a', parentId: 'mid' },
    { kind: 'entry', id: 'b', parentId: 'leaf' }
  ];
  const deepFolders2 = [
    { id: 'root', name: '生产' },
    { id: 'mid', name: '华东' },
    { id: 'leaf', name: '子机房' }
  ];
  const deepKeep = groupMod.deleteFolder(deepTree, deepFolders2, 'mid', false);
  eq('深层删除后连接挂到被删文件夹的父级',
    deepKeep.nodes.filter((n) => n.kind === 'entry').every((n) => n.parentId === 'root'), true);
  eq('深层删除保留全部连接',
    deepKeep.nodes.filter((n) => n.kind === 'entry').length, 2);

  // 删除文件夹（连同链接）：entry 节点移除且报告 id 名单
  const deepDrop = groupMod.deleteFolder(deepTree, deepFolders2, 'mid', true);
  eq('连同删除报告连接名单', deepDrop.removedEntries.slice().sort().join(','), 'a,b');
  eq('连同删除后无残留 entry 节点',
    deepDrop.nodes.every((n) => n.kind !== 'entry'), true);

  // —— 坏数据收容：孤儿/成环不炸界面 ——
  const broken = [
    { kind: 'folder', id: 'fa', parentId: '' },
    { kind: 'entry', id: '1', parentId: 'fa' },
    { kind: 'entry', id: '2', parentId: 'ghost' },        // 父不存在
    { kind: 'folder', id: 'fx', parentId: 'fy' },          // 成环
    { kind: 'folder', id: 'fy', parentId: 'fx' },
    { kind: 'folder', id: 'fz', parentId: 'fx' },          // 挂在环上
    { kind: 'entry', id: '9', parentId: '' }               // 连接不存在的残节点
  ];
  const brokenRows = groupMod.treeRows(broken, folders, entries, []);
  const brokenIds = brokenRows.map((r) => r.id);
  ok('孤儿收容回顶层', brokenIds.includes('2') && brokenRows.find((r) => r.id === '2').depth === 0);
  ok('环上文件夹不炸渲染', !brokenIds.includes('fx') || brokenRows.find((r) => r.id === 'fx').depth === 0);
  ok('不存在的连接不出行', !brokenIds.includes('9'));

  // —— 持久化（v2 往返） ——
  const doc = profileMod.stringifyProfiles([east1.profile, east2.profile, plain.profile],
    ['fa'], folders, nodes);
  const round = profileMod.parseProfiles(doc);
  eq('文件夹实体读回', round.folders.map((f) => f.name).join(','), '华东,空分组');
  eq('节点表读回', round.nodes.length, 5);
  eq('归属关系读回', round.nodes.find((n) => n.id === '1').parentId, 'fa');
  eq('展开状态读回', round.expandedFolders.join(','), 'fa');
  eq('group 字段清空', round.profiles.every((p) => p.group === ''), true);
  const noState = profileMod.parseProfiles(JSON.stringify({ profiles: [{ id: 'x', host: '10.0.2.2', port: 6379 }] }));
  eq('缺省全部折叠', noState.expandedFolders.length, 0);
  eq('旧配置未丢失', noState.profiles.length, 1);
  eq('旧配置默认名', noState.profiles[0].name, '10.0.2.2:6379');
  eq('旧配置分组为空串', noState.profiles[0].group, '');

  // —— 库别名：可选字段，旧配置缺省，往返不丢 ——
  const aliased = new profileMod.ConnectionProfile();
  aliased.id = 'alias-1';
  aliased.host = '10.0.2.2';
  aliased.port = 6379;
  aliased.dbAliases = { db2: '会话缓存', db7: '订单缓存' };
  const withAlias = profileMod.parseProfiles(profileMod.stringifyProfiles([aliased]));
  eq('别名往返保留', withAlias.profiles[0].dbAliases.db2, '会话缓存');
  eq('别名第二项保留', withAlias.profiles[0].dbAliases.db7, '订单缓存');
  const aliasDoc = profileMod.parseProfiles(JSON.stringify({
    profiles: [{ id: 'x', host: '10.0.2.2', port: 6379,
      dbAliases: { db0: ' 订单缓存 ', db01: '非法', bad: '非法', db3: '   ' } }]
  }));
  eq('旧配置无别名为空映射', noState.profiles[0].dbAliases.db0, undefined);
  eq('别名去空白', aliasDoc.profiles[0].dbAliases.db0, '订单缓存');
  eq('前导零库号丢弃', aliasDoc.profiles[0].dbAliases.db01, undefined);
  eq('非法键丢弃', aliasDoc.profiles[0].dbAliases.bad, undefined);
  eq('空别名丢弃', aliasDoc.profiles[0].dbAliases.db3, undefined);

  const named = profileMod.connectionDisplayName('  生产缓存  ', '10.0.2.2', 6379);
  eq('名称去空白', named, '生产缓存');
  eq('空名称回退地址', profileMod.connectionDisplayName('  ', '10.0.2.2', 6379), '10.0.2.2:6379');
  done();
}

// ---------------------------------------------------------------- 库切换纯逻辑
{
  const done = group('库切换单一事实源');
  const aliases = dbSwitchMod.normalizeDbAliases({ db2: ' 会话缓存 ', db7: '订单缓存', db01: '坏', 0: '坏' });
  eq('别名解析数量', aliases.size, 2);
  eq('别名去空白', aliases.get(2), '会话缓存');
  eq('前导零被拒', aliases.get(1), undefined);
  const record = dbSwitchMod.aliasesToRecord(aliases);
  eq('序列化键为 dbN', record.db7, '订单缓存');
  eq('空映射可序列化', JSON.stringify(dbSwitchMod.aliasesToRecord(new Map())), '{}');

  const counts = new Map();
  counts.set(2, 17);
  counts.set(9, 3);
  const entries = dbSwitchMod.buildDbEntries(aliases, counts, 2, 9);
  eq('全库+别名+键数库去重', entries.length, 10);
  eq('当前库置顶', entries[0].db, 2);
  eq('当前库标记', entries[0].active, true);
  eq('别名进标签', entries[0].label(), '会话缓存（db2）');
  eq('键数带进来', entries[0].keys, 17);
  eq('无键数为 -1', entries[1].keys, -1);
  eq('db7 别名在列表里', entries.find((e) => e.db === 7).alias, '订单缓存');
  eq('简短标签优先别名', entries[0].shortLabel(), '会话缓存');
  eq('无别名回退 dbN', entries.find((e) => e.db === 3).shortLabel(), 'db3');

  const ks = dbSwitchMod.parseKeyspaceLine('db2:keys=17,expires=0,avg_ttl=0');
  eq('Keyspace 库号', ks === null ? -1 : ks.db, 2);
  eq('Keyspace 键数', ks === null ? -1 : ks.keys, 17);
  eq('非 Keyspace 行忽略', dbSwitchMod.parseKeyspaceLine('used_memory:1048576'), null);

  eq('+OK 视为成功', dbSwitchMod.selectSucceeded('OK', false), true);
  eq('小写 ok 视为成功', dbSwitchMod.selectSucceeded(' ok ', false), true);
  eq('错误回复不算成功', dbSwitchMod.selectSucceeded('OK', true), false);
  eq('NOAUTH 不算成功', dbSwitchMod.selectSucceeded('NOAUTH', false), false);
  done();
}

// ---------------------------------------------------------------- v1 配置迁移
{
  const done = group('v1 配置迁移');

  // v1：folders 是名字数组，连接的归属记在 group 字段上
  const v1 = {
    schemaVersion: 1,
    profiles: [
      { id: '1', name: '生产缓存', host: '10.0.1.1', port: 6379, group: '华东' },
      { id: '2', host: '10.0.1.2', port: 6380, group: '华东' },
      { id: '3', host: '127.0.0.1', port: 6379 }
    ],
    expandedGroups: ['华东'],
    folders: ['华东', '空分组']
  };
  const parsed = profileMod.parseProfiles(JSON.stringify(v1));
  eq('连接全部保留', parsed.profiles.length, 3);
  eq('迁移后 group 清空', parsed.profiles.every((p) => p.group === ''), true);
  eq('文件夹实体补发 id', parsed.folders.map((f) => f.name).join(','), '华东,空分组');
  ok('文件夹有稳定 id', parsed.folders.every((f) => f.id.length > 0));
  const topConn = parsed.nodes.filter((n) => n.kind === 'entry' && n.parentId === '');
  eq('迁移后顶层连接是未分组的', topConn.map((n) => n.id).join(','), '3');
  const eastKids = parsed.nodes.filter((n) => n.parentId === parsed.folders[0].id && n.kind === 'entry');
  eq('华东的连接跟过来了', eastKids.map((n) => n.id).sort().join(','), '1,2');
  const folderNode = parsed.nodes.find((n) => n.id === parsed.folders[0].id);
  eq('文件夹节点挂顶层', folderNode.parentId, '');
  eq('展开状态映射成 id', parsed.expandedFolders.join(','), parsed.folders[0].id);

  // 迁移结果写回再读：结构不变形
  const again = profileMod.parseProfiles(profileMod.stringifyProfiles(
    parsed.profiles, parsed.expandedFolders, parsed.folders, parsed.nodes));
  eq('迁移结果幂等', again.nodes.length, parsed.nodes.length);
  eq('二次读取归属不变', again.nodes.find((n) => n.id === '2').parentId,
    parsed.nodes.find((n) => n.id === '2').parentId);
  eq('文件夹名字不变', again.folders[0].name, '华东');

  // 旧配置连 folders 字段都没有：分组名从连接反推补建
  const bare = profileMod.parseProfiles(JSON.stringify({
    profiles: [{ id: 'x', host: '10.0.2.2', port: 6379, group: '华东' }]
  }));
  eq('分组名补建实体', bare.folders.map((f) => f.name).join(','), '华东');
  eq('补建实体后有节点', bare.nodes.some((n) => n.kind === 'folder'), true);
  eq('连接跟着进文件夹', bare.nodes.find((n) => n.id === 'x').parentId, bare.folders[0].id);

  // v2 数据缺了连接节点：重建而不是静默丢数据
  const brokenV2 = profileMod.parseProfiles(JSON.stringify({
    schemaVersion: 2,
    profiles: [{ id: '1', host: '10.0.2.2', port: 6379 }],
    folders: [{ id: 'fa', name: '华东' }],
    nodes: [{ kind: 'folder', id: 'fa', parentId: '' }]
  }));
  ok('缺连接节点时重建', brokenV2.nodes.some((n) => n.id === '1'));
  done();
}

// ---------------------------------------------------------------- 新建入口与表单约定
{
  const done = group('新建入口与表单约定');
  const source = await readFile(join(ROOT, 'entry/src/main/ets/view/ConnPane.ets'), 'utf8');

  // 新建必须能分成「建连接」与「建文件夹」两件事
  ok('有建连接入口', source.includes("'+ 连接'"));
  ok('有建文件夹入口', source.includes("'+ 文件夹'"));

  // 连接表单里不能有分组字段：分组是独立实体，连接建好后拖进去
  ok('表单不含分组输入', !source.includes('分组（留空顶层显示）'));
  ok('表单不再引用 this.group', !source.includes('this.group'));
  ok('表单不再有旧编辑态字段', !source.includes('this.editName') && !source.includes('this.editGroup'));
  ok('旧的保存函数已移除', !source.includes('saveEditor'));

  // 新建与编辑共用同一个表单
  ok('新建与编辑共用 connForm', source.includes('connForm()'));
  ok('编辑走同一个表单', source.includes("this.editing ? '编辑连接' : '新建连接'"));
  // 文件夹表单三种意图共用：新建顶层 / 新建子分组 / 重命名
  ok('文件夹表单存在', source.includes('folderForm()'));
  ok('有子分组入口', source.includes('新建子分组'));

  // 树渲染与拖拽：文件夹与连接都要能拖，落点分「移入」与「插到前面」
  ok('树来自 treeRows', source.includes('treeRows('));
  ok('文件夹行可拖动', /folderRow[\s\S]{0,2200}draggable\(true\)/.test(source));
  ok('连接卡片可拖动', /draggable\(true\)[\s\S]{0,600}onDragStart/.test(source));
  ok('有移入落点', source.includes('dropAt(row.id'));
  ok('有插入落点', source.includes('dropAt(row.parentId, row.id)'));
  ok('有顶层落点', source.includes("dropAt('', '')"));
  ok('深度缩进进 key', /'e:' \+ this\.entryKey\(row\.entry!\) \+ ':' \+ row\.depth/.test(source));

  // ForEach 只在 key 变化时重建节点：显示内容会变的都得进 key
  ok('条目身份进了 key', source.includes('entryKey('));

  // 悬浮卡片：鼠标事件驱动，信息变化时 key 跟着变，内容不重复列主机/端口
  ok('有连接悬浮卡片', /@Builder\s+connTooltip\(entry: ConnEntry\)/.test(source));
  ok('悬浮卡片渲染入口信息', /connTooltip[\s\S]{0,600}ForEach\(entry\.tooltipRows\(\)/.test(source));
  const tipSource = await readFile(join(ROOT, 'entry/src/main/ets/shell/ConnEntry.ets'), 'utf8');
  ok('悬浮卡片包含四项',
    /tooltipRows\(\): ConnTipRow\[\][\s\S]{0,600}名称[\s\S]{0,200}URL[\s\S]{0,200}角色\/模式[\s\S]{0,200}服务端版本/.test(tipSource));
  ok('悬浮卡片不单列主机端口', !/tooltipRows\(\): ConnTipRow\[\][\s\S]{0,800}Text\('主机'\)/.test(tipSource));
  ok('悬浮卡片由鼠标悬浮驱动', /\.onHover\(\(isHover: boolean\) =>[\s\S]{0,600}\.bindPopup\(/.test(source));
  ok('悬浮卡片放连接右侧', /\.bindPopup\([\s\S]{0,400}placement: Placement\.Right/.test(source));
  ok('实时信息变化触发重建', source.includes('entry.tooltipKey()'));

  // PC 右键（实机验证）：行内 bindContextMenu/bindMenu 在 ForEach/LazyForEach 的
  // ListItem 上不随 @State 重求值，手势版 RightClick 在 PC 模拟器也不触发。
  // 方案：onMouse 捕获右键 → 设置顶层目标 → build 顶层受控 bindMenu 弹出。
  ok('连接行右键由 onMouse 驱动', /onMouse\(\(event: MouseEvent\) => this\.onRowMouse\(event, entry, null\)\)/.test(source));
  ok('文件夹行右键由 onMouse 驱动', /onMouse\(\(event: MouseEvent\) => this\.onRowMouse\(event, null, row\)\)/.test(source));
  ok('onRowMouse 兼容模拟器与真机右键', /event\.button === MouseButton\.Right \|\| event\.button === 2/.test(source)
    && /event\.action === MouseAction\.Press \|\| event\.action === MouseAction\.Release/.test(source));
  ok('顶层受控菜单挂 build 外框', /\.bindMenu\(this\.ctxMenuShow, this\.topMenu/.test(source));
  ok('连接行保留长按手势菜单', /entryMenu\(entry\)[\s\S]{0,80}ResponseType\.LongPress/.test(source));
  ok('文件夹行保留长按手势菜单', /folderContextMenu\(row\)[\s\S]{0,80}ResponseType\.LongPress/.test(source));
  ok('菜单消失后清理目标', /onDisappear: \(\) => this\.closeCtxMenu\(\)/.test(source));
  ok('顶层连接菜单含删除编辑复制', source.includes("'删除连接'")
    && source.includes("'编辑连接'") && source.includes("'复制地址'"));
  ok('顶层文件夹菜单含删除与子分组', source.includes("'新建子分组'")
    && source.includes("'删除文件夹'"));
  ok('顶层文件夹菜单含展开折叠与重命名',
    source.includes("'折叠文件夹'") && source.includes("'展开文件夹'")
    && source.includes("'重命名'"));
  ok('右键菜单与内联操作条并存', source.includes('folderMenu(row)') && source.includes('folderContextMenu(row)'));
  // 实机反馈：旧版菜单弹在窗口底部（锚点是整个面板），且字号 16fp 比界面大一圈。
  // 修法：onMouse 记鼠标在面板内坐标 → anchorPosition 精确锚定；Menu.font 统一字号。
  ok('右键菜单锚定到鼠标位置', /anchorPosition:\s*\{\s*x:\s*this\.ctxAnchorX,\s*y:\s*this\.ctxAnchorY\s*\}/.test(source)
    && /updateAnchor\(event\)/.test(source)
    && /event\.windowX - px2vp\(rect\.windowOffset\.x\)/.test(source));
  ok('右键菜单字号跟随全局倍率', /\.font\(\{ size: scaledFont\(11, this\.fontScale\) \}\)/.test(source));

  // preferences 必须全应用共用一个实例：各用各的会出现「读回来的永远是
  // 上一次的配置」，连分组列表都会被读-改-写覆盖回旧值
  const store = await readFile(join(ROOT, 'entry/src/main/ets/storage/ProfileStore.ets'), 'utf8');
  ok('preferences 共用同一个实例',
    store.includes('private static instance: preferences.Preferences | null = null;'));

  // 整表写回时必须把文件夹实体与节点表一起带上——展示顺序与层级全在这两张表里
  const index = await readFile(join(ROOT, 'entry/src/main/ets/pages/Index.ets'), 'utf8');
  ok('排序写回带上文件夹与节点表',
    /saveAll\([\s\S]*?this\.expandedFolders,\s*this\.folders,\s*this\.nodes\)/.test(index) ||
    /saveAll\([\s\S]*?expanded,\s*mutation\.folders,\s*mutation\.nodes\)/.test(index));
  ok('标识迁移同步节点 id', index.includes('moved.id = newId'));
  ok('握手后先给悬浮卡片版本', /entry\.applyServerInfo\(result\.serverVersion[\s\S]{0,180}this\.refreshEntryInfo\(entry, session, seq\)/.test(index));
  ok('INFO 刷新同步连接列表', /active\.applyServerInfo\([\s\S]{0,260}this\.syncEntries\(\)/.test(index));
  ok('重连清掉旧服务信息', /live\.clearServerInfo\(\)/.test(index));
  done();
}

// ---------------------------------------------------------------- 占位符字号约定
{
  const done = group('占位符字号约定');
  // ArkUI 的 TextInput 占位符走系统默认 16fp，且**不跟随** .fontSize()。
  // 本项目输入框正文是 11~12fp，于是占位符反而比真正输入的内容还粗，
  // 用户一落字就看到字号突变。每处 TextInput 都必须显式写 placeholderFont。
  // FloatingInput 接管了连接表单的输入框，纳入扫描以保住占位符约定覆盖率
  const files = ['ConnPane.ets', 'ConsolePane.ets', 'DiagPane.ets', 'FloatingInput.ets'];
  let total = 0;
  let missing = 0;
  let mismatch = 0;
  for (const name of files) {
    const source = await readFile(join(ROOT, 'entry/src/main/ets/view', name), 'utf8');
    const lines = source.split('\n');
    for (let i = 0; i < lines.length; i++) {
      if (!lines[i].includes('TextInput({')) {
        continue;
      }
      total++;
      // 收集该 TextInput 的属性链
      const chain = [];
      let j = i + 1;
      while (j < lines.length && /^\s*\./.test(lines[j])) {
        chain.push(lines[j]);
        j++;
      }
      const ph = chain.find((c) => c.includes('placeholderFont('));
      const fs = chain.find((c) => c.includes('.fontSize('));
      if (!ph) {
        missing++;
        ok(`${name} 第 ${i + 1} 行的 TextInput 设了占位符字号`, false);
        continue;
      }
      ok(`${name} 第 ${i + 1} 行的 TextInput 设了占位符颜色`,
        chain.some((c) => c.includes('placeholderColor(')));
      // 占位符字号应当小于正文：同号会分不出「提示」还是「已填内容」
      // 字号可能包了全局倍率 scaledFont(N, this.fontScale)，取基准数字即可。
      const phSize = parseFloat(ph.match(/size:\s*(?:scaledFont\()?([\d.]+)/)[1]);
      const bodySize = parseFloat(fs.match(/\.fontSize\((?:scaledFont\()?([\d.]+)/)[1]);
      if (phSize >= bodySize) {
        mismatch++;
        ok(`${name} 第 ${i + 1} 行的占位符(${phSize}) 小于正文(${bodySize})`, false);
      }
    }
  }
  // 连接表单六个字段已抽到 FloatingInput 的单个 TextInput（该文件也纳入扫描），
  // 四处合计 8 个；阈值按新结构下调但仍能防止扫描失效
  ok('扫到了所有 TextInput', total >= 8);
  ok('没有漏设占位符字号的输入框', missing === 0);
  ok('占位符字号都小于正文', mismatch === 0);
  done();
}

// ---------------------------------------------------------------- 命令行
{
  const done = group('命令行切分');
  const plain = cmdMod.splitCommand('SET k hello');
  eq('三个参数', plain.args.length, 3);
  eq('第三段', plain.args[2], 'hello');

  const quoted = cmdMod.splitCommand('SET k "hello world"');
  eq('引号里的空格不拆', quoted.args.length, 3);
  eq('引号内容', quoted.args[2], 'hello world');

  const escaped = cmdMod.splitCommand('SET k "a\\"b"');
  eq('转义引号', escaped.args[2], 'a"b');

  const empty = cmdMod.splitCommand('SET k ""');
  eq('空串参数保留', empty.args.length, 3);
  eq('空串参数内容', empty.args[2], '');

  const padded = cmdMod.splitCommand('  GET   k  ');
  eq('多余空白不产生空参数', padded.args.length, 2);
  eq('首参数', padded.args[0], 'GET');

  const broken = cmdMod.splitCommand('SET k "unterminated');
  eq('引号未闭合报错', broken.error, '引号未闭合');
  ok('报错时不产出参数', broken.args.length === 0);

  eq('空行无参数', cmdMod.splitCommand('   ').args.length, 0);
  done();
}

// ---------------------------------------------------------------- 快捷指令统计
{
  const done = group('快捷指令频次统计');
  const S = shortcutMod;
  eq('指令名大写归一', S.normalizeCommandName('get user:1'), 'GET');
  eq('多余空白不产生空 token', S.normalizeCommandName('  GET   user:2  '), 'GET');
  eq('空输入归一为空串', S.normalizeCommandName('   '), '');

  const stats = new S.ConsoleShortcuts();
  stats.record('get user:1', 100);
  stats.record('GET user:2', 200);
  stats.record('get foo', 300);
  eq('相同指令不同参数合并计数', stats.top(5)[0], 'GET');
  const round = stats.toJson();
  const restored = S.ConsoleShortcuts.fromJson(round);
  eq('序列化往返后计数仍在', restored.top(5)[0], 'GET');

  const tie = new S.ConsoleShortcuts();
  tie.record('PING', 100);
  tie.record('DBSIZE', 200);
  tie.record('PING', 300);
  tie.record('DBSIZE', 400);
  eq('次数相同按最近使用排序', tie.top(5)[0], 'DBSIZE');
  eq('top 上限生效', tie.top(1).length, 1);

  const empty = new S.ConsoleShortcuts();
  eq('冷启动无历史时 top 为空', empty.top(5).length, 0);
  eq('损坏数据回退为空', S.ConsoleShortcuts.fromJson('garbage').top(5).length, 0);
  done();
}

// ---------------------------------------------------------------- 文件夹标题栏视觉约定
{
  const done = group('文件夹标题栏视觉约定');
  const parts = await readFile(join(ROOT, 'entry/src/main/ets/view/ShellParts.ets'), 'utf8');

  // 扁平化：文件夹是 chrome，不该发光。展开态只用「极淡实色底 + 细描边 +
  // 图标纸片/计数/箭头转主题色」表达状态，不再有径向辉光、整行渐变亮面或投影。
  const folderIconSeg = parts.slice(parts.indexOf('export struct FolderIcon'),
    parts.indexOf('export struct FolderHeader'));
  ok('文件夹图标不再有辉光开关', !folderIconSeg.includes('@Prop glow'));
  ok('文件夹图标不再用径向渐变', !folderIconSeg.includes('radialGradient'));
  ok('展开态露出浅蓝内页而非浅色高光',
    /if \(this\.expanded\)[\s\S]{0,260}\.fill\(GlassTokens\.iconInner\(\)\)/.test(folderIconSeg));
  const folderSeg = parts.slice(parts.indexOf('export struct FolderHeader'), parts.indexOf('export struct EmptyState'));
  ok('文件夹头展开用扁平实底，不是渐变',
    /\.backgroundColor\(this\.expanded \|\| this\.dragOver[\s\S]{0,80}GlassTokens\.washSoft\(\)/.test(folderSeg) &&
    !folderSeg.includes('linearGradient'));
  ok('文件夹头无投影', !folderSeg.includes('.shadow('));
  ok('旧的 12 半径蓝色柔光已移除', !folderSeg.includes('radius: 12'));
  const keySrc = await readFile(join(ROOT, 'entry/src/main/ets/view/KeyPane.ets'), 'utf8');
  ok('键树分组与连接页文件夹头同款扁平实底',
    /\.backgroundColor\(isExpanded\(this\.expandedPaths, row\.path\)[\s\S]{0,80}GlassTokens\.washSoft\(\)/.test(keySrc) &&
    !keySrc.slice(keySrc.indexOf('groupRow('), keySrc.indexOf('listFooter(')).includes('linearGradient'));

  // 计数与箭头不能挤在一起：计数胶囊紧挨箭头时两个色块糊成一块像重叠
  ok('箭头是绘制的折线', parts.includes('export struct Chevron'));
  ok('折线不用字符「▸」', !parts.includes("'▸'"));
  ok('计数退回纯文字', /Text\(this\.count\.toString\(\)\)[\s\S]{0,200}\.width\(COUNT_SLOT_W\)/.test(parts));
  ok('计数槽位引用统一 44vp 常量', /\.width\(COUNT_SLOT_W\)\s*\n\s*\.textAlign\(TextAlign\.End\)/.test(parts));
  ok('右侧一组给足间距', /Row\(\{ space: 10 \}\) \{[\s\S]{0,900}Chevron\(\{/.test(parts));
  ok('箭头随展开旋转', /open: this\.expanded/.test(parts));
  ok('折叠态箭头用弱色', /color: this\.expanded \|\| this\.dragOver\s*\n\s*\? \$r\('app\.color\.accent'\) : \$r\('app\.color\.text_tertiary'\)/.test(parts));

  // 玻璃 token 同源：dock、文件夹头、文件夹图标、键树目录必须都从同一组
  // GlassTokens 取值，防止哪天又各写一套 $r 字面量慢慢漂移成两种风格
  ok('ShellParts 引入玻璃 token', /import \{ GlassTokens \} from '\.\/GlassTokens'/.test(parts));
  ok('dock 底色走 token', /\[GlassTokens\.lume\(\), 0\],[\s\S]{0,120}GlassTokens\.body\(\)/.test(parts));
  ok('dock 圆角走 token', /\.borderRadius\(GlassTokens\.radiusPill\(\)\)/.test(parts));
  ok('文件夹头圆角与 dock 同组', /\.borderRadius\(GlassTokens\.radiusCard\(\)\)/.test(parts));
  ok('文件夹图标三层都用 Shape 绘制且走 token',
    (folderIconSeg.match(/\.fill\(GlassTokens\./g) || []).length >= 3 &&
    !folderIconSeg.includes('.backgroundColor(') &&
    /GlassTokens\.washSoft\(\)/.test(folderSeg));
  ok('文件夹头描边走 token', /GlassTokens\.washRim\(\)/.test(parts));
  const tokens = await readFile(join(ROOT, 'entry/src/main/ets/view/GlassTokens.ets'), 'utf8');
  ok('token 只做语义归组不复制色值', !/#[0-9A-Fa-f]{6}/.test(tokens));
  ok('token 覆盖底色/描边/圆角/激活色',
    ['lume()', 'body()', 'rim()', 'shadow()', 'glow()', 'radiusPill()', 'radiusCard()']
      .every((name) => tokens.includes(name)));
  ok('扁平化后辉光三件套已从 token 移除',
    !['haloCore()', 'haloMid()', 'haloEdge()', 'iconPaper()'].some((name) => tokens.includes(name)));

  // 配色 token 必须成对出现：base 与 dark 各一份
  for (const theme of ['base', 'dark']) {
    const palette = await readFile(join(ROOT, `entry/src/main/resources/${theme}/element/color.json`), 'utf8');
    for (const token of ['accent_wash', 'glass_glow', 'folder_body', 'folder_deep']) {
      ok(`${theme} 色板有 ${token}`, palette.includes(`"${token}"`));
    }
    // 沉浸式：启动窗背景与应用主体 bg_page 同色，系统状态栏/触控条区域
    // 不再是独立的白/黑
    const bgPage = palette.match(/"bg_page", "value": "([#0-9A-Fa-f]+)"/);
    const start = palette.match(/"start_window_background", "value": "([#0-9A-Fa-f]+)"/);
    ok(`${theme} 启动窗背景与 bg_page 一致`, !!bgPage && !!start && bgPage[1] === start[1]);
  }
  done();
}

// ---------------------------------------------------------------- 沉浸式系统栏
{
  const done = group('沉浸式系统栏');
  const theme = await readFile(join(ROOT, 'entry/src/main/ets/theme/ThemeStore.ets'), 'utf8');
  const index = await readFile(join(ROOT, 'entry/src/main/ets/pages/Index.ets'), 'utf8');
  const ability = await readFile(join(ROOT, 'entry/src/main/ets/entryability/EntryAbility.ets'), 'utf8');
  ok('applyTheme 同步系统栏', theme.includes('syncSystemBars(context, dark)'));
  ok('窗口全屏布局（背景铺到状态栏与触控条底下）',
    theme.includes('setWindowLayoutFullScreen(true)') && ability.includes('setWindowLayoutFullScreen(true)'));
  ok('系统栏前景色随应用主题切换', /statusBarContentColor: content/.test(theme) &&
    /navigationBarContentColor: content/.test(theme) &&
    /dark \? '#FFFFFFFF' : '#E6000000'/.test(theme));
  ok('避让区驱动内容内缩（状态栏 + 键盘）',
    /TYPE_SYSTEM/.test(index) && /TYPE_NAVIGATION_INDICATOR/.test(index) &&
    // 内容层 padding top=avoidTop；底部只补键盘，触控条区域由页面背景
    // 自己铺满（避免露出根背景形成色带），dock 用 padding(bottom) 单独补偿
    /\.padding\(\{ top: this\.avoidTop, bottom: this\.kbPad \}\)/.test(index) &&
    /\.padding\(\{ bottom: this\.avoidBottom \+ this\.kbPad \}\)/.test(index));
  ok('状态栏区域与顶栏同色（顶部无色带）',
    /\.height\(this\.avoidTop\)[\s\S]*?backgroundColor\(\$r\('app\.color\.bg_surface'\)\)/.test(index));
  ok('系统栏背景强制透明（防系统默认白黑垫底）',
    /statusBarColor: '#00000000'/.test(theme) && /navigationBarColor: '#00000000'/.test(theme));
  ok('前景色布尔开关兜底（部分系统只认 light-icon）',
    /isStatusBarLightIcon: dark/.test(theme) && /isNavigationBarLightIcon: dark/.test(theme));
  ok('全屏布局下键盘避让由应用补偿',
    /keyboardHeightChange/.test(index) && /@State kbPad/.test(index));
  done();
}

// ---------------------------------------------------------------- 导航收敛与设置子栏目
{
  const done = group('导航收敛与设置子栏目');
  const index = await readFile(join(ROOT, 'entry/src/main/ets/pages/Index.ets'), 'utf8');
  const parts = await readFile(join(ROOT, 'entry/src/main/ets/view/ShellParts.ets'), 'utf8');
  const settings = await readFile(join(ROOT, 'entry/src/main/ets/view/SettingsPane.ets'), 'utf8');
  const manifest = await readFile(join(ROOT, 'entry/src/main/module.json5'), 'utf8');
  const gripStore = await readFile(join(ROOT, 'entry/src/main/ets/storage/GripStore.ets'), 'utf8');

  // 导航栏只留三个工作区：键/服务器是连接的子页面，诊断收进设置
  ok('导航只有 连接/终端/设置', !index.includes("new RailItem('keys'") &&
    !index.includes("new RailItem('server'") &&
    !index.includes("new RailItem('diag'") &&
    index.includes("new RailItem('conns'") &&
    index.includes("new RailItem('terminal'") &&
    index.includes("new RailItem('settings'"));
  ok('tab 只认 conns/terminal/settings', index.includes("@State tab: string = 'conns'"));
  ok('连接工作区按 tab === conns 渲染', index.includes("if (this.tab === 'conns')"));
  ok('诊断不再有独立标签分支', !index.includes("this.tab === 'diag'") &&
    !index.includes("pickTab('diag')"));

  // 键/服务器子页面：connTab 切换，三个入口都要有
  ok('connTab 子页面状态', index.includes("@State connTab: string = 'keys'") ||
    index.includes("@State connTab: string = 'server'"));
  ok('进入连接默认落在服务器概览', index.includes("@State connTab: string = 'server'") &&
    /enterKeys\(id, 'server'\)/.test(index) && /enterKeys\(profile\.id, 'server'\)/.test(index));
  ok('快捷键进入键列表子页', /enterKeys\(this\.activeId, 'keys'\)/.test(index));
  ok('压测演示跳回键列表', /this\.tab = 'conns';[\s\S]{0,120}this\.connTab = 'keys';/.test(index));
  ok('单栏键页带子页面切换', /destBuilder[\s\S]*?connSubTabs\(\)[\s\S]*?connTab === 'keys'[\s\S]*?keyPane\(\)/.test(index));
  ok('宽屏键栏带子页面切换', /plan\.showKeys[\s\S]*?connSubTabs\(\)[\s\S]*?keyPane\(\)/.test(index));
  ok('宽屏服务器页独占右侧', /connTab === 'server'[\s\S]*?serverPane\(\)[\s\S]*?layoutWeight\(1\)/.test(index));
  ok('快捷键入口在 ACT_SEARCH 分支', /ACT_SEARCH\) \{[\s\S]{0,200}enterKeys\(this\.activeId, 'keys'\)/.test(index));

  // 设置子栏目：常规/诊断/反馈/关于，栏目列随智感握姿左右换位
  for (const pill of ['常规', '诊断', '反馈', '关于']) {
    ok(`设置子栏目 ${pill}`, settings.includes(`sectionItem('${pill}'`));
  }
  ok('子栏目竖排在栏目列', /Column\(\{ space: SEC_GAP \}\) \{[\s\S]{0,600}sectionItem\('常规', 'general'\)[\s\S]{0,300}sectionItem\('关于', 'about'\)/.test(settings) &&
    settings.includes('.width(SEC_NAV_W)'));
  ok('两列用 RelativeContainer 承载', settings.includes('RelativeContainer()') &&
    settings.includes(".id('settings-nav')") && settings.includes(".id('settings-content')"));
  ok('内容区有诊断分支', /section === 'diag'\) \{/.test(settings));
  ok('栏目让到非握持侧（右握在左/左握在右）',
    /navRules\(\)[\s\S]*?gripHand === 'left'[\s\S]{0,200}HorizontalAlign\.End[\s\S]{0,500}HorizontalAlign\.Start/.test(settings) &&
    /contentRules\(\)[\s\S]*?anchor: 'settings-nav'/.test(settings) &&
    /width: \{ right: this\.gripHand === 'right' \? 1 : 0, left: this\.gripHand === 'left' \? 1 : 0 \}/.test(settings));
  ok('栏目块垂直偏下便于拇指触控（块中心约在屏高 3/4）', settings.includes('.justifyContent(FlexAlign.End)') &&
    settings.includes('bottom: SEC_BOTTOM_PAD'));
  ok('栏目文字居中于自身容器', /sectionItem[\s\S]{0,80}Text\(label\)[\s\S]{0,400}textAlign\(TextAlign\.Center\)/.test(settings));
  ok('握姿换位带弹簧动画', settings.includes("motion.on('holdingHandChanged'") &&
    settings.includes('springMotion') && /animateTo\(\{[\s\S]{0,120}springMotion/.test(settings));
  ok('握姿状态与回调约定', settings.includes("@State private gripHand: string = 'right'") &&
    /LEFT_HAND_HELD[\s\S]{0,200}RIGHT_HAND_HELD/.test(settings) &&
    settings.includes("motion.off('holdingHandChanged'"));
  ok('握姿说明文案与栏目镜像方向一致',
    settings.includes('右手握栏目在左、左手握在右') &&
    !settings.includes('左手在左、右手在右'));
  ok('握姿支持是设置项', settings.includes('@StorageProp(GRIP_ENABLED_STORAGE_KEY)') &&
    settings.includes("Toggle({ type: ToggleType.Switch, isOn: this.smartGripEnabled })") &&
    settings.includes("AppStorage.setOrCreate(GRIP_ENABLED_STORAGE_KEY, on)"));
  ok('握姿开关持久化', gripStore.includes("pref.put(KEY_GRIP, enabled)") && settings.includes('GripStore.save(context, on)'));

  // 日志栏目：LogCenter 环形缓冲 + 可持久化文件 + 分类过滤 + 持久化开关（默认开）
  const logCenter = await readFile(join(ROOT, 'entry/src/main/ets/common/logger/LogCenter.ets'), 'utf8');
  const logView = await readFile(join(ROOT, 'entry/src/main/ets/view/LogView.ets'), 'utf8');
  const logStore = await readFile(join(ROOT, 'entry/src/main/ets/storage/LogStore.ets'), 'utf8');
  const loggerEts = await readFile(join(ROOT, 'entry/src/main/ets/common/logger/Logger.ets'), 'utf8');
  const ability = await readFile(join(ROOT, 'entry/src/main/ets/entryability/EntryAbility.ets'), 'utf8');
  ok('设置页有日志栏目', settings.includes("sectionItem('日志', 'logs')") &&
    /section === 'logs'\) \{[\s\S]{0,120}LogView\(\{[\s\S]{0,80}onEdge/.test(settings));
  ok('Logger 输出进 LogCenter', /LogCenter\.record\('.', category,/.test(loggerEts) &&
    loggerEts.includes("category: string = 'app'"));
  ok('日志分类打点覆盖连接/存储/界面', /Logger\.\w+\(.{0,120}'conn'\)/.test(await readFile(join(ROOT, 'entry/src/main/ets/service/connection/Exclusive.ets'), 'utf8')) &&
    /Logger\.\w+\([\s\S]{0,200}'data'\);/.test(await readFile(join(ROOT, 'entry/src/main/ets/storage/ProfileStore.ets'), 'utf8')) &&
    /Logger\.\w+\([\s\S]{0,200}'ui'\);/.test(await readFile(join(ROOT, 'entry/src/main/ets/view/ShellParts.ets'), 'utf8')));
  ok('日志持久化默认开启', logStore.includes("getSync(KEY_PERSIST, true)"));
  ok('持久化开关可切换并落盘', logCenter.includes('setPersist(context: common.UIAbilityContext, enabled: boolean)') &&
    logCenter.includes('LogStore.save(context, enabled)'));
  ok('日志文件落盘与轮转', logCenter.includes("'/logs'") &&
    logCenter.includes('MAX_FILE_BYTES') && logCenter.includes("'app.old'"));
  ok('启动时加载历史日志', ability.includes('LogCenter.init(this.context)') &&
    logCenter.includes("loadFrom('app.log')"));
  ok('日志查看支持分类过滤与清空', logView.includes('LogFilter.ALL') &&
    logView.includes('clearAll()') && logView.includes('reload()'));
  ok('脱敏先于日志入库', /redactLine\(message\)\);\s*\n\s*LogCenter\.record/.test(loggerEts));
  ok('DETECT_GESTURE 权限已声明', manifest.includes('ohos.permission.DETECT_GESTURE') &&
    manifest.includes('$string:gesture_reason'));
  ok('诊断嵌入设置页', settings.includes('DiagPane({') && settings.includes('onStressDemo'));
  ok('反馈跳 GitHub Issues', settings.includes('ISSUES_URL') &&
    settings.includes('openLink'));
  {
    const feed = await readFile(join(ROOT, 'entry/src/main/ets/data/IssueFeed.ets'), 'utf8');
    const svc = await readFile(join(ROOT, 'entry/src/main/ets/service/feedback/IssueService.ets'), 'utf8');
    ok('Issue 列表：REST 拉取 + open/closed 倒序 + 浏览器跳转',
      /state=all&sort=updated&direction=desc&per_page=20/.test(feed) &&
      /pull_request/.test(feed) &&
      /this\.openExternal\(item\.url\)/.test(settings) &&
      /fetchIssues\(context, force\)/.test(settings));
    ok('Issue 缓存：30 分钟 TTL + 沙箱 preferences + 命中不发请求',
      /cacheFresh\(cachedAt, Date\.now\(\)\)/.test(svc) &&
      /preferences\.getPreferences\(context/.test(svc) &&
      /if \(cached\.ok\)[\s\S]{0,80}return cached/.test(svc));
    ok('Issue 失败降级：不抛异常、保留跳转链接、展示提示',
      /ok: false, items: \[\], source: 'none'/.test(svc) &&
      /this\.issueFailed = r\.reason/.test(settings) &&
      /this\.linkRow\('GitHub Issues'/.test(settings) &&
      /catch \(err\)/.test(svc));
  }
  ok('关于区水印：五字母唯一 key + 透明度提升 + 双主题同源',
    /ForEach\(\['R', 'E', 'D', 'D', 'Y'\], \(ch: string, idx: number\) => \{[\s\S]{0,200}\.opacity\(0\.42\)[\s\S]{0,80}\}, \(ch: string, idx: number\) => ch \+ '-' \+ idx\.toString\(\)\)/.test(settings) &&
    /reddy_mark[\s\S]{0,160}\.opacity\(0\.34\)/.test(settings) &&
    settings.includes(".fontColor($r('app.color.text_tertiary'))"));
  ok('水印字母竖排但单个字母横躺 90 度',
    /Column\(\{ space: 10 \}\) \{\s*Image\(\$r\('app\.media\.reddy_mark'\)\)[\s\S]{0,200}ForEach\(\['R', 'E', 'D', 'D', 'Y'\]/.test(settings) &&
    /\.fontSize\((?:scaledFont\()?18[\s\S]{0,300}\.rotate\(\{ angle: 90 \}\)/.test(settings));
  ok('水印在栏目上方空白区水平+垂直居中',
    /\.justifyContent\(FlexAlign\.Center\)[\s\S]{0,120}\.padding\(\{ bottom: SEC_ITEM_H \* 5 \+ SEC_GAP \* 4 \+ SEC_BOTTOM_PAD \}\)/.test(settings));
  ok('关于展示 MIT License', settings.includes('MIT License'));
  ok('关于列出第三方依赖', settings.includes('hypium 1.0.25 · hamock 1.0.0'));
  // 构建信息由 buildProfileFields 注入（hvigor hook 每次构建覆盖时间/标识），
  // 源码中不出现硬编码版本；关于页同时承担隐私说明与能力边界的离线帮助职责
  const entryBuildProfile = await readFile(join(ROOT, 'entry/build-profile.json5'), 'utf8');
  const entryHvigor = await readFile(join(ROOT, 'entry/hvigorfile.ts'), 'utf8');
  ok('构建信息注入（buildProfileFields + hook）',
    /"APP_VERSION"/.test(entryBuildProfile) && /"BUILD_TIME"/.test(entryBuildProfile) &&
    /"BUILD_ID"/.test(entryBuildProfile) && /"TARGET_API"/.test(entryBuildProfile) &&
    settings.includes('BuildProfile.APP_VERSION') &&
    settings.includes('BuildProfile.BUILD_TIME') &&
    settings.includes('BuildProfile.BUILD_ID') &&
    /fields\['BUILD_TIME'\]/.test(entryHvigor) && /fields\['BUILD_ID'\]/.test(entryHvigor) &&
    !settings.includes("this.infoRow('版本', '1.0.0')"));
  ok('关于页含环境/隐私/能力边界与阈值指引',
    settings.includes('deviceInfo.productModel') && settings.includes('隐私说明（离线可读）') &&
    settings.includes('SSH 隧道') && settings.includes('在线地图底图') &&
    settings.includes('集群拓扑可视化编辑') && settings.includes('事务模式') &&
    settings.includes('探测上限 ≤ 展示上限 ≤ 硬上限'));

  // 栏目切换动效：内容进出场 + 高亮过渡 + dock 放大脉冲
  ok('设置子栏目切换带内容动效', /paneTransition\(\)[\s\S]*?TransitionEffect\.OPACITY/.test(settings) &&
    (settings.match(/\.transition\(this\.paneTransition\(\)\)/g) || []).length >= 5);
  ok('设置栏目高亮平滑过渡', /sectionItem\(label[\s\S]{0,700}\.animation\(\{ duration: 200/.test(settings));
  ok('外观三选高亮平滑过渡', /themeMode === mode[\s\S]{0,300}\.animation\(\{ duration: 200/.test(settings));
  ok('顶层导航切换带内容动效', (index.match(/\.transition\(this\.paneTransition\(\)\)/g) || []).length >= 8);
  ok('键|服务器子页签为铺满 pill 选中态（实色+描边）',
    /connSubTab\(label[\s\S]{0,400}\.backgroundColor\(this\.connTab === target\s*\? \$r\('app\.color\.bg_surface'\) : Color\.Transparent\)/.test(index));
  // 栏目高亮是滑动滑块：从原位置滑向新位置，途中先鼓再收（放大镜手感）
  const railSeg = parts.slice(parts.indexOf('export struct AppRail'), parts.indexOf('export struct AppTabBar'));
  const dockSeg = parts.slice(parts.indexOf('export struct AppTabBar'), parts.indexOf('export struct Chevron'));
  ok('侧边轨高亮是滑动滑块', /\.position\(\{ x: 0, y: this\.indY \}\)[\s\S]{0,120}scale\(\{ x: this\.indScale/.test(railSeg) &&
    railSeg.includes('syncIndicator(this.indVisible)'));
  // 旧的「激活辉光滑块 + 三层径向渐变拖尾 + 跟踪光斑」整套移除，
  // 换成 Canvas 白色粒子层；激活态改阴影表达
  ok('dock 光效改为 Canvas 粒子层，移除辉光滑块与径向拖尾',
    /import \{ DockParticles \} from '\.\/DockParticles'/.test(parts) &&
    /DockParticles\(\{[\s\S]{0,400}emitSeq: this\.emitSeq/.test(dockSeg) &&
    !dockSeg.includes('syncSelection') && !dockSeg.includes('selVisible') &&
    !dockSeg.includes('glowLayer') &&
    (dockSeg.match(/radialGradient/g) || []).length === 0);
  ok('设置栏目高亮滑块滑动+放大', settings.includes('syncIndicator(true)') &&
    settings.includes('indScale = 1.22') &&
    settings.includes('.position({ x: this.indX, y: this.indY })'));
  ok('键|服务器分段控件改为铺满双 pill（与订阅页一致）',
    !index.includes('syncSubIndicator') && !index.includes('subIndX') &&
    !index.includes('subTabsWidth') &&
    /connSubTab\(label: string, target: string\)[\s\S]{0,400}\.borderRadius\(RADIUS_CONTROL\)[\s\S]{0,160}\.border\(\{ width: this\.connTab === target \? 1 : 0,/
      .test(index) &&
    /connSubTabs\(\)[\s\S]{0,320}\.backgroundColor\(\$r\('app\.color\.bg_surface_tertiary'\)\)/
      .test(index));
  ok('日志过滤档高亮滑块滑动+放大', logView.includes('syncFilterIndicator(true)') &&
    logView.includes('fIndScale = 1.22') &&
    logView.includes('chipW.set(f.key'));
  ok('滑块放大镜脉冲统一两段弹簧', (settings.match(/springMotion\(0\.30, 0\.62\)/g) || []).length >= 1 &&
    (index.match(/springMotion\(0\.30, 0\.62\)/g) || []).length >= 1 &&
    (railSeg.match(/springMotion\(0\.30, 0\.62\)/g) || []).length >= 1 &&
    (logView.match(/springMotion\(0\.30, 0\.62\)/g) || []).length >= 1);
  ok('dock 揉面形变：整体压扁下沉倾斜，图标文字跟着变不反向抵消',
    /\.scale\(\{\s*x: 1 \+ 0\.04 \* this\.pinchStrength,\s*y: 1 - 0\.16 \* this\.pinchStrength/.test(dockSeg) &&
    /\.translate\(\{\s*y: 5 \* this\.pinchStrength\s*\}\)/.test(dockSeg) &&
    /\.rotate\(\{\s*angle: 6 \* this\.kneadTilt/.test(dockSeg) &&
    // 内容层不再反向 scale——形变影响整个 dock 是预期效果
    !/x: 1 \/ \(1 \+ 0\.08 \* this\.pinchStrength\)/.test(dockSeg) &&
    !/\.clipShape\(/.test(dockSeg));
  ok('激活辉光落在图标与文字本体，不是 tab 容器外圈',
    /navIcon\(item: RailItem[\s\S]{0,6000}\.textShadow\(this\.active === item\.id/.test(dockSeg) &&
    /Text\(item\.label\)[\s\S]{0,4000}\.textShadow\(this\.active === item\.id/.test(dockSeg) &&
    !/\.shadow\(this\.active === item\.id[\s\S]{0,160}GlassTokens\.washRim\(\)/.test(dockSeg));
  ok('设置齿轮辉光沿图案轮廓（叠层 blur），不用 SymbolGlyph 容器 shadow',
    /item\.id === 'settings'[\s\S]{0,500}Stack\(\)[\s\S]{0,500}\.blur\(3\)[\s\S]{0,200}\.opacity\(this\.active === item\.id/.test(parts) &&
    !/SymbolGlyph\(\$r\('sys\.symbol\.gearshape'\)\)[\s\S]{0,400}\.shadow\(this\.active/.test(parts));
  ok('pickTab 切回连接工作区', /id === 'conns'[\s\S]{0,120}this\.tab = 'conns'/.test(index));

  // 日志页：刷新/清空收进顶部卡、点击日志行弹详情浮层
  const filterSeg = logView.slice(logView.indexOf('// 分类过滤'), logView.indexOf('// 日志流'));
  ok('刷新清空收进顶部卡片', !filterSeg.includes("'清空'") && !filterSeg.includes("'刷新'") &&
    logView.slice(0, logView.indexOf('// 分类过滤')).includes("'刷新'") &&
    logView.slice(0, logView.indexOf('// 分类过滤')).includes("'清空'"));
  ok('过滤切换行淡入淡出', /applyFilter\(key: string\)[\s\S]{0,200}animateTo\(\{ duration: 180/.test(logView) &&
    logView.includes('.transition(TransitionEffect.OPACITY'));
  ok('点击日志行弹详情浮层', logView.includes('detailOverlay(entry: LogEntry)') &&
    logView.includes('fullTime(') &&
    /onClick\(\(\) => \{[\s\S]{0,120}this\.selected = entry/.test(logView));
  ok('详情浮层可经遮罩关闭',
    /ModalCard\(\{/.test(logView) &&
    /closeButtonId: 'log-detail-close'/.test(logView) &&
    /onDismiss: \(\) => \{[\s\S]{0,80}this\.selected = null/.test(logView));

  // 设置中心接入：EntryAbility 首帧前同步写 AppStorage；设置页控件全部
  // 经 SettingsStore（唯一数据源）读写，不直接摸 preferences
  const abilitySrc = await readFile(join(ROOT, 'entry/src/main/ets/entryability/EntryAbility.ets'), 'utf8');
  ok('冷启动同步外观写入 AppStorage',
    abilitySrc.includes('SettingsStore.init(this.context)') &&
    abilitySrc.includes("AppStorage.setOrCreate('appThemeMode', theme)") &&
    /AppStorage\.get<string>\('appThemeMode'\)/.test(index) &&
    abilitySrc.includes('ConfigurationConstant.ColorMode.COLOR_MODE_DARK') &&
    index.includes('SettingsStore.update(KEY_THEME, next)'));
  ok('设置页偏好/阈值/策略控件走 SettingsStore',
    settings.includes('SettingsStore.resolve(KEY_MONO_FONT)') &&
    settings.includes('SettingsStore.resolveNumber(KEY_HARD_BYTES)') &&
    settings.includes('this.setSetting(KEY_DANGER_CONFIRM') &&
    settings.includes('SettingsStore.resetGroup(appearanceKeys())') &&
    settings.includes('阈值已更新（即时生效）') &&
    settings.includes('自动刷新频率已更新（即时生效）') &&
    !settings.includes('redis_easy_settings'));
  ok('偏好片与阈值步进用整块 Button 命中',
    /struct SegmentedPicker[\s\S]{0,500}Button\(this\.labels\[i\]\)/.test(settings) &&
    /@Prop selected: string/.test(settings) &&
    (settings.match(/SegmentedPicker\(\{/g) || []).length === 5 &&
    /stepButton[\s\S]{0,400}Button\(label\)/.test(settings) &&
    (settings.match(/this\.stepButton\(/g) || []).length === 6);
  ok('设置反馈按分组就近显示',
    settings.includes('@State private appearanceHint') &&
    settings.includes('@State private limitHint') &&
    settings.includes('@State private dangerHint') &&
    !settings.includes('settingsHint') &&
    /显示偏好[\s\S]{0,3000}this\.appearanceHint\.length/.test(settings) &&
    /阈值与刷新[\s\S]{0,4000}this\.limitHint\.length/.test(settings) &&
    /危险操作确认[\s\S]{0,2000}this\.dangerHint\.length/.test(settings));
  ok('设置改动即时广播到值页',
    index.includes('this.syncSettingsPrefs();') &&
    index.includes('this.onSettingsChanged(key, value);') &&
    /KEY_MONO_FONT\) \{[\s\S]{0,120}this\.monoFontPref = value[\s\S]{0,60}this\.activeMonoSize = this\.monoSize\(\)/.test(index) &&
    /KEY_TIME_DISPLAY\) \{[\s\S]{0,120}this\.recomputeTtl\(\)/.test(index) &&
    /KEY_BINARY_DISPLAY\) \{[\s\S]{0,80}this\.binaryDisplayPref = value/.test(index) &&
    /KEY_HARD_BYTES\) \{[\s\S]{0,160}this\.refreshValue\(true\)/.test(index) &&
    /monoSize: this\.activeMonoSize[\s\S]{0,120}binaryDisplay: this\.binaryDisplayPref/.test(index));
  ok('确认策略展示内置高危清单且无移除入口',
    settings.includes('DANGEROUS_LABELS.join') &&
    settings.includes('内置高危命令（只读展示，不可移除）') &&
    !/DANGEROUS_(COMMANDS|LABELS)\.(splice|pop|shift|delete)/.test(settings));
  ok('只读标识进入顶栏与连接列表',
    /TopBar\(\{[\s\S]{0,600}readOnly: this\.currentReadOnly/.test(index) &&
    /Text\('只读'\)/.test(await readFile(join(ROOT, 'entry/src/main/ets/view/ShellParts.ets'), 'utf8')) &&
    /Text\('只读'\)/.test(await readFile(join(ROOT, 'entry/src/main/ets/view/ConnPane.ets'), 'utf8')));

  // 导航文字对齐：图标与文字钉死高度再居中，字形行高差不再带偏基线
  // （图标渲染统一收口到成员 Builder navIcon：文本字形 + 设置的 gearshape
  // 符号字形；必须用成员 Builder 让颜色依赖 this.active，全局 Builder 按
  // 值传参不刷新——实测切换 tab 图标高亮冻结在旧 tab 上）
  ok('dock 图标固定高度', /dockItem[\s\S]*?this\.navIcon\(item, 17, 24\)/.test(parts));
  ok('rail 图标固定高度', /AppRail[\s\S]*?this\.navIcon\(item, 15, 22\)/.test(parts));
  ok('设置图标用单色矢量齿轮', /SymbolGlyph\(\$r\('sys\.symbol\.gearshape'\)\)/.test(parts) &&
    /navIcon\(item: RailItem[\s\S]*?item\.id === 'settings'/.test(parts));
  ok('图标颜色在 Builder 体内随激活态推导（非按值传参）',
    !/export function navGlyph/.test(parts) &&
    (parts.match(/navIcon\(item: RailItem/g) || []).length >= 2);
  // dock 宽度占屏宽约 3/4：条目 layoutWeight(1) 均分保持等宽（selectAt 命中推断的前提）
  const tabSeg = parts.slice(parts.indexOf('export struct AppTabBar'), parts.indexOf('export struct Chevron'));
  ok('dock 条目均分等宽', /dockItem\(item: RailItem, idx: number\) \{[\s\S]*?\.layoutWeight\(1\)/.test(parts) &&
    !/dockItem\(item: RailItem, idx: number\) \{[\s\S]*?\.width\(64\)/.test(parts));
  ok('dock 胶囊占屏宽 3/4', tabSeg.includes(".width('75%')"));
  // 上滑隐藏 / 下滑唤出 dock（Q 弹弹簧动画）
  ok('dock 可上滑隐藏下滑唤出', index.includes('dockHidden') &&
    /this\.applyVerticalSwipe\(dy < 0\)/.test(index) &&
    /translate\(\{ y: this\.dockHidden \? 180 : 0 \}\)/.test(index));
  ok('dock 进出用弹簧曲线', /springMotion\(0\.30, 0\.62\)/.test(index));
  ok('dock 命中检测独立成 hitIndex', /hitIndex\(windowX: number, windowY: number\): number/.test(parts) &&
    /selectAt\(windowX[\s\S]{0,120}hitIndex\(/.test(parts));
  // 选择来源必须只有 selectAt 一个：dockItem 上再挂 onClick，小距离滑动
  // 松开时 click（按下位置）会在 Up（松手位置）之后到达并覆盖，
  // 表现为「滑动松开后激活的 tab 不对」
  const dockItemSeg = parts.slice(parts.indexOf('dockItem(item: RailItem, idx: number)'));
  ok('dock 条目无 onClick（选择统一走 selectAt）',
    !dockItemSeg.slice(0, dockItemSeg.indexOf('build() {')).includes('.onClick(') &&
    /hitTestBehavior\(this\.dockHidden \? HitTestMode\.None : HitTestMode\.Transparent\)/.test(index));
  ok('触点驱动容器形变而非放大图标',
    /this\.pinchStrength = 1/.test(dockSeg) &&
    /this\.releasePinch\(\)/.test(dockSeg) &&
    parts.includes('springMotion(0.34, 0.68)') &&
    !/idx === this\.hoverIdx \? \{ x: 1\.08/.test(parts));
  ok('滑动焦点移动发粒子请求（首帧原地发射不带长尾）',
    /this\.emitSeq\+\+/.test(dockSeg) &&
    /this\.emitDx = this\.snapTrail \? 0 : dx/.test(dockSeg) &&
    /this\.emitDy = this\.snapTrail \? 0 : dy/.test(dockSeg) &&
    /this\.kneadTilt = this\.snapTrail \? 0 :/.test(dockSeg) &&
    /this\.emitActive = true/.test(dockSeg));
  const particleSrc = await readFile(join(ROOT, 'entry/src/main/ets/view/DockParticles.ets'), 'utf8');
  ok('粒子组件：官方 Particle 双层发光 + 命中穿透',
    /Particle\(\{[\s\S]*?particles:/.test(particleSrc) &&
    /ParticleType\.POINT/.test(particleSrc) &&
    /DistributionType\.GAUSSIAN/.test(particleSrc) &&
    /ParticleUpdater\.CURVE/.test(particleSrc) &&
    /index: 0, emitRate[\s\S]{0,300}index: 1, emitRate/.test(particleSrc) &&
    /\.emitter\(this\.emitters\)/.test(particleSrc) &&
    /\.hitTestBehavior\(HitTestMode\.None\)/.test(particleSrc));
  ok('粒子光晕范围：大发射区 + 大半径 + 扩散飘远',
    /size: \{ width: 20, height: 26 \}/.test(particleSrc) &&
    /config: \{ radius: 9 \}/.test(particleSrc) &&
    /from: 0\.6, to: 2\.8, startMillis: 0, endMillis: 880/.test(particleSrc) &&
    /velocity: \{ speed: \[4, 15\]/.test(particleSrc) &&
    /config: \{ radius: 3 \}/.test(particleSrc));
  ok('粒子发射器每帧跟实时触点（不被 burst 钉死在 tab 中心）',
    /const x: number = this\.emitX;[\s\S]{0,80}const y: number = this\.emitY;/.test(particleSrc) &&
    !/burstSeq > 0 \? this\.burstToX/.test(particleSrc) &&
    /this\.emitX = nextX;[\s\S]{0,120}this\.emitY = nextY;[\s\S]{0,120}this\.emitSeq\+\+/.test(dockSeg));
  ok('粒子组件：松手 emitRate 归零 + 低电量降密度',
    /hazeRate: number = this\.emitActive && this\.emitting \? \(this\.reduced \? 24 : 48\) : 0/.test(particleSrc) &&
    /coreRate: number = this\.emitActive && this\.emitting \? \(this\.reduced \? 36 : 72\) : 0/.test(particleSrc) &&
    /batteryInfo\.batterySOC < 20/.test(particleSrc));
  // 全局并行手势：子容器（列表等）内的滑动同样驱动 dock；横滑切栏目→tab
  const diag = await readFile(join(ROOT, 'entry/src/main/ets/view/DiagPane.ets'), 'utf8');
  const logViewSrc = await readFile(join(ROOT, 'entry/src/main/ets/view/LogView.ets'), 'utf8');
  // 竖滑检测挂内容层 onTouch 而不是 PanGesture：竖直 pan 与 scrollable
  // 同向竞争，pan 一旦抢成功会把整个滚动压死（列表滚不动、滚动事件停发，
  // 实测 distance 8 复现）；触摸事件不参与竞争，滚动照常。方向在位移过
  // 阈值的那一帧判定，回弹（手指已抬）与惯性 fling（无触摸）不会反向改写
  ok('竖滑检测挂 onTouch（30vp 过阈值一次生效）',
    /\.onTouch\(\(event: TouchEvent\) => this\.globalTouch\(event\)\)/.test(index) &&
    /private globalTouch\(event: TouchEvent\): void/.test(index) &&
    /Math\.abs\(dy\) < 30/.test(index) &&
    /this\.touchDone = true;/.test(index) &&
    !index.includes('.parallelGesture(PanGesture('));
  ok('dock 起点的触摸不判显隐（归滑动选 tab）',
    /this\.touchDone = !this\.dockHidden && this\.inDockArea\(/.test(index) &&
    /private inDockArea\(windowX: number, windowY: number\): boolean/.test(index) &&
    /getRectangleById\('glassDock'\)/.test(index));
  ok('边界越界切栏目为附加效果（dock 显隐无条件跟随方向）',
    /applyVerticalSwipe\(up: boolean\): void[\s\S]{0,700}this\.stepSettingsSection\(up \? 1 : -1\);[\s\S]{0,120}this\.setDockHidden\(up\);/.test(index) &&
    (index.match(/this\.setDockHidden\(up\);/g) || []).length === 1 &&
    /private stepSettingsSection\(dir: number\): void/.test(index));
  // 单一事件源：竖滑判定只收口在 globalTouch → applyVerticalSwipe 一条链，
  // 不再并行监听滚动事件（onWillScroll/onDidScroll/onScrollFrameBegin 全部退场）
  ok('竖滑为单一事件源（无滚动路径/手势路径并存）',
    /applyVerticalSwipe\(up: boolean\): void/.test(index) &&
    (index.match(/applyVerticalSwipe\(/g) || []).length === 2 &&
    !index.includes('onContentScrolled') &&
    !index.includes('onScrollMove') &&
    !index.includes('onWillScroll'));
  // 显隐动作收口：dockHidden 唯一写入点在 setDockHidden（幂等），任何来源
  // 都函数调用控制显隐；滑动策略（设置页边界切栏目）留在 applyVerticalSwipe
  ok('dock 显隐唯一写入点 setDockHidden（幂等+调用方无关）',
    /setDockHidden\(hidden: boolean\): void \{/.test(index) &&
    /if \(this\.dockHidden === hidden\) \{\s*return;/.test(index) &&
    (index.match(/this\.dockHidden = [^h]/g) || []).length === 0 &&
    /this\.setDockHidden\(up\);/.test(index));
  ok('dock 内层 pan 拦截全局手势并兜底选择',
    /PanGesture\(\{ fingers: 1, direction: PanDirection\.All, distance: 5 \}\)/.test(parts) &&
    /onActionEnd\(\(\) => \{[\s\S]{0,80}selectAt\(this\.lastWX, this\.lastWY\)/.test(parts) &&
    /onActionUpdate\(\(event: GestureEvent\) => \{[\s\S]{0,200}panBaseX \+ event\.offsetX/.test(parts));
  ok('横滑：设置页直接切 tab、连接工作区先切子页签再降级 tab',
    /handleHorizontalSwipe\(offsetX[\s\S]{0,400}this\.tab !== 'settings' && this\.stepSection\(dir\)[\s\S]{0,80}stepTab\(dir\)/.test(index) &&
    /const dir: number = offsetX < 0 \? 1 : -1/.test(index));
  ok('设置栏目顺序与子页签顺序常量', index.includes("['general', 'diag', 'logs', 'feedback', 'about']") &&
    index.includes("['server', 'keys']"));
  ok('设置页栏目状态上提（@Prop+Watch+回写）', /@Prop @Watch\('onSectionChanged'\) section/.test(settings) &&
    settings.includes('onSectionChange(target)') &&
    /onSectionChange: \(target: string\) => \{\s*this\.settingsSection = target;/.test(index));
  ok('设置页滚动边界上报（内联 Scroll 实测几何）', settings.includes('reportEdge()') &&
    (settings.match(/\.onScroll\(\(_x: number, y: number\)/g) || []).length === 3 &&
    settings.includes('onChildEdge(atTop, atBottom)'));
  ok('诊断页边界上报', diag.includes('onEdge: (atTop: boolean, atBottom: boolean) => void') &&
    diag.includes('reportEdge()') && diag.includes('.onScroll((_x: number, y: number)'));
  ok('日志列表边界上报（onScrollIndex/onReachStart/onReachEnd）',
    logViewSrc.includes('onEdge: (atTop: boolean, atBottom: boolean) => void') &&
    logViewSrc.includes('.onScrollIndex((start: number, end: number)') &&
    logViewSrc.includes('.onReachStart(') && logViewSrc.includes('.onReachEnd('));

  // —— 左滑删除与默认视图约定 ——
  const keyPane = await readFile(join(ROOT, 'entry/src/main/ets/view/KeyPane.ets'), 'utf8');
  const connPaneSrc = await readFile(join(ROOT, 'entry/src/main/ets/view/ConnPane.ets'), 'utf8');
  ok('连接列表行左滑删除', /\.swipeAction\(\{ end: this\.deleteSwipe\(row\) \}\)/.test(connPaneSrc) &&
    /deleteSwipe\(row: TreeRow\)/.test(connPaneSrc));
  ok('文件夹删除先弹窗决定子链接去留', /confirmDeleteFolder\(row: TreeRow\)/.test(connPaneSrc) &&
    /AlertDialog\.show\(\{/.test(connPaneSrc) &&
    /onDeleteFolder\(row\.id, false\)/.test(connPaneSrc) &&
    /onDeleteFolder\(row\.id, true\)/.test(connPaneSrc));
  ok('空文件夹删除不弹窗', /hasEntriesIn\(folderId: string\): boolean/.test(connPaneSrc) &&
    /if \(!this\.hasEntriesIn\(row\.id\)\) \{\s*this\.onDeleteFolder\(row\.id, false\);/.test(connPaneSrc));
  ok('键列表平铺与树模式都能左滑删除',
    (keyPane.match(/\.swipeAction\(\{ end: /g) || []).length === 2 &&
    /onDeleteKey: \(key: string\) => void/.test(keyPane));
  ok('键页默认树模式', index.includes('@State treeMode: boolean = true'));
  ok('删除键失败时行保留', /删除键失败/.test(index) && /removeKey\(key\)/.test(index));
  ok('概览子页签在第一位', /connSubTab\('概览', 'server'\)/.test(index) &&
    index.indexOf("connSubTab('概览', 'server')") < index.indexOf("connSubTab('键', 'keys')"));
  ok('子页签统一为订阅页铺满双 pill（无 200vp 轨道/滑动垫）',
    !index.includes('subTabsWidth') && !index.includes('subRowW') &&
    // 铺满整行 + 底色容器 + 两枚带 1px 选中描边的 pill
    /connSubTabs\(\)[\s\S]{0,260}\.width\('100%'\)\s*\.padding\(\{ left: 12, right: 12, top: 8, bottom: 8 \}\)\s*\.backgroundColor\(\$r\('app\.color\.bg_surface_tertiary'\)\)/.test(index) &&
    /\.borderRadius\(RADIUS_CONTROL\)/.test(index) &&
    /this\.connTab === target \? 1 : 0/.test(index));
  done();
}

// ---------------------------------------------------------------- 键浏览与值视图
{
  const done = group('键浏览与值视图');
  const index = await readFile(join(ROOT, 'entry/src/main/ets/pages/Index.ets'), 'utf8');
  const keyPane = await readFile(join(ROOT, 'entry/src/main/ets/view/KeyPane.ets'), 'utf8');
  const valuePane = await readFile(join(ROOT, 'entry/src/main/ets/view/ValuePane.ets'), 'utf8');
  const valueOverlay = await readFile(join(ROOT, 'entry/src/main/ets/view/ValueOverlay.ets'), 'utf8');
  const valueOverlayModel = await readFile(join(ROOT, 'entry/src/main/ets/view/ValueOverlayModel.ets'), 'utf8');
  const settingsPane = await readFile(join(ROOT, 'entry/src/main/ets/view/SettingsPane.ets'), 'utf8');
  const refreshInterval = await readFile(join(ROOT, 'entry/src/main/ets/service/settings/RefreshInterval.ets'), 'utf8');
  const cellFormat = await readFile(join(ROOT, 'entry/src/main/ets/format/CellFormat.ets'), 'utf8');
  const codec = await readFile(join(ROOT, 'entry/src/main/ets/format/Codec.ets'), 'utf8');
  const hex = await readFile(join(ROOT, 'entry/src/main/ets/format/Hex.ets'), 'utf8');
  const richText = await readFile(join(ROOT, 'entry/src/main/ets/format/RichText.ets'), 'utf8');
  const formatter = await readFile(join(ROOT, 'entry/src/main/ets/format/Formatter.ets'), 'utf8');
  const probe = await readFile(join(ROOT, 'entry/src/main/ets/format/Probe.ets'), 'utf8');
  const formatTypes = await readFile(join(ROOT, 'entry/src/main/ets/format/FormatTypes.ets'), 'utf8');
  const yamlBridge = await readFile(join(ROOT, 'entry/src/main/ets/format/YamlBridge.ets'), 'utf8');
  const colorLight = await readFile(join(ROOT, 'entry/src/main/resources/base/element/color.json'), 'utf8');
  const colorDark = await readFile(join(ROOT, 'entry/src/main/resources/dark/element/color.json'), 'utf8');
  const valueProfile = await readFile(join(ROOT, 'entry/src/main/ets/format/ValueProfile.ets'), 'utf8');
  const actionsForTypesSrc = await readFile(join(ROOT, 'entry/src/main/ets/data/ValueActions.ets'), 'utf8');
  const keyFilter = await readFile(join(ROOT, 'entry/src/main/ets/shell/KeyFilter.ets'), 'utf8');
  const model = await readFile(join(ROOT, 'entry/src/main/ets/shell/KeyListModel.ets'), 'utf8');
  const timeDisplay = await readFile(join(ROOT, 'entry/src/main/ets/format/TimeDisplay.ets'), 'utf8');
  const VIEW_TYPES = ['string', 'json', 'hash', 'list', 'set', 'zset', 'stream', 'bitmap', 'hll', 'geo'];

  ok('SCAN 增量加载接上命令出口',
    /private async scanKeys\(reset: boolean\): Promise<void>/.test(index) &&
    /const cursor: string = reset \? '0' : this\.source\.model\.cursor/.test(index) &&
    /\['SCAN', cursor, 'COUNT', '200'\]/.test(index) &&
    /args\.push\('MATCH', match\)/.test(index) &&
    /this\.source\.model\.append\(rows, nextCursor, nextCursor === '0'\)/.test(index));
  ok('SCAN 回复按 seq 丢弃过期结果',
    /const seq: number = this\.scanSeq/.test(index) &&
    /if \(seq !== this\.scanSeq\) \{/.test(index) &&
    /this\.scanSeq \+= 1/.test(index));
  ok('键列表刷新先暂存后整体替换，不发请求就清空',
    /if \(reset\) \{\s*this\.scanSeq \+= 1;\s*\/\/ 旧列表留到新数据读齐后再换/.test(index) &&
    /const staged: KeyListModel = new KeyListModel\(\)/.test(index) &&
    /staged\.append\(rows, nextCursor, nextCursor === '0'\)/.test(index) &&
    /this\.source\.model\.replaceWith\(staged\)/.test(index) &&
    /this\.source\.notifyReload\(\)/.test(index));
  ok('刷新期间不在请求前清空模型与行数',
    !/if \(reset\) \{[\s\S]{0,120}this\.source\.model\.reset\(\)/.test(index) &&
    !/if \(reset\) \{[\s\S]{0,200}this\.keysTotal = 0/.test(index));
  ok('分页键的类型与 TTL 走流水线补齐',
    /metaCommands\.push\(\['TYPE', key\]\)/.test(index) &&
    /metaCommands\.push\(\['TTL', key\]\)/.test(index) &&
    /session\.executeBatch\(metaCommands, 5000\)/.test(index));
  ok('过滤器区分本地关键字与服务端 MATCH',
    /private onKeyFilterChange\(text: string\): void/.test(index) &&
    /scanMatch\(this\.keyFilter\)/.test(index) &&
    /过滤键名（含 \* \? 走服务端 MATCH）/.test(keyPane) &&
    /filteredBy\(this\.filter\)/.test(keyPane) &&
    keyFilter.includes("text.indexOf('*') >= 0") &&
    model.includes('filteredBy(needle: string): KeyListModel'));
  ok('值页刷新保留旧正文直到新数据就绪',
    /private async openValue\(key: string, preserve: boolean = false\)/.test(index) &&
    /if \(!preserve\) \{[\s\S]{0,320}this\.assignValueView\(ValueView\.empty\(''\)\)/.test(index) &&
    /return this\.openValue\(this\.selectedKey, true\)/.test(index) &&
    /this\.commitValue\(meta, ttl, stamp\)/.test(index) &&
    /private commitValue\(meta: KeyMeta, ttl: string, stamp: number\): void/.test(index));
  ok('刷新不清空也不误复位读取态',
    /if \(seq === this\.valueSeq\) \{\s*this\.valueLoading = false/.test(index) &&
    /序号最新的那次加载才有权复位/.test(index) &&
    !/if \(preserve\) \{[\s\S]{0,120}this\.assignValueView\(ValueView\.empty/.test(index));
  ok('保存刷新后双层 ForEach 随 epoch 重建节点（行 key + cell key 都带版本戳）',
    valuePane.includes('@Prop valueEpoch: number = 0') &&
    valuePane.includes("this.valueEpoch.toString() + '-' + row.id)") &&
    /this\.valueEpoch\.toString\(\) \+ '-' \+\s+row\.id \+ '-' \+ index\.toString\(\) \+ '-' \+/.test(valuePane) &&
    valuePane.includes('(cellHasStructure(cell) ? cellSummary(cell) : cell))') &&
    !valuePane.includes("row.id + '-' + index.toString())") &&
    index.includes('valueEpoch: this.valueEpoch') &&
    /private assignValueView\(view: ValueView\): void \{\s*this\.valueView = view;\s*this\.valueEpoch\+\+;\s*\}/.test(index));
  ok('所有类型的值视图赋值都走统一入口递增 epoch（覆盖分页/搜索/演示/清空）',
    /private assignValueView\(view: ValueView\): void \{\s*this\.valueView = view;\s*this\.valueEpoch\+\+;\s*\}/.test(index) &&
    (index.match(/this\.assignValueView\(/g) || []).length >= 8 &&
    (index.match(/this\.valueView = /g) || []).length === 1);
  ok('单列类型（set）首列撑满把操作列顶到右边界，多列类型布局不变',
    /private stretchFirstColumn\(\): boolean \{\s*return this\.valueView\.columns\.length <= 1;\s*\}/.test(valuePane) &&
    (valuePane.match(/\.width\(index === 0 && !this\.stretchFirstColumn\(\) \? this\.firstColumnWidth\(\) : 0\)/g) || []).length === 2 &&
    (valuePane.match(/\.layoutWeight\(index === 0 && !this\.stretchFirstColumn\(\) \? 0 : 1\)/g) || []).length === 2);
  ok('写入后状态栏不残留 DBG 诊断文案',
    !index.includes('DBG kind=') && !index.includes('dbgRows'));
  ok('值详情不再留占位文案',
    !valuePane.includes('值详情将在键浏览与值视图接入后显示') &&
    valuePane.includes('this.viewSwitcher()') &&
    valuePane.includes('this.formatContent()') &&
    valuePane.includes('this.valueContent()'));
  ok('元信息与十类视图 / 格式链路都已接线',
    /KeyMetaReader\.phaseOnePlan\(\[key\]\)/.test(index) &&
    /KeyMetaReader\.phaseTwoPlan\(metas, this\.registry\)/.test(index) &&
    /new ValueReader\(/.test(index) &&
    /export const VIEW_TYPES: string\[\] = \[/.test(actionsForTypesSrc) &&
    /export function allowedViewTypes\(rawType: string\): string\[\]/.test(actionsForTypesSrc) &&
    VIEW_TYPES.every((id) => actionsForTypesSrc.includes("T_" + id.toUpperCase())) &&
    /allowedViewTypes\s*\n\} from '\.\.\/data\/ValueActions'/.test(valuePane) &&
    valuePane.includes('this.allowedTypeViews()') &&
    index.includes('KNOWN_FORMATS'));
  ok('集合值表格化：列头 + 搜索/排序 + 区间分页 + 行内增删改',
    /@Builder\s+valueTable\(\)/.test(valuePane) &&
    valuePane.includes('this.valueView.columns') &&
    valuePane.includes('this.onValueQuery(v)') &&
    valuePane.includes('this.cycleSort()') &&
    valuePane.includes('this.onValuePage(this.valuePage.offset - this.valuePage.limit)') &&
    valuePane.includes('W_ADD') && valuePane.includes('W_REMOVE') &&
    /onOpenRowEdit\(W_UPDATE/.test(valuePane) &&
    /this\.valueView\.type === 'list'/.test(valuePane));
  ok('复杂值单元格可展开查看（全局浮层 + 解码链 + 八视图 + JSON 树）',
    /export function renderCellValue\(/.test(
      await readFile(join(ROOT, 'entry/src/main/ets/format/CellFormat.ets'), 'utf8')) &&
    valuePane.includes('cellHasStructure(cell) ? cellSummary(cell) : cell') &&
    valuePane.includes("sys.symbol.eye") &&
    valuePane.includes(".accessibilityText('查看')") &&
    valuePane.includes('this.onInspectValue(') &&
    !valuePane.includes('cellInspector') &&
    /openInspect\(title: string, raw: string\)/.test(valueOverlayModel) &&
    valueOverlayModel.includes('this.inspectProfile = profileValue(raw)') &&
    valueOverlayModel.includes('this.inspectFormat = renderCellValue(raw') &&
    valueOverlay.includes('CELL_VIEWS') &&
    valueOverlay.includes('this.model.switchInspectFormat(id)') &&
    valueOverlay.includes('this.model.selectInspectLayer(index)') &&
    valueOverlay.includes('ForEach(this.model.inspectVisibleLines()') &&
    valueOverlay.includes('this.model.toggleInspectFold(line.path)') &&
    valueOverlay.includes('ModalCard({') &&
    valueOverlay.includes('desiredWidth: W_DIALOG_XLARGE') &&
    valueOverlay.includes('closeButtonId: \'value-inspect-close\'') &&
    index.includes('this.valueOverlay.openInspect(title, raw)') &&
    index.includes('this.valueOverlayPane()') &&
    index.includes('this.setDockHidden(true)'));
  ok('值详情后台初判编码/类型色块 + 默认文本展示',
    valueProfile.includes('export function profileValue(') &&
    valueProfile.includes('export class ValueProfile') &&
    valueProfile.includes('ENC_UTF8') && valueProfile.includes('ENC_BINARY') &&
    valueProfile.includes('best.confident() && best.kind !== KIND_FALLBACK') &&
    valueOverlayModel.includes('inspectProfile: ValueProfile = new ValueProfile()') &&
    valueOverlayModel.includes('this.inspectProfile = profileValue(raw)') &&
    valueOverlay.includes('Text(this.model.inspectProfile.encoding)') &&
    valueOverlay.includes('Text(this.model.inspectProfile.type)') &&
    valueOverlay.includes(".accessibilityText('编码 ' + this.model.inspectProfile.encoding)") &&
    valueOverlay.includes(".accessibilityText('类型 ' + this.model.inspectProfile.type)") &&
    valueOverlay.includes('private profileChipColor()') &&
    valueOverlay.includes("this.copyLink('ov-copy-raw'") &&
    cellFormat.includes('export function cellInitialFormat(') &&
    /cellInitialFormat\(_candidates: Candidate\[\]\): string \{\s*\n\s*return F_TEXT;/.test(cellFormat));
  ok('单段文本不再重复渲染「文本 → 文本」摘要',
    !valuePane.includes("Text(this.formatState.chainText.length > 0 ? this.formatState.chainText : '解码链路')") &&
    valuePane.includes('this.formatState.steps.length > 1 && this.formatState.chainText.length > 0') &&
    valuePane.includes('Text(this.formatState.chainText)'));
  ok('整值复制/编辑按类型收口，集合类型不再摆空按钮',
    valuePane.includes("import {") && valuePane.includes('canCopyWhole, canEditWhole, canAdd, addLabel') &&
    valuePane.includes('if (canCopyWhole(this.actionType()))') &&
    valuePane.includes('if (canEditWhole(this.actionType()))') &&
    valuePane.includes('private actionType()') &&
    (valuePane.match(/if \(canCopyWhole\(this\.actionType\(\)\)\)/g) || []).length === 1 &&
    (valuePane.match(/if \(canEditWhole\(this\.actionType\(\)\)\)/g) || []).length === 1);
  ok('探测结论只做徽章，不覆盖 string 底层标签',
    valuePane.includes('@Prop detectedType: string') &&
    valuePane.includes('Text(this.keyType)') &&
    /if \(this\.detectedType\.length > 0 && this\.detectedType !== this\.keyType\)/.test(valuePane) &&
    valuePane.includes('Text(this.detectedType.toUpperCase())') &&
    valuePane.includes("backgroundColor($r('app.color.accent_soft'))") &&
    index.includes('keyType: this.keyType,') &&
    index.includes('detectedType: this.detectedType,') &&
    !index.includes('displayType') &&
    index.includes('&& this.formatState.detectedType !== meta.type') &&
    index.includes("? this.formatState.detectedType : '';") &&
    // 手动选过的格式要跨自动刷新保留，否则 JSON 按钮点完一秒就退回文本
    /@State formatOverride: string = ''/.test(index) &&
    index.includes('controller.open(key, this.formatOverride)') &&
    index.includes('this.formatOverride = id;') &&
    (index.match(/this\.formatOverride = '';/g) || []).length >= 4);
  ok('JSON 格式化视图与 hash 单元格同为富文本树且按类型分色',
    // 整键 JSON 生成 lines 富文本树（Formatter），ValuePane 用同款 cellRichContent 渲染
    formatter.includes('state.lines = jsonRichLines(parsed.node, 2000);') &&
    /@Builder\s*\n\s*formatRichContent\(\)/.test(valuePane) &&
    /ForEach\(this\.formatVisibleLines\(\), \(line: RichLine\)/.test(valuePane) &&
    valuePane.includes('.fontColor(this.segmentColor(segment.role))') &&
    valuePane.includes(' this.formatRichContent()') &&
    valuePane.includes("line.collapsible ? (this.isFormatFolded(line.path) ? '▸' : '▾') : ' '") &&
    // rows 表格退居 JWT 等非富文本结构化视图
    /else if \(this\.formatState\.rows\.length > 0\)/.test(valuePane) &&
    /private rowKindColor\(kind: string\): Resource/.test(valuePane) &&
    valuePane.includes("kind === 'object'") && valuePane.includes("return $r('app.color.code_brace')") &&
    valuePane.includes("kind === 'number'") && valuePane.includes("return $r('app.color.code_number')") &&
    // 换键清空整键树折叠路径，刷新不重置
    /@Prop @Watch\('onKeyChange'\) keyName/.test(valuePane) &&
    /onKeyChange\(\): void \{\s*\n\s*this\.formatFolded = \[\];/.test(valuePane));
  ok('候选栏文本优先但判定仍是 JSON',
    probe.includes('export function displayOrder(candidates: Candidate[]): Candidate[]') &&
    /displayOrder\(state\.candidates\)/.test(formatter) &&
    valuePane.includes('this.formatState.viewCandidates.length > 0') &&
    valuePane.includes('? this.formatState.viewCandidates : this.formatState.candidates') &&
    formatTypes.includes('viewCandidates: Candidate[] = [];'));
  ok('YAML 标量按值类型分色',
    richText.includes('export function yamlScalarRole(') &&
    richText.includes('const lower: string = v.toLowerCase();') &&
    richText.includes('/^-?(?:\\d+\\.?\\d*|\\.\\d+)(?:[eE][+-]?\\d+)?$/') &&
    richText.includes('function pushYamlValueParts(') &&
    richText.includes('parts.push(seg(body, yamlScalarRole(body)))') &&
    richText.includes('function pushYamlPair(') &&
    richText.includes('parts.push(seg(line, R_COMMENT))') &&
    richText.includes('parts.push(seg(line, R_PUNCT))') &&
    colorLight.includes('"code_number"') && colorDark.includes('"code_bool"'));
  ok('单元格查看改矢量眼睛，与行内编辑删除同尺寸同列',
    !/^\s*Text\('查看'\)/m.test(valuePane) &&
    /SymbolGlyph\(\$r\('sys\.symbol\.eye'\)\)[\s\S]{0,260}\.fontSize\((?:scaledFont\()?11/.test(valuePane) &&
    valuePane.includes(".accessibilityText('查看')") &&
    /SymbolGlyph\(\$r\('sys\.symbol\.pencil_line'\)\)[\s\S]{0,260}\.fontSize\((?:scaledFont\()?11/.test(valuePane) &&
    /SymbolGlyph\(\$r\('sys\.symbol\.trash'\)\)[\s\S]{0,260}\.fontSize\((?:scaledFont\()?11/.test(valuePane));
  ok('zset 只有成员列有查看入口，分值列不摆眼睛',
    !valuePane.includes('if (index > 0 && cell.length > 0)') &&
    /if \(canInspectCell\(this\.valueView\.type, index, cell\)\)/.test(valuePane) &&
    valuePane.includes('canInspectCell') && !valuePane.includes('isScoreEdit') &&
    /if \(type === T_ZSET\) \{\s*return columnIndex === 1;/.test(
      await readFile(join(ROOT, 'entry/src/main/ets/data/ValueActions.ets'), 'utf8')));
  ok('行内操作按类型与行状态收口',
    valuePane.includes('canEditRow(this.valueView.type, row)') &&
    valuePane.includes('canRemoveRow(this.valueView.type, row)') &&
    valuePane.includes('rowRemoveValue(this.valueView.type, row)') &&
    valuePane.includes('private hasRowOps()') &&
    valuePane.includes('if (this.hasRowOps())') &&
    valuePane.includes('if (!this.readOnly && canAdd(this.valueView.type))'));
  ok('zset 分值写入不再把行 id 当分值',
    /op\.score = this\.editValue;/.test(index) &&
    index.includes("req.hint = '分值：ZADD 使用字符串原样提交") &&
    index.includes('req.structured = !req.remove && type !== T_ZSET'));
  ok('值查看八视图与第三方 YAML 已接入',
    valueOverlay.includes("'复制文本'") &&
    valueOverlay.includes("this.copyLink('ov-copy-raw'") &&
    !valueOverlay.includes("Text('复制原值')") &&
    yamlBridge.includes("import { parse, stringify } from 'yaml'") &&
    cellFormat.includes('CELL_VIEWS: string[]') &&
    cellFormat.includes('F_UNICODE') && cellFormat.includes('F_ASCII') &&
    cellFormat.includes('F_YAML') && cellFormat.includes('jsonRichLines') &&
    cellFormat.includes('asciiRichLines') && cellFormat.includes('unicodeRichLines') &&
    cellFormat.includes('binaryRichLines') && cellFormat.includes('yamlRichLines'));
  ok('编码走官方 buffer/util 适配层而非手搓算法',
    codec.includes("import buffer from '@ohos.buffer'") &&
    codec.includes("import { util } from '@kit.ArkTS'") &&
    codec.includes("toString('hex')") && codec.includes("toString('ascii')") &&
    codec.includes('Base64Helper') && codec.includes('TextDecoder') &&
    cellFormat.includes('codecUtf8') && cellFormat.includes('codecBase64') &&
    hex.includes("import { codecHex } from './Codec'") &&
    richText.includes('codecAscii') && richText.includes('codecUtf8') &&
    richText.includes('codePointAt') &&
    // ASCII 视图不再把 hex 码和字符交替混排（旧实现的特征）
    !richText.includes("seg(hexByte(value) + ' ', R_PUNCT)"));
  ok('Hex 只留十六进制无 ASCII 列、YAML 缩进与键同段',
    !hex.includes('asciiPart') && !hex.includes('|' + "'" + ' + asciiPart') &&
    hex.includes('hexPart.trimEnd()') &&
    richText.includes('indent + trimmed.substring(0, colon + 1)') &&
    richText.includes('indent + ' + "'" + '-' + "'") &&
    !richText.includes("seg(' |' + ascii + '|', R_STRING)"));
  ok('Hex/ASCII 不重复偏移列，十六进制字母统一大写',
    !hex.includes('offsetText') && !richText.includes('offsetText') &&
    !richText.includes('R_COMMENT), seg(' + "'" + '  ' + "'" + ', R_PUNCT)') &&
    codec.includes("toString('hex').toUpperCase()"));
  ok('代码块与语义色走主题 token 无硬编码 Dark+ 色',
    valuePane.includes("$r('app.color.bg_code')") &&
    valuePane.includes("$r('app.color.code_key')") &&
    valuePane.includes("$r('app.color.code_string')") &&
    valuePane.includes('private segmentColor(role: string): Resource') &&
    !valuePane.includes('#1E1E28') && !valuePane.includes('#C792EA') &&
    !valuePane.includes('#F78C6C') &&
    colorLight.includes('"name": "code_key"') &&
    colorDark.includes('"name": "code_key"') &&
    colorLight.includes('"name": "code_string"') &&
    colorDark.includes('"name": "code_string"'));
  ok('值页内容贴顶与搜索提示字号收敛',
    valuePane.includes(".constraintSize({ minHeight: '100%' })") &&
    valuePane.includes(".placeholderFont({ size: 10, weight: FontWeight.Normal })") &&
    valuePane.includes(".placeholderColor($r('app.color.text_tertiary'))") &&
    valuePane.includes('搜索字段名（* ? 通配）'));
  ok('编辑入口经 ValueWriter 下发且只读时禁用',
    /new ValueWriter\(/.test(index) &&
    /writer\.apply\(handler, op\)/.test(index) &&
    valuePane.includes('if (!this.readOnly && canAdd(this.valueView.type))') &&
    valuePane.includes('if (!this.readOnly &&') &&
    /onOpenWholeEdit: \(raw: string\)/.test(index));
  ok('自动刷新倒计时 + 设置同源 + 编辑中/不可见暂停',
    /private applyRefreshInterval\(raw: string\): void/.test(index) &&
    /SettingsStore\.subscribe/.test(index) &&
    /this\.refreshLeft -= 1/.test(index) &&
    /refreshPausedNow\(\): boolean/.test(index) &&
    /setInterval\(\(\) => \{/.test(index) &&
    /onPageShow\(\): void/.test(index) && /onPageHide\(\): void/.test(index) &&
    index.includes('onSetRefresh: (seconds: number)') &&
    /KEY_REFRESH_INTERVAL/.test(index));
  ok('值页刷新下拉支持自定义频率与倒计时',
    refreshInterval.includes('REFRESH_PRESETS') &&
    refreshInterval.includes('parseRefreshSeconds') &&
    refreshInterval.includes('countdownText') &&
    valuePane.includes('this.refreshMenuPanel()') &&
    valuePane.includes('自动刷新（倒计时') &&
    valuePane.includes('自定义…') &&
    valuePane.includes('this.commitCustomRefresh()') &&
    valuePane.includes('this.chooseRefresh(seconds)') &&
    valuePane.includes('this.refreshButtonText()'));
  ok('设置页全局刷新即时生效且与值页同源',
    settingsPane.includes('自动刷新频率（即时生效 · 与值页下拉同源）') &&
    settingsPane.includes('this.pickRefresh(v)') &&
    settingsPane.includes('this.commitCustomRefresh()') &&
    !settingsPane.includes('默认刷新频率（下次连接生效）') &&
    !settingsPane.includes("['0', '1', '3', '5', '10', '30']"));
  ok('复制写入剪贴板后明确 toast 成功或失败',
    /import \{ toastDone, toastFail \} from '\.\/ActionToast'/.test(valuePane) &&
    valuePane.includes(" pasteboard.getSystemPasteboard().setDataSync(") &&
    /toastDone\(label \+ '已复制'\)/.test(valuePane) &&
    /toastFail\(label \+ '复制失败：' \+ reason\)/.test(valuePane) &&
    valuePane.includes("this.copyText(text, '值')"));
  ok('复制入口按下时有高光阴影与缩放反馈',
    valuePane.includes("@State private copyPressed: string = ''") &&
    /private copyShadow\(id: string\): ShadowOptions/.test(valuePane) &&
    /copyPressed === id\s*\n\s*\? \{ radius: 8/.test(valuePane) &&
    /\.backgroundColor\(this\.copyPressed === id\s*\n\s*\? \$r\('app\.color\.accent_soft'\)/.test(valuePane) &&
    /\.onTouch\(\(event: TouchEvent\) => \{/.test(valuePane) &&
    valuePane.includes('.scale({ x: this.copyPressed === id ? 0.92 : 1') &&
    valuePane.includes('private copyPressTimer: number = -1') &&
    valuePane.includes('}, 700);') &&
    valuePane.includes('aboutToDisappear(): void'));
  ok('值页操作尽量用系统矢量图标',
    valuePane.includes("sys.symbol.arrow_clockwise") &&
    valuePane.includes("sys.symbol.chevron_down") &&
    valuePane.includes("sys.symbol.doc_text_on_doc_text") &&
    valuePane.includes("sys.symbol.pencil_line") &&
    valuePane.includes("sys.symbol.trash") &&
    valuePane.includes("sys.symbol.checkmark") &&
    valuePane.includes(".accessibilityText('刷新')") &&
    valuePane.includes(".accessibilityText('新增 ' + addLabel(this.valueView.type))"));
  ok('自动刷新到点时左侧图标转一圈表示正在取数',
    index.includes('this.refreshPulse = this.refreshPulse + 1') &&
    /refreshPulse: this\.refreshPulse/.test(index) &&
    valuePane.includes("@Prop @Watch('onRefreshPulse') refreshPulse: number = 0") &&
    valuePane.includes('this.refreshSpinAngle = this.refreshSpinAngle + 360') &&
    /SymbolGlyph\(\$r\('sys\.symbol\.arrow_clockwise'\)\)[\s\S]{0,320}\.rotate\(\{ angle: this\.refreshSpinAngle, centerX: '50%', centerY: '50%' \}\)/.test(valuePane) &&
    /\.width\(REFRESH_SPIN_SLOT\)[\s\S]{0,120}\.height\(REFRESH_SPIN_SLOT\)/.test(valuePane) &&
    valuePane.includes('const REFRESH_SPIN_SLOT: number = 12') &&
    valuePane.includes('.animation({ duration: 560, curve: Curve.EaseInOut })'));
  ok('显示偏好被值视图消费',
    index.includes('@State activeMonoSize: number = 11.5;') &&
    /monoSize: this\.activeMonoSize/.test(index) &&
    /binaryDisplay: this\.binaryDisplayPref/.test(index) &&
    /timeMode: this\.timeDisplayPref/.test(index) &&
    // @Builder 只能追踪直接读取的 @State：方法调用读镜像不会被登记为依赖。
    !/monoSize: this\.monoSize\(\)/.test(index) &&
    !/timeMode: this\.timeMode\(\)/.test(index) &&
    timeDisplay.includes('export function formatTtl') &&
    valuePane.includes('printableDump'));

  // 全局字号倍率：小/中/大作用于所有视图，而不只是值页正文。
  const fontScaleSrc = await readFile(join(ROOT, 'entry/src/main/ets/format/FontScale.ets'), 'utf8');
  const viewDir = join(ROOT, 'entry/src/main/ets/view');
  const viewFiles = (await readdir(viewDir)).filter((f) => f.endsWith('.ets'));
  let fontSizeFiles = 0;
  let wiredFiles = 0;
  for (const f of viewFiles) {
    const src = await readFile(join(viewDir, f), 'utf8');
    if (!/\.fontSize\(/.test(src)) continue;
    fontSizeFiles += 1;
    if (src.includes('FONT_SCALE_KEY') && src.includes('@StorageLink(FONT_SCALE_KEY)')) {
      wiredFiles += 1;
    }
  }
  ok('全局字号倍率工具定义三档与缩放函数',
    fontScaleSrc.includes("export const FONT_SCALE_KEY: string = 'app.fontScale'") &&
    /export function fontScaleFor\(pref: string\): number/.test(fontScaleSrc) &&
    /export function scaledFont\(base: number, scale: number\): number/.test(fontScaleSrc) &&
    /FONT_SCALE_SMALL: number = 0\.86/.test(fontScaleSrc) &&
    /FONT_SCALE_LARGE: number = 1\.16/.test(fontScaleSrc));
  ok('设置变更把字号倍率写进 AppStorage',
    /import \{[^}]*\bFONT_SCALE_KEY\b[^}]*\bfontScaleFor\b[^}]*\} from '\.\.\/format\/FontScale'/.test(index) &&
    /AppStorage\.setOrCreate<number>\(FONT_SCALE_KEY,\s*fontScaleFor\(SettingsStore\.resolve\(KEY_MONO_FONT\)\)\)/.test(index) &&
    /KEY_MONO_FONT\) \{[\s\S]{0,200}AppStorage\.setOrCreate<number>\(FONT_SCALE_KEY, fontScaleFor\(value\)\)/.test(index));
  ok('所有含字号的视图都订阅全局倍率',
    fontSizeFiles >= 9 && wiredFiles === fontSizeFiles,
    `${wiredFiles}/${fontSizeFiles} 个视图接入 @StorageLink`);

  ok('键删除二次确认，取消不调用 DEL',
    /private confirmDeleteKey\(key: string\): void/.test(index) &&
    /needsConfirm\(\['DEL', key\]/.test(index) &&
    /已取消：删除键命令未发送/.test(index) &&
    /secondaryButton[\s\S]{0,220}this\.deleteKey\(key\)/.test(index));
  ok('切换连接清空键列表与选中状态',
    /if \(switching\) \{[\s\S]{0,220}this\.selectedKey = ''[\s\S]{0,220}this\.resetKeys\(\)/.test(index) &&
    /private resetKeys\(\): void[\s\S]{0,300}this\.source\.model\.reset\(\)/.test(index));
  ok('截断提示在正文之前且按行类型才计项数',
    // 460 KB 的字符串只显示前 64 KB，提示跟在正文后面等于没提示
    /this\.valueView\.note\.length > 0 &&\s*\(this\.valueView\.rows\.length > 0 \|\| this\.valueView\.text\.length > 0\)/.test(valuePane) &&
    (() => {
      const start = valuePane.search(/@Builder\s+valueContent\(\)/);
      const end = valuePane.search(/@Builder\s+refreshMenuPanel\(\)/);
      const body = valuePane.slice(start, end);
      return body.indexOf('this.valueView.note') < body.indexOf('this.valueTable()');
    })() &&
    // 格式化视图同样把提示条提到正文之前（只看 formatContent 区块，编辑弹窗的 getter 不算正文）
    (() => {
      const s = valuePane.search(/@Builder\s+formatContent\(\)/);
      const e = valuePane.search(/@Builder\s+refreshMenuPanel\(\)/);
      const block = valuePane.slice(s, e);
      return block.indexOf('this.formatState.note') < block.indexOf('this.formatState.text');
    })() &&
    // string/json 的 total 是字节数，写「共 N 项」是错的单位
    /this\.valueView\.total >= 0 && this\.valueView\.rows\.length > 0/.test(valuePane));
  ok('string 值用统一的截断文案',
    /import \{ truncationHint \} from '\.\.\/\.\.\/format\/Limits'/.test(
      await readFile(join(ROOT, 'entry/src/main/ets/data/handlers/StringHandler.ets'), 'utf8')) &&
    /view\.note = truncationHint\(page\.limit, total\)/.test(
      await readFile(join(ROOT, 'entry/src/main/ets/data/handlers/StringHandler.ets'), 'utf8')));
  ok('连接阶段先于布尔判断（重连中 / 已断开不报成已连接）',
    // connected 只表示「握手成功过」，断线重连期间它仍是 true，
    // 只看它会把已经连不上的连接报成「已连接」
    /@State connPhase: string = CONN_IDLE/.test(index) &&
    /this\.connPhase = state;/.test(index) &&
    /if \(this\.connPhase === CONN_RECONNECTING\) \{\s*return '重连中'/.test(index) &&
    /if \(this\.connPhase === CONN_CLOSED\) \{\s*return '已断开'/.test(index) &&
    index.indexOf("this.connPhase === CONN_RECONNECTING") < index.indexOf('if (this.connected) {\n      return \'已连接\';') &&
    /statusOk: this\.connected && this\.connPhase === CONN_CONNECTED/.test(index));
  ok('重连成功把 connected 抬回来并补扫键',
    /state === CONN_CONNECTED\)[\s\S]{0,360}this\.connected = true;/.test(index) &&
    /state === CONN_CONNECTED\)[\s\S]{0,520}this\.keysError\.length > 0[\s\S]{0,120}this\.scanKeys\(true\)/.test(index));
  ok('切连接时旧行从已连接复位，顶栏与列表不再两处打架',
    // 关旧会话只 close() 不够：那行还挂着 CS_OK，点回去会被 entry.isOk()
    // 骗到直接进键列表，却没有会话能发命令；顶栏显示真实失败，列表显示假成功。
    /const stale: ConnEntry \| null = this\.entryOf\(this\.sessionId\);[\s\S]{0,260}stale\.status = CS_IDLE;/.test(index) &&
    /CS_IDLE/.test(await readFile(join(ROOT, 'entry/src/main/ets/shell/ConnEntry.ets'), 'utf8')) &&
    /this\.sessionId = '';/.test(index) &&
    /entry\.isOk\(\) && this\.sessionId === id && this\.session !== null && this\.connected/.test(index) &&
    /this\.connected = false;[\s\S]{0,120}this\.connPhase = CONN_IDLE;[\s\S]{0,120}this\.connStatus = '连接中…';/.test(index));
  ok('重连中同步连接行状态并标警告色',
    /const live: ConnEntry \| null = this\.entryOf\(this\.activeId\);[\s\S]{0,240}live\.status = CS_RECONNECTING/.test(index) &&
    /CS_RECONNECTING/.test(await readFile(join(ROOT, 'entry/src/main/ets/shell/ConnEntry.ets'), 'utf8')) &&
    /isReconnecting\(\): boolean/.test(await readFile(join(ROOT, 'entry/src/main/ets/shell/ConnEntry.ets'), 'utf8')) &&
    /entry\.isReconnecting\(\) \? \$r\('app\.color\.warning'\)/.test(
      await readFile(join(ROOT, 'entry/src/main/ets/view/ConnPane.ets'), 'utf8')));
  ok('扫描失败不伪装成空库',
    // 扫描失败时列表也是零行：与「这个实例还没有键」共用文案会让用户去服务端白查
    /@State keysError: string = ''/.test(index) &&
    /this\.keysError = text\.length > 0 \? text : '扫描失败：未知原因'/.test(index) &&
    /if \(session === null \|\| !this\.connected\) \{[\s\S]{0,220}this\.keysError =/.test(index) &&
    /this\.keysError = '';/.test(index) &&
    /@Prop error: string = ''/.test(
      await readFile(join(ROOT, 'entry/src/main/ets/view/KeyPane.ets'), 'utf8')) &&
    /this\.error\.length > 0 && !this\.loading/.test(
      await readFile(join(ROOT, 'entry/src/main/ets/view/KeyPane.ets'), 'utf8')) &&
    /title: '键列表没加载出来'/.test(
      await readFile(join(ROOT, 'entry/src/main/ets/view/KeyPane.ets'), 'utf8')) &&
    // 连接断了时「重试」应该重连，而不是对死连接再发一次 SCAN
    /if \(!this\.connected && this\.activeId\.length > 0\) \{\s*this\.retryConnection\(this\.activeId\)/.test(index));
  ok('会话先挂到外壳再注册状态监听',
    // 注册早于赋值时，握手期间的 connecting/connected 会被「不是当前会话」挡掉，
    // 界面永远停在 idle，断线重连也完全跟不上
    index.indexOf('this.session = session;') > 0 &&
    index.indexOf('this.session = session;') < index.indexOf('session.onState('));
  ok('集群与哨兵会话转发底层连接状态',
    // 入口/哨兵连接承载 PING、SCAN 这类命令：它断了而会话还报「已连接」，
    // 界面上每个操作都失败却看不出原因
    /constructor\(\) \{[\s\S]{0,400}this\.seedConn\.onState/.test(
      await readFile(join(ROOT, 'entry/src/main/ets/service/connection/ClusterSession.ets'), 'utf8')) &&
    /state === CONN_RECONNECTING \|\|[\s\S]{0,120}this\.setState\(state, '集群入口 ' \+ detail\)/.test(
      await readFile(join(ROOT, 'entry/src/main/ets/service/connection/ClusterSession.ets'), 'utf8')) &&
    /constructor\(\) \{[\s\S]{0,400}this\.sentinelConn\.onState/.test(
      await readFile(join(ROOT, 'entry/src/main/ets/service/connection/SentinelSession.ets'), 'utf8')) &&
    /this\.setState\(state, '哨兵 ' \+ detail\)/.test(
      await readFile(join(ROOT, 'entry/src/main/ets/service/connection/SentinelSession.ets'), 'utf8')));
  ok('扫描中途收到的新请求排队补跑',
    // 重连恢复恰好落在上一批扫描里：静默丢掉这次请求，列表就停在旧数据上，
    // 而界面没有任何「还没重新扫」的痕迹
    /private pendingRescan: boolean = false;/.test(index) &&
    /if \(this\.scanning\(\)\) \{[\s\S]{0,160}this\.pendingRescan = true;/.test(index) &&
    /if \(this\.pendingRescan\) \{\s*this\.pendingRescan = false;\s*this\.scanKeys\(true\)/.test(index) &&
    /this\.pendingRescan = false;/.test(index));
  ok('扫描「忙」按批次代数判定，作废批次不会卡住标志',
    // 布尔 + seq 判断两头堵：无条件复位会清掉新批次，按 seq 复位则旧批次永不
    // 复位——标志卡住后每次刷新都只是排队，列表永远停在旧数据上
    /private scanBusySeq: number = -1;/.test(index) &&
    /private scanning\(\): boolean \{\s*return this\.scanBusy && this\.scanBusySeq === this\.scanSeq;/.test(index) &&
    /this\.scanBusySeq = seq;/.test(index) &&
    /if \(this\.scanBusySeq === seq\) \{\s*this\.scanBusy = false;\s*this\.scanBusySeq = -1;/.test(index) &&
    /this\.scanBusy = false;\s*this\.scanBusySeq = -1;/.test(index));
  done();
}

// ---------------------------------------------------------------- 服务端信息与控制台
{
  const done = group('服务端信息与控制台');
  const index = await readFile(join(ROOT, 'entry/src/main/ets/pages/Index.ets'), 'utf8');
  const serverPane = await readFile(join(ROOT, 'entry/src/main/ets/view/ServerPane.ets'), 'utf8');
  const serverInfo = await readFile(join(ROOT, 'entry/src/main/ets/data/ServerInfo.ets'), 'utf8');
  const trend = await readFile(join(ROOT, 'entry/src/main/ets/data/ServerTrend.ets'), 'utf8');
  const consolePane = await readFile(join(ROOT, 'entry/src/main/ets/view/ConsolePane.ets'), 'utf8');
  const consoleLine = await readFile(join(ROOT, 'entry/src/main/ets/shell/ConsoleLine.ets'), 'utf8');
  const consoleCommand = await readFile(join(ROOT, 'entry/src/main/ets/shell/ConsoleCommand.ets'), 'utf8');

  ok('INFO 按语义分组而不是原文堆叠',
    serverInfo.includes('export function parseInfo(text: string): ServerSnapshot') &&
    serverInfo.includes('new InfoGroup(current)') &&
    serverInfo.includes("line.charAt(0) === '#'") &&
    serverInfo.includes('KeyspaceStat') &&
    serverPane.includes('this.trendChart()') &&
    !index.includes('INFO、内存与慢查询将随服务器能力接入后展示'));
  ok('身份/内存命中率/Keyspace/复制持久化都已呈现',
    serverPane.includes("['版本', this.snapshot.version") &&
    serverPane.includes("['命中率', this.hitRateText()") &&
    serverPane.includes("Text('Keyspace')") &&
    serverPane.includes("Text('复制与持久化')") &&
    serverPane.includes('allKeyspaces(this.snapshot.keyspaces)'));
  ok('2 秒趋势采样且切走/隐藏即停止',
    /private startServerTrend\(\): void/.test(index) &&
    /setInterval\(\(\) => \{/.test(index) && /\}, 2000\)/.test(index) &&
    /if \(this\.connTab === 'server' && this\.pageVisible\)/.test(index) &&
    /private stopServerTrend\(\): void/.test(index) &&
    /onPageHide\(\): void \{[\s\S]{0,120}this\.stopServerTrend\(\)/.test(index) &&
    trend.includes('this.samples.shift()'));
  ok('INFO 被禁用时降级展示 DBSIZE',
    /infoBlockReason\(\(err as Error\)\.message\)/.test(index) &&
    /session\.execute\(\['DBSIZE'\], 3000\)/.test(index) &&
    serverInfo.includes('rename-command') &&
    serverPane.includes('this.dbSize >= 0'));
  ok('Cluster 节点视图可展示槽位与主从',
    serverInfo.includes('export function parseClusterNodes(text: string)') &&
    /(session\.execute|this\.serverCommand)\(\['CLUSTER', 'NODES'\], 5000/.test(index) &&
    serverPane.includes('this.clusterRows()') &&
    serverPane.includes('槽位 '));
  // 第 4 组：概览页文案/全库/高亮/限宽
  ok('概览文案统一（面包屑、子页签、说明）',
    /return '概览';/.test(index) &&
    /connSubTab\('概览', 'server'\)/.test(index) &&
    // 页头不再重复「概览」二字，改显示版本+角色；子页签才是位置指示
    /'Redis ' \+ this\.snapshot\.version/.test(serverPane) &&
    !serverPane.includes("Text('概览')") &&
    /先连上一个实例再查看概览信息/.test(index) &&
    !/connSubTab\('服务器'/.test(index) &&
    !/return '服务器';/.test(index));
  ok('概览指标卡两列网格，无 3+1 残缺',
    /function metricGrid\(cards: string\[\]\[\], scale: number\)/.test(serverPane) &&
    /\.columnsTemplate\('1fr 1fr'\)/.test(serverPane) &&
    (serverPane.match(/metricGrid\(\[/g) || []).length === 2 &&
    !serverPane.includes('Flex({ wrap: FlexWrap.Wrap })'));
  ok('趋势图有图例、参考线与基线',
    serverPane.includes('Rect().width(8).height(8)') &&
    serverPane.includes("ForEach([0, 1, 2]") &&
    /\.backgroundColor\(\$r\('app\.color\.border_default'\)\)/.test(serverPane) &&
    serverPane.includes("Text('OPS')"));
  ok('Keyspace 展示全部逻辑库（含空库）',
    serverInfo.includes('export function allKeyspaces(stats: KeyspaceStat[])') &&
    serverInfo.includes('export function dbNumber(db: string)') &&
    /allKeyspaces\(this\.snapshot\.keyspaces\)/.test(serverPane) &&
    !serverPane.includes('emptyKeyspaceCount'));
  ok('当前库行高亮',
    /@Prop activeDb: number = 0/.test(serverPane) &&
    /serverActiveDb/.test(index) &&
    /getRouter\(\)\.currentDb\(\)/.test(index) &&
    /dbNumber\(stat\.db\) === this\.activeDb/.test(serverPane) &&
    /' · 当前'/.test(serverPane) &&
    /\$r\('app\.color\.accent_soft'\)/.test(serverPane));
  ok('概览内容居中限宽 720vp',
    /\.constraintSize\(\{ maxWidth: 720 \}\)/.test(serverPane) &&
    /\.alignItems\(HorizontalAlign\.Center\)/.test(serverPane));
  ok('控制台结构化渲染与一键复制',
    consoleLine.includes('export function replyLines') &&
    consoleLine.includes("'(nil)'") && consoleLine.includes("'空列表'") &&
    consolePane.includes("Text('复制全部')") &&
    consolePane.includes('this.lineColor(line)') &&
    /this\.pushConsole\(\[textLine\(this\.consoleDbTag\(\) \+ text, 'cmd'\)\]\.concat\(replyLines\(reply\)\)\)/.test(index) &&
    index.includes('consoleDbTag() + text, \'cmd\'') &&
    index.includes('this.recordShortcut(text)'));
  ok('历史翻页与命令/键名补全',
    consolePane.includes('private handleHistory(up: boolean)') &&
    consolePane.includes('event.keyCode === KEY_UP') &&
    consolePane.includes('event.keyCode === KEY_DOWN') &&
    consoleCommand.includes('export function completeInput') &&
    /private completeConsole\(text: string\): string\[\]/.test(index));
  ok('输出 2000 行上限与截断提示',
    /MAX_CONSOLE_LINES: number = 2000/.test(index) &&
    /private pushConsole\(lines: ConsoleLine\[\]\): void/.test(index) &&
    /all\.length > MAX_CONSOLE_LINES/.test(index) &&
    /已截断 /.test(index));
  ok('危险命令三档策略仍走统一确认出口',
    /needsConfirm\(split\.args, SettingsStore\.resolve\(KEY_DANGER_CONFIRM\)/.test(index) &&
    /已取消：命令未发送/.test(index));
  ok('只读连接在确认框之前就拦下写命令',
    /if \(this\.currentReadOnly && isWriteCommand\(split\.args\)\)/.test(index) &&
    /已拦截：当前连接处于只读模式，写命令未发送/.test(index) &&
    /readOnly: this\.currentReadOnly/.test(index));
  ok('键盘避让只有一份补偿（系统自动避让关掉）',
    // 系统 RESIZE + 应用 kbPad 会把键盘高度扣两遍：内容被压成一条缝，终端
    // 输入框浮在半空。关掉自动避让后 kbPad 是唯一来源。
    /setKeyboardAvoidMode\(KeyboardAvoidMode\.NONE\)/.test(index) &&
    /\.padding\(\{ top: this\.avoidTop, bottom: this\.kbPad \}\)/.test(index) &&
    // dock 在系统不再自动缩放之后要自己抬到键盘之上（键盘期间它已被收走，
    // 这一项保证收起动画那一帧不出现「胶囊从键盘后面滑出」的错位）
    /padding\(\{ bottom: this\.avoidBottom \+ this\.kbPad \}\)/.test(index));
  ok('键盘弹起即收走 dock，收起按原状态还原',
    /win\.on\('keyboardHeightChange'[\s\S]{0,120}this\.applyKeyboardHeight\(/.test(index) &&
    /private applyKeyboardHeight\(kb: number\): void[\s\S]{0,360}this\.dockBeforeKeyboard = this\.dockHidden;[\s\S]{0,120}this\.setDockHidden\(true\)/.test(index) &&
    /else if \(!isUp && wasUp\) \{\s*this\.setDockHidden\(this\.dockBeforeKeyboard\)/.test(index) &&
    // 键盘期间下滑不能把 dock 唤回来：它正好落在输入条上
    /if \(this\.kbPad > 0 && !up\) \{\s*return;/.test(index));
  ok('终端输入条在 dock 之上、键盘弹起时让位归零',
    /if \(this\.kbPad > 0\) \{\s*return 0;/.test(index) &&
    /return this\.dockHidden \? this\.avoidBottom : DOCK_INSET \+ this\.avoidBottom/.test(index) &&
    /bottomInset: this\.consoleInset\(\)/.test(index) &&
    /bottom: 8 \+ this\.bottomInset/.test(consolePane));
  ok('进终端不抢焦点（否则键盘一进来就吃掉半屏）',
    !/aboutToAppear\(\): void \{\s*this\.requestFocus\(\)/.test(consolePane) &&
    !/\.onAppear\(\(\) => this\.requestFocus\(\)\)/.test(consolePane) &&
    !/consoleToken/.test(index) &&
    /this\.applySuggestion\(item\)/.test(consolePane));

  const diag = await readFile(join(ROOT, 'entry/src/main/ets/format/Diagnostics.ets'), 'utf8');
  const transfer = await readFile(join(ROOT, 'entry/src/main/ets/storage/ProfileTransfer.ets'), 'utf8');
  const settingsSrc = await readFile(join(ROOT, 'entry/src/main/ets/view/SettingsPane.ets'), 'utf8');
  const profileSrc = await readFile(join(ROOT, 'entry/src/main/ets/storage/ConnectionProfile.ets'), 'utf8');
  const connSrc = await readFile(join(ROOT, 'entry/src/main/ets/view/ConnPane.ets'), 'utf8');

  ok('诊断信息含主机打码与日志尾部 200 行',
    diag.includes('export function maskHost') &&
    diag.includes("parts[0] + '.' + parts[1] + '.*.*'") &&
    /DIAG_LOG_TAIL: number = 200/.test(diag) &&
    /tail\.omitted = size - limit/.test(diag) &&
    diag.includes('redactLine(tail.lines[i])'));
  ok('诊断复制入口在关于页且走统一拼装',
    settingsSrc.includes('private copyDiagnostics(): void') &&
    settingsSrc.includes('buildDiagnostics(input, Date.now())') &&
    settingsSrc.includes("Button('复制诊断信息')") &&
    settingsSrc.includes("pasteboard.createData(pasteboard.MIMETYPE_TEXT_PLAIN, text)") &&
    settingsSrc.includes('deviceInfo.productModel'));
  ok('导出不含凭据且带格式版本',
    transfer.includes("EXPORT_SCHEMA: string = 'reddy.profiles'") &&
    /EXPORT_VERSION: number = 1/.test(transfer) &&
    /dto\.hasCredential = item\.hasCredential\(\) \|\| item\.credentialPending/.test(transfer) &&
    !/dto\.(password|credentialRef)/.test(transfer));
  ok('导入拒绝高版本并标记待补全',
    /version > EXPORT_VERSION/.test(transfer) &&
    /profile\.credentialPending = dto\.hasCredential === true/.test(transfer) &&
    /profile\.credentialRef = ''/.test(transfer) &&
    transfer.includes('升级应用'));
  ok('设置页提供导入导出与清除凭据入口',
    settingsSrc.includes("this.sectionTitle('配置与凭据')") &&
    /Button\('导出配置'\)/.test(settingsSrc) &&
    /Button\(this\.importOpen \? '收起导入' : '粘贴导入'\)/.test(settingsSrc) &&
    /清除全部凭据（连接保留，密码从密钥库删除）/.test(settingsSrc) &&
    settingsSrc.includes('this.onExportConfig()') &&
    settingsSrc.includes('this.onImportConfig(this.importText)') &&
    settingsSrc.includes('this.onClearCredentials()'));
  ok('导出写文件并复制剪贴板',
    /fs\.openSync\(path, fs\.OpenMode\.CREATE \| fs\.OpenMode\.WRITE_ONLY \| fs\.OpenMode\.TRUNC\)/.test(index) &&
    /exportProfiles\(profiles, this\.folders, this\.nodes,/.test(index) &&
    /pasteboard\.createData\(pasteboard\.MIMETYPE_TEXT_PLAIN, text\)/.test(index));
  ok('导入按 id 去重并重建树',
    /private async importConfig\(text: string\): Promise<void>/.test(index) &&
    /const result: ImportResult = importProfiles\(text\)/.test(index) &&
    /if \(existingIds\.indexOf\(incoming\.id\) >= 0\)/.test(index) &&
    /if \(node\.parentId\.length > 0 && folderIds\.indexOf\(node\.parentId\) < 0\)/.test(index) &&
    /await ProfileStore\.saveAll\(context, profiles, this\.expandedFolders, folders, nodes\)/.test(index));
  ok('清除凭据二次确认并保留连接',
    /title: '清除全部凭据'/.test(index) &&
    /await removePassword\(profile\.id\)/.test(index) &&
    /profile\.credentialPending = true/.test(index));
  ok('待补全凭据在连接前被拦下',
    /readyToConnect\(\): boolean/.test(profileSrc) &&
    /if \(!profile\.readyToConnect\(\)\)/.test(index) &&
    /待补全凭据：请在编辑中重新填写密码后保存/.test(index) &&
    /Text\('待补全'\)/.test(connSrc));
  ok('待补全标记可持久化且保存密码后解除',
    /credentialPending\?: boolean/.test(profileSrc) &&
    /profile\.credentialPending = dto\.credentialPending === true/.test(profileSrc) &&
    /profile\.credentialPending = false;/.test(await readFile(
      join(ROOT, 'entry/src/main/ets/storage/ProfileStore.ets'), 'utf8')));
  done();
}

{
  const done = group('TLS 与集群路由');
  const index = await readFile(join(ROOT, 'entry/src/main/ets/pages/Index.ets'), 'utf8');
  const connSrc = await readFile(join(ROOT, 'entry/src/main/ets/view/ConnPane.ets'), 'utf8');
  const diagSrc = await readFile(join(ROOT, 'entry/src/main/ets/view/DiagPane.ets'), 'utf8');
  const tlsTransport = await readFile(
    join(ROOT, 'entry/src/main/ets/protocol/transport/TlsTransport.ets'), 'utf8');
  const tlsErrors = await readFile(
    join(ROOT, 'entry/src/main/ets/protocol/transport/TlsErrors.ets'), 'utf8');
  const tcpTransport = await readFile(
    join(ROOT, 'entry/src/main/ets/protocol/transport/TcpTransport.ets'), 'utf8');
  const conn = await readFile(join(ROOT, 'entry/src/main/ets/service/connection/RedisConnection.ets'), 'utf8');
  const clusterRouter = await readFile(
    join(ROOT, 'entry/src/main/ets/service/connection/ClusterRouter.ets'), 'utf8');
  const clusterSession = await readFile(
    join(ROOT, 'entry/src/main/ets/service/connection/ClusterSession.ets'), 'utf8');
  const profileSrc = await readFile(join(ROOT, 'entry/src/main/ets/storage/ConnectionProfile.ets'), 'utf8');

  ok('传输层抽成可替换接口，TCP 与 TLS 同构',
    /export interface Transport \{/.test(tcpTransport) &&
    /export class TcpTransport implements Transport/.test(tcpTransport) &&
    /export class TlsTransport implements Transport/.test(tlsTransport) &&
    conn.includes('private transport: Transport = new TcpTransport()') &&
    /private ensureTransport\(tls: boolean\): void/.test(conn) &&
    /this\.ensureTransport\(options\.tls\)/.test(conn));
  ok('TLS 走系统默认证书校验，不提供忽略证书开关',
    /secureOptions:[\s\S]{0,80}\{\s*\}/.test(tlsTransport) &&
    !/rejectUnauthorized:\s*false/.test(tlsTransport) &&
    !/cipherSuite|insecureSkipVerify/.test(tlsTransport));
  ok('TLS 错误文案独立成文件以便单测',
    /import \{ tlsErrorText \} from '\.\/TlsErrors'/.test(tlsTransport) &&
    !/export function tlsErrorText/.test(tlsTransport) &&
    /export function tlsErrorText/.test(tlsErrors) &&
    tlsErrors.includes('证书校验不通过'));
  ok('连接表单 TLS 用滑动开关且与拓扑分行',
    /@State private tls: boolean = false/.test(connSrc) &&
    /Toggle\(\{ type: ToggleType\.Switch, isOn: this\.tls \}\)/.test(connSrc) &&
    /\.selectedColor\(\$r\('app\.color\.accent'\)\)/.test(connSrc) &&
    /\.onChange\(\(on: boolean\) => \{[\s\S]{0,80}this\.tls = on/.test(connSrc) &&
    !/Text\('明文'\)/.test(connSrc) &&
    !/this\.tls = !this\.tls/.test(connSrc));
  ok('TLS 开关文案说明 rediss 与系统信任链，窄栏不越界',
    connSrc.includes('启用后走 rediss://，按系统信任链校验；自签名证书会被拒绝。') &&
    /Text\('TLS 加密连接'\)/.test(connSrc) &&
    /Text\('TLS 加密连接'\)[\s\S]{0,400}\.layoutWeight\(1\)/.test(connSrc) &&
    /Flex\(\{ wrap: FlexWrap\.Wrap \}\)/.test(connSrc));
  ok('连接表单控件高度统一为 CONTROL_H，无旧 28/30 残留',
    /Text\('单机'\)[\s\S]{0,160}\.height\(CONTROL_H\)/.test(connSrc) &&
    /Text\('Sentinel'\)[\s\S]{0,160}\.height\(CONTROL_H\)/.test(connSrc) &&
    /Text\('Cluster'\)[\s\S]{0,160}\.height\(CONTROL_H\)/.test(connSrc) &&
    !/\.height\(30\)/.test(connSrc.slice(connSrc.indexOf('connForm()'))) &&
    !/\.height\(28\)/.test(connSrc.slice(connSrc.indexOf('connForm()'), connSrc.indexOf('folderForm()'))) &&
    !/\.height\(28\)/.test(connSrc.slice(connSrc.indexOf('folderForm()'))));
  ok('连接表单六个字段全部使用浮动标签组件',
    /import \{ FloatingInput \} from '\.\/FloatingInput'/.test(connSrc) &&
    (connSrc.match(/FloatingInput\(\{/g) || []).length === 6 &&
    /label: '主机'/.test(connSrc) && /label: '端口'/.test(connSrc) &&
    /label: 'master 名称'/.test(connSrc) && /label: '密码（无密码留空）'/.test(connSrc) &&
    /label: '库'/.test(connSrc) && /label: '名称（默认 主机:端口）'/.test(connSrc));
  ok('表单右列数字框同宽 80vp，容纳五位端口且主机/密码框右边缘对齐',
    /label: '端口'[\s\S]{0,120}fieldWidth: 80/.test(connSrc) &&
    /label: '库'[\s\S]{0,120}fieldWidth: 80/.test(connSrc) &&
    !/\.width\(52\)/.test(connSrc) && !/\.width\(62\)/.test(connSrc));
  const floatSrc = await readFile(join(ROOT, 'entry/src/main/ets/view/FloatingInput.ets'), 'utf8');
  ok('主机限 15 字符（IPv4 满长）、端口限 5 位（65535）',
    /label: '主机'[\s\S]{0,120}maxLength: 15/.test(connSrc) &&
    /label: '端口'[\s\S]{0,160}maxLength: 5/.test(connSrc));
  ok('FloatingInput 用 maxLength 属性加 onChange 截断双保险限位',
    /@Prop maxLength: number = 1024/.test(floatSrc) &&
    /\.maxLength\(this\.maxLength\)/.test(floatSrc) &&
    /v\.length > this\.maxLength \? v\.slice\(0, this\.maxLength\) : v/.test(floatSrc));
  ok('表单标题左对齐、TLS 行为字段底色',
    /Text\(this\.editing \? '编辑连接' : '新建连接'\)[\s\S]{0,200}\.width\('100%'\)/.test(connSrc) &&
    /Toggle\(\{ type: ToggleType\.Switch[\s\S]{0,400}\.backgroundColor\(\$r\('app\.color\.bg_code'\)\)/.test(connSrc));
  ok('浮动标签：聚焦或有内容时缩小上移，底色挖断边框，点击穿透',
    /@Link value: string/.test(floatSrc) &&
    /@State private focused: boolean = false/.test(floatSrc) &&
    /this\.focused \|\| this\.value\.length > 0 \? 9 : 11\.5/.test(floatSrc) &&
    /this\.focused \|\| this\.value\.length > 0 \? -5 : 7/.test(floatSrc) &&
    /\.hitTestBehavior\(HitTestMode\.None\)/.test(floatSrc) &&
    /\.clip\(false\)/.test(floatSrc) &&
    /private singleHeight\(\): number/.test(floatSrc) &&
    /\.height\(this\.singleHeight\(\)\)/.test(floatSrc));
  ok('证书配置项暂不引入，避免安全降级开关',
    !/跳过证书验证|rejectUnauthorized|caCert|clientCert|clientKey/.test(connSrc));
  ok('新建重置、编辑回显两条路径均覆盖 TLS 选择',
    /this\.tls = entry\.profile\.tls/.test(connSrc) &&
    /private openCreate\(\): void \{[\s\S]{0,500}this\.tls = false/.test(connSrc));
  ok('TLS 选择被透传到配置持久化',
    /options\.tls = tls/.test(index) &&
    /profile\.tls = tls/.test(index) &&
    /this\.onCreate\([\s\S]{0,320}this\.tls/.test(connSrc) &&
    /this\.onUpdate\([\s\S]{0,320}this\.tls/.test(connSrc) &&
    /password: string, name: string, tls: boolean, caPem: string\) => void/.test(connSrc));
  ok('rediss 方案随 TLS 开关变化',
    /const scheme: string = this\.tls \? 'rediss' : 'redis'/.test(profileSrc));
  ok('集群路由：MOVED 改表重试、ASK 只改道且先发 ASKING',
    /applyMoved\(redirect\.slot, redirect\.host, redirect\.port\)/.test(clusterRouter) &&
    /await askNode\.execute\(\['ASKING'\], timeoutMs\)/.test(clusterRouter) &&
    /for \(let hop: number = 0; hop < 2; hop\+\+\)/.test(clusterRouter));
  ok('节点连接关掉自动重连，拓扑变化靠重解析',
    /target\.autoReconnect = false/.test(clusterSession) &&
    /seedOptions\.autoReconnect = true/.test(clusterSession) &&
    /seedOptions\.db = 0/.test(clusterSession));
  ok('集群槽位信息在自检里可见',
    /routeText\(\): string/.test(clusterSession) &&
    /session instanceof ClusterSession/.test(diagSrc));
  ok('诊断面板能按三种拓扑自建连接',
    /this\.topology === TOPO_CLUSTER \? new ClusterSession\(\)/.test(diagSrc) &&
    /Text\('Cluster'\)/.test(diagSrc) &&
    /import \{ ClusterSession \}/.test(diagSrc));
  ok('连接列表也支持 Cluster 拓扑',
    /Text\('Cluster'\)/.test(connSrc) &&
    /onClick\(\(\) => this\.topology = TOPO_CLUSTER\)/.test(connSrc) &&
    /entry\.profile\.topology === TOPO_CLUSTER \? TOPO_CLUSTER : TOPO_STANDALONE/.test(connSrc));
  done();
}

// ---------------------------------------------------------------- 切库四处同步与失败保持
{
  const done = group('切库四处同步与失败保持');
  const indexSrc = await readFile(join(ROOT, 'entry/src/main/ets/pages/Index.ets'), 'utf8');
  const consoleSrc = await readFile(join(ROOT, 'entry/src/main/ets/view/ConsolePane.ets'), 'utf8');
  const shellSrc = await readFile(join(ROOT, 'entry/src/main/ets/view/ShellParts.ets'), 'utf8');
  const serverSrc = await readFile(join(ROOT, 'entry/src/main/ets/view/ServerPane.ets'), 'utf8');

  ok('提示符读统一事实源而非 profile.db',
    /private consolePrompt\(\): string \{[\s\S]{0,300}aliases\.get\(this\.currentDb\)/.test(indexSrc) &&
    /return 'db' \+ this\.currentDb\.toString\(\)/.test(indexSrc) &&
    !/consolePrompt\(\): string \{[\s\S]{0,300}profile\.db\.toString\(\)/.test(indexSrc));
  ok('syncCurrentDb 同时刷新四处状态',
    /private syncCurrentDb\(force: boolean = false, explicitDb: number = -1\)/.test(indexSrc) &&
    /this\.currentDb = actual/.test(indexSrc) &&
    /this\.serverActiveDb = actual/.test(indexSrc) &&
    /this\.rebuildDbEntries\(\)/.test(indexSrc) &&
    /this\.scanKeys\(true\)/.test(indexSrc) &&
    /this\.loadServerInfo\(false\)/.test(indexSrc));
  ok('普通命令执行后也同步库号（SELECT 命令走同一路径）',
    /await session\.getRouter\(\)\.execute\(args, 8000\)[\s\S]{0,400}this\.syncCurrentDb\(\)/.test(indexSrc));
  ok('终端写命令后重扫键列表（写完的键不再停在旧快照）',
    /const dbBefore: number = this\.currentDb;[\s\S]{0,120}this\.syncCurrentDb\(\);[\s\S]{0,500}if \(isWriteCommand\(args\) && this\.currentDb === dbBefore\) \{[\s\S]{0,80}this\.scanKeys\(true\);/.test(indexSrc));
  ok('诊断日志不残留在发布代码里',
    !/DIAG scan/.test(indexSrc));
  ok('切库失败保持原状并提示',
    /private async switchDatabase\(db: number\)/.test(indexSrc) &&
    /if \(!selectSucceeded\(textOf\(reply\), reply instanceof RespErrorReply\)\)/.test(indexSrc) &&
    /this\.dbSwitchStatus = '切换失败/.test(indexSrc));
  ok('切库成功才走 SELECT 并同步',
    /await session\.getRouter\(\)\.execute\(\['SELECT', db\.toString\(\)\], 5000\)/.test(indexSrc) &&
    /session\.getRouter\(\)\.setCurrentDb\(db\)/.test(indexSrc) &&
    /this\.syncCurrentDb\(true, db\)/.test(indexSrc));
  ok('两入口共用库条目与切库流程，展开状态各自独立',
    /dbEntries: this\.dbEntries/.test(indexSrc) &&
    /dbPickerOpen: this\.dbPickerOpen/.test(indexSrc) &&
    /dbPickerOpen: this\.consoleDbPickerOpen/.test(indexSrc) &&
    /onPickDb: \(db: number\) => this\.switchDatabase\(db\)/.test(indexSrc));
  ok('终端提示符做成可点胶囊（dbN> 写法）',
    /Text\(this\.prompt\)[\s\S]{0,400}onClick\(\(\) => this\.onToggleDbPicker\(\)\)/.test(consoleSrc) &&
    /consoleDbTag\(\): string/.test(indexSrc) &&
    /prompt: this\.consoleDbTag\(\)/.test(indexSrc));
  ok('库选择器展示别名与键数（面板上移到根页面共用）',
    /Text\(entry\.label\(\)\)/.test(indexSrc) &&
    /Text\(entry\.keys\.toString\(\)\)/.test(indexSrc) &&
    /onPickDb: \(db: number\) => void/.test(shellSrc));
  ok('顶栏右侧胶囊同高等圆角，不再各按字体撑高',
    shellSrc.includes('const TOPBAR_H: number = 48') &&
    shellSrc.includes('const TOPBAR_PAD_X: number = 12') &&
    shellSrc.includes('const TOPBAR_PILL_H: number = 24') &&
    shellSrc.includes('const TOPBAR_PILL_RADIUS: number = RADIUS_CONTROL') &&
    (shellSrc.match(/\.height\(TOPBAR_PILL_H\)/g) || []).length >= 4 &&
    (shellSrc.match(/\.borderRadius\(TOPBAR_PILL_RADIUS\)/g) || []).length >= 4 &&
    /\.height\(TOPBAR_H\)[\s\S]{0,160}\.padding\(\{ left: TOPBAR_PAD_X, right: TOPBAR_PAD_X \}\)/.test(shellSrc) &&
    /\.alignItems\(VerticalAlign\.Center\)\s*\n\s*\.backgroundColor\(\$r\('app\.color\.bg_surface'\)\)/.test(shellSrc));
  ok('图标与文字分槽并锁行高，水平基线不再各走各的',
    shellSrc.includes('const TOPBAR_TEXT_SLOT_H: number = 16') &&
    shellSrc.includes('const TOPBAR_ICON_SLOT: number = 12') &&
    (shellSrc.match(/\.lineHeight\(TOPBAR_TEXT_SLOT_H\)/g) || []).length >= 5 &&
    (shellSrc.match(/\.padding\(\{ left: TOPBAR_PILL_PAD_X, right: TOPBAR_PILL_PAD_X \}\)/g) || []).length >= 3 &&
    /\.width\(TOPBAR_ICON_SLOT\)[\s\S]{0,320}\.height\(TOPBAR_ICON_SLOT\)/.test(shellSrc) &&
    /Circle\(\)[\s\S]{0,320}\.width\(TOPBAR_ICON_SLOT\)/.test(shellSrc));
  ok('右侧胶囊收成独立右簇，间距稳定且不被面包屑挤变形',
    shellSrc.includes('const TOPBAR_PILL_GAP: number = 6') &&
    shellSrc.includes('Row({ space: TOPBAR_PILL_GAP })') &&
    shellSrc.includes('.flexShrink(0)') &&
    shellSrc.indexOf('Row({ space: TOPBAR_PILL_GAP })') < shellSrc.indexOf('.flexShrink(0)'));
  ok('库切换箭头改用系统矢量 chevron，展开时也保持向下',
    !shellSrc.includes("'⌄'") && !shellSrc.includes("'⌃'") &&
    /SymbolGlyph\(\$r\('sys\.symbol\.chevron_down'\)\)/.test(shellSrc) &&
    !/angle: this\.dbPickerOpen \? 180 : 0/.test(shellSrc) &&
    !/\.rotate\(\{ angle: this\.dbPickerOpen/.test(shellSrc) &&
    shellSrc.includes(".rotate({ angle: this.open ? 90 : 0, centerX: '50%', centerY: '50%' })") &&
    !shellSrc.includes('centerX: 0.5'));
  ok('库下拉统一走 DropdownPanel，宽度引用 UiMetrics 而非魔数',
    /DropdownPanel\(\{/.test(indexSrc) &&
    /panelWidth: this\.dbMenuW/.test(indexSrc) &&
    /panelHeight: this\.dbMenuHeight\(\)/.test(indexSrc) &&
    /capOverlayWidth\(W_DROPDOWN_DB, this\.widthVp\)/.test(indexSrc) &&
    !shellSrc.includes('panelWidth()') && !consoleSrc.includes('panelHeight()') &&
    !shellSrc.includes('width(190)') && !consoleSrc.includes('statusH > 0 ? 226 : 220'));
  ok('库下拉按触发胶囊实测定位并夹进视口',
    /componentUtils\.getRectangleById\('app-root'\)/.test(indexSrc) &&
    /fromTop \? 'topbar-db-trigger' : 'console-db-trigger'/.test(indexSrc) &&
    /getRectangleById\(triggerId\)/.test(indexSrc) &&
    /\.id\('console-db-trigger'\)/.test(consoleSrc) &&
    /Math\.min\(Math\.max\(8, x\), maxX\)/.test(indexSrc));
  ok('库面板高度按条目伸缩并封顶，行高引用 MENU_ROW_H',
    /rows \* MENU_ROW_H \+ \(rows - 1\) \* GAP_TIGHT \+ MENU_PAD_V/.test(indexSrc) &&
    /Math\.min\(rows \* MENU_ROW_H[\s\S]{0,80}MENU_CAP_H\)/.test(indexSrc) &&
    /\.height\(MENU_ROW_H\)/.test(indexSrc) &&
    /scrollBar\(BarState\.Auto\)/.test(indexSrc));
  ok('顶栏与终端共用一个面板实例，互斥开合',
    /onToggleDbPicker: \(\) => this\.toggleDbMenu\(true\)/.test(indexSrc) &&
    /onToggleDbPicker: \(\) => this\.toggleDbMenu\(false\)/.test(indexSrc) &&
    /claimOverlay\(OVERLAY_DB\)/.test(indexSrc) &&
    /releaseOverlay\(OVERLAY_DB\)/.test(indexSrc));
  ok('集群库选择器只暴露 db0',
    /const maxDb: number = cluster \? 0 : 15/.test(indexSrc) &&
    /buildDbEntries\(aliases, counts, this\.currentDb, maxDb\)/.test(indexSrc) &&
    /entries\.filter\(\(entry: DbEntry\) => entry\.db === 0\)/.test(indexSrc));
  ok('集群切库直接拒绝非 0 库',
    /router\.topology\(\) === TOPO_CLUSTER && db !== 0/.test(indexSrc) &&
    /集群仅支持 db0/.test(indexSrc));
  ok('概览当前库高亮沿用同步后的 activeDb',
    /@Prop activeDb: number/.test(serverSrc) &&
    /activeDb: this\.serverActiveDb/.test(indexSrc));
  done();
}

// ---------------------------------------------------------------- 十类键 mock 走查发现的收口
{
  const done = group('十类键值页能力收口');
  const indexSrc = await readFile(join(ROOT, 'entry/src/main/ets/pages/Index.ets'), 'utf8');
  const paneSrc = await readFile(join(ROOT, 'entry/src/main/ets/view/ValuePane.ets'), 'utf8');
  const registrySrc = await readFile(join(ROOT, 'entry/src/main/ets/data/HandlerRegistry.ets'), 'utf8');
  const actionsSrc = await readFile(join(ROOT, 'entry/src/main/ets/data/ValueActions.ets'), 'utf8');
  const readerSrc = await readFile(join(ROOT, 'entry/src/main/ets/data/ValueReader.ets'), 'utf8');

  ok('RedisJSON 的 TYPE 按小写匹配，不再落进未知类型',
    /const lowered: string = rawType\.toLowerCase\(\)/.test(registrySrc) &&
    /lowered === 'rejson-rl' \|\| lowered === 'json' \|\| lowered === 'rejson'/.test(registrySrc) &&
    !registrySrc.includes("rawType === 'ReJSON-RL'"));
  ok('bitmap / HLL 按逻辑类型走 ValueReader，不再被 rawType=string 抢走',
    /const viewType: string = this\.viewOverride\(\)\.length > 0 \? this\.viewOverride\(\) : meta\.type/.test(indexSrc) &&
    /if \(viewType === T_STRING \|\| viewType === T_JSON\)/.test(indexSrc) &&
    !indexSrc.includes("if (meta.rawType === 'string') {"));
  ok('类型切换三层防护：矩阵 / UI 过滤 / 控制器与读取层拦截',
    /export function allowedViewTypes\(rawType: string\): string\[\]/.test(actionsSrc) &&
    /export function canSwitchView\(rawType: string, target: string\): boolean/.test(actionsSrc) &&
    paneSrc.includes('allowedViewTypes(this.meta.rawType)') &&
    /canSwitchView\(this\.keyMeta\.rawType, id\)/.test(indexSrc) &&
    /canSwitchView\(meta\.rawType, override\)/.test(readerSrc));
  ok('说明文案只在正文出现一次，不复读到顶部状态栏',
    !indexSrc.includes('this.valueStatus = view.note') &&
    (indexSrc.match(/this\.valueStatus = view\.note/g) || []).length === 0);
  ok('整值操作只在顶栏出现一套矢量图标，正文不再复读文字按钮',
    !paneSrc.includes("'whole-copy-bottom'") &&
    /if \(!this\.readOnly && canAdd\(this\.valueView\.type\)\)/.test(paneSrc) &&
    (paneSrc.match(/\.onClick\(\(\) => this\.openWholeEdit\(\)\)/g) || []).length === 1 &&
    /private openWholeEdit\(\): void \{[\s\S]{0,260}let raw: string = this\.valueView\.text;[\s\S]{0,160}raw = this\.shownValueText\(\)/.test(paneSrc) &&
    /private shownValueText\(\): string \{\s*return this\.formatState\.text;/.test(paneSrc) &&
    (paneSrc.match(/^\s*Text\('编辑值'\)/gm) || []).length === 0);
  ok('bitmap 与 geo 的查看入口按语义列收口',
    /if \(type === T_GEO\) \{\s*return columnIndex === 0;/.test(actionsSrc) &&
    /if \(type === T_BITMAP\) \{\s*return columnIndex === 1;/.test(actionsSrc) &&
    /if \(type === T_HLL\) \{\s*return false;/.test(actionsSrc));
  ok('set 成员列（唯一首列）给查看入口，由浮层预判值类型',
    /if \(type === T_SET\) \{\s*return columnIndex === 0;/.test(actionsSrc) &&
    actionsSrc.includes('成员本身就是值且类型不固定'));

  done();
}

// ---------------------------------------------------------------- 表单弹窗
{
  const done = group('表单弹窗契约');
  const connSrc = await readFile(join(ROOT, 'entry/src/main/ets/view/ConnPane.ets'), 'utf8');
  ok('连接与文件夹表单各用一个居中弹窗 controller',
    (connSrc.match(/new CustomDialogController\(\{/g) || []).length >= 2 &&
    /builder: this\.connForm/.test(connSrc) &&
    /builder: this\.folderForm/.test(connSrc) &&
    /maskColor: GlassTokens\.overlayMask\(\)/.test(connSrc) &&
    /capOverlayWidth\(W_DIALOG_MEDIUM, viewport\)/.test(connSrc) &&
    /capOverlayWidth\(W_DIALOG_SMALL, viewport\)/.test(connSrc));
  ok('新建/编辑连接与新建/重命名文件夹均打开弹窗',
    /private openCreate\(\)[\s\S]{0,800}this\.connDialog\.open\(\)/.test(connSrc) &&
    /private openEditor\(entry: ConnEntry\)[\s\S]{0,800}this\.connDialog\.open\(\)/.test(connSrc) &&
    /private openFolderCreate\(parentId: string\)[\s\S]{0,800}this\.folderDialog\.open\(\)/.test(connSrc) &&
    /private openFolderRename\(id: string, name: string\)[\s\S]{0,800}this\.folderDialog\.open\(\)/.test(connSrc));
  ok('取消/保存/遮罩退出都清理弹窗与表单状态',
    /private closeForms\(\): void \{[\s\S]{0,300}this\.connDialog\.close\(\)/.test(connSrc) &&
    /private closeFolderForm\(\): void \{[\s\S]{0,300}this\.folderDialog\.close\(\)/.test(connSrc) &&
    /cancel: \(\) => this\.onFormCancel\(\)/.test(connSrc) &&
    /cancel: \(\) => this\.onFolderCancel\(\)/.test(connSrc) &&
    /private onFormCancel\(\): void/.test(connSrc) &&
    /private onFolderCancel\(\): void/.test(connSrc));
  ok('表单不再内联挤占列表',
    !connSrc.includes('if (this.creating || this.editing) {') &&
    !connSrc.includes('} else if (this.folderOpen) {') &&
    connSrc.includes('表单已改为 CustomDialogController 弹窗'));
  done();
}

// ---------------------------------------------------------------- 编辑值弹窗
{
  const done = group('编辑值弹窗与格式化');
  const paneSrc = await readFile(join(ROOT, 'entry/src/main/ets/view/ValuePane.ets'), 'utf8');
  const indexSrc = await readFile(join(ROOT, 'entry/src/main/ets/pages/Index.ets'), 'utf8');
  const overlaySrc = await readFile(join(ROOT, 'entry/src/main/ets/view/ValueOverlay.ets'), 'utf8');
  const modelSrc = await readFile(join(ROOT, 'entry/src/main/ets/view/ValueOverlayModel.ets'), 'utf8');
  const editorSrc = await readFile(join(ROOT, 'entry/src/main/ets/format/EditorFormat.ets'), 'utf8');
  ok('编辑与查看浮层提升到根页面全局模型',
    /@State valueOverlay: ValueOverlayModel = new ValueOverlayModel\(\)/.test(indexSrc) &&
    /@Builder\s+valueOverlayPane\(\)/.test(indexSrc) &&
    indexSrc.includes('this.valueOverlayPane()') &&
    /@ObjectLink model: ValueOverlayModel/.test(overlaySrc) &&
    overlaySrc.includes('ModalCard({') &&
    overlaySrc.includes('desiredWidth: W_DIALOG_LARGE') &&
    overlaySrc.includes('dismissible: false') &&
    !overlaySrc.includes("'#66000000'") &&
    !paneSrc.includes('CustomDialogController') &&
    !paneSrc.includes('editValueDialog') &&
    !paneSrc.includes('cellInspector') &&
    // 卡片上 Block 会连子控件一起屏蔽命中，输入框和按钮全变成死的。
    !/hitTestBehavior\(HitTestMode\.Block\)/.test(overlaySrc));
  ok('查看浮层关闭按钮必须同时收起全局模型',
    /private closeInspect\(\): void \{[\s\S]{0,120}this\.model\.close\(\);[\s\S]{0,80}this\.onInspectClose\(\)/.test(overlaySrc) &&
    /onDismiss: \(\) => this\.closeInspect\(\)/.test(overlaySrc));
  ok('草稿取 valueView.text 而非滞后的 @Prop，避免弹窗空值',
    /private openWholeEdit\(\): void \{[\s\S]{0,260}let raw: string = this\.valueView\.text;/.test(paneSrc) &&
    paneSrc.includes('this.onOpenWholeEdit(raw)') &&
    indexSrc.includes('this.openWholeEdit(raw)') &&
    indexSrc.includes('req.value = raw') &&
    modelSrc.includes('this.editOriginal = req.value') &&
    modelSrc.includes('this.editDraft = req.value'));
  ok('弹窗提供原文/JSON/YAML 三档格式化，且只有一个可编辑着色区',
    overlaySrc.includes("Text('原文')") && overlaySrc.includes("Text('JSON')") &&
    overlaySrc.includes("Text('YAML')") &&
    /applyFormat\(EF_RAW\)/.test(overlaySrc) &&
    /applyFormat\(EF_JSON\)/.test(overlaySrc) &&
    /applyFormat\(EF_YAML\)/.test(overlaySrc) &&
    /RichEditor\(\{ controller: this\.editorController \}\)/.test(overlaySrc) &&
    !/TextArea\(\{ text: \$\$this\.editDraft/.test(overlaySrc));
  ok('格式化是纯文本变换：严格解析 JSON、YAML 双向、失败保留原文',
    /import \{ parseJson, JsonParseResult, JsonNode, J_ARRAY, J_OBJECT, J_STRING \} from '\.\/JsonTree'/.test(editorSrc) &&
    /import \{ yamlTextToJson, jsonNodeToYaml } from '\.\/YamlBridge'/.test(editorSrc) &&
    /export function formatForEdit\(text: string, target: string\): EditorFormatResult/.test(editorSrc) &&
    /function fail\(original: string, message: string\)/.test(editorSrc) &&
    !/reader|executor|session|Command/.test(editorSrc));
  ok('格式化视图保存必须转回原格式，失败拒绝落库（防格式漂移）',
    /export function serializeForSaveStrict\(\s*draft: string, base: string, format: string\): EditorFormatResult/.test(editorSrc) &&
    /function prettyJson\(root: JsonNode, indent: number\): string/.test(editorSrc) &&
    editorSrc.includes('return done(compactJson(parsed.node), \'\')') &&
    editorSrc.includes('return done(prettyJson(parsed.node, 0), \'\')') &&
    editorSrc.includes("return fail(draft, 'YAML 格式有误，无法还原为原格式保存')") &&
    /canCommit\(\): boolean/.test(modelSrc) &&
    /serializeForSaveStrict\(this\.editDraft, this\.editBase, this\.editFormat\)/.test(modelSrc) &&
    /if \(!this\.model\.canCommit\(\)\) \{\s*return;\s*\}/.test(overlaySrc) &&
    !/DBG base=/.test(overlaySrc));
  ok('格式化只改草稿，保存才经外壳写回',
    indexSrc.includes('this.editValue = text') &&
    indexSrc.includes('this.commitEdit()') &&
    /commitText\(\): string/.test(modelSrc) &&
    /serializeForSave\(this\.editDraft, this\.editBase\)/.test(modelSrc) &&
    overlaySrc.includes('this.model.commitText()'));
  ok('打开时记录原文结构基线，保存归一化回原结构',
    /this\.editBase = detectBaseFormat\(req\.value\)/.test(modelSrc) &&
    /export function detectBaseFormat\(text: string\): string/.test(editorSrc) &&
    /BASE_COMPACT_JSON|BASE_PRETTY_JSON|BASE_YAML|BASE_RAW/.test(editorSrc) &&
    /export function serializeForSave\(draft: string, base: string\): string/.test(editorSrc) &&
    /function compactJson\(root: JsonNode\): string/.test(editorSrc) &&
    /if \(base === BASE_RAW\) \{\s*return draft;/.test(editorSrc));
  ok('编辑区本身可着色：StyledString 覆盖原文并在输入后原地重算',
    /private editorController: RichEditorStyledStringController = new RichEditorStyledStringController\(\)/.test(overlaySrc) &&
    /editorController\.onContentChanged\(\{/.test(overlaySrc) &&
    /private editorText\(\): string/.test(overlaySrc) &&
    /private applyEditorStyles\(styled: MutableStyledString, text: string\): void/.test(overlaySrc) &&
    /private resetEditorStyledText\(\): void/.test(overlaySrc) &&
    /private onEditorContentChanged\(\): void/.test(overlaySrc) &&
    /setStyledString\(styled\)/.test(overlaySrc) &&
    /\.onReady\(\(\) => \{[\s\S]{0,120}this\.registerEditorListener\(\);[\s\S]{0,80}this\.resetEditorStyledText\(\);/.test(overlaySrc) &&
    /export function editorHighlightSegments\(text: string, format: string\): RichSegment\[\]/.test(editorSrc) &&
    !/editorRichLines/.test(overlaySrc));
  ok('键盘输入走 onWillChange 同步草稿（StyledString 模式 onDidChange 不响应键盘）',
    !/import \{ promptAction, LengthMetrics, LengthUnit, StyledStringChangeValue \}/.test(overlaySrc) &&
    /onWillChange: \(value: StyledStringChangeValue\): boolean => \{/.test(overlaySrc) &&
    /private onEditorWillChange\(value: StyledStringChangeValue\): void/.test(overlaySrc) &&
    /value\.replacementString\.getString\(\)/.test(overlaySrc) &&
    /oldText\.substring\(0, start\) \+ incoming \+ oldText\.substring\(end\)/.test(overlaySrc) &&
    /private programmaticEditorWrite: boolean = false/.test(overlaySrc) &&
    /if \(text !== this\.model\.editDraft\) \{\s*this\.model\.editDraft = text;/.test(overlaySrc) &&
    /const formattedDraft: string = this\.model\.editDraft;[\s\S]{0,240}this\.model\.editDraft = formattedDraft;/.test(overlaySrc) &&
    /if \(this\.model\.editStructured && !this\.model\.editRemove\) \{\s*this\.model\.editDraft = this\.editorText\(\);\s*\}/.test(overlaySrc) &&
    /this\.onSaveEdit\(this\.model\.editRemove \? this\.model\.editValue : this\.model\.commitText\(\)\)/.test(overlaySrc));
  ok('所有类型的编辑请求都带齐维度字段',
    /private openRowEdit\(kind: string, field: string, value: string,/.test(indexSrc) &&
    indexSrc.includes('req.needsField = kind === W_ADD') &&
    indexSrc.includes('req.needsIndex = type === T_BITMAP') &&
    indexSrc.includes('req.needsLat = type === T_GEO') &&
    indexSrc.includes('req.structured = !req.remove') &&
    overlaySrc.includes("placeholder: '位偏移'") &&
    overlaySrc.includes("placeholder: '经度'") &&
    overlaySrc.includes("placeholder: '纬度'") &&
    indexSrc.includes('op.lat = this.editLat') &&
    indexSrc.includes('op.score = this.editValue'));
  done();
}

// ---------------------------------------------------------------- 界面度量静态契约
// P0 建立的渐进式基线：view/ 下不该出现旧字面量，但 154/220/radius14/硬编码
// 遮罩色要到 P1-P3 才清理。每条已知命中带 PENDING_Pn 标注登记在下面，扫描器
// 只允许这些存量存在；新增一处未登记命中即失败。P1-P3 每清一处删一条标注，
// P4 时 WHITELIST 清空，契约自动升级为"零命中"硬断言。
{
  const done = group('界面度量静态契约');
  const metricsSrc = await readFile(join(ROOT, 'entry/src/main/ets/view/UiMetrics.ets'), 'utf8');

  // 常量与封顶函数齐全：verify 与组件引用同一组数字，不再各写一套
  for (const name of [
    'CONTROL_H', 'ROW_H', 'MENU_ROW_H', 'MODAL_HEAD_H', 'MODAL_FOOT_H',
    'RADIUS_MICRO', 'RADIUS_CONTROL', 'RADIUS_CARD', 'RADIUS_PANEL',
    'W_DROPDOWN_SHORT', 'W_DROPDOWN_DB', 'W_FLOATING_CARD',
    'W_DIALOG_SMALL', 'W_DIALOG_MEDIUM', 'W_DIALOG_LARGE', 'W_DIALOG_XLARGE',
    'OVERLAY_MAX_RATIO', 'MENU_CAP_H',
    'capOverlayWidth', 'capOverlayHeight', 'capMenuHeight', 'innerRadius'
  ]) {
    ok(`UiMetrics 导出 ${name}`, new RegExp(`export (const|function) ${name}\\b`).test(metricsSrc));
  }
  eq('宽度阶：短下拉 160', 160, Number(metricsSrc.match(/W_DROPDOWN_SHORT: number = (\d+)/)?.[1]));
  eq('宽度阶：库选择器 200', 200, Number(metricsSrc.match(/W_DROPDOWN_DB: number = (\d+)/)?.[1]));
  eq('宽度阶：结构查看 720', 720, Number(metricsSrc.match(/W_DIALOG_XLARGE: number = (\d+)/)?.[1]));
  eq('圆角四级 4/8/12/16',
    '4,8,12,16',
    ['RADIUS_MICRO', 'RADIUS_CONTROL', 'RADIUS_CARD', 'RADIUS_PANEL']
      .map((n) => Number(metricsSrc.match(new RegExp(`${n}: number = (\\d+)`))?.[1])).join(','));

  // GlassTokens 只做语义归组：半径委派 UiMetrics，遮罩/阴影走 color.json token
  const tokens = await readFile(join(ROOT, 'entry/src/main/ets/view/GlassTokens.ets'), 'utf8');
  ok('GlassTokens 引入 UiMetrics', /import \{[^}]*RADIUS_CARD[^}]*\} from '\.\/UiMetrics'/.test(tokens));
  ok('GlassTokens 圆角委派而不写死', !/return 11;|return 30;/.test(tokens));
  ok('GlassTokens 遮罩与阴影走 token',
    tokens.includes("$r('app.color.overlay_mask')") && tokens.includes("$r('app.color.overlay_shadow')"));
  ok('GlassTokens 无硬编码 hex', !/#[0-9A-Fa-f]{6}/.test(tokens));

  // 双主题遮罩 token 成对且取值不同（深色底需要更重的遮罩才压得住）
  const masks = [];
  for (const theme of ['base', 'dark']) {
    const palette = await readFile(join(ROOT, `entry/src/main/resources/${theme}/element/color.json`), 'utf8');
    ok(`${theme} 有 overlay_mask`, palette.includes('"overlay_mask"'));
    ok(`${theme} 有 overlay_shadow`, palette.includes('"overlay_shadow"'));
    masks.push(palette.match(/"overlay_mask", "value": "([#0-9A-Fa-f]+)"/)?.[1]);
  }
  ok('深浅主题遮罩色不同', masks[0] !== masks[1] && !!masks[0]);

  // P1 下拉统一：一份 DropdownPanel + 一把互斥锁，三入口都引用同一组常量
  const overlayFrame = await readFile(join(ROOT, 'entry/src/main/ets/view/OverlayFrame.ets'), 'utf8');
  const vpSrc = await readFile(join(ROOT, 'entry/src/main/ets/view/ValuePane.ets'), 'utf8');
  const kpSrc = await readFile(join(ROOT, 'entry/src/main/ets/view/KeyPane.ets'), 'utf8');
  const cpSrc = await readFile(join(ROOT, 'entry/src/main/ets/view/ConnPane.ets'), 'utf8');
  const ixSrc = await readFile(join(ROOT, 'entry/src/main/ets/pages/Index.ets'), 'utf8');
  ok('DropdownPanel 透明层 + 锚点 + 封顶 + 点外部关闭',
    /struct MaskLayer/.test(overlayFrame) && /struct DropdownPanel/.test(overlayFrame) &&
    /@BuilderParam content/.test(overlayFrame) &&
    /\.position\(\{ x: this\.anchorX, y: this\.anchorY \}\)/.test(overlayFrame) &&
    /GlassTokens\.overlayShadow\(\)/.test(overlayFrame) &&
    /\.clip\(true\)/.test(overlayFrame) &&
    /zIndex\(Z_DROPDOWN\)/.test(overlayFrame));
  ok('互斥仲裁有抢锁与幂等释放，四个入口都接入',
    /export function claimOverlay/.test(overlayFrame) &&
    /export function releaseOverlay/.test(overlayFrame) &&
    /ACTIVE_OVERLAY_KEY/.test(ixSrc) && /ACTIVE_OVERLAY_KEY/.test(vpSrc) &&
    /ACTIVE_OVERLAY_KEY/.test(kpSrc) && /ACTIVE_OVERLAY_KEY/.test(cpSrc) &&
    /OVERLAY_CONTEXT/.test(kpSrc) && /OVERLAY_CONTEXT/.test(cpSrc));
  ok('刷新菜单用 160vp DropdownPanel，行高与封顶引用常量',
    /DropdownPanel\(\{/.test(vpSrc) &&
    /W_DROPDOWN_SHORT/.test(vpSrc) &&
    /capOverlayWidth\(W_DROPDOWN_SHORT, rootW\)/.test(vpSrc) &&
    /capMenuHeight\(/.test(vpSrc) &&
    /\.height\(MENU_ROW_H\)/.test(vpSrc) &&
    /id\('refresh-menu-trigger'\)/.test(vpSrc) &&
    /\.id\('refresh-menu-trigger'\)[\s\S]{0,120}\.width\(20\)/.test(vpSrc) &&
    !vpSrc.includes('.width(154)'));
  ok('连接 tooltip 统一 280/72/12 并走主题阴影 token',
    /\.width\(W_FLOATING_CARD\)/.test(cpSrc) &&
    /\.width\(LABEL_COL_W\)/.test(cpSrc) &&
    /\.borderRadius\(RADIUS_CARD\)/.test(cpSrc) &&
    /GlassTokens\.overlayShadow\(\)/.test(cpSrc) &&
    !cpSrc.includes('.width(286)') && !cpSrc.includes("'#33000000'"));
  ok('右键锚点换算与 11fp 字号保留',
    /event\.windowX - px2vp\(rect\.windowOffset\.x\)/.test(kpSrc) &&
    /event\.windowX - px2vp\(rect\.windowOffset\.x\)/.test(cpSrc) &&
    /scaledFont\(11, this\.fontScale\)/.test(kpSrc) &&
    /scaledFont\(11, this\.fontScale\)/.test(cpSrc));

  // 旧字面量扫描：feature -> PENDING 标注。P1/P2 已清完，P3 若有存量再登记。
  const PENDING = {};
  const known = new Set(Object.keys(PENDING));
  const found = new Set();
  const viewDir = join(ROOT, 'entry/src/main/ets/view');
  for (const file of (await readdir(viewDir)).filter((f) => f.endsWith('.ets'))) {
    const src = await readFile(join(viewDir, file), 'utf8');
    const hit = (feature, pattern) => {
      if (pattern.test(src)) found.add(`${file}::${feature}`);
    };
    hit('width(190)', /\.width\(190\)/);
    hit('width(154)', /\.width\(154\)/);
    hit('cap 226', /226\s*:/);
    hit('cap 220', /220\s*:/);
    hit('borderRadius(14)', /\.borderRadius\(14\)/);
    hit('#33000000', /'#33000000'/);
    hit('#66000000', /'#66000000'/);
  }
  for (const key of found) {
    ok(`存量 ${key} 已登记（${PENDING[key] ?? '未登记'}）`, known.has(key));
  }
  // 白名单清空后升级成硬零断言；白名单非空时保留「确实扫到东西」防空转。
  ok(known.size > 0 ? '扫描确实命中存量（防契约空转）' : '旧字面量零存量（白名单已清空）',
    known.size > 0 ? found.size > 0 : found.size === 0);
  ok('无新增未登记旧字面量', [...found].every((key) => known.has(key)));
  done();
}

// ---------------------------------------------------------------- P2 浮层契约
{
  const done = group('浮层统一与键盘退出');
  const frame = await readFile(join(ROOT, 'entry/src/main/ets/view/OverlayFrame.ets'), 'utf8');
  const overlay = await readFile(join(ROOT, 'entry/src/main/ets/view/ValueOverlay.ets'), 'utf8');
  const logs = await readFile(join(ROOT, 'entry/src/main/ets/view/LogView.ets'), 'utf8');
  const conns = await readFile(join(ROOT, 'entry/src/main/ets/view/ConnPane.ets'), 'utf8');
  const index = await readFile(join(ROOT, 'entry/src/main/ets/pages/Index.ets'), 'utf8');
  const shortcuts = await readFile(join(ROOT, 'entry/src/main/ets/shell/Shortcuts.ets'), 'utf8');

  ok('同一外壳提供透明下拉与半透明模态两种遮罩',
    /export struct MaskLayer/.test(frame) &&
    /@Prop dim: boolean = false/.test(frame) &&
    /this\.dim \? GlassTokens\.overlayMask\(\) : Color\.Transparent/.test(frame) &&
    /export struct ModalCard/.test(frame));
  ok('模态卡不加命中屏蔽，内部输入与按钮可点',
    !/hitTestBehavior\(HitTestMode\.Block\)/.test(frame) &&
    !/hitTestBehavior/.test(frame));
  ok('模态卡遮罩与阴影只走主题令牌',
    /MaskLayer\(\{[\s\S]{0,120}dim: true/.test(frame) &&
    /GlassTokens\.overlayShadow\(\)/.test(frame) &&
    !/'#33000000'|'#66000000'/.test(frame));
  ok('模态卡宽度 92% 封顶、高度取共享封顶函数',
    /maxWidth: '92%'/.test(frame) &&
    /capCenteredOverlayHeight\(this\.viewportH, this\.bottomInset\)/.test(frame) &&
    /margin\(\{ bottom: centeredOverlayBottomMargin\(this\.bottomInset\) \}\)/.test(frame) &&
    /contentMaxH\(\)/.test(frame));
  ok('模态卡入场取焦点、退出归还根容器',
    /focusControl\.requestFocus\(this\.closeButtonId\)/.test(frame) &&
    /const target: string = this\.restoreFocusId\.length > 0 \? this\.restoreFocusId : 'app-root'/.test(frame));
  ok('模态退出栈按后开先关出栈',
    /pushModalDismiss\(this\.dismissSelf\)/.test(frame) &&
    /popModalDismiss\(this\.dismissSelf\)/.test(frame) &&
    /export function dismissTopModal\(\): boolean/.test(frame));
  ok('模态打开时抢占并释放轻量浮层锁',
    /AppStorage\.get<string>\(ACTIVE_OVERLAY_KEY\)/.test(frame) &&
    /releaseOverlay\(light\)/.test(frame));
  ok('Esc 逐层仲裁：模态 → 轻量 → 抽屉 → 页面',
    /export function backTarget\(/.test(shortcuts) &&
    /LAYER_MODAL/.test(shortcuts) && /LAYER_OVERLAY/.test(shortcuts) &&
    /LAYER_DRAWER/.test(shortcuts) && /LAYER_PAGE/.test(shortcuts) &&
    /backTarget\(hasOpenModal\(\), this\.activeOverlay, this\.drawerOpen\)/.test(index) &&
    /dismissTopModal\(\)/.test(index));
  ok('浮层打开时屏蔽冲突的全局快捷键',
    /if \(hasOpenModal\(\) \|\| this\.activeOverlay !== OVERLAY_NONE\)/.test(index) &&
    /if \(action !== ACT_BACK\)/.test(index));
  ok('值浮层徽章走主题令牌、编辑区高度改约束',
    /\$r\('app\.color\.type_json'\)/.test(overlay) &&
    /\$r\('app\.color\.type_hash'\)/.test(overlay) &&
    /\$r\('app\.color\.type_bitmap'\)/.test(overlay) &&
    /constraintSize\(\{ minHeight: CONTENT_MIN_H, maxHeight: CONTENT_MAX_H \}\)/.test(overlay) &&
    !/'#0284C7'|'#7C3AED'|'#15803D'|'#667085'|\.height\(216\)/.test(overlay));
  // 值查看浮层曾套一层无高度的垂直 Scroll：内容被撑开且手势被吞，外层
  // ModalCard 的 Scroll 收不到 PanGesture，表现为内容越界后滚不动。
  // 现在 inspectContent 只保留视图 tab 的横向 Scroll，垂直滚动交给外壳。
  {
    const inspectFrom = overlay.search(/@Builder\s+inspectContent\(\)/);
    const inspectBody = overlay.slice(
      inspectFrom,
      overlay.search(/@Builder\s+editContent\(\)/));
    ok('值查看浮层不嵌套垂直 Scroll（滚动统一交给 ModalCard）',
      inspectBody.length > 0 &&
      (inspectBody.match(/Scroll\(\)/g) || []).length === 1 &&
      /\.scrollable\(ScrollDirection\.Horizontal\)/.test(inspectBody) &&
      !/\.scrollBar\(BarState\.Auto\)/.test(inspectBody) &&
      /垂直滚动统一由 ModalCard 的 Scroll 负责/.test(overlay));
  }
  ok('日志详情卡改共享宽度阶且去掉钉死高度与字符关闭',
    /desiredWidth: W_LOG_DETAIL/.test(logs) &&
    /ModalCard\(\{/.test(logs) &&
    !/\.height\(340\)|Text\('×'\)|'#33000000'/.test(logs));
  // P4：连接信息卡上移根 Stack 以铺满三栏遮罩；行内「信息」文字按钮已去掉，
  // 触屏走长按菜单、PC 走右键菜单，hover 卡片保留；详情卡挂根级。
  ok('连接信息走右键/长按菜单入口，hover 卡片保留，详情卡挂根级，无行内信息按钮',
    /private openConnInfo\(entry: ConnEntry\)/.test(conns) &&
    !/Text\('信息'\)/.test(conns) &&
    /MenuItem\(\{ content: '连接信息' \}\)/.test(conns) &&
    /@Builder\s+connTooltip/.test(conns) &&
    /onOpenConnInfo:\s*\(entry: ConnEntry,\s*triggerId: string\) => void/.test(conns) &&
    /@Builder\s+connInfoOverlayPane/.test(index) &&
    /connInfoEntry/.test(index));
  // P4 焦点归还：行内按钮已删，归还目标迁到连接卡本身（有稳定可聚焦 id）。
  ok('连接信息卡关闭后焦点归还连接卡',
    /private infoTriggerId\(entry: ConnEntry\): string/.test(conns) &&
    /'conn-info-trigger-' \+ entry\.profile\.id/.test(conns) &&
    /\.focusable\(true\)[\s\S]{0,40}\.id\(this\.infoTriggerId\(entry\)\)/.test(conns) &&
    /this\.onOpenConnInfo\(entry, this\.infoTriggerId\(entry\)\)/.test(conns) &&
    /@State connInfoRestoreId: string = ''/.test(index) &&
    /onOpenConnInfo:\s*\(entry: ConnEntry,\s*triggerId: string\) => \{[\s\S]{0,120}this\.connInfoRestoreId = triggerId/.test(index) &&
    /restoreFocusId: this\.connInfoRestoreId/.test(index));
  done();
}

// ---------------------------------------------------------------- P3 列表与输入仲裁契约
{
  const done = group('列表细节与输入仲裁');
  const keyPane = await readFile(join(ROOT, 'entry/src/main/ets/view/KeyPane.ets'), 'utf8');
  const connPane = await readFile(join(ROOT, 'entry/src/main/ets/view/ConnPane.ets'), 'utf8');
  const shellParts = await readFile(join(ROOT, 'entry/src/main/ets/view/ShellParts.ets'), 'utf8');
  const settings = await readFile(join(ROOT, 'entry/src/main/ets/view/SettingsPane.ets'), 'utf8');
  const server = await readFile(join(ROOT, 'entry/src/main/ets/view/ServerPane.ets'), 'utf8');
  const logs = await readFile(join(ROOT, 'entry/src/main/ets/view/LogView.ets'), 'utf8');
  const indexSrc = await readFile(join(ROOT, 'entry/src/main/ets/pages/Index.ets'), 'utf8');
  const design = await readFile(join(ROOT, 'openspec/changes/ui-overlay-metrics-unification/design.md'), 'utf8')
    .catch(() => '');
  const metrics = await readFile(join(ROOT, 'entry/src/main/ets/view/UiMetrics.ets'), 'utf8');

  eq('行高常量 40vp', 40, Number(metrics.match(/ROW_H: number = (\d+)/)?.[1]));
  eq('控件高常量 32vp', 32, Number(metrics.match(/CONTROL_H: number = (\d+)/)?.[1]));
  ok('键行/分组/footer/swipe 引用 ROW_H',
    (keyPane.match(/\.height\(ROW_H\)/g) || []).length >= 4);
  ok('连接卡最小行高 40vp、文件夹头 40vp',
    /\.constraintSize\(\{ minHeight: ROW_H \}\)/.test(connPane) &&
    /\.height\(ROW_H\)/.test(shellParts));
  ok('键行 radius 8、连接卡与文件夹头 radius 12',
    /\.borderRadius\(RADIUS_CONTROL\)/.test(keyPane) &&
    /\.borderRadius\(RADIUS_CARD\)/.test(connPane) &&
    /\.borderRadius\(GlassTokens\.radiusCard\(\)\)/.test(shellParts));
  ok('分组计数槽引用 44vp 常量',
    /\.width\(COUNT_SLOT_W\)/.test(keyPane) && /\.width\(COUNT_SLOT_W\)/.test(shellParts));

  const legacyRadius = /\.borderRadius\((3|5|6|7|9|10|11|13|14)\)/;
  const legacyControlH = /\.height\((26|28|30|38)\)/;
  for (const [name, src] of [
    ['KeyPane', keyPane], ['ConnPane', connPane], ['ShellParts', shellParts],
    ['SettingsPane', settings], ['ServerPane', server], ['LogView', logs], ['Index', indexSrc]
  ]) {
    ok(`${name} 无旧圆角字面量`, !legacyRadius.test(src));
    ok(`${name} 无旧控件高字面量`, !legacyControlH.test(src));
  }
  ok('Settings/Server/日志过滤片引用控件高与四级圆角',
    /CONTROL_H/.test(settings) && /RADIUS_CARD/.test(settings) &&
    /CONTROL_H/.test(server) && /RADIUS_MICRO/.test(server) &&
    /CONTROL_H/.test(logs) && /RADIUS_PANEL/.test(logs));

  ok('树模式左滑删除与单击进详情共存（触屏验证）',
    (keyPane.match(/\.swipeAction\(\{ end: /g) || []).length === 2 &&
    /触屏上左滑删除要和点行进详情共存/.test(keyPane));
  ok('树模式删除有长按与右键两条路径',
    /this\.keyMenu\(row\.row!\)/.test(keyPane) &&
    /@Builder\s+topMenu\(\)/.test(keyPane) && /'删除键'/.test(keyPane));
  ok('连接删除保留左滑 + 长按 + 右键三路',
    /\.swipeAction\(\{ end: this\.deleteSwipe\(row\) \}\)/.test(connPane) &&
    /ResponseType\.LongPress/.test(connPane) &&
    /MenuItem\(\{ content: '删除连接' \}\)/.test(connPane));
  ok('连接信息不依赖 hover（长按/右键菜单入口）',
    !/Text\('信息'\)/.test(connPane) && /MenuItem\(\{ content: '连接信息' \}\)/.test(connPane));
  ok('键鼠标双态：hover + focus + blur',
    /\.onHover\(\(isHover: boolean\)/.test(keyPane) &&
    /\.focusable\(true\)/.test(keyPane) && /\.onFocus\(\(\)/.test(keyPane) &&
    /\.onBlur\(\(\)/.test(keyPane) &&
    /\.focusable\(true\)/.test(connPane) && /\.onFocus\(\(\)/.test(connPane));
  ok('关闭控件与危险提示不再用字符字形承担语义',
    !/Text\('×'\)|Text\('✕'\)/.test(shellParts) &&
    !/Text\('⚠'\)/.test(connPane) &&
    /sys\.symbol\.xmark/.test(shellParts));
  ok('矢量签名字形保留', indexSrc.includes('⇄') || shellParts.includes('›_'));
  if (design.length === 0) {
    ok('设计文档缺失，跳过优先级表检查', true);
  } else {
    ok('设计文档第 5 节有可执行的优先级表',
      design.includes('P3 定稿：行内事件优先级表') &&
      ['快捷键', 'draggable', 'onMouse', 'LongPress', 'swipeAction', 'onClick']
        .every((event) => design.includes(event)));
  }

  // 签名材料不入库：build-profile.json5 保持空 signingConfigs，
  // 由 hvigorfile.ts 从本机 local.properties 注入（local.properties 已被 .gitignore 排除）
  const rootBuildProfile = await readFile(join(ROOT, 'build-profile.json5'), 'utf8');
  const rootHvigor = await readFile(join(ROOT, 'hvigorfile.ts'), 'utf8');
  const rootGitignore = await readFile(join(ROOT, '.gitignore'), 'utf8');
  ok('签名配置不硬编码在 build-profile.json5',
    /"signingConfigs": \[\]/.test(rootBuildProfile) &&
    !/keyPassword|storePassword|certpath|storeFile/.test(rootBuildProfile));
  ok('签名由 hvigorfile.ts 从 local.properties 读取并注入',
    rootHvigor.includes("'local.properties'") &&
    rootHvigor.includes('signingConfigs') &&
    rootHvigor.includes('OHOS_APP_PLUGIN') &&
    rootHvigor.includes('setBuildProfileOpt') &&
    ['certpath', 'keyAlias', 'keyPassword', 'profile', 'signAlg', 'storeFile', 'storePassword']
      .every((key) => rootHvigor.includes("'" + key + "'")));
  ok('local.properties 被 gitignore 排除（签名材料不入库）',
    rootGitignore.includes('/local.properties'));
  done();
}

// ---------------------------------------------------------------- 发布/订阅订阅模型
{
  const done = group('发布/订阅订阅模型');
  const SS = pubSubMod.SubscriptionSet;
  const set = new SS();
  eq('初始为空', set.size(), 0);
  eq('新增精确频道成功', set.add(pubSubMod.SUB_EXACT, 'orders:paid'), true);
  eq('重复订阅同一频道被去重', set.add(pubSubMod.SUB_EXACT, 'orders:paid'), false);
  eq('去重后仍只有一条', set.size(), 1);
  eq('同名模式可与频道共存', set.add(pubSubMod.SUB_PATTERN, 'orders:paid'), true);
  eq('精确与模式共存共两条', set.size(), 2);
  eq('精确退订成功', set.remove(pubSubMod.SUB_EXACT, 'orders:paid'), true);
  eq('重复退订返回 false', set.remove(pubSubMod.SUB_EXACT, 'orders:paid'), false);
  eq('退订模式后清空', set.remove(pubSubMod.SUB_PATTERN, 'orders:paid'), true);
  eq('全部退订后为空', set.size(), 0);

  set.add(pubSubMod.SUB_EXACT, 'a');
  set.add(pubSubMod.SUB_PATTERN, 'b:*');
  const cmds = set.subscribeCommands();
  eq('订阅命令两条', cmds.length, 2);
  eq('精确订阅命令', JSON.stringify(cmds[0]), JSON.stringify(['SUBSCRIBE', 'a']));
  eq('模式订阅命令', JSON.stringify(cmds[1]), JSON.stringify(['PSUBSCRIBE', 'b:*']));
  const snap = set.all();
  snap.pop();
  eq('all() 返回副本，外部改动不影响内部', set.size(), 2);
  set.clear();
  eq('clear 后为空', set.size(), 0);

  // 消息构造：确认帧不进消息流，pmessage 展示真实频道并保留命中模式
  eq('subscribe 确认帧被忽略', pubSubMod.messageFromFrame(['subscribe', 'x', '1'], 't'), null);
  eq('pong 被忽略', pubSubMod.messageFromFrame(['pong'], 't'), null);
  const exact = pubSubMod.messageFromFrame(['message', 'orders:paid', 'hello'], '10:00:00.000');
  ok('精确消息构造成功', exact !== null);
  eq('精确消息频道', exact.channel, 'orders:paid');
  eq('精确消息无模式', exact.pattern, '');
  eq('精确消息非模式命中', exact.isPatternHit(), false);
  eq('精确消息展示频道', exact.displayChannel(), 'orders:paid');
  const pat = pubSubMod.messageFromFrame(['pmessage', 'sensor:*', 'sensor:temp', '26'], 't');
  ok('模式消息构造成功', pat !== null);
  eq('模式消息展示真实频道而非模式', pat.channel, 'sensor:temp');
  eq('模式消息保留命中模式', pat.pattern, 'sensor:*');
  eq('模式消息标记命中', pat.isPatternHit(), true);
  eq('模式消息展示频道', pat.displayChannel(), 'sensor:temp');

  // 组合过滤：频道与关键词同时满足，原始数组不变
  const msgs = [
    new pubSubMod.PubMessage('message', 'orders:paid', '', 'refund ok', 't1'),
    new pubSubMod.PubMessage('message', 'orders:paid', '', 'paid only', 't2'),
    new pubSubMod.PubMessage('message', 'cache:invalidate', '', 'refund all', 't3')
  ];
  eq('空过滤返回全部', pubSubMod.filterMessages(msgs, '', '').length, 3);
  eq('仅频道过滤', pubSubMod.filterMessages(msgs, 'orders', '').length, 2);
  eq('频道+关键词组合过滤', pubSubMod.filterMessages(msgs, 'orders', 'refund').length, 1);
  eq('过滤不改原数组', msgs.length, 3);
  eq('大小写不敏感', pubSubMod.filterMessages(msgs, 'ORDERS', 'REFUND').length, 1);
  eq('确认帧判定 subscribe', pubSubMod.isAcknowledgement(['subscribe', 'x', '1']), true);
  eq('确认帧判定 message 为 false', pubSubMod.isAcknowledgement(['message', 'x', 'y']), false);

  eq('发布频道为空校验', pubSubMod.validatePublish('', 'hi'), '请填写目标频道');
  eq('发布内容为空校验', pubSubMod.validatePublish('c', ''), '请填写消息内容');
  eq('发布内容合法', pubSubMod.validatePublish('c', 'hi'), '');

  const receipt = new pubSubMod.PublishReceipt('orders:paid', 'paid', 2, '10:00:00.000');
  eq('回执文案', receipt.detail(), '已送达 2 个订阅端 · 10:00:00.000');
  eq('近期发布摘要', receipt.summary(), 'orders:paid · paid');
  const longReceipt = new pubSubMod.PublishReceipt('c', 'x'.repeat(100), 1, 't');
  eq('近期发布摘要截断', longReceipt.summary().endsWith('…'), true);
  const recent = pubSubMod.rememberPublish([receipt], longReceipt, 5);
  eq('新回执插在最前', recent[0], longReceipt);
  eq('旧回执保留', recent[1], receipt);
  eq('近期发布上限', pubSubMod.rememberPublish(recent, receipt, 2).length, 2);

  // 时间码：东八区偏移 -480，毫秒位保留
  eq('时间码格式', timeDisplayMod.formatClockMs(0, -480), '08:00:00.000');
  eq('时间码毫秒位', timeDisplayMod.formatClockMs(1234, 0), '00:00:01.234');
  // parsePushFrame 必须保留 pmessage 的命中模式（源码契约，模块依赖 @kit 无法在 Node 直接加载）
  const ecSrc = await readFile(
    join(ROOT, 'entry/src/main/ets/service/connection/ExclusiveCommand.ets'), 'utf8');
  ok('parsePushFrame 保留 pmessage 模式字段',
    ecSrc.includes('message.pattern = textOf(items[1])'));
  done();
}

// ---------------------------------------------------------------- Stream 工作台模型
{
  const done = group('Stream 工作台模型');
  const e1 = new streamMod.StreamEntry('1712345600000-0', [['event', 'created']]);
  const e2 = new streamMod.StreamEntry('1712345600001-0', [['event', 'paid'], ['amount', '128']]);
  eq('entry 字段数', e1.fieldCount(), 1);
  eq('entry 字段数两条', e2.fieldCount(), 2);
  eq('计数同源：两条 entry', streamMod.countEntries([e1, e2]), 2);
  eq('计数同源：空列表', streamMod.countEntries([]), 0);

  const xadd = streamMod.xaddCommand('stream:orders', [['event', 'created'], ['id', 'S1']]);
  eq('XADD 用服务端 ID', JSON.stringify(xadd),
    JSON.stringify(['XADD', 'stream:orders', '*', 'event', 'created', 'id', 'S1']));
  eq('XADD key 为空校验', streamMod.validateXadd('', [['a', 'b']]), '请填写 stream key');
  eq('XADD 无字段校验', streamMod.validateXadd('k', []), '请填写至少一个字段');
  eq('XADD 字段名为空校验', streamMod.validateXadd('k', [['', 'b']]), '字段名不能为空');
  eq('XADD 字段值为空校验', streamMod.validateXadd('k', [['a', '']]), '字段值不能为空');
  eq('XADD 合法', streamMod.validateXadd('k', [['a', 'b']]), '');
  eq('XACK 命令', JSON.stringify(streamMod.xackCommand('k', 'g', '1-0')),
    JSON.stringify(['XACK', 'k', 'g', '1-0']));

  const g = streamMod.groupFromPairs([['name', 'billing'], ['consumers', '2'], ['pending', '3'], ['lag', '5']]);
  eq('消费组名', g.name, 'billing');
  eq('消费组消费者数', g.consumers, 2);
  eq('消费组 pending', g.pending, 3);
  eq('消费组 lag', g.lag, 5);
  eq('消费组 lag 文本', g.lagText(), '5');
  const gNoLag = streamMod.groupFromPairs([['name', 'notify'], ['consumers', '1'], ['pending', '0']]);
  eq('lag 缺失记 -1', gNoLag.lag, -1);
  eq('lag 缺失展示未知而非零', gNoLag.lagText(), '未知');

  const pending = [e1, e2];
  const gAck = new streamMod.ConsumerGroup('g', 1, 2, 0);
  eq('确认存在条目', streamMod.ackPending(pending, gAck, '1712345600000-0'), true);
  eq('确认后 pending 列表剩一条', pending.length, 1);
  eq('确认后计数减一', gAck.pending, 1);
  eq('重复确认返回 false', streamMod.ackPending(pending, gAck, '1712345600000-0'), false);
  eq('重复确认计数不变', gAck.pending, 1);

  const p1 = new streamMod.PendingEntry('1712345600000-0', 'c1', 4200, 3);
  eq('pending 消费者', p1.consumer, 'c1');
  eq('pending 投递次数', p1.deliveries, 3);
  eq('pending 空闲秒', p1.idleText(), '4.2s');
  eq('pending 空闲分钟', new streamMod.PendingEntry('1-0', 'c1', 125000, 1).idleText(), '2m');
  eq('pending 空闲小时', new streamMod.PendingEntry('1-0', 'c1', 7200000, 1).idleText(), '2h');
  eq('pending 可被 XACK 移除', streamMod.ackPending([p1], gAck, p1.id), true);

  // 消费侧：命令生成、校验、轮询合并与认领
  eq('XGROUP CREATE 命令', JSON.stringify(streamMod.xgroupCreateCommand('k', 'g')),
    JSON.stringify(['XGROUP', 'CREATE', 'k', 'g', '0', 'MKSTREAM']));
  eq('XGROUP DESTROY 命令', JSON.stringify(streamMod.xgroupDestroyCommand('k', 'g')),
    JSON.stringify(['XGROUP', 'DESTROY', 'k', 'g']));
  eq('XREADGROUP 读新消息', JSON.stringify(
    streamMod.xreadGroupCommand('k', 'g', 'c1', 5, true)),
    JSON.stringify(['XREADGROUP', 'GROUP', 'g', 'c1', 'COUNT', '5', 'STREAMS', 'k', '>']));
  eq('XREADGROUP 读自身 pending', JSON.stringify(
    streamMod.xreadGroupCommand('k', 'g', 'c1', 0, false)),
    JSON.stringify(['XREADGROUP', 'GROUP', 'g', 'c1', 'COUNT',
      streamMod.STREAM_CONSUME_COUNT.toString(), 'STREAMS', 'k', '0']));
  eq('XCLAIM 命令', JSON.stringify(
    streamMod.xclaimCommand('k', 'g', 'c2', 10000, ['1-0', '2-0'])),
    JSON.stringify(['XCLAIM', 'k', 'g', 'c2', '10000', '1-0', '2-0']));
  eq('消费者名为空校验', streamMod.validateConsumerName('  '), '请填写消费者名称');
  eq('消费者名合法', streamMod.validateConsumerName('worker-1'), '');

  const oldE = new streamMod.StreamEntry('100-0', [['event', 'old']]);
  const mergeFresh = [new streamMod.StreamEntry('102-0', []), new streamMod.StreamEntry('101-0', [])];
  const merged = streamMod.mergeNewEntries([oldE], mergeFresh);
  eq('轮询合并新条目三条', merged.length, 3);
  eq('轮询合并保持 ID 倒序', merged[0].id + ',' + merged[1].id + ',' + merged[2].id,
    '102-0,101-0,100-0');
  eq('重复轮询不产生重复条目',
    streamMod.mergeNewEntries(merged, mergeFresh).length, 3);
  eq('无新条目时返回原数组引用',
    streamMod.mergeNewEntries(merged, []) === merged, true);
  const claimP = new streamMod.PendingEntry('102-0', 'c1', 30000, 1);
  eq('认领存在条目', streamMod.claimPending([claimP], '102-0', 'c2'), true);
  eq('认领后消费者更新', claimP.consumer, 'c2');
  eq('认领后投递次数加一', claimP.deliveries, 2);
  eq('认领后空闲归零', claimP.idleText(), '0ms');
  eq('认领不存在条目返回 false', streamMod.claimPending([claimP], '999-0', 'c2'), false);
  done();
}

// ---------------------------------------------------------------- 消息工作台接入契约
{
  const done = group('消息工作台接入契约');
  const indexSrc = await readFile(join(ROOT, 'entry/src/main/ets/pages/Index.ets'), 'utf8');
  const pane = await readFile(join(ROOT, 'entry/src/main/ets/view/PubSubPane.ets'), 'utf8');
  const detail = await readFile(join(ROOT, 'entry/src/main/ets/view/PubSubDetail.ets'), 'utf8');
  const floatSrc = await readFile(join(ROOT, 'entry/src/main/ets/view/FloatingInput.ets'), 'utf8');
  const exclusive = await readFile(
    join(ROOT, 'entry/src/main/ets/service/connection/ExclusiveSession.ets'), 'utf8');
  const icon = await readFile(join(ROOT, 'entry/src/main/ets/view/BroadcastIcon.ets'), 'utf8');

  ok('dock 顺序为连接→终端→订阅→设置',
    /new RailItem\('conns'[\s\S]{0,240}new RailItem\('terminal'[\s\S]{0,360}new RailItem\('pubsub'[\s\S]{0,360}new RailItem\('settings'/.test(indexSrc));
  ok('dock 入口由自绘广播图标渲染',
    /item\.id === 'pubsub'[\s\S]{0,160}BroadcastIcon\(\{ iconSize: size, active:/.test(
      await readFile(join(ROOT, 'entry/src/main/ets/view/ShellParts.ets'), 'utf8')));
  ok('订阅入口接好窄屏导航层',
    /id === 'pubsub'[\s\S]{0,320}this\.nav\.openWorkbench\(\)/.test(indexSrc) &&
    indexSrc.includes('this.nav.closeWorkbench()'));
  ok('结构化执行器传给工作台',
    /executeRaw: \(args: string\[\]\): Promise<RespValue> => this\.pubsubExecuteRaw\(args\)/.test(indexSrc));
  ok('主题与字号在工作台通用',
    /@StorageLink\(FONT_SCALE_KEY\)/.test(pane) && /scaledFont\(/.test(pane));

  ok('工作台按 3/2/1 栏分支渲染',
    /this\.columns === 3/.test(pane) && /this\.columns === 2/.test(pane) &&
    pane.includes('compactPublishBar()') && pane.includes('compactXaddBar()'));

  // 方案 C：key 选择器 + 工作区，key 总览进弹层
  ok('Stream 用顶部 key 选择器取代常驻 key 列',
    pane.includes('@Builder\n  keySelectorBar()') &&
    pane.includes('this.keySelectorBar()') &&
    /@State private keyPickerOpen: boolean = false/.test(pane) &&
    !pane.includes("Text('清单')"));
  ok('PC 并排时间线与消费组，手机/平板分段切换',
    /this\.timelineColumn\('100%'\)[\s\S]{0,120}this\.consumerGroupsColumn\('100%'\)/.test(pane) &&
    /this\.streamPane === 'timeline'/.test(pane) &&
    /this\.streamPane === 'groups'/.test(pane) &&
    /@State private streamPane: string = 'timeline'/.test(pane));
  ok('key 总览是按需打开的浮层且关闭时不拦截底层',
    pane.includes('@Builder\n  keyPickerOverlay()') &&
    pane.includes('this.keyPickerOverlay()') &&
    /if \(this\.keyPickerOpen\)/.test(pane) &&
    /\.hitTestBehavior\(HitTestMode\.Transparent\)/.test(pane) &&
    pane.includes("'stream key'") &&
    pane.includes('countEntries(this.entries) : info.len'));
  ok('消费组管理动作收进可展开面板',
    /@State private manageOpen: boolean = false/.test(pane) &&
    pane.includes('@Builder\n  consumerGroupsColumn(width: string)') &&
    /this\.manageOpen \? '收起' : '管理'/.test(pane) &&
    /onClick\(\(\) => this\.manageOpen = !this\.manageOpen\)/.test(pane));
  ok('pending 只在选中的组卡内就近展开',
    /this\.selectedGroup === g\.name && this\.pending\.length > 0/.test(pane) &&
    /ForEach\(this\.pending, \(p: PendingEntry\)/.test(pane));
  ok('频道状态跨模式切换保留',
    pane.includes('this.mode = MODE_CHANNEL') && pane.includes('this.mode = MODE_STREAM') &&
    /@State private mode: string = MODE_CHANNEL/.test(pane));
  ok('订阅集合与消息过滤走纯模型',
    pane.includes('filterMessages(this.msgs') &&
    /private readonly subs: SubscriptionSet = new SubscriptionSet\(\)/.test(exclusive));
  ok('消息流按最新位置自动跟随',
    pane.includes('this.messageScroller.scrollToIndex(0, false)') &&
    pane.includes('private resumeFollow()'));
  ok('近期发布与回执落地',
    pane.includes('rememberPublish(this.recentPublishes') &&
    pane.includes('this.publishedColumn(\'100%\')'));
  ok('详情按原始下标定位',
    /this\.msgs\.indexOf\(m\)/.test(pane) && /DetailTarget\.forMessage\(m, index\)/.test(pane));

  // 未读角标：计数判定、累加、两处清零、文案与 PC 不显示
  {
    const doneUnread = group('消息未读角标');
    const scu = pubSubMod.shouldCountUnread;
    const MSG = pubSubMod.CHANNEL_PANE_MESSAGES;
    const CH = pubSubMod.WORKBENCH_MODE_CHANNEL;
    const ST = 'stream';
    eq('PC 三栏不计数', scu(3, 'subs', CH), false);
    eq('PC 三栏消息分段也不计数', scu(3, MSG, CH), false);
    eq('双栏订阅分段计数', scu(2, 'subs', CH), true);
    eq('单栏订阅分段计数', scu(1, 'subs', CH), true);
    eq('频道消息分段不计数', scu(2, MSG, CH), false);
    eq('Stream 模式订阅分段计数', scu(2, 'subs', ST), true);
    eq('Stream 模式消息分段计数', scu(2, MSG, ST), true);
    eq('未读为零无角标', pubSubMod.unreadTabLabel(0), '消息');
    eq('未读大于零带数字', pubSubMod.unreadTabLabel(3), '消息 (3)');
    ok('工作台持有未读状态', /@State private unreadCount: number = 0/.test(pane));
    ok('收消息按判定累加未读',
      /shouldCountUnread\(this\.columns, this\.channelPane, this\.mode\)\) \{\s*this\.unreadCount \+= 1/.test(pane));
    ok('切到消息分段清零未读',
      /private openMessages\(\): void \{\s*this\.channelPane = CHANNEL_PANE_MESSAGES;\s*this\.unreadCount = 0;/.test(pane));
    ok('两处分段都走 openMessages',
      (pane.match(/\.onClick\(\(\) => this\.openMessages\(\)\)/g) || []).length === 2);
    ok('清空消息流同时清零未读',
      /private clearMessages\(\): void \{[\s\S]{0,120}this\.msgs = \[\];\s*this\.unreadCount = 0/.test(pane));
    ok('两处分段用角标文案',
      (pane.match(/Text\(unreadTabLabel\(this\.unreadCount\)\)/g) || []).length === 2);
    doneUnread();
  }

  // 工作台修复：浮层自适应/dock 避让、切库 Stream 重扫、换连接重建、图标定稿
  {
    const doneRefine = group('工作台浮层与刷新边界');
    const indexSrc = await readFile(join(ROOT, 'entry/src/main/ets/pages/Index.ets'), 'utf8');
    const pane = await readFile(join(ROOT, 'entry/src/main/ets/view/PubSubPane.ets'), 'utf8');
    const detail = await readFile(join(ROOT, 'entry/src/main/ets/view/PubSubDetail.ets'), 'utf8');
    const icon = await readFile(join(ROOT, 'entry/src/main/ets/view/BroadcastIcon.ets'), 'utf8');

    // 纯判定函数：抽屉高度与两个刷新边界
    eq('抽屉高度按视口减 dock 让位减留白',
      pubSubMod.capDrawerHeight(800, 60), 800 - 60 - pubSubMod.DRAWER_TOP_INSET);
    eq('抽屉高度 dock 让位归零时抬满',
      pubSubMod.capDrawerHeight(800, 0), 800 - pubSubMod.DRAWER_TOP_INSET);
    eq('抽屉高度不为负', pubSubMod.capDrawerHeight(40, 60), 0);
    eq('同库不重扫', pubSubMod.shouldRescanStream(2, 2), false);
    eq('异库才重扫', pubSubMod.shouldRescanStream(0, 3), true);
    eq('同连接不重建', pubSubMod.shouldRebuildSession('tcp|h|6379', 'tcp|h|6379'), false);
    eq('异连接重建', pubSubMod.shouldRebuildSession('tcp|h|6379', 'tcp|h2|6379'), true);
    eq('空连接键不重建', pubSubMod.shouldRebuildSession('', 'tcp|h|6379'), false);
    eq('新键为空不重建', pubSubMod.shouldRebuildSession('tcp|h|6379', ''), false);

    // 浮层：内容自适应 + bottomInset 避让，不再固定百分比
    ok('详情卡按 capDrawerHeight 封顶不再写死 92%',
      /constraintSize\(\{[\s\S]{0,120}maxHeight: this\.drawerMaxH\(\)/.test(detail) &&
      !detail.includes("maxHeight: '92%'") &&
      /drawerMaxH\(\): number \{\s*return capDrawerHeight\(this\.viewportH, this\.bottomInset\)/.test(detail));
    ok('详情内容区去 layoutWeight 改滚动封顶',
      /\.constraintSize\(\{ maxHeight: Math\.max\(DETAIL_CONTENT_MIN_H,[\s\S]{0,120}drawerMaxH\(\) - DETAIL_CHROME_H\) \}\)/.test(detail) &&
      !/\.layoutWeight\(1\)\s*\.width\('100%'\)\s*\.backgroundColor\(\$r\('app\.color\.bg_code'\)\)/.test(detail));
    ok('详情水平居中、底边由 bottomInset 封顶而非贴底',
      /Stack\(\{ alignContent: Alignment\.Center \}\)/.test(detail) &&
      /\.margin\(\{ bottom: centeredOverlayBottomMargin\(this\.bottomInset\) \}\)/.test(detail) &&
      /@Prop bottomInset: number = 0/.test(detail));
    ok('key 选择浮层封顶且水平居中（让位由 capDrawerHeight 内算）',
      /\.constraintSize\(\{ maxWidth: 'calc\(100% - 32vp\)', maxHeight: this\.drawerMaxH\(\) \}\)/.test(pane) &&
      /keyPickerOverlay\(\)[\s\S]{0,80}Stack\(\{ alignContent: Alignment\.Center \}\)/.test(pane) &&
      /drawerMaxH\(\): number \{\s*return capDrawerHeight\(this\.viewportH, this\.bottomInset\)/.test(pane));

    // 切库：Stream 重扫、消息不碰
    ok('库号与连接键经 @Watch 绑定',
      /@Prop @Watch\('onDbChanged'\) private currentDb/.test(pane) &&
      /@Prop @Watch\('onConnectionChanged'\) private connectionKey/.test(pane));
    ok('Index 传入当前库与连接键',
      /currentDb: this\.currentDb,/.test(indexSrc) &&
      /connectionKey: this\.pubsubConnectionKey\(\),/.test(indexSrc));
    ok('切库判定走纯函数且清空全部 Stream 状态',
      /private onDbChanged\(\): void \{[\s\S]{0,200}shouldRescanStream\(this\.appliedDb, this\.currentDb\)/.test(pane) &&
      /this\.streamKeys = \[\];[\s\S]{0,200}this\.entries = \[\];[\s\S]{0,120}this\.groups = \[\];[\s\S]{0,120}this\.pending = \[\];/.test(pane) &&
      /this\.currentKey = '';[\s\S]{0,80}this\.selectedGroup = '';/.test(pane));
    ok('切库回调不触碰消息与未读',
      /private onDbChanged\(\): void \{[\s\S]{0,700}\n  \}/.test(pane) &&
      !/private onDbChanged\(\): void \{[\s\S]{0,700}this\.msgs\s*=/.test(pane) &&
      !/private onDbChanged\(\): void \{[\s\S]{0,700}this\.unreadCount\s*=/.test(pane));

    // 换连接：顺序、在途推送拦截、重建
    ok('换连接判定走纯函数',
      /private onConnectionChanged\(\): void \{[\s\S]{0,200}shouldRebuildSession\(this\.appliedConn, this\.connectionKey\)/.test(pane));
    ok('换连接先停轮询再关会话再清数据',
      /this\.stopPolling\(\);\s*this\.listening = false;[\s\S]{0,220}this\.session\.close\(\);/.test(pane));
    ok('换连接清空消息未读与 Stream',
      /this\.msgs = \[\];\s*this\.subs = \[\];\s*this\.unreadCount = 0;\s*this\.streamKeys = \[\]/.test(pane));
    ok('换连接挡住在途推送后恢复订阅',
      /private onRichMessage = \(m: PubMessage\): void => \{\s*if \(!this\.listening\) \{\s*return;\s*\}/.test(pane) &&
      /this\.listening = true;\s*if \(this\.connected\) \{\s*\/\/[\s\S]{0,120}this\.maybeRestore\(\)/.test(pane));
    ok('连接键由拓扑与 host port 组成且不含库号',
      /private pubsubConnectionKey\(\): string \{[\s\S]{0,240}profile\.topology \+ '\|' \+ profile\.host \+ '\|' \+ profile\.port\.toString\(\)/.test(indexSrc) &&
      !/private pubsubConnectionKey\(\): string \{[\s\S]{0,240}currentDb/.test(indexSrc));

    // 图标：自绘 Shape/Path 在 17vp 画布糊成小点，改用系统矢量符号
    ok('图标用系统符号 dot_radiowaves_left_and_right（中心点+双侧波纹）',
      /SymbolGlyph\(\$r\('sys\.symbol\.dot_radiowaves_left_and_right'\)\)/.test(icon) &&
      !icon.includes('.commands(') && !icon.includes('Shape()'));
    ok('图标字号按传入尺寸加 2vp 并随全局倍率微调（与齿轮同款视觉重量）',
      /\.fontSize\(scaledFont\(this\.iconSize \+ 2, this\.fontScale\)\)/.test(icon) &&
      /@StorageLink\(FONT_SCALE_KEY\)/.test(icon));
    doneRefine();
  }

  // ---------------------------------------------------------------- 订阅持久化与恢复
  {
    const donePersist = group('订阅持久化与恢复');
    const pane = await readFile(join(ROOT, 'entry/src/main/ets/view/PubSubPane.ets'), 'utf8');
    const store = await readFile(join(ROOT, 'entry/src/main/ets/storage/SubscriptionStore.ets'), 'utf8');
    const model = await readFile(join(ROOT, 'entry/src/main/ets/shell/PubSubModel.ets'), 'utf8');

    // 纯逻辑：序列化往返、两类订阅、去重、含特殊字符、损坏回退
    const exact = new pubSubMod.Subscription('exact', 'news');
    const pattern = new pubSubMod.Subscription('pattern', 'order:*');
    const roundTrip = pubSubMod.parseSubscriptions(pubSubMod.serializeSubscriptions([exact, pattern]));
    eq('订阅序列化往返条数', roundTrip.length, 2);
    eq('订阅往返保留精确频道', roundTrip[0].name, 'news');
    eq('订阅往返保留 kind', roundTrip[0].kind, 'exact');
    eq('订阅往返保留模式', roundTrip[1].name, 'order:*');
    eq('订阅往返保留模式 kind', roundTrip[1].kind, 'pattern');
    const dup = pubSubMod.parseSubscriptions(
      pubSubMod.serializeSubscriptions([exact, exact, pattern]));
    eq('订阅序列化去重', dup.length, 2);
    const tricky = new pubSubMod.Subscription('exact', 'a"b\\c:d,e');
    eq('特殊字符频道名往返', pubSubMod.parseSubscriptions(
      pubSubMod.serializeSubscriptions([tricky]))[0].name, 'a"b\\c:d,e');
    eq('坏 kind 被过滤', pubSubMod.parseSubscriptions(
      pubSubMod.serializeSubscriptions([new pubSubMod.Subscription('bogus', 'x')])).length, 0);
    eq('空名被过滤', pubSubMod.parseSubscriptions(
      pubSubMod.serializeSubscriptions([new pubSubMod.Subscription('exact', '')])).length, 0);
    eq('空串回退空集合', pubSubMod.parseSubscriptions('').length, 0);
    eq('坏 JSON 回退空集合', pubSubMod.parseSubscriptions('{not json').length, 0);
    eq('版本不符回退空集合', pubSubMod.parseSubscriptions('{"version":99,"items":[]}').length, 0);
    eq('缺字段回退空集合', pubSubMod.parseSubscriptions('{"version":1}').length, 0);

    // 存储层：独立文档、按连接键、单例、容错
    ok('订阅存储用独立 preferences 文档',
      /const STORE_NAME: string = 'redis_easy_pubsub_subs'/.test(store));
    ok('订阅存储按连接键读写',
      /static async load\(context: common\.UIAbilityContext, key: string\)/.test(store) &&
      /static async save\(context: common\.UIAbilityContext, key: string,\s*subs: Subscription\[\]\)/.test(store) &&
      /store\.getSync\(key, ''\)/.test(store) && /store\.putSync\(key, serializeSubscriptions\(subs\)\)/.test(store));
    ok('订阅存储单例 Preferences 实例',
      /private static instance: preferences\.Preferences \| null = null/.test(store) &&
      /if \(SubscriptionStore\.instance === null\)/.test(store));
    ok('订阅存储读取失败回退空',
      /catch \(err\) \{[\s\S]{0,160}return \[\];/.test(store));
    ok('空连接键不读写',
      /if \(key\.length === 0\) \{\s*return \[\];/.test(store) &&
      /if \(key\.length === 0\) \{\s*return;\s*\}/.test(store));

    // 落盘时机：订阅成功后、退订成功后
    ok('订阅成功后立即落盘',
      /if \(added\) \{\s*this\.persistSubs\(\);\s*\}/.test(pane));
    ok('退订成功后立即落盘',
      /this\.subs = (this\.engineSubs\.all\(\)|this\.session\.subscriptions\(\));[\s\S]{0,80}this\.persistSubs\(\);/.test(pane));
    ok('落盘写失败不影响内存订阅',
      /SubscriptionStore\.save\(context, this\.connectionKey, this\.subs\)\s*\.catch\(/.test(pane));

    // 恢复入口：connected @Watch + 判重 + 两个入口 + 首次键到达兜底
    ok('connected 加 Watch 监听',
      /@Prop @Watch\('onConnectedChanged'\) private connected: boolean = false/.test(pane));
    ok('恢复入口判重并防重入',
      /private maybeRestore\(\): void \{[\s\S]{0,300}this\.restoredForConn === this\.connectionKey \|\| this\.restoring/.test(pane));
    ok('两个恢复入口都接 maybeRestore',
      /this\.measureViewport\(\);[\s\S]{0,300}this\.maybeRestore\(\);/.test(pane) &&
      /private onConnectedChanged\(\): void \{[\s\S]{0,120}if \(this\.connected\) \{\s*this\.maybeRestore\(\);/.test(pane));
    ok('首次连接键晚到也触发恢复',
      /this\.appliedConn\.length === 0 && this\.connectionKey\.length > 0[\s\S]{0,120}this\.maybeRestore\(\)/.test(pane));

    // 恢复顺序：读意图 → 建会话 → 批量订阅 → 刷新列表 → 置状态
    ok('恢复先读持久化意图',
      /private async restoreSubscriptions\(\): Promise<void> \{[\s\S]{0,320}SubscriptionStore\.load\(context, key\)/.test(pane));
    ok('恢复按集合逐条重发订阅命令',
      /await this\.ensureSession\(\);[\s\S]{0,900}(this\.session!\.addPattern\(s\.name\)|cjSubSubscribeValue\()/.test(pane));
    ok('恢复完成后刷新列表置状态',
      /this\.subs = [^;]+;\s*this\.restoredForConn = key;\s*this\.subStatus = '已恢复 '/.test(pane));
    ok('恢复期间挡在途推送',
      /this\.listening = false;\s*this\.subStatus = '正在恢复订阅…'/.test(pane));
    ok('换连接作废旧恢复任务',
      /this\.restoreSeq \+= 1;\s*this\.restoring = false;\s*this\.restoredForConn = ''/.test(pane));
    ok('恢复任务用序号丢弃在途结果',
      /if \(seq !== this\.restoreSeq\) \{\s*return;\s*\}/.test(pane));
    ok('恢复失败可见且保留意图可重试',
      /this\.subStatus = '订阅恢复失败：' \+ \(err as Error\)\.message/.test(pane) &&
      /失败不置 restoredForConn、不清持久化集合/.test(pane));
    ok('恢复期间不声称已连接',
      /this\.subStatus = '正在恢复订阅…'/.test(pane) &&
      !/restoreSubscriptions[\s\S]{0,200}subStatus = '订阅连接已建立'/.test(pane));
    ok('持久化函数定义于 shell 层可测',
      /export function serializeSubscriptions/.test(model) &&
      /export function parseSubscriptions/.test(model) &&
      typeof pubSubMod.serializeSubscriptions === 'function' &&
      typeof pubSubMod.parseSubscriptions === 'function');

    // 切库不干预订阅存储
    ok('切库回调不触发订阅落盘或恢复',
      /private onDbChanged\(\): void \{[\s\S]{0,700}\n  \}/.test(pane) &&
      !/private onDbChanged\(\): void \{[\s\S]{0,700}this\.persistSubs\(\)/.test(pane) &&
      !/private onDbChanged\(\): void \{[\s\S]{0,700}maybeRestore\(\)/.test(pane));
    donePersist();
  }

  ok('Stream key 列表与同源计数',
    pane.includes('this.loadStreamKeys()') && pane.includes('this.syncKeyInfo(name') &&
    /info\.name === this\.currentKey[\s\S]{0,80}countEntries\(this\.entries\)/.test(pane));
  ok('Stream 时间线支持历史回放',
    /XREVRANGE[\s\S]{0,40}'\(' \+ lastId/.test(pane) && pane.includes('private async loadOlder()'));
  ok('Stream 命令链完整',
    pane.includes("'XINFO', 'GROUPS'") && pane.includes("'XPENDING'") &&
    pane.includes('xaddCommand(') && pane.includes('xackCommand(') &&
    streamMod.xaddCommand('k', [['a', 'b']])[0] === 'XADD' &&
    streamMod.xackCommand('k', 'g', '1-0')[0] === 'XACK');
  ok('pending 显示消费者与空闲时长',
    /new PendingEntry\(textOf\(cells\[0\]\), textOf\(cells\[1\]\)/.test(pane) &&
    pane.includes('p.idleText()'));
  ok('XACK 成功后刷新两处状态',
    pane.includes('ackPending(this.pending, group, id)') &&
    pane.includes('this.pending = this.pending.slice()') &&
    pane.includes('this.groups = this.groups.slice()'));
  ok('XACK 替换消费组对象以触发计数重渲染',
    /ackPending\(this\.pending, group, id\)\)[\s\S]{0,400}this\.groups\[groupIndex\] = new ConsumerGroup\(/.test(pane));
  ok('消费组卡 key 覆盖计数变化',
    /\(g: ConsumerGroup\) => g\.name \+ ':' \+ g\.consumers\.toString\(\) \+ ':' \+\s*g\.pending\.toString\(\)/.test(pane));

  ok('详情目标变化即重置展开状态',
    /@Prop @Watch\('onTargetChanged'\) target/.test(detail) &&
    detail.includes('this.expandedFields = []'));
  ok('详情有 JSON/YAML 词法着色',
    detail.includes('syntaxTokens(this.bodyText()') &&
    detail.includes('@Builder\n  fieldTable()'));
  ok('详情支持复制、Escape 与遮罩关闭',
    detail.includes('pasteboard.createData') &&
    detail.includes('event.keyCode === KEY_ESCAPE') &&
    detail.includes('overlay_mask'));
  ok('手机抽屉按视口封顶且无淡入动画',
    /maxHeight: this\.drawerMaxH\(\)/.test(detail) && !detail.includes('opacity('));
  ok('浮层关闭时不拦截底层点击',
    /\.hitTestBehavior\(HitTestMode\.Transparent\)/.test(detail));

  // 风格统一：浮动标签与标准控件（与其他界面同一套 FloatingInput / UiMetrics）
  ok('工作台输入全部使用浮动标签',
    /import \{ FloatingInput \} from '\.\/FloatingInput'/.test(pane) &&
    !/TextInput\(\{/.test(pane) && !/TextArea\(\{/.test(pane) &&
    (pane.match(/FloatingInput\(\{/g) || []).length >= 9 &&
    /label: '目标频道'/.test(pane) && /label: '消息内容', multiline: true/.test(pane));
  ok('多行浮动标签沿用单行同一套标签动画与描边',
    /@Prop multiline: boolean = false/.test(floatSrc) &&
    /@Prop fieldHeight: number = 120/.test(floatSrc) &&
    /if \(this\.multiline\) \{[\s\S]{0,80}TextArea\(\{ text: this\.value, placeholder: '' \}\)/.test(floatSrc));
  ok('按钮用标准 Button 与 UiMetrics 度量',
    !/Text\('发布'\)[\s\S]{0,200}backgroundColor/.test(pane) &&
    /Button\('发布'\)/.test(pane) && /Button\('追加'\)/.test(pane) &&
    /\.height\(CONTROL_H\)/.test(pane) && /\.borderRadius\(RADIUS_CONTROL\)/.test(pane));
  ok('XADD 主按钮与发布按钮共用同一强调色',
    (pane.match(/\.backgroundColor\(\$r\('app\.color\.accent'\)\)/g) || []).length >= 2 &&
    !/Button\('追加'\)[\s\S]{0,220}backgroundColor\(\$r\('app\.color\.type_stream'\)\)/.test(pane));
  ok('模式切换为方形 surface step 而非胶囊',
    !/borderRadius\(GlassTokens\.radiusPill\(\)\)/.test(pane) &&
    /\.borderRadius\(RADIUS_CONTROL\)/.test(pane) &&
    /mode === MODE_CHANNEL \? 1 : 0/.test(pane));

  // 定时跟随：轮询定时器、合并去重、离开时释放
  ok('实时跟随用定时轮询而非手动重载',
    /private pollTimer: number = -1/.test(pane) &&
    /setInterval\(/.test(pane) && /STREAM_POLL_MS/.test(pane) &&
    pane.includes('private async pollNewEntries()') &&
    pane.includes('mergeNewEntries(this.entries, incoming)'));
  ok('跟随状态显式标注为定时跟随而不是实时',
    pane.includes("this.streamLive ? '定时跟随' : '回放'") &&
    !pane.includes("this.streamLive ? '实时' : '回放'"));
  ok('轮询在回放/切模式/离开页面时释放',
    pane.includes('private stopPolling()') &&
    pane.includes('clearInterval(this.pollTimer)') &&
    /toggleStreamLive\(\)[\s\S]{0,320}this\.stopPolling\(\)/.test(pane) &&
    /aboutToDisappear\(\): void \{[\s\S]{0,60}this\.stopPolling\(\)/.test(pane));
  ok('轮询跳过 busy 与未连接以免抢主会话',
    /this\.mode !== MODE_STREAM \|\| !this\.streamLive \|\| this\.busy/.test(pane));

  // 消费侧：建组/删组/读消息/认领都接到 UI
  ok('消费组管理命令接入工作台',
    pane.includes('xgroupCreateCommand(') && pane.includes('xgroupDestroyCommand(') &&
    pane.includes('private async createGroup()') && pane.includes('private async destroyGroup('));
  ok('XREADGROUP 消费与 XCLAIM 认领接入工作台',
    pane.includes('xreadGroupCommand(') && pane.includes('xclaimCommand(') &&
    pane.includes('private async consume(') && pane.includes('private async claim(') &&
    /label: '消费者'/.test(pane) && /onClick\(\(\) => this\.consume\(true\)\)/.test(pane));
  ok('XREADGROUP 兼容 RESP3 map 回复',
    pane.includes('private streamReadPairs(') &&
    /reply instanceof RespMap \? mapEntriesOf\(reply\) : itemsOf\(reply\)/.test(pane) &&
    pane.includes('return pairsOf(flat);') &&
    pane.includes('this.streamReadPairs(reply)'));
  ok('消费侧命令名与参数正确',
    streamMod.xgroupCreateCommand('k', 'g')[0] === 'XGROUP' &&
    streamMod.xreadGroupCommand('k', 'g', 'c', 5, true)[0] === 'XREADGROUP' &&
    streamMod.xclaimCommand('k', 'g', 'c', 10000, ['1-0'])[0] === 'XCLAIM');

  ok('工作台无硬编码色值', !/#[0-9A-Fa-f]{3,8}/.test(pane + detail));

  ok('订阅连接不自动重连且关闭时清空',
    exclusive.includes('target.autoReconnect = false') &&
    exclusive.includes('this.subs.clear()') && exclusive.includes('await this.conn.close()'));
  ok('广播图标是系统矢量符号（中心点+双侧波纹，无自绘 Path）',
    icon.includes("sys.symbol.dot_radiowaves_left_and_right") &&
    (icon.match(/\.commands\('/g) || []).length === 0 &&
    !icon.includes('RSS'));
  done();
}

// ---------------------------------------------------------------- UI 一致性（图标/面板/分段/XADD 表单）
{
  const done = group('订阅工作台 UI 一致性');
  const pane = await readFile(join(ROOT, 'entry/src/main/ets/view/PubSubPane.ets'), 'utf8');
  const icon = await readFile(join(ROOT, 'entry/src/main/ets/view/BroadcastIcon.ets'), 'utf8');
  const indexSrc = await readFile(join(ROOT, 'entry/src/main/ets/pages/Index.ets'), 'utf8');
  const sheet = await readFile(join(ROOT, 'entry/src/main/ets/view/XaddSheet.ets'), 'utf8');

  // ---- 纯函数：多对字段组装 ----
  eq('新增字段对为空',
    JSON.stringify(streamMod.nextFieldPair()), JSON.stringify({ field: '', value: '' }));
  eq('多对字段按输入顺序组装',
    JSON.stringify(streamMod.fieldPairsToArgs([
      { field: 'event', value: 'shipped' },
      { field: 'amount', value: '126.00' },
      { field: 'tag', value: 'fast' }
    ])),
    JSON.stringify([['event', 'shipped'], ['amount', '126.00'], ['tag', 'fast']]));
  eq('空行被过滤',
    JSON.stringify(streamMod.fieldPairsToArgs([
      { field: 'a', value: '1' },
      { field: '', value: '' },
      { field: 'b', value: '2' }
    ])),
    JSON.stringify([['a', '1'], ['b', '2']]));
  eq('半空行保留交给校验',
    JSON.stringify(streamMod.fieldPairsToArgs([{ field: 'a', value: '' }])),
    JSON.stringify([['a', '']]));
  eq('删除指定下标的字段对',
    JSON.stringify(streamMod.filterFieldPairs([
      { field: 'a', value: '1' }, { field: 'b', value: '2' }, { field: 'c', value: '3' }
    ], 1)),
    JSON.stringify([{ field: 'a', value: '1' }, { field: 'c', value: '3' }]));
  eq('删除越界下标原样返回',
    JSON.stringify(streamMod.filterFieldPairs([{ field: 'a', value: '1' }], 5)),
    JSON.stringify([{ field: 'a', value: '1' }]));
  eq('XADD 命令含多对字段与服务端 ID',
    JSON.stringify(streamMod.xaddCommand('orders', [['f1', 'v1'], ['f2', 'v2'], ['f3', 'v3']])),
    JSON.stringify(['XADD', 'orders', '*', 'f1', 'v1', 'f2', 'v2', 'f3', 'v3']));

  // ---- 图标：系统矢量符号，任意尺寸清晰 ----
  ok('图标改用系统符号（不再自绘描边弧线）',
    icon.includes('SymbolGlyph') && icon.includes('sys.symbol.dot_radiowaves_left_and_right') &&
    !icon.includes('.strokeWidth('));
  ok('图标默认尺寸对齐 dock 的 17vp',
    /@Prop iconSize: number = 17/.test(icon));
  ok('图标颜色随激活态切 accent / text_secondary',
    /this\.active \? \$r\('app\.color\.accent'\) : \$r\('app\.color\.text_secondary'\)/.test(icon) &&
    /text_tertiary/.test(icon) === false);

  // ---- key 面板：居中、封顶滚动、避让 dock ----
  ok('key 面板改水平居中（不再贴底）',
    /keyPickerOverlay\(\)[\s\S]{0,80}Stack\(\{ alignContent: Alignment\.Center \}\)/.test(pane));
  ok('key 面板宽度封顶且圆角统一',
    /\.constraintSize\(\{ maxWidth: 'calc\(100% - 32vp\)', maxHeight: this\.drawerMaxH\(\) \}\)/.test(pane) &&
    /\.borderRadius\(12\)/.test(pane));
  ok('key 列表封顶滚动',
    /\.constraintSize\(\{ maxHeight: Math\.max\(80, this\.drawerMaxH\(\) - 160\) \}\)[\s\S]{0,60}\.scrollBar\(BarState\.Auto\)/.test(pane));

  // ---- 分段控件：连接页与订阅页一致 ----
  ok('连接页分段控件无滑动垫/200vp 轨道',
    !indexSrc.includes('syncSubIndicator') && !indexSrc.includes('subIndX') &&
    !indexSrc.includes('subTabsWidth') && !indexSrc.includes('subRowW'));
  ok('连接页 pill 选中态对齐订阅页 token',
    /\.borderRadius\(RADIUS_CONTROL\)/.test(indexSrc) &&
    /this\.connTab === target \? 1 : 0/.test(indexSrc) &&
    /\$r\('app\.color\.bg_surface_tertiary'\)/.test(indexSrc));

  // ---- XADD 弹层：三端统一、无单对残留 ----
  ok('追加入口改为拉起弹层，无单对字段状态',
    !/xaddField|xaddValue/.test(pane) &&
    /openXaddSheet\(\)/.test(pane) &&
    /xaddSheetOpen/.test(pane));
  ok('弹层提交把多对字段交给 xadd 下发',
    /onSubmit: \(key: string, fields: string\[\]\[\]\): void => \{[\s\S]{0,80}this\.xadd\(key, fields\)/.test(pane));
  ok('XaddSheet 用 ModalCard 外壳并支持增删字段对',
    /ModalCard\(\{/.test(sheet) &&
    /addField\(\)/.test(sheet) && /removeField\(index/.test(sheet) &&
    /FloatingInput/.test(sheet));
  ok('XaddSheet 显式写回字段对并回传 fields（不在 ForEach 里用数组下标双向绑定）',
    !/\$fieldNames|\$fieldValues/.test(sheet) &&
    /updateField\(index/.test(sheet) &&
    /TextInput\(\{ text: this\.fieldNames\[index\]/.test(sheet) &&
    /TextInput\(\{ text: this\.fieldValues\[index\]/.test(sheet) &&
    /this\.onSubmit\(this\.keyText, fields\)/.test(sheet));
  done();
}

// ---------------------------------------------------------------- 消息详情词法着色
{
  const done = group('消息详情词法着色');
  const plain = syntaxMod.syntaxTokens('hello world', 'raw');
  eq('普通文本只有一段', plain.length, 1);
  eq('普通文本类型', plain[0].kind, syntaxMod.SYN_PLAIN);
  eq('普通文本不丢字', plain.map((t) => t.text).join(''), 'hello world');

  const jsonText = JSON.stringify({ name: 'reddy', count: 2, ok: true }, null, 2);
  const jsonTokens = syntaxMod.tokenizeJson(jsonText);
  ok('JSON 分出键', jsonTokens.some((t) => t.kind === syntaxMod.SYN_KEY));
  ok('JSON 分出字符串', jsonTokens.some((t) => t.kind === syntaxMod.SYN_STRING));
  ok('JSON 分出数字', jsonTokens.some((t) => t.kind === syntaxMod.SYN_NUMBER));
  ok('JSON 分出布尔', jsonTokens.some((t) => t.kind === syntaxMod.SYN_BOOLEAN));
  eq('JSON 分段拼回原文', jsonTokens.map((t) => t.text).join(''), jsonText);

  const yamlText = 'name: reddy\nreplicas: 2\nenabled: true\nhosts:\n  - node-a\n  - node-b\n';
  const yamlTokens = syntaxMod.tokenizeYaml(yamlText);
  ok('YAML 分出键', yamlTokens.some((t) => t.kind === syntaxMod.SYN_KEY));
  ok('YAML 分出数字', yamlTokens.some((t) => t.kind === syntaxMod.SYN_NUMBER));
  ok('YAML 分出布尔', yamlTokens.some((t) => t.kind === syntaxMod.SYN_BOOLEAN));
  ok('YAML 分出列表项', yamlTokens.some((t) => t.kind === syntaxMod.SYN_LIST));
  eq('YAML 分段拼回原文', yamlTokens.map((t) => t.text).join(''), yamlText);
  eq('未知格式不误着色', syntaxMod.syntaxTokens('a: 1', 'raw')[0].kind, syntaxMod.SYN_PLAIN);
  done();
}

// ---------------------------------------------------------------- 全局操作反馈与弹窗居中
{
  const done = group('全局操作反馈与弹窗居中');
  const etsDir = join(ROOT, 'entry/src/main/ets');
  const readEts = (rel) => readFile(join(etsDir, rel), 'utf8');
  const indexSrc = await readEts('pages/Index.ets');
  const connSrc = await readEts('view/ConnPane.ets');
  const keySrc = await readEts('view/KeyPane.ets');
  const valuePaneSrc = await readEts('view/ValuePane.ets');
  const valueOverlaySrc = await readEts('view/ValueOverlay.ets');
  const settingsSrc = await readEts('view/SettingsPane.ets');
  const logSrc = await readEts('view/LogView.ets');
  const diagSrc = await readEts('view/DiagPane.ets');
  const detailSrc = await readEts('view/PubSubDetail.ets');
  const paneSrc = await readEts('view/PubSubPane.ets');
  const consoleSrc = await readEts('view/ConsolePane.ets');
  const frameSrc = await readEts('view/OverlayFrame.ets');
  const toastSrc = await readEts('view/ActionToast.ets');
  const metricsSrc = await readEts('view/UiMetrics.ets');

  for (const fn of ['toastDone', 'toastFail', 'notifyAction']) {
    ok(`ActionToast 导出 ${fn}`, new RegExp(`export function ${fn}\\b`).test(toastSrc));
  }
  ok('toast 调用全部收敛到 ActionToast',
    (toastSrc.match(/promptAction\.showToast\(/g) ?? []).length === 2 &&
    !/toastDone|toastFail/.test(consoleSrc));

  const feedbackFiles = [
    ['pages/Index.ets', indexSrc], ['view/ConnPane.ets', connSrc],
    ['view/KeyPane.ets', keySrc], ['view/ValuePane.ets', valuePaneSrc],
    ['view/ValueOverlay.ets', valueOverlaySrc], ['view/SettingsPane.ets', settingsSrc],
    ['view/LogView.ets', logSrc], ['view/DiagPane.ets', diagSrc],
    ['view/PubSubDetail.ets', detailSrc], ['view/PubSubPane.ets', paneSrc]
  ];
  for (const [name, src] of feedbackFiles) {
    ok(`${name} 使用统一反馈出口`,
      /from '\.\.\/view\/ActionToast'|from '\.\/ActionToast'/.test(src) &&
      /toastDone\(|toastFail\(|notifyAction\(/.test(src));
  }
  ok('终端页保持无 toast',
    !/ActionToast/.test(consoleSrc) && !/showToast|toastDone|toastFail/.test(consoleSrc));

  ok('连接与文件夹增删改都有反馈',
    /已新建连接 /.test(indexSrc) && /已保存连接 /.test(indexSrc) &&
    /已删除连接 /.test(indexSrc) && /已新建文件夹 /.test(indexSrc) &&
    /已重命名为 /.test(indexSrc) && /已删除文件夹/.test(indexSrc));
  ok('键与值增删改都有反馈',
    /toastDone\('已删除 ' \+ key\)/.test(indexSrc) &&
    /toastDone\(feedback\)/.test(indexSrc) && /toastFail\(feedback\)/.test(indexSrc));
  ok('订阅与 Stream 增删改都有反馈',
    /toastDone\(this\.subStatus\)/.test(paneSrc) &&
    /toastDone\(this\.receipt\)/.test(paneSrc) &&
    /toastDone\('已清空消息'\)/.test(paneSrc) &&
    /toastDone\(this\.streamStatus\)/.test(paneSrc) &&
    /toastDone\(this\.consumeStatus\)/.test(paneSrc));
  ok('日志清空与设置编辑都有反馈',
    /toastDone\('已清空日志'\)/.test(logSrc) &&
    /notifyAction\(outcome\.ok, hint, hint\)/.test(settingsSrc));

  for (const name of ['BOTTOM_INSET_KEY', 'OVERLAY_TOP_INSET',
    'capCenteredOverlayHeight', 'centeredOverlayBottomMargin']) {
    ok(`UiMetrics 导出 ${name}`, new RegExp(`export (const|function) ${name}\\b`).test(metricsSrc));
  }
  const metricsMod = await load('view/UiMetrics.ts');
  eq('弹窗高度扣 dock 与顶部留白', 476,
    metricsMod.capCenteredOverlayHeight(600, 100));
  eq('弹窗高度仍受全局上限约束', 640,
    metricsMod.capCenteredOverlayHeight(800, 100));
  eq('dock 隐藏时不扣底部', 576,
    metricsMod.capCenteredOverlayHeight(600, 0));
  eq('dock 可见时上移边距为让位减顶部', 52,
    metricsMod.centeredOverlayBottomMargin(76));
  eq('dock 隐藏时上移边距归零', 0,
    metricsMod.centeredOverlayBottomMargin(0));

  ok('根页面在四个状态源同步全局 bottomInset',
    (indexSrc.match(/syncOverlayBottomInset\(\);/g) ?? []).length >= 5 &&
    /syncOverlayBottomInset\(\): void/.test(indexSrc) &&
    /TYPE_NAVIGATION_INDICATOR[\s\S]{0,260}syncOverlayBottomInset/.test(indexSrc) &&
    /setDockHidden\(hidden: boolean\)[\s\S]{0,200}syncOverlayBottomInset/.test(indexSrc) &&
    /applyKeyboardHeight\(kb: number\)[\s\S]{0,400}syncOverlayBottomInset/.test(indexSrc) &&
    /refreshPlan\(\): void[\s\S]{0,200}syncOverlayBottomInset/.test(indexSrc) &&
    /AppStorage\.setOrCreate<number>\(BOTTOM_INSET_KEY, inset\)/.test(indexSrc));

  ok('模态卡在可用区域居中而不是贴底',
    /Stack\(\{ alignContent: Alignment\.Center \}\)/.test(frameSrc) &&
    /capCenteredOverlayHeight\(this\.viewportH, this\.bottomInset\)/.test(frameSrc) &&
    /margin\(\{ bottom: centeredOverlayBottomMargin\(this\.bottomInset\) \}\)/.test(frameSrc) &&
    !/capOverlayHeight\(this\.viewportH\)/.test(frameSrc));
  ok('详情与 key 面板都不再贴底',
    /Stack\(\{ alignContent: Alignment\.Center \}\)/.test(detailSrc) &&
    /Stack\(\{ alignContent: Alignment\.Center \}\)/.test(paneSrc) &&
    /\.margin\(\{ bottom: centeredOverlayBottomMargin\(this\.bottomInset\) \}\)/.test(detailSrc) &&
    /\.margin\(\{ bottom: centeredOverlayBottomMargin\(this\.bottomInset\) \}\)/.test(paneSrc) &&
    !/Stack\(\{ alignContent: Alignment\.Bottom \}\)/.test(detailSrc));
  ok('连接表单与 XADD 表单仍走居中',
    (connSrc.match(/alignment: DialogAlignment\.Center/g) ?? []).length >= 4 &&
    /ModalCard\(\{/.test(await readEts('view/XaddSheet.ets')));
  done();
}

console.log('');
if (failures.length === 0) {
  console.log('外壳逻辑单测通过：' + checks + ' 项断言');
} else {
  console.log('失败 ' + failures.length + ' / ' + checks + '：');
  for (const failure of failures) {
    console.log('  - ' + failure);
  }
  process.exitCode = 1;
}
