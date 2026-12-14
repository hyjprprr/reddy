import { cjRedisPingValue, cjRedisTlsPingValue } from '../../cj/CangjieBridge';

/**
 * 仓颉数据通道的连通性探针。
 *
 * 与 ArkTS 侧的 `RedisConnection` 完全独立：这里每次调用都会新建一条
 * 仓颉 `redis-sdk` 连接，完成握手与 PING 后立即关闭，因此可以安全地
 * 用在诊断页，不会影响当前会话的库号、订阅与认证状态。
 */
export class CangjieProbeResult {
  readonly ok: boolean;
  readonly detail: string;

  constructor(ok: boolean, detail: string) {
    this.ok = ok;
    this.detail = detail;
  }
}

function parseReply(raw: string): CangjieProbeResult {
  if (raw.startsWith('ping=')) {
    return new CangjieProbeResult(true, raw);
  }
  return new CangjieProbeResult(false, raw.length > 0 ? raw : 'empty reply');
}

/** 明文连接：`AUTH` 与 `PING` 由仓颉 `redis-sdk` 完成。 */
export function cangjiePing(host: string, port: number, password: string): CangjieProbeResult {
  if (host.length === 0 || port <= 0) {
    return new CangjieProbeResult(false, 'invalid host or port');
  }
  try {
    return parseReply(cjRedisPingValue(host, port, password));
  } catch (err) {
    return new CangjieProbeResult(false, (err as Error).message);
  }
}

/** TLS 连接：使用调用方提供的 CA PEM 校验服务端证书。 */
export function cangjieTlsPing(host: string, port: number, verifyName: string, caPem: string,
  password: string): CangjieProbeResult {
  if (host.length === 0 || port <= 0 || caPem.length === 0) {
    return new CangjieProbeResult(false, 'invalid host, port or CA');
  }
  try {
    return parseReply(cjRedisTlsPingValue(host, port, verifyName, caPem, password));
  } catch (err) {
    return new CangjieProbeResult(false, (err as Error).message);
  }
}
