import { RedisSession } from '../service/connection/Session';
import { RespValue } from '../protocol/resp/RespValue';
import {
  KeyMeta, PageRequest, ValueView, WriteOp, WriteOutcome,
  T_STRING, T_HASH, T_LIST, T_SET, T_ZSET, T_STREAM, T_BITMAP, T_HLL, T_GEO, T_JSON,
  W_SET, W_ADD, W_UPDATE, W_REMOVE, W_INCR, W_TTL
} from './DataTypes';
import { ValueHandler } from './Handler';
import { HandlerRegistry } from './HandlerRegistry';
import { GeoHandler } from './handlers/ZsetHandler';
import { KeyMetaReader, BatchPlan } from './KeyMetaReader';
import { ValueReader, BatchExecutor } from './ValueReader';
import { ValueWriter, CommandExecutor } from './ValueWriter';
import { intOf } from './RespRead';

/**
 * ArkTS 不支持结构化类型：`RedisSession` 与 `BatchExecutor` 成员相同也不能直接互传，
 * 必须用显式的适配器实现该接口。放在这里而不是改 `ValueReader` 的签名，
 * 是为了让数据层不依赖连接层——单测才能在 Node 里用假执行器跑。
 */
class SessionBatches implements BatchExecutor {
  private readonly session: RedisSession;

  constructor(session: RedisSession) {
    this.session = session;
  }

  executeBatch(commands: string[][], timeoutMs?: number): Promise<RespValue[]> {
    return this.session.executeBatch(commands, timeoutMs);
  }
}

class SessionCommands implements CommandExecutor {
  private readonly session: RedisSession;

  constructor(session: RedisSession) {
    this.session = session;
  }

  execute(args: string[], timeoutMs?: number): Promise<RespValue> {
    return this.session.execute(args, timeoutMs);
  }
}

/**
 * 数据层端到端自检。
 *
 * 单测能证明「命令拼得对、回复解得对」，但证明不了「这套命令在真 Redis 上确实能跑」：
 * `HSCAN` 的游标形态、`XINFO GROUPS` 的字段名、`SETBIT` 的返回值语义，
 * 都只有真服务端能给答案。所以这里用真实连接把十类结构各写一遍、读一遍，
 * 断言读到的东西和写进去的一致，最后只删自己创建的键。
 *
 * 刻意不 `FLUSHDB`：用户的实例上可能有正在使用的数据，一次自检不能有这种破坏性。
 * 所有键都带 `prefix`，清理时逐个 `DEL`，删掉的键数也回报出来。
 */
export class DataSelfCheck {
  private readonly session: RedisSession;
  private readonly registry: HandlerRegistry;
  private readonly reader: ValueReader;
  private readonly writer: ValueWriter;
  private readonly prefix: string;
  private readonly keys: string[] = [];
  private readonly lines: string[] = [];
  private failures: number = 0;
  private skipped: number = 0;

  constructor(session: RedisSession, prefix: string, hasJson: boolean) {
    this.session = session;
    this.registry = new HandlerRegistry(hasJson);
    this.reader = new ValueReader(new SessionBatches(session), this.registry);
    this.writer = new ValueWriter(new SessionCommands(session), false);
    this.prefix = prefix;
  }

  async run(): Promise<string[]> {
    await this.checkString();
    await this.checkBitmap();
    await this.checkHll();
    await this.checkList();
    await this.checkHash();
    await this.checkSet();
    await this.checkZset();
    await this.checkStream();
    await this.checkGeo();
    await this.checkJson();
    await this.checkTtl();
    await this.checkWrongType();
    await this.checkReadOnly();
    await this.cleanup();

    const passed: number = this.lines.length - this.failures - this.skipped;
    this.lines.push('数据层自检 ' + passed.toString() + ' 通过 / ' + this.failures.toString() + ' 失败' +
      (this.skipped > 0 ? ' / ' + this.skipped.toString() + ' 跳过' : ''));
    return this.lines;
  }

  // ---- 各类型 --------------------------------------------------------------

  private async checkString(): Promise<void> {
    const key = this.keyFor('str');
    const handler: ValueHandler = this.handler(T_STRING);
    const value: string = 'hello-数据';
    const written: WriteOutcome = await this.writer.apply(handler, this.setOp(key, value));
    this.record('string 写入', written.ok, written.ok ? '' : written.message);
    const meta: KeyMeta = await this.metaOf(key);
    const view: ValueView = await this.reader.read(meta, PageRequest.first(100), '');
    this.record('string 读回一致', view.text === value, '读到 ' + short(view.text));
    this.record('string 元信息类型', meta.type === T_STRING, meta.type + '/' + meta.encoding);
    this.record('string 体积用 STRLEN', meta.sizeSource === 'STRLEN' && meta.size > 0,
      meta.sizeSource + '=' + meta.size.toString());

    // 截断读取：300 字节只取前 100，必须如实告知总长，而不是让用户以为值就这么点
    const longKey = this.keyFor('trunc');
    let payload: string = '';
    for (let i: number = 0; i < 300; i++) {
      payload += 'x';
    }
    const longWrite: WriteOutcome = await this.writer.apply(handler, this.setOp(longKey, payload));
    const longMeta: KeyMeta = await this.metaOf(longKey);
    const chunk: ValueView = await this.reader.read(longMeta, PageRequest.first(100), '');
    this.record('string GETRANGE 截断', longWrite.ok && chunk.text.length === 100 &&
      chunk.hasMore && chunk.total === 300,
    chunk.text.length.toString() + ' 字节 / 共 ' + chunk.total.toString());
    this.record('string 截断提示', chunk.note.includes('300'), chunk.note);
  }

  /**
   * 位图。
   *
   * 自动识别只看「头部是否含控制字节」，所以这里特意把一位放在偏移 100：
   * 前三个位置（1/3/5）构成的字节是 0x54，正好是可打印字符 `T`，
   * 与普通文本无法区分——纯文本范围内的稀疏位图本来就不该被自动判定。
   * 偏移 100 落在第 13 个字节，值是 0x08，属于控制字节，判定才有依据。
   */
  private async checkBitmap(): Promise<void> {
    const key = this.keyFor('bits');
    const handler: ValueHandler = this.handler(T_BITMAP);
    const offsets: number[] = [1, 3, 5, 100];
    for (let i: number = 0; i < offsets.length; i++) {
      const op: WriteOp = new WriteOp(W_UPDATE, key);
      op.index = offsets[i];
      op.value = '1';
      const outcome: WriteOutcome = await this.writer.apply(handler, op);
      if (!outcome.ok) {
        this.record('bitmap 置位', false, outcome.message);
        return;
      }
    }
    const meta: KeyMeta = await this.metaOf(key);
    this.record('bitmap 由二进制识别', meta.type === T_BITMAP, '判定为 ' + meta.type);
    const view: ValueView = await this.reader.read(meta, PageRequest.first(16), '');
    this.record('bitmap 置位总数', view.note.includes('置位总数 4'), view.note);
    const first: string = view.rows.length > 0 ? view.rows[0].cells[1] : '';
    this.record('bitmap 位序', first === '01010100', '首字节 ' + first);
    const high: string = view.rows.length > 12 ? view.rows[12].cells[1] : '';
    this.record('bitmap 高位偏移', high === '00001000', '第 13 字节 ' + high);
    const forced: ValueView = await this.reader.read(meta, PageRequest.first(16), T_STRING);
    this.record('bitmap 可切回文本视图', forced.type === T_STRING, forced.type);
  }

  private async checkHll(): Promise<void> {
    const key = this.keyFor('hll');
    const handler: ValueHandler = this.handler(T_HLL);
    const members: string[] = ['u1', 'u2', 'u3'];
    for (let i: number = 0; i < members.length; i++) {
      const op: WriteOp = new WriteOp(W_ADD, key);
      op.value = members[i];
      const outcome: WriteOutcome = await this.writer.apply(handler, op);
      if (!outcome.ok) {
        this.record('HLL PFADD', false, outcome.message);
        return;
      }
    }
    const meta: KeyMeta = await this.metaOf(key);
    this.record('HLL 由 HYLL 魔数识别', meta.type === T_HLL, '判定为 ' + meta.type);
    const view: ValueView = await this.reader.read(meta, PageRequest.first(10), '');
    this.record('HLL 基数估算', view.text === '3', 'PFCOUNT=' + view.text);
    this.record('HLL 说明不可逐项读取', view.note.includes('不可逐项读取'), '');
  }

  private async checkList(): Promise<void> {
    const key = this.keyFor('list');
    const handler: ValueHandler = this.handler(T_LIST);
    const values: string[] = ['a', 'b', 'c'];
    for (let i: number = 0; i < values.length; i++) {
      const op: WriteOp = new WriteOp(W_ADD, key);
      op.value = values[i];
      await this.writer.apply(handler, op);
    }
    const meta: KeyMeta = await this.metaOf(key);
    const page1: ValueView = await this.reader.read(meta, PageRequest.first(2), '');
    this.record('list 分页条数', page1.rows.length === 2, page1.rows.length.toString());
    this.record('list 仍有下一页', page1.hasMore, 'cursor=' + page1.cursor);
    this.record('list 总数来自 LLEN', page1.total === 3, page1.total.toString());

    const update: WriteOp = new WriteOp(W_UPDATE, key);
    update.index = 1;
    update.value = 'updated';
    const changed: WriteOutcome = await this.writer.apply(handler, update);
    const page2: ValueView = await this.reader.read(meta, PageRequest.first(3), '');
    const second: string = page2.rows.length > 1 ? page2.rows[1].cells[1] : '';
    this.record('list 按下标改写', changed.ok && second === 'updated', '第二行 ' + short(second));
  }

  private async checkHash(): Promise<void> {
    const key = this.keyFor('hash');
    const handler: ValueHandler = this.handler(T_HASH);
    const fields: string[] = ['f1', 'f2'];
    for (let i: number = 0; i < fields.length; i++) {
      const op: WriteOp = new WriteOp(W_ADD, key);
      op.field = fields[i];
      op.value = 'v' + (i + 1).toString();
      await this.writer.apply(handler, op);
    }
    const meta: KeyMeta = await this.metaOf(key);
    const view: ValueView = await this.reader.read(meta, PageRequest.first(100), '');
    this.record('hash 字段数', view.rows.length === 2, view.rows.length.toString());
    this.record('hash 字段值', view.rows.length > 0 && view.rows[0].cells[1] === 'v1',
      view.rows.length > 0 ? view.rows[0].cells[1] : '');
    const remove: WriteOp = new WriteOp(W_REMOVE, key);
    remove.field = 'f1';
    const removed: WriteOutcome = await this.writer.apply(handler, remove);
    const after: ValueView = await this.reader.read(meta, PageRequest.first(100), '');
    this.record('hash 删除字段', removed.ok && after.rows.length === 1, after.rows.length.toString());
  }

  private async checkSet(): Promise<void> {
    const key = this.keyFor('set');
    const handler: ValueHandler = this.handler(T_SET);
    const members: string[] = ['m1', 'm2'];
    for (let i: number = 0; i < members.length; i++) {
      const op: WriteOp = new WriteOp(W_ADD, key);
      op.value = members[i];
      await this.writer.apply(handler, op);
    }
    const meta: KeyMeta = await this.metaOf(key);
    const view: ValueView = await this.reader.read(meta, PageRequest.first(100), '');
    this.record('set 成员数', view.rows.length === 2, view.rows.length.toString());
    const remove: WriteOp = new WriteOp(W_REMOVE, key);
    remove.value = 'm1';
    const removed: WriteOutcome = await this.writer.apply(handler, remove);
    const after: ValueView = await this.reader.read(meta, PageRequest.first(100), '');
    this.record('set 删除成员', removed.ok && after.rows.length === 1, after.rows.length.toString());
  }

  private async checkZset(): Promise<void> {
    const key = this.keyFor('zset');
    const handler: ValueHandler = this.handler(T_ZSET);
    const add1: WriteOp = new WriteOp(W_ADD, key);
    add1.field = 'm1';
    add1.score = '2';
    const add2: WriteOp = new WriteOp(W_ADD, key);
    add2.field = 'm2';
    add2.score = '10';
    await this.writer.apply(handler, add1);
    await this.writer.apply(handler, add2);

    const meta: KeyMeta = await this.metaOf(key);
    const asc: ValueView = await this.reader.read(meta, PageRequest.first(10), '');
    this.record('zset 按分值升序', asc.rows.length > 0 && asc.rows[0].id === 'm1',
      asc.rows.length > 0 ? asc.rows[0].id : '');
    this.record('zset 分值文本', asc.rows.length > 1 && asc.rows[1].cells[2] === '10',
      asc.rows.length > 1 ? asc.rows[1].cells[2] : '');

    const descPage: PageRequest = PageRequest.first(10);
    descPage.desc = true;
    const desc: ValueView = await this.reader.read(meta, descPage, '');
    this.record('zset 倒序首行', desc.rows.length > 0 && desc.rows[0].id === 'm2',
      desc.rows.length > 0 ? desc.rows[0].id : '');

    // 给原本排在首行的 m1 加大分：改分后它必须退到第二行，才能证明「重排」而不是「值变了顺序没动」
    const incr: WriteOp = new WriteOp(W_INCR, key);
    incr.field = 'm1';
    incr.value = '20';
    const incremented: WriteOutcome = await this.writer.apply(handler, incr);
    const reordered: ValueView = await this.reader.read(meta, PageRequest.first(10), '');
    this.record('zset 改分后重排', incremented.ok && reordered.rows.length > 1 &&
      reordered.rows[0].id === 'm2' && reordered.rows[1].id === 'm1' &&
      reordered.rows[1].cells[2] === '22',
    reordered.rows.length > 1 ? reordered.rows[0].id + ' → ' + reordered.rows[1].id +
      '=' + reordered.rows[1].cells[2] : '');
  }

  private async checkStream(): Promise<void> {
    const key = this.keyFor('stream');
    const handler: ValueHandler = this.handler(T_STREAM);
    for (let i: number = 0; i < 2; i++) {
      const op: WriteOp = new WriteOp(W_ADD, key);
      op.field = 'step';
      op.value = (i + 1).toString();
      const outcome: WriteOutcome = await this.writer.apply(handler, op);
      if (!outcome.ok) {
        this.record('stream XADD', false, outcome.message);
        return;
      }
    }
    const meta: KeyMeta = await this.metaOf(key);
    const view: ValueView = await this.reader.read(meta, PageRequest.first(10), '');
    this.record('stream 消息数', view.rows.length === 2, view.rows.length.toString());
    this.record('stream 倒序（最新在前）',
      view.rows.length === 2 && view.rows[0].id > view.rows[1].id,
      view.rows.length === 2 ? view.rows[0].id + ' > ' + view.rows[1].id : '');
    this.record('stream 字段拼接', view.rows.length > 0 && view.rows[0].cells[1].indexOf('step=') === 0,
      view.rows.length > 0 ? view.rows[0].cells[1] : '');
    this.record('stream 消费组摘要', view.note.includes('消费组'), view.note);

    // 造一个消费组并读走一条：lag 与 pending 才能有非零值，否则「解析消费组」只验证了空数组
    await this.session.execute(['XGROUP', 'CREATE', key, 'g1', '0'], 5000);
    await this.session.execute(['XREADGROUP', 'GROUP', 'g1', 'c1', 'COUNT', '1',
      'STREAMS', key, '>'], 5000);
    const withGroup: ValueView = await this.reader.read(meta, PageRequest.first(10), '');
    this.record('stream 消费组 lag/pending', withGroup.note.includes('g1') &&
      withGroup.note.includes('pending 1') && withGroup.note.includes('lag 1') &&
      withGroup.note.includes('消费者 1'), withGroup.note);

    const remove: WriteOp = new WriteOp(W_REMOVE, key);
    remove.value = view.rows.length > 0 ? view.rows[0].id : '';
    const removed: WriteOutcome = await this.writer.apply(handler, remove);
    const after: ValueView = await this.reader.read(meta, PageRequest.first(10), '');
    this.record('stream XDEL', removed.ok && after.rows.length === 1, after.rows.length.toString());
  }

  private async checkGeo(): Promise<void> {
    const key = this.keyFor('geo');
    const handler: ValueHandler = this.handler(T_GEO);
    const cities: string[][] = [['Palermo', '13.361389', '38.115556'], ['Catania', '15.087267', '37.502668']];
    for (let i: number = 0; i < cities.length; i++) {
      const op: WriteOp = new WriteOp(W_ADD, key);
      op.field = cities[i][0];
      op.value = cities[i][1];
      op.lat = cities[i][2];
      const outcome: WriteOutcome = await this.writer.apply(handler, op);
      if (!outcome.ok) {
        this.record('geo GEOADD', false, outcome.message);
        return;
      }
    }
    const meta: KeyMeta = await this.metaOf(key);
    this.record('geo 建议（不自动切换）', meta.suggestGeo && meta.type === T_ZSET,
      'type=' + meta.type + ' suggest=' + meta.suggestGeo.toString());
    const view: ValueView = await this.reader.read(meta, PageRequest.first(10), T_GEO);
    this.record('geo 成员数', view.rows.length === 2, view.rows.length.toString());
    const palermo: boolean = view.rows.length > 0 && view.rows[0].cells[0] === 'Palermo';
    this.record('geo 坐标还原', palermo && view.rows[0].cells[1] === '13.361389' &&
      view.rows[0].cells[2] === '38.115556',
    view.rows.length > 0 ? view.rows[0].cells[1] + ',' + view.rows[0].cells[2] : '');
    this.record('geo 不加载在线底图', view.note.includes('不加载在线底图'), '');

    // 半径查询：以 Palermo 为中心 200 km，Catania 约 166 km，两个都应返回
    const geoHandler: GeoHandler = handler as GeoHandler;
    const replies: RespValue[] = await this.session.executeBatch(
      geoHandler.searchPlan(key, 'Palermo', 200));
    const nearby: ValueView = geoHandler.decodeSearch(replies);
    this.record('geo GEOSEARCH 半径', nearby.rows.length === 2,
      nearby.rows.length.toString() + ' 个：' + nearby.note);
  }

  private async checkJson(): Promise<void> {
    const key = this.keyFor('json');
    const handler: ValueHandler = this.handler(T_JSON);
    const op: WriteOp = new WriteOp(W_SET, key);
    op.value = '{"name":"reddy","n":1}';
    const outcome: WriteOutcome = await this.writer.apply(handler, op);
    if (!outcome.ok) {
      this.skipped += 1;
      this.lines.push('— json 跳过：' + outcome.message + '（服务端未安装 RedisJSON 模块）');
      return;
    }
    const meta: KeyMeta = await this.metaOf(key);
    const view: ValueView = await this.reader.read(meta, PageRequest.first(10), '');
    this.record('json 读回', view.text.includes('reddy'), short(view.text));
  }

  private async checkTtl(): Promise<void> {
    const key = this.prefix + 'str';
    const handler: ValueHandler = this.handler(T_STRING);
    const expire: WriteOp = new WriteOp(W_TTL, key);
    expire.ttlSeconds = 120;
    const set: WriteOutcome = await this.writer.apply(handler, expire);
    const withTtl: KeyMeta = await this.metaOf(key);
    this.record('TTL 设置', set.ok && withTtl.ttl > 0, 'ttl=' + withTtl.ttl.toString());
    const persist: WriteOp = new WriteOp(W_TTL, key);
    persist.ttlSeconds = 0;
    const cleared: WriteOutcome = await this.writer.apply(handler, persist);
    const withoutTtl: KeyMeta = await this.metaOf(key);
    this.record('TTL 移除', cleared.ok && withoutTtl.ttl === -1, 'ttl=' + withoutTtl.ttl.toString());
  }

  /**
   * 4.12：向 string 键发 hash 写命令，必须拿到服务端原文，且原值不受影响。
   * 这是最容易「看起来成功」的一条路径：本地不校验类型，服务端拒绝了，
   * 如果界面只把错误吞掉，用户会以为字段加上了。
   */
  private async checkWrongType(): Promise<void> {
    const key = this.prefix + 'str';
    const hash: ValueHandler = this.handler(T_HASH);
    const op: WriteOp = new WriteOp(W_ADD, key);
    op.field = 'f';
    op.value = 'v';
    const outcome: WriteOutcome = await this.writer.apply(hash, op);
    this.record('WRONGTYPE 不伪造成功', !outcome.ok && outcome.message.includes('WRONGTYPE'),
      short(outcome.message));

    const stringHandler: ValueHandler = this.handler(T_STRING);
    const meta: KeyMeta = await this.metaOf(key);
    const view: ValueView = await this.reader.read(meta, PageRequest.first(100), '');
    this.record('WRONGTYPE 后原值不变', view.text === 'hello-数据', short(view.text));
  }

  private async checkReadOnly(): Promise<void> {
    const key = this.prefix + 'str';
    const readOnlyWriter: ValueWriter = new ValueWriter(new SessionCommands(this.session), true);
    const op: WriteOp = new WriteOp(W_SET, key);
    op.value = 'should-not-write';
    const outcome: WriteOutcome = await readOnlyWriter.apply(this.handler(T_STRING), op);
    const meta: KeyMeta = await this.metaOf(key);
    const view: ValueView = await this.reader.read(meta, PageRequest.first(100), '');
    this.record('只读模式拦下写命令', outcome.blocked && view.text === 'hello-数据',
      outcome.blocked ? '未发送' : outcome.message);
  }

  // ---- 基础设施 ------------------------------------------------------------

  private handler(id: string): ValueHandler {
    const handler: ValueHandler | null = this.registry.byId(id);
    if (handler === null) {
      throw new Error('未注册的视图类型：' + id);
    }
    return handler;
  }

  private setOp(key: string, value: string): WriteOp {
    const op: WriteOp = new WriteOp(W_SET, key);
    op.value = value;
    return op;
  }

  private keyFor(suffix: string): string {
    const key: string = this.prefix + suffix;
    this.keys.push(key);
    return key;
  }

  /** 两轮读取元信息，与列表页走同一条代码路径。 */
  private async metaOf(key: string): Promise<KeyMeta> {
    const keys: string[] = [key];
    const plan1: BatchPlan = KeyMetaReader.phaseOnePlan(keys);
    const replies1: RespValue[] = await this.session.executeBatch(plan1.commands());
    const metas: KeyMeta[] = KeyMetaReader.decodePhaseOne(plan1, replies1, keys);
    const plan2: BatchPlan = KeyMetaReader.phaseTwoPlan(metas, this.registry);
    if (plan2.commands().length > 0) {
      const replies2: RespValue[] = await this.session.executeBatch(plan2.commands());
      KeyMetaReader.decodePhaseTwo(plan2, replies2, metas, this.registry);
    }
    return metas[0];
  }

  private record(name: string, pass: boolean, detail: string): void {
    if (!pass) {
      this.failures += 1;
    }
    this.lines.push((pass ? '✓ ' : '✗ ') + name + (detail.length > 0 ? '：' + detail : ''));
  }

  /** 只删自己创建的键；逐个 DEL 而不是 FLUSHDB。 */
  private async cleanup(): Promise<void> {
    let removed: number = 0;
    for (let i: number = 0; i < this.keys.length; i++) {
      const reply: RespValue = await this.session.execute(['DEL', this.keys[i]], 5000);
      if (intOf(reply) > 0) {
        removed += 1;
      }
    }
    this.lines.push('清理：删除 ' + removed.toString() + ' 个自检键');
  }
}

function short(text: string): string {
  const flat: string = text.split('\n').join(' ');
  return flat.length > 40 ? flat.substring(0, 40) + '…' : flat;
}
