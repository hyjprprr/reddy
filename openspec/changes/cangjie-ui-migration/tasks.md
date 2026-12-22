# Tasks

## 1. 基线登记与前置调查

- [x] 1.1 在 `cjapp/` 执行 `powershell -File tools/build.ps1`，记录构建耗时、产物路径与 SHA-256，作为 M2 基线写入 `cjapp/docs/ui-parity.md`，验证连续两次构建产物路径可区分
- [x] 1.2 Spike S1：验证仓颉 ArkUI 的主线程投递能力（可用 API 或「工作线程结果队列 + UI 定时器」降级），把结论与代码片段记入 `cjapp/docs/ui-parity.md#threading`，验证结论能支撑 `ui/tasks.cj` 的接口设计
- [x] 1.3 Spike S2：验证长列表能力（懒加载 vs 200 行窗口分页）与十万键滚动表现，记录帧率与内存，验证结论能支撑 D5 的选型
- [x] 1.4 盘点 ArkTS 版每个面板的能力清单（连接、键、值、终端、订阅、服务器、诊断、设置），在 `cjapp/docs/ui-parity.md` 建对照表，逐项标注「已实现/缺失/里程碑」，验证每个缺失项都有唯一里程碑归属
- [x] 1.5 用 `cjapp/tools/build.ps1 -Install` 在真机安装 M2 版本，按对照表逐项走查并标注实测状态，验证「已实现」项无回归、占位页如实标注

## 2. 共享宿主层 reddy_host

- [x] 2.1 新建 `hostkit/` 包（`cjpm.toml` + `src/sink.cj`：`SessionSink`/`SubSink` 接口），执行 `cjpm build` 通过，验证包可被 `entry` 与 `cjapp` 以 path 依赖引用
- [x] 2.2 把 `entry/src/main/cangjie/session.cj` 中与 JS 无关的连接生命周期、拓扑路由、TLS、批量执行迁入 `hostkit`，`entry` 侧改为 `JSFunction ↔ SessionSink` 适配且导出签名不变，验证 `devecocli build` 与单机连接脚本通过
- [x] 2.3 把 `entry/src/main/cangjie/subscriber.cj` 的订阅、重连看门狗迁入 `hostkit`，`entry` 侧保留 JS 回调适配，验证订阅收发与断线恢复脚本通过
- [x] 2.4 为 `hostkit` 补单测：拓扑选择、TLS 配置装配、重连退避、错误分类，执行 `cjpm test` 全绿
- [x] 2.5 `cjapp/entry/cjpm.toml` 增加 `reddy_host` 依赖，删除 `redis_conn.cj` 的自建 `RedisClientBuilder`/手写 PING/SELECT，改为调用宿主层，验证 `rg "RedisClientBuilder|CommandType.SELECT" cjapp/entry/src/main/cangjie` 不再命中 UI 代码
- [ ] 2.6 在真机验证连接/断开/切库经宿主层后行为不变（状态文案、概览、错误分类），验证失败用例分别覆盖主机不可达、密码错误、握手失败

## 3. 外壳、线程模型与主题

- [x] 3.1 实现 `ui/tasks.cj`（`seq` + `scope` + 结果投递 + 过期丢弃），补一个纯逻辑单测模拟「旧请求晚到」，验证新结果不被覆盖
- [x] 3.2 实现 `ui/shell_view.cj`：五入口导航 + `engine/shell_nav` 断点计划，验证单栏/双栏/三栏切换时页面与选中项保持
- [x] 3.3 按 D3 拆分面板文件骨架（conn/key/value/console/pubsub/server/settings/diag），`entry_view.cj` 只保留壳层，验证 `devecocli build` 通过且旧功能不回退
- [ ] 3.4 支持键盘弹出、安全区与底部手势区避让，真机验证输入框不被遮挡、列表可滚到底
- [ ] 3.5 `ui/theme.cj` 改为「主题模式 → token 表」解析，先落地深/浅两套静态 token，验证与 ArkTS 版同尺寸截图对照无阻塞差异
- [x] 3.6 把连接、SCAN、取值、INFO 全部改为经 `ui/tasks.cj` 提交，真机验证执行期间界面仍可切换页面与输入

## 4. 连接面板对等（M3）

- [x] 4.1 接入 `engine/{conn_tree,profile_model}` 实现连接文件夹树（新建/重命名/删除/移动/排序），验证重启后层级与顺序完整恢复
- [ ] 4.2 改用 HUKS（AES-256-GCM）保存密码，别名沿用 `redis_easy.cred.<ref>`，密文存 `redis_easy_connections/cred.<ref>`，验证：重启后可直连、`profiles.v1` 与导出文件中不含密码明文
  - 实现完成（`cjapp/entry/src/main/cangjie/cred_store.cj`），构建与真机启动通过；密码重连实测并入 4.7 验收
- [ ] 4.3 接通 Standalone/Sentinel/Cluster/TLS 四拓扑，验证每种拓扑的成功连接与失败分类提示
- [x] 4.4 实现 DB 切换、实例概览与自动重连状态，验证切库失败保留原 DB、重连期间界面有明确状态
- [x] 4.5 接入 `engine/profile_transfer` 实现配置导入导出，验证导出不含密码、导入损坏文件给出可读提示且不破坏现有配置
- [x] 4.6 迁移旧 `reddy_ui/conn.profiles`：首次启动只读迁移并备份到 `profiles.v1.bak`，验证迁移后旧键仍在、新文档可用
- [ ] 4.7 连接面板与 ArkTS 版同尺寸截图对照，差异项逐条修复或记入遗留说明，验证对照表连接相关项全部清零

## 5. 键与值面板（M4）

- [ ] 5.1 接入 `engine/{key_tree,key_filter,key_list}` 实现列表/树双模式与过滤，按 S2 结论落地长列表，验证十万键可交互且构建阶段不展开全量
  - 已接入 `KeyListModel`（去重/分页）、`scanMatch`/`matchesLocal` 过滤、`buildKeyIndex`/`flattenIndex`/`accordionToggle` 树视图；待十万键真机与 LazyForEach 验收
- [ ] 5.2 接入 `engine/{value_reader,detect}` 实现类型化预览与文本/JSON/十六进制/Base64/压缩视图切换，验证切换过程不产生服务端命令
  - 已接入 `FormatController`（`detect` 探测链）+ `value_viewer.cj`：STRLEN/GETRANGE 原始字节一次读取，切换仅本地重渲染；待真机视图切换与命令计数验收
- [ ] 5.3 接入 `engine/{value_writer,value_edit,value_actions}` 实现编辑写回与只读拦截，验证写后自动刷新、只读操作未发写命令
  - 已接入 `ValueWriter`/`guardWrite`/`WriteOp`：字符串整值写回、只读在本地拦截且不发命令，写后自动重读预览；结构化行编辑待后续批次
- [ ] 5.4 大值按批次读取并标注截断规模，验证超过阈值时界面不卡顿且标注与真实规模一致
- [ ] 5.5 键与值面板同尺寸截图对照，验证对照表相关项清零

## 6. 终端、订阅与流（M5）

- [ ] 6.1 接入 `engine/{console_run,console_model}` 替换本地命令执行，验证错误行/连接错误可区分、未知命令原样透传、行模型含耗时
  - 已接入 `consoleRun`：引号解析、只读拦截、错误分类、`ConsoleLine` 语义着色与缩进、耗时行、500 行上限；待真机「未知命令透传 / 连接错误」验收
- [ ] 6.2 接入 `engine/registry` 实现命令补全与自定义快捷命令，并把历史改为 `settings_model` 同源的持久化，验证重启后历史与快捷命令仍在
  - 已完成 `completeInput`/`replaceLastToken` 补全与 `ConsoleShortcuts` 统计持久化（`reddy_ui/cmd.shortcuts`）；历史与快捷命令迁到 `settings_model` 同源待 M6 设置面板落地
- [ ] 6.3 接入 `engine/pubsub_model` 实现订阅、按频道过滤、上限淘汰与暂停展示，验证超过上限按先进先出淘汰
  - 已实现订阅/取消、频道+内容过滤、200 条 FIFO 淘汰、暂停计数；待真机收发验证
- [ ] 6.4 接入 `engine/stream_model` 实现 Stream 条目、加载更多与 XADD 追加，验证加载更多不重复已有条目
  - 已接入 `streamKeyStatsOnSession` / `XRANGE` 原始条目解析、`mergeNewEntries` 去重、`xaddCommand`/`validateXadd` 追加；待真机验证
- [ ] 6.5 断线重连后自动恢复订阅并保留已收消息，验证重连前后列表状态连续
  - 订阅由 hostkit 看门狗自动重建并重放频道/模式；cjapp 消息日志保留在 `subLog`；主连接重连后也会重放订阅集合。待真机断网/恢复验收
- [ ] 6.6 终端/订阅/流三面板截图对照，验证对照表相关项清零

## 7. 服务器、诊断与设置（M6）

- [x] 7.1 接入 `engine/{server_info,server_trend}` 实现概览与指标趋势，刷新间隔非法时回落默认值并提示，验证两种刷新间隔下界面更新正确
  - 已接入 `parseInfo`/`ServerTrend`：连接页概览、手动刷新、30 次内存采样 sparkline；设置面板的刷新间隔已驱动定时采样
  - 集群模式补 `CLUSTER NODES` → `parseClusterNodes`，概览显示节点数与主节点数（模拟器启动验证）
- [ ] 7.2 接入 `engine/{data_self_check,issue_model}` 实现诊断页与自检报告，验证自检结果可复制且失败项有原因
  - 已接入 `runFormatSelfCheck` + `DataSelfCheck`（设置页运行，逐项通过/失败与失败分类）；报告复制与 `issue_model` 反馈页待 7.6
- [ ] 7.3 接入 `engine/settings_model` 实现设置页（外观、字体缩放、显示偏好、阈值、危险操作确认），验证修改即时生效并跨重启保持
  - 已接入 `redis_easy_settings/settings.v1` 与设置面板：选项校验/三层解析/重置外观/刷新间隔定时生效/损坏回落
  - 主题/字号已真正驱动 UI（`applyThemeMode` + `fsz()` 全局字号倍率）；阈值已接 `ValueViewer.setLimits` → `FormatLimits`
  - 危险操作确认已接 `needsConfirm`：危险命令需再次执行同一条命令才下发；时间/二进制偏好仍未影响值渲染
- [x] 7.4 主题支持「跟随系统」并监听系统深浅色变化，验证切换系统主题后应用无需重启即变化
  - 已用 `Environment.envProp("colorMode")` + `@StorageProp`/`@Watch` 驱动深浅切换；`themeVersion` 作为 key 重建整棵 UI 树，确保全局 `UI_TOKENS` 重新求值
  - 模拟器上顶栏主题按钮可在浅/深间即时切换，设置页「跟随系统/浅色/深色」同步生效并持久化；构建卡死问题根因见 `cjapp/docs/build-issues.md`
- [ ] 7.5 实现日志页与保留上限淘汰，验证超限后条数与设置一致、最旧记录被淘汰
  - 已接入 `LogBuffer`（上限 400、FIFO 淘汰）并在设置页展示/清空；连接、发布、设置、自检事件已记录；日志条数尚未做成可配置项
- [ ] 7.6 实现反馈与关于页（含架构与依赖说明），验证反馈失败保留输入并显示可读原因、关于页无「逐步迁移」等过时表述
  - 已接入 `issue_model` + HTTP issues 列表（过滤、失败原因保留输入）与关于信息；关于页由设置页承载，待真机联网验收
- [ ] 7.7 持久化降级验证：截断 `profiles.v1`/`settings.v1` 后启动，验证应用以可用空状态启动、原文件保留、其他设置不受影响
  - 已实现损坏回落：`loadProfiles` 记录 parse 问题并回落默认，`parseSettingsDocument` 损坏时回落默认且不覆盖原文件；连接页与日志提示，待真机截断文件验收
- [ ] 7.8 服务器/诊断/设置面板截图对照，验证对照表相关项清零

## 8. 构建产物与发布（M7）

- [ ] 8.1 扩展 `cjapp/tools/build.ps1`：新增 `-Abi arm64|x86_64|all`、产物归档到 `cjapp/build/out/<abi>/`、签名前置校验并给出指引，验证三种调用方式均产出可安装 HAP
  - 开发期 `entry/build-profile.json5` 的 `abiFilters` 已临时补 `x86_64` 以支持模拟器；发布单架构仍按 8.2 校验
- [ ] 8.2 校验单架构包内容：`unzip -l` 输出中不含另一架构的 `.so`，验证 arm64 包只含 `arm64-v8a` 库
- [ ] 8.3 校验单语言产物：HAP 内不含 ArkTS 页面/abc 与跨语言桥符号，验证启动日志无 ArkTS 加载记录
- [ ] 8.4 记录 arm64 冷启动与包体积，与 ArkTS 基线对比并写入 `cjapp/docs/ui-parity.md`，验证数据可复现
- [ ] 8.5 更新 README 与关于页：原生仓颉应用为独立 HAP、发布用 arm64、x86_64 为开发用途，验证文档命令与实际入口一致
- [ ] 8.6 全量回归：`powershell -File tools/cj-test.ps1`、`devecocli build`、四拓扑真机脚本、`cjapp/tools/build.ps1 -Install` 全部通过，验证对照表无未归属差异项
- [ ] 8.7 验证并行期隔离：仅修改 `cjapp` 的提交不影响 `entry` 构建与 ArkTS 版运行，验证 `entry` 在本次改动后仍可独立构建安装

## Workflow follow-up

- 全部任务完成后运行 `openspec validate cangjie-ui-migration --strict`，再归档变更并把 `cangjie-ui-app` 同步到主规格。
- 归档后在 README / `cjapp/docs/ui-parity.md` 标注 ArkTS `entry` 的退役前置条件（面板对照清零、四拓扑回归通过），退役另立变更。
