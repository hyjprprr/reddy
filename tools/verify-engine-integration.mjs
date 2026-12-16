#!/usr/bin/env node
/**
 * 仓颉引擎集成测试（真实 Redis）。
 *
 * 用法：
 *   node tools/verify-engine-integration.mjs
 *   REDIS_HOST=192.168.1.10 REDIS_PORT=6379 REDIS_PASSWORD=xxx node tools/verify-engine-integration.mjs
 *
 * 前置：应用已安装到设备（先跑 devecocli build + devecocli run --skip-build）。
 * 流程：用 `aa start --ps` 带连接参数拉起应用 → 应用跑会话自检并写 JSON 报告 →
 * 本脚本经 hdc 取回报告，断言 4.1-4.4 场景（状态事件/超时/SCAN 并发/切库/只读/订阅）。
 */
import { execFile } from 'node:child_process';
import { promisify } from 'node:util';
import { readFile, mkdir } from 'node:fs/promises';
import os from 'node:os';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

const run = promisify(execFile);
const ROOT = path.dirname(path.dirname(fileURLToPath(import.meta.url)));
const BUNDLE = process.env.BUNDLE_NAME || 'com.example.reddy';
const DEVICE = process.env.DEVICE || '';
const TIMEOUT_MS = Number(process.env.PROBE_TIMEOUT_MS || 60000);

const failures = [];
let checks = 0;

function ok(label, condition, extra) {
  checks += 1;
  if (!condition) {
    failures.push(label + (extra === undefined ? '' : ' -> ' + extra));
  }
}

function hostIpv4() {
  if (process.env.REDIS_HOST) {
    return process.env.REDIS_HOST;
  }
  const nets = os.networkInterfaces();
  for (const name of Object.keys(nets)) {
    for (const entry of nets[name] || []) {
      if (entry.family === 'IPv4' && !entry.internal) {
        return entry.address;
      }
    }
  }
  return '127.0.0.1';
}

function hdcBin() {
  if (process.env.HDC) {
    return process.env.HDC;
  }
  const home = process.env.DEVECO_HOME || 'D:/Program Files/Huawei/DevEco Studio';
  return path.join(home, 'sdk', 'default', 'openharmony', 'toolchains', 'hdc.exe');
}

async function hdc(args) {
  const base = [hdcBin()];
  if (DEVICE) {
    base.push('-t', DEVICE);
  }
  const { stdout } = await run(base[0], base.slice(1).concat(args), { maxBuffer: 16 * 1024 * 1024 });
  return stdout;
}

async function readBundle() {
  try {
    const raw = await readFile(path.join(ROOT, 'AppScope', 'app.json5'), 'utf8');
    const match = raw.match(/"bundleName"\s*:\s*"([^"]+)"/);
    return match ? match[1] : BUNDLE;
  } catch (err) {
    return BUNDLE;
  }
}

function sleep(ms) {
  return new Promise((resolve) => setTimeout(resolve, ms));
}

async function main() {
  const bundle = await readBundle();
  const host = hostIpv4();
  const port = Number(process.env.REDIS_PORT || 6379);
  const password = process.env.REDIS_PASSWORD || '';

  console.log(`[engine] target ${host}:${port} bundle=${bundle}`);

  // 清掉上一轮报告，避免读到旧结果。
  const probeDir = path.join(ROOT, '.verify-engine');
  await mkdir(probeDir, { recursive: true });
  const localReport = path.join(probeDir, 'cj-probe.json');
  try {
    await run('powershell', ['-NoProfile', '-Command', `Remove-Item -LiteralPath '${localReport}' -ErrorAction SilentlyContinue`]);
  } catch (err) {
    // 报告不存在即可
  }

  // 清日志：否则可能捞到上一轮的 report 行，读到旧报告。
  await hdc(['shell', 'hilog', '-r']).catch(() => '');
  await hdc(['shell', 'aa', 'force-stop', bundle]).catch(() => '');
  const startArgs = ['shell', 'aa', 'start', '-a', 'EntryAbility', '-b', bundle,
    '--ps', 'cjProbe', '1', '--ps', 'cjHost', host, '--ps', 'cjPort', String(port),
    '--ps', 'cjSessionSmoke', '1'];
  if (password.length > 0) {
    startArgs.push('--ps', 'cjPassword', password);
  }
  await hdc(startArgs);

  // 从 hilog 里捞出报告路径（沙箱路径随包名/用户变化）。
  const deadline = Date.now() + TIMEOUT_MS;
  let remotePath = '';
  let hilogLine = '';
  while (Date.now() < deadline && remotePath.length === 0) {
    await sleep(1000);
    let dumped = '';
    try {
      dumped = await hdc(['shell', 'hilog', '-x']);
    } catch (err) {
      dumped = '';
    }
    const line = dumped.split(/\r?\n/).filter((item) => item.includes('cjProbe') && item.includes('report ok=')).pop();
    if (line !== undefined) {
      hilogLine = line;
      const match = line.match(/path=([^ ]+)/);
      if (match) {
        remotePath = match[1];
      }
      console.log('[engine] hilog: ' + line.replace(/^.*cjProbe\s*:\s*/, '').trim());
    }
  }
  ok('report path reported by hilog', remotePath.length > 0);

  // hilog 拿不到时退回约定的沙箱路径。
  if (remotePath.length === 0) {
    remotePath = `/data/app/el2/100/base/${bundle}/haps/entry/files/cj-probe.json`;
  }

  let report = null;
  const fetchDeadline = Date.now() + 15000;
  while (Date.now() < fetchDeadline && report === null) {
    try {
      await hdc(['file', 'recv', remotePath, localReport]);
      const raw = await readFile(localReport, 'utf8');
      report = JSON.parse(raw);
    } catch (err) {
      await sleep(1000);
    }
  }
  if (report === null && hilogLine.length > 0) {
    // 沙箱文件可能不允许 shell 读取；hilog 的 report 行包含完整 detail，可直接兜底。
    const detailMatch = hilogLine.match(/detail=([\s\S]*)$/);
    report = {
      ok: /report ok=true/.test(hilogLine),
      detail: detailMatch ? detailMatch[1].trim() : '',
      host,
      port
    };
    console.log('[engine] fallback report from hilog');
  }
  ok('probe report fetched', report !== null, remotePath);

  if (report === null) {
    finish();
    return;
  }

  const detail = String(report.detail || '');
  console.log('[engine] detail: ' + detail);
  const field = (name) => {
    const match = detail.match(new RegExp(name + '=([^ ]+)'));
    return match ? match[1] : '';
  };

  ok('probe root ok', report.ok === true, detail);
  ok('4.1 state events connecting>connected>idle', /connecting/.test(field('states')) &&
    /connected/.test(field('states')) && /idle/.test(field('states')), field('states'));
  ok('4.2 timeout surfaced', field('timeout') === 'timeout', field('timeout'));
  ok('4.3 scan interleaves with other commands', field('scanConc') === 'ok', field('scanConc'));
  ok('4.3 logical db switch takes effect', field('select') === 'ok', field('select'));
  ok('4.4 read-only guard rejects writes', field('guard') === 'read_only', field('guard'));
  ok('6.3 exact subscription push', field('pubsub') === 'ok', field('pubsub'));
  ok('6.3 pattern subscription push', field('pattern') === 'ok', field('pattern'));
  ok('interop type mapping', field('types') === 'ban', field('types'));
  const smoke = (detail.match(/smoke=([^ ]+)/) || [])[1] || '';
  ok('7.3 UI 同款会话适配器可用',
    smoke.startsWith('ping:PONG') && /,keys:\d+/.test(smoke) && /,db:\d+/.test(smoke), smoke || detail);

  finish();
}

function finish() {
  console.log(`\n[engine] checks=${checks} failures=${failures.length}`);
  for (const failure of failures) {
    console.error('  FAIL ' + failure);
  }
  if (failures.length > 0) {
    process.exitCode = 1;
    return;
  }
  console.log('[engine] all checks passed');
}

main().catch((err) => {
  console.error('[engine] fatal: ' + (err && err.stack ? err.stack : String(err)));
  process.exitCode = 1;
});
