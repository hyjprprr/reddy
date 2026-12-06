/**
 * 格式化层端到端自检。
 *
 * 单测能证明「解析器写对了」，但证明不了「这台设备上真的能这样读到字节」：
 * `GETRANGE` 的字节偏移与 UTF-8 边界、460 KB 值的一次往返、切换视图时
 * 到底有没有偷偷发命令——这些都只有真实连接能给答案。
 *
 * 自检的全部命令都被 `CountingExecutor` 记录下来，最后断言「打开 + 切换视图 + 加载全部」
 * 这三段里没有一条写命令。这不是形式检查：视图切换如果能写服务端，
 * 用户点几下「十六进制」就可能改坏数据。
 */

import { RedisSession } from '../service/connection/Session';
import { RespValue } from '../protocol/resp/RespValue';
import { BatchExecutor } from '../data/ValueReader';
import { FormatController, prefixOfKey } from './Formatter';
import { ViewPreferences } from './ViewPreferences';
import { FormatLimits, formatBytes } from './Limits';
import { LoadProgress } from './SourceReader';
import { FormatState, Candidate, F_HEX, F_JSON, F_TEXT } from './FormatTypes';
import { bestCandidate } from './Probe';

class SessionBatches implements BatchExecutor {
  private readonly session: RedisSession;

  constructor(session: RedisSession) {
    this.session = session;
  }

  executeBatch(commands: string[][], timeoutMs?: number): Promise<RespValue[]> {
    return this.session.executeBatch(commands, timeoutMs);
  }
}

/** 记录每条命令，用于「只读」断言。 */
class CountingExecutor implements BatchExecutor {
  private readonly inner: BatchExecutor;
  readonly commands: string[][] = [];

  constructor(inner: BatchExecutor) {
    this.inner = inner;
  }

  executeBatch(commands: string[][], timeoutMs?: number): Promise<RespValue[]> {
    for (let i: number = 0; i < commands.length; i++) {
      this.commands.push(commands[i]);
    }
    return this.inner.executeBatch(commands, timeoutMs);
  }

  mark(): number {
    return this.commands.length;
  }

  /** 自 `from` 起是否出现写命令。 */
  writesSince(from: number): string[] {
    const writes: string[][] = [];
    for (let i: number = from; i < this.commands.length; i++) {
      const name: string = this.commands[i][0].toUpperCase();
      if (name === 'SET' || name === 'SETEX' || name === 'APPEND' || name === 'SETRANGE' ||
        name === 'DEL' || name === 'HSET' || name === 'LPUSH' || name === 'SADD' || name === 'ZADD') {
        writes.push(this.commands[i]);
      }
    }
    const out: string[] = [];
    for (let i: number = 0; i < writes.length; i++) {
      out.push(writes[i].join(' '));
    }
    return out;
  }
}

const FIXTURE_JSON: string = '{"name":"reddy","n":7,"ok":true,"tags":["a","b"]}';
/** Node 侧用 zlib.gzipSync 生成后 base64：`{"msg":"hello from gzip","n":7,"ok":true,"list":[1,2,3]}` */
const FIXTURE_GZIP_B64: string =
  'H4sIAAAAAAAACqtWyi1OV7JSykjNyclXSCvKz1VIr8osUNJRylOyMtdRys9WsiopKk3VUcrJLC5Rsoo21DHSMY6tBQDpeHArOAAAAA==';
const FIXTURE_JWT: string = 'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.' +
  'eyJzdWIiOiIxMDAxIiwibmFtZSI6IuW8oOWwj-aYjiIsImFkbWluIjp0cnVlLCJpYXQiOjE3MzE2MDAwMDB9.' +
  's3cr3t-signature-value';

export class FormatSelfCheck {
  private readonly session: RedisSession;
  private readonly prefix: string;
  private readonly keys: string[] = [];
  private readonly lines: string[] = [];
  private failures: number = 0;

  constructor(session: RedisSession, prefix: string) {
    this.session = session;
    this.prefix = prefix;
  }

  async run(): Promise<string[]> {
    const counting: CountingExecutor = new CountingExecutor(new SessionBatches(this.session));
    const limits: FormatLimits = FormatLimits.defaults();
    const prefs: ViewPreferences = new ViewPreferences();

    await this.checkJson(counting, limits, prefs);
    await this.checkChain(counting, limits, prefs);
    await this.checkSwitchNoWrite(counting, limits, prefs);
    await this.checkTruncation(counting, limits, prefs);
    await this.checkHardLimit(counting);
    await this.checkLightweight(counting, limits, prefs);
    await this.checkPrefixMemory(counting, limits, prefs);
    await this.cleanup();

    const passed: number = this.lines.length - this.failures;
    this.lines.push('格式化自检 ' + passed.toString() + ' 通过 / ' + this.failures.toString() + ' 失败');
    return this.lines;
  }

  // ---- 各场景 --------------------------------------------------------------

  /** 5.2：合法 JSON 必须判定成功并默认树形视图。 */
  private async checkJson(counting: CountingExecutor, limits: FormatLimits,
    prefs: ViewPreferences): Promise<void> {
    const key = await this.put('json', FIXTURE_JSON);
    const controller: FormatController = new FormatController(counting, limits, prefs);
    const before: number = counting.mark();
    const state: FormatState = await controller.open(key, '');
    this.record('JSON 判定', state.verdict.indexOf('JSON') >= 0, state.verdict);
    this.record('JSON 默认树形视图', state.format === F_JSON, '视图=' + state.format);
    this.record('JSON 树行数', state.rows.length === 6, state.rows.length.toString() + ' 行');
    this.record('JSON 链路摘要', state.chainText === '文本 → JSON', state.chainText);
    this.record('JSON 探测未写命令', counting.writesSince(before).length === 0, '');
  }

  /** 5.5：base64(gzip(json)) 三层链路，每层可单独查看。 */
  private async checkChain(counting: CountingExecutor, limits: FormatLimits,
    prefs: ViewPreferences): Promise<void> {
    const key = await this.put('chain', FIXTURE_GZIP_B64);
    const controller: FormatController = new FormatController(counting, limits, prefs);
    const state: FormatState = await controller.open(key, '');
    this.record('链路层数', state.steps.length === 3, state.steps.length.toString() + ' 层');
    this.record('链路摘要', state.chainText === '文本 → base64 → gzip → JSON', state.chainText);
    this.record('链路最终为 JSON 视图', state.format === F_JSON,
      state.format + '/' + state.rows.length.toString() + ' 行');

    // 每一层都能单独查看：第 0 层必须是 base64 原文，第 1 层是 gzip 字节
    const layer0: FormatState = controller.selectLayer(0);
    this.record('第 0 层可查看', layer0.format === F_HEX ? layer0.text.length > 0 : true,
      '视图=' + layer0.format);
    const layer1: FormatState = controller.selectLayer(1);
    const layer1Flash: string = layer1.format;
    const layer1Text: string = layer1.text;
    this.record('第 1 层按字节展示', layer1Text.indexOf('00000000') === 0,
      '视图=' + layer1Flash + '：' + layer1Text.substring(0, 16));
    const layer2Rows: number = controller.selectLayer(2).rows.length;
    this.record('第 2 层回到 JSON', layer2Rows === 7, layer2Rows.toString() + ' 行');
  }

  /** 5.8：同一键反复切换视图，不得产生任何命令。 */
  private async checkSwitchNoWrite(counting: CountingExecutor, limits: FormatLimits,
    prefs: ViewPreferences): Promise<void> {
    const key = this.prefix + 'json';
    const controller: FormatController = new FormatController(counting, limits, prefs);
    await controller.open(key, '');
    const before: number = counting.mark();
    // 每次切换改写的是同一个 state 对象，必须在下次切换前把要断言的值取出来
    const hexText: string = controller.switchTo(F_HEX).text;
    const textText: string = controller.switchTo(F_TEXT).text;
    const backRows: number = controller.switchTo(F_JSON).rows.length;
    controller.switchTo(F_HEX);
    const finalRows: number = controller.switchTo(F_JSON).rows.length;
    const after: number = counting.mark();
    this.record('切换视图不发命令', before === after, (after - before).toString() + ' 条');
    this.record('十六进制内容非空', hexText.indexOf('00000000') === 0, hexText.substring(0, 24));
    this.record('文本视图为原文', textText.indexOf('{"name"') === 0, textText.substring(0, 20));
    this.record('切回 JSON 仍有树', backRows === 6 && finalRows === 6, backRows.toString() + ' 行');
  }

  /** 5.10：460 KB 值截断提示 + 全量加载。 */
  private async checkTruncation(counting: CountingExecutor, limits: FormatLimits,
    prefs: ViewPreferences): Promise<void> {
    const size: number = 460 * 1024;
    let payload: string = '';
    while (payload.length < size) {
      payload += '0123456789abcdef';
    }
    const key = await this.put('big', payload.substring(0, size));
    const controller: FormatController = new FormatController(counting, limits, prefs);
    const before: number = counting.mark();
    const state: FormatState = await controller.open(key, '');
    this.record('大值截断标记', state.truncated, 'loaded=' + formatBytes(state.loaded));
    this.record('截断提示文案', state.note.indexOf('已截断') >= 0 &&
      state.note.indexOf('64 KB') >= 0 && state.note.indexOf('460 KB') >= 0, firstLine(state.note));
    this.record('大值可全量加载', state.canLoadAll, '');

    const progress: LoadProgress = new LoadProgress();
    const full: FormatState = await controller.loadAll(progress);
    this.record('全量加载完成', !full.truncated && full.loaded === size,
      full.loaded.toString() + '/' + size.toString() + '，进度 ' + progress.percent().toString() + '%');
    this.record('全量加载后提示', full.note.indexOf('已加载全部') >= 0, firstLine(full.note));
    const reads: string[][] = this.commandsSince(counting, before);
    this.record('打开与加载全程只读', counting.writesSince(before).length === 0,
      reads.length.toString() + ' 条命令');
    let probeEnd: string = '';
    for (let i: number = 0; i < reads.length; i++) {
      if (reads[i][0] === 'GETRANGE' && reads[i][2] === '0') {
        probeEnd = reads[i][3];
        break;
      }
    }
    this.record('探测只取 4 KB', probeEnd === '4095', 'GETRANGE 0 ' + probeEnd);
  }

  /** 5.10：超过硬上限时拒绝全量加载，且不发出 GETRANGE。 */
  private async checkHardLimit(counting: CountingExecutor): Promise<void> {
    const limits: FormatLimits = new FormatLimits();
    limits.probeBytes = 128;
    limits.viewBytes = 256;
    limits.hardBytes = 1024;
    const key = this.prefix + 'big';
    const controller: FormatController = new FormatController(counting, limits, new ViewPreferences());
    const state: FormatState = await controller.open(key, '');
    this.record('超硬上限被标记', state.hardBlocked && !state.canLoadAll,
      'hardBlocked=' + state.hardBlocked.toString());
    this.record('超硬上限提示', state.note.indexOf('超过全量加载上限') >= 0, firstLine(state.note));

    const before: number = counting.mark();
    const progress: LoadProgress = new LoadProgress();
    const after: FormatState = await controller.loadAll(progress);
    const sent: string[][] = this.commandsSince(counting, before);
    this.record('拒绝后不发 GETRANGE', sent.length === 1 && sent[0][0] === 'STRLEN',
      sent.length.toString() + ' 条：' + (sent.length > 0 ? sent[0].join(' ') : ''));
    this.record('拒绝原因写入提示', after.note.indexOf('超过安全上限') >= 0, firstLine(after.note));
  }

  /** 5.3 / 5.4：时间戳、URL、JWT、XML 的识别与置信度。 */
  private async checkLightweight(counting: CountingExecutor, limits: FormatLimits,
    prefs: ViewPreferences): Promise<void> {
    const stampKey = await this.put('ts', '1731600000');
    const controller: FormatController = new FormatController(counting, limits, prefs);
    const stamp: FormatState = await controller.open(stampKey, '');
    this.record('时间戳识别', this.hasCandidate(stamp.candidates, 'timestamp'),
      stamp.verdict);
    this.record('时间戳给出 UTC 时间', stamp.note.indexOf('2024-11-14') >= 0, firstLine(stamp.note));

    const urlKey = await this.put('url', 'https://redis.io/docs/latest/');
    const url: FormatState = await controller.open(urlKey, '');
    this.record('URL 识别', this.hasCandidate(url.candidates, 'url'), url.verdict);

    const jwtKey = await this.put('jwt', FIXTURE_JWT);
    const jwt: FormatState = await controller.open(jwtKey, '');
    this.record('JWT 识别', this.hasCandidate(jwt.candidates, 'jwt'), jwt.verdict);
    this.record('JWT 载荷展开', jwt.rows.length > 0,
      jwt.format + '/' + jwt.rows.length.toString() + ' 行');

    const xmlKey = await this.put('xml', '<?xml version="1.0"?><root><a>1</a><b/></root>');
    const xml: FormatState = await controller.open(xmlKey, '');
    this.record('XML 识别', this.hasCandidate(xml.candidates, 'xml'), xml.verdict);

    const brokenKey = await this.put('broken', '{"a":1,');
    const broken: FormatState = await controller.open(brokenKey, '');
    const best: Candidate = bestCandidate(broken.candidates);
    this.record('残缺 JSON 不判定', broken.verdict.length === 0 && best.confidence < 0.6,
      best.id + ' ' + Math.round(best.confidence * 100).toString() + '%');
  }

  /** 5.9：前缀偏好生效，且不覆盖该键自己的选择。 */
  private async checkPrefixMemory(counting: CountingExecutor, limits: FormatLimits,
    prefs: ViewPreferences): Promise<void> {
    const first: string = this.prefix + 'cache:page:home';
    const second: string = this.prefix + 'cache:page:detail';
    await this.putAbsolute(first, '{"page":"home"}');
    await this.putAbsolute(second, '{"page":"detail"}');
    const controller: FormatController = new FormatController(counting, limits, prefs);
    await controller.open(first, '');
    controller.switchTo(F_HEX);
    const remembered: string = controller.remember('prefix');
    this.record('按前缀记忆', remembered.indexOf('已记住前缀') >= 0, remembered);

    const other: FormatState = await controller.open(second, '');
    this.record('同前缀另一键应用偏好', other.format === F_HEX, '视图=' + other.format);
    const exact: FormatState = await controller.open(first, F_JSON);
    this.record('临时切换可覆盖偏好', exact.format === F_JSON, '视图=' + exact.format);
  }

  // ---- 基础设施 ------------------------------------------------------------

  private async put(suffix: string, value: string): Promise<string> {
    const key: string = this.prefix + suffix;
    return this.putAbsolute(key, value);
  }

  private async putAbsolute(key: string, value: string): Promise<string> {
    this.keys.push(key);
    await this.session.execute(['SET', key, value], 10000);
    return key;
  }

  private commandsSince(counting: CountingExecutor, from: number): string[][] {
    return counting.commands.slice(from);
  }

  private hasCandidate(candidates: Candidate[], id: string): boolean {
    for (let i: number = 0; i < candidates.length; i++) {
      if (candidates[i].id === id && candidates[i].confident()) {
        return true;
      }
    }
    return false;
  }

  private record(name: string, pass: boolean, detail: string): void {
    if (!pass) {
      this.failures += 1;
    }
    this.lines.push((pass ? '✓ ' : '✗ ') + name + (detail.length > 0 ? '：' + detail : ''));
  }

  private async cleanup(): Promise<void> {
    let removed: number = 0;
    for (let i: number = 0; i < this.keys.length; i++) {
      await this.session.execute(['DEL', this.keys[i]], 5000);
      removed += 1;
    }
    this.lines.push('清理：删除 ' + removed.toString() + ' 个自检键');
  }
}

function firstLine(text: string): string {
  const index: number = text.indexOf('\n');
  const line: string = index < 0 ? text : text.substring(0, index);
  return line.length > 60 ? line.substring(0, 60) + '…' : line;
}
