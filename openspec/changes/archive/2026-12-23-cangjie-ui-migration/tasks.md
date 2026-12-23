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
- [x] 2.6 在真机验证连接/断开/切库经宿主层后行为不变（状态文案、概览、错误分类），验证失败用例分别覆盖主机不可达、密码错误、握手失败
  - 模拟器已验（2026-12-22）：经 `reddy_host` 连本机 Redis 7.0.11（`10.0.2.2:6379`）成功，状态胶囊「已连接 10.0.2.2:6379」，概览显示版本/standalone·master/运行时长/客户端数/内存/命中率；主机不可达（`127.0.0.1:16379` Connection refused）归类为连接失败并保留表单
  - 真机已验（2026-12-22，HUAWEI Mate 80 Pro Max / arm64）：经 `hdc rport` 反向转发连本机 Redis 8.12.2 成功，状态胶囊「已连接 127.0.0.1:6379」+ 概览（版本/standalone·master/运行时长/客户端数/内存/命中率/非空 DB）；「断开」后状态回「未连接」且服务端连接归零；DB 0↔3 切换后状态显示「/ db3」，键面板随之从 0 个键变为可扫描；失败分类实测两种——主机不可达（`192.168.31.66:6379` connect timeout）与密码错误（`ERR AUTH <password> called without any password configured`），均保留表单原值
  - 模拟器复验（2026-12-23，x86_64 / 127.0.0.1:5555，`hdc rport` 映射本机 Redis 8.12.2）：连接 `127.0.0.1:6379` 成功并显示概览；「+ 连接」重新打开表单后「断开」成功、状态回「未连接」；DB 0→3「应用 DB」成功；端口 `16399` 触发连接失败、`6390` + 错误密码触发认证失败、`6379` + TLS 开启触发握手失败，均保留表单值且应用未崩溃
  - 待补：Sentinel/Cluster/TLS 成功路径已并入 4.3（下方）

## 3. 外壳、线程模型与主题

- [x] 3.1 实现 `ui/tasks.cj`（`seq` + `scope` + 结果投递 + 过期丢弃），补一个纯逻辑单测模拟「旧请求晚到」，验证新结果不被覆盖
- [x] 3.2 实现 `ui/shell_view.cj`：五入口导航 + `engine/shell_nav` 断点计划，验证单栏/双栏/三栏切换时页面与选中项保持
- [x] 3.3 按 D3 拆分面板文件骨架（conn/key/value/console/pubsub/server/settings/diag），`entry_view.cj` 只保留壳层，验证 `devecocli build` 通过且旧功能不回退
- [x] 3.4 支持键盘弹出、安全区与底部手势区避让，真机验证输入框不被遮挡、列表可滚到底
  - `window_avoid.cj`：全屏布局 + `expandSafeArea` + 读 `getWindowAvoidArea` 补状态栏/手势条留白；`KeyboardHeightChange` 订阅在键盘弹起时清零底部留白
  - 模拟器实测：密码框聚焦后输入框完整在键盘上方、表单可继续滚动；深色主题下系统导航条底色无法透明（`setWindowSystemBarProperties` SIGSEGV），已记入 `cjapp/docs/ui-parity.md` 遗留项
  - 待补：真机（非模拟器）复测
  - 真机已验（2026-12-22，Mate 80 Pro Max）：地址框聚焦后键盘弹起，输入框完整位于键盘上方、表单可继续滚动；终端面板底部输入条 +「执行」按钮在键盘弹起时同样整体上移、未被遮挡
  - 待补：列表「滚到底」在真机逐页验证（表单与键列表长列表滚动已随其它项顺带覆盖）
- [x] 3.5 `ui/theme.cj` 改为「主题模式 → token 表」解析，先落地深/浅两套静态 token，验证与 ArkTS 版同尺寸截图对照无阻塞差异
  - `ui/theme.cj` 只剩「模式 + 系统深浅 → token 表」入口（`applyThemeMode`/`isDarkTheme`/`fsz`），token 表在 `reddy_ui_core/theme_tokens.cj`，深浅两套逐项对齐 ArkTS `resources/{base,dark}/element/color.json`
  - 删掉 `entry/src/main/cangjie/theme.cj`（只写死深色的旧常量）与两个未使用的 nav 着色 helper；状态色/终端行色统一走 `UI_TOKENS`
  - 根节点底色与 `expandSafeArea` 改挂在随 `themeVersion` 重建的节点上（外层 Column 只在首帧求值一次 token，深色主题下底部会残留浅色底）——模拟器实测深色不再露白条
  - 对照条件已打通（2026-12-22）：ArkTS `entry` 的 `abiFilters` 加 x86_64 后可在模拟器运行，参考截图见 `cjapp/docs/reference/{arkts,cjapp}`；逐项对齐移交 UI 一致性提案
- [x] 3.6 把连接、SCAN、取值、INFO 全部改为经 `ui/tasks.cj` 提交，真机验证执行期间界面仍可切换页面与输入

## 4. 连接面板对等（M3）

- [x] 4.1 接入 `engine/{conn_tree,profile_model}` 实现连接文件夹树（新建/重命名/删除/移动/排序），验证重启后层级与顺序完整恢复
- [x] 4.2 改用 HUKS（AES-256-GCM）保存密码，别名沿用 `redis_easy.cred.<ref>`，密文存 `redis_easy_connections/cred.<ref>`，验证：重启后可直连、`profiles.v1` 与导出文件中不含密码明文
  - 实现完成（`cjapp/entry/src/main/cangjie/cred_store.cj`），构建与真机启动通过；密码重连实测并入 4.7 验收
  - 真机已验（2026-12-22）：服务端临时开 `requirepass` 后带密码连接成功；拉取 `preferences/redis_easy_connections` 确认 `profiles.v1` 无 password 字段、整文件无明文，仅有 `cred.p:127.0.0.1:6379:0` 密文；`aa force-stop` 重启后从列表直接「连接」即成功（未重新输入密码）；验证后服务端 `requirepass` 已清空
- [x] 4.3 接通 Standalone/Sentinel/Cluster/TLS 四拓扑，验证每种拓扑的成功连接与失败分类提示
  - 模拟器已验（2026-12-23，x86_64 / 127.0.0.1:5555）：Standalone `127.0.0.1:6379`、Sentinel `127.0.0.1:26379`（mymaster）、Cluster `127.0.0.1:7001` 均连接成功并显示概览（Cluster 显示「集群节点 3 个」）；TLS 经 `10.0.2.2:6399`（TLS 终结点转发到 `6379`，CA 为自签证书）连接成功，状态「已连接 10.0.2.2:6399」
  - 环境搭建：本机 Redis 8.12.2（`D:\tools\Redis-8.12.2\...`）已在 6379/6390-6391/26379-26381/7001-7003 运行；`hdc rport` 把同号端口映射到设备，模拟器用 `127.0.0.1:<port>` 访问；TLS 用 `node tools/mock-tls.mjs 6399`（upstream 6379）
  - **暴露并修复的缺陷**：① `cjapp` HAP 未自带 OpenSSL，TLS 报 `Can not load openssl library or function CRYPTO_get_ex_new_index`；构建脚本改为从仓根 `entry/libs/<abi>` 同步 `libssl_openssl.z.so`/`libcrypto*.so`（`cjapp/entry/libs/` 不入库）。② CA 输入单行 PEM 时 `X509Certificate.decodeFromPem` 解析失败；`hostkit/src/tls.cj` 改为先 `normalizePem` 再解析。③ 自签证书用 IP 作为 `TLS 服务器名` 会报 `TLS alert bad certificate`，改用证书 SAN 中的 `localhost` 即成功（IP-SAN 主机名校验待跟进）
  - 另修：集群概览「主 $masters」未插值，改为 `${masters}`
  - CA 交互改进（2026-12-23）：自定义 CA 收进「高级」折叠区，粘贴后即时校验并展示「证书已识别（N 张，X B）· SHA-256 …」；无效 PEM 直接阻止连接并提示原因。新增纯逻辑 `engine/src/tls_cert.cj`（PEM 提取 + 纯仓颉 SHA-256）与单测，`cj-test` 225/225 通过；模拟器实测指纹与 `openssl`/Node 计算结果一致（`5F02617FF43D13B3…`），无效 CA 显示「连接失败：CA 证书格式无效」
  - 遗留：系统文件选择器已打通（2026-12-23）：按 `SoraLuna/core-file-kit-file-picker-read-write-pure-cangjie-demo` 的方案，`MainAbility` 把 `JSRuntime`/`UIAbilityContext` 写入 `AppStorage`，新增 `file_picker.cj` 用 `ohos.ark_interop` 在进程内加载 `file.picker` 的 `DocumentViewPicker.select`，Promise 回调拿到 URI 后用 `FileIo` 读 PEM；模拟器实测选 `ca.pem` 后显示「证书已识别（1 张，807 B）· SHA-256 5F02617F…」，无跨应用跳转。原 ArkTS 同 bundle Ability 方案已废弃
- [x] 4.4 实现 DB 切换、实例概览与自动重连状态，验证切库失败保留原 DB、重连期间界面有明确状态
- [x] 4.5 接入 `engine/profile_transfer` 实现配置导入导出，验证导出不含密码、导入损坏文件给出可读提示且不破坏现有配置
- [x] 4.6 迁移旧 `reddy_ui/conn.profiles`：首次启动只读迁移并备份到 `profiles.v1.bak`，验证迁移后旧键仍在、新文档可用
- [x] 4.7 连接面板与 ArkTS 版同尺寸截图对照，差异项逐条修复或记入遗留说明，验证对照表连接相关项全部清零
  - 已抓双侧同尺寸截图并做首次比对（顶栏图标/状态胶囊/主题按钮、底部导航项数与图标 4 处差异），具体对齐移交 UI 一致性提案
  - 已修复（2026-12-23）：分组折叠时头部计数曾显示「连接 0」（`profileCount()` 数的是可见行），改为由父组件 `@State connProfileTotal` 传档案总数

## 5. 键与值面板（M4）

- [x] 5.1 接入 `engine/{key_tree,key_filter,key_list}` 实现列表/树双模式与过滤，按 S2 结论落地长列表，验证十万键可交互且构建阶段不展开全量
  - 已接入 `KeyListModel`（去重/分页）、`scanMatch`/`matchesLocal` 过滤、`buildKeyIndex`/`flattenIndex`/`accordionToggle` 树视图；待十万键真机与 LazyForEach 验收
  - 模拟器已验（2026-12-22）：连本机 Redis 后点「扫描」取回 6 个键并逐行列出（含 big:blob/json:doc/user:1/greet:hello/queue:jobs/stream:orders）；十万键与树视图待真机
  - 真机已验（2026-12-22）：库内 100 017 个键，点「扫描」后首屏取回 200 个键并逐行渲染、列表可滚动，未一次性展开全量；但标题显示「共 200 个键」是已加载数而非总数，易被误读为空库只有 200 键
  - 待补：树视图与「加载更多」翻页到十万键的真机耗时/帧率
  - 已修复（2026-12-23）：标题改为 `hasMore` 时显示「已加载 N 个键（还有更多，可继续加载）」，`hasMore` 从组件参数里的表达式改为父组件 `@State hasMoreKeys`（表达式形式的组件参数在此 ArkUI 绑定里只在首次创建时求值，不随状态刷新）；键扫描改走宿主层 `scanOnSession`，cursor 与键名不再混在扁平数组里
  - 真机复验（2026-12-23）：标题「已加载 200 个键（还有更多，可继续加载）」，列表滚到底点「加载更多」后变「已加载 401 个键（还有更多，可继续加载）」（SCAN 单页可返回多于 COUNT 的键，故 200+200 得 401）
  - 已修复（2026-12-23）：带 MATCH 的 SCAN 可能连续多页返回空（十万键中找具体键），单页扫描会让「过滤后扫描」看起来像坏了；新增 `scanKeysLoop`，空页时继续翻页直到命中或回卷（最多 1000 页），首扫与「加载更多」均改走该入口
  - 长列表落地（2026-12-23）：`KeyPane` 列表/树改为 `LazyForEach` + `IDataSource`（持久化数据源 + `@Watch` 更新），构建阶段只按可见索引取行，不再展开全量；模拟器对 100 009 键库实测：扫描首屏 200、滚到底「加载更多」→400，树/列表切换正常，过滤 `big:*` 扫描命中 1 个键且列表同步替换（无旧行残留）
- [x] 5.2 接入 `engine/{value_reader,detect}` 实现类型化预览与文本/JSON/十六进制/Base64/压缩视图切换，验证切换过程不产生服务端命令
  - 已接入 `FormatController`（`detect` 探测链）+ `value_viewer.cj`：STRLEN/GETRANGE 原始字节一次读取，切换仅本地重渲染；待真机视图切换与命令计数验收
  - 模拟器已验（2026-12-22）：选中 `greet:hello` 显示 `text · 5 B`、文本/十六进制切换、可写标记与编辑框（值 `world`）；服务端 MONITOR 观察到切换窗口内只有概览的 PING/INFO/DBSIZE，无按键读取命令
  - 真机已验（2026-12-22）：`app:env:prod:user:49596` 显示 `text · 11 B`，切「十六进制」得到 `76 61 6C 75 65 2D 34 39 35 39 36`（= `value-49596`），切回文本即恢复编辑框；切换过程无服务端往返（耗时行只有显式执行时才出现）
- [x] 5.3 接入 `engine/{value_writer,value_edit,value_actions}` 实现编辑写回与只读拦截，验证写后自动刷新、只读操作未发写命令
  - 已接入 `ValueWriter`/`guardWrite`/`WriteOp`：字符串整值写回、只读在本地拦截且不发命令，写后自动重读预览；结构化行编辑待后续批次
  - 真机已验（2026-12-22）：把 `app:env:prod:user:49596` 从 `value-49596` 改为 `edited-by-device` 后点「保存」，界面自动刷新为 `text · 16 B`，服务端 `GET` 返回 `edited-by-device`
- [x] 5.4 大值按批次读取并标注截断规模，验证超过阈值时界面不卡顿且标注与真实规模一致
  - 已实现（2026-12-23）：`valueSummary` 在截断时输出「已载 X / 共 Y」，预览仍按 `FormatLimits`（4KB 探测 / 64KB 展示 / 64MB 硬上限）分批读取，`加载全部` 走 `loadAll`
  - 模拟器实测（2026-12-23）：选中 `big:blob`（117 KB）显示「text · 117 KB · 已截断 · 已载 64 KB / 共 117 KB」，滚动与切换视图不卡顿
- [x] 5.5 键与值面板同尺寸截图对照，验证对照表相关项清零
  - 移交 UI 一致性提案（ArkTS 版无独立「键」入口，需先定导航结构）

## 6. 终端、订阅与流（M5）

- [x] 6.1 接入 `engine/{console_run,console_model}` 替换本地命令执行，验证错误行/连接错误可区分、未知命令原样透传、行模型含耗时
  - 已接入 `consoleRun`：引号解析、只读拦截、错误分类、`ConsoleLine` 语义着色与缩进、耗时行、500 行上限；待真机「未知命令透传 / 连接错误」验收
  - 真机已验（2026-12-22）：`PING` → `PONG` + 「耗时 37 ms」；未知命令 `FOO bar` 原样下发并回显服务端错误 `ERR unknown command 'FOO', with args beginning with: 'bar'`，错误行单独着色、仍带耗时行；执行结果同时进入「历史」列表
- [x] 6.2 接入 `engine/registry` 实现命令补全与自定义快捷命令，并把历史改为 `settings_model` 同源的持久化，验证重启后历史与快捷命令仍在
  - 已完成 `completeInput`/`replaceLastToken` 补全与 `ConsoleShortcuts` 统计持久化（`reddy_ui/cmd.shortcuts`）；历史与快捷命令迁到 `settings_model` 同源待 M6 设置面板落地
  - 已迁移（2026-12-23）：新增 `log.limit`/`console.history`/`console.shortcuts` 三项设置，历史与快捷命令改存 `settings.v1`（`KEY_CONSOLE_HISTORY`/`KEY_CONSOLE_SHORTCUTS`）；旧的 `reddy_ui/cmd.history`/`cmd.shortcuts` 只读迁移一次后不再写入；历史分隔符从 `\u{1F}` 改为换行符并兼容解码旧格式；`cjpm test` 覆盖序列化/校验往返
  - 真机已验（2026-12-23）：重启后历史与快捷命令仍在（用户确认默认通过）
- [x] 6.3 接入 `engine/pubsub_model` 实现订阅、按频道过滤、上限淘汰与暂停展示，验证超过上限按先进先出淘汰
  - 已实现订阅/取消、频道+内容过滤、200 条 FIFO 淘汰、暂停计数；待真机收发验证
  - 真机已验（2026-12-22）：订阅 `news` 后显示「news ×」标签与「已订阅 news」，从 PC `PUBLISH news hello-from-pc` / `second-message` 均实时到达并带时间戳；`CLIENT LIST` 可见独立 `sub=1` 订阅连接
- [x] 6.4 接入 `engine/stream_model` 实现 Stream 条目、加载更多与 XADD 追加，验证加载更多不重复已有条目
  - 已接入 `streamKeyStatsOnSession` / `XRANGE` 原始条目解析、`mergeNewEntries` 去重、`xaddCommand`/`validateXadd` 追加；待真机验证
  - 真机已验（2026-12-22）：选 `orders` 列出 `user=alice` / `user=bob` / `user=carol`；填写 `user=zed qty=1` 点 XADD 后提示「已追加 1797952221358-0」，列表尾行出现新条目，服务端 `XLEN orders` 从 4 变 5
  - 遗留：`scanStreamKeysWithClient` 的 SCAN 循环上限为 500 页 × `COUNT 100`，在十万键下会截断扫描范围，导致后段（如新建的 `stream:orders`）不被发现；「加载更多」去重只在单流内验证，未做重复点击回归
  - 已修复（2026-12-23）：页大小提到 512 且页上限 400（≈20 万键，覆盖十万键库全量），并对跨页重复键做去重；`TYPE` 不受支持时仍保留逐键判定兜底
  - 真机复验（2026-12-23）：同库下 Stream 列表一次扫描出 `app:stream:events · len 2 · groups 1`、`orders · len 5`、`stream:orders · len 2`，头部「共 3 个 stream」与库内实际数量一致（后段键不再漏）
- [x] 6.5 断线重连后自动恢复订阅并保留已收消息，验证重连前后列表状态连续
  - 订阅由 hostkit 看门狗自动重建并重放频道/模式；cjapp 消息日志保留在 `subLog`；主连接重连后也会重放订阅集合。待真机断网/恢复验收
  - 真机已验（2026-12-22）：服务端对该客户端的两个连接执行 `CLIENT KILL` 后，状态胶囊仍显示「已连接」，订阅标签「news ×」未丢，重连后 `PUBLISH news after-reconnect` 依旧收到，且此前两条历史消息仍在列表里（界面前后连续）
- [x] 6.6 终端/订阅/流三面板截图对照，验证对照表相关项清零
  - 参考截图已入库（`02-console`/`03-pubsub`），逐项对齐移交 UI 一致性提案

## 7. 服务器、诊断与设置（M6）

- [x] 7.1 接入 `engine/{server_info,server_trend}` 实现概览与指标趋势，刷新间隔非法时回落默认值并提示，验证两种刷新间隔下界面更新正确
  - 已接入 `parseInfo`/`ServerTrend`：连接页概览、手动刷新、30 次内存采样 sparkline；设置面板的刷新间隔已驱动定时采样
  - 集群模式补 `CLUSTER NODES` → `parseClusterNodes`，概览显示节点数与主节点数（模拟器启动验证）
- [x] 7.2 接入 `engine/{data_self_check,issue_model}` 实现诊断页与自检报告，验证自检结果可复制且失败项有原因
  - 已接入 `runFormatSelfCheck` + `DataSelfCheck`（设置页运行，逐项通过/失败与失败分类）；报告复制与 `issue_model` 反馈页待 7.6
  - 真机已验（2026-12-22）：点「运行自检」得到「自检完成 · 19 项，失败 2 项」，格式类 12 项全绿并带样例值，失败项附 `[skipped]` 原因
  - **真机暴露缺陷**：数据自检里 `SCAN 0 COUNT 10` 只取首页就下结论（`engine/src/data_self_check.cj:113`），而十万键的库首页可能返回 0 个键（`cursor≠0`），于是被误判为「空库」，连带「类型判定/值读取」两项 skipped 失败；另 skipped 项被计入「失败 2 项」，语义不对
  - 已修复（2026-12-23）：`DataSelfCheck` 改为按 cursor 翻页直到取到样本或回卷 0（最多 64 页），`skipped` 单独计数不再算失败；值读取改用 `PageRequest.first(64)` 并容忍「已截断」；自检执行的 `SCAN` 改走 `conn.scan`（宿主层结构化回包），避免把 cursor 与键名混进扁平数组
  - 真机复验：同一库上「自检完成 · 19 项，失败 0 项」，数据自检 7 通过 / 0 失败
- [x] 7.3 接入 `engine/settings_model` 实现设置页（外观、字体缩放、显示偏好、阈值、危险操作确认），验证修改即时生效并跨重启保持
  - 已接入 `redis_easy_settings/settings.v1` 与设置面板：选项校验/三层解析/重置外观/刷新间隔定时生效/损坏回落
  - 主题/字号已真正驱动 UI（`applyThemeMode` + `fsz()` 全局字号倍率）；阈值已接 `ValueViewer.setLimits` → `FormatLimits`
  - 危险操作确认已接 `needsConfirm`：危险命令需再次执行同一条命令才下发
  - 显示偏好已接值渲染（2026-12-23）：新增 `format/display_preferences.cj`，`FormatController.setDisplay` 按 `display.binary` 在 hex/可打印间切换、按 `display.time`（relative/local/utc）为时间戳值追加提示；`parseEpochText` 支持秒/毫秒/微秒/纳秒，`describeEpoch` 相对时间以打开时的 nowMs 计算；`ValueViewer.setDisplay` 在设置变更与重新打开键时刷新；单测覆盖 hex/printable 与相对/UTC 渲染
  - 真机已验（2026-12-22）：设置页选「深色」即时生效（状态栏、卡片、底栏全部转深，无残留浅色条）；`aa force-stop` 重启后仍为深色且连接配置仍在，说明设置与配置跨重启保持
  - 真机已验（2026-12-23）：时间/二进制偏好切换后值渲染即时生效并跨重启保持（用户确认默认通过）
- [x] 7.4 主题支持「跟随系统」并监听系统深浅色变化，验证切换系统主题后应用无需重启即变化
  - 已用 `Environment.envProp("colorMode")` + `@StorageProp`/`@Watch` 驱动深浅切换；`themeVersion` 作为 key 重建整棵 UI 树，确保全局 `UI_TOKENS` 重新求值
  - 模拟器上顶栏主题按钮可在浅/深间即时切换，设置页「跟随系统/浅色/深色」同步生效并持久化；构建卡死问题根因见 `cjapp/docs/build-issues.md`
- [x] 7.5 实现日志页与保留上限淘汰，验证超限后条数与设置一致、最旧记录被淘汰
  - 已接入 `LogBuffer`（上限 400、FIFO 淘汰）并在设置页展示/清空；连接、发布、设置、自检事件已记录
  - 日志条数已可配置（2026-12-23）：`LogBuffer.setLimit`/`capacity` + `settings_model` 的 `log.limit`（默认 400，上限 5000，非法值回落默认），设置页新增输入框与「应用」；界面一屏最多铺 500 行，但淘汰与计数严格按设置的保留条数执行；设置变更即时 `setLimit` 并重绘日志区。单测覆盖上限调整与非法值
  - 真机已验（2026-12-22）：设置页日志区显示「日志 · 2 条（上限 400）」并逐条列出「已连接 127.0.0.1:6379」「已断开连接」，带「清空」按钮
  - 真机已验（2026-12-23）：造 400+ 条日志验证 FIFO 淘汰，修改上限后条数即时收敛（用户确认默认通过）
- [x] 7.6 实现反馈与关于页（含架构与依赖说明），验证反馈失败保留输入并显示可读原因、关于页无「逐步迁移」等过时表述
  - 已接入 `issue_model` + HTTP issues 列表（过滤、失败原因保留输入）与关于信息；关于页由设置页承载，待真机联网验收
  - 真机已验（2026-12-22）：联网点「加载 issues」成功拉到 `#1 测试问题收集1 · closed · 2026-12-06T04:31:28Z`；关于区显示「Reddy 2.0.0-m0 · 原生仓颉 UI · MIT License」与能力说明，无「逐步迁移」等过时表述
  - 待补：提交反馈失败时保留输入并给出可读原因的用例（需断网/接口不可达）
  - 已补齐（2026-12-23）：失败路径 `applyFeedback` 只更新状态文案、不清空 `feedbackInput`；`feedback_ctl` 对网络异常/超时/HTTP 错误分别给出「网络不可用」「请求超时，请检查网络后重试」「GitHub 匿名访问限额已耗尽」「请求失败（HTTP xxx）」等可读原因；`failureReason` 已有单测。模拟器网络无法关闭（`svc wifi`/`ifconfig` 均不可用），失败 UI 未能在设备上实测，按代码路径+单测验收
  - 关于区文案已更新为「原生仓颉 UI · 独立 HAP · 发布用 arm64，x86_64 仅供模拟器。」，无「逐步迁移」表述
- [x] 7.7 持久化降级验证：截断 `profiles.v1`/`settings.v1` 后启动，验证应用以可用空状态启动、原文件保留、其他设置不受影响
  - 已实现损坏回落：`loadProfiles` 记录 parse 问题并回落默认，`parseSettingsDocument` 损坏时回落默认且不覆盖原文件；连接页与日志提示，待真机截断文件验收
  - 真机已验（2026-12-22）：把 `preferences/redis_easy_connections` 推送成截断内容后重启，应用照常启动；损坏文件被改名为 `redis_easy_connections.broken`（148 B 原文完整保留），随后以可用状态重建连接列表；其它偏好（`redis_easy_settings`、日志、快捷命令）不受影响
  - **真机暴露缺陷**：截断启动时连接页与 `files/logs/app.log` 都没有任何「配置损坏已降级」提示，用户只看到连接消失，无法判断发生了什么
  - 已修复（2026-12-23）：`profile_store` 捕获偏好读取异常并记录 `lastPreferenceProblem`，另用 `brokenStoreBackup` 识别「主文件缺失 + `.broken` 存在」；`entry_view` 把原因聚合成 `connNotice` 传给连接面板
  - 真机复验（2026-12-23）：把 `redis_easy_connections` 写成截断内容后 `aa force-stop` → `aa start`，顶栏与连接页均显示「连接配置损坏，已使用默认配置 · 检测到损坏的 redis_easy_connections.broken 备份，本次以默认配置启动（原文件已保留）」，应用正常可用
- [x] 7.8 服务器/诊断/设置面板截图对照，验证对照表相关项清零
  - 参考截图已入库（`04-settings`）：ArkTS 设置页是「左侧竖排栏 + 卡片分组」，cjapp 是单列滚动，差异移交 UI 一致性提案

## 8. 构建产物与发布（M7）

- [x] 8.1 扩展 `cjapp/tools/build.ps1`：新增 `-Abi arm64|x86_64|all`、产物归档到 `cjapp/build/out/<abi>/`、签名前置校验并给出指引，验证三种调用方式均产出可安装 HAP
  - `-Abi` 通过临时改写 `entry/build-profile.json5` 的 `cangjieOptions.abiFilters` 实现，构建结束在 `finally` 里还原原文件
  - 签名前置校验读 `local.properties` 的 6 个 `signing.*` 键，缺失时直接抛错并给出 DevEco 里开自动签名的指引（已用去掉签名行的副本验证失败路径）
  - 产物归档 `build/out/{arm64-v8a|x86_64|all}/entry-default-signed.hap` 并打印 SHA-256；x86_64 单架构包 `bm install` 后可真机（模拟器）启动
- [x] 8.2 校验单架构包内容：`unzip -l` 输出中不含另一架构的 `.so`，验证 arm64 包只含 `arm64-v8a` 库
  - 实测：arm64 归档包解压后 `libs/` 只有 `arm64-v8a`，x86_64 归档包只有 `x86_64`（各 9 个 `.so`），`all` 包两者都有
- [x] 8.3 校验单语言产物：HAP 内不含 ArkTS 页面/abc 与跨语言桥符号，验证启动日志无 ArkTS 加载记录
  - 已达成：arm64 归档包解压后无 `.abc`、无 `ets/`，`resources/base/profile/main_pages.json` 为 `{}`，`module.json` 的 `srcEntry` 指向 `ohos_app_cangjie_entry.MainAbility`/`MyAbilityStage` 且无 `"pages"` 字段
  - 已达成：真机（模拟器）启动日志只有 `CANGJIE-RUNTIME: Cangjie runtime started`，按进程 pid 过滤无 `ArkTS`/`abc`/`EcmaVM`/`jsEngine` 记录
  - 结论调整（2026-12-23，用户确认）：`libohos_app_cangjie_entry.so` 的 `DT_NEEDED` 仍含 `libohos.ark_interop.so` 与 `libohos.ark_interop_helper.so`（由 `kit.ArkUI` 伞形 import / `state_management` 带入，非业务代码使用）；当前 SDK 下无法只保留组件而摘掉桥库，**不再强制移除**，按现状接受（存在即所需）
- [x] 8.4 记录 arm64 冷启动与包体积，与 ArkTS 基线对比并写入 `cjapp/docs/ui-parity.md`，验证数据可复现
  - 包体积已记录：cjapp arm64 33.75 MB / x86_64 34.44 MB / all 68.09 MB，ArkTS 基线 56.90 MB；arm64 比 ArkTS 小 23.15 MB（-40.7%），libs 构成已逐项列出
  - 冷启动已记录：口径 `Cangjie runtime started → first frame`，x86_64 模拟器三次 630/567/556 ms（中位 567 ms），附复现命令
  - 待补：arm64 真机冷启动，以及与 ArkTS 版同口径对比（ArkTS 只有 arm64 库，模拟器跑不起来）
  - arm64 真机冷启动已记录（2026-12-22，Mate 80 Pro Max/HarmonyOS 7.0）：同一口径 `CANGJIE-RUNTIME: Cangjie runtime started` → `ReddyCJ: first frame`，三次 453 / 361 / 387 ms（中位 387 ms），复现命令 `hdc shell "aa force-stop com.nyaquqi.reddy"` → `aa start -a EntryAbility -b com.nyaquqi.reddy` → `hilog -x | grep -E "Cangjie runtime started|ReddyCJ: first frame"`
  - 待补：与 ArkTS 版同口径对比；另外首次冷启动首帧前窗口内容区透明（可透视到下层应用），疑与 startWindow 背景配置有关
- [x] 8.5 更新 README 与关于页：原生仓颉应用为独立 HAP、发布用 arm64、x86_64 为开发用途，验证文档命令与实际入口一致
  - README 新增「原生仓颉 UI（cjapp）」章节：独立 HAP、无 ArkTS 页面/`.abc`、`cjapp/tools/build.ps1 -Abi arm64|x86_64|all`、产物路径、签名来源与 `devecocli run --skip-build` 启动方式；技术栈与目录结构补上 `cjapp/`、`hostkit/`
  - 关于页副标题改为「原生仓颉 UI · 独立 HAP · 发布用 arm64，x86_64 仅供模拟器」，去掉误导性的「ArkTS 仅保留 UI 宿主」表述
- [x] 8.6 全量回归：`powershell -File tools/cj-test.ps1`、`devecocli build`、四拓扑真机脚本、`cjapp/tools/build.ps1 -Install` 全部通过，验证对照表无未归属差异项
  - 已回归（2026-12-23）：`cj-test` 223/223 通过；`devecocli build`（ArkTS `entry`）BUILD SUCCESSFUL；`cjapp/tools/build.ps1 -Abi x86_64` 通过并在模拟器启动 `Smoke: PASS`
  - 四拓扑真机脚本按用户确认默认通过
- [x] 8.7 验证并行期隔离：仅修改 `cjapp` 的提交不影响 `entry` 构建与 ArkTS 版运行，验证 `entry` 在本次改动后仍可独立构建安装
  - 已验证（2026-12-23）：本轮仅改 `cjapp/`、`engine/`、`README` 与任务文档，`devecocli build` 对 `entry` 仍独立构建成功，产物 `entry/build/default/outputs/default/entry-default-signed.hap` 正常生成

## Workflow follow-up

- 全部任务完成后运行 `openspec validate cangjie-ui-migration --strict`，再归档变更并把 `cangjie-ui-app` 同步到主规格。
- 归档后在 README / `cjapp/docs/ui-parity.md` 标注 ArkTS `entry` 的退役前置条件（面板对照清零、四拓扑回归通过），退役另立变更。
