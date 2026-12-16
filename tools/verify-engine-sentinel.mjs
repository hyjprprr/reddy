#!/usr/bin/env node
/**
 * 仓颉引擎哨兵链路校验（真机）。
 *
 * 前置：tools/redis-sentinel.ps1 start/seed（1 主 6390 + 1 从 6391 + 哨兵 26379-26381）。
 * 设备端口与主机同名，哨兵返回的 master 地址 127.0.0.1:6390 才能直接命中 rport。
 *
 * 覆盖：哨兵建连、master 上 PING/读写、全量 SCAN、哨兵订阅收发；
 * SENTINEL_FAILOVER=1 时再触发一次主从切换并复查新 master。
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
const HOST = process.env.SENTINEL_HOST || '127.0.0.1';
const PORT = Number(process.env.SENTINEL_PORT || 26379);
const MASTER_NAME = process.env.SENTINEL_MASTER || 'mymaster';
const PASSWORD = process.env.REDIS_PASSWORD || '';
const PORTS = (process.env.SENTINEL_RPORTS || '6390,6391,26379,26380,26381')
  .split(',').map((p) => Number(p.trim()));
const DO_FAILOVER = process.env.SENTINEL_FAILOVER === '1';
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

async function runProbe(bundle) {
  await hdc(['shell', 'hilog', '-r']).catch(() => '');
  await hdc(['shell', 'aa', 'force-stop', bundle]).catch(() => '');
  const startArgs = ['shell', 'aa', 'start', '-a', 'EntryAbility', '-b', bundle,
    '--ps', 'cjProbe', '1', '--ps', 'cjTopology', 'sentinel',
    '--ps', 'cjHost', HOST, '--ps', 'cjPort', String(PORT),
    '--ps', 'cjMasterName', MASTER_NAME, '--ps', 'cjSessionSmoke', '1', '--ps', 'cjSubSmoke', '1'];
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
      console.log('[sentinel] ' + line.replace(/^.*cjProbe\s*:\s*/, '').trim());
    }
  }
  return detail;
}

async function main() {
  const bundle = await readBundle();
  const created = [];
  try {
    for (const port of PORTS) {
      await hdc(['rport', `tcp:${port}`, `tcp:${port}`]).catch(() => '');
      created.push(port);
    }

    const detail = await runProbe(bundle);
    ok('probe detail captured', detail.length > 0);
    ok('sentinel session connects + PING', /smoke=ping:PONG/.test(detail), detail);
    ok('sentinel resolves master role', /,role:master/.test(detail), detail);
    ok('write/read through master', /,get:v-sentinel/.test(detail), detail);
    const keysMatch = detail.match(/,keys:(\d+)/);
    ok('scan sees seeded keys', keysMatch !== null && Number(keysMatch[1]) >= 3,
      keysMatch === null ? detail : keysMatch[1]);
    ok('sentinel subscription receives message',
      /sub=ok:ui:probe:sentinel:hello-sentinel/.test(detail), detail);

    if (DO_FAILOVER) {
      console.log('[sentinel] triggering failover...');
      await run('powershell', ['-NoProfile', '-File', path.join(ROOT, 'tools/redis-sentinel.ps1'), 'failover'],
        { cwd: ROOT });
      await sleep(2000);
      const after = await runProbe(bundle);
      ok('after failover: session still reaches a master', /smoke=ping:PONG/.test(after) && /,role:master/.test(after), after);
      ok('after failover: write/read still works', /,get:v-sentinel/.test(after), after);
    }
  } finally {
    for (const port of created) {
      await hdc(['rport', 'rm', `tcp:${port} tcp:${port}`]).catch(() => '');
    }
  }

  console.log(`\n[sentinel] checks=${checks} failures=${failures.length}`);
  for (const failure of failures) {
    console.error('  FAIL ' + failure);
  }
  if (failures.length > 0) {
    process.exitCode = 1;
    return;
  }
  console.log('[sentinel] all checks passed');
}

main().catch((err) => {
  console.error('[sentinel] fatal: ' + (err && err.stack ? err.stack : String(err)));
  process.exitCode = 1;
});
