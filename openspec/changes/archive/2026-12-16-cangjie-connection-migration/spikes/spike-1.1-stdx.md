# Spike 1.1: stdx 按需二进制包装载验证

日期: 2026-12-13 | 结论: **可行**

## 安装通道（已实测）

- stdx 官方仓库: https://gitcode.com/Cangjie/cangjie_stdx
- 版本映射（来自 CangjieSkills `setup_harmonyos_stdx.py` 的兼容策略）: **cjc 1.2.x → stdx 1.2.0-beta.02.1**（另有 1.1.0→1.1.0.1、1.1.3→1.1.3.1）
- 下载: `https://gitcode.com/Cangjie/cangjie_stdx/releases/download/v1.2.0-beta.02.1/cangjie-stdx-{ohos-aarch64|ohos-x64}-1.2.0-beta.02.1.zip`（各约 62MB，HTTP 可达）
- 安装布局（复刻官方工具）: `~/.cangjie/stdx/cangjie-stdx-<abi>-<version>/`（内含 dynamic/、static/、static-static-link-extern/）
- 本机已安装两 ABI: `C:\Users\Mi\.cangjie\stdx\cangjie-stdx-ohos-{aarch64,x64}-1.2.0-beta.02.1`
- 缓存: `~/.cangjie/stdx/.cache/*.zip`
- 本机无 Python，未用官方脚本，手动按其布局解压（脚本布局已逆向确认: 安装根 = zip 内 `*_cjnative` 目录）

## cjpm 解析验证（已实测通过）

最小工程 `import stdx.net.tls.*`，cjpm.toml 配置:

```toml
[target.aarch64-linux-ohos.bin-dependencies]
path-option = ["C:/Users/Mi/.cangjie/stdx/cangjie-stdx-ohos-aarch64-1.2.0-beta.02.1/dynamic/stdx"]
```

`cjpm build --target=aarch64-linux-ohos` 结果: **编译全绿**（仅 unused import warning），链接器成功解析完整依赖链 `-lstdx.net.tls -lstdx.net.tls.common -lstdx.crypto.x509 -lstdx.crypto.keys -lstdx.encoding.hex -lstdx.crypto.crypto -lstdx.crypto.digest -lstdx.encoding.base64`。
链接失败（缺 OHOS musl CRT: Scrt1.o/crti.o/-lm/-lc）为 Windows 宿主交叉链接预期限制，真实工程由 hvigor 在设备工具链完成最终链接，不阻塞。

## stdx.net.tls API 面（源码来自 cangjie_stdx 仓库，与 1.2.0-beta.02.1 发布版对应）

**核心类型**（`stdx.net.tls` / `stdx.net.tls.common`）:

- `TlsSocket.client(socket: std.net.StreamingSocket, session!: ?TlsClientSession, clientConfig!: TlsClientConfig): TlsSocket`
- `TlsSocket <: TlsConnection <: std.net.StreamingSocket` —— **TLS socket 本身就是流式 socket**，read/write/close/readTimeout 全继承，可无缝替换明文 TCP 通道（D3 判定的关键事实）
- `TlsClientConfig`:
  - `serverName: ?String` — SNI + RFC 6125 主机名校验（IP 字面量不发 SNI 但用于校验）
  - `verifyMode: CertificateVerifyMode` — `Default`(系统信任库) / `TrustAll` / `CustomCA(Array<Certificate>)` / `CustomVerify((Array<Certificate>) -> Bool)`
  - `clientCertificate: ?(Array<X509Certificate>, PrivateKey)` — **mTLS 客户端证书支持 ✅**
  - `supportedVersions: Array<TlsVersion>` — V1_2 | V1_3 | TLCP（国密）| ...
  - `supportedAlpnProtocols: Array<String>`、`supportedCipherSuites: Map<TlsVersion, Array<String>>`、`securityLevel: Int32`(0-5)、`signatureAlgorithms`
- `handshake(timeout!: ?Duration): TlsHandshakeResult` — version/cipherSuite/peerCertificate/session/alpnProtocol/serverName
- 会话恢复: `TlsClientSession` / `negotiatedSession` / `TlsSocket.client(session!:...)`

**运行时依赖**（llvm-objdump 实测）: `libcangjie-dynamicLoader-opensslFFI.so` 在运行时 **dlopen 系统库** `libssl_openssl.z.so` + `libcrypto_openssl.z.so`（HarmonyOS 设备 /system/lib64 自带）→ **设备端无需打包 OpenSSL**，与"openssl 环境配置仅适用于开发机"的认知一致。

## 对 spec 的映射

cangjie-tls-transport spec 全部 5 项需求的 API 支撑确认:
- TLS 建立: TlsSocket.client + handshake ✅
- 证书校验与错误原因: CertificateVerifyMode 四模式 + TlsException ✅
- SNI: serverName ✅
- 客户端证书: clientCertificate ✅（API 在，端到端验证留任务 5.3）
- 协议版本: TlsVersion V1_2/V1_3/TLCP ✅

## 工程配置要点（供任务 2.x 使用）

1. cjpm.toml 需为两个 OHOS target 各配 `bin-dependencies.path-option` 指向对应 ABI 的 `dynamic/stdx`
2. HAP 打包: `binPkgDependLibsMapper` 已声明 `stdx.net.tls → stdx.net.tlsFFI`，hvigor `copyDemandBinLibs` 会把 stdx FFI so 收进 HAP（collectSDKLibs 机制）
3. stdx 版本升级需重跑安装并 `cjpm clean`
4. CI 需缓存 `~/.cangjie/stdx/.cache` 或镜像 release zip（archive 命名 `cangjie-stdx-<abi>-<version>.zip`）
