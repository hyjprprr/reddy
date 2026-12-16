# Proposal

## Why

项目计划在 `feature/dev-cangjie` 分支引入仓颉语言重写核心层。现有 ArkTS 自研的 RESP 协议栈与连接管理（约 4.8k 行）是全项目并发正确性风险最集中、维护成本最高的部分；经调研确认本机已具备仓颉鸿蒙 SDK 26.0.1.130（cjc 1.2.1、hvigor 仓颉构建插件、ArkUI 全量绑定），且社区 redis-sdk 覆盖 RESP2/3、Sentinel、Cluster、Pub/Sub、连接池与重连，官方 stdx.net.tls 补齐了仓颉侧 TLS 空白，落地条件已经成熟。

## What Changes

- 引入仓颉/ArkTS 混编架构：`entry` 保持 ArkTS 承载 UI，新增仓颉模块（模块 `build-profile.json5` 增加 `cangjieOptions`，指向模块内 `cjpm.toml`）承载 Redis 连接核心
- Redis 连接与协议层改用社区 [redis-sdk](https://gitcode.com/Cangjie-TPC/redis-sdk.git)（Apache-2.0），替换自研 RESP 编解码、会话/集群/哨兵路由、连接池与重连
- TLS 传输基于官方 stdx 按需二进制包 `stdx.net.tls`（OpenSSL FFI）实现，需解决其与 redis-sdk 底层 Hyperion TCP 框架的传输层集成（fork / 自组传输 / 上游支持，三条路径择一）
- 混编边界按"会话级粗粒度 API"设计：仓颉侧暴露 connect/scanPage/readValue/executeConsole/subscribe 等接口，通过 NAPI 互操作层与 ArkTS 通信，事件单向推送、线程显式中转
- 退役自研 `entry/src/main/ets/protocol/`（含 transport）与 `service/connection/` 层，以及根目录对应的 `.ts` 同步副本与 `tools/verify-resp.mjs`、`verify-connection.mjs`、`verify-cluster.mjs`、`verify-tls.mjs`、`verify-exclusive.mjs`、`verify-topology.mjs` 等基于自研协议层的验证脚本 **BREAKING**（内部架构级，不改用户可见功能）
- README 技术栈与第三方依赖表、关于页「第三方依赖」栏目更新：新增 redis-sdk、hyperion、stdx，移除「不依赖第三方 Redis 客户端库」表述
- 先行执行三个先导 spike 清除残余风险：① redis-sdk 真机集成验证（cjc 1.2.1 兼容性、git 依赖拉取、与 stdx 共存）；② stdx 装包与 `stdx.net.tls` 能力验证（TLS 版本、证书校验、SNI、HAP 打包 FFI 库）；③ redis-sdk 任意命令执行能力验证（控制台核心功能依赖）

## Capabilities

### New Capabilities

- `cangjie-redis-engine`: 仓颉侧 Redis 引擎——基于 redis-sdk 的连接会话管理（Standalone/Sentinel/Cluster）、命令执行、SCAN 游标浏览、逻辑库切换、订阅（含断线恢复）与任意命令透传，对外暴露会话级 API
- `cangjie-tls-transport`: TLS 传输能力——基于 stdx.net.tls 的加密连接建立、证书校验、SNI 与客户端证书支持，及其与引擎传输层的集成
- `interop-bridge`: ArkTS 与仓颉的互操作边界——NAPI 桥的类型映射规则、跨语言事件回调、线程中转与粗粒度会话接口契约
- `cangjie-toolchain`: 仓颉工具链与构建集成——Cangjie SDK/cjpm/hvigor 插件配置、stdx 按需包管理、混编模块构建与 CI 适配

### Modified Capabilities

（无——当前 `openspec/specs/` 为空，无既有能力的需求变更）

## Impact

- **代码**：`entry/src/main/ets/protocol/`、`service/connection/`、根目录 `protocol/`、`service/`、`domain/` 的 `.ts` 副本退役；新增仓颉模块源码（`src/` 仓颉目录 + `cjpm.toml`）；`shell/`、`pages/`、`data/` 中连接相关调用点改经互操作桥
- **依赖**：ohpm 依赖不变；新增 cjpm git 依赖 `redis_sdk`（master, version 3.0.0）、传递依赖 hyperion，以及按需二进制包 stdx
- **构建**：模块 `build-profile.json5` 新增 `cangjieOptions`（path/abiFilters/collectSDKLibs）；开发机与 CI 需安装仓颉鸿蒙 SDK（cjc 1.2.1）并保证与 DevEco 版本矩阵对齐；HAP 体积因仓颉 runtime 与 FFI 库增大
- **文档**：README（技术栈、目录结构、第三方依赖表、验证章节）、关于页依赖澄清
- **测试**：基于自研协议层的 6 个 Node 验证脚本退役；新增仓颉侧 `cjpm test`（纯 std 逻辑可在 Windows 宿主运行），`tools/mock-redis.mjs` 保留用于仓颉引擎的集成验证
- **风险决策点**：TLS 与 Hyperion 的集成路径（A: fork Hyperion / B: stdx.net.tls + 复用 redis-sdk codec 自组传输 / C: 等上游支持）在 spike 结论产出后于 design.md 定稿
