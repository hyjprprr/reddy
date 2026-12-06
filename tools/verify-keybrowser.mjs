/**
 * 键浏览与显示偏好纯逻辑单测。
 *
 * 用法：node tools/verify-keybrowser.mjs
 * 覆盖本地过滤 / 服务端 MATCH 判定、本地过滤快照、TTL 时间格式、可打印字符视图。
 */
import { mkdir, writeFile, readFile } from 'node:fs/promises';
import { join, dirname } from 'node:path';
import { fileURLToPath, pathToFileURL } from 'node:url';

const HERE = dirname(fileURLToPath(import.meta.url));
const ROOT = join(HERE, '..');
const OUT = join(ROOT, '.verify-keybrowser');
await mkdir(OUT, { recursive: true });

// Hex 在 8.10 起依赖 Codec；Node 侧换成 node:buffer 的等价实现（与 verify-format 同源）。
// 真机用官方 @ohos.buffer / util，测试用 Node 官方 API，同一套标准算法而非手搓副本。
await writeFile(join(OUT, 'Codec.ts'), `export function codecHex(bytes: Uint8Array): string {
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
`, 'utf8');

// Node ESM 不会自动补相对导入的 .ts 后缀，抽到临时目录后必须显式补上。
function rewriteImports(code) {
  return code.replace(/(\bfrom\s+['"])(\.[^'"]+)(['"])/g, (whole, pre, spec, post) => {
    if (/\.[A-Za-z0-9]+$/.test(spec)) return whole;
    return pre + spec + '.ts' + post;
  });
}

async function load(name) {
  const src = await readFile(join(ROOT, name), 'utf8');
  const target = join(OUT, name.split('/').pop().replace(/\.ets$/, '.ts'));
  await writeFile(target, rewriteImports(src), 'utf8');
  return await import(pathToFileURL(target).href);
}

const filter = await load('entry/src/main/ets/shell/KeyFilter.ets');
const time = await load('entry/src/main/ets/format/TimeDisplay.ets');
const model = await load('entry/src/main/ets/shell/KeyListModel.ets');
const hex = await load('entry/src/main/ets/format/Hex.ets');
// ValueActions 依赖 DataTypes 的类型常量，先 load 让它落到同一输出目录。
await load('entry/src/main/ets/data/DataTypes.ets');
const actions = await load('entry/src/main/ets/data/ValueActions.ets');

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

// ---- 本地过滤与服务端模式判定 ----
for (const text of ['user:1001:profile', 'cache/page', 'plain-key']) {
  ok('普通关键字不走服务端 ' + text, !filter.hasWildcard(text));
  eq('普通关键字 MATCH 为空 ' + text, filter.scanMatch(text), '');
}
for (const text of ['user:*', 'user:1?01', 'user:[123]', 'a\\b']) {
  ok('通配符走服务端 ' + text, filter.hasWildcard(text));
  eq('通配符保留原样 ' + text, filter.scanMatch(text), text);
}
ok('本地子串命中', filter.matchesLocal('user:1001:profile', '1001'));
ok('本地子串大小写敏感', !filter.matchesLocal('User:1001', 'user'));
ok('空过滤全命中', filter.matchesLocal('anything', ''));

// ---- 本地过滤快照不影响扫描游标 ----
const source = new model.KeyListModel();
source.append([
  new model.KeyRow('user:1', 'string', -1, 3),
  new model.KeyRow('order:1', 'hash', 60, 2),
  new model.KeyRow('user:2', 'list', -1, 9)
], '17', false);
const view = source.filteredBy('user');
eq('过滤快照只保留匹配行', view.totalCount(), 2);
eq('快照保留原扫描游标', view.cursor, '17');
eq('快照保留 EOF 状态', view.done, false);
eq('本地过滤不改原模型', source.totalCount(), 3);
eq('未匹配时快照为空', source.filteredBy('missing').totalCount(), 0);
eq('空过滤复制全部', source.filteredBy('').totalCount(), 3);

// ---- TTL 与绝对时间显示 ----
eq('相对 TTL', time.formatTtl(120, 1000, time.TIME_RELATIVE, 0), 'TTL 120s');
eq('永久键', time.formatTtl(-1, 1000, time.TIME_RELATIVE, 0), '永久');
eq('已过期键', time.formatTtl(0, 1000, time.TIME_RELATIVE, 0), '已过期');
eq('UTC 纪元', time.formatTimestamp(0, time.TIME_UTC, 0), '1970-01-01 00:00:00 UTC');
eq('UTC 到期时刻', time.formatTtl(60, 0, time.TIME_UTC, 0),
  '到期 1970-01-01 00:01:00 UTC');
eq('本地时区偏移（东八区）', time.formatTimestamp(0, time.TIME_LOCAL, -480),
  '1970-01-01 08:00:00 本地');
eq('大日期换算 UTC', time.formatTimestamp(1731600000000, time.TIME_UTC, 0),
  '2024-11-14 16:00:00 UTC');
eq('大日期换算本地 +8', time.formatTimestamp(1731600000000, time.TIME_LOCAL, -480),
  '2024-11-15 00:00:00 本地');

// ---- 可打印字符视图 ----
const bytes = new Uint8Array([0x68, 0x69, 0x00, 0x31, 0x32, 0x33]);
const dump = hex.printableDump(bytes, 64);
ok('可打印视图含文本', dump.includes('hi'));
ok('不可打印字节显示为点', dump.includes('.'));
ok('可打印视图不带偏移列（8.14 去掉重复脚手架）', !dump.includes('00000000'));
ok('可打印视图有截断提示', hex.printableDump(bytes, 2).includes('已省略 4 字节'));
eq('十六进制兜底仍可用', hex.hexPreview(bytes, 2), '68 69');

// ---- 键树目录节点的玻璃 token 同源（与连接列表文件夹头、dock 一致）----
{
  const pane = await readFile(join(ROOT, 'entry/src/main/ets/view/KeyPane.ets'), 'utf8');
  ok('键树目录引入玻璃 token', /import \{ GlassTokens \} from '\.\/GlassTokens'/.test(pane));
  ok('目录圆角与文件夹头同组', /\.borderRadius\(GlassTokens\.radiusCard\(\)\)/.test(pane));
  ok('目录底色走扁平实底 token',
    /\.backgroundColor\(isExpanded\(this\.expandedPaths, row\.path\)[\s\S]{0,80}GlassTokens\.washSoft\(\)/.test(pane));
  ok('目录描边走 token', /GlassTokens\.washRim\(\)/.test(pane));
  ok('目录不再用整行渐变亮面', !pane.includes('linearGradient'));
  ok('目录图标不传辉光开关', /FolderIcon\(\{ expanded: isExpanded\(this\.expandedPaths, row\.path\) \}\)/.test(pane));
  ok('目录计数退回纯文字固定槽位',
    /Text\(row\.count\.toString\(\)\)[\s\S]{0,400}\.width\(COUNT_SLOT_W\)/.test(pane));
  ok('目录计数容得下五位数不换行',
    /Text\(row\.count\.toString\(\)\)[\s\S]{0,400}\.maxLines\(1\)/.test(pane));
  ok('目录箭头用绘制折线而非字符', /Chevron\(\{[\s\S]{0,120}open: isExpanded/.test(pane)
    && !/Text\('▸'\)/.test(pane));
  ok('目录计数不再挂实底胶囊', !/\.borderRadius\(8\)[\s\S]{0,80}bg_surface/.test(pane));
}

// ---- P3 列表行高与树模式手势仲裁（9O.7）----
{
  const pane = await readFile(join(ROOT, 'entry/src/main/ets/view/KeyPane.ets'), 'utf8');
  const metrics = await readFile(join(ROOT, 'entry/src/main/ets/view/UiMetrics.ets'), 'utf8');
  eq('计数槽常量为 44vp', 44, Number(metrics.match(/COUNT_SLOT_W: number = (\d+)/)?.[1]));
  ok('键行/分组/footer/swipe 全部引用 ROW_H',
    (pane.match(/\.height\(ROW_H\)/g) || []).length >= 4);
  ok('键行圆角引用 RADIUS_CONTROL', /\.borderRadius\(RADIUS_CONTROL\)/.test(pane));
  ok('图标列固定 16vp 槽位', /\.width\(ICON_SLOT_W\)/.test(pane));
  ok('键鼠标有 hover 与 focus 双态',
    /\.onHover\(\(isHover: boolean\)/.test(pane) &&
    /\.focusable\(true\)/.test(pane) && /\.onFocus\(\(\)/.test(pane) && /\.onBlur\(\(\)/.test(pane));
  ok('9O.7：树模式键行不挂 swipeAction',
    (pane.match(/\.swipeAction\(\{ end: /g) || []).length === 1 &&
    pane.includes('树模式挂 swipeAction 会吞掉单击'));
  ok('树模式删除走长按菜单，平铺保留左滑',
    /\.bindContextMenu\(\(\) => \{\s*this\.keyMenu\(row\.row!\);/.test(pane) &&
    /\.swipeAction\(\{ end: this\.deleteSwipe\(row\.key\) \}\)/.test(pane));
  ok('树模式单击直接进值详情', /\.onClick\(\(\) => this\.onSelect\(row\.fullKey\)\)/.test(pane));
  ok('目录行也有长按菜单', /\.bindContextMenu\(\(\) => \{\s*this\.groupMenu\(row\);/.test(pane));
}

// ---- PC 右键菜单：键行与目录行在鼠标下都要能操作，删除必须从菜单可到达 ----
{
  const pane = await readFile(join(ROOT, 'entry/src/main/ets/view/KeyPane.ets'), 'utf8');
  ok('键行有右键菜单 builder', /@Builder\s+keyMenu\(row: KeyRow\)/.test(pane));
  ok('键菜单含打开与复制键名',
    /keyMenu\(row: KeyRow\)[\s\S]{0,400}打开[\s\S]{0,200}复制键名/.test(pane));
  ok('键菜单含删除键', /keyMenu\(row: KeyRow\)[\s\S]{0,600}删除键/.test(pane));
  const keyMenuBody = pane.slice(pane.indexOf('keyMenu(row: KeyRow)'),
    pane.indexOf('keyMenu(row: KeyRow)') + 700);
  ok('只读连接不显示删除键', keyMenuBody.includes('if (!this.readOnly)')
    && keyMenuBody.includes("'删除键'"));
  ok('目录行有右键菜单 builder', /@Builder\s+groupMenu\(row: TreeRow\)/.test(pane));
  const groupMenuBody = pane.slice(pane.indexOf('groupMenu(row: TreeRow)'),
    pane.indexOf('groupMenu(row: TreeRow)') + 800);
  ok('目录菜单含展开折叠与复制前缀与过滤',
    (groupMenuBody.includes("'折叠目录'") || groupMenuBody.includes("'展开目录'"))
    && groupMenuBody.includes("'复制目录前缀'")
    && groupMenuBody.includes("'只看此目录'"));
  // PC 右键（实机验证）：行内受控菜单不随 @State 重求值，手势版 RightClick 在
  // PC 模拟器不触发。方案：onMouse 捕获 → 顶层目标 → build 顶层受控 bindMenu。
  ok('三种行右键统一走 onRowMouse', (pane.match(/onMouse\(\(event: MouseEvent\) => this\.onRowMouse/g) || []).length >= 3);
  ok('onRowMouse 兼容模拟器与真机右键', /event\.button === MouseButton\.Right \|\| event\.button === 2/.test(pane)
    && /event\.action === MouseAction\.Press \|\| event\.action === MouseAction\.Release/.test(pane));
  ok('顶层受控菜单挂 build 外框', /\.bindMenu\(this\.ctxMenuShow, this\.topMenu/.test(pane));
  ok('顶层菜单含键行操作', /@Builder\s+topMenu\(\)/.test(pane) && pane.includes("'复制键名'")
    && pane.includes("'删除键'") && pane.includes("'打开'"));
  ok('顶层菜单含目录操作', /@Builder\s+topMenu\(\)/.test(pane)
    && (pane.includes("'折叠目录'") || pane.includes("'展开目录'"))
    && pane.includes("'复制目录前缀'") && pane.includes("'只看此目录'"));
  ok('菜单消失后清理目标', /onDisappear: \(\) => this\.closeCtxMenu\(\)/.test(pane));
  ok('左滑删除仍保留', /\.swipeAction\(\{ end: this\.deleteSwipe/.test(pane));
  // 实机反馈：菜单弹在窗口底部且字号过大。修法：鼠标坐标锚定 + Menu.font 统一字号。
  ok('右键菜单锚定到鼠标位置', /anchorPosition:\s*\{\s*x:\s*this\.ctxAnchorX,\s*y:\s*this\.ctxAnchorY\s*\}/.test(pane)
    && /updateAnchor\(event\)/.test(pane)
    && /event\.windowX - px2vp\(rect\.windowOffset\.x\)/.test(pane));
  ok('右键菜单字号跟随全局倍率', /\.font\(\{ size: scaledFont\(11, this\.fontScale\) \}\)/.test(pane));
}

// ---- 类型可切换矩阵：TYPE 是强证据，集合键不能切到不兼容的基础类型 ----
eq('hash 只允许自身', actions.allowedViewTypes('hash').join(','), 'hash');
eq('list 只允许自身', actions.allowedViewTypes('list').join(','), 'list');
eq('set 只允许自身', actions.allowedViewTypes('set').join(','), 'set');
eq('stream 只允许自身', actions.allowedViewTypes('stream').join(','), 'stream');
eq('zset 允许 geo 同族', actions.allowedViewTypes('zset').join(','), 'zset,geo');
eq('string 允许 bitmap/hll 同族', actions.allowedViewTypes('string').join(','), 'string,bitmap,hll');
eq('RedisJSON 只允许 json', actions.allowedViewTypes('rejson-rl').join(','), 'json');
eq('模块类型兜底开放全部', actions.allowedViewTypes('search').length, actions.VIEW_TYPES.length);
ok('hash 不能切 string', !actions.canSwitchView('hash', 'string'));
ok('hash 不能切 bitmap', !actions.canSwitchView('hash', 'bitmap'));
ok('list 不能切 string', !actions.canSwitchView('list', 'string'));
ok('string 不能切 hash', !actions.canSwitchView('string', 'hash'));
ok('string 可以切 bitmap', actions.canSwitchView('string', 'bitmap'));
ok('zset 可以切 geo', actions.canSwitchView('zset', 'geo'));
ok('zset 不能切 hash', !actions.canSwitchView('zset', 'hash'));
ok('hash 可以切自身', actions.canSwitchView('hash', 'hash'));
ok('十种视图顺序完整', actions.VIEW_TYPES.join(','),
  'string,json,hash,list,set,zset,stream,bitmap,hll,geo');

console.log(`键浏览逻辑单测：${failures.length === 0 ? '全部通过' : '失败 ' + failures.length + ' 项'}（${checks} 项断言）`);
for (const f of failures) console.log('  - ' + f);
if (failures.length > 0) process.exitCode = 1;
