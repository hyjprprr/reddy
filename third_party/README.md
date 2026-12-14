# 第三方仓颉依赖

本目录随仓库提供，保证离线可构建。`entry/cjpm.toml` 通过 `path` 与
`bin-dependencies.path-option` 引用这里的内容。

## stdx

- 版本：`1.2.0.1`（官方 `cangjie-stdx-ohos-{x64,aarch64}` 预编译件）
- 位置：`stdx/ohos-x86_64/stdx`、`stdx/ohos-arm64/stdx`
- 只保留应用实际使用的模块：`stdx.net.tls`、`stdx.crypto.*`、`stdx.encoding.*`、
  `stdx.log`、`stdx.logger` 及其 FFI 静态库；其余模块已裁剪。
- 更新方式：`powershell -File tools/fetch-stdx.ps1` 会重新下载完整发行版；
  下载后按需保留上述模块，避免仓库体积膨胀。

## redis-sdk

- 版本：`3.0.0`，来源 `https://gitcode.com/Cangjie-TPC/redis-sdk.git`
- 本地适配：
  - `src/client/redis_client_config.cj`：`RedisClientConfig` 增加 `tlsEnabled` /
    `tlsClientConfig`，并在 `configTcpEndpointOptions` 中透传给 hyperion
  - `src/client/import.cj`：引入 `stdx.net.tls.TlsClientConfig`
  - `cjpm.toml`：增加 OHOS 目标、stdx `path-option`、sysroot 编译参数
- 许可证：Apache-2.0（含运行时例外）

## hyperion

- 版本：`3.0.0`，对应 `Branch_cj1.0.0_LTS`
- 本地适配：
  - `src/transport/import.cj`：`TlsException` 改从 `stdx.net.tls.common` 导入，
    适配 stdx `1.2.0.1`
  - 移除 `src/buffer/bytebuffer_test*.cj` 与 `std::unittest` 导入，避免把
    测试库打进 HAP
  - `cjpm.toml`：增加 OHOS 目标、stdx `path-option`、sysroot 编译参数，
    并使用 `--allow-multiple-definition` 处理 stdx FFI 中重复的 OpenSSL 加载器符号
- 许可证：Apache-2.0（含运行时例外）

## OpenSSL

`entry/libs/{arm64-v8a,x86_64}` 下的 `libcrypto_openssl.z.so`、`libcrypto.so`
来自 `ohos-rs/ohos-openssl` 预编译件，供 stdx TLS 动态加载。
`libssl.so` 已确认不是运行时依赖，未打包。
