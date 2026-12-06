#!/usr/bin/env bash
# redis_easy 本地构建与上机脚本（Git Bash）
#
# 用法：
#   tools/dev-run.sh build    仅构建 HAP
#   tools/dev-run.sh deploy   构建 + 安装 + 重启应用
#   tools/dev-run.sh shot     构建 + 安装 + 重启 + 截图到 design/em_shot.jpeg
#
# 依赖本机 DevEco Studio（非命令行 SDK）。路径可用环境变量覆盖：
#   DEVECO_HOME   DevEco 安装目录，默认 D:/Program Files/Huawei/DevEco Studio
#   DEVICE        目标设备，默认 127.0.0.1:5555（模拟器）

set -euo pipefail

DEVECO_HOME="${DEVECO_HOME:-D:/Program Files/Huawei/DevEco Studio}"
NODE_HOME="${NODE_HOME:-$DEVECO_HOME/tools/node}"
NODE_EXE="$NODE_HOME/node.exe"
HVIGOR="$DEVECO_HOME/tools/hvigor/bin/hvigorw.js"
# PATH 以冒号分隔，Windows 盘符里的冒号会把路径切断，必须先转成 POSIX 形式
if command -v cygpath >/dev/null 2>&1; then
  TOOLCHAIN="$(cygpath -u "$DEVECO_HOME")/sdk/default/openharmony/toolchains"
else
  TOOLCHAIN="$DEVECO_HOME/sdk/default/openharmony/toolchains"
fi
DEVICE="${DEVICE:-127.0.0.1:5555}"
BUNDLE="com.nyaquqi.reddy"
HAP="entry/build/default/outputs/default/entry-default-unsigned.hap"

export DEVECO_SDK_HOME="$DEVECO_HOME/sdk"
export PATH="$TOOLCHAIN:$PATH"
# hdc 参数里的 /data/... 不能被 Git Bash 改写成 Windows 路径
export MSYS_NO_PATHCONV=1

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT"

die() { echo "错误：$*" >&2; exit 1; }

[ -x "$NODE_EXE" ] || die "找不到 node：$NODE_EXE（用 DEVECO_HOME 指定 DevEco 安装目录）"

build() {
  echo "== 构建 =="
  local log="$ROOT/.hvigor-build.log"
  # 不能用 `| grep`：管道会吞掉 hvigor 的退出码，构建失败也可能走到安装旧包那一步
  if ! "$NODE_EXE" "$HVIGOR" assembleHap --no-daemon >"$log" 2>&1; then
    grep -E "ERROR|Error Message" "$log" | head -20
    die "构建失败，详见 $log"
  fi
  grep -E "CompileArkTS|BUILD" "$log" | tail -2
  [ -f "$HAP" ] || die "构建未见产物：$HAP"
}

deploy() {
  # 注意：不能用 `hdc list targets | grep -q`。grep -q 命中后立即关闭管道，
  # hdc 收到 SIGPIPE 退出 141，配合 pipefail 会把成功的匹配判成失败。
  local targets
  targets="$(hdc list targets 2>&1 || true)"
  echo "$targets" | grep -F "$DEVICE" >/dev/null || die "设备 $DEVICE 未连接（先启动模拟器）"
  echo "== 安装到 $DEVICE =="
  hdc -t "$DEVICE" install -r "$HAP" 2>&1 | tail -2
  hdc -t "$DEVICE" shell aa force-stop "$BUNDLE" >/dev/null 2>&1 || true
  hdc -t "$DEVICE" shell aa start -a EntryAbility -b "$BUNDLE" 2>&1 | tail -1
  sleep 2
}

shot() {
  local out="${1:-design/em_shot.jpeg}"
  echo "== 截图 =="
  hdc -t "$DEVICE" shell snapshot_display -f /data/local/tmp/redis_easy.jpeg >/dev/null 2>&1
  ( cd "$(dirname "$out")" && hdc -t "$DEVICE" file recv /data/local/tmp/redis_easy.jpeg "$(basename "$out")" >/dev/null 2>&1 )
  [ -f "$out" ] || die "截图回传失败"
  echo "已保存 $out"
}

case "${1:-build}" in
  build)  build ;;
  deploy) build; deploy ;;
  shot)   build; deploy; shot "${2:-design/em_shot.jpeg}" ;;
  *)      die "未知命令：$1（可用 build / deploy / shot）" ;;
esac
