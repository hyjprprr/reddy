// P4 实机矩阵：3 布局 × 2 主题 × 3 输入模态，逐格留控件树+截图双证据。
// 用法：node tools/p4-matrix.mjs
// 前置：模拟器已连接、应用已部署、当前无浮层。
import { execFileSync } from 'node:child_process';
import fs from 'node:fs';

const EV = 'design/p4-evidence';
const run = (args, quiet = true) => execFileSync('bash', ['tools/p4.sh', ...args], {
  encoding: 'utf8',
  stdio: ['ignore', quiet ? 'pipe' : 'inherit', 'pipe'],
});
const dump = (name) => { run(['dump', name]); return JSON.parse(fs.readFileSync(`${EV}/${name}.json`, 'utf8')); };

function nodes(root) {
  const out = [];
  const walk = (n) => {
    const a = n.attributes || {};
    out.push(a);
    (n.children || []).forEach(walk);
  };
  walk(root);
  return out;
}
function find(root, pred) {
  return nodes(root).find(pred);
}
function center(bounds) {
  const m = (bounds || '').match(/\[(\d+),(\d+)\]\[(\d+),(\d+)\]/);
  return m ? [Math.round((+m[1] + +m[3]) / 2), Math.round((+m[2] + +m[4]) / 2)] : null;
}
function sleep(ms) { execFileSync('sleep', [String(ms / 1000)]); }

// 三栏档用 900vp（仍 ≥840 断点），避免窗口底部压进 dock 区导致拖拽误触最小化
const layouts = [
  { code: 'e', vp: 900, nav: 'expanded' },
  { code: 'm', vp: 720, nav: 'medium' },
  { code: 'c', vp: 520, nav: 'compact' },
];
const themes = ['dark', 'light'];
const modes = ['touch', 'key', 'mixed'];
const results = [];

function setTheme(target) {
  const snap = dump('matrix-theme-probe');
  const label = target === 'dark' ? '深色' : '浅色';
  const opposite = target === 'dark' ? '浅色' : '深色';
  // 顶栏按钮：y < 450
  const top = find(snap, (a) => a.text === opposite && center(a.bounds)?.[1] < 450);
  if (top) {
    const [x, y] = center(top.bounds);
    run(['tap', String(x), String(y)]);
    sleep(600);
    return;
  }
  // 兜底：设置页 → 常规 → 主题分段
  const setting = find(snap, (a) => (a.text || '').includes('设置') && center(a.bounds)?.[1] > 1000);
  if (setting) { const [x, y] = center(setting.bounds); run(['tap', String(x), String(y)]); sleep(600); }
  const s2 = dump('matrix-theme-settings');
  const general = find(s2, (a) => a.text === '常规');
  if (general) { const [x, y] = center(general.bounds); run(['tap', String(x), String(y)]); sleep(600); }
  const s3 = dump('matrix-theme-general');
  const seg = find(s3, (a) => a.text === label && center(a.bounds)?.[1] > 450);
  if (seg) { const [x, y] = center(seg.bounds); run(['tap', String(x), String(y)]); sleep(600); }
}

function navigate(layout) {
  if (layout.nav === 'expanded') { return; }
  const snap = dump('matrix-nav-probe');
  if (layout.nav === 'compact') {
    const dock = find(snap, (a) => a.text === '连接' && center(a.bounds)?.[1] > 900);
    if (dock) { const [x, y] = center(dock.bounds); run(['tap', String(x), String(y)]); sleep(600); }
  } else {
    const rail = find(snap, (a) => a.text === '⇄');
    if (rail) { const [x, y] = center(rail.bounds); run(['tap', String(x), String(y)]); sleep(600); }
  }
}

// 开场清场：点矢量关闭按钮，绝不用 Back（浮层已关时 Back 会退出应用）
function clearModal(tag) {
  const snap = dump(tag);
  const closer = find(snap, (a) => (a.id || '').includes('conn-info-close'));
  if (closer) {
    const [x, y] = center(closer.bounds);
    run(['tap', String(x), String(y)]);
    sleep(500);
  }
}
clearModal('matrix-start-pre');

for (const theme of themes) {
  for (const layout of layouts) {
    // 每档冷重启到干净三栏态：清掉上一档残留的抽屉/浮层与 resize 累积漂移。
    // 否则 compact→expanded 切换时抽屉残留会叠出两个「信息」按钮，find 取到被遮挡的那个。
    run(['reboot']);
    sleep(600);
    run(['resize', String(layout.vp)]);
    sleep(800);
    setTheme(theme);
    navigate(layout);
    const snap = dump(`matrix-${theme}-${layout.code}-base`);
    const info = find(snap, (a) => a.text === '信息');
    const panel = find(snap, (a) => a.id === 'conn-pane-root');
    if (!info || !panel) {
      results.push({ theme, layout: layout.code, mode: 'all', error: '找不到信息按钮或连接面板' });
      continue;
    }
    const [ix, iy] = center(info.bounds);
    const m = (panel.bounds || '').match(/\[(\d+),(\d+)\]/);
    // 遮罩外点击点：面板内左上，避开居中的卡片
    const mx = +m[1] + 25, my = +m[2] + 55;
    for (const mode of modes) {
      const prefix = `${layout.code}-${theme[0]}-${mode}`;
      try {
        const out = execFileSync('bash', ['tools/p4-cycle.sh', prefix, String(ix), String(iy),
          mode, String(mx), String(my)], { encoding: 'utf8', stdio: ['ignore', 'pipe', 'pipe'] });
        results.push({ theme, layout: layout.code, mode, ok: true, detail: out.trim().split('\n') });
        console.log(`${prefix}: PASS`);
      } catch (e) {
        results.push({ theme, layout: layout.code, mode, ok: false,
          detail: String(e.stdout || e.message).trim().split('\n') });
        console.log(`${prefix}: FAIL`);
      }
    }
  }
}

fs.writeFileSync(`${EV}/matrix-results.json`, JSON.stringify(results, null, 2));
const ok = results.filter((r) => r.ok).length;
console.log(`\n矩阵完成：${ok}/${results.length} 格通过，明细见 ${EV}/matrix-results.json`);
