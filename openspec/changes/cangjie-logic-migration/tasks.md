> 分组与 `design.md` 的波次对应：1=W0，2=W1，3=W2，4=W3，5=W4，6=W5，7=W6，8=W7。

## 1. W0 Spike 与基线

- [x] 1.1 验证仓颉侧获取宿主上下文的可行路径（`ohos.app.ability` / `ohos.ability` 实际签名与真机行为，覆盖 preferences、window 句柄、filesDir 三类用途），产出结论并写回 design.md D9，判定依据为真机上成功读写一条 preferences 记录并能取到窗口句柄
- [x] 1.2 实现异步请求/应答通道原型：一个 `cjXxxBegin(requestId, payload)` + 主线程 `onResult(requestId, seq, dto)` 回调，验证 5000 次连续请求不丢回调、不重复回调，依据为原型自检输出计数一致
- [x] 1.3（W2 首个原型落地后补测：需仓颉侧实现才能取对照值）建立性能基线：1 MB string 的格式化（探测+解压+JSON 树）、10 万键的键树构建、以及跨界面连续切换，记录主线程阻塞时长与总耗时，写回 design.md 的 Risks 章节；基线脚本放 `tools/` 并可重复运行
- [x] 1.4 验证按 ABI 分包的可行机制：用构建参数覆盖 `cangjieOptions.abiFilters` 与 `-p product=` 两条路径各打一次包，确认产物只含单一架构且文件名可区分，结论写回 design.md D10 并选定实现路径

## 2. W1 基础层与跨界约定

- [x] 2.1 在 `engine/src` 建立 `ports/` 接口（PreferencesPort、LoggerPort、HttpPort、FsPort）与 `format/`、`data/`、`shell/` 目录骨架，`cjpm test` 可编译通过且新目录内各有一个占位用例通过
- [x] 2.2 把 `domain/resp`（RespValue、Utf8、ReplyText）与 `domain/policy/CommandPolicy` 的实现迁入 `engine/src/resp.cj` 与 `engine/src/command_policy.cj`，并**保留 ArkTS 侧同名实现作为过渡镜像**（消费方 `Index`/`Router`/`SettingsPane`/`CangjieSession` 尚未迁完），验证 `cjpm test` 全绿且新增用例覆盖 RESP2/RESP3 全部类型
- [x] 2.3 定义各域 DTO 族（FormatState、ValuePage、KeyMetaPage、树/消息模型、控制台行模型）与扁平编码规则，扩展 `entry/src/main/cangjie/types/libohos_app_cangjie_entry/Index.d.ts`，验证 `devecocli build` 成功且 `arkts_check` 无新增错误
- [x] 2.4 在 `entry/src/main/cangjie/adapters` 实现 LoggerPort 与 FsPort（`ohos.hilog`、`ohos.file.fs`），验证真机日志可见、目录创建可重复调用不报错
- [x] 2.5 列出过渡期必须保留的 ArkTS 类型清单（`domain/resp`、`domain/policy`、`CangjieExecutor.nodeToResp`）及其最后消费方与删除波次，写入 design.md 的 Context，验证清单中每一项都能在 W6 的删除任务里找到对应项
- [x] 2.6 删除 `tools/verify-policy.mjs` 及其生成目录（命令分类断言已在 W1 的引擎单测覆盖），验证 `cjpm test` 包含写命令全集、只读拦截、放行用例

## 3. W2 格式化能力迁移

- [x] 3.1 迁移 Base64 / Hex / Codec / Limits / TimeDisplay / ValueProfile / FormatTypes 等无状态工具到 `engine/src/format`，验证与现有 `tools/verify-format.mjs` 同源的黄金样本断言全部通过（转写为 `cjpm test`）
- [x] 3.2 迁移严格 JSON 解析与树展开（`JsonTree`），验证包含单引号、尾随逗号、前导零、截断输入的用例集行为与现有实现一致
- [x] 3.3 迁移 DEFLATE / gzip / zlib 解压与安全上限逻辑（`Inflate`），验证以 `node:zlib` 产出样本对照，且解压炸弹样本被上限截断
- [x] 3.4 迁移魔数识别、探测流水线与置信度（`Magic`、`Probe`、`Detect` 相关部分），验证截断 JSON 不被判定为结构化成功、PNG/JPEG/PDF 魔数结论不变
- [x] 3.5 迁移解码链与格式记忆（`DecodeChain`、`ViewPreferences`、`CellFormat`、`RichText`、`Formatter`），实现整屏 `FormatState` 出口，验证同一份内容反复切换三种格式不产生服务端命令（以 mock Redis 命令计数断言）
- [x] 3.6 实现格式化异步出口（`cjFormatOpen/Switch/SelectLayer/LoadMore`）并在 `ets/format` 留薄适配，验证 1.3 基线下主线程阻塞时长显著低于同步版本
- [x] 3.7 改造 `value` 相关视图调用点为异步（`FormatController.switchTo/selectLayer/loadAll` 及调用它们的 view/pages 代码），验证真机上文本/JSON/十六进制/Base64 视图切换正确、快速连续切换无旧结果覆盖
- [x] 3.8 实现大值分批与加载更多（`SourceReader` 对应能力），验证 1 MB 值显示截断提示与实际大小，加载更多后行数正确增长
- [x] 3.9 迁移格式化自检（`FormatSelfCheck`）到引擎并接入诊断页，验证离线自检逐项返回通过/失败、单项失败不影响其余项（对应 `cangjie-format-pipeline` 的「格式化自检」要求）
- [x] 3.10 删除 `tools/verify-format.mjs` 及生成目录（黄金样本已转写为仓颉用例），验证删除后 `tools/cj-test.ps1` 仍覆盖探测、JSON、解压、解码链断言

## 4. W3 值模型与连接适配迁移

- [x] 4.1 迁移 `DataTypes`、`RespRead`、类型判定与 Handler 注册表（含 HLL/bitmap/geo/stream 特判），验证判定用例集与现有实现一致，且不拉取全量值（以命令计数断言）
- [x] 4.2 迁移各类型 Handler 的分页读值与写回操作（string/hash/list/set/zset/stream/bitmap/HLL/geo），实现整页 `ValuePage` 出口，验证每类型读首页、续页、写回后返回新视图
- [x] 4.3 实现键元信息整页读取（类型、编码、TTL、体积估算）在引擎内部闭环，验证单次调用返回整页、键被删除时标注为不存在且 TTL 不显示为永久
- [x] 4.4 迁移服务概览解析（INFO / DBSIZE / CLUSTER NODES）与趋势数据，验证缺失字段降级展示、集群节点列表完整
- [x] 4.5 实现值出口的只读约束与类型不匹配错误语义，验证只读模式下写操作被本地拒绝且服务端未收到命令
- [x] 4.6 迁入 `service/session` 剩余适配层：`ConnectionOptions`（参数规范化/PEM 处理）、`Handshake`（错误分类）、`Router`（拓扑对界）、`DbSwitch`（库候选与切库判定）、`SessionExecutor`（批量执行适配），验证四种拓扑建连错误码与切库断言与现有实现一致
- [x] 4.7 迁移数据自检（`DataSelfCheck`）到引擎并接入诊断页，验证可达/不可达两种场景报告完整返回、单项失败不中断（对应 `cangjie-value-model` 的「数据自检」要求）
- [x] 4.8 改造 `pages/Index.ets` 与 `view` 的值/概览/切库调用点为异步整页模型，把页面内的命令编排（`INFO`/`DBSIZE`/`SELECT`/keyspace 解析）收敛到引擎出口，验证真机：键列表 24 键、值可读、写入后无需手动刷新即可见、切库后列表与终端同步
- [x] 4.9 删除 `tools/verify-data.mjs`、`tools/verify-server.mjs` 及其生成目录（断言已在 4.1–4.4 的仓颉用例覆盖），验证 `tools/cj-test.ps1` 全绿且无脚本仍被 README/CI 引用

## 5. W4 外壳模型与控制台迁移

- [ ] 5.1 迁移键名前缀树与过滤（`KeyTree`、`KeyFilter`、`KeyListModel`），验证十万级键默认只产出顶层目录行、展开目录行计数与键总数一致
- [ ] 5.2 迁移连接分组与树操作（`ConnEntry`、`ConnGroup`，含文件夹增删改移动与稳定标识），验证移动/删除非空文件夹结果与确认提示一致且无悬挂节点
- [ ] 5.3 迁移控制台命令行切分、补全与快捷命令（`ConsoleCommand`、`ConsoleLine`、`Shortcuts`、`ConsoleShortcuts`），验证引号内空格、未闭合引号、自定义快捷来源标识
- [ ] 5.4 实现控制台执行出口返回行模型（D11）：命令执行、`SELECT`、页面级命令均在引擎内完成解析，验证 `PING` 成功行、`BOGUS` 错误行、只读拒绝行、断开连接行四类呈现与现有控制台一致
- [ ] 5.5 迁移订阅消息模型与流时间线模型（`PubSubModel`、`StreamModel`），验证模式命中记录正确、消息达到上限按先进先出淘汰、流分页追加不重复
- [ ] 5.6 迁移布局断点与导航栈（`Breakpoints`、`ShellNav`、`TreeDataSource`、`KeyDataSource`），验证窗口变窄后选中对象不丢失
- [ ] 5.7 改造 `Index.ets` 与相关 `view/*` 为整树/整页/行模型调用，删除页面内的 RESP 解析分支，验证真机 UI 回归：新建连接 → 概览 → 键列表 → 值 → 终端 `PING`→`PONG` → 订阅收发
- [ ] 5.8 删除 `tools/verify-shell.mjs`、`verify-console.mjs`、`verify-keybrowser.mjs` 等已被 `cjpm test` 覆盖的脚本及生成目录，验证 CI 单测全绿且无脚本仍被 README/CI 引用

## 6. W5 宿主能力迁移

- [ ] 6.1 迁移 `ConnectionProfile` 与连接配置持久化（版本、迁移、损坏降级），验证低版本配置读取后字段补齐、损坏配置以空配置启动且可新建连接
- [ ] 6.2 迁移视图偏好与控制台快捷命令的持久化（上限与淘汰），验证达到上限后最早未使用条目被淘汰
- [ ] 6.3 迁移 `SettingsStore`/`SettingsModel`/`RefreshInterval`，验证非法刷新间隔回落默认值并提示、界面显示与保存一致
- [ ] 6.4 迁移 `ThemeMode`/`ThemeStore` 与字体档位，验证跟随系统切换深色时立即生效、非法档位回落中档
- [ ] 6.5 迁移 `Redact`/`Logger`/`LogCenter`，验证日志脱敏断言通过、达到上限淘汰最旧记录
- [ ] 6.6 迁移 `IssueService` 与 `IssueFeed`（`ohos.net.http`），验证网络不可用时返回可读失败原因、已输入内容不丢失、历史反馈列表可读
- [ ] 6.7 确认 `CredentialStore` 与连接配置的凭据引用标识契约不变，验证导出配置不含密码、导入后需重新输入密码
- [ ] 6.8 清理剩余复制源码型验证脚本（`verify-settings`、`verify-transfer`、`verify-issues`）及其生成目录，迁移 `entry/src/test` 中的逻辑层用例到 `cjpm test`（保留 `ohosTest` 与协议级 `verify-mock.mjs`），验证 `tools/ci-cangjie.ps1` 的单测任务与 `tools/cj-test.ps1` 全绿

## 7. W6 收口与规格同步

- [ ] 7.1 删除过渡类型与死代码：`domain/resp`、`domain/policy` 的 ArkTS 实现、`CangjieExecutor.nodeToResp` 及已迁空的逻辑文件，验证 `arkts_check` 干净、`devecocli build` 成功且无消费方编译错误
- [ ] 7.2 终检 `Index.d.ts` 与 `ets/cj/*` 出口：命名按域、无遗留扁平会话导出、无 `cjResp*` 新增面，验证导出清单与 design.md D5/D11 一致
- [ ] 7.3 实测单架构产物体积与冷启动，记录相对迁移前「仅 arm64」基线的增量（不设具体目标值，只记录变化与原因），超阈值时给出拆包或按需加载结论
- [ ] 7.4 同步主规格（`interop-bridge`、`cangjie-redis-engine`、`cangjie-toolchain` 及新能力归档）与 README 的架构图、技术栈、验证章节、关于页依赖说明；README 的构建与分发章节留给 8.6，避免重复改动
- [ ] 7.5 真机全量回归：单机/集群/哨兵/TLS 四种连接各走「连接 → 键列表 → 值读写 → 终端 → 订阅」，`tools/verify-engine-integration.mjs` 11 项通过

## 8. W7 按 ABI 分包构建

- [ ] 8.1 按 1.4 选定机制落地构建配置：`entry/build-profile.json5` 的 `cangjieOptions.abiFilters` 收窄为单一架构来源，验证同一份源码可分别产出 arm64-v8a 与 x86_64 产物
- [ ] 8.2 新增统一构建入口（如 `tools/build-abi.ps1 -Abi arm64-v8a`），默认 arm64 并打印提示，验证 `-Abi x86_64` 只产出 x86_64 产物、未指定时只产出 arm64
- [ ] 8.3 实现产物归档与命名（`reddy-<version>-<abi>.hap` 或按架构分目录），验证连续构建两次后两份产物同时存在且互不覆盖
- [ ] 8.4 校验单架构产物完整性：解包检查不含另一架构的仓颉与原生库，验证 arm64 产物真机安装后可连接、浏览键、读写值
- [ ] 8.5 更新 CI 的产物任务（`tools/ci-cangjie.ps1` 与 workflow，仅改按架构产出与归档，不动单测任务），验证两条构建任务各自产出对应产物
- [ ] 8.6 更新 README 构建与分发说明：明确默认架构、两份产物用途与「x86_64 仅开发用、发布只用 arm64」，验证文档命令与脚本实际行为一致
- [ ] 8.7 全部波次完成后执行归档：确认 `openspec validate --strict` 通过、主规格已同步、无未完成的高优先级任务，再归档本变更
