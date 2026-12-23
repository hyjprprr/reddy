# cjapp 面板对等与前置调查

> 对应变更：`openspec/changes/cangjie-ui-migration` 里程碑组 1（基线登记与前置调查）。
> 本文记录 M2 构建基线、线程与长列表两项 Spike 结论，以及 ArkTS 版逐面板能力对照表。

## 1. M2 构建基线

| 项 | 值 |
| --- | --- |
| 构建入口 | `powershell -File cjapp/tools/build.ps1` |
| 产物路径 | `cjapp/entry/build/default/outputs/default/entry-default-unsigned.hap` |
| 产物大小 | 29,070,502 字节（约 27.7 MiB） |
| SHA-256 | `C31C2603EDB3D37D9CF17C6A3BEB89DE34852FB023739F53234979065B424EF7` |
| 首次（全量）耗时 | 约 59s（hvigor `BUILD SUCCESSFUL in 45 s 959 ms`，含环境装配） |
| 二次（增量）耗时 | 约 7.4s（38 tasks up-to-date） |
| 签名 | 未配置 `signingConfigs`，产物为 unsigned（真机安装需先注入 `cjapp/local.properties` 签名） |
| 架构 | 默认产出含 `arm64-v8a` / `x86_64` 双架构库（M7 再拆分单架构产物） |

**可复现性**：连续两次构建产物路径一致、SHA-256 一致（`C31C...4EF7`）；内存/耗时数据可复现。

> 说明：任务 1.1 要求「连续两次构建产物路径可区分」。实测为同一路径的确定性产物；`build.ps1` 当前不按构建号分流。M7（任务 8.1）将扩展为 `-Abi` 与 `build/out/<abi>/` 归档，届时产物路径按架构可区分。

## 2. Spike S1：仓颉 ArkUI 主线程投递能力 {#threading}

### 结论

当前仓颉 SDK（`~/.cangjie-sdk/26.0`）的 ArkUI 绑定**没有** `TaskDispatcher` / `postTask` / `setTimeout` / `setInterval` / `runScopedTask` 这类直接的「后台线程投递到 UI 线程」API。可用的原语组合：

| 能力 | 来源 | 说明 |
| --- | --- | --- |
| `spawn { }` 并发任务 | `std` 核心（`spawn` 关键字） | 后台执行连接/SCAN/取值/INFO 等阻塞调用 |
| `sleep(dur: Duration)` | `std.core`（`std.core.cj.d:6137`） | 后台轮询/退避 |
| `AtomicInt64` / `Mutex` / `Semaphore` / `Monitor` | `std.sync` | 结果队列的线程安全读写 |
| `LazyForEach<T>` / `IDataSource<T>` | `ohos.arkui.component.lazy_for_each` | 长列表（见 S2） |
| `AnimatorResult.onFrame` | `ohos.arkui.ui_context`（`createAnimator`） | vsync 回调，运行在 UI 线程，可作「UI 线程滴答」 |
| `getUIContext()` | `ohos.arkui.component.custom_component.cj.d:125` | 取当前 `UIContext`，再 `createAnimator` |

### 可选实现形态

- **主路径（推荐）**：`ui/tasks.cj` 用 `spawn` 在后台执行任务；结果连同 `seq`/`scope` 写入 `Mutex` 保护的 `ArrayList<UiResult>`；组件 `onAppear` 里 `getUIContext().createAnimator(...)` 创建一个无限迭代的 Animator，`onFrame`（UI 线程）每帧排空队列，按 `scope` 丢弃 `seq < 当前 seq` 的过期结果，再写 `@State`。这样**所有 @State 变更都发生在 UI 线程**，规避跨线程写状态的不确定性。
- **降级**：若 Animator 常驻影响功耗，可改为「仅在有事在途时创建 Animator，队列排空后 `cancel()`」——接口（`submit(scope, work)` / `onResult(scope, seq, result)`）不变。

### 对接口设计的要求

1. `submit(scope: String, work: () -> T)` 携带 `scope` 与递增 `seq`；
2. 后台只做计算与结果入队，**不触碰 UI 状态**；
3. 投递与丢弃在 UI 线程滴答内完成，保证新结果覆盖旧结果；
4. `@State` 只在 UI 线程更新。

> 该结论已能支撑 `ui/tasks.cj` 的接口设计（D4）。跨线程直接写 `@State` 的行为不作为依赖项；M3 落地时以本设计的「UI 线程排空」为唯一正确路径。

## 3. Spike S2：长列表能力 {#long-list}

### 结论

- `LazyForEach<T>(dataSource: IDataSource<T>, itemGenerator, keyGenerator?)` 与 `IDataSource<T>` / `DataChangeListener` 在仓颉 ArkUI 中**可用**（`ohos.arkui.component.lazy_for_each.cj.d`），与 ArkTS 的 `LazyForEach + 数据源` 等价。
- 因此 D5 **采用懒加载主路径**，无需退化为 200 行固定窗口分页。键列表/树的数据源按页（SCAN 游标）追加，`onDataAdd` 增量刷新，构建阶段不展开全量键。
- 现有 `entry_view.cj` 键列表使用 `ForEach` 全量渲染，十万键会一次性构建全部子节点，是 M4 必须替换的点。

### 待真机量化（留给 M4）

懒加载的帧率与内存需在十万键真实数据下测量（任务 5.1）。本 Spike 只确认能力存在与选型方向；具体数字以 M4 真机走查为准，若出现掉帧再启用窗口化。

## 4. ArkTS 版面板能力对照表

图例：`✔` 已实现/可用；`◐` 部分实现（基础版）；`✘` 缺失；里程碑列为 cjapp 补齐归属。

### 4.1 外壳与导航

| 能力项 | ArkTS | cjapp M2 | 里程碑 |
| --- | --- | --- | --- |
| 五入口导航（连接/键/终端/订阅/设置） | ✔ | ✔（窄屏底部 dock / 宽屏左侧 rail） | M3 |
| 单栏/双栏/三栏断点布局 | ✔（Breakpoints/ShellNav） | ✘（固定 rail+内容） | M3 |
| 顶部胶囊（库/状态/主题）与底部 dock | ✔（ShellParts） | ◐（状态胶囊 + 主题按钮 + 底部 dock；库选择与库胶囊待补） | M3/M6 |
| 键盘弹出、安全区、手势区避让 | ✔（`setWindowSystemBarProperties` 透明系统栏） | ◐（键盘弹起输入框不被遮挡；状态栏/手势条留白按 `window.getWindowAvoidArea` 补；系统导航条底色无法透明，见遗留项） | M3 |

### 4.2 连接

| 能力项 | ArkTS | cjapp 现状 | 里程碑 |
| --- | --- | --- | --- |
| 建连/断开/DB 切换/PING | ✔ | ✔（后台任务 + vsync 回投） | M3 |
| Standalone/Sentinel/Cluster/TLS 四拓扑 | ✔（Router/CangjieSession） | ✔（代码，待 4.3 真机四拓扑） | M3 |
| 实例概览（INFO 摘要） | ✔（ServerPane） | ✔ | M3 |
| 连接文件夹树（增删改移/排序） | ✔（ConnGroup） | ✔ | M3 |
| 凭据加密（HUKS AES-GCM，别名 `redis_easy.cred.<ref>`） | ✔（Asset Store） | ✔（待真机密码重连验收） | M3 |
| 配置导入导出（不含密码） | ✔（ProfileTransfer） | ✔ | M3 |
| 旧 `reddy_ui/conn.profiles` 迁移 | n/a | ✔ | M3 |
| 自动重连与状态提示 | ✔ | ◐（单次退避自动重连 + 手动重连） | M3 |

### 4.3 键

| 能力项 | ArkTS | cjapp 现状 | 里程碑 |
| --- | --- | --- | --- |
| SCAN 分页与「加载更多」 | ✔ | ✔（KeyListModel 去重/游标） | M4 |
| 键树（前缀折叠） | ✔（KeyTree/KeyTreeEngine） | ✔（engine key_tree 列表/树双模式） | M4 |
| 过滤/搜索 | ✔（KeyListModel/keyFilter） | ✔（本地子串 + 通配符转 SCAN MATCH） | M4 |
| 类型着色与基础预览 | ✔ | ◐（预览有类型，列表未着色） | M4 |
| 十万键长列表（LazyForEach） | ✔ | ◐（KeyListModel + ForEach，待 LazyForEach 实测） | M4 |
| 复制键名 | ✔ | ✘ | M4 |

### 4.4 值

| 能力项 | ArkTS | cjapp 现状 | 里程碑 |
| --- | --- | --- | --- |
| 类型化预览 | ✔（ValuePane） | ✔（FormatController 探测链 + 原始字节） | M4 |
| 多视图（文本/JSON/十六进制/Base64/压缩） | ✔（format/*） | ✔（视图切换仅本地重渲染） | M4 |
| 编辑写回与只读拦截 | ✔（ValueEdit/ValueWriter） | ✔（字符串整值写回；只读本地拦截不发命令；写后自动刷新） | M4 |
| 结构化单元格查看/编辑 | ✔（CellFormat/ValueOverlay） | ◐（结构化行已展示，未做单元格编辑） | M4 |
| 大值分页与截断规模标注 | ✔（Limits） | ✔（4KB 探测 / 64KB 展示 / 64MB 硬上限，含「加载全部」） | M4 |

### 4.5 终端

| 能力项 | ArkTS | cjapp 现状 | 里程碑 |
| --- | --- | --- | --- |
| 命令行执行与引号解析 | ✔ | ✔（`consoleRun` + `splitCommand`） | M5 |
| 历史持久化 | ✔ | ◐（`reddy_ui/cmd.history`，上限 40） | M5（改 settings 同源） |
| 命令补全与自定义快捷命令 | ✔（ConsoleShortcuts/registry） | ✔（命令/键名前缀补全 + 快捷命令统计持久化） | M5 |
| 行模型（耗时/着色） | ✔（ConsoleLine/ConsoleModel） | ✔（kind 着色 + indent + 耗时行） | M5 |
| 错误行与连接错误区分 | ✔ | ◐（服务端错误已分类；连接异常统一为 err） | M5 |

### 4.6 订阅/流

| 能力项 | ArkTS | cjapp 现状 | 里程碑 |
| --- | --- | --- | --- |
| 频道订阅/取消/按频道过滤 | ✔（PubSubModel） | ✔（精确/模式订阅、取消、频道+内容过滤） | M5 |
| 上限淘汰/未读计数/暂停展示 | ✔ | ✔（200 条 FIFO 淘汰、暂停计数） | M5 |
| 发布与回执 | ✔ | ✔（PUBLISH + Top5 回执 + 送达数/时间） | M5 |
| 断线重连恢复订阅 | ✔ | ✔（hostkit 订阅看门狗重建 + 订阅集合重放 + 消息日志保留） | M5 |
| Stream 条目/加载更多/XADD | ✔（StreamModel） | ✔（key 列表、XRANGE 时间线、加载更多去重、XADD） | M5 |

### 4.7 服务器

| 能力项 | ArkTS | cjapp 现状 | 里程碑 |
| --- | --- | --- | --- |
| 概览指标卡 | ✔（ServerPane） | ✔（连接页 INFO 概览 + 手动刷新） | M6 |
| 指标趋势 | ✔（ServerTrend） | ✔（30 次内存采样 sparkline） | M6 |
| keyspace / cluster 节点 | ✔ | ✔（非空 DB 计数 + `CLUSTER NODES` 节点/主节点数） | M6 |

### 4.8 诊断

| 能力项 | ArkTS | cjapp 现状 | 里程碑 |
| --- | --- | --- | --- |
| 协议/数据/格式化端到端自检 | ✔（DiagPane/DataSelfCheck/FormatSelfCheck/CangjieProbe） | ✔（格式自检 + 数据自检，设置页内运行） | M6 |
| 自检报告复制 | ✔ | ✘（暂只展示） | M6 |

### 4.9 设置

| 能力项 | ArkTS | cjapp 现状 | 里程碑 |
| --- | --- | --- | --- |
| 主题模式（深/浅/跟随系统） | ✔（ThemeStore/ThemeMode） | ✔（token 即时切换 + 跟随系统 @StorageProp，模拟器验收） | M6 |
| 字体缩放 | ✔（FontScale） | ✔（`fsz()` 全局倍率，改设置即时重排） | M6 |
| 显示偏好（时间/二进制/字节阈值） | ✔ | ◐（时间/二进制已持久化；阈值已接 FormatLimits，值渲染偏好待接） | M6 |
| 刷新间隔（非法回落） | ✔（RefreshInterval） | ✔（`parseRefreshSeconds` 校验 + 定时 INFO 刷新） | M6 |
| 只读/危险操作确认 | ✔（CommandGuard/SettingsModel） | ✔（只读拦截 + `needsConfirm` 二次执行确认） | M6 |
| 握姿/运动开关 | ✔（GripStore/motion） | ✘ | M6（可选） |
| 日志页与上限淘汰 | ✔（LogView/LogCenter） | ✔（LogBuffer 400 条 FIFO，设置页展示/清空） | M6 |
| 反馈与关于 | ✔（IssueService） | ✔（issues 列表/过滤/失败原因 + 版本与架构说明） | M6 |

### 4.10 持久化与数据

| 能力项 | ArkTS | cjapp M2 | 里程碑 |
| --- | --- | --- | --- |
| `redis_easy_connections/profiles.v1` 文档格式 | ✔ | ✔（引擎 parse/stringify） | M3 |
| `redis_easy_settings/settings.v1` | ✔ | ✘ | M6 |
| 凭据别名与回滚保留 | ✔（Asset） | ✔（HUKS 密钥 + `cred.<ref>` 密文，旧 profiles 保留） | M3 |
| 损坏数据降级为空配置 | ✔ | ✔（profiles/settings 损坏回落默认、保留原文件、连接页与日志提示） | M3/M6 |

## 5. 归属完整性自检

- 每个 ✘ / ◐ 项均已标注唯一里程碑（M3～M6）。
- 无「阻塞级」缺失：M2 连接页可用，键/终端基础可用；订阅/设置按占位如实标注。
- M7 只做构建产物与发布，不承接面板功能，故上表不含 M7 归属项。

## 6. 真机走查（M2 基线，任务 1.5）

- 设备：HUAWEI Mate 80 Pro Max（serial `5MT0225B19012059`）
- 安装：`powershell -File cjapp/tools/build.ps1 -Install -Device 5MT0225B19012059`
  - 签名：从本机 `cjapp/local.properties` 注入（`signing.*`），产物 `entry-default-signed.hap`；
  - 结果：`Smoke: PASS`，`com.nyaquqi.reddy/EntryAbility` 启动成功。
- 五入口切换实测（`devecocli ui layout` 逐面板核对）：

| 面板 | 实测 |
| --- | --- |
| 连接 | ✔ 状态「未连接」+ 地址/端口/DB/密码输入 + 连接/断开/应用 DB + 最近连接（`127.0.0.1:16379`） |
| 键 | ✔ 扫描输入 + 「扫描」按钮 + 「共 0 个键」 |
| 终端 | ✔ 命令输入 + 「执行」+ 「历史」 |
| 订阅/发布 | ✔ 占位如实显示「频道订阅与 Stream 消费组将在这里重建。」 |
| 设置 | ✔ 占位如实显示「主题、显示偏好与握姿开关将在这里重建。」 |

- 结论：「已实现」项（连接表单、键扫描壳、终端壳）无回归；订阅/设置为占位且如实标注。连接真实 Redis、键读取、命令执行等需要后端联动的项留待对应里程碑真机走查（M3～M5）。

## 7. 组 4 验收记录（M3 连接面板对等）

实现状态（代码完成，`devecocli build` arm64/x86 均通过）：

| 能力 | 状态 | 说明 |
| --- | --- | --- |
| 连接文件夹树 | ✔ | 新建/重命名/删除文件夹；条目「分组」移入；↑↓排序；▾/▸折叠（`conn.collapsed` 持久化） |
| 四拓扑 | ✔（代码） | 单机/哨兵/集群 + TLS（服务器名 + CA PEM）；`openSession`/`openSessionMode` |
| DB 切换与概览 | ✔ | 「应用 DB」重连切库；连接后 INFO/DBSIZE 概览 |
| 断线提示与重连 | ✔（手动） | 后台任务连接类异常标记「连接已断开」；「重连」复用当前表单+拓扑+TLS |
| 持久化 | ✔ | `redis_easy_connections/profiles.v1`（引擎 parse/stringify）；旧 `reddy_ui/conn.profiles` 只读迁移 |
| 导入导出 | ✔ | 导出到应用 files `reddy-profiles-export.json`；导入校验后覆盖 v1 |
| 凭据加密（HUKS） | ✔（代码） | AES-256-GCM，密钥别名 `redis_easy.cred.<ref>`；密文存 `redis_easy_connections/cred.<ref>`，不写入 `profiles.v1` 与导出文件；空密码等价删除 |
| 键列表 / 树 / 过滤 | ✔（代码） | `KeyListModel` 去重分页；`buildKeyIndex`/`flattenIndex`/`accordionToggle` 列表/树双模式；本地子串过滤，含通配符才转 `SCAN MATCH` |

未验证 / 环境限制：
- 哨兵(26379)/集群(7001)实连：本机集群仅单节点、哨兵 master 地址为 127.0.0.1，模拟器需 hdc rport 端口映射，暂未做运行时四拓扑走查（属 4.7/真机）。
- 自动重连状态机（断线后自动退避重试）已接入单次 1.5s 退避，尚无多轮指数退避。
- 截图对照需同尺寸 ArkTS 基线，另安排。
- HUKS 密码重连需真机首次输入密码后重启验证；当前构建与启动已通过。
## 8. 模拟器样式对齐（2026-12-22）

本轮不依赖真机，在 Mate 80 Pro Max 模拟器（x86_64，127.0.0.1:5555）完成：

- 修复 9 个 UI 源文件的中文乱码/BOM（根因与自检命令见 `build-issues.md`），构建从「卡 15 分钟失败」恢复为 ~10 秒。
- 外壳重做：48/52vp 顶栏（品牌标 + 标题 + 状态胶囊 + 主题按钮）、窄屏底部导航胶囊、宽屏保留左侧 rail；页面底色/卡片/分隔线全部走 `ThemeTokens`。
- 连接页改为「列表优先」：空态 + “新建连接” 按钮；`+ 连接` 进入表单，连接成功后回到列表；表单宽度自适应，不再横向溢出。
- 主题/字号：`applyThemeMode(mode, systemDark)` + `fsz()` 全局面板字号；`themeVersion` 变化时按 key 重建 UI 树，解决全局 token 非响应式导致只换 glyph 不换色的问题。
- 设置项接线：字节阈值 → `ValueViewer.setLimits` → `FormatLimits`；危险命令 → `needsConfirm` 二次执行确认；集群概览补节点统计。
- 构建配置：`abiFilters` 临时加入 `x86_64` 供模拟器；发布单架构仍留给 8.1/8.2。

仍未对齐（需后续）：系统导航条底色透明化、库选择胶囊、键列表类型着色与复制、结构化单元格编辑、自检报告复制（Cangjie SDK 暂无 pasteboard）。

#### 包体积与冷启动基线（2026-12-22，M7-8.4）

包体积（`tools/build.ps1 -Abi ...` 产出的签名包，未做资源压缩对比）：

| 产物 | 大小 | 说明 |
| --- | --- | --- |
| cjapp arm64-v8a（发布用） | 33.75 MB | 纯仓颉：libs 33.32 MB + resources 0.06 MB |
| cjapp x86_64（仅开发用） | 34.44 MB | 同上，供模拟器 |
| cjapp all（双架构） | 68.09 MB | 仅供开发，不发布 |
| ArkTS `entry` 基线 | 56.90 MB | libs 52.74 MB + ets 3.52 MB |

arm64 包比 ArkTS 版小 23.15 MB（-40.7%）。cjapp 侧 libs 构成：`libredis_sdk` 10.43、`libcangjie-std-ast` 9.35、`libohos_app_cangjie_entry` 5.98、`libhyperion` 4.05、`libreddy_engine` 2.53 MB。

冷启动（口径：`CANGJIE-RUNTIME: Cangjie runtime started` → `ReddyCJ: first frame`，debug 包、x86_64 模拟器 Mate 80 Pro Max）：

| 轮次 | 耗时 |
| --- | --- |
| 1 | 630 ms |
| 2 | 567 ms |
| 3 | 556 ms |

复现：
```powershell
hdc shell aa force-stop com.nyaquqi.reddy; hdc shell aa start -a EntryAbility -b com.nyaquqi.reddy
hdc shell "hilog -x | grep -E 'Cangjie runtime started|ReddyCJ: first frame' | tail -2"
```
该口径不含进程 fork/appspawn 段（约 0.1–0.2 s）。arm64 真机冷启动与 ArkTS 版同口径对比待补：ArkTS `entry` 只有 arm64 库，x86_64 模拟器上跑不起来（见上一节）。

arm64 真机冷启动（2026-12-22，HUAWEI Mate 80 Pro Max / HarmonyOS 7.0.0，arm64 签名包，口径同上）：

| 轮次 | 耗时 |
| --- | --- |
| 1 | 453 ms |
| 2 | 361 ms |
| 3 | 387 ms |

中位 387 ms，比 x86_64 模拟器（567 ms）快约 180 ms。真机首次冷启动首帧前窗口内容区是透明的（能透视到下层应用），疑与 `startWindow` 背景配置相关，已记入遗留项。


#### 产物校验（2026-12-22，M7-8.3）

```powershell
# 1) 解包看有没有 ArkTS 字节码/页面
Copy-Item build\out\arm64-v8a\entry-default-signed.hap $env:TEMP\x.zip
Expand-Archive $env:TEMP\x.zip $env:TEMP\xhap -Force
Get-ChildItem $env:TEMP\xhap -Recurse -Filter *.abc      # 应为空
Get-ChildItem $env:TEMP\xhap -Recurse -Directory -Filter ets   # 应为空
Get-Content $env:TEMP\xhap\resources\base\profile\main_pages.json  # 为 {}

# 2) 启动日志按 pid 过滤，应只有 Cangjie runtime
hdc shell "hilog -x | grep -E 'ArkTS|abc|jsEngine|EcmaVM' | grep <pid>"   # 应为空
```

结论：包内无 `.abc`、无 `ets/`，`module.json` 的 `srcEntry` 是 `ohos_app_cangjie_entry.MainAbility`，启动日志只有 `CANGJIE-RUNTIME: Cangjie runtime started`。
唯一残留是 `libohos_app_cangjie_entry.so` 的 `DT_NEEDED` 里有 `libohos.ark_interop(.helper).so`——`ohos.arkui.component.common`、`custom_component`、`state_management`、甚至 `ui_ability` 的声明都引用它，属于当前 SDK 的 ArkUI FFI 面，业务代码没有使用 `JSContext`，运行期也不启动 JS 引擎。


#### 主题 token 与对照基线（2026-12-22，M3-3.5）

- `reddy_ui_core/theme_tokens.cj` 的深/浅两套 token 与 ArkTS `resources/{base,dark}/element/color.json` 逐项一致（bgPage/bgRail/bgSurface/border/text×3/accent/accentWash/success/warn/danger）；`resolveTokens(mode, systemDark)` 复用引擎 `resolveDark`，界面侧只有 `applyThemeMode` 一个入口。
- 旧 `entry/src/main/cangjie/theme.cj`（只写死深色）已删除：它让状态色、终端行色在浅色主题下不跟随。
- 坑：外层 `Column` 的 `backgroundColor(UI_TOKENS.bgPage)` 只在首帧求值，切深色后底部会留一条浅色带；色块必须挂在随 `themeVersion` 重建的节点上。
- **对照基线受限**：ArkTS `entry` 的 `libohos_app_cangjie_entry.so` 只打 arm64-v8a，x86_64 模拟器上启动即报 `does not provide an export name 'cjSettingsEmpty'`（加载到退出后残留的 cjapp .so）。因此「同尺寸截图对照」必须在 arm64 真机上做，模拟器只能对照 cjapp 自身深浅两套。


#### 键盘 / 安全区 / 手势区（2026-12-22，M3-3.4）

实现：`entry/src/main/cangjie/window_avoid.cj` + `entry_view.cj` 外壳。

- 窗口切 `setWindowLayoutFullScreen(true)`，页面根节点 `expandSafeArea(System|Cutout, Top|Bottom)` 铺满整屏；
- 启动时读 `window.getWindowAvoidArea(TypeSystem/TypeNavigationIndicator)`，px→vp 后存模块级数值：
  顶栏前补一条状态栏高度的底色条，底部导航胶囊下留出手势条高度（`8 + insetBottom`），多栏布局在列表末尾补同高度留白，保证列表可滚到底；
- 订阅 `window.on(KeyboardHeightChange)`：键盘弹起时把底部留白清零。键盘避让本身走系统默认 RESIZE，实测（模拟器 Mate 80 Pro Max）密码框聚焦后输入框完整位于键盘上方、表单可继续滚动。

两个实测坑（写在这里避免二次踩）：

1. `window.setWindowSystemBarProperties(...)` 在模拟器上直接 SIGSEGV（`FFiOHOSWindowSetWindowSystemBarProperties` 里 `std::string::assign(nullptr)`），**不要调用**；`setWindowBackgroundColor` 对系统导航条无效。因此系统导航条底色跟随系统深浅色：应用深色 + 系统浅色时，手势条区域会留一条浅色带（ArkTS 版靠系统栏透明解决，仓颉 SDK 目前无可用通道）。
2. 窗口回调与 `aboutToAppear` 里写 `@State` 不会驱动 `ForEach` 条目重建，读 `@StorageProp` 也拿不到窗口层写入的值；避让高度改为「模块级数值 + 构建时读」（`currentInsetTop()`），因为避让高度在窗口生命周期内稳定。需要随键盘变化的结构（例如隐藏 dock）应改用属性而非 `if` 分支。

#### 双侧同尺寸截图基线（2026-12-22）

参考截图入库：`docs/reference/arkts/` 与 `docs/reference/cjapp/`，各 8 张（4 个一级页 × 深浅两套，1320×2848）。

抓图条件：ArkTS 版 `entry/build-profile.json5` 的 `cangjieOptions.abiFilters` 临时加 `x86_64` 后可在模拟器运行（之前只有 arm64，起不来），装了 cjapp 的机器需先 `devecocli run --uninstall` 再装参考版，两张图同一台设备、同一分辨率，可直接叠图比对。

首次比对（连接页，light）得到 4 处差异：

| 区域 | 差异 | 严重度 |
| --- | --- | --- |
| 顶栏 | 品牌图形：ArkTS 是兔子图标，cjapp 是圆角方块里的字母 R | medium |
| 顶栏 | 状态胶囊：ArkTS 灰底、定宽；cjapp 白底、明显更宽 | medium |
| 顶栏 | 主题按钮：ArkTS 空心圆环；cjapp 实心半圆 | medium |
| 底部导航 | ArkTS 4 项（连接/终端/订阅/设置）线性图标；cjapp 5 项（多「键」）且图标完全不同 | high |

另：ArkTS 设置页是「左侧竖排分区栏（外观/常规/诊断/日志/反馈/关于）+ 卡片分组 + 竖排 REDDY 水印」，cjapp 是单列滚动，结构差异大。以上差异项统一移交「UI 一致性」提案处理，本提案只保留功能验收。
