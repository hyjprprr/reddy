package ohos_app_cangjie_entry.host

import std.collection.ArrayList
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
    config.verifyMode = CertificateVerifyMode.CustomCA(caList.toArray())
    config.serverName = Some(plan.serverName)
    return config
}
