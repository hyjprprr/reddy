# Design

## Context

当前 `entry` 为 ArkTS 单体（约 31.6k 行），RESP 协议栈（`protocol/`）、连接管理（`service/connection/`）为自研，TLS 走 `@ohos.net.socket` TLSSocket。本机已实测确认：仓颉鸿蒙 SDK 26.0.1.130（cjc 1.2.1、cjpm、hvigor `cangjie-build-support` 插件、ArkUI 全量绑定）；`ark_interop_helper` 基于 NAPI；HarmonyOS 仓颉 SDK 自带 std 无 TLS，但构建配置 `cangjie-build-config.json` 明确列出按需二进制包 `stdx`（含 `stdx.net.tls`，OpenSSL FFI）。社区 redis-sdk（Apache-2.0）覆盖 RESP2/3、Sentinel、Cluster、Pub/Sub、连接池与重连，但传输层为纯 TCP（Hyperion），不支持 TLS，且 jedis 风格 API 下任意命令透传能力未验证。

## Goals / Non-Goals

**Goals:**

- 仓颉模块接管 Redis 连接核心，基于 redis-sdk，淘汰自研并发/协议代码
- TLS 在仓颉侧落地（stdx.net.tls），不长期依赖 ArkTS 侧桥接
- 互操作边界一次设计到位：粗粒度会话 API + 事件单向推送 + 线程显式中转
- 三个先导 spike 将未知数压缩为可决策信息，再进入正式实施

**Non-Goals:**

- UI 层（16.9k 行 ArkUI）保持 ArkTS，本变更不重写为仓颉 ArkUI
- `format/`、`data/` 纯逻辑层不迁移（留待后续阶段）
- pasteboard / AssetStoreKit / MultimodalAwarenessKit 缺失绑定的补齐（维持 ArkTS 现状）
- 「终点是否全仓颉」的战略决策（本变更为第一阶段，不预设结论）

## Decisions

### D1: 采用混编（仓颉 HAR + ArkTS entry），不做全量重写

仓颉部分作为独立模块，模块 `build-profile.json5` 声明 `cangjieOptions`（path 指向模块内 `cjpm.toml`、abiFilters、collectSDKLibs），由 hvigor 统一构建进 HAP。
**理由**：UI 已稳定运行，重写无收益；连接核心是风险收益比最好的切面。hvigor 插件（`cangjie-build-support`）原生支持该结构。
**备选**：全仓颉重写（推迟至后续阶段另立变更）；纯 ArkTS 现状（放弃仓颉目标）。

### D2: 连接与协议采用 redis-sdk，不自研移植

用 redis-sdk（master, v3.0.0，cjpm git 依赖）承担 RESP 编解码、会话/集群/哨兵路由、连接池、重连。
**理由**：现有自研层约 4.8k 行，是并发正确性风险最集中处；redis-sdk 由宝兰德维护、单测完备，接口语义成熟（jedis 系）。
**代价**：`tools/` 中基于自研协议层的 6 个验证脚本与 mock-redis 故障注入体系退役（mock-redis.mjs 本身保留作集成测试服务端）；README/关于页「自研协议栈」表述与依赖声明更新。
**备选**：将现有 TS 协议层逐行翻译为仓颉（保留自研卖点，但工作量与风险双高，且仓颉侧 TLS/传输仍需自建，不采用）。

### D3: TLS 集成路径按 spike 结论在 A/B 中定夺，C 并行推进

- **路径 A**：fork Hyperion，新增 TLS transport（以 stdx.net.tls 的 TLS socket 实现 Hyperion transport 抽象）
- **路径 B**：弃 Hyperion 传输，用 stdx.net.tls 建 TLS 通道 + 复用 redis-sdk 的 codec（RedisCodec/RedisCommand 体系）自组传输
- **路径 C**：向 redis-sdk 上游提 TLS 支持需求（并行，不阻塞）

**判定条件**（spike 2 产出）：若 Hyperion transport 抽象可被外部注入且 stdx.net.tls 的流式接口与其契合 → A；若 Hyperion 传输与 IOFilter 链耦合过深 → B。A 优先（改动面小、上游同步成本低）。\n\n**结论（2026-12，路径 A）**：	hird_party/hyperion 的 endpoint 已支持 	lsEnabled/tlsClientConfig，redis-sdk 的 RedisClientConfig/RedisSubscriberConfig 可直接注入 TlsClientConfig；引擎的会话与订阅均按连接 profile 的 	ls/caPem 构造 TLS 配置，TLS 探针此前真机可用。缺 edis-server --tls-port 的正式对照用例（见 tasks 5.4）。

### D4: 互操作边界为「会话级粗粒度 API」

仓颉侧暴露的唯一边界是会话对象，接口清单：`connect(profile) / disconnect / scanPage(cursor, count) / readValue(key, type, batch) / executeConsole(cmd) -> 结构化结果行（含 RESP 类型标注）/ subscribe(listener) / setReadOnly(bool)`。
**规则**：
- 跨界只传基本类型/String/Array/ArrayBuffer/显式 DTO，禁止对象引用共享
- 单次调用返回完整数据块；SCAN 页、值批次、控制台结果行均为一次跨界
- 事件（状态变迁/订阅消息/重连进度）由仓颉侧单向推送：网络线程入队后经 ohos.base.launch 投递到主线程，再调用注册的 JSFunction（真机 push=ok 验证）；同时保留队列拉取接口作为降级通道
- 连接状态机唯一事实源在仓颉侧，ArkTS 侧仅持渲染镜像
- 大值按可配置阈值分批跨界，仓颉侧完成拼接与预探测

**理由**：NAPI 边界每次调用有 marshalling 开销，粗粒度是唯一能同时满足性能与可维护性的形态。
**备选**：细粒度逐键 API（高频跨界开销不可接受）；跨边界共享可观察对象（ArkUI 观察体系不认仓颉对象，不可行）。

### D5: 切换采用「双实现并存 → 入口切换 → 旧层退役」三步

新仓颉引擎作为并列实现接入，验收通过后把 `pages/Index.ets` 等入口的连接调用切到桥上，旧 ArkTS protocol/service 层保留一个发布周期后删除。
**理由**：任一步可回滚（切回旧实现即可），不产生不可逆中间态。

### D6: 测试分层

- 仓颉纯逻辑（DTO 映射、结果行组装）：`cjpm test`，Windows 宿主直接跑
- 引擎集成：复用 `tools/mock-redis.mjs` 作为服务端，真机/模拟器执行
- 边界契约：互操作桥的跨界调用与事件中转在设备上做集成测试
- ArkTS 侧现有 verify 脚本中与连接无关的（format/settings/shell/data 外壳部分）继续保留

## Risks / Trade-offs

- [stdx 无 OHOS 构建或按需包装不上] → spike 1 最先暴露；fallback：FFI 直封 OpenSSL 或 TLS 暂走 interop 桥回 ArkTS TLSSocket（接口按 D4 设计，fallback 不改边界契约）
- [redis-sdk 与 cjc 1.2.1 兼容问题] → spike 1 验证；fallback：锁分支/fork 修复
- [Hyperion TLS 集成工作量超预期] → spike 2 按 D3 判定条件走 A/B；C 路径 issue 并行
- [redis-sdk 无法透传任意命令] → spike 3 验证 CommandType 可拼装性；不通则 fallback 到 B 路径（codec 可独立承载任意命令）或维护 fork 增加 raw 接口
- [HAP 体积显著膨胀（仓颉 runtime + FFI 库）] → abiFilters 限定 arm64-v8a、collectSDKLibs 按需收集，tasks 中含体积实测项
- [NAPI 边界性能不达标（大值/高频路径）] → D4 粗粒度设计缓解；tasks 中含基准测量项，超标再优化序列化策略
- [stdx/redis-sdk git 依赖在 CI 受防火墙限制] → CI 内镜像 git 仓库，锁 commit

## Migration Plan

1. **阶段 0（spike）**：① redis-sdk 真机集成最小验证；② stdx 装包 + stdx.net.tls 能力验证 + Hyperion 契合度评估；③ 任意命令透传验证。任一 spike 结论为「不可行且无 fallback」则回滚整个变更
2. **阶段 1**：仓颉模块骨架 + 工具链/CI + 互操作桥 MVP（类型映射/事件中转）
3. **阶段 2**：Standalone 引擎（连接/SCAN/逻辑库/只读/TLS per D3 结论）
4. **阶段 3**：Sentinel/Cluster/订阅恢复/控制台透传
5. **阶段 4**：入口切换、旧层退役、文档与依赖声明更新

## Open Questions

- stdx 按需包的具体安装通道（DevEco SDK 管理器 vs 手动下载放置到 `.cangjie-sdk`）——spike 1 回答，不影响架构
- stdx.net.tls 是否支持客户端证书（mTLS）与 SNI 的完整 API 面——spike 2 读 `.cj.d` 声明确认；若缺客户端证书则该 spec 场景降级为后续项
- HAP 体积实测：debug 双 ABI 78.35 MB，arm64-only 53.71 MB；发布可按需裁剪 x86_64
