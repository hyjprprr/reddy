/**
 * GitHub Issue 列表纯逻辑单测：URL、解析、排序、过滤、缓存新鲜判定、失败原因。
 * 用法：node tools/verify-issues.mjs
 */
import { mkdir, writeFile, readFile } from 'node:fs/promises';
import { join, dirname } from 'node:path';
import { fileURLToPath, pathToFileURL } from 'node:url';

const HERE = dirname(fileURLToPath(import.meta.url));
const ROOT = join(HERE, '..');
const OUT = join(ROOT, '.verify-issues');
await mkdir(OUT, { recursive: true });

const src = await readFile(join(ROOT, 'entry/src/main/ets/data/IssueFeed.ets'), 'utf8');
await writeFile(join(OUT, 'IssueFeed.ts'), src, 'utf8');
const m = await import(pathToFileURL(join(OUT, 'IssueFeed.ts')).href);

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
  console.log(`  ${failures.length === 0 ? 'PASS' : 'FAIL'}  ${name}  ${checks - start} 断言`);
}

group('REST URL 与常量', () => {
  const url = m.issuesApiUrl();
  ok('指向 api.github.com', url.startsWith('https://api.github.com/repos/hyjprprr/reddy/issues'));
  ok('state=all 含全部状态', url.includes('state=all'));
  ok('sort=updated 按更新时间', url.includes('sort=updated'));
  ok('direction=desc 倒序', url.includes('direction=desc'));
  ok('per_page=20', url.includes('per_page=20'));
  eq('缓存 TTL 30 分钟', m.ISSUE_CACHE_TTL_MS, 1800000);
  ok('跳转链接指向仓库 Issues', m.ISSUES_URL.endsWith('/hyjprprr/reddy/issues'));
});

const sample = JSON.stringify([
  {
    number: 12,
    title: '旧问题',
    state: 'open',
    updated_at: '2026-11-01T10:00:00Z',
    labels: [{ name: 'bug' }, { name: 'UI' }],
    comments: 3,
    html_url: 'https://github.com/hyjprprr/reddy/issues/12'
  },
  {
    number: 15,
    title: '最新问题',
    state: 'closed',
    updated_at: '2026-12-01T10:00:00Z',
    labels: [],
    comments: 0,
    html_url: 'https://github.com/hyjprprr/reddy/issues/15'
  },
  {
    number: 13,
    title: '中间问题（PR 应过滤）',
    state: 'open',
    updated_at: '2026-11-15T10:00:00Z',
    labels: [],
    comments: 1,
    html_url: 'https://github.com/hyjprprr/reddy/issues/13',
    pull_request: { url: 'xxx' }
  }
]);

group('响应解析与倒序', () => {
  const items = m.parseIssues(sample);
  eq('过滤 PR 后剩 2 条', items.length, 2);
  eq('第一条是最新', items[0].number, 15);
  eq('closed 状态保留', items[0].state, 'closed');
  eq('第二条是旧问题', items[1].number, 12);
  eq('标签解析', items[1].labels.join(','), 'bug,UI');
  eq('评论数解析', items[1].comments, 3);
  eq('详情页 URL', items[0].url, 'https://github.com/hyjprprr/reddy/issues/15');
});

group('乱序响应也能兜底排序', () => {
  const shuffled = JSON.stringify([
    { number: 1, title: 'A', state: 'open', updated_at: '2026-01-01T00:00:00Z' },
    { number: 2, title: 'B', state: 'open', updated_at: '2026-10-01T00:00:00Z' },
    { number: 3, title: 'C', state: 'open', updated_at: '2026-05-01T00:00:00Z' }
  ]);
  const items = m.parseIssues(shuffled);
  eq('最新排第一', items[0].number, 2);
  eq('最旧排最后', items[2].number, 1);
  eq('空标签安全默认', items[0].labels.length, 0);
  eq('缺 comments 默认 0', items[0].comments, 0);
  ok('缺 html_url 回退到 Issues 列表', items[0].url.startsWith(m.ISSUES_URL));
});

group('异常输入不抛异常', () => {
  eq('非法 JSON', m.parseIssues('not json').length, 0);
  eq('非数组对象', m.parseIssues('{"message":"API rate limit exceeded"}').length, 0);
  eq('null', m.parseIssues('null').length, 0);
  eq('空数组', m.parseIssues('[]').length, 0);
  const dirty = m.parseIssues('[null, 3, "x", {"number":0,"title":"skip"}]');
  eq('跳过无效条目', dirty.length, 0);
});

group('缓存新鲜判定', () => {
  const now = 1800000000000;
  ok('刚缓存有效', m.cacheFresh(now - 1000, now));
  ok('29 分钟前有效', m.cacheFresh(now - 29 * 60000, now));
  ok('31 分钟前过期', !m.cacheFresh(now - 31 * 60000, now));
  ok('0 时间戳无效', !m.cacheFresh(0, now));
  ok('NaN 无效', !m.cacheFresh(NaN, now));
  ok('未来时间戳无效', !m.cacheFresh(now + 1000, now));
});

group('时间格式化与失败原因', () => {
  const s = m.formatIssueTime('2026-12-05T04:05:00Z');
  ok('格式化出 MM-DD HH:mm', /^\d{2}-\d{2} \d{2}:\d{2}$/.test(s));
  eq('非法时间返回空串', m.formatIssueTime('nope'), '');
  ok('403 提示限额耗尽', m.failureReason(403).includes('限额'));
  ok('429 提示限额耗尽', m.failureReason(429).includes('限额'));
  ok('0 提示网络不可用', m.failureReason(0).includes('网络'));
  ok('500 带状态码', m.failureReason(500).includes('500'));
});

if (failures.length > 0) {
  console.error('\nIssue 单测失败：');
  for (const f of failures) console.error('  - ' + f);
  process.exit(1);
}
console.log(`\nIssue 列表单测通过：${checks} 项断言`);
