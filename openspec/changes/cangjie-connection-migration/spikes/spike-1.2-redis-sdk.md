# Spike 1.2: redis-sdk 在 OHOS 目标上的可编译性 + 真机运行验证

- 状态: **完成（含真机 PING/SET/GET 全绿）**
- 日期: 2026-12-13
- 独立编译验证工程: `C:\Users\Mi\AppData\Local\Huawei\DevEcoStudio26.0\deveco-code\v1\tmp\redis-spike\`
- 混编真机 spike 工程: `C:\Users\Mi\AppData\Local\Huawei\DevEcoStudio26.0\deveco-code\v1\tmp\redis-hybrid-spike\`（基于 CangjieSkills `cangjie-arkts-hybrid-app` 模板）

## 验证目标

1. cjpm 能否解析 redis-sdk 的 git/path 依赖（hyperion、stdx）
2. redis-sdk + hyperion 能否在 cjc 1.2.1 下针对 `aarch64-linux-ohos` 完整编译
3. redis-sdk 对外 API 面确认（builder、get/set/ping 返回类型）

## 结论

**可行**。`cjpm build --target=aarch64-linux-ohos` 产出 `redis_spike.cjo`，依赖链
（redis-sdk → hyperion → stdx → std）全绿。仅最终可执行文件链接失败，原因是 Windows
宿主缺 OHOS musl CRT（Scrt1.o/crti.o/crtn.o/-lm/-lc），与 spike 1.1 结论一致，
属预期限制：真实工程由 hvigor 在 HAP 构建中完成链接。

## 发现的问题与所需补丁（fork 必要性确认）

redis-sdk（master v3.0.0）与 hyperion（Branch_cj1.0.0_LTS）均针对 cjc 1.0.x 编写，
在 cjc 1.2.1 + stdx 1.2.0-beta.02.1 下需以下本地补丁（已验证全部有效）：

1. **redis-sdk `cjpm.toml`**：hyperion 依赖同时含 `git` + `version` 字段，
   cjpm 1.2.1 报错 "only one of 'git' or 'path' or 'version' fields can exist"。
   补丁：删除 `version` 字段。
2. **redis-sdk / hyperion `cjpm.toml`**：无 OHOS target 的 stdx `bin-dependencies`。
   补丁：为两个包各加 `[target.aarch64-linux-ohos]` 与 `[target.x86_64-linux-ohos]`
   的 `path-option`，指向已安装的 stdx OHOS 目录
   （`~\.cangjie\stdx\cangjie-stdx-ohos-{aarch64,x64}-1.2.0-beta.02.1\`）。
3. **hyperion `src/transport/import.cj:49`**：`import stdx.net.tls.TlsException`。
   stdx 1.2.0 中 `TlsException` 已迁移至 `stdx.net.tls.common` 包。
   补丁：改为 `import stdx.net.tls.common.TlsException`。
   （仅 `client_socket_connection_factory.cj:129` 一处 catch 使用，改动面极小。）

以上 3 处补丁即 fork 的全部编译期改动。其余为 unused-variable 类 warning，非阻塞。

## redis-sdk API 面确认

- 构建: `RedisClientBuilder.builder().host(h).port(p).respVersion(3).
  readTimeout(d).writeTimeout(d).build()`
- `ping(): String`、`set(key, value): String`、`set(key, value, params): ?String`、
  `get(key): ?String` —— **同步方法直接返回值/Option，非 Result**（与早前记录不同，
  修正：不需要 getOrThrow 解包 Result；Option 用 `getOrThrow()`/`??`）。
- 命令构造器: `ParameterizedRedisCommand<T>`（`RedisCommandBuilder`，约 2500+ 行，
  覆盖 string/hash/set/zset/server 等命令族），供 spike 1.3 验证任意命令拼装。

## Hyperion TLS 能力（对 D3 的决定性证据）

hyperion Branch_cj1.0.0_LTS 原生支持 TLS：

- `src/transport/import.cj:48-50`：import `TlsClientConfig` / `TlsException` / `TlsSocket`
- `ClientTcpEndpoint` 含 `tlsEnabled: Bool` 与 `tlsClientConfig: ?TlsClientConfig` 属性
- redis-sdk 未透出：4 处 `ClientTcpEndpoint(config, threadPool)` 构造点均未设置 TLS
  属性（`redis_client_builder.cj:127`、`sentinel_manager.cj:257`、
  `sentinel_redis_client_builder.cj:265`、`cluster_info_cache.cj:293`）

→ **D3 路径 A 成立且改动面小**：fork redis-sdk 在 4 处构造点设置 TLS 属性，
并在 Builder 透传 `TlsClientConfig`。

## 真机运行验证（完成）

混编 spike（`redis-hybrid-spike`）：ArkTS 页面 import `libohos_app_cangjie_entry.so`
导出的 `runRedisTest(host, port)`（JSModule interop），内部用 RedisClientBuilder
执行 PING/SET/GET 并拼接结果字符串回显 UI。设备：HUAWEI Mate 80 Pro Max 真机
（arm64-v8a HAP，59.3MB）。

验证环境：主机 `tools/mock-redis.mjs` 监听 6379（RESP2），
`hdc rport tcp:6379 tcp:6379` 反向转发，App 连 `127.0.0.1:6379`。

**结果（UI 实测回显）：`PING=PONG | SET=OK | GET=spike_value_from_cangjie`**

完整链路验证：Cangjie runtime 启动 → ArkTS↔Cangjie JSModule interop →
redis-sdk → hyperion → stdx（含 `libstdx.net.tls.so` 正常加载）→ RESP2 →
反向转发 → mock-redis 往返。

### 踩坑记录：libcangjie-dynamicLoader-opensslFFI.so 缺包崩溃

现象：App 启动正常，点击 RUN 后进程死亡（无 JS/native crash 日志，仅
`OnFault: Unsupported faultlog abily`）。实时 hilog 定位到两层错误：

1. `CJ-RUNTIME: load cj library failed: libcangjie-dynamicLoader-opensslFFI.so
   (needed by libstdx.net.tls.so)` —— 该 .so 未入 HAP，导致整条
   entry→redis_sdk→hyperion→stdx.net.tls .so 链加载失败；
2. 由此仓颉模块未注册，ArkTS 侧
   `import { runRedisTest } from 'libohos_app_cangjie_entry.so'` 抛
   `SyntaxError: does not provide an export name 'runRedisTest'` → RuntimeError 退出。

根因：hvigor 仓颉插件按 `cangjie-build-config.json` 的
`binPkgDependLibsMapper`（`stdx.net.tls → [stdx.net.tlsFFI]`）+
`demandBinPackages`（`["stdx","tpc"]`，正则 `^stdx(\..*)*$`）收集 bin 库。
`cangjie-dynamicLoader-opensslFFI` 带连字符且不以 `stdx.` 开头，
**插件配置无法表达该库名**（改 mapper 也会被 demandBinPackages 正则拒绝）。

修复（已验证）：将 stdx 包内
`dynamic/stdx/libcangjie-dynamicLoader-opensslFFI.so`（aarch64 + x64 两份）
放入 `entry/libs/{arm64-v8a,x86_64}/`，走标准 hvigor libs 打包通道。
重建后 HAP 两 ABI 均含该库，真机运行全绿。

→ **生产模块同样需要此步骤**：fork/模块落地时把该 .so 纳入
`entry/libs/<abi>`（或构建脚本自动拷贝），并在文档中注明 stdx 版本对应关系。

## 遗留

- [x] 真机运行验证（PING/SET/GET）：完成，见上节。
- [ ] spike 1.3（ParameterizedRedisCommand 任意命令）：可在同一混编工程扩展
  `runRedisTest` 验证。
- [ ] spike 1.4（stdx.net.tls 真握手，连 `redis-server --tls-port`）：本 spike
  仅验证 `libstdx.net.tls.so` 可加载（opensslFFI 就位后无 load 报错），
  真 TLS 握手未验证。
- [ ] fork 落地时：`libcangjie-dynamicLoader-opensslFFI.so` 打包方案固化
  （entry/libs + 版本对齐 stdx 1.2.0-beta.02.1）。
