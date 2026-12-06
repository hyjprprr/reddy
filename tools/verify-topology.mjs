/**
 * 拓扑与重连的本地校验：Sentinel 地址解析、主节点切换、退避重连循环。
 *
 * 这几件事的共同点是「真实环境难以稳定复现」：让 Sentinel 连续做十次切换要等十几分钟，
 * 断网重连还要真的拔网线。所以把判断逻辑抽出来，用假服务端与假定时器在毫秒级跑完；
 * 真机上只留一条「连真 Sentinel + 手动 FAILOVER」做端到端确认。
 *
 * 用法： node --experimental-strip-types --no-warnings tools/verify-topology.mjs
 */
import { mkdir, rm, writeFile, readFile, readdir } from 'node:fs/promises';
import { join, dirname } from 'node:path';
import { fileURLToPath, pathToFileURL } from 'node:url';

const HERE = dirname(fileURLToPath(import.meta.url));
const ROOT = join(HERE, '..');
const OUT = join(ROOT, '.verify-topo');

function rewriteImports(code) {
  return code.replace(/(\bfrom\s+['"])(\.[^'"]+)(['"])/g, (whole, pre, spec, post) => {
    if (/\.[A-Za-z0-9]+$/.test(spec)) return whole;
    return pre + spec + '.ts' + post;
  });
}

async function copyTree(srcRel, dstRel) {
  const src = join(ROOT, srcRel);
  const dst = join(OUT, dstRel);
  await mkdir(dst, { recursive: true });
  for (const entry of await readdir(src, { withFileTypes: true })) {
    const childRel = join(srcRel, entry.name);
    if (entry.isDirectory()) {
      await copyTree(childRel, join(dstRel, entry.name));
      continue;
    }
    if (!entry.name.endsWith('.ets')) continue;
    await copyOne(childRel, join(dstRel, entry.name.replace(/\.ets$/, '.ts')));
  }
}

async function copyOne(srcRel, dstRel) {
  const code = await readFile(join(ROOT, srcRel), 'utf8');
  const target = join(OUT, dstRel);
  await mkdir(dirname(target), { recursive: true });
  await writeFile(target, rewriteImports(code), 'utf8');
}

const failures = [];
let checks = 0;

function eq(label, actual, expected) {
  checks += 1;
  if (actual !== expected) {
    failures.push(label + ' -> expected ' + JSON.stringify(expected) + ' got ' + JSON.stringify(actual));
  }
}

function ok(label, value) {
  checks += 1;
  if (!value) failures.push(label + ' -> expected truthy, got ' + JSON.stringify(value));
}

function group(name) {
  return (count, total) => {
    console.log(`  ${count === total ? 'PASS' : 'FAIL'}  ${name}  ${count}/${total}`);
  };
}

/** 假定时器：把 10 次重连压缩成一瞬间，同时保留「第几次等多久」的真实记录。 */
function fakeTimers() {
  const slots = [];
  return {
    set(callback, ms) {
      slots.push({ callback, ms });
      return slots.length;
    },
    clear(id) {
      if (id >= 1 && id <= slots.length) slots[id - 1] = null;
    },
    delays() {
      return slots.filter((s) => s !== null).map((s) => s.ms);
    },
    pending() {
      return slots.filter((s) => s !== null).length;
    },
    /** 逐个触发已排期的回调，直到没有新的排期（每次触发后把微任务排空）。 */
    async flush() {
      for (let guard = 0; guard < 1000; guard++) {
        const index = slots.findIndex((s) => s !== null);
        if (index < 0) return;
        const slot = slots[index];
        slots[index] = null;
        slot.callback();
        await new Promise((resolve) => setImmediate(resolve));
      }
      throw new Error('假定时器没有收敛，重连循环可能死循环');
    }
  };
}

async function main() {
  await rm(OUT, { recursive: true, force: true });
  await mkdir(OUT, { recursive: true });
  await writeFile(join(OUT, 'package.json'), '{"type":"module"}', 'utf8');
  await writeFile(join(OUT, 'tsconfig.json'), JSON.stringify({
    compilerOptions: {
      target: 'ES2022', module: 'ESNext', moduleResolution: 'Bundler', strict: true,
      noEmit: true, skipLibCheck: true, allowImportingTsExtensions: true, types: []
    },
    include: ['**/*.ts']
  }, null, 2), 'utf8');

  await copyTree('entry/src/main/ets/protocol/resp', 'protocol/resp');
  await copyOne('entry/src/main/ets/service/connection/ConnectionOptions.ets',
    'service/connection/ConnectionOptions.ts');
  await copyOne('entry/src/main/ets/service/connection/Handshake.ets', 'service/connection/Handshake.ts');
  await copyOne('entry/src/main/ets/service/connection/Router.ets', 'service/connection/Router.ts');
  // Router 里所有执行路径都会调 assertWritable，这个依赖也得一起拷，
  // 否则 Router.ts 会 import 一个不存在的路径（ERR_MODULE_NOT_FOUND）
  await copyOne('entry/src/main/ets/domain/policy/CommandPolicy.ets', 'domain/policy/CommandPolicy.ts');
  await copyOne('entry/src/main/ets/service/connection/Sentinel.ets', 'service/connection/Sentinel.ts');
  await copyOne('entry/src/main/ets/service/connection/Reconnect.ets', 'service/connection/Reconnect.ts');

  const mod = (rel) => import(pathToFileURL(join(OUT, rel)).href);
  const parserMod = await mod('protocol/resp/RespParser.ts');
  const sentinelMod = await mod('service/connection/Sentinel.ts');
  const reconnectMod = await mod('service/connection/Reconnect.ts');
  const optMod = await mod('service/connection/ConnectionOptions.ts');

  const { RespStreamParser, STATUS_VALUE } = parserMod;
  const {
    parseMasterAddress, isSentinelMasterName, isStaleMasterReply, masterAddrArgs,
    SentinelRouter, SentinelError,
    SENTINEL_MASTER_UNKNOWN, SENTINEL_UNSUPPORTED, SENTINEL_BAD_REPLY
  } = sentinelMod;
  const {
    ReconnectPolicy, ReconnectLoop, unavailableMessage,
    RE_SCHEDULED, RE_ATTEMPT, RE_SUCCEEDED, RE_GAVEUP, RE_CANCELLED
  } = reconnectMod;
  const { ConnectionOptions, cloneOptions } = optMod;

  function parseOne(text) {
    const parser = new RespStreamParser();
    parser.push(new TextEncoder().encode(text));
    const result = parser.next();
    if (result.status !== STATUS_VALUE) {
      throw new Error('无法解析的帧：' + JSON.stringify(text));
    }
    return result.value;
  }

  /** 假主节点：按给定剧本回复，并可被标记为「已降级」。 */
  class FakeLink {
    constructor(label, host, port) {
      this.label = label;
      this.host = host;
      this.port = port;
      this.closed = false;
      this.sent = [];
      this.readOnly = false;
      this.failNext = false;
      this.replies = new Map();
    }

    async execute(args, timeoutMs) {
      this.sent.push(args.join(' '));
      if (this.failNext) {
        this.failNext = false;
        throw new Error('socket 已关闭');
      }
      const key = args[0].toUpperCase();
      if (this.readOnly) {
        return parseOne('-READONLY You can\'t write against a read only replica.\r\n');
      }
      if (this.replies.has(key)) {
        return parseOne(this.replies.get(key));
      }
      return parseOne('+OK\r\n');
    }

    async close() {
      this.closed = true;
    }
  }

  /** 假 Sentinel：地址可随时改，记录查询次数。 */
  function fakeSentinel() {
    const state = { host: '10.0.0.1', port: 6379, queries: 0, unknown: false, reply: null };
    return {
      state,
      async execute(args) {
        state.queries += 1;
        if (args[0].toUpperCase() !== 'SENTINEL') return parseOne('-ERR unknown command\r\n');
        if (state.reply !== null) return parseOne(state.reply);
        if (state.unknown) return parseOne('-ERR No such master with that name\r\n');
        return parseOne('*2\r\n$' + state.host.length + '\r\n' + state.host + '\r\n$' +
          String(state.port).length + '\r\n' + state.port + '\r\n');
      }
    };
  }

  function fakeFactory(options = {}) {
    const opened = [];
    const factory = async (host, port) => {
      const link = new FakeLink('link' + String(opened.length + 1), host, port);
      link.readOnly = options.readOnly === true;
      opened.push(link);
      return link;
    };
    return { opened, factory, options };
  }

  console.log('\nredis_easy · 拓扑与重连本地校验\n');

  // 1. Sentinel 地址解析
  {
    const addr = parseMasterAddress(parseOne('*2\r\n$9\r\n127.0.0.1\r\n$4\r\n6382\r\n'));
    eq('[地址] 主机', addr.host, '127.0.0.1');
    eq('[地址] 端口', addr.port, 6382);
    eq('[地址] 描述', addr.describe(), '127.0.0.1:6382');
    ok('[地址] 相同判断', addr.sameAs(parseMasterAddress(parseOne('*2\r\n$9\r\n127.0.0.1\r\n$4\r\n6382\r\n'))));
    ok('[地址] 不同判断取反', !addr.sameAs(parseMasterAddress(parseOne('*2\r\n$9\r\n127.0.0.1\r\n$4\r\n6383\r\n'))));
    eq('[命令] 参数', masterAddrArgs('mymaster').join(' '), 'SENTINEL get-master-addr-by-name mymaster');
    group('主节点地址解析')(1, 1);
  }

  // 2. 三种「空」都归到「找不到 master」，而不是「格式错误」
  {
    const cases = [
      ['空数组', '*0\r\n'],
      ['老版本 *-1', '*-1\r\n'],
      ['nil', '$-1\r\n']
    ];
    for (const [label, frame] of cases) {
      let code = '';
      try {
        parseMasterAddress(parseOne(frame));
      } catch (err) {
        code = err.code;
      }
      eq('[空地址] ' + label, code, SENTINEL_MASTER_UNKNOWN);
    }

    let unknownCode = '';
    try {
      parseMasterAddress(parseOne('-ERR No such master with that name\r\n'));
    } catch (err) {
      unknownCode = err.code;
    }
    eq('[错误] No such master', unknownCode, SENTINEL_MASTER_UNKNOWN);

    let unsupported = '';
    try {
      parseMasterAddress(parseOne("-ERR unknown command 'SENTINEL'\r\n"));
    } catch (err) {
      unsupported = err.code;
    }
    eq('[错误] 不是 Sentinel', unsupported, SENTINEL_UNSUPPORTED);
    group('空地址与错误分类')(1, 1);
  }

  // 3. 地址内容非法
  {
    let badPort = '';
    try {
      parseMasterAddress(parseOne('*2\r\n$9\r\n127.0.0.1\r\n$3\r\nabc\r\n'));
    } catch (err) {
      badPort = err.code;
    }
    eq('[非法] 端口非数字', badPort, SENTINEL_BAD_REPLY);

    let overflow = '';
    try {
      parseMasterAddress(parseOne('*2\r\n$9\r\n127.0.0.1\r\n$5\r\n70000\r\n'));
    } catch (err) {
      overflow = err.code;
    }
    eq('[非法] 端口越界', overflow, SENTINEL_BAD_REPLY);

    let emptyHost = '';
    try {
      parseMasterAddress(parseOne('*2\r\n$0\r\n\r\n$4\r\n6379\r\n'));
    } catch (err) {
      emptyHost = err.code;
    }
    eq('[非法] 主机为空', emptyHost, SENTINEL_BAD_REPLY);

    let wrongType = '';
    try {
      parseMasterAddress(parseOne('+OK\r\n'));
    } catch (err) {
      wrongType = err.code;
    }
    eq('[非法] 类型不对', wrongType, SENTINEL_BAD_REPLY);
    group('地址内容校验')(1, 1);
  }

  // 4. master 名称
  {
    eq('[名称] 常规', isSentinelMasterName('mymaster'), true);
    eq('[名称] 空串拒绝', isSentinelMasterName(''), false);
    eq('[名称] 含空格拒绝', isSentinelMasterName('my master'), false);
    eq('[名称] 制表符拒绝', isSentinelMasterName('a\tb'), false);
    eq('[名称] 超长拒绝', isSentinelMasterName('x'.repeat(200)), false);
    group('master 名称校验')(1, 1);
  }

  // 5. 首次执行：解析一次、建链一次、命令下发
  {
    const sentinel = fakeSentinel();
    const { opened, factory } = fakeFactory();
    const router = new SentinelRouter(sentinel, factory, 'mymaster');
    const reply = await router.execute(['PING'], 1000);
    eq('[首次] 回复', reply.kind, 'simple');
    eq('[首次] 查询次数', sentinel.state.queries, 1);
    eq('[首次] 建链次数', opened.length, 1);
    eq('[首次] 连到主节点', opened[0].label + ':' + opened[0].host + ':' + opened[0].port,
      'link1:10.0.0.1:6379');
    eq('[首次] 命令已发出', opened[0].sent.join(','), 'PING');
    eq('[首次] 拓扑', router.topology(), 'sentinel');
    eq('[首次] 切换次数', router.switchCount(), 0);
    group('首次命令触发解析与建链')(1, 1);
  }

  // 6. 缓存窗口内不重复问 Sentinel
  {
    let clock = 1000;
    const sentinel = fakeSentinel();
    const { opened, factory } = fakeFactory();
    const router = new SentinelRouter(sentinel, factory, 'mymaster', 0, 1000, () => clock);
    await router.execute(['PING'], 1000);
    await router.execute(['GET', 'a'], 1000);
    await router.execute(['GET', 'b'], 1000);
    eq('[缓存] 1 秒内只查一次', sentinel.state.queries, 1);
    clock += 5000;
    await router.execute(['GET', 'c'], 1000);
    eq('[缓存] 过期后重新查询', sentinel.state.queries, 2);
    eq('[缓存] 地址未变则不重连', opened.length, 1);
    group('地址缓存窗口')(1, 1);
  }

  // 7. 地址变化 -> 丢弃旧连接、连新主节点
  {
    let clock = 0;
    const sentinel = fakeSentinel();
    const { opened, factory } = fakeFactory();
    const router = new SentinelRouter(sentinel, factory, 'mymaster', 0, 1000, () => clock);
    await router.execute(['SET', 'k', 'v'], 1000);
    clock += 2000;
    sentinel.state.host = '10.0.0.2';
    sentinel.state.port = 6382;
    await router.execute(['GET', 'k'], 1000);
    eq('[切换] 新连接数', opened.length, 2);
    eq('[切换] 旧连接已关闭', opened[0].closed, true);
    eq('[切换] 新地址', opened[1].host + ':' + opened[1].port, '10.0.0.2:6382');
    eq('[切换] 计数', router.switchCount(), 1);
    ok('[切换] 说明含新地址', router.route().describe().includes('10.0.0.2:6382'));
    ok('[切换] note 说明切换', router.lastNote().includes('已切换'));
    group('地址变化后自动改道')(1, 1);
  }

  // 8. READONLY：旧主已降级，立刻改道并重试一次
  {
    const clock = 0;
    const sentinel = fakeSentinel();
    const { opened, factory } = fakeFactory();
    // 第一条命令在缓存窗口内仍打到旧主；被 READONLY 拒绝后才发现已经换人
    const router = new SentinelRouter(sentinel, factory, 'mymaster', 0, 1000, () => clock);
    await router.execute(['PING'], 1000);
    opened[0].readOnly = true;
    sentinel.state.host = '10.0.0.2';
    sentinel.state.port = 6382;
    const reply = await router.execute(['SET', 'k', 'v'], 1000);
    eq('[READONLY] 重试成功', reply.kind, 'simple');
    eq('[READONLY] 新连接数', opened.length, 2);
    ok('[READONLY] 旧连接已关闭', opened[0].closed);
    eq('[READONLY] 写命令只在新节点执行', opened[1].sent.join(','), 'SET k v');
    group('READONLY 触发改道并重试')(1, 1);
  }

  // 9. READONLY 但地址没变：只重试一次，仍失败就把错误交给上层
  {
    const clock = 0;
    const sentinel = fakeSentinel();
    const fake = fakeFactory();
    const router = new SentinelRouter(sentinel, fake.factory, 'mymaster', 0, 1000, () => clock);
    await router.execute(['PING'], 1000);
    fake.opened[0].readOnly = true;
    // 地址没变，新连接也仍然指向那台已降级的旧主
    fake.options.readOnly = true;
    const reply = await router.execute(['SET', 'k', 'v'], 1000);
    eq('[仍失败] 返回错误回复', reply.kind, 'error');
    eq('[仍失败] 重试了一次（同一主节点两条连接）', fake.opened.length, 2);
    eq('[仍失败] 命令被发了两次', fake.opened[0].sent.length + fake.opened[1].sent.length, 3);
    group('切换未生效时不死循环')(1, 1);
  }

  // 10. 链路断开：重建连接但不重放命令（避免写两次）
  {
    const sentinel = fakeSentinel();
    const { opened, factory } = fakeFactory();
    const router = new SentinelRouter(sentinel, factory, 'mymaster');
    await router.execute(['PING'], 1000);
    opened[0].failNext = true;
    let message = '';
    try {
      await router.execute(['INCR', 'counter'], 1000);
    } catch (err) {
      message = err.message;
    }
    ok('[断链] 抛出可读错误', message.includes('请重试该命令'));
    eq('[断链] 已重建连接', opened.length, 2);
    eq('[断链] 写命令只发过一次', opened[0].sent.join(','), 'PING,INCR counter');
    eq('[断链] 新连接没收到命令', opened[1].sent.length, 0);
    group('链路断开不重放写命令')(1, 1);
  }

  // 11. 找不到 master：错误带分类码，且不建连
  {
    const sentinel = fakeSentinel();
    sentinel.state.unknown = true;
    const { opened, factory } = fakeFactory();
    const router = new SentinelRouter(sentinel, factory, 'typo');
    let code = '';
    try {
      await router.execute(['PING'], 1000);
    } catch (err) {
      code = err.code;
    }
    eq('[未知 master] 分类', code, SENTINEL_MASTER_UNKNOWN);
    eq('[未知 master] 未建数据连接', opened.length, 0);
    group('master 名称写错时不建连')(1, 1);
  }

  // 12. 库号跟踪跨切换保持
  {
    let clock = 0;
    const sentinel = fakeSentinel();
    const { opened, factory } = fakeFactory();
    const router = new SentinelRouter(sentinel, factory, 'mymaster', 0, 1000, () => clock);
    await router.execute(['PING'], 1000);
    opened[0].replies.set('SELECT', '+OK\r\n');
    await router.execute(['SELECT', '3'], 1000);
    eq('[库号] 跟随 SELECT', router.currentDb(), 3);
    clock += 2000;
    sentinel.state.port = 6382;
    await router.execute(['GET', 'x'], 1000);
    eq('[库号] 切换后仍为 db3', router.currentDb(), 3);
    opened[1].replies.set('SELECT', '-ERR DB index is out of range\r\n');
    await router.execute(['SELECT', '99'], 1000);
    eq('[库号] 失败不跟随', router.currentDb(), 3);
    group('库号在切换与失败时正确')(1, 1);
  }

  // 13. shutdown 关连接
  {
    const sentinel = fakeSentinel();
    const { opened, factory } = fakeFactory();
    const router = new SentinelRouter(sentinel, factory, 'mymaster');
    await router.execute(['PING'], 1000);
    await router.shutdown();
    eq('[关闭] 链路已关闭', opened[0].closed, true);
    ok('[关闭] 主节点地址已清空', router.getMaster() === null);
    group('手动关闭路由')(1, 1);
  }

  // 14. 退避序列与上限
  {
    const policy = new ReconnectPolicy(300, 15000, 10, 0.2, () => 0.5);
    const delays = [];
    for (let attempt = 1; attempt <= 8; attempt++) delays.push(policy.delayFor(attempt));
    eq('[退避] 序列', delays.join(','), '300,600,1200,2400,4800,9600,15000,15000');
    eq('[退避] 第 0 次不等待', policy.delayFor(0), 0);
    eq('[退避] 允许 1..10', policy.shouldRetry(1) && policy.shouldRetry(10), true);
    eq('[退避] 第 11 次放弃', policy.shouldRetry(11), false);
    eq('[退避] 第 0 次不重试', policy.shouldRetry(0), false);
    group('指数退避序列与上限')(1, 1);
  }

  // 15. 抖动边界：不能超过上限，也不能抖成 0
  {
    const low = new ReconnectPolicy(300, 15000, 10, 0.2, () => 0);
    const high = new ReconnectPolicy(300, 15000, 10, 0.2, () => 1);
    eq('[抖动] 下限', low.delayFor(1), 240);
    eq('[抖动] 上限', high.delayFor(1), 360);
    eq('[抖动] 上限处不越界', high.delayFor(9), 15000);
    const noJitter = new ReconnectPolicy(300, 15000, 10, 0, () => 0.5);
    eq('[抖动] 关闭抖动', noJitter.delayFor(2), 600);
    group('抖动不越界')(1, 1);
  }

  // 16. 重连成功：节奏正确、事件齐全
  {
    const timers = fakeTimers();
    const policy = new ReconnectPolicy(300, 15000, 10, 0, () => 0.5);
    const events = [];
    let attempts = 0;
    const loop = new ReconnectLoop(policy, async () => {
      attempts += 1;
      if (attempts < 3) throw new Error('仍然连不上');
    }, (event, attempt, delayMs) => events.push(event + ':' + attempt + ':' + delayMs),
      timers.set, timers.clear);
    loop.start();
    await timers.flush();
    eq('[成功] 尝试次数', attempts, 3);
    eq('[成功] 事件序列', events.join(' | '),
      'scheduled:1:300 | attempt:1:0 | scheduled:2:600 | attempt:2:0 | scheduled:3:1200 | attempt:3:0 | succeeded:3:0');
    eq('[成功] 已停止', loop.isRunning(), false);
    eq('[成功] 序号', loop.attempt(), 3);
    group('重连在第 3 次成功')(1, 1);
  }

  // 17. 达到上限后放弃，并保留最后一次错误
  {
    const timers = fakeTimers();
    const policy = new ReconnectPolicy(300, 15000, 3, 0, () => 0.5);
    const events = [];
    let attempts = 0;
    const loop = new ReconnectLoop(policy, async () => {
      attempts += 1;
      throw new Error('第 ' + String(attempts) + ' 次失败');
    }, (event, attempt) => events.push(event + ':' + attempt), timers.set, timers.clear);
    loop.start();
    await timers.flush();
    eq('[放弃] 尝试次数', attempts, 3);
    eq('[放弃] 只放弃一次', events.filter((e) => e.indexOf(RE_GAVEUP) === 0).length, 1);
    eq('[放弃] 已停止', loop.isRunning(), false);
    eq('[放弃] 保留最后错误', loop.lastErrorText(), '第 3 次失败');
    eq('[放弃] 不再排期', timers.pending(), 0);
    group('重连次数用尽后放弃')(1, 1);
  }

  // 18. 取消：排期中的定时器被清掉，不再尝试
  {
    const timers = fakeTimers();
    const policy = new ReconnectPolicy(300, 15000, 10, 0, () => 0.5);
    let attempts = 0;
    const events = [];
    const loop = new ReconnectLoop(policy, async () => {
      attempts += 1;
      throw new Error('失败');
    }, (event) => events.push(event), timers.set, timers.clear);
    loop.start();
    loop.cancel();
    await timers.flush();
    eq('[取消] 没有尝试', attempts, 0);
    eq('[取消] 没有待触发定时器', timers.pending(), 0);
    eq('[取消] 状态停止', loop.isRunning(), false);
    ok('[取消] 有取消事件', events.includes(RE_CANCELLED));
    group('取消后不再重连')(1, 1);
  }

  // 19. 在飞的尝试晚于取消返回：结果必须被丢弃
  {
    const timers = fakeTimers();
    const policy = new ReconnectPolicy(1, 10, 10, 0, () => 0.5);
    let release = null;
    const events = [];
    const loop = new ReconnectLoop(policy, () => new Promise((resolve) => {
      release = resolve;
    }), (event) => events.push(event), timers.set, timers.clear);
    loop.start();
    await timers.flush();
    loop.cancel();
    eq('[迟到] 取消后不运行', loop.isRunning(), false);
    const before = events.length;
    release();
    await new Promise((resolve) => setImmediate(resolve));
    eq('[迟到] 不再产生成功事件', events.length, before);
    eq('[迟到] 没有新增排期', timers.pending(), 0);
    group('取消后到达的成功结果被丢弃')(1, 1);
  }

  // 20. 重连期间给用户的提示
  {
    const policy = new ReconnectPolicy();
    ok('[提示] 含次数', unavailableMessage(policy, 3, 1200).includes('3/10'));
    ok('[提示] 含等待时间', unavailableMessage(policy, 3, 1200).includes('1.2'));
    ok('[提示] 正在尝试', unavailableMessage(policy, 3, 0).includes('正在尝试'));
    ok('[提示] 说明不可用', unavailableMessage(policy, 1, 300).includes('连接不可用'));
    group('重连期间的命令提示')(1, 1);
  }

  // 21. 连接参数副本与描述
  {
    const base = new ConnectionOptions('sentinel-01', 26379);
    base.topology = 'sentinel';
    base.masterName = 'mymaster';
    base.password = 'topsecret';
    base.username = 'app';
    base.db = 4;
    const copy = cloneOptions(base);
    eq('[参数] 副本拓扑', copy.topology, 'sentinel');
    eq('[参数] 副本 master', copy.masterName, 'mymaster');
    eq('[参数] 副本库号', copy.db, 4);
    eq('[参数] 副本密码', copy.password, 'topsecret');
    copy.host = 'changed';
    eq('[参数] 副本互不影响', base.host, 'sentinel-01');
    ok('[参数] Sentinel 描述', base.describe() === 'sentinel://app@sentinel-01:26379/mymaster/4');
    ok('[参数] 描述不含密码', !base.describe().includes('topsecret'));
    base.topology = 'standalone';
    eq('[参数] 单机描述不变', base.describe(), 'redis://app@sentinel-01:26379/4');
    group('连接参数副本与描述')(1, 1);
  }

  // 22. 服务端错误识别
  {
    eq('[降级] READONLY', isStaleMasterReply(parseOne('-READONLY You can\'t write against a read only replica.\r\n')), true);
    eq('[降级] MASTERDOWN', isStaleMasterReply(parseOne('-MASTERDOWN Link with MASTER is down\r\n')), true);
    eq('[降级] 普通错误不算', isStaleMasterReply(parseOne('-ERR unknown command\r\n')), false);
    eq('[降级] 正常回复不算', isStaleMasterReply(parseOne('+OK\r\n')), false);
    eq('[降级] 值里含 READONLY 不算',
      isStaleMasterReply(parseOne('$8\r\nREADONLY\r\n')), false);
    group('只有错误回复才判定为主节点降级')(1, 1);
  }

  console.log('');
  if (failures.length === 0) {
    console.log(`全部通过：${checks} 项断言`);
    if (!process.env.KEEP) await rm(OUT, { recursive: true, force: true });
    return;
  }
  console.log(`失败 ${failures.length} 项：`);
  for (const line of failures) console.log('  - ' + line);
  process.exitCode = 1;
}

main().catch((err) => {
  console.error(err);
  process.exitCode = 1;
});
