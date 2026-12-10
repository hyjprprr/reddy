/**
 * 集群拓扑单测：槽位算法、CLUSTER SLOTS 解析、MOVED/ASK 改道。
 * 用法：node tools/verify-cluster.mjs
 */
import { mkdir, writeFile, readFile } from 'node:fs/promises';
import { join, dirname } from 'node:path';
import { fileURLToPath, pathToFileURL } from 'node:url';

const HERE = dirname(fileURLToPath(import.meta.url));
const ROOT = join(HERE, '..');
const OUT = join(ROOT, '.verify-cluster');

async function load(name) {
  const src = await readFile(join(ROOT, name), 'utf8');
  const target = join(OUT, name.replace(/\.ets$/, '.ts'));
  await mkdir(dirname(target), { recursive: true });
  const patched = src.replace(/from '(\.[^']+)'/g,
    (whole, spec) => spec.endsWith('.ts') ? whole : "from '" + spec + ".ts'");
  await writeFile(target, patched, 'utf8');
  return await import(pathToFileURL(target).href);
}

await load('entry/src/main/ets/protocol/resp/Utf8.ets');
const resp = await load('entry/src/main/ets/protocol/resp/RespValue.ets');
await load('entry/src/main/ets/domain/policy/CommandPolicy.ets');
await load('entry/src/main/ets/service/connection/Router.ets');
const topo = await load('entry/src/main/ets/service/connection/ClusterTopology.ets');
const routerMod = await load('entry/src/main/ets/service/connection/ClusterRouter.ets');

const failures = [];
let checks = 0;
function ok(label, value) {
  checks += 1;
  if (!value) failures.push(label + ' -> expected truthy, got ' + JSON.stringify(value));
}
function eq(label, actual, expected) {
  checks += 1;
  if (actual !== expected) {
    failures.push(label + ' -> expected ' + JSON.stringify(expected) + ' got ' + JSON.stringify(actual));
  }
}

const enc = (text) => new TextEncoder().encode(text);
const bulk = (text) => new resp.RespBulk(enc(text));
const int = (n) => new resp.RespInteger(n);

// ---------------------------------------------------------------- 槽位
eq('foo 槽位', topo.slotOf('foo'), 12182);
eq('bar 槽位', topo.slotOf('bar'), 5061);
eq('hash tag 同槽（1）', topo.slotOf('{user}:1'), topo.slotOf('user'));
eq('hash tag 同槽（2）', topo.slotOf('{user}:1'), topo.slotOf('{user}:2'));
ok('空 hash tag 不生效', topo.slotOf('{}:1') !== topo.slotOf('{}:2'));
ok('槽位在合法区间', topo.slotOf('随便一个中文键') >= 0 && topo.slotOf('随便一个中文键') < 16384);

// ---------------------------------------------------------------- 键位
eq('GET 的键在第 1 位', topo.routeKey(['GET', 'k']), 'k');
eq('PING 无键', topo.routeKey(['PING']), null);
eq('SCAN 无键', topo.routeKey(['SCAN', '0']), null);
eq('EVAL 取首个 key', topo.routeKey(['EVAL', 'return 1', '2', 'k1', 'k2']), 'k1');
eq('EVAL 无 key', topo.routeKey(['EVAL', 'return 1', '0']), null);
eq('DEL 取首个键', topo.routeKey(['DEL', 'a', 'b']), 'a');

// ---------------------------------------------------------------- CLUSTER SLOTS
const slotsReply = new resp.RespArray([
  new resp.RespArray([int(0), int(5460),
    new resp.RespArray([bulk('10.0.0.1'), int(7000), bulk('id1')])]),
  new resp.RespArray([int(5461), int(10922),
    new resp.RespArray([bulk('10.0.0.2'), int(7001), bulk('id2')]),
    new resp.RespArray([bulk('10.0.0.9'), int(7009), bulk('id9')])]),
  new resp.RespArray([int(10923), int(16383),
    new resp.RespArray([bulk(''), int(7002), bulk('id3')])])
]);
const ranges = topo.parseClusterSlots(slotsReply);
eq('解析出三段槽位', ranges.length, 3);
eq('首段起点', ranges[0].start, 0);
eq('首段终点', ranges[0].end, 5460);
eq('首段主节点', ranges[0].host + ':' + ranges[0].port, '10.0.0.1:7000');
eq('副本被忽略、只取主', ranges[1].host, '10.0.0.2');
eq('空 host 原样保留', ranges[2].host, '');
eq('非数组回复返回空', topo.parseClusterSlots(bulk('nope')).length, 0);
eq('坏行被跳过', topo.parseClusterSlots(new resp.RespArray([
  new resp.RespArray([int(0), int(10)]),
  new resp.RespArray([int(0), int(10), new resp.RespArray([bulk('h'), int(0)])])
])).length, 0);

// ---------------------------------------------------------------- 重定向
const moved = topo.parseRedirect(new resp.RespErrorReply('MOVED 3999 10.0.0.3:7003'));
ok('MOVED 可解析', moved !== null);
eq('MOVED 类型', moved.kind, 'MOVED');
eq('MOVED 槽位', moved.slot, 3999);
eq('MOVED 地址', moved.host + ':' + moved.port, '10.0.0.3:7003');
const ask = topo.parseRedirect(new resp.RespErrorReply('ASK 4000 10.0.0.4:7004'));
eq('ASK 类型', ask.kind, 'ASK');
eq('普通错误不算重定向', topo.parseRedirect(new resp.RespErrorReply('ERR unknown')), null);
eq('越界槽位不算重定向',
  topo.parseRedirect(new resp.RespErrorReply('MOVED 99999 10.0.0.4:7004')), null);
eq('缺端口不算重定向',
  topo.parseRedirect(new resp.RespErrorReply('MOVED 100 10.0.0.4')), null);

// ---------------------------------------------------------------- 槽位表
const table = new topo.ClusterTable();
table.replace(ranges);
eq('表区间数', table.size(), 3);
eq('槽 100 落在首段', table.masterFor(100).host, '10.0.0.1');
eq('槽 6000 落在第二段', table.masterFor(6000).host, '10.0.0.2');
eq('表外槽位返回 null', table.masterFor(20000), null);
table.applyMoved(100, '10.0.0.8', 7008);
eq('MOVED 拆段后区间数', table.size(), 5);
eq('MOVED 后该槽指向新节点', table.masterFor(100).host, '10.0.0.8');
eq('左侧仍指旧节点', table.masterFor(99).host, '10.0.0.1');
eq('右侧仍指旧节点', table.masterFor(101).host, '10.0.0.1');
table.applyMoved(100, '10.0.0.7', 7007);
eq('同槽再次 MOVED 不新增段', table.size(), 5);
eq('同槽再次 MOVED 生效', table.masterFor(100).host, '10.0.0.7');
table.clear();
eq('清空后无区间', table.size(), 0);
table.applyMoved(16000, '10.0.0.6', 7006);
eq('空表里 MOVED 补一条', table.size(), 1);
eq('补的那条可命中', table.masterFor(16000).host, '10.0.0.6');

// ---------------------------------------------------------------- 路由行为
function fakeNode(name, handler) {
  return {
    name,
    calls: [],
    async execute(args, timeoutMs) {
      this.calls.push(args.join(' '));
      return await handler(args, timeoutMs);
    }
  };
}

// 场景一：MOVED — 首次落到旧主节点，改表后同键直达新主节点
let movedOnce = false;
const nodeA = fakeNode('A', async () => {
  if (!movedOnce) {
    movedOnce = true;
    return new resp.RespErrorReply('MOVED 12182 10.0.0.2:7000');
  }
  return bulk('value-a');
});
const nodeB = fakeNode('B', async () => bulk('value-b'));
const connectionLog = [];
const connector = {
  async connect(host, port) {
    connectionLog.push(host + ':' + port);
    return host === '10.0.0.2' ? nodeB : nodeA;
  }
};
const seedRouter = fakeNode('seed', async (args) => {
  if (args[0] === 'CLUSTER') {
    return new resp.RespArray([
      new resp.RespArray([int(0), int(16383), new resp.RespArray([bulk('10.0.0.1'), int(7000)])])
    ]);
  }
  return nodeA.execute(args, 5000);
});
const router = new routerMod.ClusterRouter(seedRouter, connector, '10.0.0.1');
await router.open();
eq('open 后拿到槽位', router.slotRangeCount(), 1);
const first = await router.execute(['GET', 'foo'], 1000);
eq('MOVED 后返回目标节点结果', first.text(), 'value-b');
eq('先连旧主、再连新主', connectionLog.join(','), '10.0.0.1:7000,10.0.0.2:7000');
eq('MOVED 已写入表', router.slotRangeCount(), 3);
const beforeSecond = nodeA.calls.length;
const second = await router.execute(['GET', 'foo'], 1000);
eq('第二次直达新节点', second.text(), 'value-b');
eq('第二次不再打到旧节点', nodeA.calls.length, beforeSecond);

// 场景二：ASK — 单次改道，先 ASKING，且不改表
const firstHop = fakeNode('firstHop', async () =>
  new resp.RespErrorReply('ASK 12182 10.0.1.3:7000'));
const askTarget = fakeNode('askTarget', async (args) =>
  args[0] === 'ASKING' ? new resp.RespSimple('OK') : bulk('migrating'));
const askConnector = {
  async connect(host) {
    return host === '10.0.1.3' ? askTarget : firstHop;
  }
};
const askSeed = fakeNode('seed2', async (args) => {
  if (args[0] === 'CLUSTER') {
    return new resp.RespArray([
      new resp.RespArray([int(0), int(16383), new resp.RespArray([bulk('10.0.1.2'), int(7000)])])
    ]);
  }
  return firstHop.execute(args, 5000);
});
const askRouter = new routerMod.ClusterRouter(askSeed, askConnector, '10.0.1.1');
await askRouter.open();
const routed = await askRouter.execute(['GET', 'foo'], 1000);
eq('ASK 后拿到结果', routed.text(), 'migrating');
eq('ASK 先发 ASKING', askTarget.calls[0], 'ASKING');
eq('ASK 后发原命令', askTarget.calls[1], 'GET foo');
eq('ASK 不改表', askRouter.slotRangeCount(), 1);

// 场景三：无键命令走入口节点
const pingSeed = fakeNode('seed3', async (args) => {
  if (args[0] === 'CLUSTER') {
    return new resp.RespArray([
      new resp.RespArray([int(0), int(16383), new resp.RespArray([bulk('10.0.2.1'), int(7000)])])
    ]);
  }
  return new resp.RespSimple('PONG');
});
const pingRouter = new routerMod.ClusterRouter(pingSeed, { async connect() { throw new Error('不该建连接'); } }, '10.0.2.1');
await pingRouter.open();
const pong = await pingRouter.execute(['PING'], 1000);
eq('PING 走入口', pong.text, 'PONG');
eq('PING 未新建节点连接', pingRouter.nodeCount(), 0);

// 场景四：节点连接断掉后丢掉缓存重建
// 集群节点连接不开自动重连（主从切换后可能已是从节点），断了就是断了；
// 若路由继续把命令发给那条死连接，这个槽位上的每条命令都会失败，
// 而入口连接明明是好的——用户只会看到「键列表加载失败」。
class DeadNode extends routerMod.CloseableExecutor {
  constructor() {
    super();
    this.calls = 0;
  }

  async execute() {
    this.calls += 1;
    throw new Error('连接不可用：网络错误');
  }

  async close() {
    return;
  }

  isAlive() {
    return false;
  }
}

const dead = new DeadNode();
const liveNode = fakeNode('live', async () => bulk('recovered'));
let rebuilds = 0;
const rebuildConnector = {
  async connect() {
    rebuilds += 1;
    return rebuilds === 1 ? dead : liveNode;
  }
};
const rebuildSeed = fakeNode('seed4', async (args) => {
  if (args[0] === 'CLUSTER') {
    return new resp.RespArray([
      new resp.RespArray([int(0), int(16383), new resp.RespArray([bulk('10.0.3.1'), int(7000)])])
    ]);
  }
  return new resp.RespSimple('OK');
});
const rebuildRouter = new routerMod.ClusterRouter(rebuildSeed, rebuildConnector, '10.0.3.1');
await rebuildRouter.open();
let firstFailed = false;
try {
  await rebuildRouter.execute(['GET', 'foo'], 1000);
} catch (err) {
  firstFailed = true;
}
eq('死节点上的命令如实失败', firstFailed, true);
const recovered = await rebuildRouter.execute(['GET', 'foo'], 1000);
eq('缓存节点失效时重建连接', rebuilds, 2);
eq('重建后命令成功', recovered.text(), 'recovered');
eq('死连接只被用过一次', dead.calls, 1);

// ---------------------------------------------------------------- 结果
if (checks === 0) {
  failures.push('没有任何断言被执行');
}
for (const failure of failures) {
  console.error('FAIL ' + failure);
}
console.log('verify-cluster: ' + (checks - failures.length) + '/' + checks + ' passed');
if (failures.length > 0) {
  process.exit(1);
}
