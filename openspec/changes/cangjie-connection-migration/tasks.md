# Tasks

## 进度快照（2026-12-14，feature/dev-cj）

已落地并可在真机构建运行：

- 仓颉模块骨架完成：`entry/cjpm.toml`、`entry/build-profile.json5` 的 `cangjieOptions`，`devecocli build` 可产出含仓颉产物 HAP（arm64-v8a/x86_64）。
- 依赖接入完成：`third_party/redis-sdk`、`third_party/hyperion` 源码 + `third_party/stdx` 预编译件（已补齐 `stdx.serialization.serialization`）+ OpenSSL `.so`。
- 互操作桥初版：`entry/src/main/cangjie/index.cj` 经 `JSModule.registerModule` 导出 `cjAdd/cjEcho/cjPing/cjRedisPing/cjRedisTlsPing`，`entry/src/main/ets/cj/CangjieBridge.ets` 对应包装。
- 会话引擎 MVP：`entry/src/main/cangjie/session.cj` 提供会话注册表与 `open/close/state/execute/scanPage/readValue/setReadOnly`，桥新增同名 `cjSession*` 导出，返回值经 `runtime.object()` 结构化跨界；异常按 `read_only/timeout/server_error/command_failed` 映射为 `{ok,errorCode,errorMessage}`。
- 能力边界：仓颉已承担诊断自检的会话级探针（open → PING → DBSIZE → SCAN → readValue → 只读拦截 → close），主数据路径仍为 ArkTS。最近一次真机验证输出：`ping=PONG dbsize=26 scan=5 read=string:1 raw=ok guard=read_only types=ban session=connected`。
- 跨界类型自检：新增 `cjInteropBool/cjInteropArray/cjInteropBytes` 往返断言（布尔、字符串数组、ArrayBuffer），探针输出 `types=ban` 表示三项全通过；已在 MatePad 11.5'S 真机验证 `types=ban`。
- 依赖本地补丁：`third_party/redis-sdk` 的 `RedisCommand` 增加 `(commandName: String, commandArgs: CommandArgs)` 构造，支撑枚举外的任意命令透传（仅 standalone 语义；集群路由仍按占位命令名）。
- 测试骨架：新增独立纯仓颉模块 `engine/`（`reddy_engine`，entry 以 path 依赖引用），承载可宿主运行的单测；`tools/cj-test.ps1` 一条命令运行 `cjpm test`，当前 6/6 通过。`entry/src/main/cangjie` 仍为 ohos-only 代码，不参与宿主单测。
- 未落地：状态变迁事件推送、订阅、哨兵/集群、事件回调线程中转、大值分批、基础类型跨界单测、超时态真机触发、CI、旧层退役。

## 1. Spike 验证（阶段 0）

- [x] 1.1 装载 stdx 按需二进制包（确认安装通道：DevEco SDK 管理器或手动放置），验证 `cjpm` 可解析 `stdx.net.tls` 依赖，产出 stdx.net.tls 的 `.cj.d` API 面摘要（TLS 版本/证书校验/SNI/客户端证书支持情况）（spikes/spike-1.1-stdx.md）
- [x] 1.2 redis-sdk 集成 spike：在最小仓颉 HarmonyOS 工程中 cjpm 引入 `redis_sdk`（master, v3.0.0），真机跑通 PING/SET/GET，验证 cjc 1.2.1 兼容性、git 依赖拉取、与 stdx 共存（spikes/spike-1.2-redis-sdk.md）
- [x] 1.3 任意命令透传 spike：阅读 redis-sdk `CommandType`/`CommandArgs` 定义，验证能否以字符串拼装任意命令并取回结构化 `RedisMessage`（含 RESP3 类型标注），产出可行性结论与示例代码（spikes/spike-1.3-arbitrary-command.md）
- [ ] 1.4 TLS 集成路径判定 spike（代码已按路径 A 落地：Hyperion endpoint 支持 tlsClientConfig，TLS 探针真机可用；缺 redis-server --tls-port 对照记录）：用 stdx.net.tls 连通 `redis-server --tls-port`，评估 Hyperion transport 抽象与 TLS socket 的契合度，按 design D3 判定条件在路径 A/B 间定夺并向 redis-sdk 上游提 TLS 需求 issue（路径 C 并行）
- [ ] 1.5 汇总 spike 结论更新 design.md（D3 定稿、Open Questions 消项）；任一结论触发「不可行且无 fallback」则终止变更并记录回滚说明

## 2. 仓颉模块骨架与工具链（阶段 1）

- [x] 2.1 在 `feature/dev-cangjie` 新建仓颉模块（`cjpm.toml` + `src/` 目录），entry 模块 `build-profile.json5` 声明 `cangjieOptions`（path/abiFilters=arm64-v8a/collectSDKLibs），验证 hvigor 一键构建产出含仓颉产物的 HAP
- [x] 2.2 建立仓颉侧工程规范：新增 `tools/cj-lint.ps1`（cjfmt 就地格式化 + cjlint 强制级检查），engine 与 entry 仓颉源码已统一格式，cjlint 0 个 MANDATORY（余 91 条 SUGGESTIONS）；`cjpm build`/HAP 构建通过
- [ ] 2.3 CI 适配：脚本化安装仓颉 SDK（cjc 1.2.1）与 stdx/redis-sdk git 依赖镜像，验证 CI 全新环境可复现构建 HAP
- [ ] 2.4 实测并记录 HAP 体积增量（仓颉 runtime + stdx FFI 库），按实测调优 abiFilters/collectSDKLibs，产出体积对比数据

## 3. 互操作桥（阶段 1）

- [ ] 3.1（MVP 已落地：数值/字符串/布尔/字符串数组/ArrayBuffer/结构化 DTO 对象；设备侧往返断言真机通过 `types=ban`；只读分类与游标换算有 6 个 `cjpm test` 用例；仍缺宿主可跑的基础类型跨界单测）实现跨界类型映射层（基本类型/String/Array/ArrayBuffer/DTO），配套 `cjpm test` 单测覆盖值语义等价与二进制一致性
- [ ] 3.2 实现事件中转：仓颉线程回调经 napi thread-safe function 中转至 ArkTS 主线程，设备集成测试验证订阅消息/状态事件在主线程触发且无崩溃
- [ ] 3.3（MVP 已落地：异常→`{ok,errorCode,errorMessage}`，缺单测）实现错误传递映射（仓颉异常 -> ArkTS 结构化错误对象），单测覆盖异常场景且应用不崩溃
- [ ] 3.4 落地大值分批跨界与阈值配置，设备上以 mock-redis 大值用例验证批次可拼出完整值

## 4. Standalone 引擎核心（阶段 2）

- [ ] 4.1（MVP 已落地：connect/disconnect/state + 真机验证，缺状态变迁事件）实现会话生命周期（connect/disconnect/状态机/状态变迁事件），设备上对 mock-redis 验证成功、不可达、主动断开三类场景
- [ ] 4.2（成功/错误/超时三态已实现，超时态未真机触发）实现命令执行通道（超时/错误/成功三态），设备上验证命令超时返回错误且会话可继续用
- [ ] 4.3（已落地：SCAN 游标/COUNT/MATCH + SELECT 切库；真机 scan=5，缺并发场景）实现 SCAN 游标式浏览与逻辑库切换，设备上验证增量扫描并发可用、切换后命令作用于新库
- [x] 4.4（本地拒绝写命令返回 read_only；`reddy_engine` 单测 6/6 覆盖写命令拒绝、读命令放行、未知命令放行；真机 guard=read_only）实现只读模式开关（本地拒绝写命令），单测覆盖命令分类拒绝与放行
- [ ] 4.5 仓颉引擎接入 mock-redis 集成测试脚本（复用 `tools/mock-redis.mjs`），验证上述 4.1-4.4 场景全部通过

## 5. TLS 传输（阶段 2）

- [ ] 5.1 按 spike 1.4 定稿路径实现 TLS transport（A: Hyperion TLS 扩展 / B: stdx.net.tls + redis-sdk codec 自组），单测覆盖握手成功/失败
- [ ] 5.2 实现服务器证书校验与错误原因返回，用自签/过期证书用例验证拒绝行为与错误文案
- [ ] 5.3 实现 SNI 与客户端证书配置（以 spike 1.1 确认的 API 面为准；缺客户端证书支持时将该场景标记为后续项并记录），验证域名连接携带 SNI
- [ ] 5.4 设备上对 `redis-server --tls-port` 完成全链路验证：TLS 建连 + 命令执行 + 断开重连

## 6. 高级拓扑与控制台（阶段 3）

- [ ] 6.1 实现 Sentinel 模式（master 跟随切换、重连），用 mock-redis/真实哨兵验证切换后自动跟随且外部无感
- [ ] 6.2 实现 Cluster 模式（MOVED/ASK 透明处理、拓扑刷新），验证重定向场景返回正确节点响应
- [ ] 6.3 实现订阅（精确/模式）与断线自动恢复，验证恢复后按既有订阅意图重新订阅并继续收消息
- [ ] 6.4（引擎侧已落地：fork redis-sdk 增加 `RedisCommand(commandName, args)` 原始命令构造，未知命令直接发送由服务端裁决，返回值带 `type`；真机 `LOLWUT` 验证 `raw=ok`。缺控制台 UI 接入）实现任意命令透传（含 RESP 类型标注、未知命令原样发送由服务端裁决），按 spike 1.3 结论落地，设备上验证控制台场景

## 7. 入口切换与退役（阶段 4）

- [ ] 7.1 将 `pages/Index.ets`、`shell/`、`data/` 中连接相关调用点切换到互操作桥（双实现并存态），设备走查连接/浏览/控制台/订阅主流程
- [ ] 7.2 全量回归：跑通保留的 verify 脚本（format/settings/shell/data）+ 仓颉引擎集成测试 + 真机走查三拓扑，确认无行为回退
- [ ] 7.3 退役旧层：删除 `entry/src/main/ets/protocol/`、`service/connection/`、根目录 `.ts` 副本与 6 个退役 verify 脚本，验证删除后构建与测试全绿
- [ ] 7.4 更新文档：README（技术栈/目录/依赖表/验证章节）与关于页依赖澄清（新增 redis-sdk、hyperion、stdx），验证文档所述命令可照跑

## Workflow follow-up

- 阶段 0 spike 全部完成后回看 design.md D3 与 Open Questions，必要时更新 spec
- 全部任务完成后按项目评审要求归档本变更（openspec archive）
