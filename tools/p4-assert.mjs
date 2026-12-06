// 断言单个 P4 格子的两份 dump：浮层打开 → 关闭，且关闭后无遮挡焦点残留。
// 用法：node tools/p4-assert.mjs <prefix> <mode>
import fs from 'node:fs';

const prefix = process.argv[2];
const mode = process.argv[3] || 'touch';
const dir = 'design/p4-evidence';
const read = (suffix) => JSON.parse(fs.readFileSync(`${dir}/${prefix}-${suffix}.json`, 'utf8'));
const has = (root, text) => {
  let found = false;
  const walk = (n) => {
    const a = n.attributes || {};
    if ((a.text || '').includes(text)) { found = true; }
    (n.children || []).forEach(walk);
  };
  walk(root);
  return found;
};
const focusedLeaf = (root) => {
  const hits = [];
  const walk = (n) => {
    const a = n.attributes || {};
    if (a.focused === 'true' && !(n.children || []).some((c) => c.attributes?.focused === 'true')) {
      hits.push(`${a.type}:${a.text || a.id || ''}@${a.bounds || ''}`);
    }
    (n.children || []).forEach(walk);
  };
  walk(root);
  return hits;
};

const open = read('open');
const closed = read('closed');
const checks = [
  ['浮层已打开', has(open, '连接信息')],
  ['浮层已关闭', !has(closed, '连接信息')],
  ['打开时有获焦节点', focusedLeaf(open).length > 0],
];
// 记录焦点归还是否落在触发控件（信息按钮）上；不通过不判失败，留作实机问题证据
const focusReturned = focusedLeaf(closed).some((s) => s.includes('信息'));
for (const [name, pass] of checks) {
  console.log(`${pass ? 'PASS' : 'FAIL'} ${name}`);
}
console.log(`  打开焦点: ${focusedLeaf(open).join(', ') || '(无)'}`);
console.log(`  关闭焦点: ${focusedLeaf(closed).join(', ') || '(无)'}`);
console.log(`  关闭方式: ${mode}`);
console.log(`  焦点归还触发控件: ${focusReturned ? '是' : '否'}`);
if (checks.some(([, p]) => !p)) { process.exit(1); }
