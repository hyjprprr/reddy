// 从 uitest dumpLayout 的 JSON 里挑出带文字/可点击节点，打印「文本 @ [x1,y1][x2,y2]」。
// 用法：node tools/ui-find.mjs design/ui.json [关键词]
import fs from 'node:fs';

const file = process.argv[2] || 'design/ui.json';
const keyword = process.argv[3];
const root = JSON.parse(fs.readFileSync(file, 'utf8'));

const rows = [];
function walk(node) {
  if (!node || typeof node !== 'object') { return; }
  const attrs = node.attributes || {};
  const text = attrs.text || '';
  const desc = attrs.description || '';
  const label = text || desc;
  if (label) {
    rows.push({ label: label.replace(/\s+/g, ' ').trim(), bounds: attrs.bounds || '', type: attrs.type || '' });
  }
  const kids = node.children || [];
  for (const kid of kids) { walk(kid); }
}
walk(root);

const hit = keyword ? rows.filter((r) => r.label.indexOf(keyword) >= 0) : rows;
for (const r of hit) {
  console.log(`${r.type} | ${r.label} | ${r.bounds}`);
}
console.log('-- 共 ' + hit.length + ' 条');
