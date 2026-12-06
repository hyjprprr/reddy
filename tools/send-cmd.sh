#!/usr/bin/env bash
# 在应用的终端页发一条命令：输入 → 回车 → 若弹出危险命令确认就点「确认执行」→ 回读输出。
# 用法：tools/send-cmd.sh "SET bar baz2"
set -uo pipefail
export MSYS_NO_PATHCONV=1
HDC="${HDC:-D:/Program Files/Huawei/DevEco Studio/sdk/default/openharmony/toolchains/hdc.exe}"
DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
# node 是 Windows 版，`/d/...` 这种 MSYS 路径它读不了，先转成 `D:\...`
DIR_WIN="$(cygpath -m "$DIR")"
TEXT="$1"

dump() {
  "$HDC" shell uitest dumpLayout -p /data/local/tmp/cur.json >/dev/null 2>&1
  "$HDC" shell cat /data/local/tmp/cur.json > "$DIR_WIN/.cur-layout.json"
}

# 输入框在键盘收起时固定在屏幕底部
"$HDC" shell "uitest uiInput inputText 700 2770 '$TEXT'" >/dev/null 2>&1
sleep 1
"$HDC" shell uitest uiInput keyEvent 2054 >/dev/null 2>&1
sleep 2
dump

CONFIRM=$(node -e '
const fs = require("fs");
try {
  const d = JSON.parse(fs.readFileSync(process.argv[1], "utf8"));
  let bounds = null;
  (function walk(n) {
    if (!n) return;
    const a = n.attributes || {};
    if (a.text === "确认执行" && a.bounds) bounds = a.bounds;
    (n.children || []).forEach(walk);
  })(d);
  if (bounds) {
    const m = bounds.match(/\[(\d+),(\d+)\]\[(\d+),(\d+)\]/);
    console.log(Math.round((Number(m[1]) + Number(m[3])) / 2) + " " + Math.round((Number(m[2]) + Number(m[4])) / 2));
  }
} catch (e) {}
' "$DIR_WIN/.cur-layout.json")

if [ -n "${CONFIRM:-}" ]; then
  "$HDC" shell uitest uiInput click $CONFIRM >/dev/null 2>&1
  sleep 2
  dump
fi

node -e '
const fs = require("fs");
const d = JSON.parse(fs.readFileSync(process.argv[1], "utf8"));
const out = [];
(function walk(n) {
  if (!n) return;
  const a = n.attributes || {};
  if (a.text) out.push(a.text);
  (n.children || []).forEach(walk);
})(d);
console.log(out.filter((s) => s.startsWith("›") || s === "OK" || s.startsWith("ERR") || s.startsWith("WRONGTYPE") || s.includes("拦截")).join("\n"));
' "$DIR_WIN/.cur-layout.json"
