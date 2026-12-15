import { FONT_SCALE_KEY, scaledFont } from '../format/FontScale';
import { RespStreamParser, ParseResult } from '../protocol/resp/RespParser';
import { STATUS_VALUE, STATUS_NEED_MORE } from '../protocol/resp/RespParser';
import { debugValue, escapeBytes } from '../protocol/resp/RespDebug';
import { encodeCommand } from '../protocol/resp/RespEncoder';
import { utf8Encode } from '../protocol/resp/Utf8';
import { redactArgs } from '../common/logger/Redact';
import { RedisConnection, replyText } from '../service/connection/RedisConnection';
import { ConnectionOptions } from '../service/connection/ConnectionOptions';
import { HandshakeResult, HandshakeError } from '../service/connection/Handshake';
import { CommandRouter, TOPO_SENTINEL, TOPO_STANDALONE, TOPO_CLUSTER } from '../service/connection/Router';
import { RedisSession } from '../service/connection/Session';
import { SentinelSession } from '../service/connection/SentinelSession';
import { ClusterSession } from '../service/connection/ClusterSession';
import { stateLabel } from '../service/connection/ConnectionState';
import { ConnectionProfile } from '../storage/ConnectionProfile';
import { ProfileStore, profileId } from '../storage/ProfileStore';
import { ExclusiveSession } from '../service/connection/Exclusive';
import { DataSelfCheck } from '../data/DataSelfCheck';
import { cangjieSessionProbe, CangjieProbeResult } from '../service/connection/CangjieProbe';
import { FormatSelfCheck } from '../format/FormatSelfCheck';
import { RespValue, RespBulk, RespErrorReply } from '../protocol/resp/RespValue';
import common from '@ohos.app.ability.common';
import { toastDone, toastFail } from './ActionToast';

/**
 * 诊断页。
 *
 * 外壳就位前这里是应用的唯一入口；现在降级成「诊断」标签，作用不变：
 * 不依赖 7.x 的键浏览界面，也能把协议、数据层、格式化层端到端跑一遍，
 * 失败时能直接看到哪个环节报了什么。压测入口也在这里，因为它产生的
 * 是演示数据，不该伪装成真实连接的内容。
 */

class CheckRow {
  readonly title: string;
  readonly ok: boolean;
  readonly detail: string;

  constructor(title: string, ok: boolean, detail: string) {
    this.title = title;
    this.ok = ok;
    this.detail = detail;
  }
}

function parseText(frame: string): string {
  const parser: RespStreamParser = new RespStreamParser();
  parser.push(utf8Encode(frame));
  const result: ParseResult = parser.next();
  if (result.status !== STATUS_VALUE) {
    return '[' + result.status + ']' + (result.message.length > 0 ? ' ' + result.message : '');
  }
  const value = result.value;
  return value === null ? '[null]' : debugValue(value);
}

function parseStatus(frame: string): string {
  const parser: RespStreamParser = new RespStreamParser();
  parser.push(utf8Encode(frame));
  return parser.next().status;
}

function expect(title: string, actual: string, expected: string): CheckRow {
  return new CheckRow(title, actual === expected, actual);
}

function toNumber(text: string, fallback: number): number {
  const value: number = Number(text);
  return isFinite(value) ? value : fallback;
}

function splitFeed(frame: string, expected: string): CheckRow {
  const bytes: Uint8Array = utf8Encode(frame);
  const parser: RespStreamParser = new RespStreamParser();
  for (let i: number = 0; i < bytes.length - 1; i++) {
    const one: Uint8Array = new Uint8Array(1);
    one[0] = bytes[i];
    parser.push(one);
    if (parser.next().status !== STATUS_NEED_MORE) {
      return new CheckRow('逐字节半包', false, '第 ' + i.toString() + ' 字节提前产出值');
    }
  }
  const last: Uint8Array = new Uint8Array(1);
  last[0] = bytes[bytes.length - 1];
  parser.push(last);
  const result: ParseResult = parser.next();
  const actual: string = result.status === STATUS_VALUE && result.value !== null
    ? debugValue(result.value) : '[' + result.status + ']';
  return new CheckRow('逐字节半包', actual === expected, actual);
}

function runChecks(): CheckRow[] {
  const rows: CheckRow[] = [];

  rows.push(expect('简单字符串', parseText('+OK\r\n'), '+OK'));
  rows.push(expect('错误回复', parseText('-ERR bad\r\n'), '-ERR bad'));
  rows.push(expect('整数', parseText(':42\r\n'), ':42'));
  rows.push(expect('批量字符串', parseText('$5\r\nhello\r\n'), '$5:hello'));
  rows.push(expect('空批量', parseText('$-1\r\n'), '_'));
  rows.push(expect('数组', parseText('*2\r\n$1\r\na\r\n:1\r\n'), '*2[$1:a,:1]'));
  rows.push(expect('RESP3 映射', parseText('%1\r\n+k\r\n,1.5\r\n'), '%1{+k=>,1.5}'));
  rows.push(expect('RESP3 布尔', parseText('#t\r\n'), '#t'));
  rows.push(splitFeed('*2\r\n%1\r\n+k\r\n,1.5\r\n~1\r\n+x\r\n', '*2[%1{+k=>,1.5},~1[+x]]'));

  const parser: RespStreamParser = new RespStreamParser();
  parser.push(utf8Encode('+OK\r\n:7\r\n'));
  const first: ParseResult = parser.next();
  const second: ParseResult = parser.next();
  const pipelined: string = first.value === null ? '?' : debugValue(first.value);
  const pipelined2: string = second.value === null ? '?' : debugValue(second.value);
  rows.push(new CheckRow('粘包两条', pipelined === '+OK' && pipelined2 === ':7',
    pipelined + ' / ' + pipelined2));

  const bad: RespStreamParser = new RespStreamParser();
  bad.push(utf8Encode('@nope\r\n'));
  rows.push(expect('非法前缀防护', bad.next().status, 'error'));

  let deep: string = '';
  for (let i: number = 0; i < 80; i++) {
    deep += '*1\r\n';
  }
  rows.push(expect('深度上限', parseStatus(deep + ':1\r\n'), 'error'));

  const encoded: Uint8Array = encodeCommand(['SET', 'k', 'a b"c']);
  rows.push(expect('命令编码', escapeBytes(encoded),
    '*3\\x0D\\x0A$3\\x0D\\x0ASET\\x0D\\x0A$1\\x0D\\x0Ak\\x0D\\x0A$5\\x0D\\x0Aa b"c\\x0D\\x0A'));

  const masked: string[] = redactArgs(['AUTH', 'hunter2']);
  rows.push(new CheckRow('AUTH 脱敏', masked[1] === '<redacted>', masked.join(' ')));

  return rows;
}

@Component
export struct DiagPane {
  @StorageLink(FONT_SCALE_KEY) private fontScale: number = 1.0;
  onStressDemo: () => void = () => {
  };
  /** 内容滚动边界上报：设置页用它决定「继续竖滑切栏目还是滚内容」。 */
  onEdge: (atTop: boolean, atBottom: boolean) => void = () => {
  };
  @State rows: CheckRow[] = [];
  @State passed: number = 0;
  @State host: string = '10.0.2.2';
  @State port: string = '6379';
  @State password: string = '';
  @State dbIndex: string = '0';
  @State connState: string = '未连接';
  @State reply: string = '';
  @State busy: boolean = false;
  @State topology: string = TOPO_STANDALONE;
  @State masterName: string = 'mymaster';
  @State savedHint: string = '';
  @State subState: string = '';
  @State subActive: boolean = false;
  private exclusive: ExclusiveSession | null = null;
  private session: RedisSession | null = null;
  private sessionTopology: string = '';
  private sessionSeq: number = 0;
  /** 滚动几何：滚动偏移、内容高、视口高——边界由此推算。 */
  private dgY: number = 0;
  private dgContentH: number = 0;
  private dgViewH: number = 0;

  /** 计算并上报滚动边界：内容不足一屏（maxY<=0）时上下边界同时可达。 */
  private reportEdge(): void {
    const maxY: number = this.dgContentH - this.dgViewH;
    this.onEdge(this.dgY <= 2, maxY <= 2 || this.dgY >= maxY - 2);
  }

  aboutToAppear(): void {
    this.rows = runChecks();
    let ok: number = 0;
    for (let i: number = 0; i < this.rows.length; i++) {
      if (this.rows[i].ok) {
        ok += 1;
      }
    }
    this.passed = ok;
    this.restoreLast();
  }

  aboutToDisappear(): void {
    const session: RedisSession | null = this.session;
    if (session !== null) {
      session.close();
    }
    const exclusive: ExclusiveSession | null = this.exclusive;
    if (exclusive !== null) {
      exclusive.close();
    }
  }

  private acquire(): RedisSession {
    if (this.session !== null && this.sessionTopology !== this.topology) {
      const stale: RedisSession = this.session;
      this.session = null;
      stale.close();
    }
    if (this.session === null) {
      const seq: number = this.sessionSeq + 1;
      this.sessionSeq = seq;
      // 诊断面板自己持有一条连接，拓扑要和用户选的一致：
      // 集群连接用普通连接去跑带键命令会被 MOVED 打回来，自检必然红一片
      this.session = this.topology === TOPO_SENTINEL ? new SentinelSession()
        : (this.topology === TOPO_CLUSTER ? new ClusterSession() : new RedisConnection());
      this.sessionTopology = this.topology;
      this.session.onState((state: string, detail: string) => {
        if (seq !== this.sessionSeq) {
          return;
        }
        this.connState = stateLabel(state) + '：' + detail;
      });
    }
    return this.session;
  }

  private async restoreLast(): Promise<void> {
    try {
      const context: common.UIAbilityContext = getContext(this) as common.UIAbilityContext;
      const profile: ConnectionProfile | null = await ProfileStore.last(context);
      if (profile === null) {
        return;
      }
      this.host = profile.host;
      this.port = profile.port.toString();
      this.dbIndex = profile.db.toString();
      this.topology = profile.topology;
      this.masterName = profile.masterName.length > 0 ? profile.masterName : 'mymaster';
      const password: string = await ProfileStore.password(profile);
      this.password = password;
      this.savedHint = '已恢复上次连接 ' + profile.describe() +
        (password.length > 0 ? '（密码已从安全存储读取）' : '');
    } catch (err) {
      this.savedHint = '恢复上次连接失败：' + (err as Error).message;
    }
  }

  private async persist(options: ConnectionOptions): Promise<void> {
    try {
      const context: common.UIAbilityContext = getContext(this) as common.UIAbilityContext;
      const id: string = profileId(options.topology, options.host, options.port, options.db,
        options.username);
      const profile: ConnectionProfile = ConnectionProfile.fromOptions(options, id);
      await ProfileStore.save(context, profile, options.password);
      this.savedHint = '已保存连接配置（密码写入安全存储）';
      toastDone(this.savedHint);
    } catch (err) {
      this.savedHint = '保存连接配置失败：' + (err as Error).message;
      toastFail(this.savedHint);
    }
  }

  private async toggleSubscribe(): Promise<void> {
    if (this.exclusive !== null) {
      await this.exclusive.close();
      this.exclusive = null;
      this.subActive = false;
      this.subState = '已取消订阅（独占连接已关闭）';
      toastDone(this.subState);
      return;
    }
    const options: ConnectionOptions = new ConnectionOptions(this.host, Number(this.port));
    options.password = this.password;
    options.db = toNumber(this.dbIndex, 0);
    options.topology = this.topology;
    options.masterName = this.masterName;

    if (this.topology === TOPO_SENTINEL && this.session instanceof SentinelSession) {
      const master = (this.session as SentinelSession).getMaster();
      if (master !== null) {
        options.host = master.host;
        options.port = master.port;
      }
    }

    const session: ExclusiveSession = new ExclusiveSession();
    this.subState = '订阅中…';
    try {
      await session.subscribe(options, 'reddy:demo', (channel: string, payload: string) => {
        this.subState = '收到 ' + channel + '：' + payload;
      });
      this.exclusive = session;
      this.subActive = true;
      this.subState = '已订阅 reddy:demo（独立连接，主连接可继续执行命令）';
      toastDone('已订阅 reddy:demo');
    } catch (err) {
      await session.close();
      this.subState = '订阅失败：' + (err as Error).message;
      toastFail(this.subState);
    }
  }

  private async doConnect(): Promise<void> {
    this.busy = true;
    this.connState = '连接中…';
    this.reply = '';
    const session: RedisSession = this.acquire();
    const options: ConnectionOptions = new ConnectionOptions(this.host, Number(this.port));
    options.password = this.password;
    options.db = toNumber(this.dbIndex, 0);
    options.connectTimeoutMs = 5000;
    options.topology = this.topology;
    options.masterName = this.masterName;
    try {
      const result: HandshakeResult = await session.connectWith(options);
      this.connState = '已连接 ' + options.describe() + ' · ' + result.describe();
      this.persist(options);
    } catch (err) {
      const code: string = err instanceof HandshakeError ? (err as HandshakeError).code : 'network';
      this.connState = '连接失败[' + code + ']：' + (err as Error).message;
    }
    this.busy = false;
  }

  private async doProbe(): Promise<void> {
    this.busy = true;
    try {
      const session: RedisSession = this.acquire();
      const lines: string[] = [];
      lines.push('PING → ' + await session.ping(5000));
      const cjProbe: CangjieProbeResult = await cangjieSessionProbe(this.host, Number(this.port), this.password);
      lines.push('仓颉 PING → ' + cjProbe.detail);
      const router: CommandRouter = session.getRouter();

      const key: string = 'reddy:selfcheck:' + Date.now().toString();
      await router.execute(['SET', key, 'hello'], 5000);
      const got: RespValue = await router.execute(['GET', key], 5000);
      lines.push('SET/GET → ' + replyText(got));
      const removed: RespValue = await router.execute(['DEL', key], 5000);
      lines.push('DEL → ' + replyText(removed) + '（探针键已清理）');

      const origin: number = router.currentDb();
      const size: RespValue = await router.execute(['DBSIZE'], 5000);
      lines.push('DBSIZE(db' + origin.toString() + ') → ' + replyText(size));

      const target: number = origin === 2 ? 3 : 2;
      const switched: RespValue = await router.execute(['SELECT', target.toString()], 5000);
      if (switched instanceof RespErrorReply) {
        lines.push('SELECT ' + target.toString() + ' → ' + replyText(switched) + '（集群仅支持 db0）');
      } else {
        const size2: RespValue = await router.execute(['DBSIZE'], 5000);
        lines.push('SELECT ' + target.toString() + ' → 当前 db' + router.currentDb().toString() +
          '，DBSIZE → ' + replyText(size2));
        await router.execute(['SELECT', origin.toString()], 5000);
        lines.push('回到 db' + router.currentDb().toString());
      }

      const startedAt: number = Date.now();
      const tasks: Promise<RespValue>[] = [];
      for (let i: number = 0; i < 100; i++) {
        tasks.push(router.execute(['ECHO', i.toString()], 5000));
      }
      const replies: RespValue[] = await Promise.all(tasks);
      let ordered: number = 0;
      for (let i: number = 0; i < replies.length; i++) {
        const reply: RespValue = replies[i];
        if (reply instanceof RespBulk && reply.text() === i.toString()) {
          ordered += 1;
        }
      }
      lines.push('100×ECHO → ' + ordered.toString() + '/100 顺序一致，' +
        (Date.now() - startedAt).toString() + ' ms');
      if (session instanceof SentinelSession) {
        lines.push('拓扑 → ' + (session as SentinelSession).routeText());
      } else if (session instanceof ClusterSession) {
        lines.push('拓扑 → ' + (session as ClusterSession).routeText());
      }
      this.reply = lines.join('\n');
    } catch (err) {
      this.reply = '失败：' + (err as Error).message;
    }
    this.busy = false;
  }

  private async doDataCheck(): Promise<void> {
    this.busy = true;
    try {
      const session: RedisSession = this.acquire();
      await session.ping(5000);
      const prefix: string = 'reddy:dc:' + Date.now().toString() + ':';
      const check: DataSelfCheck = new DataSelfCheck(session, prefix, true);
      const lines: string[] = await check.run();
      this.reply = lines.join('\n');
    } catch (err) {
      this.reply = '数据层自检失败：' + (err as Error).message;
    }
    this.busy = false;
  }

  private async doFormatCheck(): Promise<void> {
    this.busy = true;
    try {
      const session: RedisSession = this.acquire();
      await session.ping(5000);
      const prefix: string = 'reddy:fc:' + Date.now().toString() + ':';
      const check: FormatSelfCheck = new FormatSelfCheck(session, prefix);
      const lines: string[] = await check.run();
      this.reply = lines.join('\n');
    } catch (err) {
      this.reply = '格式化自检失败：' + (err as Error).message;
    }
    this.busy = false;
  }

  private async doClose(): Promise<void> {
    const session: RedisSession | null = this.session;
    if (session !== null) {
      await session.close();
    }
    this.connState = '已断开';
  }

  private async doReconnect(): Promise<void> {
    const session: RedisSession | null = this.session;
    if (session === null) {
      this.connState = '尚未连接，无重连可试';
      return;
    }
    session.reconnectNow();
    this.connState = '已请求重连：' + stateLabel(session.getState());
  }

  build() {
    Column() {
      Scroll() {
        Column() {
          Row({ space: 6 }) {
            Text('单机')
              .fontSize(scaledFont(11, this.fontScale))
              .padding({ left: 10, right: 10, top: 4, bottom: 4 })
              .borderRadius(6)
              .fontColor(this.topology === TOPO_STANDALONE
                ? $r('app.color.accent') : $r('app.color.text_secondary'))
              .backgroundColor(this.topology === TOPO_STANDALONE
                ? $r('app.color.accent_soft') : $r('app.color.bg_code'))
              .onClick(() => this.topology = TOPO_STANDALONE)
            Text('Sentinel')
              .fontSize(scaledFont(11, this.fontScale))
              .padding({ left: 10, right: 10, top: 4, bottom: 4 })
              .borderRadius(6)
              .fontColor(this.topology === TOPO_SENTINEL
                ? $r('app.color.accent') : $r('app.color.text_secondary'))
              .backgroundColor(this.topology === TOPO_SENTINEL
                ? $r('app.color.accent_soft') : $r('app.color.bg_code'))
              .onClick(() => this.topology = TOPO_SENTINEL)
            Text('Cluster')
              .fontSize(scaledFont(11, this.fontScale))
              .padding({ left: 10, right: 10, top: 4, bottom: 4 })
              .borderRadius(6)
              .fontColor(this.topology === TOPO_CLUSTER
                ? $r('app.color.accent') : $r('app.color.text_secondary'))
              .backgroundColor(this.topology === TOPO_CLUSTER
                ? $r('app.color.accent_soft') : $r('app.color.bg_code'))
              .onClick(() => this.topology = TOPO_CLUSTER)
            if (this.topology === TOPO_SENTINEL) {
              TextInput({ text: this.masterName, placeholder: 'master 名称' })
                .layoutWeight(1)
                .height(30)
                .fontSize(scaledFont(11, this.fontScale))
                .placeholderFont({ size: 10 })
                .placeholderColor($r('app.color.text_secondary'))
                .backgroundColor($r('app.color.bg_code'))
                .borderRadius(6)
                .onChange((value: string) => this.masterName = value)
            }
          }
          .width('100%')
          .margin({ bottom: 8 })

          Row({ space: 8 }) {
            TextInput({ text: this.host, placeholder: '主机' })
              .layoutWeight(1)
              .height(32)
              .fontSize(scaledFont(12, this.fontScale))
              .placeholderFont({ size: 11 })
              .placeholderColor($r('app.color.text_secondary'))
              .backgroundColor($r('app.color.bg_code'))
              .borderRadius(7)
              .onChange((value: string) => this.host = value)
            TextInput({ text: this.port, placeholder: '端口' })
              .width(64)
              .height(32)
              .fontSize(scaledFont(12, this.fontScale))
              .placeholderFont({ size: 11 })
              .placeholderColor($r('app.color.text_secondary'))
              .type(InputType.Number)
              .backgroundColor($r('app.color.bg_code'))
              .borderRadius(7)
              .onChange((value: string) => this.port = value)
          }
          .width('100%')

          Row({ space: 8 }) {
            TextInput({ text: this.password, placeholder: '密码（无密码留空）' })
              .layoutWeight(1)
              .height(32)
              .fontSize(scaledFont(12, this.fontScale))
              .placeholderFont({ size: 11 })
              .placeholderColor($r('app.color.text_secondary'))
              .type(InputType.Password)
              .backgroundColor($r('app.color.bg_code'))
              .borderRadius(7)
              .onChange((value: string) => this.password = value)
            TextInput({ text: this.dbIndex, placeholder: '库' })
              .width(64)
              .height(32)
              .fontSize(scaledFont(12, this.fontScale))
              .placeholderFont({ size: 11 })
              .placeholderColor($r('app.color.text_secondary'))
              .type(InputType.Number)
              .backgroundColor($r('app.color.bg_code'))
              .borderRadius(7)
              .onChange((value: string) => this.dbIndex = value)
          }
          .width('100%')
          .margin({ top: 8 })

          Row({ space: 8 }) {
            Button('连接')
              .height(32)
              .fontSize(scaledFont(12, this.fontScale))
              .layoutWeight(1)
              .enabled(!this.busy)
              .onClick(() => {
                this.doConnect();
              })
            Button('自检命令')
              .height(32)
              .fontSize(scaledFont(12, this.fontScale))
              .layoutWeight(1)
              .enabled(!this.busy)
              .backgroundColor($r('app.color.bg_surface_tertiary'))
              .fontColor($r('app.color.text_primary'))
              .onClick(() => {
                this.doProbe();
              })
            Button('重连')
              .height(32)
              .fontSize(scaledFont(11, this.fontScale))
              .width(56)
              .backgroundColor($r('app.color.bg_surface_tertiary'))
              .fontColor($r('app.color.text_primary'))
              .enabled(!this.busy)
              .onClick(() => {
                this.doReconnect();
              })
            Button('断开')
              .height(32)
              .fontSize(scaledFont(12, this.fontScale))
              .width(56)
              .backgroundColor($r('app.color.bg_surface_tertiary'))
              .fontColor($r('app.color.text_primary'))
              .enabled(!this.busy)
              .onClick(() => {
                this.doClose();
              })
          }
          .width('100%')
          .margin({ top: 8 })

          Row({ space: 8 }) {
            Button(this.subActive ? '取消订阅' : '订阅测试')
              .height(30)
              .fontSize(scaledFont(11, this.fontScale))
              .layoutWeight(1)
              .enabled(!this.busy)
              .backgroundColor(this.subActive
                ? $r('app.color.accent_soft') : $r('app.color.bg_surface_tertiary'))
              .fontColor(this.subActive ? $r('app.color.accent') : $r('app.color.text_primary'))
              .onClick(() => {
                this.toggleSubscribe();
              })
            Button('数据层自检')
              .height(30)
              .fontSize(scaledFont(11, this.fontScale))
              .layoutWeight(1)
              .enabled(!this.busy)
              .backgroundColor($r('app.color.bg_surface_tertiary'))
              .fontColor($r('app.color.text_primary'))
              .onClick(() => {
                this.doDataCheck();
              })
            Button('格式化自检')
              .height(30)
              .fontSize(scaledFont(11, this.fontScale))
              .layoutWeight(1)
              .enabled(!this.busy)
              .backgroundColor($r('app.color.bg_surface_tertiary'))
              .fontColor($r('app.color.text_primary'))
              .onClick(() => {
                this.doFormatCheck();
              })
          }
          .width('100%')
          .margin({ top: 6 })

          Row({ space: 8 }) {
            Button('10 万行滚动压测')
              .height(30)
              .fontSize(scaledFont(11, this.fontScale))
              .layoutWeight(1)
              .backgroundColor($r('app.color.bg_surface_tertiary'))
              .fontColor($r('app.color.accent'))
              .onClick(() => this.onStressDemo())
          }
          .width('100%')
          .margin({ top: 6 })

          if (this.subState.length > 0) {
            Text(this.subState)
              .fontSize(scaledFont(10, this.fontScale))
              .fontColor($r('app.color.text_tertiary'))
              .width('100%')
              .margin({ top: 4 })
          }

          Text(this.connState)
            .fontSize(scaledFont(11, this.fontScale))
            .fontColor($r('app.color.text_secondary'))
            .width('100%')
            .margin({ top: 8 })
          if (this.savedHint.length > 0) {
            Text(this.savedHint)
              .fontSize(scaledFont(10, this.fontScale))
              .fontColor($r('app.color.text_tertiary'))
              .width('100%')
              .margin({ top: 2 })
          }
          Text(this.reply.length > 0 ? this.reply
            : '点击「自检命令」依次执行 PING / SET / GET / SELECT / ECHO')
            .fontSize(scaledFont(10.5, this.fontScale))
            .fontColor(this.reply.length > 0
              ? $r('app.color.text_primary') : $r('app.color.text_tertiary'))
            .width('100%')
            .margin({ top: 4 })
        }
        .width('100%')
        .padding({ left: 14, right: 14, top: 12, bottom: 12 })
        .alignItems(HorizontalAlign.Start)
        .onAreaChange((_o: Area, nv: Area) => {
          this.dgContentH = nv.height as number;
          this.reportEdge();
        })
      }
      .layoutWeight(1)
      .width('100%')
      .align(Alignment.Top)
      .onScroll((_x: number, y: number) => {
        this.dgY = y;
        this.reportEdge();
      })
      .onAreaChange((_o: Area, nv: Area) => {
        this.dgViewH = nv.height as number;
        this.reportEdge();
      })
    }
    .width('100%')
    .height('100%')
    .backgroundColor($r('app.color.bg_surface'))
  }
}
