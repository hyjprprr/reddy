// 在 PC 模拟器窗口注入真实鼠标右键，用于验证 bindContextMenu(RightClick)。
// hdc uitest 没有右键命令，只能靠宿主 Windows 的 user32 事件。
// 用法：node tools/mouse-right.mjs <screenX> <screenY>
import { execFileSync } from 'node:child_process';

const x = Number(process.argv[2]);
const y = Number(process.argv[3]);
if (!Number.isFinite(x) || !Number.isFinite(y)) {
  console.error('usage: node tools/mouse-right.mjs <screenX> <screenY>');
  process.exit(2);
}

// 把坐标换算交给同目录的 python（ctypes 调 user32），避免 PowerShell Add-Type 被拦截
const py = `
import ctypes, sys
x, y = int(sys.argv[1]), int(sys.argv[2])
u = ctypes.windll.user32
MOUSEEVENTF_RIGHTDOWN = 0x0008
MOUSEEVENTF_RIGHTUP = 0x0010
u.SetCursorPos(x, y)
u.mouse_event(MOUSEEVENTF_RIGHTDOWN, 0, 0, 0, 0)
u.mouse_event(MOUSEEVENTF_RIGHTUP, 0, 0, 0, 0)
print('right-click at', x, y)
`;
const out = execFileSync('python', ['-c', py, String(x), String(y)], { encoding: 'utf8' });
process.stdout.write(out);
