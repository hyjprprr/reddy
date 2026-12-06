#!/usr/bin/env bash
# P4 实机验收驱动（Git Bash）。
#   tools/p4.sh resize <vp宽度>   把应用窗口拖到指定逻辑宽度（600/840 断点）
#   tools/p4.sh shot <名字>       截图到 design/p4-evidence/<名字>.jpeg
#   tools/p4.sh dump <名字>       控件树到 design/p4-evidence/<名字>.json
#   tools/p4.sh tap <x> <y>       触摸点击（设备物理坐标）
#   tools/p4.sh long <x> <y>      长按
#   tools/p4.sh swipe <x1> <y1> <x2> <y2>
#   tools/p4.sh key <keyID|Back>  设备侧按键（Esc 用宿主 esc）
#   tools/p4.sh esc               宿主注入 Esc
#   tools/p4.sh right <x> <y>     宿主注入鼠标右键
#   tools/p4.sh inspect <名字> [关键词]
#   tools/p4.sh reboot              冷重启应用到干净三栏态（清浮层/抽屉/resize 累积）
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
DEVICE="${DEVICE:-127.0.0.1:5555}"
DEVECO_HOME="${DEVECO_HOME:-D:/Program Files/Huawei/DevEco Studio}"
TOOLCHAIN="$(cygpath -u "$DEVECO_HOME")/sdk/default/openharmony/toolchains"
export PATH="$TOOLCHAIN:$PATH"
export MSYS_NO_PATHCONV=1
cd "$ROOT"
EV=design/p4-evidence
mkdir -p "$EV"

H() { hdc -t "$DEVICE" "$@"; }
rect() { H shell hidumper -s WindowManagerService -a -a | grep '^reddy0'; }

cmd="${1:-help}"; shift || true
case "$cmd" in
  resize)
    vp="${1:?需要 vp 宽度}"
    phys=$((vp * 2))   # 模拟器密度 2px/vp
    read -r x y w h <<<"$(rect | sed -n 's/^[^[]*\[ *\([0-9]*\) *\([0-9]*\) *\([0-9]*\) *\([0-9]*\) *\].*/\1 \2 \3 \4/p')"
    [ -n "${x:-}" ] || { echo "拿不到窗口矩形" >&2; exit 1; }
    sx=$((x + w - 5)); sy=$((y + h - 5))
    nh=$((phys * h / w))
    tx=$((x + phys)); ty=$((y + nh))
    H shell uitest uiInput drag "$sx" "$sy" "$tx" "$ty" 600 >/dev/null
    sleep 1
    rect
    ;;
  shot) bash tools/ui.sh shot "$EV/$1.jpeg" ;;
  dump) bash tools/ui.sh dump "$EV/$1.json" ;;
  tap) H shell uitest uiInput click "$1" "$2" ;;
  long) H shell uitest uiInput longClick "$1" "$2" ;;
  swipe) H shell uitest uiInput swipe "$1" "$2" "$3" "$4" "${5:-600}" ;;
  key) H shell uitest uiInput keyEvent "$@" ;;
  esc) python tools/p4-window.py key 27 ;;
  right) node tools/mouse-right.mjs "$1" "$2" ;;
  inspect) node tools/p4-inspect.mjs "$EV/$1.json" "${2:-}" ;;
  find) node tools/ui-find.mjs "$EV/$1.json" "${2:-}" ;;
  rect) rect ;;
  reboot)
    H shell aa force-stop com.nyaquqi.reddy >/dev/null
    H shell aa start -a EntryAbility -b com.nyaquqi.reddy >/dev/null
    sleep 2
    rect
    ;;
  *) echo "usage: p4.sh resize|shot|dump|tap|long|swipe|key|esc|right|inspect|find|rect|reboot" >&2; exit 2 ;;
esac
