#!/usr/bin/env bash
# 设备交互小工具：截图与布局 dump（Git Bash）
#
# 用法：
#   tools/ui.sh shot [out.jpeg]   截图并回传到本地
#   tools/ui.sh dump [out.json]   导出当前界面布局树
#
# 说明：hdc file recv 在模拟器上不稳定，dump 走 shell cat 重定向。

set -euo pipefail

DEVECO_HOME="${DEVECO_HOME:-D:/Program Files/Huawei/DevEco Studio}"
DEVICE="${DEVICE:-127.0.0.1:5555}"
if command -v cygpath >/dev/null 2>&1; then
  TOOLCHAIN="$(cygpath -u "$DEVECO_HOME")/sdk/default/openharmony/toolchains"
else
  TOOLCHAIN="$DEVECO_HOME/sdk/default/openharmony/toolchains"
fi
export PATH="$TOOLCHAIN:$PATH"
export MSYS_NO_PATHCONV=1

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT"

case "${1:-shot}" in
  shot)
    out="${2:-design/ui.jpeg}"
    mkdir -p "$(dirname "$out")"
    hdc -t "$DEVICE" shell snapshot_display -f /data/local/tmp/ui.jpeg >/dev/null 2>&1
    hdc -t "$DEVICE" file recv /data/local/tmp/ui.jpeg "$out" >/dev/null 2>&1
    [ -f "$out" ] || { echo "截图回传失败" >&2; exit 1; }
    echo "$out"
    ;;
  dump)
    out="${2:-design/ui.json}"
    mkdir -p "$(dirname "$out")"
    hdc -t "$DEVICE" shell uitest dumpLayout -p /data/local/tmp/ui.json >/dev/null 2>&1
    hdc -t "$DEVICE" shell cat /data/local/tmp/ui.json >"$out"
    [ -s "$out" ] || { echo "布局 dump 为空" >&2; exit 1; }
    echo "$out"
    ;;
  *) echo "未知命令：$1（可用 shot / dump）" >&2; exit 1 ;;
esac
