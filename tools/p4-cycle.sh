#!/usr/bin/env bash
# 单个 P4 格子的走查：打开信息浮层 → 按输入模态关闭 → 留双证据。
# 用法：tools/p4-cycle.sh <prefix> <infoX> <infoY> <touch|key|mixed> <maskX> <maskY>
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT"
prefix="$1"; ix="$2"; iy="$3"; mode="$4"; mx="${5:-700}"; my="${6:-600}"

# 强制清场：若上一格残留浮层，点矢量关闭按钮清掉（绝不用 Back，Back 会退出应用）
bash tools/p4.sh dump "${prefix}-pre" >/dev/null
if node -e "const j=require('./design/p4-evidence/${prefix}-pre.json');let h=false;const w=n=>{if((n.attributes?.text||'').includes('连接信息'))h=true;(n.children||[]).forEach(w)};w(j);process.exit(h?0:1)"; then
  read -r cx cy <<<"$(node -e "const j=require('./design/p4-evidence/${prefix}-pre.json');let o='';const w=n=>{const a=n.attributes||{};if((a.id||'').includes('conn-info-close')){const m=(a.bounds||'').match(/\[(\d+),(\d+)\]\[(\d+),(\d+)\]/);if(m)o=Math.round((+m[1]+ +m[3])/2)+' '+Math.round((+m[2]+ +m[4])/2)};(n.children||[]).forEach(w)};w(j);console.log(o)")"
  [ -n "${cx:-}" ] && bash tools/p4.sh tap "$cx" "$cy" >/dev/null
  sleep 1
fi

bash tools/p4.sh tap "$ix" "$iy"
sleep 1
bash tools/p4.sh dump "${prefix}-open" >/dev/null
bash tools/p4.sh shot "${prefix}-open" >/dev/null

case "$mode" in
  touch) bash tools/p4.sh tap "$mx" "$my" >/dev/null ;;
  # 模拟器只能注入系统 Back（会穿透退出应用），无法注入独立 Esc。
  # 键鼠/混合：从刚 dump 的控件树动态取矢量关闭按钮坐标，避免硬编码坐标在 18 格里错位。
  key|mixed)
    read -r cx cy <<<"$(node -e "const j=require('./design/p4-evidence/${prefix}-open.json');let o='';const w=n=>{const a=n.attributes||{};if((a.id||'').includes('conn-info-close')){const m=(a.bounds||'').match(/\[(\d+),(\d+)\]\[(\d+),(\d+)\]/);if(m)o=Math.round((+m[1]+ +m[3])/2)+' '+Math.round((+m[2]+ +m[4])/2)};(n.children||[]).forEach(w)};w(j);console.log(o)")"
    if [ -n "${cx:-}" ]; then
      bash tools/p4.sh tap "$cx" "$cy" >/dev/null
    else
      # 兜底：找不到关闭按钮就点遮罩空白处（修复后遮罩铺满整窗）
      bash tools/p4.sh tap "$mx" "$my" >/dev/null
    fi
    ;;
  *) echo "未知输入模态 $mode" >&2; exit 2 ;;
esac
sleep 1
bash tools/p4.sh dump "${prefix}-closed" >/dev/null
bash tools/p4.sh shot "${prefix}-closed" >/dev/null
node tools/p4-assert.mjs "$prefix" "$mode"
