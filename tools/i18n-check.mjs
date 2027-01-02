#!/usr/bin/env node
// 五语文案目录校验、仓颉表生成与源码硬编码扫描。
// 用法：
//   node tools/i18n-check.mjs                 校验 JSON 并生成 engine/src/i18n/catalog_*.cj
//   node tools/i18n-check.mjs --check         校验 JSON、生成物漂移与硬编码扫描（CI / 测试入口）
//   node tools/i18n-check.mjs --scan          只运行硬编码扫描并输出基线报告
//   node tools/i18n-check.mjs --update-baseline 用当前扫描结果刷新 i18n/baseline.json
import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

const ROOT = path.resolve(path.dirname(fileURLToPath(import.meta.url)), '..');
const I18N_DIR = path.join(ROOT, 'i18n');
const GENERATED_DIR = path.join(ROOT, 'engine', 'src', 'i18n');
const BASELINE_PATH = path.join(I18N_DIR, 'baseline.json');

const LANGS = [
  { code: 'zh-Hans', file: 'zh-Hans.json', generated: 'catalog_zh_hans.cj', fn: 'catalogZhHans' },
  { code: 'zh-Hant', file: 'zh-Hant.json', generated: 'catalog_zh_hant.cj', fn: 'catalogZhHant' },
  { code: 'ja', file: 'ja.json', generated: 'catalog_ja.cj', fn: 'catalogJa' },
  { code: 'ko', file: 'ko.json', generated: 'catalog_ko.cj', fn: 'catalogKo' },
  { code: 'en', file: 'en.json', generated: 'catalog_en.cj', fn: 'catalogEn' }
];

const BASE_LANG = 'zh-Hans';
const SCAN_ROOTS = ['entry/src/main/cangjie', 'engine/src'];
const SCAN_EXCLUDE = [
  /(^|\/)test\//,
  /_test\.cj$/,
  /^engine\/src\/i18n\/catalog_[^/]+\.cj$/
];
const CJK_RE = /[\u3400-\u4dbf\u4e00-\u9fff]/;
const STRING_RE = /"(?:[^"\\]|\\.)*"/g;
const PLACEHOLDER_RE = /\{(\d+)\}/g;
const MARKER_RE = /\/\/\s*i18n-ignore:\s*([A-Za-z0-9_-]+)/;
const ALLOWED_MARKERS = new Set(['log', 'tech']);

function rel(p) {
  return path.relative(ROOT, p).split(path.sep).join('/');
}

function walk(dir, out) {
  if (!fs.existsSync(dir)) return;
  for (const entry of fs.readdirSync(dir, { withFileTypes: true })) {
    const full = path.join(dir, entry.name);
    if (entry.isDirectory()) {
      walk(full, out);
    } else if (entry.isFile() && entry.name.endsWith('.cj')) {
      out.push(full);
    }
  }
}

function escapeCangjie(value) {
  return value
    .replace(/\\/g, '\\\\')
    .replace(/"/g, '\\"')
    .replace(/\r/g, '\\r')
    .replace(/\n/g, '\\n')
    .replace(/\t/g, '\\t');
}

function placeholdersOf(value) {
  const set = new Set();
  let m;
  PLACEHOLDER_RE.lastIndex = 0;
  while ((m = PLACEHOLDER_RE.exec(value)) !== null) {
    set.add(m[1]);
  }
  return [...set].sort((a, b) => Number(a) - Number(b));
}

function loadCatalog(lang) {
  const file = path.join(I18N_DIR, lang.file);
  const errors = [];
  if (!fs.existsSync(file)) {
    errors.push(`[${lang.code}] 缺少文案文件 ${rel(file)}`);
    return { values: {}, errors };
  }
  const raw = fs.readFileSync(file, 'utf8');
  const lines = raw.split(/\r?\n/);
  const seen = new Map();
  for (const line of lines) {
    const m = /^\s*"((?:[^"\\]|\\.)*)"\s*:/.exec(line);
    if (m) {
      const key = m[1];
      seen.set(key, (seen.get(key) ?? 0) + 1);
    }
  }
  for (const [key, count] of seen) {
    if (count > 1) errors.push(`[${lang.code}] 重复键：${key}（出现 ${count} 次）`);
  }
  let parsed;
  try {
    parsed = JSON.parse(raw);
  } catch (err) {
    errors.push(`[${lang.code}] JSON 解析失败：${err.message}`);
    return { values: {}, errors };
  }
  if (!parsed || typeof parsed !== 'object' || Array.isArray(parsed)) {
    errors.push(`[${lang.code}] 顶层必须为 JSON 对象`);
    return { values: {}, errors };
  }
  const values = {};
  for (const [key, value] of Object.entries(parsed)) {
    if (typeof value !== 'string') {
      errors.push(`[${lang.code}] ${key} 的值必须为字符串`);
      continue;
    }
    if (value.trim().length === 0) {
      errors.push(`[${lang.code}] ${key} 为空值`);
      continue;
    }
    if (value.includes('$')) {
      errors.push(`[${lang.code}] ${key} 的文案包含 "$"，请改写以避免仓颉字符串插值歧义`);
      continue;
    }
    values[key] = value;
  }
  return { values, errors };
}

function validateCatalogs() {
  const errors = [];
  const catalogs = new Map();
  for (const lang of LANGS) {
    const { values, errors: errs } = loadCatalog(lang);
    errors.push(...errs);
    catalogs.set(lang.code, values);
  }
  const base = catalogs.get(BASE_LANG) ?? {};
  const baseKeys = new Set(Object.keys(base));
  for (const lang of LANGS) {
    const values = catalogs.get(lang.code) ?? {};
    const keys = new Set(Object.keys(values));
    for (const key of baseKeys) {
      if (!keys.has(key)) errors.push(`[${lang.code}] 缺少键：${key}`);
    }
    for (const key of keys) {
      if (!baseKeys.has(key)) errors.push(`[${lang.code}] 多出键：${key}`);
    }
  }
  if (errors.length === 0) {
    for (const key of [...baseKeys].sort()) {
      const expected = placeholdersOf(base[key]).join(',');
      for (const lang of LANGS) {
        if (lang.code === BASE_LANG) continue;
        const actual = placeholdersOf(catalogs.get(lang.code)[key]).join(',');
        if (actual !== expected) {
          errors.push(`[${lang.code}] 键 ${key} 占位符不一致：期望 {${expected}}，实际 {${actual}}`);
        }
      }
    }
  }
  return { errors, catalogs };
}

function renderCatalog(lang, values) {
  const keys = Object.keys(values).sort();
  const lines = [];
  lines.push(`// 由 tools/i18n-check.mjs 从 i18n/${lang.file} 生成，请勿手动修改。`);
  lines.push('package reddy_engine.i18n');
  lines.push('');
  lines.push('import std.collection.HashMap');
  lines.push('');
  lines.push(`func ${lang.fn}(): HashMap<String, String> {`);
  lines.push('    let out = HashMap<String, String>()');
  for (const key of keys) {
    lines.push(`    out["${escapeCangjie(key)}"] = "${escapeCangjie(values[key])}"`);
  }
  lines.push('    return out');
  lines.push('}');
  lines.push('');
  return lines.join('\n');
}

function generateCatalogs(catalogs) {
  const drift = [];
  fs.mkdirSync(GENERATED_DIR, { recursive: true });
  for (const lang of LANGS) {
    const content = renderCatalog(lang, catalogs.get(lang.code) ?? {});
    const target = path.join(GENERATED_DIR, lang.generated);
    if (fs.existsSync(target)) {
      const current = fs.readFileSync(target, 'utf8');
      if (current === content) continue;
    }
    fs.writeFileSync(target, content, 'utf8');
    drift.push(rel(target));
  }
  return drift;
}

function checkGenerated(catalogs) {
  const stale = [];
  for (const lang of LANGS) {
    const content = renderCatalog(lang, catalogs.get(lang.code) ?? {});
    const target = path.join(GENERATED_DIR, lang.generated);
    if (!fs.existsSync(target)) {
      stale.push(`${rel(target)}（缺失）`);
      continue;
    }
    if (fs.readFileSync(target, 'utf8') !== content) {
      stale.push(`${rel(target)}（与 i18n/${lang.file} 不一致）`);
    }
  }
  return stale;
}

function scanSources() {
  const files = [];
  for (const root of SCAN_ROOTS) walk(path.join(ROOT, root), files);
  files.sort();
  const violationsByFile = new Map();
  const markerErrors = [];
  for (const file of files) {
    const relative = rel(file);
    if (SCAN_EXCLUDE.some((re) => re.test(relative))) continue;
    const lines = fs.readFileSync(file, 'utf8').split(/\r?\n/);
    const hits = [];
    for (let i = 0; i < lines.length; i++) {
      const line = lines[i];
      const trimmed = line.trim();
      if (trimmed.length === 0) continue;
      if (trimmed.startsWith('//') || trimmed.startsWith('*') || trimmed.startsWith('/*') || trimmed.startsWith('*/')) {
        continue;
      }
      const marker = MARKER_RE.exec(line);
      if (marker) {
        if (!ALLOWED_MARKERS.has(marker[1])) {
          markerErrors.push(`${relative}:${i + 1} 未知的忽略原因 "${marker[1]}"（仅允许 ${[...ALLOWED_MARKERS].join('/')}）`);
          continue;
        }
        continue;
      }
      STRING_RE.lastIndex = 0;
      let m;
      let hasCjk = false;
      while ((m = STRING_RE.exec(line)) !== null) {
        if (CJK_RE.test(m[0])) {
          hasCjk = true;
          break;
        }
      }
      if (hasCjk) hits.push({ line: i + 1, text: trimmed });
    }
    if (hits.length > 0) violationsByFile.set(relative, hits);
  }
  return { violationsByFile, markerErrors };
}

function loadBaseline() {
  if (!fs.existsSync(BASELINE_PATH)) return { files: {} };
  try {
    const parsed = JSON.parse(fs.readFileSync(BASELINE_PATH, 'utf8'));
    if (!parsed || typeof parsed !== 'object' || typeof parsed.files !== 'object') return { files: {} };
    return parsed;
  } catch (err) {
    console.error(`[i18n] 读取基线失败：${rel(BASELINE_PATH)}：${err.message}`);
    return { files: {} };
  }
}

function reportScan({ verbose }) {
  const { violationsByFile, markerErrors } = scanSources();
  const baseline = loadBaseline();
  let failed = false;
  const rows = [];
  let total = 0;
  for (const [file, hits] of [...violationsByFile.entries()].sort((a, b) => a[0].localeCompare(b[0]))) {
    const entry = baseline.files[file] ?? {};
    const allowed = Number.isInteger(entry.allowed) ? entry.allowed : 0;
    const reason = entry.reason ?? '';
    total += hits.length;
    const over = hits.length > allowed;
    // 界面层不允许保留存量硬编码基线，用户可见中文必须入目录；
    // 仅日志/技术明细可用行级 // i18n-ignore: log|tech 豁免。
    const uiBaseline = file.startsWith('entry/src/main/cangjie/') && allowed > 0;
    if (over || uiBaseline) failed = true;
    rows.push({ file, count: hits.length, allowed, reason, over, uiBaseline, hits });
  }
  // 基线里列出但已无违规的文件
  for (const [file, entry] of Object.entries(baseline.files)) {
    if (!violationsByFile.has(file) && (entry.allowed ?? 0) > 0) {
      rows.push({ file, count: 0, allowed: entry.allowed, reason: entry.reason ?? '', over: false,
        uiBaseline: file.startsWith('entry/src/main/cangjie/'), stale: true, hits: [] });
    }
  }
  for (const row of rows) {
    if (row.uiBaseline) {
      failed = true;
      console.error(`[i18n] 界面文件存在存量基线：${row.file} 允许 ${row.allowed} 条（用户可见文案必须入目录）`);
    }
    if (row.count > row.allowed) {
      console.error(`[i18n] 超过基线：${row.file} 当前 ${row.count} 条 > 允许 ${row.allowed} 条`);
      for (const hit of row.hits) {
        console.error(`  ${row.file}:${hit.line}: ${hit.text}`);
      }
    } else if (row.stale) {
      console.warn(`[i18n] 基线可收紧：${row.file} 当前 0 条 < 允许 ${row.allowed} 条（--update-baseline 可刷新）`);
    } else if (verbose) {
      console.log(`  ${row.file}: ${row.count}/${row.allowed} 条${row.reason ? `（${row.reason}）` : ''}`);
    }
  }
  for (const err of markerErrors) {
    failed = true;
    console.error(`[i18n] ${err}`);
  }
  if (verbose) {
    console.log(`[i18n] 硬编码扫描：${violationsByFile.size} 个文件、${total} 条待迁移字面量`);
  }
  return { failed, violationsByFile };
}

function updateBaseline() {
  const { violationsByFile, markerErrors } = scanSources();
  if (markerErrors.length > 0) {
    for (const err of markerErrors) console.error(`[i18n] ${err}`);
    return false;
  }
  const old = loadBaseline();
  const files = {};
  for (const [file, hits] of [...violationsByFile.entries()].sort((a, b) => a[0].localeCompare(b[0]))) {
    files[file] = {
      allowed: hits.length,
      reason: old.files[file]?.reason ?? '存量待迁移：待替换为 tr()/tf()'
    };
  }
  fs.writeFileSync(BASELINE_PATH, JSON.stringify({ version: 1, files }, null, 2) + '\n', 'utf8');
  const total = [...violationsByFile.values()].reduce((sum, hits) => sum + hits.length, 0);
  console.log(`[i18n] 已更新基线 ${rel(BASELINE_PATH)}：${Object.keys(files).length} 个文件、${total} 条`);
  return true;
}

function main() {
  const args = new Set(process.argv.slice(2));
  const verbose = args.has('--verbose');
  if (args.has('--scan')) {
    const { failed } = reportScan({ verbose: true });
    process.exit(failed ? 1 : 0);
  }
  if (args.has('--update-baseline')) {
    const { errors } = validateCatalogs();
    if (errors.length > 0) {
      for (const err of errors) console.error(`[i18n] ${err}`);
      process.exit(1);
    }
    process.exit(updateBaseline() ? 0 : 1);
  }
  const { errors, catalogs } = validateCatalogs();
  if (errors.length > 0) {
    for (const err of errors) console.error(`[i18n] ${err}`);
    process.exit(1);
  }
  if (args.has('--check')) {
    let failed = false;
    const stale = checkGenerated(catalogs);
    if (stale.length > 0) {
      for (const item of stale) console.error(`[i18n] 生成物过期：${item}（请重新运行 node tools/i18n-check.mjs）`);
      failed = true;
    }
    if (reportScan({ verbose }).failed) failed = true;
    if (failed) process.exit(1);
    console.log('[i18n] 校验通过：五语文案一致、生成物最新、无超出基线的硬编码文案');
    process.exit(0);
  }
  const changed = generateCatalogs(catalogs);
  console.log(changed.length > 0 ? `[i18n] 已生成 ${changed.length} 个仓颉文案表` : '[i18n] 仓颉文案表已是最新');
  process.exit(0);
}

main();
