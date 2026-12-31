package ohos_app_cangjie_entry.host

import std.collection.ArrayList
import std.net.*
import stdx.net.tls.*
import stdx.net.tls.common.*
import stdx.crypto.x509.*
import stdx.crypto.common.*
import reddy_logic.host_core.*
import reddy_engine.*

/**
 * 由 verifyName + CA PEM 装配 TLS 客户端配置。
 * 放在宿主层，供 entry（ArkTS 桥）与 cjapp 共用，避免两处各写一份。
 */
public func buildTlsConfig(verifyName: String, ca: String): TlsClientConfig {
    let plan = planTls(verifyName, ca)
    var caList = ArrayList<Certificate>()
    if (plan.useCustomCa) {
        // 单行 PEM 由引擎按 64 列折行；多行原样使用。
        for (cert in X509Certificate.decodeFromPem(normalizePem(ca))) {
            caList.add(cert)
        }
    }
    var config = TlsClientConfig()
    if (plan.useCustomCa) {
        config.verifyMode = CertificateVerifyMode.CustomCA(caList.toArray())
    } else {
        config.verifyMode = CertificateVerifyMode.Default
    }
    config.serverName = Some(plan.serverName)
    return config
}

/**
 * 不填 CA 时先以 TrustAll 做一次临时 TLS 握手，抓取服务端证书链并编码为 PEM 返回。
 * 失败返回空串；仅用于自动下载/首次信任（TOFU）场景。
 */
public func fetchServerCertPem(host: String, port: UInt16, timeoutMs: Int64): String {
    var tcp: ?TcpSocket = None
    var tls: ?TlsSocket = None
    try {
        let sock = TcpSocket(host, port)
        if (timeoutMs > 0) {
            sock.readTimeout = Some(Duration.millisecond * timeoutMs)
            sock.writeTimeout = Some(Duration.millisecond * timeoutMs)
            sock.connect(timeout: Some(Duration.millisecond * timeoutMs))
        } else {
            sock.connect()
        }
        tcp = Some(sock)
        var config = TlsClientConfig()
        config.verifyMode = CertificateVerifyMode.TrustAll
        config.serverName = Some(host)
        let tlsConn = TlsSocket.client(sock, session: None, clientConfig: config)
        tls = Some(tlsConn)
        let result = if (timeoutMs > 0) {
            tlsConn.handshake(timeout: Some(Duration.millisecond * timeoutMs))
        } else {
            tlsConn.handshake(timeout: None)
        }
        let builder = StringBuilder()
        let peerCerts = result.peerCertificate
        for (cert in peerCerts) {
            match (cert) {
                case x509: X509Certificate =>
                    let pemObj = Pem([x509.encodeToPem()])
                    builder.append(pemObj.encode())
                case _ => ()
            }
        }
        let pem = builder.toString()
        try {
            tlsConn.close()
        } catch (err: Exception) {
            ()
        }
        tls = None
        try {
            sock.close()
        } catch (err: Exception) {
            ()
        }
        tcp = None
        return pem
    } catch (err: Exception) {
        match (tls) {
            case Some(conn) =>
                try {
                    conn.close()
                } catch (err: Exception) {
                    ()
                }
            case None => ()
        }
        match (tcp) {
            case Some(sock) =>
                try {
                    sock.close()
                } catch (err: Exception) {
                    ()
                }
            case None => ()
        }
        return ""
    }
}
