// 从 uitest dumpLayout 中挑出可交互/获焦节点，供 P4 实机走查定位。
// 用法：node tools/p4-inspect.mjs <dump.json> [关键词]
import fs from 'node:fs';

const file = process.argv[2];
const keyword = process.argv[3];
if (!file) {
  console.error('usage: node tools/p4-inspect.mjs <dump.json> [keyword]');
  process.exit(2);
}
const root = JSON.parse(fs.readFileSync(file, 'utf8'));
const rows = [];
function walk(node) {
  if (!node || typeof node !== 'object') { return; }
  const a = node.attributes || {};
  const label = (a.text || a.description || a.id || '').replace(/\s+/g, ' ').trim();
  const interesting = a.clickable === 'true' || a.focused === 'true' || a.selected === 'true' ||
    ['Button', 'TextInput', 'RichEditor', 'ListItem'].includes(a.type);
  if (interesting && (!keyword || label.includes(keyword))) {
    rows.push({
      type: a.type || '', label, bounds: a.bounds || '',
      clickable: a.clickable === 'true', focused: a.focused === 'true',
      selected: a.selected === 'true', id: a.id || '',
    });
  }
  (node.children || []).forEach(walk);
}
walk(root);
for (const r of rows) {
  const flags = [r.clickable ? 'C' : '-', r.focused ? 'F' : '-', r.selected ? 'S' : '-'].join('');
  console.log(`${flags} | ${r.type.padEnd(10)} | ${r.label.padEnd(28)} | ${r.bounds}${r.id ? ' | ' + r.id : ''}`);
}
console.log(`-- ${rows.length} 个交互节点`);
