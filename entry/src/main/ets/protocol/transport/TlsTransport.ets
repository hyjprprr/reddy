import socket from '@ohos.net.socket';
import { BusinessError } from '@ohos.base';
import { BytesListener, FailureListener, Transport, VoidListener } from './TcpTransport';
import { tlsErrorText } from './TlsErrors';

/**
 * TLS 传输层。
 *
 * 与 `TcpTransport` 完全同构，差别只有三处：用 `TLSSocket` 而非 `TCPSocket`、
 * 连接参数多一个 `secureOptions`、失败时要把「证书问题」与「网络问题」分开说。
 *
 * 证书校验保持默认（走系统 CA store）。不提供「忽略证书」开关：
 * 一个默认能跳过校验的 Redis 客户端，等于把用户的生产凭据交给任何
 * 能劫持链路的中间人。自签证书场景应该自建 CA 并装进系统信任链。
 */
export class TlsTransport implements Transport {
  private tls: socket.TLSSocket | null = null;
  private opened: boolean = false;

  private bytesListener: BytesListener | null = null;
  private closeListener: VoidListener | null = null;
  private failureListener: FailureListener | null = null;

  onData(listener: BytesListener): void {
    this.bytesListener = listener;
  }

  onClose(listener: VoidListener): void {
    this.closeListener = listener;
  }

  onFailure(listener: FailureListener): void {
    this.failureListener = listener;
  }

  isOpen(): boolean {
    return this.opened;
  }

  async open(host: string, port: number, timeoutMs: number, caPem?: string): Promise<void> {
    if (this.tls !== null) {
      await this.close();
    }
    const tls: socket.TLSSocket = socket.constructTLSSocketInstance();
    this.tls = tls;

    tls.on('close', () => {
      this.opened = false;
      const listener: VoidListener | null = this.closeListener;
      if (listener !== null) {
        listener();
      }
    });
    tls.on('error', (err: BusinessError) => {
      this.opened = false;
      const listener: FailureListener | null = this.failureListener;
      if (listener !== null) {
        listener(tlsErrorText(err));
      }
    });

    try {
      await tls.bind({ address: '0.0.0.0', port: 0 });
      // TLSSocket 的 message 订阅必须在 bind 成功之后注册，否则收不到任何数据
      tls.on('message', (info: socket.SocketMessageInfo) => {
        const listener: BytesListener | null = this.bytesListener;
        if (listener !== null) {
          listener(new Uint8Array(info.message));
        }
      });
      await tls.connect({
        address: { address: host, port: port },
        timeout: timeoutMs,
        // 未提供自定义 CA 时使用系统默认策略：校验服务端证书链与主机名
        secureOptions: caPem !== undefined && caPem.length > 0 ? { ca: caPem } : {}
      });
    } catch (err) {
      // 与 TCP 一样：连接失败先摘回调再关闭，避免这条死连接的迟到事件
      // 把之后建立的好连接误判成断线
      this.tls = null;
      this.opened = false;
      try {
        tls.off('message');
        tls.off('close');
        tls.off('error');
        await tls.close();
      } catch (cleanupErr) {
        // 关闭一条从未建立的连接失败，不影响向上层报告真正的原因
      }
      throw new Error(tlsErrorText(err as BusinessError));
    }
    this.opened = true;
  }

  async send(bytes: Uint8Array): Promise<void> {
    const tls: socket.TLSSocket | null = this.tls;
    if (tls === null || !this.opened) {
      throw new Error('连接未建立');
    }
    await tls.send(bytes.buffer as ArrayBuffer);
  }

  async close(): Promise<void> {
    const tls: socket.TLSSocket | null = this.tls;
    this.tls = null;
    this.opened = false;
    if (tls === null) {
      return;
    }
    try {
      tls.off('message');
      tls.off('close');
      tls.off('error');
      await tls.close();
    } catch (err) {
      // 关闭失败无需上报：连接已不可用，再抛错只会掩盖真正的失败原因
    }
  }
}
