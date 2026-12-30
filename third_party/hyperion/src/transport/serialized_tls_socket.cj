package hyperion.transport

/**
 * Serializes access to a TLS socket so that read/write/flush/close never
 * overlap. TLS connections in this client are driven by inline synchronous
 * request/response reads (no socket read timeouts); stdx TlsSocket has been
 * observed to throw "TLS failed to read data" when read timeouts or concurrent
 * reads/writes are used.
 */
class SerializedTlsSocket <: StreamingSocket {
    private let inner: StreamingSocket

    private let rawSocket: TcpSocket

    private let ioMutex = Mutex()

    private let closed = AtomicBool(false)

    private var configuredReadTimeout: ?Duration = None

    private var configuredWriteTimeout: ?Duration = None

    init(inner: StreamingSocket, rawSocket: TcpSocket) {
        this.inner = inner
        this.rawSocket = rawSocket
    }

    public prop localAddress: SocketAddress {
        get() {
            return inner.localAddress
        }
    }

    public prop remoteAddress: SocketAddress {
        get() {
            return inner.remoteAddress
        }
    }

    public mut prop readTimeout: ?Duration {
        get() {
            return configuredReadTimeout
        }
        set(v) {
            this.configuredReadTimeout = v
        }
    }

    public mut prop writeTimeout: ?Duration {
        get() {
            return configuredWriteTimeout
        }
        set(v) {
            this.configuredWriteTimeout = v
        }
    }

    public func read(buffer: Array<Byte>): Int64 {
        synchronized(ioMutex) {
            if (closed.load()) {
                throw SocketException("TLS socket is closed")
            }
            return inner.read(buffer)
        }
    }

    public func write(buffer: Array<Byte>): Unit {
        synchronized(ioMutex) {
            if (closed.load()) {
                throw SocketException("TLS socket is closed")
            }
            inner.write(buffer)
        }
    }

    public func flush(): Unit {
        synchronized(ioMutex) {
            if (closed.load()) {
                throw SocketException("TLS socket is closed")
            }
            inner.flush()
        }
    }

    public func isClosed(): Bool {
        return closed.load() || inner.isClosed()
    }

    public func close(): Unit {
        if (closed.compareAndSwap(false, true)) {
            try {
                rawSocket.close()
            } catch (ex: Exception) {
                ()
            }
            try {
                synchronized(ioMutex) {
                    inner.close()
                }
            } catch (ex: Exception) {
                ()
            }
        }
    }

    public func toString(): String {
        return inner.toString()
    }
}
