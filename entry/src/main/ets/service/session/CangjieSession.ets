import { ConnectionOptions, cloneOptions } from './ConnectionOptions';
import { HandshakeError, HandshakeResult } from './Handshake';
import { CommandRouter, TOPO_CLUSTER, TOPO_SENTINEL } from './Router';
import { CONN_CLOSED, CONN_CONNECTED, CONN_CONNECTING, CONN_FAILED, CONN_IDLE, CONN_RECONNECTING, StateListener }
  from './ConnectionState';
import { RedisSession } from './Session';
import { assertWritable } from '../../domain/policy/CommandPolicy';
import { RespBulk, RespErrorReply, RespSimple, RespValue } from '../../domain/resp/RespValue';
import { CangjieBatchExecutor, CangjieCommandExecutor } from '../../cj/CangjieExecutor';
import {
  cjSessionCloseValue, cjSessionOpenModeTlsValue, cjSessionOpenModeValue, cjSessionOpenTlsValue, cjSessionOpenValue,
  cjSessionScanAllKeysValue, CangjieScanReply, CangjieSessionState
} from '../../cj/CangjieBridge';

/** 三种拓扑对界面暴露同一个路由器；真正的路由在仓颉引擎内部完成。 */
class CangjieRouter implements CommandRouter {
  private readonly session: CangjieSession;
  private readonly topologyName: string;
  private db: number = 0;

  constructor(session: CangjieSession, topologyName: string, initialDb: number) {
    this.session = session;
    this.topologyName = topologyName;
    this.db = topologyName === TOPO_CLUSTER ? 0 : initialDb;
  }

  topology(): string {
    return this.topologyName;
  }

  currentDb(): number {
    return this.db;
  }

  setCurrentDb(db: number): void {
    this.db = this.topologyName === TOPO_CLUSTER ? 0 : db;
  }

  reset(): void {
    this.db = this.topologyName === TOPO_CLUSTER ? 0 : this.db;
  }

  async execute(args: string[], timeoutMs: number): Promise<RespValue> {
    assertWritable(args);
    const reply: RespValue = await this.session.execute(args, timeoutMs);
    if (!(reply instanceof RespErrorReply) && args.length === 2 && args[0].toUpperCase() === 'SELECT') {
      const target: number = Number(args[1]);
      if (isFinite(target)) {
        this.setCurrentDb(target);
      }
    }
    return reply;
  }
}

let sessionSeq: number = 0;

/**
 * 仓颉会话：ArkTS 侧唯一连接实现。
 *
 * `RedisSession` 的方法全部落到互操作桥：连接、命令、批量、全量 SCAN 与状态
 * 都由仓颉引擎负责，ArkTS 只保留展示需要的镜像（当前库号与状态文案）。
 */
export class CangjieSession implements RedisSession {
  private readonly topologyName: string;
  private readonly router: CangjieRouter;
  private sessionId: string = '';
  private state: string = CONN_IDLE;
  private detail: string = '';
  private listener: StateListener | null = null;
  private options: ConnectionOptions | null = null;
  private closing: boolean = false;
  private readonly seq: number;

  constructor(topologyName: string) {
    this.topologyName = topologyName;
    sessionSeq += 1;
    this.seq = sessionSeq;
    this.router = new CangjieRouter(this, topologyName, 0);
  }

  /** 引擎侧会话标识：格式化等能力按它复用同一条连接。 */
  engineId(): string {
    return this.sessionId;
  }

  async connectWith(options: ConnectionOptions): Promise<HandshakeResult> {
    this.options = cloneOptions(options);
    this.closing = false;
    this.sessionId = 'sess-' + this.topologyName + '-' + Date.now().toString() + '-' + this.seq.toString();
    this.emit(CONN_CONNECTING, '仓颉引擎连接 ' + options.host + ':' + options.port.toString());

    const onState = (state: string, code: string, message: string): void => {
      this.onEngineState(state, code, message);
    };
    const modeTopology: boolean = this.topologyName === TOPO_SENTINEL || this.topologyName === TOPO_CLUSTER;
    let status: CangjieSessionState;
    if (options.tls && modeTopology) {
      status = cjSessionOpenModeTlsValue(this.sessionId, this.topologyName, options.host, options.port,
        options.masterName, options.host, options.caPem, options.password, options.db,
        options.connectTimeoutMs, onState);
    } else if (options.tls) {
      status = cjSessionOpenTlsValue(this.sessionId, options.host, options.port, options.host, options.caPem,
        options.password, options.db, options.connectTimeoutMs, onState);
    } else if (modeTopology) {
      status = cjSessionOpenModeValue(this.sessionId, this.topologyName, options.host, options.port,
        options.masterName, options.password, options.db, options.connectTimeoutMs, onState);
    } else {
      status = cjSessionOpenValue(this.sessionId, options.host, options.port, options.password, options.db,
        options.connectTimeoutMs, onState);
    }
    if (!status.ok) {
      this.state = CONN_FAILED;
      this.detail = status.errorMessage;
      throw new HandshakeError(status.errorCode, status.errorMessage);
    }
    this.router.setCurrentDb(this.topologyName === TOPO_CLUSTER ? 0 : options.db);
    this.emit(CONN_CONNECTED, '仓颉引擎已连接 ' + options.host + ':' + options.port.toString());
    return new HandshakeResult('3', '', options.password.length > 0,
      this.topologyName === TOPO_CLUSTER ? 0 : options.db, ['仓颉引擎']);
  }

  topology(): string {
    return this.topologyName;
  }

  getRouter(): CommandRouter {
    return this.router;
  }

  execute(args: string[], timeoutMs: number = 8000): Promise<RespValue> {
    if (this.sessionId.length === 0) {
      return Promise.reject(new Error('仓颉会话未连接'));
    }
    const executor: CangjieCommandExecutor = new CangjieCommandExecutor(this.sessionId, timeoutMs);
    return executor.execute(args, timeoutMs);
  }

  executeBatch(commands: string[][], timeoutMs: number = 8000): Promise<RespValue[]> {
    if (this.sessionId.length === 0) {
      return Promise.reject(new Error('仓颉会话未连接'));
    }
    const executor: CangjieBatchExecutor = new CangjieBatchExecutor(this.sessionId, timeoutMs);
    return executor.executeBatch(commands, timeoutMs);
  }

  async ping(timeoutMs: number = 5000): Promise<string> {
    const value: RespValue = await this.execute(['PING'], timeoutMs);
    if (value instanceof RespErrorReply) {
      throw new Error(value.message);
    }
    if (value instanceof RespSimple) {
      return value.text;
    }
    if (value instanceof RespBulk) {
      return value.text();
    }
    return '非预期回复：' + value.kind;
  }

  /** 全量扫键：集群由引擎按主节点逐个 SCAN 后合并去重。 */
  async scanAllKeys(match: string, timeoutMs: number = 5000): Promise<string[]> {
    if (this.sessionId.length === 0) {
      throw new Error('仓颉会话未连接');
    }
    const reply: CangjieScanReply = cjSessionScanAllKeysValue(this.sessionId, match, 200, timeoutMs);
    if (!reply.ok) {
      throw new Error('仓颉全量 SCAN 失败[' + reply.errorCode + '] ' + reply.errorMessage);
    }
    return reply.keys;
  }

  onState(listener: StateListener): void {
    this.listener = listener;
    if (this.state !== CONN_IDLE) {
      listener(this.state, this.detail);
    }
  }

  getState(): string {
    return this.state;
  }

  getDetail(): string {
    return this.detail;
  }

  reconnectNow(): void {
    const options: ConnectionOptions | null = this.options;
    if (options === null || this.closing) {
      return;
    }
    this.emit(CONN_RECONNECTING, '正在重新连接…');
    this.connectWith(options).catch((err: Error): void => {
      this.emit(CONN_FAILED, err.message);
    });
  }

  async close(): Promise<void> {
    this.closing = true;
    if (this.sessionId.length > 0) {
      cjSessionCloseValue(this.sessionId);
      this.sessionId = '';
    }
    this.emit(CONN_CLOSED, '已断开');
  }

  private onEngineState(state: string, code: string, message: string): void {
    if (this.closing && state === 'idle') {
      return;
    }
    if (state === 'connecting') {
      this.emit(CONN_CONNECTING, message.length > 0 ? message : '连接中…');
      return;
    }
    if (state === 'connected') {
      this.emit(CONN_CONNECTED, message.length > 0 ? message : '已连接');
      return;
    }
    if (state === 'failed') {
      const detail: string = code.length > 0 ? '[' + code + '] ' + message : message;
      this.emit(CONN_FAILED, detail);
    }
  }

  private emit(state: string, detail: string): void {
    this.state = state;
    this.detail = detail;
    const listener: StateListener | null = this.listener;
    if (listener !== null) {
      listener(state, detail);
    }
  }
}
