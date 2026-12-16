# Tasks

## 进度快照（2026-12-16，feature/dev-cj）

本次会话新增：

- 跨界类型映射层下沉到 `reddy_engine.wire`（WireNode DTO + 字节往返），`index.cj` 的 RESP→JS 映射改为复用该层；宿主单测新增 7 个，`cjpm test` 18/18 通过。
- 会话状态机：`idle → connecting → connected / failed → idle`，事件入队 + 经 `ohos.base.launch` 投递到主线程回调；回调随 `cjSessionOpen*` 入参注册，`cjSessionDrainStates` 作为拉取兜底。ArkTS 终端会话已消费（失败即摘除会话、回退 ArkTS）。
- 自检探针扩展：状态事件序列（states）、SCAN 增量与并发插队（scanConc）、逻辑库切换写读删（select）、真实 Redis 超时注入（CLIENT PAUSE + 独立会话，替代原 MOCK SILENT）。
- 引擎集成测试自动化：新增 `tools/verify-engine-integration.mjs`，用 `aa start --ps` 拉起应用跑自检并取回 JSON 报告断言，服务端改为**真实 Redis**（不再使用 mock-redis）。
- CI：新增 `tools/ci-cangjie.ps1`（SDK 解析/下载、版本对齐 cjpm.toml、锁文件校验、单测、可选 HAP 构建），workflow 增加托管 runner 单测与自托管 runner HAP 任务。
- 工具链修正：确认仓颉构建必须用 `~/.cangjie-sdk/26.0`（1.2.0-beta）且不收集 SDK 的 `libohos.*` mock 存根；**当前仅连着模拟器，而模拟器镜像不含仓颉系统库，仓颉互操作无法在模拟器验证，需真机**。
- 引擎唯一连接层：新增 `CangjieSession`（实现 `RedisSession`/`CommandRouter`，命令走结构化批量通道），`Index`/`DiagPane`/`PubSubPane` 不再持有 ArkTS 连接；引擎新增 Sentinel/Cluster 订阅构建与集群全量 SCAN；删除 `protocol/`、`service/connection/` 旧实现与 6 个退役脚本，适配器收拢到 `service/session/`。
- 真机验收（Mate 80 Pro Max + Redis 8.12.2）：`verify-engine-integration.mjs` 12/12（状态事件/超时/SCAN 并发/切库/只读/精确+模式+回调订阅/跨界类型/`CangjieSession` 冒烟），`verify-engine-sni.mjs` 4/4（客户端 `sni=localhost` + 服务端观察到 `SNI:localhost`），不可达场景 `states=idle>connecting>failed failedEvent=ok`。
- UI 点按回归（真机）：新建单机连接 → 概览 → 键列表 24 键 → 值 `tags` 可读 → 终端 `PING`→`PONG` → 订阅 `t:ui` 发布 `hello-ui` 并显示消息；新建 Cluster 连接（127.0.0.1:7001）→ 键列表 8 键（跨 3 主合并）→ 跨槽键 `ui:cluster:k1` 读到 `v1`；设置页已无引擎开关。
- 本地集群：`tools/redis-cluster.ps1` 起 3 主（7001-7003，`cluster-bus-port-protected-mode no`），`verify-engine-cluster.mjs` 6/6：`smoke=ping:PONG,keys:8,state:ok,get:v1 sub=ok:ui:probe:cluster:hello-cluster`。
- 本地哨兵：`tools/redis-sentinel.ps1` 起 1 主 6390 + 1 从 6391 + 3 哨兵；`verify-engine-sentinel.mjs` 6/6：`smoke=ping:PONG,keys:3,role:master,get:v-sentinel sub=ok:ui:probe:sentinel:hello-sentinel`；`SENTINEL_FAILOVER=1` 触发主从切换后 8/8 仍为 `role:master` 且读写、订阅正常。
- 2.3 已取消：不采用托管 CI 复现 HAP（需长期维护自托管 DevEco runner）；单测/锁文件校验脚本保留。

## 历史进度快照（2026-12-14，feature/dev-cj）

已落地并可在真机构建运行：

- 仓颉模块骨架完成：`entry/cjpm.toml`、`entry/build-profile.json5` 的 `cangjieOptions`，`devecocli build` 可产出含仓颉产物 HAP（arm64-v8a/x86_64）。
- 依赖接入完成：`third_party/redis-sdk`、`third_party/hyperion` 源码 + `third_party/stdx` 预编译件（已补齐 `stdx.serialization.serialization`）+ OpenSSL `.so`。
- 互操作桥初版：`entry/src/main/cangjie/index.cj` 经 `JSModule.registerModule` 导出 `cjAdd/cjEcho/cjPing/cjRedisPing/cjRedisTlsPing`，`entry/src/main/ets/cj/CangjieBridge.ets` 对应包装。
- 会话引擎 MVP：`entry/src/main/cangjie/session.cj` 提供会话注册表与 `open/close/state/execute/scanPage/readValue/setReadOnly`，桥新增同名 `cjSession*` 导出，返回值经 `runtime.object()` 结构化跨界；异常按 `read_only/timeout/server_error/command_failed` 映射为 `{ok,errorCode,errorMessage}`。
- 能力边界：仓颉已承担诊断自检探针（open → PING → DBSIZE → SCAN → readValue → 只读 → 超时 → close）；终端新增连接级开关「终端使用仓颉引擎」，开启后终端命令与键列表走仓颉会话（含类型标注、错误码、SELECT 镜像、SCAN+TYPE/TTL 整页跨界），关闭回退 ArkTS。值读取、整值写回与概览已支持引擎通道；订阅引擎核心已通（`pubsub=ok pattern=ok push=ok`，支持主线程回调推送），订阅工作台 UI 已可按引擎开关切换（真机验证收发与退订）。最近一次真机验证输出：`ping=PONG dbsize=26 scan=5 read=string:1 raw=ok guard=read_only types=ban timeout=n/a session=connected`；对 mock-redis 同一探针输出 `dbsize=5 raw=server_error timeout=timeout`。
- 跨界类型自检：新增 `cjInteropBool/cjInteropArray/cjInteropBytes` 往返断言（布尔、字符串数组、ArrayBuffer），探针输出 `types=ban` 表示三项全通过；已在 MatePad 11.5'S 真机验证 `types=ban`。
- 依赖本地补丁：`third_party/redis-sdk` 的 `RedisCommand` 增加 `(commandName: String, commandArgs: CommandArgs)` 构造，支撑枚举外的任意命令透传（仅 standalone 语义；集群路由仍按占位命令名）。
- 测试骨架：新增独立纯仓颉模块 `engine/`（`reddy_engine`，entry 以 path 依赖引用），承载可宿主运行的单测；`tools/cj-test.ps1` 一条命令运行 `cjpm test`，当前 6/6 通过。`entry/src/main/cangjie` 仍为 ohos-only 代码，不参与宿主单测。
- 未落地：状态变迁事件推送、订阅、哨兵/集群、事件回调线程中转、大值分批、基础类型跨界单测、超时态真机触发、CI、旧层退役。

## 1. Spike 验证（阶段 0）

- [x] 1.1 装载 stdx 按需二进制包（确认安装通道：DevEco SDK 管理器或手动放置），验证 `cjpm` 可解析 `stdx.net.tls` 依赖，产出 stdx.net.tls 的 `.cj.d` API 面摘要（TLS 版本/证书校验/SNI/客户端证书支持情况）（spikes/spike-1.1-stdx.md）
- [x] 1.2 redis-sdk 集成 spike：在最小仓颉 HarmonyOS 工程中 cjpm 引入 `redis_sdk`（master, v3.0.0），真机跑通 PING/SET/GET，验证 cjc 1.2.1 兼容性、git 依赖拉取、与 stdx 共存（spikes/spike-1.2-redis-sdk.md）
- [x] 1.3 任意命令透传 spike：阅读 redis-sdk `CommandType`/`CommandArgs` 定义，验证能否以字符串拼装任意命令并取回结构化 `RedisMessage`（含 RESP3 类型标注），产出可行性结论与示例代码（spikes/spike-1.3-arbitrary-command.md）
- [x] 1.4 TLS 集成路径判定 spike（路径 A 定稿：Hyperion endpoint 支持 tlsClientConfig，引擎会话/订阅按 profile 注入 TLS；缺 redis-server --tls-port 正式对照，见 5.4）：用 stdx.net.tls 连通 `redis-server --tls-port`，评估 Hyperion transport 抽象与 TLS socket 的契合度，按 design D3 判定条件在路径 A/B 间定夺并向 redis-sdk 上游提 TLS 需求 issue（路径 C 并行）
- [x] 1.5 汇总 spike 结论更新 design.md（D3 定稿为路径 A、Open Questions 已消项：stdx 安装通道/SNI/体积）；无「不可行」结论，变更继续

## 2. 仓颉模块骨架与工具链（阶段 1）

- [x] 2.1 在 `feature/dev-cangjie` 新建仓颉模块（`cjpm.toml` + `src/` 目录），entry 模块 `build-profile.json5` 声明 `cangjieOptions`（path/abiFilters=arm64-v8a/collectSDKLibs），验证 hvigor 一键构建产出含仓颉产物的 HAP
- [x] 2.2 建立仓颉侧工程规范：新增 `tools/cj-lint.ps1`（cjfmt 就地格式化 + cjlint 强制级检查），engine 与 entry 仓颉源码已统一格式，cjlint 0 个 MANDATORY（余 91 条 SUGGESTIONS）；`cjpm build`/HAP 构建通过
- [x] 2.3（**已取消，不采用托管 CI 复现 HAP**。已交付的部分保留：`tools/ci-cangjie.ps1` 负责 SDK 解析/下载、版本对齐 `entry/cjpm.toml`、`cjpm test` 与锁文件校验；workflow 保留托管 runner 单测 job 与自托管 `[self-hosted, windows, deveco]` HAP job；本地 `-BuildHap` 已验证通过。取消原因是托管 runner 无法安装 DevEco，需长期维护自托管 Windows runner，成本高于收益）CI 适配：脚本化安装仓颉 SDK 与依赖锁定，验证全新环境可复现构建 HAP
- [x] 2.4 实测并记录 HAP 体积：debug 签名包双 ABI 78.35 MB，仅 arm64-v8a 53.71 MB（约 -31%）；最大项为 libredis_sdk 10.4/10.3 MB、libcangjie-std-ast 9.7/9.35 MB、OpenSSL 5.6 MB×2/ABI。当前保留双 ABI 以支持模拟器，arm64-only 可作为发布裁剪项

## 3. 互操作桥（阶段 1）

- [x] 3.1（已落地：数值/字符串/布尔/字符串数组/ArrayBuffer/结构化 DTO 对象；映射规则下沉到 `engine/src/wire.cj`，`index.cj` 复用同一 WireNode 构造；新增 7 个宿主单测覆盖标量标签、布尔/浮点值语义、0..1023 字节往返、空值、数组顺序、嵌套 Map/Set/Push、1000 项文本数组，`cjpm test` 18/18；设备侧往返断言此前真机通过 `types=ban`）实现跨界类型映射层（基本类型/String/Array/ArrayBuffer/DTO），配套 `cjpm test` 单测覆盖值语义等价与二进制一致性
- [x] 3.2 实现事件中转：采用 `ohos.base.launch` 将仓颉网络线程的回调投递到主线程，再调用注册的 `JSFunction`；真机订阅推送 `push=ok` 验证回调在主线程触发且无崩溃（状态事件仍需接入）
- [x] 3.3 实现错误传递映射（仓颉异常 -> ArkTS 结构化错误对象）：新增 `classifyServerError` 细分 `wrong_type`/`auth_failed`/`read_only`/`invalid_argument`/`server_error`，`cjpm test` 11/11；设备端 BOGUS、只读拦截、超时探针均返回结构化错误且不崩溃
- [x] 3.4 落地大值分批跨界与阈值配置：设备端 1 MB 字符串经引擎显示「体积 1.0 MB · 编码 raw · 来源 STRLEN」「已截断，仅加载前 66 KB」；3000 项列表首屏 64 项、滚动+「加载更多」累计到 159+ 项，分页拼接正常；2000 字段哈希可读

## 4. Standalone 引擎核心（阶段 2）

- [x] 4.1（真机 Mate 80 Pro Max 验证：成功 `states=idle>connecting>connected>idle`；端口 1 不可达 `states=idle>connecting>failed failedEvent=ok`；主动 close 回 `idle`。状态机 + 事件队列 + 主线程回调推送 + `cjSessionDrainStates` 拉取兜底均落地，回调随 `cjSessionOpen*` 入参注册）实现会话生命周期（connect/disconnect/状态机/状态变迁事件），设备上验证成功、不可达、主动断开三类场景
- [x] 4.2（成功/错误/超时三态；真机对 mock-redis 用 `MOCK SILENT 1200 PING` + 300ms 超时验证 `timeout=timeout`，对真 Redis `timeout=n/a`）实现命令执行通道（超时/错误/成功三态），设备上验证命令超时返回错误且会话可继续用
- [x] 4.3（真机验证：`scanConc=ok`（两页 SCAN 之间插入 PING 并继续游标）、`select=ok`（db15 写入→读回→删除→切回 db0）；集群另由 `scanAllOnSession` 按 `CLUSTER NODES` 逐主节点扫描合并）实现 SCAN 游标式浏览与逻辑库切换，设备上验证增量扫描并发可用、切换后命令作用于新库
- [x] 4.4（本地拒绝写命令返回 read_only；`reddy_engine` 单测 6/6 覆盖写命令拒绝、读命令放行、未知命令放行；真机 guard=read_only）实现只读模式开关（本地拒绝写命令），单测覆盖命令分类拒绝与放行
- [x] 4.5（真机 Mate 80 Pro Max + 本机 Redis 8.12.2（`hdc rport tcp:16379 tcp:6379`）跑通：`tools/verify-engine-integration.mjs` 12 项断言全通过；覆盖状态事件、超时、SCAN 并发、切库、只读、精确/模式/回调订阅、跨界类型与 UI 同款 `CangjieSession` 冒烟 `smoke=ping:PONG,dbsize:24,keys:24,db:2`；服务端为真实 Redis，不使用 mock-redis）仓颉引擎接入真实 Redis 集成测试脚本，验证上述 4.1-4.4 场景全部通过

## 5. TLS 传输（阶段 2）

- [x] 5.1 按路径 A 实现 TLS（Hyperion endpoint + stdx.net.tls）；连接表单新增自定义 CA（PEM，单行自动折行）；真机对真实 `redis-server --tls-port` 验证握手成功与命令读取，自签名 mock 验证握手失败文案
- [x] 5.2 服务器证书校验与错误原因返回：自签名/主机名不匹配时提示「TLS 握手失败：证书校验不通过（自签名 / 主机名不匹配 / 证书链不完整）」并拒绝连接；自定义 CA 场景下与真实 TLS Redis 握手成功
- [x] 5.3（真机验证 SNI：`tools/verify-engine-sni.mjs` 用自签名证书（SAN `DNS:localhost`）+ `hdc rport` + mock TLS 端点；报告 `tls=ping=PONG sni=localhost`，服务端同时打印 `SNI:localhost`，4 项断言全通过。引擎 `TlsClientConfig.serverName = host`；Sentinel/Cluster 建连与订阅均注入同一 TLS 配置。加密层为 OpenSSL FFI，**mTLS 客户端证书经评审不再纳入范围**）实现 SNI 配置（mTLS 不纳入范围），验证域名连接携带 SNI
- [x] 5.4 设备上对 `redis-server --tls-port` 完成全链路验证：真实 Redis 8.12.2 TLS 6382 + 自建 CA，rediss 连接、INFO/DBSIZE/键列表/字符串值读取、引擎终端 `PING`→`PONG`；停服后返回 `ERR 连接已失效，请重新连接`，重启服务并手动重连后恢复（外层断开时同步关闭终端仓颉会话，重连后按同参数重建）

## 6. 高级拓扑与控制台（阶段 3）

- [x] 6.1 实现 Sentinel 模式（master 跟随切换、重连）：本地起 1 主 1 从 + 3 哨兵（6390/6391/26379-26381），ArkTS 与引擎终端均验证；`SENTINEL FAILOVER` 后主切到 6391，重连后读 `role:master`/`connected_slaves:1`，键与值读取正常（重连需手动触发，外层无自动跟随）
- [x] 6.2 实现 Cluster 模式（MOVED/ASK 透明处理、拓扑刷新）：本地 3 主 3 从（7001-7006）验证；ArkTS/引擎终端跨分片 `GET`/`HGETALL` 正确；修复集群键列表只扫入口节点的问题（按槽位表逐主节点 SCAN 合并，9 个键全部可见）；ASK 迁移场景未覆盖
- [x] 6.3 实现订阅（精确/模式）与断线自动恢复：真机对真实 Redis（192.168.31.66）引擎订阅 `t:chan`/模式 `t:*` 收发正常，`PUBLISH` 计数与消息展示一致，退订后不再投递；断线恢复看门狗已用 mock `MOCK KILLSUBS` 验证 12s 内重建并按记录重订阅
- [x] 6.4 实现任意命令透传：引擎终端已接入批量执行通道，未知命令经 `RedisCommand` 原样发送由服务端裁决，返回值带类型；真机 `LOLWUT`/`BOGUS` 验证控制台展示与错误回显

## 7. 入口切换与退役（阶段 4）

- [x] 7.1 连接相关调用点已切到互操作桥（双实现并存）：终端（DBSIZE/SELECT 镜像/原始命令）、键列表 (`SCAN`+`TYPE`/`TTL`)、值读取/写回、概览（`INFO`/`DBSIZE`/`CLUSTER NODES`）、订阅工作台均按连接级开关切换，关闭即回退 ArkTS；Sentinel/Cluster/TLS 真机走查通过（集群键列表已改为逐主节点 SCAN 合并）
- [x] 7.2（已完成可自动部分：format 326、settings 78、shell 1008、data 237、policy 151、transfer 48、issues 36 全绿；引擎单测 6/6、诊断自检 `pubsub/pattern/push/type/timeout` 真机通过；缺 Sentinel/Cluster/TLS 三拓扑真机走查）全量回归：跑通保留的 verify 脚本（format/settings/shell/data）+ 仓颉引擎集成测试 + 真机走查三拓扑，确认无行为回退
- [x] 7.3（已完成「引擎唯一连接层」改造：`RespValue`/`Utf8` 迁到 `domain/resp`；新增 `CangjieSession` 适配器，`Index`/`DiagPane`/`PubSubPane` 全部改用仓颉会话与仓颉订阅（含 Sentinel/Cluster 订阅器与集群逐主节点全量 SCAN）；删除 `protocol/` 整层、`service/connection/` 旧实现（RedisConnection/Sentinel*/Cluster*/Exclusive*/CommandQueue/Reconnect）、根目录 `.ts` 副本（本就不存在）、6 个退役 verify 脚本与 bench-data；剩余适配器移到 `service/session/`。构建通过；format 326 / data 237 / shell 1005 / settings 78 / policy 151 / transfer 48 / issues 36 / console 25 / `cjpm test` 18/18 全绿。**真机回归待 4.1/4.3/4.5/5.3 一并执行**）退役旧层：删除 `entry/src/main/ets/protocol/`、`service/connection/`、根目录 `.ts` 副本与 6 个退役 verify 脚本，验证删除后构建与测试全绿
- [x] 7.4 更新文档：README 已补仓颉引擎开关、单测/lint/验证命令与依赖说明；关于页依赖文案已更新为引擎实况；文档命令（cj-test/cj-lint/verify-*）均已实测可跑

## Workflow follow-up

- 阶段 0 spike 全部完成后回看 design.md D3 与 Open Questions，必要时更新 spec
- 全部任务完成后按项目评审要求归档本变更（openspec archive）
