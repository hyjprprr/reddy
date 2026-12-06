"""P4 实机验收辅助：定位模拟器窗口、改尺寸、注入宿主键盘事件。

用法：
  python tools/p4-window.py list
  python tools/p4-window.py set <width> <height>
  python tools/p4-window.py key <vk>          # 例如 key 27 = Esc
  python tools/p4-window.py focus
"""
import ctypes
import sys
from ctypes import wintypes

u = ctypes.windll.user32

WNDENUMPROC = ctypes.WINFUNCTYPE(wintypes.BOOL, wintypes.HWND, wintypes.LPARAM)
u.EnumWindows.argtypes = [WNDENUMPROC, wintypes.LPARAM]
u.GetWindowTextW.argtypes = [wintypes.HWND, wintypes.LPWSTR, ctypes.c_int]
u.GetWindowRect.argtypes = [wintypes.HWND, ctypes.POINTER(wintypes.RECT)]
u.MoveWindow.argtypes = [wintypes.HWND, ctypes.c_int, ctypes.c_int,
                         ctypes.c_int, ctypes.c_int, wintypes.BOOL]
u.SetForegroundWindow.argtypes = [wintypes.HWND]
u.keybd_event.argtypes = [ctypes.c_ubyte, ctypes.c_ubyte, wintypes.DWORD, wintypes.ULONG]


def find_windows(keyword='Reddy', visible_only=True):
    found = []

    @WNDENUMPROC
    def cb(hwnd, _):
        buf = ctypes.create_unicode_buffer(256)
        u.GetWindowTextW(hwnd, buf, 256)
        title = buf.value
        if not title:
            return True
        if visible_only and not u.IsWindowVisible(hwnd):
            return True
        rect = wintypes.RECT()
        u.GetWindowRect(hwnd, ctypes.byref(rect))
        if keyword is None or keyword.lower() in title.lower():
            found.append((hwnd, title, rect.left, rect.top,
                          rect.right - rect.left, rect.bottom - rect.top))
        return True

    u.EnumWindows(cb, 0)
    return found


cmd = sys.argv[1] if len(sys.argv) > 1 else 'list'
wins = find_windows(None) if cmd == 'all' else find_windows()
if not wins:
    print('no window contains Reddy')
    sys.exit(1)

if cmd in ('list', 'all'):
    for hwnd, title, x, y, w, h in wins:
        print(f'{hwnd} | {title} | [{x},{y}] {w}x{h}')
elif cmd == 'set':
    w, h = int(sys.argv[2]), int(sys.argv[3])
    hwnd, title, x, y, _, _ = wins[0]
    u.MoveWindow(hwnd, x, y, w, h, True)
    u.SetForegroundWindow(hwnd)
    print(f'{title}: set {w}x{h}')
elif cmd == 'key':
    vk = int(sys.argv[2])
    hwnd, title, *_ = wins[0]
    u.SetForegroundWindow(hwnd)
    u.keybd_event(vk, 0, 0, 0)
    u.keybd_event(vk, 0, 2, 0)
    print(f'{title}: key {vk}')
elif cmd == 'focus':
    hwnd, title, *_ = wins[0]
    u.SetForegroundWindow(hwnd)
    print(f'{title}: focused')
else:
    print('usage: p4-window.py list|set W H|key VK|focus')
    sys.exit(2)
