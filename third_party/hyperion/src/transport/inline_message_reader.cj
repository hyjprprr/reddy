package hyperion.transport

/**
 * Reads and decodes one inbound message synchronously on the caller thread for
 * inline TLS connections. Bytes are read with blocking socket reads (no socket
 * read timeouts) and leftover bytes from multi-message reads stay buffered for
 * the next call.
 */
class InlineMessageReader {
    private let session: IoSession
    private let allocator: ByteBufferAllocator
    private let maxMessageSizeInBytes: Int64
    private var readBuffer: ByteBuffer
    private let status = MessageCompletedStatus()

    init(session: IoSession, maxMessageSizeInBytes: Int64) {
        this.session = session
        this.allocator = session.getBufferAllocator()
        this.maxMessageSizeInBytes = maxMessageSizeInBytes
        this.readBuffer = allocator.allocate()
    }

    func readOne(connection: Connection): Unit {
        try {
            while (true) {
                if (readBuffer.position() > 0) {
                    session.messageCompleted(readBuffer, status)
                    if (status.completed) {
                        if (let Some(messageSize) <- status.messageSize) {
                            let messageBuffer = sliceMessageBuffer(messageSize, readBuffer)
                            status.completed = false
                            status.messageSize = None
                            try {
                                dispatch(connection, messageBuffer)
                            } finally {
                                messageBuffer.release()
                            }
                            return
                        }
                        status.completed = false
                        dispatch(connection, readBuffer)
                        return
                    }
                }

                if (!readBuffer.hasRemaining()) {
                    readBuffer = expandBuffer(readBuffer)
                }

                connection.read(readBuffer)
            }
        } catch (ex: Exception) {
            try {
                session.onConnectionReadException(ex)
            } catch (_: Exception) {
                ()
            }
            throw ex
        }
    }

    private func dispatch(connection: Connection, messageBuffer: ByteBuffer): Unit {
        if (let Some(completionHandler) <- connection.getReadCompletionHandler()) {
            let readCompletion = completionHandler.readCompletion()
            session.onMessageRead(messageBuffer, readCompletion)
        } else {
            session.onMessageRead(messageBuffer)
        }
    }

    private func sliceMessageBuffer(messageSize: Int64, byteBuffer: ByteBuffer): ByteBuffer {
        let slice = byteBuffer.slice(index: 0, length: messageSize)
        byteBuffer.skip(messageSize)
        return slice
    }

    private func expandBuffer(byteBuffer: ByteBuffer): ByteBuffer {
        if (byteBuffer.limit() > maxMessageSizeInBytes) {
            throw TransportException(
                "Too large message size: ${byteBuffer.limit()}, exceeding maxMessageSizeInBytes: ${maxMessageSizeInBytes}"
            )
        }

        var expandSize = byteBuffer.limit() << 1
        if (expandSize > maxMessageSizeInBytes) {
            expandSize = maxMessageSizeInBytes
        }

        if (byteBuffer.expandSupport) {
            byteBuffer.expandAndLimit(expandSize)
            return byteBuffer
        } else {
            let expanded = allocator.allocate(expandSize)
            expanded.put(byteBuffer.flip().toArray())
            byteBuffer.release()
            return expanded
        }
    }
}
