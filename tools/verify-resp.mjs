/**
 * 协议层本地校验脚本（不依赖 HarmonyOS SDK）。
 *
 * 工程里没有 hvigorw 与 SDK 时无法跑 Hypium，但协议层与脱敏是纯函数，
 * 可以用 Node 的类型剥离能力直接执行同一份 .ets 源码：
 *   1. 把 .ets 复制为 .ts，并补全相对导入的扩展名；
 *   2. 复用 entry/src/test/cases 下的同一批用例；
 *   3. 输出与 Hypium 等价的断言结果。
 *
 * 用法： node --experimental-strip-types --no-warnings tools/verify-resp.mjs
 */
import { mkdir, rm, writeFile, readFile, readdir } from 'node:fs/promises';
import { join, dirname } from 'node:path';
import { fileURLToPath, pathToFileURL } from 'node:url';

const HERE = dirname(fileURLToPath(import.meta.url));
const ROOT = join(HERE, '..');
const OUT = join(ROOT, '.verify');

/**
 * 供 `npx tsc -p .verify` 做类型检查用；运行时校验只依赖 Node 的类型剥离。
 * 这里用的是标准 TypeScript 严格模式，比 ArkTS 宽松一些（ArkTS 还禁止 any、
 * 结构类型等），但足以发现类型不匹配、漏导入、可空值未处理这类问题。
 */
const TSCONFIG = `${JSON.stringify({
  compilerOptions: {
    target: 'ES2022',
    module: 'ESNext',
    moduleResolution: 'Bundler',
    strict: true,
    noEmit: true,
    skipLibCheck: true,
    allowImportingTsExtensions: true,
    types: []
  },
  include: ['**/*.ts', '**/*.d.ts']
}, null, 2)}\n`;

/**
 * 只为类型检查提供的系统模块声明。运行时不会加载该文件，
 * 存在的意义是让 tsc 能检查 Logger 的用法，而不是被 SDK 缺失挡住。
 */
const HILOG_STUB = `declare module '@ohos.hilog' {
  export interface Hilog {
    debug(domain: number, tag: string, format: string, ...args: string[]): void;
    info(domain: number, tag: string, format: string, ...args: string[]): void;
    warn(domain: number, tag: string, format: string, ...args: string[]): void;
    error(domain: number, tag: string, format: string, ...args: string[]): void;
  }
  export const hilog: Hilog;
}
`;

async function copyTree(srcRel, dstRel) {
  const src = join(ROOT, srcRel);
  const dst = join(OUT, dstRel);
  await mkdir(dst, { recursive: true });
  const entries = await readdir(src, { withFileTypes: true });
  for (const entry of entries) {
    const childSrc = join(src, entry.name);
    const childDstRel = join(dstRel, entry.name);
    if (entry.isDirectory()) {
      await copyTree(join(srcRel, entry.name), childDstRel);
      continue;
    }
    if (!entry.name.endsWith('.ets')) continue;
    const code = await readFile(childSrc, 'utf8');
    const target = join(OUT, childDstRel.replace(/\.ets$/, '.ts'));
    await mkdir(dirname(target), { recursive: true });
    await writeFile(target, rewriteImports(code), 'utf8');
  }
}

/** 给相对导入补上 .ts：Node 的 ESM 解析要求显式扩展名。 */
function rewriteImports(code) {
  return code.replace(/(\bfrom\s+['"])(\.[^'"]+)(['"])/g, (whole, pre, spec, post) => {
    if (/\.[A-Za-z0-9]+$/.test(spec)) return whole;
    return pre + spec + '.ts' + post;
  });
}

const failures = [];
let checks = 0;

function eq(label, actual, expected) {
  checks += 1;
  if (actual !== expected) {
    failures.push(label + ' -> expected ' + JSON.stringify(expected) + ' got ' + JSON.stringify(actual));
  }
}

function truthy(label, value) {
  checks += 1;
  if (!value) failures.push(label + ' -> expected true');
}

function group(name) {
  return (count, total) => {
    const status = count === total ? 'PASS' : 'FAIL';
    console.log(`  ${status}  ${name}  ${count}/${total}`);
  };
}

async function main() {
  await rm(OUT, { recursive: true, force: true });
  await writeFile(join(OUT, 'package.json'), '{"type":"module"}', 'utf8').catch(async () => {
    await mkdir(OUT, { recursive: true });
    await writeFile(join(OUT, 'package.json'), '{"type":"module"}', 'utf8');
  });
  await writeFile(join(OUT, 'tsconfig.json'), TSCONFIG, 'utf8');
  await writeFile(join(OUT, 'ohos-stubs.d.ts'), HILOG_STUB, 'utf8');

  await copyTree('entry/src/main/ets/protocol', 'protocol');
  await copyTree('entry/src/main/ets/common', 'common');
  await copyTree('entry/src/test/cases', 'cases');

  const mod = (rel) => import(pathToFileURL(join(OUT, rel)).href);
  const parserMod = await mod('protocol/resp/RespParser.ts');
  const debugMod = await mod('protocol/resp/RespDebug.ts');
  const utf8Mod = await mod('protocol/resp/Utf8.ts');
  const encoderMod = await mod('protocol/resp/RespEncoder.ts');
  const redactMod = await mod('common/logger/Redact.ts');
  const casesMod = await mod('cases/RespCases.ts');
  const redactCasesMod = await mod('cases/RedactCases.ts');

  const { RespStreamParser, STATUS_VALUE, STATUS_ERROR, STATUS_NEED_MORE } = parserMod;
  const { debugValue } = debugMod;
  const { utf8Encode, utf8Decode } = utf8Mod;
  const { encodeCommand, encodeCommandBinary } = encoderMod;
  const { redactArgs, redactLine } = redactMod;

  const describe = (result) =>
    result.status === STATUS_VALUE && result.value ? debugValue(result.value) : result.status;

  console.log('\nredis_easy · 协议层本地校验\n');

  // 1. 全类型单包解析
  {
    let ok = 0;
    for (const c of casesMod.PARSE_CASES) {
      const parser = new RespStreamParser();
      for (const chunk of c.chunks) parser.push(utf8Encode(chunk));
      const r = parser.next();
      const got = describe(r);
      eq(`[parse] ${c.name}`, got, c.expected);
      eq(`[parse] ${c.name} 残留`, parser.pending(), 0);
      if (got === c.expected) ok += 1;
    }
    group('单包解析（全类型）')(ok, casesMod.PARSE_CASES.length);
  }

  // 2. 二进制 bulk
  {
    let ok = 0;
    for (const c of casesMod.BINARY_PARSE_CASES) {
      const parser = new RespStreamParser();
      parser.push(new Uint8Array(c.payload));
      const got = describe(parser.next());
      eq(`[binary] ${c.name}`, got, c.expected);
      if (got === c.expected) ok += 1;
    }
    group('二进制 bulk 解析')(ok, casesMod.BINARY_PARSE_CASES.length);
  }

  // 3. 逐字节切分（半包）
  {
    let ok = 0;
    let prefixes = 0;
    for (const sc of casesMod.SPLIT_CASES) {
      const bytes = utf8Encode(sc.frame);
      const parser = new RespStreamParser();
      let prefixOk = true;
      for (let i = 0; i < bytes.length - 1; i++) {
        parser.push(new Uint8Array([bytes[i]]));
        const r = parser.next();
        prefixes += 1;
        if (r.status !== STATUS_NEED_MORE) {
          prefixOk = false;
          eq(`[split] ${sc.name} 前缀 ${i}`, r.status, STATUS_NEED_MORE);
        }
      }
      parser.push(new Uint8Array([bytes[bytes.length - 1]]));
      const got = describe(parser.next());
      eq(`[split] ${sc.name} 完整帧`, got, sc.expected);
      if (got === sc.expected && prefixOk) ok += 1;
    }
    group('逐字节切分（半包）')(ok, casesMod.SPLIT_CASES.length);
    console.log(`         覆盖 ${prefixes} 个截断位置`);
  }

  // 4. 粘包
  {
    const parser = new RespStreamParser();
    parser.push(utf8Encode('+OK\r\n:7\r\n'));
    eq('[pipe] 第一个', describe(parser.next()), '+OK');
    eq('[pipe] 第二个', describe(parser.next()), ':7');
    eq('[pipe] 已排空', parser.next().status, STATUS_NEED_MORE);
    group('粘包两条响应')(2, 2);
  }

  // 5. 非法输入
  {
    let ok = 0;
    for (const c of casesMod.FAULT_CASES) {
      const parser = new RespStreamParser();
      parser.push(utf8Encode(c.bytes));
      const r = parser.next();
      const statusOk = r.status === STATUS_ERROR;
      eq(`[fault] ${c.name} 状态`, r.status, STATUS_ERROR);
      truthy(`[fault] ${c.name} 消息含「${c.fragment}」`, r.message.includes(c.fragment));
      eq(`[fault] ${c.name} 清空缓冲`, parser.pending(), 0);
      if (statusOk && r.message.includes(c.fragment)) ok += 1;
    }
    group('非法输入防护')(ok, casesMod.FAULT_CASES.length);
  }

  // 6. 嵌套深度
  {
    const parser = new RespStreamParser();
    parser.push(utf8Encode(casesMod.deepNesting(100)));
    const r = parser.next();
    eq('[depth] 状态', r.status, STATUS_ERROR);
    truthy('[depth] 消息', r.message.includes('nesting depth'));
    group('嵌套深度上限')(r.status === STATUS_ERROR ? 1 : 0, 1);
  }

  // 7. 编码
  {
    let ok = 0;
    for (const c of casesMod.ENCODE_CASES) {
      const wire = utf8Decode(encodeCommand(c.args));
      eq(`[encode] ${c.name}`, wire, c.expected);
      if (wire === c.expected) ok += 1;
    }
    group('命令编码')(ok, casesMod.ENCODE_CASES.length);
  }

  // 8. 二进制往返
  {
    const bytes = encodeCommandBinary(casesMod.BINARY_ARGS);
    const parser = new RespStreamParser();
    parser.push(bytes);
    const got = describe(parser.next());
    eq('[roundtrip] 二进制参数', got, casesMod.BINARY_ARGS_EXPECTED);
    group('二进制编码往返')(got === casesMod.BINARY_ARGS_EXPECTED ? 1 : 0, 1);
  }

  // 9. 脱敏
  {
    let ok = 0;
    for (const c of redactCasesMod.REDACT_ARG_CASES) {
      const got = redactArgs(c.args).join('|');
      eq(`[redact] ${c.name}`, got, c.expected);
      if (got === c.expected) ok += 1;
    }
    group('命令参数脱敏')(ok, redactCasesMod.REDACT_ARG_CASES.length);
  }
  {
    let ok = 0;
    for (const c of redactCasesMod.REDACT_LINE_CASES) {
      const got = redactLine(c.input);
      eq(`[redact] ${c.name}`, got, c.expected);
      if (got === c.expected) ok += 1;
    }
    group('日志文本脱敏')(ok, redactCasesMod.REDACT_LINE_CASES.length);
  }
  {
    const leaks = [];
    for (const c of redactCasesMod.REDACT_ARG_CASES) {
      if (redactArgs(c.args).join(' ').includes(redactCasesMod.SECRET_TEXT)) leaks.push(c.name);
    }
    for (const c of redactCasesMod.REDACT_LINE_CASES) {
      if (redactLine(c.input).includes(redactCasesMod.SECRET_TEXT)) leaks.push(c.name);
    }
    eq('[redact] 无明文泄漏', leaks.join(','), '');
    group('明文泄漏检查')(leaks.length === 0 ? 1 : 0, 1);
  }

  console.log('');
  if (failures.length === 0) {
    console.log(`全部通过：${checks} 项断言`);
    if (process.env.KEEP !== '1') {
      await rm(OUT, { recursive: true, force: true });
    }
    return;
  }
  console.log(`失败 ${failures.length} 项 / 共 ${checks} 项断言：`);
  for (const f of failures) console.log('  · ' + f);
  process.exitCode = 1;
}

main().catch((e) => {
  console.error('校验脚本自身失败：', e);
  process.exitCode = 2;
});
