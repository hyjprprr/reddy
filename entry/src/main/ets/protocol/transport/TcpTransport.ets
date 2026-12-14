import socket from '@ohos.net.socket';
import { BusinessError } from '@ohos.base';

/**
 * 传输层：把 `@ohos.net.socket` 的字节流包成「可读、可写、可感知断开」的对象。
 *
 * 这一层只做三件事：连、发字节、把收到的 ArrayBuffer 转成 Uint8Array 交给上层。
 * 不做消息边界、不做重连、不认协议——那是 parser 与 connection 的职责。
 * 三件事分开的好处是：换 TLS 只换这一层，上位逻辑一行不改。
 */

export type BytesListener = (chunk: Uint8Array) => void;
export type VoidListener = () => void;
export type FailureListener = (message: string) => void;

/**
 * 传输层契约：明文与 TLS 两种实现必须完全可替换。
 *
 * 上层（连接、队列、握手）只依赖这组方法，换 TLS 时不需要知道
 * 底下是 TCPSocket 还是 TLSSocket。
 */
export interface Transport {
  onData(listener: BytesListener): void;

  onClose(listener: VoidListener): void;

  onFailure(listener: FailureListener): void;

  isOpen(): boolean;

  open(host: string, port: number, timeoutMs: number, caPem?: string): Promise<void>;

  send(bytes: Uint8Array): Promise<void>;

  close(): Promise<void>;
}

export class TcpTransport implements Transport {
  private tcp: socket.TCPSocket | null = null;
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

  /**
   * 建立连接。
   *
   * 先 `bind` 到任意本地端口再 `connect`：不 bind 直接连在部分版本上会失败，
   * 而且 bind 之后内核才会分配本地端口，便于在日志里区分多条连接。
   */
  async open(host: string, port: number, timeoutMs: number, caPem?: string): Promise<void> {
    if (this.tcp !== null) {
      await this.close();
    }
    const tcp: socket.TCPSocket = socket.constructTCPSocketInstance();
    this.tcp = tcp;

    tcp.on('message', (info: socket.SocketMessageInfo) => {
      const listener: BytesListener | null = this.bytesListener;
      if (listener !== null) {
        listener(new Uint8Array(info.message));
      }
    });
    tcp.on('close', () => {
      this.opened = false;
      const listener: VoidListener | null = this.closeListener;
      if (listener !== null) {
        listener();
      }
    });
    tcp.on('error', (err: BusinessError) => {
      this.opened = false;
      const listener: FailureListener | null = this.failureListener;
      if (listener !== null) {
        // 部分平台的错误对象没有 message：直接透传会得到字符串 "undefined"，
        // 状态栏上就会显示「undefined · 正在重连」这种没人看得懂的话
        const text: string = err !== undefined && err !== null && err.message !== undefined &&
          err.message.length > 0 ? err.message : '网络错误';
        listener(text);
      }
    });

    await tcp.bind({ address: '0.0.0.0', port: 0 });
    try {
      await tcp.connect({
        address: { address: host, port: port },
        timeout: timeoutMs
      });
    } catch (err) {
      // 连接失败时把回调解掉：否则这条「死连接」的 error/close 事件会在重连成功之后
      // 才迟到送达，把刚建立的好连接误判为断线，重连循环就会一直重启。
      this.tcp = null;
      this.opened = false;
      try {
        tcp.off('message');
        tcp.off('close');
        tcp.off('error');
        await tcp.close();
      } catch (cleanupErr) {
        // 关闭一条从未建立的连接失败，不影响对上层的错误报告
      }
      throw err as Error;
    }
    this.opened = true;
  }

  /** 发送一段字节。调用方负责保证整帧完整，本层不做切分。 */
  async send(bytes: Uint8Array): Promise<void> {
    const tcp: socket.TCPSocket | null = this.tcp;
    if (tcp === null || !this.opened) {
      throw new Error('连接未建立');
    }
    const buffer: ArrayBuffer = bytes.buffer as ArrayBuffer;
    await tcp.send({ data: buffer });
  }

  /**
   * 主动关闭。
   *
   * `off` 必须在 `close` 之前把回调摘掉：否则主动断开也会触发一次 close 事件，
   * 上层会把它当成「意外断线」并启动重连，形成自连自断的循环。
   */
  async close(): Promise<void> {
    const tcp: socket.TCPSocket | null = this.tcp;
    this.tcp = null;
    this.opened = false;
    if (tcp === null) {
      return;
    }
    try {
      tcp.off('message');
      tcp.off('close');
      tcp.off('error');
      await tcp.close();
    } catch (err) {
      // 关闭失败无需上报：连接对象此时已不可用，再抛错只会掩盖真正的失败原因
    }
  }
}
