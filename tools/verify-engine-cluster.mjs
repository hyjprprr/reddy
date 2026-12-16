#!/usr/bin/env node
/**
 * 仓颉引擎集群链路校验（真机）。
 *
 * 前置：本机已按 tools/redis-cluster.ps1 启动 3 主集群（7001-7003）并灌入
 * `ui:cluster:k1..k6` / `ui:cluster:hash` / `ui:cluster:list`。
 *
 * 流程：hdc rport 把设备 7001-7003 映射到本机同名端口（集群节点通告的是
 * 127.0.0.1:700x，所以必须保持端口一致）；拉起应用后走 UI 同款
 * CangjieSession(cluster)：连接、PING、集群全量 SCAN、CLUSTER INFO、跨槽 GET。
 */
import { execFile } from 'node:child_process';
import { promisify } from 'node:util';
import { readFile } from 'node:fs/promises';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

const run = promisify(execFile);
const ROOT = path.dirname(path.dirname(fileURLToPath(import.meta.url)));
const DEVICE = process.env.DEVICE || '';
const BUNDLE = process.env.BUNDLE_NAME || 'com.nyaquqi.reddy';
const PORTS = (process.env.CLUSTER_PORTS || '7001,7002,7003').split(',').map((p) => Number(p.trim()));
const HOST = process.env.CLUSTER_HOST || '127.0.0.1';
const PASSWORD = process.env.REDIS_PASSWORD || '';
const PROBE_KEY = process.env.CLUSTER_KEY || 'ui:cluster:k1';
const EXPECTED_VALUE = process.env.CLUSTER_VALUE || 'v1';
const TIMEOUT_MS = Number(process.env.PROBE_TIMEOUT_MS || 60000);

const failures = [];
let checks = 0;

function ok(label, condition, extra) {
  checks += 1;
  if (!condition) {
    failures.push(label + (extra === undefined ? '' : ' -> ' + extra));
  }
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
  const created = [];
  try {
    for (const port of PORTS) {
      await hdc(['rport', `tcp:${port}`, `tcp:${port}`]).catch(() => '');
      created.push(port);
    }
    await hdc(['shell', 'hilog', '-r']).catch(() => '');
    await hdc(['shell', 'aa', 'force-stop', bundle]).catch(() => '');
    const startArgs = ['shell', 'aa', 'start', '-a', 'EntryAbility', '-b', bundle,
      '--ps', 'cjProbe', '1', '--ps', 'cjTopology', 'cluster',
      '--ps', 'cjHost', HOST, '--ps', 'cjPort', String(PORTS[0]),
      '--ps', 'cjSessionSmoke', '1', '--ps', 'cjProbeKey', PROBE_KEY, '--ps', 'cjSubSmoke', '1'];
    if (PASSWORD.length > 0) {
      startArgs.push('--ps', 'cjPassword', PASSWORD);
    }
    await hdc(startArgs);

    const deadline = Date.now() + TIMEOUT_MS;
    let detail = '';
    while (Date.now() < deadline && detail.length === 0) {
      await sleep(1000);
      let dumped = '';
      try {
        dumped = await hdc(['shell', 'hilog', '-x']);
      } catch (err) {
        dumped = '';
      }
      const line = dumped.split(/\r?\n/).filter((item) => item.includes('cjProbe') && item.includes('report ok=')).pop();
      if (line !== undefined) {
        const match = line.match(/detail=([\s\S]*)$/);
        detail = match ? match[1].trim() : '';
        console.log('[cluster] ' + line.replace(/^.*cjProbe\s*:\s*/, '').trim());
      }
    }

    ok('probe detail captured', detail.length > 0);
    ok('cluster session connects + PING', /smoke=ping:PONG/.test(detail), detail);
    ok('cluster state ok', /,state:ok/.test(detail), detail);
    ok('cross-slot GET routed', new RegExp(`,get:${EXPECTED_VALUE}`).test(detail), detail);
    const keysMatch = detail.match(/,keys:(\d+)/);
    ok('cluster-wide SCAN covers all masters', keysMatch !== null && Number(keysMatch[1]) >= 8,
      keysMatch === null ? detail : keysMatch[1]);
    ok('cluster subscription receives message',
      /sub=ok:ui:probe:cluster:hello-cluster/.test(detail), detail);
  } finally {
    for (const port of created) {
      await hdc(['rport', 'rm', `tcp:${port} tcp:${port}`]).catch(() => '');
    }
  }

  console.log(`\n[cluster] checks=${checks} failures=${failures.length}`);
  for (const failure of failures) {
    console.error('  FAIL ' + failure);
  }
  if (failures.length > 0) {
    process.exitCode = 1;
    return;
  }
  console.log('[cluster] all checks passed');
}

main().catch((err) => {
  console.error('[cluster] fatal: ' + (err && err.stack ? err.stack : String(err)));
  process.exitCode = 1;
});
