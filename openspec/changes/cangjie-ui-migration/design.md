# Design

## Context

现状（详见 `proposal.md - Why`）：

- `cjapp/entry/src/main/cangjie/` 是单包 `ohos_app_cangjie_entry`，UI 全部集中在 `entry_view.cj`（759 行），另有 `redis_conn.cj`、`key_browser.cj`、`cmd.cj`、`profile_store.cj`、`theme.cj`。
- 该包依赖 `reddy_engine`、`redis_sdk`、`hyperion`（`cjapp/entry/cjpm.toml`），但**没有**使用引擎的会话出口：`redis_conn.cj` 直接 `RedisClientBuilder` 建连，PING/SELECT 手写，同步阻塞 UI 线程。
- ArkTS 侧拥有的会话编排在 `entry/src/main/cangjie/{session,subscriber}.cj`：`UnifiedRedisClient`、Standalone/Sentinel/Cluster、TLS（`stdx.net.tls`）、订阅重连看门狗；它通过 `ohos.ark_interop.{JSContext,JSFunction}` 向 ArkTS 回调，因此 `cjapp` 无法直接复用。
- 引擎 `engine/src` 已提供 `shell_nav`、`key_tree`、`key_filter`、`conn_tree`、`console_model`、`value_*`、`server_info`、`settings_model`、`profile_model/profile_transfer`、`theme_model` 等纯逻辑；`cjapp` 目前只用到 `parseCount`/`clipText` 级别的零散能力。
- ArkTS 版持久化事实：`redis_easy_connections/profiles.v1`（JSON 文档）、`redis_easy_settings/settings.v1`、凭据用 Asset Store Kit，别名 `redis_easy.cred.<ref>`；`cjapp` 目前用 `reddy_ui/conn.profiles`（0x1F 分隔、不落密码、无文件夹）。
- 构建：`cjapp/tools/build.ps1` 负责注入 `DEVECO_CANGJIE_PATH`/`CANGJIE_HOME`/`DEVECO_HOME` 再调 `devecocli build`；`cjapp/hvigorfile.ts` 从 `local.properties` 读取签名材料，`build-profile.json5` 的 `signingConfigs` 留空。

## Goals / Non-Goals

**Goals:**

- 让 `cjapp` 与 ArkTS 版共用同一套会话/订阅实现，界面只做渲染与视图状态。
- 界面线程永不执行网络 I/O；旧请求结果不得覆盖新结果。
- 数据格式与 ArkTS 版互通，切换到 `cjapp` 后连接与设置无需重录。
- 每个里程碑都能独立构建、真机走查、单独回滚；`entry` 全程可构建可运行。
- 验收以「ArkTS 版逐面板对照表 + 四拓扑会话回归 + 单语言产物检查」三件套为准。

**Non-Goals:**

- 不删除 ArkTS `entry`（退役另立变更），不改 `openspec/specs/*` 既有行为要求。
- 不重写引擎纯逻辑，不新增服务端功能（如新 Redis 命令族）。
- 不重新设计视觉语言：沿用现有 `color.json` 深浅两套与 `theme.cj` token，只补主题解析。
- 不在本次引入第三方 UI 框架或新的仓颉 UI 依赖。

## Decisions

### D1：共享宿主层落到新包 `reddy_host`（`hostkit/`），不塞进引擎

把 `entry/src/main/cangjie/{session,subscriber}.cj` 中与 JS 无关的部分（连接生命周期、拓扑路由、TLS、订阅、重连看门狗、批量执行、值分页读取）迁到新目录 `hostkit/src/`，包名 `reddy_host`，依赖 `reddy_engine` + `redis_sdk` + `stdx`，**不依赖** `ohos.ark_interop`；事件出口改为仓颉接口 `SessionSink`/`SubSink`。`entry/src/main/cangjie/session.cj`、`subscriber.cj` 退化为「`JSContext`/`JSFunction` ↔ `SessionSink`」适配层，导出函数签名不变；`cjapp` 直接实现 `SessionSink` 更新 @State。

- 备选：把会话代码并入 `engine`——否决，`engine` 是 `static` 纯逻辑包、`cjpm test` 在宿主上跑，引入 `redis_sdk`/`stdx.net.tls` 会破坏「宿主可测」定位。
- 备选：`cjapp` 内复制一份会话层——否决，等价于第二套真相，正是本次要消除的问题。

### D2：持久化沿用 ArkTS 文档名、键名与凭据别名

`cjapp` 写 `redis_easy_connections/profiles.v1`、`redis_easy_settings/settings.v1`，序列化与校验走 `engine/src/{profile_model,profile_transfer,settings_model}.cj`；密码走 Asset Store Kit，别名 `redis_easy.cred.<ref>`。首次启动时若发现旧的 `reddy_ui/conn.profiles`，只读迁移一次并写入新文档，旧键保留不删（便于回滚），迁移结果用 `migrated.v1` 标记。

- 备选：独立库名——否决，会让用户切到 `cjapp` 后连接与设置全丢，也无法与 ArkTS 版对照验收。

### D3：UI 按面板拆分，业务规则零复制

`cjapp/entry/src/main/cangjie/` 重组为：

- `ui/shell_view.cj`：导航栏、断点布局（取 `engine/shell_nav` 的布局计划）、页面切换；
- `ui/conn_pane.cj`、`ui/key_pane.cj`、`ui/value_pane.cj`、`ui/console_pane.cj`、`ui/pubsub_pane.cj`、`ui/server_pane.cj`、`ui/settings_pane.cj`、`ui/diag_pane.cj`；
- `ui/theme.cj`（`theme_model` 解析 + 深浅色 token）、`ui/store.cj`（D2 的读写适配）、`ui/tasks.cj`（D4 的后台任务）；
- `entry_view.cj` 在 M3 起只保留壳层，M7 完成后删除单体实现。

每个 pane 只持视图状态（当前选中、展开集合、输入串、滚动锚点）；凡是「发什么命令、怎么解析、怎么算模型」一律调用 `engine`/`reddy_host` 出口。

- 备选：继续在 `entry_view.cj` 上叠加——否决，759 行已难以定位，后续 6 个面板无法并行推进。

### D4：后台执行 + 主线程投递 + 请求序号

`ui/tasks.cj` 提供 `UiTask`：工作线程执行，结果投递回 UI 线程；每次提交携带 `seq` 与 `scope`（如 `keys:scan`），回调时若 `seq < 当前 seq` 直接丢弃。连接、SCAN、取值、INFO、批量命令全部走此通道；UI 只做「提交 → 显示加载态 → 回调替换状态」。

- 备选：同步调用——否决，连接/十万键扫描会直接卡死界面并触发冻屏。
- 备选：每个 pane 自己起线程——否决，序号与生命周期管理会散落各处，容易泄漏。
- 待 Spike S1 确认仓颉 ArkUI 的主线程投递 API；若缺失，退化为「工作线程写结果队列 + UI 定时器（16ms）取队首」，规格不受影响。

### D5：长列表用懒加载，缺口走窗口分页

键列表/树优先用仓颉 ArkUI 的懒加载列表能力（等价 `LazyForEach` + 数据源）；若仓颉侧无该能力（Spike S2），退化为固定窗口分页（默认 200 行/页）并在滚动到底时追加。无论哪种，构建阶段都不得展开全部键（`engine/key_tree` 已按深度构建，保持该约束）。

- 备选：`ForEach` 全量渲染——否决，十万键直接崩。

### D6：构建入口与产物归档

沿用并扩展 `cjapp/tools/build.ps1`：新增 `-Abi arm64|x86_64|all` 与 `-Install`，构建前校验 `DEVECO_CANGJIE_PATH`/`CANGJIE_HOME`，产物拷到 `cjapp/build/out/<abi>/` 并打印路径；签名仍只从 `local.properties` 注入，缺失时明确报错而不产出无签名包。

- 备选：直接手工调 hvigor——否决，环境变量顺序错误会导致仓颉插件不启用、报出误导性的 `cangjieOptions` 错误。

### D7：主题与视觉先对齐，再做偏好

`ui/theme.cj` 把现有 `THEME_*` 常量改为「主题模式 → token 表」解析，M2 先做深浅两套静态对齐（与 ArkTS 版逐屏对照截图），M6 再接「跟随系统 + 立即生效」。视觉尺寸沿用 `ArkTS view/UiMetrics` 的等效常量，不引入新字号/圆角。

## Risks / Trade-offs

- [抽取 `reddy_host` 影响 ArkTS 桥] → 先让 `entry` 侧保留原导出签名、内部转发到 `reddy_host`；每步跑 `devecocli build` + `tools/verify-*` 四拓扑脚本，确认 ArkTS 版无回退后再改 `cjapp`。
- [仓颉 ArkUI 能力缺口：懒加载、UI 线程投递、Asset、剪贴板、输入法避让] → 每个里程碑先做 0.5 天 Spike，缺口用 D4/D5 的降级方案并在 tasks 中记录实际选择。
- [两套 UI 并行期行为漂移] → 使用同一份面板对照表验收；某面板迁完后 ARKTS 侧冻结功能修改，只修 bug。
- [数据迁移写坏用户配置] → 迁移只读旧键、新文档写入前先备份到 `profiles.v1.bak`；损坏时降级为空配置并保留原文件。
- [真机签名缺失导致「构建成功但装不上」] → D6 在构建入口前置校验并给出指引，不静默降级。
- [视觉验收主观] → 每个面板完成时保存 ArkTS 版与 `cjapp` 的同尺寸截图对照，差异项记入任务而非口头确认。

## Migration Plan

1. **M2 基线**：现状入库并逐项登记（已完成部分只做验收，不重写）。
2. **M3**：落地 `reddy_host` 与 `ui/tasks`，接通连接与键页，替换 `redis_conn.cj`。
3. **M4**：值预览/读写与格式化视图，接入 `engine/value_*`、`engine/detect`。
4. **M5**：终端补齐（补全、快捷命令）、订阅与流面板。
5. **M6**：服务器/诊断/设置，主题跟随系统与设置持久化。
6. **M7**：单语言产物（双架构、签名外置）、全量回归、面板对照表清零。

每步单独提交，提交信息标注里程碑；任一步失败即回退该提交，`entry` 与引擎不受影响。回滚数据侧只需删除新文档并保留旧键。

## Open Questions

- 仓颉 ArkUI 是否提供官方 UI 线程投递 API（影响 D4 的实现形态，不影响规格）：由 Spike S1 回答。
- `cjapp` 与 `entry` 最终是否合并为单一工程/单一 HAP（影响发布形态）：M7 验收后再评估，另立变更。
