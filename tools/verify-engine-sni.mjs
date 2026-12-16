#!/usr/bin/env node
/**
 * 仓颉引擎 TLS/SNI 端到端校验（真机）。
 *
 * 流程：
 *   1. 本机起 mock-tls（自签名证书，SAN 含 DNS:localhost）；
 *   2. hdc rport 把设备端口反向转发到本机 mock-tls；
 *   3. 拉起应用跑自检，传入 base64 CA 与域名 localhost；
 *   4. 引擎 TLS 探针连接后在通道内发 `SNI` 命令，服务端回显握手收到的 SNI；
 *   5. 断言报告含 `sni=localhost`，且 mock-tls 侧也观察到 `SNI:localhost`。
 *
 * 用法：
 *   REDIS_HOST=127.0.0.1 REDIS_PORT=16379 REDIS_PASSWORD=xxx node tools/verify-engine-sni.mjs
 * 前置：Redis 已通过 `hdc rport tcp:16379 tcp:6379` 暴露给设备（或直接可达）。
 */
import { execFile, spawn } from 'node:child_process';
import { promisify } from 'node:util';
import { readFile } from 'node:fs/promises';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

const run = promisify(execFile);
const ROOT = path.dirname(path.dirname(fileURLToPath(import.meta.url)));
const DEVICE = process.env.DEVICE || '';
const BUNDLE = process.env.BUNDLE_NAME || 'com.nyaquqi.reddy';
const TLS_PORT = Number(process.env.CJ_TLS_PORT || 16380);
const SNI_NAME = process.env.CJ_TLS_NAME || 'localhost';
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
  const host = process.env.REDIS_HOST || '127.0.0.1';
  const port = Number(process.env.REDIS_PORT || 16379);
  const password = process.env.REDIS_PASSWORD || '';
  const caPem = await readFile(path.join(ROOT, 'tools/tls/cert.pem'), 'utf8');
  const caB64 = Buffer.from(caPem, 'utf8').toString('base64');
  let serverSniSeen = false;

  const mock = spawn(process.execPath, [path.join(ROOT, 'tools/mock-tls.mjs'), String(TLS_PORT)], {
    cwd: ROOT,
    stdio: ['ignore', 'pipe', 'pipe']
  });
  mock.stdout.on('data', (chunk) => {
    const text = chunk.toString('utf8');
    if (text.includes('SNI:' + SNI_NAME)) {
      serverSniSeen = true;
    }
  });

  try {
    await sleep(800);
    await hdc(['rport', `tcp:${TLS_PORT}`, `tcp:${TLS_PORT}`]).catch(() => '');
    await hdc(['shell', 'hilog', '-r']).catch(() => '');
    await hdc(['shell', 'aa', 'force-stop', bundle]).catch(() => '');
    const startArgs = ['shell', 'aa', 'start', '-a', 'EntryAbility', '-b', bundle,
      '--ps', 'cjProbe', '1', '--ps', 'cjHost', host, '--ps', 'cjPort', String(port),
      '--ps', 'cjTlsPort', String(TLS_PORT), '--ps', 'cjTlsName', SNI_NAME, '--ps', 'cjTlsCaB64', caB64];
    if (password.length > 0) {
      startArgs.push('--ps', 'cjPassword', password);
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
        console.log('[sni] ' + line.replace(/^.*cjProbe\s*:\s*/, '').trim());
      }
    }

    ok('probe detail captured', detail.length > 0);
    ok('TLS handshake + PING', /tls=ping=PONG/.test(detail), detail);
    ok('SNI echoed equals domain', detail.includes('sni=' + SNI_NAME), detail);
    ok('server observed SNI', serverSniSeen, 'mock-tls stdout');
  } finally {
    mock.kill();
    await hdc(['rport', 'rm', `tcp:${TLS_PORT} tcp:${TLS_PORT}`]).catch(() => '');
  }

  console.log(`\n[sni] checks=${checks} failures=${failures.length}`);
  for (const failure of failures) {
    console.error('  FAIL ' + failure);
  }
  if (failures.length > 0) {
    process.exitCode = 1;
    return;
  }
  console.log('[sni] all checks passed');
}

main().catch((err) => {
  console.error('[sni] fatal: ' + (err && err.stack ? err.stack : String(err)));
  process.exitCode = 1;
});
