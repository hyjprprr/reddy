## Context

见 `proposal.md` 的 Why。当前约束：

- 仓颉模块已承载全部连接/协议/订阅能力，桥为**同步 NAPI 导出**（`Index.d.ts` 手写维护），`CangjieExecutor.execute` 实际是「async 函数里同步调 NAPI」，网络 I/O 期间 ArkTS 线程被占用。
- `engine/` 是唯一可宿主运行的存在（`reddy_engine`，静态库，`cjpm test` 在 Windows 跑）；`entry/src/main/cangjie` 只允许 `ohos.*`。
- `entry/src/main/ets` 中仍有三类会被迁移波及的过渡类型，删除时机如下（W1 已核对消费方）：

  | 过渡类型 | 现存消费方 | 删除波次 |
  |---|---|---|
  | `domain/resp`（RespValue/Utf8/ReplyText） | `CangjieSession`、`CangjieExecutor`、`Index`（22 处）、`DiagPane`、`PubSubPane` | W6（4.8/5.7 迁完控制台与页面编排后） |
  | `domain/policy/CommandPolicy` | `Index`（确认弹窗）、`Router`（出口拦截）、`SettingsPane`（高危清单）、`CangjieSession`（只读拦截） | W6（W3 路由迁入、W4 控制台迁入后） |
  | `CangjieExecutor.nodeToResp` | 仅 `CangjieExecutor` 内部（`execute/executeBatch`） | W6（控制台改行模型后整体删除） |

  仓颉侧对应实现已于 W1 落在 `engine/src/resp.cj` 与 `engine/src/command_policy.cj`，两侧目前保持一致，W6 以仓颉为唯一真相源。
- ArkTS 逻辑层已被 .verify-\* 脚本「复制成 .ts 在 Node 跑」的方式覆盖（format 326 / data 237 / shell 1008 / settings 78 / policy 151 / transfer 48 / issues 36 条断言）。
- 本机仓颉 SDK 提供 `ohos.data.preferences`、`ohos.net.http`、`ohos.window`、`ohos.hilog`、`ohos.file.fs`、`ohos.resource`，**没有** `asset`（AssetStoreKit）；`CredentialStore` 因此不在迁移范围。
- 既有约定：不保留双实现开关（上轮迁移已明确「无 ArkTS 回退路径」）。

## Goals / Non-Goals

**Goals:**

- 非 UI 逻辑单一实现、单一语言：`format`/`data`/`shell`/`domain` 与除凭据外的 `storage` 全部在仓颉。
- 跨界以整屏模型为单位，跨界次数与行数无关；重计算不占用 ArkTS 主线程。
- 关键纯逻辑在无设备环境可断言验证（`cjpm test`），删除复制源码型验证脚本（`tools/verify-*.mjs`）及其生成目录。
- 消除现有三处重复（写命令表、RESP 树映射、错误码细分）。

**Non-Goals:**

- 不改 UI 视觉、交互与用户可见功能；`pages/`、`view/` 仅做调用形状适配。
- 不迁移 `EntryAbility`/`EntryBackupAbility`（平台生命周期）与 `CredentialStore`（系统安全能力 + open 前置解析）。
- 不迁移 `format/FontScale`：它是渲染期字号缩放辅助（被 20+ 个 view 引用），保留在 ArkTS。
- 不引入第三方新依赖；不为格式化/解压新增 FFI 库。
- 不在本变更内重构 `Index.ets` 的组件拆分。

## Decisions

### D1：`engine` 承担纯逻辑，`entry/src/main/cangjie` 只做宿主适配

新增 `engine/src/{format,data,shell,ports}`；宿主能力（preferences / hilog / http / fs / window）以接口形式定义在 `engine/src/ports`，实现在 `entry/src/main/cangjie/adapters`。

- 理由：保持「纯逻辑可宿主单测」这条既有红线，断言无需设备。
- 备选：全部放 `entry/src/main/cangjie`（构建简单，但失去宿主测试，且 `cjpm test` 覆盖不到）。
- 代价：新增一层接口跳转；端口方法粒度按「一次业务动作」而不是按 API 原语设计。

### D2：跨界单位为整屏渲染计划

`format` 出口一次返回 `FormatState`（候选、当前格式、层、行、提示、错误、截断信息）；`data` 出口一次返回 `ValuePage` / `KeyMetaPage`；`shell` 出口一次返回整棵树或整页消息。

- 理由：这些能力天然行导向，一次调用即可拼出一屏；避免「取一页键 → 每键 TYPE/TTL → 每键再跨界」的放大。
- 备选：仅搬纯函数、由 ArkTS 拼行（跨界次数与行数成正比，1 万行就是 1 万次）。
- 约束：行结构以扁平 DTO 表达（`kind` 标签 + 字符串/数值字段 + 可选子节点数组），不跨界对象引用，也不跨界 `Map`。

### D3：异步边界＝仓颉工作线程 + 主线程回调

新增请求通道：`cjXxxBegin(requestId, payload)` 立即返回；仓颉在工作线程完成计算，经 `ohos.base.launch` 投递到主线程调用 ArkTS 注册的 `onResult(requestId, seq, dto)`。

- 理由：与现有订阅推送同一机制，已有真机验证；不改变「事件只在主线程处理」的既有契约。
- 备选 1：保持同步 NAPI（大值格式化、解压会直接卡主线程，且现有网络调用已是隐患）。
- 备选 2：ArkTS `taskpool` 调 `.so`（模块是否可在线程内加载/调用未验证，作为 W0 spike 的对照项保留）。
- 约束：`requestId` 用于匹配、`seq/epoch` 用于过期隔离；每个请求恰好回调一次（含被取代时的一次「过期」回调），避免 UI 悬挂。

### D4：值/键读取在引擎内闭环

`KeyMetaReader` 的两轮批量计划、`ValueReader` 的按类型取数下沉为引擎内部编排，出口只保留「键 + 分页参数 → 整页模型」。

- 理由：少一次跨界、少一轮「ArkTS 组命令 → 仓颉执行 → ArkTS 解析」；集群重定向与只读约束在引擎内统一生效。
- 备选：保留 ArkTS 批量计划（跨界面不变，但数据量越大越亏）。
- 代价：`ReadOnly` 的拒绝点必须留在命令出口（沿用既有策略），不能只在 UI 拦截。

### D5：DTO 编码沿用 `wire.cj` 的扁平约定

- 数值一律以原文字符串承载（保留 big number / double 精度），由两侧各自转换。
- 二进制用字节数组；仅在格式化确实需要时跨界，且受截断上限约束。
- 每个域一个 DTO 族，集中声明在 `Index.d.ts`；导出函数按域命名（`cjFormat*` / `cjValue*` / `cjKey*` / `cjShell*` / `cjStore*` / `cjSettings*` / `cjTheme*` / `cjLog*`），取代当前扁平 `cjSession*` 一锅端。
- 理由：`Index.d.ts` 是手写产物，集中声明才能防止漂移；命名分域让 UI 侧导入可读。
- 过渡期例外：`RespValue` 不作为 `cjResp*` 新增导出面。它只在「消费方尚未迁完」期间留在 ArkTS，随 W6 收口删除；新增能力一律走整页 DTO。

### D6：不设双实现开关，按波次一次性切换

每波提交后应用可独立构建、运行、验收；某波出问题按该波 commit 回退，不回退已完成波次。

- 理由：上轮迁移已刻意移除引擎开关，双路径会让「哪条路径在跑」不可判定。
- 代价：波次内的验收必须充分（真机 UI 点按回归 + 引擎集成脚本）。

### D7：测试真相源迁到仓颉

`.verify-*` 中的算法型断言（探测、严格 JSON、DEFLATE、解码链、阈值、键树、命令切分、设置解析、脱敏）改写为 `cjpm test`；设备侧只保留 UI 冒烟与引擎集成脚本（真实 Redis / mock）。

- 理由：复制 `.ets` 到 `.ts` 在 Node 执行属于「第二实现」，与单一真相源冲突。
- 约束：算法替换（如用标准库解压）必须先用现有断言做黄金对照，行为不一致时以现有断言为准。

### D8：凭据与生命周期留在 ArkTS

`CredentialStore` 与 `EntryAbility` 不迁；连接配置只保存凭据引用标识，`open` 仍以明文密码为入参。

- 理由：仓颉 SDK 无 `asset`；把密码读取塞进仓颉只会引入 HUKS 自研加解密与存量数据迁移，收益为零。

### D9：宿主上下文由 ArkTS 注入（已由 W0 验证）

`preferences` 在仓颉侧需要 `UIAbilityContext`，`ThemeStore` 需要窗口句柄，`LogCenter` 需要 `filesDir`。仓颉没有直接获取 `UIAbilityContext` 的入口（`AbilityDelegatorRegistry.getAbilityDelegator().getAppContext()` 只返回 `Context`），但 SDK 提供 `createUIAbilityContextFromJSValue(context: JSContext, input: JSValue): UIAbilityContext`。因此采用「ArkTS 在启动时把 `this.context` 传入桥，仓颉转换后保存」的方案。

W0 真机结论（Mate 80 Pro Max，`entry/src/main/cangjie/host.cj`）：

```
W0 host init:  host=injected
W0 host probe: prefs=ok:ok window=ok:1320x2848
```

即注入的 context 同时满足 `Preferences.getPreferences(ctx, name)` 与 `window.getLastWindow(ctx)`（后者形参为 `BaseContext`）。W5 的 `storage`/`theme`/`logging` 因此不需要回退到 ArkTS，`filesDir` 可直接从 `UIAbilityContext` 读取。

- 理由：注入一次、长期可用；同一对象覆盖三类用途，避免逐项申请能力。
- 约束：注入发生在 `EntryAbility.onCreate`，早于首帧；桥必须在未注入时返回结构化错误而不是崩溃（当前实现返回 `host=not_initialized`）。

### D10：按 ABI 分包，而不是双 ABI 合一

现状 `entry/build-profile.json5` 的 `cangjieOptions.abiFilters` 固定为 `["arm64-v8a","x86_64"]`，一份 HAP 内含两套仓颉产物与原生库（历史实测：双 ABI 78.35 MB，仅 arm64 53.71 MB，约 -31%）。改为按架构分别产出单架构 HAP。

- 机制候选（W0 spike 定稿，按可行性排序）：
  1. **构建参数注入**：保持单 product，构建时用参数覆盖 `cangjieOptions.abiFilters` 为单一架构，产物按架构改名归档。
  2. **双 product**：根 `build-profile.json5` 增加 `default-arm64` 与 `default-x86_64` 两个 product，各自携带 `buildOption` 覆盖，通过 `-p product=` 选择。
  3. **脚本封装**：`tools/build-abi.ps1` 顺序构建两次并移动/改名产物，作为 1 或 2 的统一入口。
- 理由：双 ABI 包体积换来的只是「一个包装所有设备」，而 HarmonyOS 商用设备均为 arm64；x86_64 仅服务于开发期构建校验。
- 备选：维持双 ABI 合一（构建简单，但每次分发多背约 25 MB 无用 runtime 与 OpenSSL）。
- 约束：
  - 产物命名 MUST 带架构标识（如 `reddy-<version>-arm64-v8a.hap`）；两份产物 MUST 能同时存在。
  - 未指定架构时默认 arm64-v8a，并打印提示，避免「以为在打双包」。
  - **x86_64 产物当前无法运行仓颉互操作**：README 已记录模拟器镜像不含仓颉系统库，故 x86_64 产物定位为「构建完整性 + ArkTS 侧验证」，不进入分发。
  - 发布分发只用 arm64-v8a 产物；`local.properties` 签名配置两者复用同一份。

W0 实测结论（`devecocli build` + 解包 `libs/` 核对）：

| 配置 | HAP 体积 | `libs/` 内容 |
|---|---|---|
| 现状（双 ABI） | 78.53 MB | arm64 + x86_64 各 8 个 .so |
| `abiFilters=["arm64-v8a"]` | 53.69 MB | arm64 仓颉库 + **仍残留 x86_64 的 OpenSSL** |
| `abiFilters=["arm64-v8a"]` + `nativeLib.filter.excludes=["**/x86_64/*.so"]` | **41.16 MB** | 仅 arm64 |
| `abiFilters=["x86_64"]` + `excludes=["**/arm64-v8a/*.so"]` | **41.38 MB** | 仅 x86_64 |

关键发现：

1. `cangjieOptions.abiFilters` 只控制仓颉产物；`entry/libs/{abi}/` 下的预编译 OpenSSL（`libcrypto*`、`libssl_openssl*`，约 12 MB/架构）由 `nativeLib` 独立收集，必须用 `nativeLib.filter.excludes` 按架构排除，否则「单架构包」仍夹带另一架构的 OpenSSL。
2. `devecocli build` 不提供 `-p` 透传，无法在命令行直接覆盖 `abiFilters`；因此落地时必须走脚本（临时改写 profile 后构建并还原，或维护两份 profile 片段），即上面的机制候选 3。
3. 单架构相对双架构体积下降约 47.5%（78.53 → 41.16 MB），高于此前按仓颉库估算的 31%，因为 OpenSSL 双份也一并去掉。

### D11：控制台执行出口返回行模型

控制台执行（原始命令、`SELECT`、`INFO`/`DBSIZE`/`CLUSTER NODES` 等页面级命令）统一由引擎执行并返回可直接渲染的行模型（行文本、片段类型标注、错误行、耗时），ArkTS 不再解析 RESP 树。

- 理由：`Index.ets` 当前有 22 处 `RespValue` 消费与多段命令编排（`pages/Index.ets:1414/1984/2012/2386/2748/2818/2859/2919/3123/3567/3603/3615`），把「执行 + 解析 + 组装行」拆在两种语言里正是本次要消除的重复。
- 备选：保留 `RespValue` 薄 DTO 并继续在 ArkTS 解析（跨界面改动最小，但 RESP 类型知识会永久留在 ArkTS）。
- 约束：只读拦截仍保留两道（UI 侧提示 + 引擎出口拒绝），行模型需区分「命令错误」与「连接错误」，且未知命令仍原样透传。

## Risks / Trade-offs

- [主线程回调风暴 / 重入] → `seq` 过期隔离 + 同视图请求合并；格式化出口只在状态变化时回调，不做进度高频推送。
- [1 MB 值与 10 万键场景的跨界拷贝] → 只传截断后内容与真实规模；键树只传展开层，不传全量叶子。
- [异步化改动面覆盖 `Index.ets` 与多个 `view/*`] → 先由桥提供「同步读缓存」给只读展示路径，写路径与新数据一律走异步，减少一次性改动量。
- [测试重写工作量（约 1800 条断言）] → 按波次迁移断言，优先算法型；UI 行为型断言交给真机 UI 回归。
- [HAP 体积与启动时延上升] → 每波实测体积与冷启动，超阈值时把 `format` 拆成按需加载的独立导出面。
- [格式化算法替换导致行为漂移] → 黄金样本对照，不一致时保留原实现。
- [仓颉侧无法取得 Context] → D9 回退链，W0 出结论后调整 W5 范围。
- [过渡类型删除过早导致编译中断] → `domain/resp`、`domain/policy`、`nodeToResp` 只在消费方迁完后删除，统一放到 W6；每波验收必须包含 `arkts_check` + `devecocli build`。
- [控制台行模型改变错误呈现] → 行模型显式区分命令错误/连接错误，并用现有控制台样例逐条对照（`BOGUS`、只读拒绝、超时）。
- [按 ABI 分包导致构建时间翻倍、产物混淆] → 构建入口统一封装为一条命令并强制架构标识；CI 分两个产物任务并行；未指定架构时默认 arm64 且打印提示。
- [W6 体积与冷启动实测（2026-12-17）] → 按 ABI 单架构产物：arm64 46.09 MB、x86_64 46.40 MB（dist/reddy-1.0.2-<abi>.hap），较 W0 双 ABI 78.53 MB 下降约 41%，较 W0 仅 arm64 53.69 MB 下降约 14%；与 W0 spike 的 41.16 MB 差异来自当前依赖与签名包内容增长。冷启动在 MatePad 11.5''S 上以 a force-stop + a start 近似测量 3 次约 0.53 s（含 hdc shell 开销，仅作趋势记录，迁移前无同口径基线）。
- [W2 性能基线（2026-12-17，Windows 主机 `cjpm test`）] → 1 MB JSON：`open` 0.20~0.46 s，切 JSON 86 ms、文本 3 ms、Hex 45 ms；10 万行 / 5.6 MB 文本：`open` 0.21 s；2 万行 / 1.1 MB `loadAll` 2.9 s；格式自检 1 ms。5.6 MB `loadAll` 曾触发 `OutOfMemoryError`（`runesToText`），后续「加载更多」需分段推进或下调单次上限。异步桥以 `spawn` 把计算移出主线程，主线程只承担 DTO 编码与回调，故 1 MB 同步耗时不会落在 UI 线程。复测入口：`tools/cj-test.ps1` 的 `testFormatPipelinePerfBaseline`（打印 PERF 行）。
- [x86_64 产物不具备运行能力却被误用] → 产物名与 README 明确标注「开发用」，分发流程只取 arm64；W6 体积报告中区分两者。

## Migration Plan

| 波次 | 内容 | 出口 | 回退 |
|---|---|---|---|
| W0 | spike：Context/preferences 获取、异步通道原型、1 MB 与 10 万键基线、按 ABI 分包机制可行性 | 结论写入本文件 D3/D9/D10 | 无代码合入 |
| W1 | `domain/` 迁入（ArkTS 侧保留过渡镜像）+ 端口接口 + DTO 约定 | `cjResp*` 不新增，过渡类型标注 | 单 commit 回退 |
| W2 | `format/` 全量 + 格式化自检，`FormatController` 异步化，黄金样本对照 | `cjFormatOpen/Switch/More` | 单 commit 回退 |
| W3 | `data/` 全量 + 数据自检 + `service/session` 剩余适配层，值/元信息引擎内闭环 | `cjValue*` / `cjKeyMeta` / `cjSession*` 收敛 | 单 commit 回退 |
| W4 | `shell/` 全量 + 控制台行模型（D11） | `cjShell*` / `cjConsole*` | 单 commit 回退 |
| W5 | `storage`（除凭据）/`settings`/`theme`/`logging`/`feedback`；删除复制源码型验证脚本；更新 README、关于页、CI 单测 | `cjStore*` / `cjSettings*` / `cjTheme*` / `cjLog*` | 按域回退 |
| W6 | 收口：删除过渡类型与死代码、`Index.d.ts` 与导出面终检、四份主规格同步 | — | — |
| W7 | 按 ABI 分包落地（配置、构建入口、产物归档、CI、体积对比），全部完成后归档变更 | `reddy-<version>-<abi>.hap` | 按任务回退 |

每波验收门槛：`arkts_check` 干净 + `devecocli build` 成功 + 该波对应的 `cjpm test` 全绿 + 真机 UI 点按回归（新建连接 → 键列表 → 值 → 终端 → 订阅）+ `tools/verify-engine-integration.mjs` 11 项不回归。

## Open Questions

- 是否需要格式化的增量/流式交付（先出首屏再补剩余行）？当前设计按「一次整页 + 显式加载更多」交付，后续可加增量协议而不改数据契约。
- 主题在应用启动早期由谁决定（ArkTS 先按系统值渲染，仓颉随后校正）是否需要专门的首帧策略？可在 W5 实测首帧闪烁后再定。
- 多窗口/多实例场景下配置写入的合并策略是否需要按窗口维度分片？暂按「最后写入胜出」实现，出现真实冲突再拆分。
