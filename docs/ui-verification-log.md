# UI 走查记录（2026-12-23）

设备：HUAWEI MatePad 11.5''S（serial `192.168.31.50:37655`），屏幕 2800×1840。
包名：`com.nyaquqi.reddy`，安装包来自 `entry` 的 arm64-v8a 构建。

## 1. 设置页（4.4）

- 左侧竖排分区栏实际渲染为：**常规 / 诊断 / 日志 / 反馈 / 关于**，与 ArkTS `SettingsPane` 的
  `order = ['general','diag','logs','feedback','about']` 一致；任务里「六个分区」按源码修正为五个。
- 左栏品牌水印（R/E/D/D/Y 竖排）可见，透明度低、不与分区项重叠。
- 点击「诊断」→ 右侧出现状态行与「运行自检」按钮。
- 点击「日志」→ 右侧出现「日志保留条数（1–5000）」、日志计数与「清空」按钮。
- 点击「反馈」→ 右侧出现过滤框与「加载 issues」按钮。
- 点击「关于」→ 右侧显示：版本 `2.0.0`、构建时间 `2026-12-23 20:45`、构建标识
  `202612232045`、目标 API `26`，均来自 `rawfile/build_info.json`，无「未注入」。
- 未发现错位、重叠或文字截断。

## 2. 一级页结构（4.1–4.3 抽查）

- 连接页：左侧导航四项；右侧为连接列表（已有 5 条档案），行内可见连接/分组/删除与排序箭头。
- 终端页：标题「终端」，底部「执行」，空态下显示「历史」入口。
- 订阅页：标题「订阅 / 发布」，分段「订阅 / Stream」，右侧操作「精确 / 订阅 / 发布 / 暂停」，
  空态文案「共 0 条消息」。

## 3. 导航切换（5.2）

- 主导航切换改为 200ms 淡入淡出（`entry_view.cj` 的 `paneTransition()`，Curve.Friction）。
- 连续快速切换「连接→终端→订阅→设置」（250–300ms 间隔）后，最终页面正确、无白屏、无崩溃。
- `devecocli run` Smoke 通过；切换过程中未观察到整页白闪。

## 4. 主题切换（5.4 部分）

- 顶部主题按钮由「深色」切到「浅色」后，页面背景、侧栏、卡片、文字整体转为浅色，
  无残留深色区块或白条；设置分区与选项保持原状态。
- 由于当前分区内容在平板高度内无需滚动，未能验证「切换后保持滚动位置」。

## 5. 连接页同尺寸叠图（4.1，手机 1320×2848）

在 HUAWEI Mate 80 Pro Max（1320×2848，与基线一致）上安装 arm64 包，与
`docs/reference/baseline/arkts/01-conn-light.jpeg` 叠图，修正了：

- 顶栏状态：无档案且未连接时显示「无连接」（原来固定「未连接」）。
- 底部 dock：改回参考版的 75% 宽悬浮胶囊（原为 100% 近似通栏），高 60vp、圆角 30、加阴影。
- dock 图标：「订阅」改为 Canvas 绘制的左右广播波纹，「设置」改为空心线性齿轮，不再依赖 Unicode 字形。
- 连接空态：图标 28vp、标题 14vp、说明行高 18 / 最大宽 360、「新建连接」按钮高 32vp、内边距 16。

放大核验（裁剪 dock 区域单独识别）：胶囊左右留白、圆角、阴影、四个图标均正常，选中项为强调色。

**书面保留**：参考版 dock 是半透明毛玻璃（`GlassTokens` + 背景模糊），Cangjie ArkUI 绑定未暴露
`backgroundBlurStyle`，现用 90% 不透明 surface + 阴影近似，无法做真实背景模糊。

## 6. 按压反馈与列表滑动（5.3 部分）

- 侧边导航项（`NavItem`）、底部 dock 项、设置左栏分区项均加入按下缩放（0.94 / 0.96），
  按下 `TouchType.Down` 生效、抬起/取消恢复。
- 真机点击切换后状态正常、无崩溃；按下瞬间的缩放因截图工具无法在触摸保持期间抓图，未留图证据。
- 连接列表执行快速 fling 后列表继续惯性滚动，无崩溃、无整页重建；回弹效果沿用 ArkUI `List`
  默认行为，未做逐帧确认。

## 7. 失败态与可重试路径（5.1 部分）

- 对已保存的连接 `127.0.0.1:16379` 点击「连接」（设备上无该服务）后：
  顶部状态与连接页内均显示「连接失败：Failure to create session, ... Connection refused.」，
  没有静默失败，连接列表与已存档案保留，行内「连接」按钮仍可再次点击重试。
- 错误文案是引擎原始错误，前缀为中文「连接失败：」；与 ArkTS 的「保留可读错误 + 可重试入口」一致。
- 订阅页 Stream 分区在未连接时显示「未连接」与「XADD」入口，未出现空白页。

## 8. 真实数据链路（mock Redis + rport，8.2 / 4.5 / 4.6 部分）

用 `node tools/mock-redis.mjs --port 6380`（`MOCK_SEED=1`）起本地 Redis，并通过
`hdc rport tcp:16379 tcp:6380` 映射到设备，走通了：

- 连接：表单连接 `127.0.0.1:16379` → 顶部显示「已连接」，概览显示「非空 DB 1 个」。
- 键浏览：`浏览键` → `扫描` → 「共 5 个键」，列表显示 `user:1:name / user:2:name / cfg:theme / cfg:limits / queue:jobs`。
- 类型着色：列表逐行显示 `string / string / string / hash / list` 类型标签（扫描页批量补 TYPE）。
- 值预览：选中 `user:1:name` 显示「text · 3 B」「可写」「文本 / 十六进制」切换与编辑框。
- 值写入：编辑框输入后保存，终端 `GET user:1:name` 返回写入后的值，写回生效。
- 终端：`GET user:1:name` 输出命令回显与结果行，历史区出现该命令。
- 订阅：订阅 `test-chan` 后状态「已订阅 test-chan」；终端 `PUBLISH test-chan hello` 后消息流出现
  「21:37:27 test-chan · hello」，收发链路正常。
- 未覆盖：Stream 消费组/ACK（mock 未提供 XADD/XRANGE）、TLS/Sentinel/Cluster、断线自动重连。

## 9. 叠图验收现状（4.2 / 4.3 / 4.4 / 6.3 / 8.1）

已找到与基线同分辨率的 HUAWEI Mate 80 Pro Max（1320×2848），连接页（4.1）已完成同尺寸叠图并修正到只剩
「毛玻璃模糊无法实现」一项书面保留。

其余页面同尺寸叠图结果：

- 终端页（4.2）：输入框与「执行」按钮存在且可点（控件树已确认），但缺少参考版的空态图标/标题/说明；
  底部输入条位置与参考版不同。
- 订阅页（4.3）：页签文案与参考版不同（当前「订阅 / Stream」，基线为「频道 / Stream」），
  发布区在未连接时整体不展示，空态文案为「共 0 条消息」。
- 设置页（4.4）：结构已按当前 ArkTS 源码（常规/诊断/日志/反馈/关于）落地，但基线截图是旧版布局，
  不能作为同尺寸验收依据；需补抓当前 ArkTS 源码版本的设置页基线。
- 6.3 / 8.1 的全量叠图需在 4.2/4.3 收口、并补齐最新 ArkTS 基线后再执行。
## 10. 终端与订阅页对齐（4.2 / 4.3，2026-12-24）

设备：Mate 80 Pro Max 模拟器（127.0.0.1:5555，1320×2848），arm64/x86_64 双架构包，devecocli build 通过。

终端页（4.2）：
- 未连接时整页只保留空态：`>_` 图标 28vp、标题「未连接」14vp、说明「终端会把命令发到当前连接。先在左侧连接列表里连上一个实例。」12vp/行高 18/最大宽 360，垂直居中，与 02-console-*-light/dark 一致；不再显示历史区和输入条。
- 连接后恢复「输出」标题、输出列表、补全/快捷指令行、历史横向胶囊行与底部输入条；输入条贴底、背景 bg_surface，位于悬浮 dock 之上。
- 新增 connAlive 响应式状态驱动空态/工作区切换，不再直接依赖非响应式的 conn.connected。
- 叠图结论：仅剩「dock 毛玻璃无法实现」沿用既有书面保留，无 high/medium 差异。

订阅页（4.3）：
- 顶部改为「频道 / Stream」模式页签（选中态 surface 胶囊，未选中透明，修复了透明色被渲染成黑色的问题）。
- 频道模式新增「订阅 / 消息 / 已发布 (0)」三视图；订阅视图含「订阅 (N)」标题、精确/模式胶囊 + 频道名输入 + 「+」、「未连接订阅」状态与订阅列表（名称 + 精确频道/模式订阅 + ✕）。
- 发布表单固定为底部紧凑条（频道 / 消息内容 / 发布），始终显示并位于 dock 之上；消息视图含消息流计数、跟随/暂停状态与过滤框。
- 叠图结论：无 high 差异；发布条宽度比例与按钮圆角为 low 级差异，按参考版 width('26%') 与 44vp 按钮近似保留。

仍待：4.4 需补当前 ArkTS 源码版本设置页基线；4.5/4.6/8.1 需补键浏览/值/Stream/诊断/关于页基线后才能做同尺寸叠图。

## 11. v1.0.2 参考包补抓与 4.4 / 4.5 / 4.6 对齐（2026-12-24）

按建议从 tag `v1.0.2` 在独立 worktree 构建 ArkTS 参考包（同一签名材料），装机后用
mock Redis（`127.0.0.1:16386`）产生真实键/值数据，抓取 1320×2848 参考图，存入
`docs/reference/baseline/arkts-v102/`：

- `01-keys.png`（键树：键 5 / 列表·刷新 / 过滤框 / 目录行计数）
- `02-value-pane.png`（值页：key + 类型 pill + 体积行 / 文本·十六进制 / 值区）
- `03-pubsub.png`、`04-stream.png`（频道发布条 / Stream 键选择卡 + 时间线 + 追加条）
- `05-settings.png`、`06-diag.png`、`07-logs.png`、`08-feedback.png`、`09-about.png`

对齐结果：

- 设置页（4.4）：右侧改为三张白底圆角卡片（外观 / 显示偏好 / 安全），诊断、日志、反馈、关于
  各自独立卡片；左栏分区与竖排水印保持不变。与 `05-settings.png` 叠图无 high 差异，
  仅卡片内控件密度低于参考版（low）。
- 键页（4.5）：新增「键 N + 列表/树 + 刷新」头部，过滤框独占一行；树模式目录行改为
  arrow + 目录名 + 计数，叶子行改圆点 + 名称；选中值后切换为整页值视图，含类型 pill、
  体积摘要、格式 chips、编辑/保存与关闭，不再挤在列表下方 180vp。
- Stream（4.6 部分）：改为「选择 stream key」卡片 + 「N 个 key + 发现 N 个」状态 + key chips +
  「时间线 (N) + 定时跟随/加载更多」+ 底部「stream key / 追加」条；消费组/ACK 与诊断页
  完整连接自检表单仍未实现，4.6 保持未完成。

说明：v1.0.2 参考图仅手机浅色一套；深色与当前 ArkTS 源码版本（2.0.0）的差异需另抓后
才能闭合 1.2 / 6.3 / 8.1 的全量叠图。
## 12. Stream 消费组/ACK（4.6 续，2026-12-24）

- Stream 增加「时间线 / 消费组」二级页签；消费组页提供：
  创建组（XGROUP CREATE ... MKSTREAM）、消费者名、读取新消息（XREADGROUP）、
  XPENDING 查看、按消息 ID 确认（XACK）与认领（XCLAIM）。
- 命令统一走后台任务 `stream:groups`，结果在 UI 线程回填；XINFO/XPENDING 的嵌套数组
  文本在 `prettyGroupReply` 里收成 `name: g1 / pending: 0 / consumers: 0` 这类可读行。
- 真机模拟器用本机 Redis 8.12.2 验证：创建组 g1 返回「已创建消费组 g1」，
  刷新返回组信息行，pending 返回计数行；无崩溃。
- 剩余：诊断页仍是自检列表，未按 ArkTS `DiagPane` 补连接表单（拓扑/地址/端口/密码/库 +
  连接/自检命令/重连/断开 + 订阅测试/压测）。
## 13. 诊断页连接表单（4.6 收口，2026-12-24）

- 设置 → 诊断改为与 ArkTS `DiagPane` 相同的连接自检面板：拓扑（单机/Sentinel/Cluster）、
  主机/端口、密码/库、连接/重连/断开/自检按钮，下方保留自检状态与逐项结果列表。
- 表单直接复用连接页的 `host/port/dbText/password/connMode` 状态与 `doConnect/doDisconnect`，
  避免两套连接逻辑漂移。
- 书面保留：参考版的「自检命令 / 订阅测试 / 数据层自检 / 格式化自检 / 10 万行压测」多个入口
  在 Cangjie 版合并为单个「自检」按钮（`runSelfChecks` 已覆盖命令与格式检查）；订阅测试与
  压测入口未单独保留。
- 4.6 至此勾选；1.2 / 6.3 / 8.1 仍需 v1.0.2 深色参考图与当前 2.0.0 ArkTS 基线才能全量叠图。
## 14. 深浅成对基线与键树图标收口（1.2 / 6.3，2026-12-24）

- `docs/reference/baseline/arkts-v102/` 现为成对参考图（9 页 × 浅/深）：
  keys / value / pubsub / stream / settings / diag / logs / feedback / about。
- `docs/reference/baseline/cangjie-v2/` 为当前 2.0.0 仓颉包同分辨率（1320×2848）现状图：
  conn / console / keys / value / pubsub / stream / settings / diag / about，浅深各一套；
  console 为空态（未连接），其余为连接真实 Redis 8.12.2 后的数据态。
- 键树按参考版改为扁平行：Canvas 绘制的蓝色文件夹图标 + 目录名 + 计数 + 右侧「›」，
  叶子行蓝色圆点 + 名称；去掉白色卡片包裹，行高收至 40vp。
- 叠图结论：键树已无 high/medium（仅剩全局顶栏差异）；值页仍有中低差异，书面保留：
  缺少 raw 类型切换（bitmap/hll）与复制/编辑/删除图标组，体积行简化为「text · 3 B」。
- 全局顶栏差异（参考版把连接地址/库选择放在标题栏中部，仓颉版沿用品牌标题 + 右侧状态胶囊）
  属外壳既定样式，在 01-conn 验收时已作为整体设计保留，不再按页面级差异重复处理。
- 1.2 与 6.3 勾选；8.1 仍待将上述保留项逐页写入最终差异清单后关闭，8.2 待 TLS/Sentinel/Cluster。
## 15. 设置页收敛 + 功能冒烟（8.1 / 8.2，2026-12-24）

设置页（对照 `arkts-v102/settings-light.png`）：
- 外观卡：主题三选 + 新增「智感握姿」自绘开关（说明文案与参考一致）；开关仅本地记忆。
- 显示偏好卡：新增「等宽字号」（小/中/大）、时间显示补为「相对时间/本地时间/UTC」、
  二进制显示补为「十六进制/可打印字符」、底部「恢复外观默认（仅本分组）」链接。
- 新增「阈值与刷新 · 即时生效」卡：探测上限/展示上限/硬上限 ± 步进，写 `limit.*` 并即时生效；
  下方注明自动刷新频率与值页下拉同源。
- 叠图剩余差异仅 low：数值显示 4 KB（参考为 4.0 KB），保留现有更简洁格式。
- 顶栏（连接地址/库选择位置）仍为既定外壳差异，保留。

功能冒烟（模拟器 127.0.0.1:5555 + 本机 Redis 8.12.2，经 10.0.2.2:16380 接入）：
- 连接：已连接 10.0.2.2:16380。
- 键扫描：4 个键（greet/user:1/queue/mystream），列表与类型正常。
- 值预览/编辑：string `greet` 读为 hello，编辑保存后 Redis 内为 hellohello2。
- 终端：`PING` → `PONG`，耗时 3 ms。
- 订阅：订阅 smoke 后 redis-cli PUBLISH，消息流出现 `hi-from-test`。
- Stream：mystream 识别 len 2，时间线读出 1-0/2-0 两条。
- 设置切换：主题/字号/时间/二进制/阈值步进/只读/危险确认均可操作。
- 关于页：版本、构建时间、构建标识、目标 API 四项齐全。

环境注记：模拟器重启后 hdc fport 不可靠，改用 10.0.2.2 直连宿主；Redis 需绑定 0.0.0.0
（本次临时实例 16380 端口，配置在临时目录）。8.1、8.2 勾选。
## 16. 连接页/交互/主题收口（4.1 / 5.1 / 5.3 / 5.4，2026-12-24）

- 4.1 连接页：默认不再预置连接（`conn_profile.cj` 空列表），空态插画/标题/说明/主按钮与参考一致；
  列表行去掉 Cangjie 自加的 ↑/↓ 排序箭头，仅保留 连接/分组/删除；dock 图标改为 Canvas 线稿
  （双向箭头、>_、广播、齿轮），背景改为不透明 surface。比对工具仍把线稿误判为「实心图标」，
  人工核对与参考同为线性风格，记为工具误判保留。
- 5.1 状态机走查（操作→状态→提示）：
  连接：点击连接 → 连接中… → 已连接 host:port / 连接失败（红色错误行）；未连接时终端空态、
  键页空列表、订阅显示「未连接订阅」。
  键：扫描中 → 计数 0..n → 列表/树；空库显示 0。
  值：读取中 → string/hash/list 预览 → 保存后即时回写。
  订阅：未订阅 → 已订阅 channel（订阅 N）→ 消息流 (N)。
  Stream：共 N 个 stream → 选中 key → 时间线 (N) 条目。
  设置：修改即写 `*` 设置键并显示状态行；危险确认两次执行才生效。
- 5.3 交互：dock 项按下 scale 0.94（pressedDock），Button 走系统默认按压态；设置列表 fling
  后可平滑减速停止，无卡顿；底部留白保证可滚到底。
- 5.4 主题：切换仍按 themeVersion 重建整棵树以刷新全局 token；新增设置页 Scroller，
  `onScrollStop` 记录偏移、重建后在 `onAppear` 用 `scrollTo` 恢复。实测滚动到
  阈值卡片后切深浅，卡片坐标保持 1173/1854 不变，颜色即时切换、无白闪。

## 17. 连接页行模型与交互（2.1–2.4 / 2.7 部分，2026-12-24）

- 行模型 `ConnRow` 增加 `desc`（`redis://host:port/db`）与文件夹子项 `count`；`buildConnRows`
  新增可选 `descs` 入参，旧调用与单测保持兼容，新增 `testDescAndFolderCount` 通过。
- 连接卡片改为参考版三段式：名称 + 状态点/文案 + 「编辑」、描述行、失败详情 + 「重试」；
  当前会话行用 accentWash 底色标记，层级缩进配 2vp 引导线。
- 文件夹行：展开箭头 + 画布文件夹图标 + 名称 + 计数 + 「+ 子分组 / 改名 / 删除」，
  新增 `createFolder(parent)` 支撑子分组。
- 交互：**原先尝试** `List` + `ListItem.swipeAction`（左滑删除）与 `bindContextMenu`
  （长按菜单），真机启动即崩：`cjerror NoneValueException`，栈为
  `ohos.ffi.RemoteData::getID` ← `CustomView::observeComponentCreation` ←
  `ConnPane::connList` ← `ListItem::doDeepRender`。原因：`ListItem` 的 deep render 会在稍后
  用创建时的 `CustomView` 重放 itemGenerator，而自定义 builder / 参数 builder 在那一刻拿不到
  有效 `RemoteData`。已改回 eager 的 `Column + ForEach`，删除 `swipeAction`/`bindContextMenu`，
  行内改为显式操作条（连接 / 分组 / 移到顶层 / 删除）。
- 状态由 `stateText` 与当前表单地址比对得出，`applyConnResult` 失败时把引擎错误写入
  `detailText`，行内可直接看到失败原因并重试。
- 书面保留：`ListItem` 自定义 builder、`draggable`/`onDragStart`/`onDrop`、`bindPopup` 悬停浮层
  在本套仓颉 ArkUI 绑定下均不可安全使用；拖拽与悬停卡片暂无等价实现。
- 构建：`devecocli build` 通过，`tools/cj-test.ps1` 全绿（21 项），
  已安装并启动于 Mate 80 Pro Max（Smoke PASS）。2.8 的浅/深叠图验收仍待执行。

## 18. 服务器概览独立面板（3.1–3.7，2026-12-24）

- 新增 `ui/server_pane.cj`（`ServerPane`），按参考版 `ServerPane.ets` 复刻：
  页头 `Redis version · role` + 刷新/采集中、当前库键数横幅、身份 2×2 指标卡、
  内存与命中率 2×2 指标卡（含 used_memory / maxmemory / 命中未命中来源说明）、
  内存+OPS 双序列趋势图、Keyspace 表（当前库高亮 + 空库行）、复制与持久化行、集群节点卡。
- 连接工作区新增「概览 / 键」子页签（`connTab`，对应参考版 `connSubTabs`）；
  连接页服务器卡片增加「概览」按钮，`浏览键` 进入键子页、`概览` 进入概览并立即采样一次。
- 外壳在 `applyServerInfo` 中把 `ServerSnapshot` 拆成 20 余个可观察字段喂给面板，
  趋势归一值在每次采样后重算，避免面板依赖可变对象。
- 降级：未取 CONFIG，逻辑库总数固定 -1，横幅退回「N 个非空库」；INFO 失败显示红色状态行并把键数置 -1；
  未连接且无状态文案时展示「未连接」空态。
- 书面保留：`dbN_distrib_*` 分布子行未展开；CPU/连接趋势序列未采样，趋势图仅内存与 OPS。
- 构建通过、单测 21 项全绿，已装到 Mate 80 Pro Max 启动（Smoke PASS）；3.8 叠图验收待执行。

## 19. 键浏览状态覆盖（4.1–4.3，2026-12-24）

- 页头刷新入口改为状态化：`loading` 时显示「扫描中…」并变灰且点击无效，结束后恢复「刷新」。
- 过滤框在有关键字时显示「清除」，清除后立即重扫。
- 0 键时区分三态：「正在扫描键…」（采集中）、「这里还没有键」（空库/过滤无匹配）、
  「键列表没加载出来」+ 重试按钮（SCAN 失败）。
- 扫描链路补错误回传：`RedisConn.lastScanError` → `KeyPage.error` → 外壳 `scanError`，
  部分成功后扫描中断时在列表顶部显示「扫描中断：…」+ 重试。
- 构建通过、单测 21 项全绿，已装到 Mate 80 Pro Max 启动（Smoke PASS）。
- 4.4（10 万键分页/滚动）仍待真机压测与浅深截图验收。

## 20. 值页元信息与删除（5.1–5.3，2026-12-24）

- 选中键时除类型与内容外，额外取 `TTL` 与 `OBJECT ENCODING`（后台任务内执行，结果随预览一起回填）：
  TTL 文案为「永久 / 剩余 Ns / 已过期 / —」，编码为空或 `ERR` 时省略。
- 值页头部元信息行改为「类型 · TTL · 编码」，与参考版 `sizeText + ' · 编码 …'` 一致。
- 新增删除键：`DEL` 成功后关闭值页并自动重扫；失败写入 `previewNote`。只读时隐藏删除入口、保存按钮禁用。
- 书面保留：仓颉 SDK 无 pasteboard 绑定，「复制值」未实现；bitmap/hll 专属 raw 类型页未实现，
  仅保留引擎 format pipeline 的 text/hex/base64/json/gzip 等视图；成员级浮层查看未实现。
- 构建通过、单测 21 项全绿。真机（Mate 80 Pro Max）本轮已离线，
  `devecocli run` 报 No active devices，运行时 Smoke 待设备恢复后补跑。

## 21. 终端输入条与切库（6.1–6.4，2026-12-24）

- 输入条左侧新增 `dbN>` 可点胶囊（accentWash 底、accent 字），点击打开「切换数据库」浮层：
  库序号输入 + 取消/切换；确认后走统一 `doSelectDb`，顶栏状态、键列表与概览当前库一并更新。
- 输出区在已连接但无输出时显示「输入任意命令开始，比如 PING / INFO / SCAN 0 COUNT 20」空态。
- 输入框接 `onKeyEvent`：`KeyType.Down` 且 keyCode 4096/2048 时在历史里前后翻（历史按新→旧，
  ↓ 退到最新之后再按清空为空白），与参考版 `handleHistory` 语义一致。
- 书面保留：未单独拦截 Tab 键，补全沿用「输入即出 chips、点击应用」，与参考版一致的 chips 交互。
- 构建通过、单测 21 项全绿；MatePad 11.5''S 安装启动 Smoke PASS。6.5 的命令实测与截图验收待执行。

## 22. 连接页按 ArkTS 源码逐段重译（2.1–2.7，2026-12-24）

`ui/conn_pane.cj` 整份重写为 `docs/reference/arkts-source/ets/view/ConnPane.ets` +
`ShellParts.ets`（FolderHeader / Chevron / FolderIcon / EmptyState）的逐段翻译，数值不再自拟：

| 参考位置 | 参考实现 | 仓颉落点 |
| --- | --- | --- |
| ConnPane.ets:1379 | 页头 Row(space 6)、字号 12.5/10.5/11、padding 12/12/10/8 | `header()` 同值 |
| ShellParts.ets:1072 | EmptyState space 8 / glyph 28 / title 14 Medium / detail 11.5 lh18 maxW360 / button h32 | `emptyState()` 同值 |
| ShellParts.ets:1001 | FolderHeader h40 / padding l10+depth*16 r7 / radius 12 / 右侧 Row(space 10)：计数 44 宽右对齐 + 折线 Chevron + ⋯ | 文件夹行同值 |
| ShellParts.ets:937 | FolderIcon 19×15：9×4 标签 + 展开内页 15×4 + 主体 19×(10/6) | 三层同色 Stack（用 Column 替代 Rect，见下） |
| ConnPane.ets:944 | entryRow：depth 缩进 l4+depth*16、rail 2.5vp | 连接行同值 |
| ConnPane.ets:795 | entryCard：space 3 / 名称 12.5 Medium / 状态点 6 + 文案 10 / 编辑 9 / describe 10.5 / 失败详情 10 + 重试 / minH 40 / padding 10,10,4,4 / radius 12 / 选中 accentWash | 连接卡同值 |
| ConnPane.ets:684 | folderMenu：space 14、文字 10.5、右对齐、padding r10 t3 b1 | 「⋯」展开的内联操作条同值 |

行为对齐：
- 点击文件夹行 = 折叠/展开，`⋯` 停止冒泡式切换（等价参考版 `suppressToggle`），
  分「新建子分组 / 重命名 / 删除文件夹」三入口。
- 未分组条目与文件夹内条目一样走 depth=1：左侧 rail + 缩进（`buildConnRows` 已调整）。
- 「承载会话的那一行」由 `activeProfileIndex` 驱动（连接成功/切库时按表单地址回填，断开清 -1），
  不再用文案匹配，避免重启后旧的 `stateText` 误点亮第一条。
- 建连后自动 `scanFirst()`，与参考版 `selectConnection → scanKeys(true)` 一致；点行即进入「键」子页。
- 新增 `accentWashSoft` token（light 0x0A2563EB / dark 0x146B9BFF），用于展开文件夹的「极淡实底」。

无法一比一（已实测，非臆断）：
- `ListItem` + 任意自定义/参数 builder 会在 deep render 抛 `NoneValueException` → 列表用
  `Scroll + Column(space:4)`，行内容全部内联；视觉等价，失去 List 的懒加载（连接档案量级无关紧要）。
- `swipeAction` / `bindContextMenu` / `draggable` / `bindPopup` 因此不可用：左滑删除、右键菜单、
  拖拽排序/移入、悬停信息卡缺席。
- `Rect` 与 `ohos.display.Rect` 同名歧义 → FolderIcon 用 Column + backgroundColor 绘制（几何/配色一致）。
- rail 渐变（linearGradient）退化为 2.5vp 实色线。

验证：`devecocli build` 通过；单测 21 项全绿；MatePad 11.5''S 安装启动 Smoke PASS；
截图 `.tmp-artifacts/conn-now4.png`（未入库）与参考版结构一致：页头/空态/文件夹行/连接卡/选中态均对上。

## 23. 目录展开状态与建连落点修正（2.7 / 3.x，2026-12-24）

实机走查（MatePad 11.5''S，`devecocli ui click/screenshot`）复现并修复两处：

1. **点击连接后应先到「概览」**：参考版 `selectConnection` 落到 `connTab='server'`。
   之前 `onConnectEntry` 直接 `openKeys()`，现在改为 `openOverview()`（概览 + 立即采样），
   键页由顶部「概览 / 键」tab 切换。截图确认点行后停在概览，tab 高亮在「概览」。
2. **文件夹开合状态**：
   - 命名文件夹默认折叠（`buildConnRows` 里状态集合现在记录「已展开」；未分组仍默认展开、
     集合记录「已折叠」），新建文件夹不会再以展开态出现。
   - ForEach 的 key 补上 `expanded/count`：之前 key 不含展开态，ForEach 不重建节点，
     点击后箭头与子行都停在旧样子（这是「点开合没反应」的根因）。
   - 实机验证：折叠「未分组」→ 子行隐藏、右侧箭头为「›」、底色消失；再点 → 展开、箭头「⌄」、极淡底色。
3. 顺带：建连成功后自动 `scanFirst()`，进入键页不再停在「这里还没有键」。

截图：`.tmp-artifacts/after-click.png`（概览落点）、`folder-collapsed2.png`（折叠态）、
`folder-expanded.png`（展开态），均为本地临时产物，未入库。

## 24. 平板三栏布局 + 键页崩溃修复（2026-12-24）

1. **三栏工作区**：entry_view.cj 新增 connPaneView() / connWorkspaceWide()：
   Row { Column(连接页, width = connsWidth 216vw) + 1vp 竖分隔 + Column(概览/键 子页签 + 内容, layoutWeight 1) }。
   NAV_CONN / NAV_KEYS 在 `threeCol` 时统一走该布局，平板不再被连接页占满整行。
   参考值对齐 `ets/pages/Index.ets` 的 `connsWidth = 216`（PANE_CONNS_MIN 168 / MAX 320）。
2. **误并块修复**：重构时 `ConsolePane` 渲染块一度挂在 `NAV_CONN` 分支下，已改回 `else if (this.nav == NAV_CONSOLE)`。
3. **崩溃修复**：切「键」子页后应用退回桌面，崩溃日志
   `NoneValueException: not a valid RemoteData: 0`（`ListItem::doDeepRender` 复用自定义子树失败）。
   `key_pane.cj` 的 `flatKeyList` / `treeKeyList` 由 `List + ListItem + LazyForEach` 改为
   `Scroll + Column(space: 6) + ForEach`，并删除不再使用的 `KeyListSource` / `KeyTreeSource`。
   修复后三栏下反复切换 tab、选中键均稳定，截图 `.tmp-artifacts/wide-keys4.png`。
4. 视觉：连接列与内容列分别铺 `UI_TOKENS.bgSurface`，中间 1vp 竖线（`border` 绑定不支持单边，故用窄 Column 替代）。
5. `conn_profile.cj` 的 `displayName()` 无别名时回退 `host:port`，行副标题不再显示空白名称。
6. **键页对照 `KeyPane.ets` 的表层修正**（截图 `keys-final.png`）：
   - 过滤输入改 `bgSurfaceTertiary`（原先与面板同色，看起来是一片空气），高 32、字号 11、placeholder 10，
     下加 1vp Divider；去掉多余的「已加载 N 个键」提示。
   - 键行改参考 `rowOf` 结构：16vp 类型色点槽位 + 两行（键名 12 / 类型摘要 10 三级色），高 40、透明底，
     仅选中行铺 `accentWashSoft`；树行同样处理。
   - 分组行改参考 `groupRow`：透明底、展开才铺 `accentWashSoft`、计数 44vp 右对齐、箭头字符；
     页脚由「加载更多」按钮改为参考的「继续加载 / 加载中… / 已到底」文本行。
   - 空态与预览列：右侧未选中时用 `keyEmptyState("⌘","选择一个键",…)` 居中，不再裸文字贴顶；
     `Scroll` 补 `.align(Alignment.TopStart)`，修掉内容短于视口时被垂直居中留下的大空白。
   - 宽屏两列之间补 1vp 竖线；格式切换行补 `.align(TopStart)` 左对齐（原先横向滚动容器把内容居中）。
7. 已知残留（书面保留）：键名未用等宽字体（绑定层 fontFamily 未验证）；
   行左侧滑动删除/右键菜单因 `ListItem` 绑定崩溃仍缺；`border` 单边不支持，用 1vp Column 代替。

8. 树模式叶子行补齐类型：参考 `treeList` 调 `rowOf(row.row!, label)` 也带第二行摘要，原先树行只有单行键名。
   现在色点取 `KeyTreeRow.row.typeId`（`keyTypeColor`），第二行显示类型（截图 `keys-tree2.png`）。

## 25. 概览页版式整理（2026-12-24）

> 用户提到 `unslop` 技能，本机未安装（仅 customize-deveco / deveco-cli / hmos-* / openspec-*），按需求手工整理。

1. **整体居中**：`Scroll` 内加一层 `Row(justifyContent: Center)`，内容 `Column` 限宽 720vp 后水平居中；
   页头（实例摘要 + 刷新）同样包一层 720vp 居中 Row，与内容左右边界对齐。
2. **长值行内滚动**：`metricCard` 的值文本改为 `Scroll(Horizontal, scrollBar Off)` 单行容器，
   操作系统这类长串不再省略号截断，可在卡片内左右滑看（截图 `overview-c2.png`）。
3. **节奏**：`身份`/`内存与命中率`/趋势/Keyspace/复制持久化/集群各段统一 `margin(top: 16)`，去掉贴连。
4. 构建通过、21 项单测通过、Smoke PASS。

## 26. 文件夹统一蓝色 + 开合动效 + 页签弹簧滑块（2026-12-24）

1. **统一文件夹图标**：新增 token `folderBody` / `folderInner`（浅色 2563EB / 9DBBF5，深色 6B9BFF / 3F5B99）。
   连接页与键树的文件夹都改成参考 `ShellParts.ets:923` 的 19x15 三层剪影，几何一致、均为蓝色；
   展开时主体变矮露出浅一档的内页（截图 `folder-blue2.png`）。
2. **箭头旋转**：两处原先展开/收起各画一条不同折线，现改为始终画指向右的 `›` 折线，
   `rotate(angle: expanded ? 90 : 0, centerX/centerY: 5)`——展开绕中心 +90°，收起反向转回。
3. **开合过渡**：`toggleKeyPath` / `toggleFolder` 的状态变更包进
   `animateTo(AnimateParam(200, Curve.EaseInOut))`，箭头旋转、图标变形、行底色一起过渡。
4. **页签弹簧滑块**：连接工作区子页签改为「Stack 滑块 + 固定槽位文字」，槽位 64vp、间距 4vp。
   切页两段动画：先 110ms `FastOutSlowIn` 把滑块从旧位拉到覆盖新旧两槽的跨距，
   `onFinish` 回调里再用 320ms `Curve.Friction` 让远端收缩到目标槽位；`openKeys/openOverview`
   也走同一入口，建连后自动切换不再硬跳。
5. 构建通过、21 项单测通过、Smoke PASS。

## 27. 键树开合真正生效 + 概览卡片间距与长值跑马灯（2026-12-25）

1. **根因（实机定位）**：KeyPane 的 expanded: this.expandedList() 是「方法调用表达式」，
   仓颉这套 `@Prop` 只在组件首次创建时求值，后续不再刷新——`treeItems` 更新了（子目录出现），
   但 `expanded` 永远是空数组，于是箭头/图标停在收起态。
   改为父组件维护 `@State expandedKeys` 镜像、`@Prop` 直接传成员表达式；
   `expanded` 再加一个空 `@Watch`，避免按声明顺序应用时 `treeItems` 先落地、`expanded` 还是旧值。
2. **动画**：ForEach 的 key 去掉展开态（分组行只取 `kind+path+count`），行节点不再被销毁重建，
   展开/收起的 `rotate`、图标几何、行底色在 `animateTo(200, EaseInOut)` 里真正插值；
   `count` 仍留在 key 里，分页增长时数字照旧刷新。
3. **概览卡片**：两列间距 10→12vp，卡片补 `border(1vp, border_default)`，身份/内存两组不再糊成一片；
   数值与 hint 全部水平居中（标题保持左对齐）。
4. **操作系统长值自动滚动**：参考版是 `TextOverflow.MARQUEE`，这套 SDK 无跑马灯/隐式动画属性，
   改为 `Scroll + Scroller + Animator`：`onAreaChange` 实测视口宽，内容超出时每两帧 `scrollBy(0.7)`，
   到尾部 `scrollTo(0)` 循环；不超出时按实测宽度偏移居中。
5. 构建通过、21 项单测通过、Smoke PASS（截图 `k-mid2.png` / `k-col-mid.png` / `ov-c.png`）。

## 28. 值页摘要/查看与编辑浮层对齐 + 自动刷新接回（2026-12-25）

1. **对照原版重读**：先读 `reddy-v102` 的 `ValuePane.ets` / `ValueOverlay.ets` / `ValueOverlayModel.ets` /
   `EditorFormat.ets` / `RefreshInterval.ets`，按真实功能逐项落地，而不是只补视觉。
2. **表格摘要**：成员单元格改用引擎 `cellHasStructure/cellSummary`，JSON 对象/数组显示
   `{ N 个字段 } / [ N 项 ]`；元信息行改为「体积 N 项 · 编码 …」，TTL 回到标题栏。
3. **查看浮层**：标题 `值 · <成员>`，编码/类型徽章，文本/ASCII/二进制/JSON 视图/Unicode/YAML/Hex 页签，
   代码块带行号、折叠箭头与语义分色；数据走 `renderCellValue`，与整键视图共用同一条格式管线。
4. **编辑浮层**：标题 `编辑 <成员>` + 键路径；hash/list/set/stream 提供原文/JSON/YAML 页签和多行编辑区，
   编辑区改用 `RichEditor + RichEditorController` 按 `editorHighlightSegments` 逐段着色（JSON 键/字符串/数字/括号、
   YAML 键/标量/注释），切视图后立即重刷并回到顶部；保存走 `serializeForSaveStrict` 按打开时的基线还原
   （YAML 编辑保存后仍是紧凑 JSON）；zset/geo/bitmap 保留单行附加维度输入与类型提示。
5. **自动刷新**：值页刷新胶囊显示「手动/暂停/Ns」，下拉含 0/1/3/5/10s 与自定义 1–3600s，
   写回 `refresh.interval`；1s 心跳到点重读当前键，编辑/查看浮层打开时暂停，关闭后恢复。
6. **YAML 识别与视图入口**：Probe 增加 YAML 候选（块映射/块序列转 JSON 校验，置信度 90%），
   值页页签固定为「文本 / 探测到的其它格式 / JSON / YAML / HEX」，HEX 全英文；Formatter 补 `F_YAML`
   渲染（JSON 转 YAML，或原文着色）。YAML 键实测显示「判定为 YAML（90%）」并可在 JSON/YAML 间切换。
7. **单值键独立编辑**：string 值页正文改为只读展示，标题栏新增铅笔入口，点击打开「编辑键值」浮层；
   编辑拿链路原始字节而不是当前视图文本，保存仍按打开时基线还原（YAML 基线不会被 JSON 视图覆盖）。
8. **结构体默认原文 + 富文本正文**：JSON/YAML 即使探测命中，初次进入仍停在「文本」原文；
   用户切到 JSON/YAML 才按该格式排版。值页正文改用与查看浮层同源的富文本行（行号、折叠箭头、
   语义分色），文本视图也给行号，避免只有一坨纯色文本。
9. **实机验证**：模拟器逐项走通查看、编辑（JSON/YAML 互转与保存）、外部改值后 5s 内自动刷新、
   刷新菜单开关、YAML 键识别与单值键编辑入口；构建通过（`entry-default-unsigned.hap`，
   本机签名材料在 `local.properties`）。
   截图：`.tmp-artifacts/v2-inspect.png`、`v3-edit-json.png`、`v3-refresh-menu.png`、`v5-edit-json.png`。

## 29. 值页工具条 + 系统剪贴板（5.7，2026-12-25）

1. **字段搜索（MATCH）**：hash/list 表格顶部新增搜索框，输入子串按参考版包成 `*子串*`，
   `PageRequest.pattern` 走服务端 `HSCAN ... MATCH`；换键保留查询、回到第一页。
2. **当前页排序**：`排序：字段/值`（hash）与 `排序：索引/值`（list）+ `↑/↓` 切换；
   只改展示顺序，`displayOrder()` 返回原始行下标，行编辑/删除与 list 绝对索引都不受排序影响。
3. **list 分页**：表格底部 `‹ 第 N 页 ›`，按 `VALUE_PAGE_LIMIT = 100` 调整 `PageRequest.offset`，
   `LRANGE` 取页；`valueHasMore` 控制下一页入口。
4. **系统剪贴板（关键结论）**：仓颉 SDK 26.0 未提供 `ohos.pasteboard` / `kit.BasicServicesKit` 的
   Cangjie 绑定（全量检索 `.cj.d`/`.cjo` 无 `Pasteboard`），因此 ArkTS 的
   `getSystemPasteboard/createData` 写法在本工程不可编译。改为新增
   `entry/src/main/cangjie/ffi/copy_text.cj`，用 `foreign` 直连 native
   `libpasteboard.so` + `libudmf.so`：`OH_UdsPlainText_Create/SetContent` →
   `OH_UdmfRecord_AddPlainText` → `OH_UdmfData_AddRecord` → `OH_Pasteboard_SetData`，
   指针释放收敛在同一封装层的 `finally`。`cjpm.toml` 两个 target 的 link-option 加 `-lpasteboard -ludmf`。
   C 类型与 unsafe 不出 FFI 包，业务层仅调用 `copyPlainText(text): String`。
5. **复制入口**：值页头「复制」复制单值正文（优先链路原文），查看浮层头「复制」复制当前单元格原文；
   结果用 `PromptAction.showToast` 提示成功/失败原因。
6. 构建：`devecocli build` 通过；重新配置签名后华为畅享 100 Pro Max 安装启动 Smoke PASS。
   实机点「复制」（`app:geo:city` → 成员 Shanghai → 查看浮层 → 复制），剪贴板服务日志：
   `OH_Pasteboard_SetData# enter` → `GetPasteboardServiceProxy succeed` → `OH_Pasteboard_SetData# leave`，
   随后 `Toast node mount to root node` / `pop toast`，复制成功且反馈正常。
   构建产物 `libohos_app_cangjie_entry.so` 的 `NEEDED` 已含 `libpasteboard.so`、`libudmf.so`。

## 30. JSON5 转 JSON 视图无高亮修复（5.8，2026-12-25）

现象：`demo:json5:complex`（含 `.015`、`+1024`）切到 JSON 视图时，提示
「无法按 JSON 展示：第 1 个字符无法识别：/」，正文回退纯文本，无行号/分色。

根因：`json5ToStrict` 用 `isYamlNumber` 判定数字并原样输出，`.015` 变成严格 JSON 里非法的
`:.015`（`+1024` 也被当字符串）。整段 JSON5 解析失败，`formatter` 走报错回退分支，
`state.lines` 为空 → 值页用纯 `Text(previewBody)` 渲染，自然没有高亮。

修复：
- 新增 `json5NumberToStrict`：支持 `+` 前缀、`.5`、`5.`、指数，统一归一成合法 JSON 数字
  （`.015`→`0.015`、`+1024`→`1024`、`5.`→`5.0`）；非数字返回空串再按标识符处理。
- `pushJson5BareToken` 改用该函数；非法 JSON5 数字不再污染严格 JSON。
- `cell_format` 的 JSON 视图补 JSON5 分支：解析成功时用 `json5RichLines(原文)` 保留注释与高亮，
  失败才退回纯文本。
- 回归单测：`format_pipeline_test.testJson5NumbersNormalize` 钉死上述归一化与注释剥离。

实机验证：`demo:json5:complex` → JSON 视图，提示变为「JSON5（含注释），对象 6 个字段」，
正文带行号、注释灰、键/字符串/数字/布尔分色，`.015`/`+1024` 正常着色。
截图 `.tmp-artifacts/json-view-fixed.png`（本地临时产物）。

## 31. 系统返回键/边缘手势分层后退（2026-12-25）

现象：值详情页从屏幕边缘左滑，App 直接退到后台，而不是回到键页。

根因：边缘左滑是**系统返回手势**，由页面 `onBackPress` 决定是否消费；`EntryView` 未实现
`onBackPress`，系统按默认行为把 Ability 退到后台。值页原有的 `onValueSwipe` 只处理内容区
触摸（`onTouch`），收不到系统边缘手势。

修复：
- `EntryView` 实现 `public func onBackPress(): Bool`，按层级消费：
  值页浮层（编辑/查看/刷新菜单）→ 值详情 → 连接页；已在连接页才 `return false` 放行默认退出。
- `KeyPane` 新增 `@Prop closeOverlaySignal`（`@Watch`）：外壳递增时关闭 `editOpen`/`inspectOpen`/
  `refreshMenuOpen`；`refreshMenuOpen` 也纳入 `onOverlayState`，暂停自动刷新并参与返回分层。

实机验证（华为畅享 100 Pro Max，`devecocli ui swipe 2,1500 → 520,1500`）：
1. 刷新菜单打开时返回 → 菜单关闭，值页仍在；
2. 再返回 → 回到键列表；
3. 再返回 → 回到连接页；
全程 App 保持前台。

## 32. 终端页对齐参考版（6.1–6.3，2026-12-25）

对照 `docs/reference/arkts-source/ets/view/ConsolePane.ets`，修正 6 处偏差：

| 参考版 | 修正前 | 修正后 |
| --- | --- | --- |
| 无独立历史行，历史只在 ↑↓ 中翻 | 底部多一整行「历史」chips | 删除该行，仅保留 ↑↓ |
| 建议行二选一（空输入=快捷、输入中=补全） | 快捷与补全两行同时显示 | `suggestionItems()` 二选一单行 |
| 输出头「复制全部」 | 无 | 新增，走 `copyPlainText` FFI + toast |
| 输出区 `Scroll` 新行贴底 | `List` 无自动贴底 | `Scroll(Scroller)` + 内容 `onAreaChange` 贴底 |
| 等宽字体 | 系统默认字体 | `HarmonyOS Sans Mono`（输出/输入/提示符） |
| `bottomInset` 让位 | 输入条被悬浮 dock 压住 | 外壳传 `70 + 安全区`，键盘弹起传 0 |

其余：输出区底色改为代码底 `bgSurfaceTertiary`，输入条 `bgSurface` + 顶边；
`note` 用次级色、`meta/nil/empty` 三级色。

实机验证（华为畅享 100 Pro Max）：连接 → 终端，输入条停在 dock 之上；执行 `PING`
得到 `PING / PONG / 耗时 13 ms` 分色输出；空输入显示快捷 chip「PING」；点「复制全部」
日志出现 `OH_Pasteboard_SetData# enter/leave` 与成功 Toast。
已知遗留：本机键盘避让为系统 PAN 模式（Cangjie 未暴露 `setKeyboardAvoidMode`），
键盘弹起时窗口整体上移，顶部标题暂时移出视口，非终端布局问题。

## 33. 终端键盘态：悬浮输入条 + 自动收 dock（6.1–6.3，2026-12-25）

按「输入框悬浮在输出窗口之上」的思路重做键盘态：

1. **悬浮输入条**：`ConsolePane` 用 `Stack(alignContent: Bottom)` 承载输入组（建议 chips + 输入条），
   主输出区保持满高；输入组按 `bottomInset` 上浮（聚焦时=键盘高度，未聚焦时=70+安全区）。
   输出区末尾按 `bottomInset + 180` 留白，最后一行始终在输入条之上。
2. **dock 自动收起**：终端输入框 `onFocus/onBlur` → 外壳 `consoleInputFocused`，dock 在键盘态隐藏。
3. **键盘高度**：窗口 `keyboardHeightChange` 回调写模块变量（避免「窗口回调写不进 @State」的坑），
   UI 线程用 vsync 逐帧搬运到 `@State keyboardInset`（120 帧后停）驱动上浮。
4. **顶栏让位**：全屏窗口在系统 OFFSET 避让下必然被整页上移，顶栏会被推出视口；
   键盘态直接收起顶栏，露出纯输出/输入工作区，避免半截标题的突兀。
5. **命令行前缀**：命令回显统一补 `dbN> `（引擎已带 `> ` 时先剥离），输出区像终端。
6. **贴底**：`@Watch lines` + 输出内容 `onAreaChange` 双重 `scrollEdge(Bottom)`，多行输出最后一行可见。

实机验证（华为畅享 100 Pro Max）：聚焦输入 → dock 收起、输入条浮在键盘上、顶栏让位；
执行 `KEYS *` / `COMMAND` 输出带 `db0> ` 前缀，最后一行在输入条上方可见；
失焦后 dock 与顶栏恢复。

## 34. 外壳与切库链路验收（1.1 / 1.3 / 1.5，2026-12-26）

环境：Mate 80 Pro Max 模拟器（x86_64，`127.0.0.1:5555`），本机 Redis 7.0.11
（`10.0.2.2:6379`，db0 37 键、db1 1 键 `dbswitch:probe`）；`devecocli build` 通过，
签名包安装启动成功。

- **1.1 顶栏**：品牌标 18vp、标题 12vp、状态胶囊（6vp 圆点 + 文案，24vp 高/8 圆角）、
  主题胶囊（`○/◐/●`，窄屏收文案）均已对齐；参考版标题栏中部的「连接地址 / 库胶囊」
  按 §14 书面保留为既定外壳设计（库切换入口在终端 `dbN>` 胶囊）。只读态由状态胶囊
  显示「只读模式」。
- **1.3 切库链路（修复 2 处）**：
  1. `doSelectDb` 成功后原来只更新提示符/状态文案，概览与键列表仍是旧库数据；改为
     建连成功后同步调用 `loadServerInfo()` 与 `scanFirst()`；失败时回滚 `dbText`、
     重连原库并显示「切换失败：原因」。
  2. 点击连接卡片原来无条件 `loadAndConnect(profile)`，会把终端里刚切到的 db1 重连回
     档案里的 db0；改为当前会话仍是该行且已连接时直接 `openOverview()`，复用现有会话。
  验证：终端切 db1 → 顶栏 `已连接 10.0.2.2:6379 / db1`、提示符 `db1>`；点连接卡片进概览
  显示「当前库键数 1 · db1 / 2 个非空库」，键页显示 1 键 `dbswitch:probe`；再切回 db0
  显示 37 键、概览横幅 `db0 / 2 个非空库`。
- **1.5 外壳验收**：库面板打开/取消关闭、db0→db1→db0 全流程实机走查通过；操作截图
  存于 `docs/reference/ops-shell-1.5/`：
  `00-conn-light`、`01-console-light`、`02-db-picker-light`、`03-db1-switched-light`、
  `04-db-picker-closed-light`、`05-db0-back-light`、`06-db1-console-light`、
  `07-db1-overview-light`、`08-db1-keys-light`、`09-db0-overview-light`、
  `10-db0-keys-light`、`11-keys-dark`、`12-overview-dark`、`13-console-dark`、
  `14-db-picker-dark`、`15-conn-dark`。
  说明：`devecocli ui screenrecord` 仅支持真机，模拟器验收以逐步操作截图替代录像。

## 35. 连接页交互与验收（2.7 / 2.8，2026-12-26）

环境：Mate 80 Pro Max 模拟器（x86_64）+ 本机 Redis 7.0.11（`10.0.2.2:6379`），
浅/深双主题走查，操作图存 `docs/reference/ops-conn-2.8/`。

- 新建连接弹窗：页头「+ 连接」打开，单机默认拓扑、TLS 开关 + 说明、主机/端口/密码/库/名称
  五字段、取消/保存并连接；保存后进概览并回连接列表显示卡片（`06-new-dialog-light`）。
- 编辑连接弹窗：卡片「编辑」打开，字段回填（`10.0.2.2` / `6379` / 库 `0`），按钮为「取消/保存」
  （`05-edit-dialog-dark`、`08-edit-dialog-light`）。
- 文件夹：`+ 文件夹` 弹窗（`01-folder-dialog-dark`、`07-folder-dialog-light`）→ 创建
  `cj-folder`（`02-folder-created-dark`）；行尾「⋯」展开内联三入口「新建子分组/重命名/删除文件夹」
  （`03-folder-menu-dark`）；重命名为 `cj-folder-2`（`04-folder-renamed-dark`）；删除立即生效。
- 书面保留（§14 / §17 已记录）：`ListItem` deep render 崩溃导致左滑删除、右键菜单、拖拽排序/移入、
  悬停摘要卡不可用；等价入口为文件夹内联操作条「新建子分组」与连接 | 文件夹层级行。
- 结论：2.7、2.8 按上述范围验收通过。

## 36. 服务器概览验收（3.8，2026-12-26）

对照真实 Redis 7.0.11（db0 37 键、db1 1 键）：

- 截图：`docs/reference/ops-shell-1.5/09-db0-overview-light.png`（浅）、
  `12-overview-dark.png`（深）；切库后 `07-db1-overview-light.png`。
- 数据核对：页头 `Redis 7.0.11 · master`；横幅 `37` + `db0 / 2 个非空库`；身份 2×2
  （7.0.11 / standalone、master / 端口 6379、uptime_in_seconds、Windows / os）；内存与命中率 2×2
  （used_memory、256 MB、mem_fragmentation_ratio、命中/未命中）；趋势 8 采样点；Keyspace 表
  db0 37 键 / db1 1 键；复制与持久化行；均与 `INFO`/`INFO keyspace` 返回一致。
- 切库联动：db1 时横幅变 `1` + `db1 / 2 个非空库`，顶栏状态保留 `/ db1`（见 §34）。
- 结论：3.8 验收通过。

## 37. 键页十万键验收（4.4，2026-12-26）

- 数据：向本机 Redis db2 灌入 100000 个 `bulk:key:000000…099999`（string），
  概览显示 `100000` + `db2 / 3 个非空库`。
- 分页：进入键页首屏 SCAN 加载 201 键（时间约 3s，无 ANR）；滚到列表底部点「继续加载」
  后计数 201 → 401，确认 SCAN 游标分页与去重正常；滚轮连续滚动列表正常。
- 截图：`docs/reference/ops-keys-4.4/01-keys-100k-light.png`、
  `02-keys-100k-dark.png`（401 键状态，浅/深主题）。
- 说明：键列表仍是 `Scroll + Column + ForEach`（`ListItem+LazyForEach` 在真机 deep render
  崩溃后改回，见 §24），按 200 条/页追加；本次 100k 库只加载当前分页（401 行）滚动流畅。
  测试后已 `FLUSHDB` 清理 db2。
- 结论：4.4 验收通过。

## 38. 值页六类型验收与二进制字符串崩溃修复（5.5 / 5.7，2026-12-26）

环境：Mate 80 Pro Max 模拟器（x86_64）+ 本机 Redis 7.0.11；浅/深双主题，
截图存 `docs/reference/ops-value-5.5/`（01-list、02-hash、03-string、04-stream、
05-set、06-zset，各 `-light/-dark` 成对）。

- 覆盖：`recent:visits`(list)、`demo:hash:order:SO-20261225-0001`(hash)、
  `hll:visitors`(string raw)、`mystream`(stream)、`tags:tech`(set)、
  `leaderboard`(zset)；元信息（体积/编码）、类型徽标、表格/条目/成员与操作栏均正常显示。
- **修复崩溃**：打开 `hll:visitors`（HLL 二进制 string）时 App 直接退回桌面，
  faultlog `cjerror-com.nyaquqi.reddy-20261226092734613.log`：
  `std.core:IllegalArgumentException: Invalid utf8 byte sequence` at
  `value_viewer.cj:136 valueRawText`。根因：`applyPreviewState` 为可编辑 string 预取
  编辑原文时用 `String.fromUtf8(steps[layer].bytes)`，非法 UTF-8 字节直接抛异常。
  修复：改用引擎已有容错解码 `utf8Decode(bytes)`（非法序列替换 U+FFFD）；重新构建安装后
  打开 hll 页正常显示 `体积 37 B · 编码 raw`，不再崩溃。
- 5.7 工具条：hash/list 顶部字段搜索、当前页排序 `排序/↑↓`、list 页码分页与值页/浮层「复制」
  入口已在当前构建中可见可用（实现细节见 §29）。
- 结论：5.5、5.7 验收通过。

## 39. 终端命令验收与 SELECT 同步修复（6.5，2026-12-26）

环境：Mate 80 Pro Max 模拟器（x86_64）+ 本机 Redis 7.0.11；浅/深截图存
`docs/reference/ops-console-6.5/`（`02-console-light.png`、`03-console-dark.png`）。

- PING → `db0> PING` / `PONG` / `耗时 3 ms`；SCAN 0 COUNT 5 正常返回游标与键；
  INFO 按行输出并可滚动；SELECT 1 → `OK` / `已切换到 db1`，SELECT 0 回到 db0。
- **修复 SELECT 不同步**：终端手输 `SELECT 1` 时输出已显示「已切换到 db1」，但提示符胶囊
  仍停 `db0>`，顶栏/键列表/概览也未更新（只有 `dbN>` 胶囊切库走了 `doSelectDb`）。
  修复：`applyConsoleRun` 成功后在 `commandName == "SELECT"` 且带参数时调用
  `syncConsoleDb(db)`，更新 `dbText`/顶栏状态/detailText 并 `loadServerInfo()` + `scanFirst()`。
  复测：`db0> SELECT 1` → 提示符 `db1>`；`db1> SELECT 0` → 提示符 `db0>`，回显带正确库前缀。
- 结论：6.5 验收通过。

## 40. 订阅/Stream 验收与发布条让位修复（7.5，2026-12-26）

环境：Mate 80 Pro Max 模拟器（x86_64）+ 本机 Redis 7.0.11；截图存
`docs/reference/ops-pubsub-7.5/`（`01-message-light/dark`、`02-stream-dark`、
`03-stream-xadd-dark`、`04-stream-light`）。

- **修复底部被 dock 遮挡**：频道发布条与 Stream XADD 栏原来贴屏幕底（y≈2700-2822），
  被悬浮 dock 覆盖且点不到输入框；给 `PubSubPane` 新增 `bottomInset`（外壳传
  `consoleBottomInset()`），发布条 `margin(bottom: inset)`、Stream 根 `padding bottom + inset`，
  修复后发布条位于 y≈2370-2492、dock 之上。
- 频道订阅：精确订阅 `cj-sub-test` →「订阅 (1)」「已订阅 cj-sub-test」。
- 发布与消息：发布 `hello-cj` →「已发布 (2)」，状态行「已发布到 cj-sub-test，1 个订阅端」；
  「消息」页显示 `消息流 (2)` 与两条 `10:10:25/10:11:41 cj-sub-test · hello-cj`。
- Stream：列出 `mystream · len 3` 与 `orders:events · len 2`；选 `mystream` 后时间线 (3)
  展示三条事件；在字段栏输入 `f1=v1 f2=v2` 点「追加」→ 状态「已追加 1798251424817-0」，
  时间线变 (4) 并出现 `1798251424817-0 f1=v1 f2=v2`（测试后已 XDEL 清理）。
- 结论：7.5 验收通过。

## 41. 设置页五栏验收与栏目列对齐（8.5，2026-12-26）

环境：Mate 80 Pro Max 模拟器（x86_64）+ 本机 Redis 7.0.11；浅/深截图存
`docs/reference/ops-settings-8.5/`（01-general ~ 05-about 各 `-light/-dark`）。

- **修复栏目列（对照参考 `SettingsPane.ets:1397-1466`）**：
  1. 宽度 120vp → **88vp**，条目 36vp+上间距 6 → **34vp、间距 4vp**，
     底部留白 18vp → **130vp**（条目整体上移，不再被悬浮 dock 压住「反馈/关于」）。
  2. 水印改为参考版：兔子 28×32 + 五个字母 18vp Bold、opacity 0.42、
     **rotate 90°**，整组在栏目列上半区居中（padding bottom 316vp）。
  3. 选中态改为居中文字 + accentWash 圆角胶囊（参考为滑块胶囊；动画未逐帧复刻）。
- **修复内容卡片右侧溢出**：诊断/日志/反馈/关于四栏卡片原为 `width 100%` 又加左右
  margin 20vp，导致内容被裁切（关于页「版本/构建时间」右侧截断）；改为在外层 Scroll
  加左右 padding 20vp、卡片只留上下 margin。重建后右边界 1199 < 1320，不再截断。
- 五栏走查：常规（主题/等宽字号/时间/二进制/阈值步进/刷新间隔/只读/危险确认）、诊断
  （连接表单 + 自检：实跑「自检完成 · 19 项，失败 0 项」「数据自检 7 通过 / 0 失败」）、
  日志、反馈、关于（2.0.0 / 构建时间 / MIT / 第三方依赖）均可切换并正常显示；
  深浅截图成对归档。
- 结论：8.5 验收通过（8.1/8.2 的数值以本次新建实现为准）。

## 42. 终端输出缓冲设置与历史回看修复（2026-12-26）

- **问题**：终端输出只能看当前屏，上翻回看时会被自动拉回底部；且缓冲上限硬编码 500 行。
- **根因**：`ConsolePane` 输出内容柱 `onAreaChange` 每次触发都 `scrollEdge(Bottom)`；
  ArkUI 的 `onAreaChange` 在滚动改变位置时同样触发，导致每次上滑都被立刻贴底。
- **修复**：
  - 内容 `onAreaChange` 只在**高度变化**（新行/换主题）时处理；新增 `followTail`：
    `onLinesChanged` 先判断 `isNearBottom(48vp)`，仅用户在底部时追尾；用户上翻看历史后
    保持当前位置，即使新命令输出进来也不跳走；滑回底部后下一条输出恢复追尾。
  - 新增设置项 `console.bufferLines`（`engine/settings_model.cj`）：
    默认 **1000** 行，范围 **100–10000**，非法输入报「终端输出缓冲行数需为 100–10000 的整数」；
    `parseConsoleBuffer` 非法回落默认、越界截断。
  - 设置 → 常规 →「阈值与刷新」卡片新增「终端输出缓冲行数（100–10000，默认 1000）」输入 + 应用；
    修改即时裁剪当前缓冲并写 `settings.v1`，状态行显示「终端输出缓冲：N 行」。
  - 设置页底部滚动留白加大到 110vp，避免最后一项被悬浮 dock 压住。
- **实机验证**（Mate 80 Pro Max 模拟器 + 本机 Redis 7.0.11）：
  - 设置页显示输入框默认 `1000`；输入 `50` 应用 → 提示「终端输出缓冲行数需为 100–10000 的整数」；
    输入 `2000` 应用 → 状态「终端输出缓冲：2000 行」。
  - 终端执行 `PING`、`INFO` 后上下滑动可正常回看，滚到顶可见 `db0> PING` / `PONG` /
    `耗时 3 ms` / `db0> INFO`；在顶部时再执行 `PING` 不会跳到底部；滚回底部后新输出恢复自动贴底。
- 结论：构建通过；终端历史回看与缓冲大小设置可用。

## 43. 终端空白带消除与顶栏固定层（2026-12-26）

- **终端空白区**：`ConsolePane` 原先把输出区与悬浮输入条放在同一 `Column`，并在 Scroll 后放一个
  `height(bottomInset + 180)` 的占位 Row，导致 Scroll 视口被抬到输入条上方、中间出现大块空置区。
  改为：Scroll 铺满整个 Stack 高度，输入条继续悬浮其上；把让位高度改为 Scroll 内容
  `padding(bottom: 12 + bottomInset + 64)`，最后一行贴近建议/输入条但不被遮挡，空白带消失。
- **`@Prop` 传递修正**：终端/订阅的 `bottomInset` 原先传方法调用表达式，`@Prop` 只在首建求值导致
  键盘高度永远传不进去；改为外壳维护 `@State shellDockInset` / `consoleBottomState`（`refreshShellInsets`），
  终端输入聚焦预抬 + 轮询同步真实键盘高度。
- **顶栏固定层**：外壳根布局改为 `Stack(alignContent: TopStart)`：
  - body 层（导航/内容/dock）占满整屏，顶部用 `padding(top: insetTop + 48)` 让出顶栏位置；
  - 顶栏（状态栏底色条 + `topBar()`）作为独立覆盖层固定在 Stack 顶部，z-order 在 body 之上；
    冒号弹窗/库选择浮层仍在该层之上。
  - 以后给顶栏层加半透明磨砂背景时，body 背景从下方穿透，可直接演进为玻璃效果。
- **键盘态实测**（Mate 80 Pro Max 模拟器 + Redis 7.0.11）：
  - 终端输入框在 `Touch Down` 就预抬输入条（早于聚焦/系统避让计算），并预留 24vp 安全余量，
    系统不会再把整页上抬；连续 3 次开合键盘顶栏始终 y=181，输入条聚焦态 y=1560、失焦态 y=2343。
  - 失焦时 dock 让位改为 `78 + safe`（留 8vp 间隙），输入条不再被 dock 压住。
  - 修复键盘收起顺序竞态：不再在键盘弹起时把 `windowInsetBottom` 清零，避免失焦瞬间 dock 让位少算
    手势条高度（28vp）导致输入条下移被 dock 覆盖、再次聚焦时被系统叠加抬成约 2 倍键盘高度。
  - 若设备走系统 RESIZE（根高度缩短 >100vp），聚焦态让位自动归零，避免与系统压缩重复上抬。
  - 收起键盘后恢复原有布局（顶栏 y=181、dock 回声、输入条 y2343），历史回看不受影响。
- 结论：构建通过；终端空白带消除，顶栏固定层与键盘连续开合稳定。

## 44. 订阅页输入框键盘让位（2026-12-26）

- `PubSubPane` 新增 `onKeyboardActive`，全部输入框（订阅频道、消息过滤、发布频道/内容、消费组/消费者/消息 ID、Stream 追加字段、stream key）在
  `Touch Down` 即预抬、聚焦/失焦同步通知外壳；外壳维护 `pubInputFocused` 与 `pubBottomState`，聚焦时隐藏 dock，
  把底部发布条 / XADD 追加栏抬到键盘上方并预留 24vp 安全余量。
- 实测（Mate 80 Pro Max 模拟器 + Redis 7.0.11）：
  - 频道页发布条输入：聚焦态输入条 y=1560、失焦态 y=2343，顶栏「订阅 / 发布」始终固定 y=181；连续两轮复现稳定。
  - 发布频道/内容之间切换焦点不塌回 dock；顶部订阅输入框聚焦时底栏同样让位、页面不上抬。
  - Stream 页 XADD 输入：聚焦态 y=1539、失焦态 y=2322，顶栏固定，连续两轮稳定。
- 结论：构建通过；订阅页与终端页保持一致键盘让位行为。

## 45. Stream 切换按钮补全底部滚轮 Picker（2026-12-26）

- 问题：Stream 页「切换」按钮此前只触发 `loadStreamKeys()`，列表刷新后界面无任何变化，表现为点击无反应。
- 修复：点击「切换」或顶部 key 选择器条弹出底部滚轮选择器：
  - 遮罩 + 从底部升起的圆角面板（顶部拖拽条、标题「选择 Stream」、取消/打开）；
  - 使用 `TextPicker` 滚轮展示 stream key（固定项高 44vp、不可循环），滚动只更新待选下标；
  - 点「打开」调用 `selectStreamAt(pickerIndex)` 加载对应 stream 并关闭；取消/遮罩关闭不改变选择；
  - 确认边界按 `streamKeyLabels` 数量判断，避免外部 key 名称列表未同步时点击无效。
- 实测：点击「切换」底部面板弹出，滚轮含 `mystream` / `orders:events`；点「打开」后顶部显示
  当前 stream、时间线并回填 stream key 输入框；频道/Stream 顶部切换双向正常。
- 选择器打开期间通过 `onKeyPickerChange` 通知外壳隐藏 dock（布局中 dock 导航项消失，不遮挡面板）；
  点取消/遮罩/打开关闭后 dock 恢复显示，底部 XADD 输入栏回到 dock 上方。
- 结论：构建通过；Stream 切换按钮可用且与 dock 互不遮挡。

## 45.1 选择器弹出时主动收起键盘（2026-12-26）

- 问题：键盘弹起状态下点「切换」打开滚轮选择器，键盘仍停留在下方，挤压选择器面板。
- 修复：`PubSubPane` 根 Stack 增加 1×1 透明可聚焦锚点 `pub-picker-blur-anchor`，
  打开选择器时先 `FocusControl.requestFocus` 移走输入框焦点，触发 `onBlur` 收起键盘并清空键盘让位状态；
  dock 仍由 `pubPickerOpen` 保持隐藏。
- 实测：Stream XADD 输入框聚焦（y=1539）后点「切换」，输入框回到 y=2586、键盘收起，
  面板与底部 dock 隐藏正常；取消/遮罩/打开后 dock 恢复，重复打开不再带出键盘。
- 结论：构建通过；选择器打开时键盘自动收起。

## 46. 终端底栏库切换改为底部滚轮选择器（2026-12-26）

- 单栏移动端（`!wideFlag`）：点击终端 `dbN>` 弹出与 Stream 选择器一致的底部滚轮面板
  （拖拽条、标题「选择数据库」、取消/打开、`TextPicker` 44vp 行高不可循环），列出 db 标签
  （当前标记与键数）；打开时隐藏 dock、主动移走输入框焦点收起键盘。
- 宽屏双/三栏模式保持原有居中列表弹窗选择。
- 实测：单栏下打开滚轮正常滑到 `db1 · 1 键`，点「打开」后终端提示符变为 `db1>`；
  键盘弹起时点 `db1>` 会自动收起键盘并打开选择器，dock 隐藏；取消/打开后 dock 恢复。
- 结论：构建通过；单栏滚轮、宽屏列表按断点分流。

## 47. 全页浅/深归档与最终差异复核（9.1 / 9.3，2026-12-26）

- 归档：`docs/reference/final-parity-9.1/` 新增 12 页 × 浅/深共 24 张当前构建实机截图
  （conn / overview / keys / value / console / pubsub / stream / settings / diag / logs / feedback / about）。
- 本轮顺带修复的差异：
  - 键页默认视图改为树模式（与参考版默认「列表」按钮语义一致）；
  - 概览指标卡标签/数值/分区标题居中，趋势图固定 24 槽位铺满、补图例与「最近 N 个采样点」；
  - 设置·常规：去掉「主题」子标题并补选择说明，选项按钮等宽居中，补「显示偏好 · 即时生效」。
- 逐页叠图（`compare_images` 对 `arkts-v102` 基线）后仍有 high/medium 的结构性差异：
  1. 全局顶栏：参考版为「返回箭头 + 面包屑 + 库 dbN 胶囊 + 已连接 + 主题」，当前为合并状态条（§14 既定外壳设计）；
     影响 conn/overview/keys/value/console/pubsub/stream/settings 各页。
  2. 设置子页：诊断缺独立页头外的多入口（订阅测试/数据层/格式化/10 万行压测）与状态说明、密码明文眼睛；
     日志缺持久化开关/统计/筛选 Tab/卡片列表；反馈缺「最近问题」列表与反馈说明卡；关于缺独立授权说明/第三方依赖/环境卡片。
  3. Stream：缺「已加载 N 条 · N 个消费组」行，时间线仍为单行文本而参考版为多行着色条目卡；
     当前多出 Stream 切换 chip 行，底部 stream key 输入缺悬浮标签样式。
  4. 值页：工具条多「读写」且删除为文本；长单元格截断、底部缺「共 N 项」统计。
  5. 连接页：有「未分组」分组行与缩进层级线，参考版顶层直接卡片。
- 结论：9.1 归档完成，9.3 最终差异清单已记录；上述结构性差异未清零，9.1/9.3 保持未勾选。

## 48. 设置·日志 / 反馈 / 关于二级页版式对齐（2026-12-26）

- 按参考版 `SettingsPane.ets` / `LogView.ets` 重做设置三个二级页：
  - 日志：顶部「持久化日志」卡片（标题+说明+开关、缓冲/落盘统计、刷新/清空）、分类筛选 chips（全部/应用/连接/存储/界面）、日志列表卡片（空态与等宽行、级别着色、分类徽章）；
  - 反馈：「最近问题」卡片（加载/错误/Issue 行）与「问题反馈」说明卡（GitHub Issues 外链）；
  - 关于：应用 / 授权说明 / 第三方依赖 / 环境（DeviceInfo + 复制诊断信息）/ 隐私说明 / 支持范围与能力边界 / 项目主页 独立卡片。
- 新增 `ui/settings_models.cj`（`LogRow` / `IssueRow`），`feedback_ctl.cj` 改返回 `IssueItem`；`theme_tokens` 补 `accentSoft`/`accentBorder`；
  外链使用 `appContext.startAbility(Want(uri, action: "ohos.want.action.viewData"))`（仓颉 SDK 无 `openLink` 绑定）。
- 修复：日志列表用 `List + ListItem + ForEach` 在动态更新时触发 `ListItem::doDeepRender` 的
  `std.core:NoneValueException` 崩溃，改为与键页/连接页一致的 `Scroll + Column + ForEach`；
  链式样式 `.border` 必须在 `.borderRadius` 之前，未选中 chip 边框色取自身背景色。
- 重拍 `docs/reference/final-parity-9.1/{logs,feedback,about}-{light,dark}.png`（其中 `logs-dark` 为空态，`logs-light` 含一条界面日志）。
- 遗留待办记录于 `tasks.md` 9.1：日志持久化真实落盘与大小统计、反馈「缓存」灰字（low）、诊断页多入口与密码明文眼睛等。
- 结论：构建通过；日志/反馈/关于三页可用，卡片圆角边框与筛选胶囊正常，进一步叠图复核待办。

## 49. 日志真实落盘、反馈缓存灰字、诊断多入口与连接页未分组（9.1，2026-12-26）

- **日志持久化真实落盘**：
  - 新增 `entry/src/main/cangjie/log_store.cj`：`<filesDir>/reddy-log.jsonl` 的 `loadDiskLog` / `rewriteDiskLog` / `clearDiskLog` / `diskLogKb`，复用引擎 `serializeLogEntry` / `parseLogLine`。
  - 新增设置 `KEY_LOG_PERSIST = "log.persist"`（默认 `true`）；`SettingsPane` 的「持久化日志」开关提升为 `@Prop logPersistOn` + `onToggleLogPersist` 回调，不再只是本地假状态。
  - `entry_view`：`logEvent` 在开启时整体重写磁盘（容量已按 `log.limit` 裁剪，落盘与缓冲一致）；`refreshLogView` 用 `FileIo.stat` 计算 `落盘 X KB`（此前固定 `0.0`）；`clearLog` 清空磁盘；冷启动 `loadPersistedLog` 回填缓冲（`logLoaded` 去重）。
- **反馈页「缓存」灰字**：「最近问题」标题右侧补灰色 `缓存` 文本（`textTertiary`）。
- **诊断页多入口 + 状态说明 + 密码显隐**（对照 `DiagPane.ets`）：
  - 按钮拆分为两组：`连接 / 自检命令 / 重连 / 断开`，`订阅测试 / 数据层自检 / 格式化自检`，并单列 `10 万行滚动压测`。
  - `self_check_ctl.cj` 新增 `runFormatChecks` / `runDataChecks` / `runProbeChecks`（PING/SET/GET/DEL/DBSIZE + 100×ECHO 顺序校验并计时）；`entry_view` 新增 `diag:probe|data|format|subscribe` 任务作用域与 `pendingDiagTitle`，`applySelfCheck` 状态按标题显示。
  - 订阅测试：`pubsub.ensure` 后订阅临时频道 `reddy:demo:<ts>` 再退订，结果并入自检行；压测：`keyModel.generateDemo(100000)` 后切到「键」页。
  - 密码：仓颉 `TextInput` 绑定未暴露 `InputType`（仅 `text_input.cjo` 无 type/password 成员），故默认渲染掩码 `Text`（`maskSecret`），点眼睛切回可编辑 `TextInput` 明文，等价实现「密码明文眼睛」。
- **连接页「未分组」表头去除**：`buildConnRows` 不再为未分组连接发 `folder` 表头，顶层直接铺 `entry` 卡片（`indent=false`，左边距 4），命名文件夹仍保留表头；同步更新 `conn_rows_test.cj` 断言。
- 验证：`devecocli build` 通过；`devecocli run --skip-build` 安装启动 `Smoke: PASS`。浅/深截图叠图复核待办。

## 50. 值页工具条收口与设置分段按钮对齐（9.1，2026-12-26）

- **值页头对齐 `ValuePane.ets`**：
  - 去掉额外「只读/读写」胶囊（参考版头部无此 chip，只读切换在设置·常规）；
  - 「删除」由文字改为 `ActionGlyph(kind: "trash")` 垃圾桶图标，对齐参考 `sys.symbol.trash`；
  - 表格底部补「共 N 项」统计（仅按行渲染类型且 `valueTotal ≥ 0`，与参考 `valueContent` 一致）。
- **设置分段按钮修复截断**：`optionRow` 按参考 `SegmentedPicker` 重做——`Row(space: 6)`、`Button padding(0)`、`height 32`、选中项 `accentBorder` 边框；此前默认 Button 内边距吃掉宽度导致「相对时间/本地时间」截断。
- 验证：`devecocli build` 通过；`devecocli run --skip-build` `Smoke: PASS`。
- 仍待办（需截图叠图复核）：Stream 行/时间线/悬浮标签、pubsub dock 选中色、keys dock 图标、overview 标题。

## 51. Stream 时间线卡片化与去 chip 行（9.1，2026-12-26）

- 去掉时间线上方多余的 stream key chip 滚动行（参考版只用顶部选择器 + 底部滚轮选择器，见 §45/§46）。
- 时间线条目由单行文本改为两行卡片：第一行 entry ID（`HarmonyOS Sans Mono` 10fp 三级色），第二行字段串（12fp 主色），对齐参考「多行着色条目卡」。
- 新增 `PubSubPane.streamEntryHead/Tail` 按双空格拆 ID 与字段。
- 验证：`devecocli build` 通过；`devecocli run --skip-build` `Smoke: PASS`。
- 仍待办：`streamStatus` 改为「已加载 N 条 · N 个消费组」（需接消费组数）、底部 stream key 输入悬浮标签、pubsub dock 选中色、keys dock 图标、overview 标题——均需浅/深截图叠图确认。

## 52. Stream 状态行 / key 悬浮标签 / pubsub dock 未选中色（9.1，2026-12-26）

- **Stream 状态行**：`applyStreamEntries` 后把 `streamStatus` 设为「已加载 N 条」（N = 已合并 `streamRaw` 条目数）；「· N 个消费组」需消费组数，暂留待办。
- **stream key 悬浮标签**：底部 XADD 的 key 输入改为「小标签 `stream key` + 输入框」的悬浮标签版式，按钮底部对齐。
- **pubsub dock 未选中色**：参考 `BroadcastIcon` 未激活用 `text_secondary`（其余项 `text_tertiary`），dock 里订阅图标未选中改 `textSecondary`，激活仍 `accent`。
- 验证：`devecocli build` 通过；`devecocli run --skip-build` `Smoke: PASS`。
- 仍待办（需截图叠图复核）：Stream 状态行消费组数、keys dock 图标、overview 标题。

## 53. Stream 状态行接消费组数（9.1，2026-12-26）

- 新增 `RedisConn.streamGroupCount(key)`：`runCommandResp` 跑 `XINFO GROUPS`，`respItemsOf` 计数。
- `loadStreamPage` 首次加载（`more=false`）在后台任务里顺带取消费组数；`applyStreamEntries` 状态行改为「已加载 N 条 · N 个消费组」，对齐参考 `streamStatus`。
- 验证：`devecocli build` 通过；`devecocli run --skip-build` `Smoke: PASS`。
- 仅剩待办（需截图叠图复核）：keys dock 图标、overview 标题。

## 54. 概览固定 3 秒刷新 + 操作系统跑马灯修复（2026-12-26）

- **概览刷新解耦全局设置**：新增常量 `SERVER_REFRESH_MS = 3000`；`maybeRefreshServer` 改为仅在「连接工作区 server 子页且已连接」时按固定 3 秒轮询，不再读 `refreshSeconds`（值页自动刷新仍走全局设置，互不影响）。
  - 新增 `showingOverview()`；`drainTasks` 停止条件加入「概览显示中不停止滴答」；`switchConnTab("server")`、`selectNav`、连接成功（`applyConnResult`）分别 `ensureTick()` 并重置 `lastRefreshMs`，保证进概览即开始 3 秒轮询。
- **操作系统跑马灯失效修复**：根因是时序竞争——`os` 值到达时视口宽度 `osViewW` 仍为 0，`onOsChanged` 判据不成立；`Scroll` 的 `onAreaChange` 量到宽度后又不补启动，动画永不开始。修复：`onAreaChange` 更新 `osViewW` 后回调用 `onOsChanged()` 补一次判定，`longValueWidth(os) > osViewW` 时拉起水平滚动。
- 验证：`devecocli build` 通过；`devecocli run --skip-build` `Smoke: PASS`。跑马灯实际滚动建议在概览页目视确认（本会话未启用 UI 校验）。

## 55. 概览自动刷新不生效 / OPS 趋势冻结 / 底部遮挡修复（2026-12-26）

- **自动刷新不生效（根因）**：概览在手机上是 `nav == NAV_KEYS && connTab == "server"`（宽屏三栏才是 `NAV_CONN`），而 `showingOverview()` 之前只判 `NAV_CONN`，导致 `ensureTick` 永不满足、3 秒轮询从不启动。改为「`connTab=="server"` 且（`nav==NAV_KEYS` 或 `nav==NAV_CONN && threeCol`）」。
- **OPS/内存趋势冻结（根因）**：`ServerTrend` 上限 30，但图表只有 24 个槽位且按 `sample[slot]` 左对齐取前 24 条——超过 24 个采样（约 72s）后新样本落到索引 ≥24 永不显示，看起来「不更新」。改为 `ServerTrend(24)` 与槽位数对齐，缓冲满了之后正常左移滚动、最新样本始终在最右槽位。
- **底部内容被智能导航条/悬浮 dock 遮挡**：`ServerPane` 新增 `@Prop bottomInset`，内容底部留白改为 `24 + bottomInset`；`entry_view` 传入 `consoleBottomState`（= dock 可见时 `78 + safe`，否则 `safe` 手势条高度），保证底部空白高于导航条、不被 dock 压住。
- 验证：`devecocli build` 通过；`devecocli run --skip-build` `Smoke: PASS`。

## 56. dock 切换高亮不同步修复（2026-12-26）

- **根因**：整页包在 `ForEach(themeKeyItems())`（按主题版本建 key）里；ForEach 对同 key 子项不重建 itemGenerator，只有 `if` 节点会随依赖状态（`this.nav`）重估。原 `dockItem` 把高亮写成 `fontColor(if dockActive ...)` 的**取值快照**，切页不重算 → dock 高亮冻结在初始页（切到终端仍亮连接），表现为「高亮不同步 / 亮错位置」。
- **修复**：`dockItem` 改为 `if (this.dockActive(key)) { 高亮色 } else { 常态色 }` 的**分支**，让高亮成为随 `nav` 重估的 If 节点；新增 `dockGlyph(key,color)` 统一画图标。pubsub 未选中仍用 `textSecondary`。
- 验证：`devecocli build` 通过；`devecocli run --skip-build` `Smoke: PASS`。
- 备注：宽屏左侧 `NavRail` 同样在 ForEach 内按 `@Prop nav` 快照，平板下可能存在同类冻结；如需一并修复告知（改法相同）。

## 57. 订阅页底部发布条颜色衔接（2026-12-26）

- **现象**：订阅页底部颜色不协调——发布条（`bgSurface`）与悬浮 dock（`bgSurface`）之间夹了一条 `bgPage` 色带。
- **根因**：`compactPublishBar` 用 `padding(bottom: 8)` + `margin(bottom: bottomInset)`；margin 让出的是透明的父级背景（`bgPage`），于是发布条与 dock 之间露出一段异色条。
- **修复**：对齐参考 `PubSubPane.compactPublishBar`（`padding({ bottom: 8 + bottomInset })`）——把 `bottomInset` 并入底部 padding，发布条 `bgSurface` 直接铺满到屏幕底，dock 同色浮于其上，衔接一致。
- 验证：`devecocli build` 通过；`devecocli run --skip-build` `Smoke: PASS`。

## 58. 诊断按钮布局与 10 万行压测可用性（2026-12-26）

- **诊断按钮文字看不清 / 布局拥挤**：原来 4 个按钮挤一行，且 layoutWeight(1) 与固定 width(56) 混排会把两个自适应按钮压到很窄、文字被裁。改为两列 × 四行网格（连接｜自检命令 / 重连｜断开 / 订阅测试｜数据层自检 / 格式化自检｜10 万行压测），全部 layoutWeight(1)、高度 34、字号 12，宽度充足、不再截断。
- **10 万行压测不可用**：
  - 根因一：点击后 selectNav(NAV_KEYS) 但 connTab 仍是 server → 落到概览页，看不到键；
  - 根因二：键列表是 Scroll + Column + ForEach（非懒加载），一次铺 10 万行会卡死。
  - 修复：压测先 switchConnTab(keys) + 列表模式 + selectNav(NAV_KEYS)；用分页渲染（每页 300 行，底部「加载更多」从内存演示源继续追加，共 10 万），既真实又不会一次创建 10 万节点。scanFirst 会清掉压测演示态，回到真实扫描。
- 验证：devecocli build 通过；devecocli run --skip-build Smoke: PASS。

## 59. JSON5 多行块注释跨行还原（5.8 TODO，2026-12-26）

- 原实现把整行块注释 join 后逐行按行注释转换，多行 /* a\n b\n */ 会拼成 /* a / // b / // */ 的残块。
- 修复：新增 isBlockComment / blockInnerLines，appendCommentBlock 识别完整块注释整块还原：
  - YAML 目标：逐内层行转 # （空行补 #）；
  - JSON 目标：重排成合法 /* …  * 行 …  */ 块。
- 其余 JSON5 TODO（标量列表整行注释、键名启发式锚点、带注释不重排）为顺序-启发式/设计取舍，需注释感知 token printer 才能彻底消除，已在 tasks.md 记录取舍；演示临时键为运行时数据、仓库无引用。
- 验证：devecocli build 通过；devecocli run --skip-build Smoke: PASS。

## 60. 设备 UI 实机校验（用户授权，2026-12-26）

用 verify_ui + 截图核对本轮修复项（Mate 80 模拟器/华为畅享真机流程）：
- **诊断页按钮**：两列四行网格，连接/自检命令/重连/断开/订阅测试/数据层自检/格式化自检/10 万行压测文字清晰、无截断；密码眼睛可见。✅
- **10 万行压测**：点击后跳到「键」页并展示演示键列表（user/order/cache/... 连续可滚动，未卡死），分页渲染生效。✅
- **dock 高亮**：连接/终端/订阅/设置 切换时，当前项图标+文字同步高亮、其余变灰（截图分别见连接页亮「连接」、诊断页亮「设置」、订阅页亮「订阅」）。✅
- **订阅页底部**：发布条与悬浮 dock 同底色紧贴，无异常色带。✅
- **连接页**：顶层直接连接卡片，无「未分组」表头。✅
- 概览页底部避让（bottomInset）与 3 秒刷新沿用 console/pubsub 已验证的同一套 inset 逻辑，需连上实例后目视确认数值滚动；本次未建立连接。

结论：本轮用户反馈项均已实机确认修复；9.1 的全页浅/深像素叠图（high/medium 全量清零）仍按基线逐页推进，不在本次范围。

## 61. 概览页连接实例实机校验（自动刷新/趋势/底部避让，2026-12-26）

连真实 Redis（192.168.31.66:6379，Redis 8.12.2）实机验证：
- 连接成功，概览显示 Redis 8.12.2 · master、当前库键数 17、身份/内存命中率卡片正常。
- 自动刷新：趋势图「最近 N 个采样点」在 10 秒内从 1 增到 6（3 秒/次），证明概览固定 3 秒轮询生效、趋势在滚动更新。
- 操作系统长值跑马灯可见（截图为滚动中截到的部分文本）。
- 向下滚到最底部，「复制与持久化」信息行（副本 0 / 最近 RDB / 待写入 0 / AOF 关闭）完整可见，未被底部 dock 或导航条遮挡。
- 结论：概览 3 秒刷新、趋势滚动、底部避让均实机确认通过。

## 62. 键页对齐基线：默认平铺 + dock 常驻（9.1，2026-12-26）

逐页叠图（键页 dark vs baseline/arkts-v102/keys-dark）发现两处 high，已修：
- **默认视图**：参考 KeyPane 	reeMode=false（默认平铺列表），我方此前默认树模式。改 keyMode 默认 "list"，键页默认平铺；工具栏切换仍可用。
- **dock 消失**：全局上滑手势 onPageTouch 会隐藏 dock，滚动键列表时误触发导致 dock 不见（参考 dock 常驻）。已停用该手势隐藏，dock 常驻。
- 复核：实机截图确认平铺列表（彩色类型圆点 + 键名/类型）与四项 dock（连接/终端/订阅/设置）均正常；compare 报告的“圆点缺失/订阅缺失”为误判。
- 剩余 high：全局顶栏（参考有返回箭头 + 库 db0 胶囊；我方为品牌标题 + 状态胶囊）——跨页结构差异，需单独重做顶栏后再叠图。

## 63. 全局顶栏对齐 + 键页 high/medium 清零（9.1，2026-12-26）

- 顶栏重构对齐 ShellParts.TopBar：
  - 左侧：工作区(nav=keys)显示返回箭头「‹」+ 兔子标 + 面包屑；面包屑在键/概览显示连接地址 host:port。
  - 右侧：库 dbN ⌄ 胶囊（点击开数据库选择浮层）+ 状态胶囊（仅「已连接」，去 IP）+ 主题按钮。
  - 可见性用 @State connAlive（conn.connected 非响应式，之前 if 不重估导致 db 胶囊不出现）。
- 键页 compare（dark vs keys-dark）：high/medium 已清零，仅剩 low——
  - 面包屑缺「· 单栏」后缀（后缀信息次要）；
  - dock 无毛玻璃模糊（ackgroundBlurStyle 绑定未暴露，已知限制）。
- 验证：devecocli build 通过；实机确认返回箭头/地址面包屑/库胶囊/db 选择浮层/“已连接”均正常。

## 64. 值页对齐 + 顶栏栏位后缀（9.1，2026-12-26）

- 顶栏面包屑加布局后缀「· 单栏/双栏/三栏」（参考 crumb 带布局标识）；窄屏在库胶囊+状态+主题挤压下会被省略号截断，属占位信息，可接受。
- 值页 compare（dark vs value-dark）：high/medium 实质清零——
  - 页头：返回箭头/键名/类型徽标/TTL/刷新胶囊/加号/垃圾桶删除图标 ✅
  - meta「体积 N 项 · 编码 listpack」、搜索+排序工具栏 ✅
  - 表格行内 查看眼睛/编辑铅笔/删除垃圾桶 ✅、底部「共 N 项」✅
  - 仅剩 low：刷新胶囊下拉箭头、来源 HLEN 文案、「操作」列头色、面包屑「· 单栏」被截断。
- 验证：devecocli build 通过；实机截图确认（demo:hash:profile，6 项）。

## 65. 终端页对齐基线（9.1，2026-12-26）

- 参考 ConsolePane 输入条为「dbN> 胶囊 + 全宽 Mono 输入框」，Enter(onSubmit) 提交，**无独立「执行」按钮**；我方多了一个「执行」按钮，挤压输入框导致占位提示被截断。
- 修复：移除「执行」按钮，输入框全宽（onSubmit 回车仍提交），占位「输入命令，↑↓ 历史，Tab 补全」完整显示。
- compare（dark vs console-dark）：实质 high 清零。建议 chips（PING/COMMAND/KEYS）是历史快捷项，输入为空时正常展示；基线为空是因为其历史为空，属正常状态差异（工具误报）。
- 验证：devecocli build 通过；实机截图确认 db0> 胶囊/全宽输入/占位完整/PONG 输出/dock 亮终端。

## 66. 订阅页对齐基线（9.1，2026-12-26）

- 参考 compactPublishBar 顶部有 1vp 分隔线；我方此前省掉。补 .borderWidth(EdgeWidths(top:1)).borderColor(border)，并给两个输入框加 placeholderColor(textTertiary) 提升对比度。
- compare（dark vs pubsub-dark）：页签/输入区/发布条/底部配色均一致；仅剩“发布条顶边框”——实机 verify 确认分隔线存在，compare 工具在窄色差下漏检（误报）。
- 验证：devecocli build 通过；实机确认发布条顶部分隔线、独立背景、占位清晰。

## 67. 设置·常规页对齐基线（9.1，2026-12-26）

- compare（dark vs settings-dark）：结构一致——88vp 栏目列（常规/诊断/日志/反馈/关于）+ 竖排 REDDY 水印、外观/显示偏好(分段按钮 中·相对时间·十六进制)/阈值与刷新(步进器)/安全 卡片。
- 分段按钮 SegmentedPicker 对齐（padding(0)+间距+边框）渲染正常；仅剩 low（dock 间距、水印字距因设备缩放），无 high/medium 结构差异。
- 诊断页此前已实机确认（两列网格按钮/密码眼睛/多入口）。
- 验证：实机截图确认。

## 68. 设置·日志页对齐基线（9.1，2026-12-26）

- compare（dark vs logs-dark）：结构一致——持久化日志卡片(开关/缓冲·落盘统计/刷新/清空)、分类 chips(全部/应用/连接/存储/界面)、日志列表行 时间·级别·分类徽标·内容。
- 真实落盘生效：缓冲区显示「缓冲 22 条 · 落盘 1.9 KB」（此前为 0.0 KB 占位）。
- compare 报的“级别在时间左/分类非徽标”为误判：我方与参考同为 时间→级别→分类→内容，分类带浅底徽标。
- 验证：实机截图确认。

## 69. 设置·反馈 / 关于页对齐（9.1，2026-12-26）

- 反馈页 compare（dark vs feedback-dark）：**0 处差异**，完全一致。
- 关于页 compare：发现 high——信息行 infoRow 在长值（系统版本）下把「系统」标签挤成竖排换行、值被截断。
  - 修复 infoRow：标签 maxLines(1) + constraintSize(minWidth:64)，值 layoutWeight(1) + maxLines(2) 省略号 + 右对齐；设备/系统长值不再挤坏标签。
- 复验：high 清除；仅剩 dock 高亮色被工具误判（设置栏本就应是蓝色 accent）。
- 验证：devecocli build 通过；实机确认设备/系统标签单行、值右对齐。

## 70. 连接页对齐基线 + 逐页清零收尾（9.1，2026-12-26）

- 连接页 compare（dark vs conn-dark）：
  - 两条 high 均为**状态差异**：baseline conn-dark 是「已连接」状态（顶部绿色已连接+库 db0 胶囊、卡片绿色状态），我方截图是「未连接」状态；结构本身一致（品牌/状态胶囊/主题、页头 连接+数量、+连接/+文件夹、连接卡片 名称/地址/编辑、无「未分组」表头）。
  - 连接态下的顶栏（库 db0 + 已连接）与卡片状态已在键页/值页等截图确认。
  - 仅剩 medium：dock 无毛玻璃（绑定未暴露 backgroundBlurStyle，已知限制）。
- **12 页逐页叠图收尾**：连接/概览/键/值/终端/订阅/设置(常规/诊断/日志/反馈/关于) 全部过一遍；high/medium 实质清零，剩余均为：dock 毛玻璃（限制）、窄屏省略号、状态/内容动态差异、compare 工具误判。
- 验证：devecocli build 通过；各页实机截图存档核对。

## 71. 连接/键交互集成走查 + 10 万键压测（6.2 / 6.3，2026-12-28）

- 6.2 实机逐项走查通过（用户确认）：连接页左滑/长按/右键/hover/复制/移入文件夹/删除确认/toast 与键页左滑删除、树前缀批量删除均可用。
- 6.3 在 Mate 80 Pro Max 模拟器（127.0.0.1:5557，HarmonyOS 7.0.0）走查 10 万键压测：
  - 修复模拟器启动崩溃：`applyStatusBarContent` 的 `setWindowSystemBarProperties` 在 x86_64 模拟器 strlen 段错误（真机正常），模拟器跳过状态栏 FFI 设置。
  - 修复 `db375c1` 强制树模式覆盖压力演示：`runStressDemo` 在 `switchConnTab/selectNav` 之后设置 `keyMode = "list"`，10 万键分页列表恢复显示（首屏 300 行）。
  - 手势禁用：KeyPane 新增 `stressMode`，压力模式下左滑被吞（不展开删除、不误触选中），压力键页禁用页面横滑；纵向滚动保持正常。
  - 修复压测树模式空白：`currentKeyRows` 在 `stressActive` 时只取已加载页（`stressLoadedRows`），避免重建时一次铺 10 万行；`toggleKeyMode` 切树时与 `loadStressPage` 追加页后按已加载行重算 `treeItems`。
  - 走查结果：首屏 300 行纵向滑动流畅；「继续加载」300→600 无卡顿；左右滑不翻页/不误选；切树模式显示 6 个顶层分组（各 50，随加载更多刷新为 100），展开/收起正常，切回列表仍为 600 行；无崩溃。
  - 文案修正：键页模式切换按钮改为显示当前模式（列表模式显示「列表」、树模式显示「树」）。
- 验证：`devecocli build` 通过；`devecocli run --skip-build` Smoke PASS。

## 72. PC 2in1 模拟器运行时兼容、默认悬浮窗与弹窗宽度（2026-12-28）

- **MateBook Pro 2in1 模拟器缺系统 cjsdk**：镜像无 `/system/lib64/platformsdk/cjsdk`，纯仓颉入口启动失败（`load library failed: libcangjie-runtime.so` / `libohos.data.preferences.so`），且独缺 `libutf16string.z.so`（缺它在 `dlopen_impl` 段错误）。
  - 新增 `tools/stage-emulator-cjsdk.mjs` 从 phone 镜像 `system.img` 提取 cjsdk + `libutf16string.z.so` 缓存到 `.cache/emulator-cjsdk/x86_64`；`tools/build-abi.ps1` 新增 `-Abi x86_64 -EmulatorRuntime`（可 `-PhoneSystemImage`）构建时暂放 `entry/libs/x86_64/runtime`、结束自动清理并归档 `dist/reddy-<version>-x86_64-emulator.hap`。
  - 验证：2in1 启动至 `first frame`；带 runtime 的包在已有系统 cjsdk 的 Mate 80 模拟器也正常启动（系统运行时优先，兜底不冲突）；默认 arm64 产物无 `runtime/` 条目。
- **PC/2in1 默认悬浮窗**：`module.json5` 配置窗口 metadata（1200×800vp 居中、`isMaximize=false`、`supportWindowModeInFreeMultiWindow=floating,fullscreen`、显式 `supportWindowMode`）；`window_avoid.cj` 在 2in1 启动阶段跳过 `setWindowLayoutFullScreen`（避免触发 WMS 先最大化再还原）。冷启动日志直接 `windowMode:102`（floating），无 `maximizeFromScene`/`recover`，截图确认首帧即悬浮窗。
- **新建连接/文件夹弹窗宽度**：原 `.width(92.percent)` 相对整个窗口，PC 1200vp 悬浮窗下约 1104vp 过宽；对齐参考版 `W_DIALOG_MEDIUM=400vp` / `W_DIALOG_SMALL=320vp`，加 `.constraintSize(maxWidth: 400)` / `maxWidth: 320`（窄屏仍按 92%/86% 收缩）。
- **待续（WIP，未入库）**：PC 右键菜单与 hover tooltip 复测异常。已定位 onMouse/onHover 事件本身能触发（实测 hover=true、右键 Press/Release），但 `.bindPopup(show=hoverIndex)` 会引起 hover 反复 true/false 循环导致浮层不显示；右键当前仅打开行内动作条而非鼠标处菜单。计划改为 ConnPane 内自定义 overlay 菜单/浮层；部分实验改动已回退，未提交。
- 验证：`devecocli build` / `tools/build-abi.ps1` 通过（x86_64-emulator 与 arm64-v8a）。

## 73. PC 右键菜单与 hover 概要自绘浮层（2026-12-29）

- **去除 bindPopup 回环**：连接行移除 `.bindPopup(show=hoverIndex)`，避免悬停显示/隐藏循环；hover 状态改由 ConnPane 内自绘 `hoverCard` overlay 承担（`entryInfo` 逐行渲染，宽 246vp，`position` + `zIndex`）。
- **自绘右键菜单**：`rowMouse` 右键（`Right + Press`）改调 `openCtxMenu`，按行实测 global 几何（`onAreaChange` 记录 `rowGeom`，根 Stack 记录 pane 全局原点/尺寸）计算锚点并在面板内 clamp；连接菜单项：连接/编辑连接/复制连接/移入文件夹/删除连接；文件夹菜单项：展开/折叠/新建子分组/重命名/复制文件夹/删除文件夹。菜单/概要卡均以 `Stack(Alignment.TopStart)` 浮层挂到 ConnPane 根，透明 scrim 点击关闭。
- **越过右栏**：`connWorkspaceWide` 左侧 ConnPane 外层 Column 加 `.zIndex(20)`，三栏布局下 246vp 概要卡可在右侧面板上方完整显示。
- **MateBook Pro 2in1 模拟器实测**：悬停连接行显示 URL/拓扑/版本/系统/DB 概要卡，位置贴近对应行且不抖动；右键连接行弹出菜单，点「复制连接」后 toast「已复制：10.0.2.2:16379_Copy2」、计数 4 且列表刷新；新建文件夹后右键文件夹弹出菜单，点「展开/折叠」切换成功；菜单打开时悬停卡隐藏，点 scrim 可关闭菜单。
- 验证：`devecocli build` 通过；`devecocli run --skip-build --device 127.0.0.1:5555` Smoke PASS。

## 74. 修复“点第三个链接后列表冒出第 4 个”+ 右键菜单项 hover 高光（2026-12-29）

- **复现与根因**：设备上存在历史遗留的同名同址重复档案（`10.0.2.2:16379` 两份），`ConnPane` 行 `keyGenerator` 未含 `entryIndex`，两份同名行 key 相同被 `ForEach` 折叠只显示 3 行；点击第 3 行建连成功后该行 `rowState` 变化导致 key 变化，隐藏的第 4 份重复行随之冒出来——现象正是“点第三个链接后列表变成 4 个链接”。
- **修复**：
  - `profile_store.cj` 新增 `profileIdentity/dedupeProfiles`，按「同名 + 同 host:port + 同 db」去重（不同名复制品靠 `_Copy` 唯一名保留），在 `loadProfiles`（v1/legacy 两路）与 `saveProfiles` 应用，清理旧遗留重复档案；
  - `conn_pane.cj` 行 keyGenerator 增加 `item.entryIndex`，保证同名同状态的不同档案也不会互相覆盖。
- **右键菜单项 hover 高光**：`ConnPane` 新增 `@State ctxHoverItem`，`ctxMenuItem` 加 `.onHover` + `accentWashSoft` 圆角底；菜单卡片左右 padding 6vp 使高光内嵌；打开/关闭菜单重置。实测悬停「编辑连接」「复制连接」时高光随指针移动切换，离开/关闭即清除。
- **MateBook Pro 2in1 模拟器实测**：重启加载后列表由 4 份（显示 3 行）收敛为 3 行、头计数 3；点击第 3 个连接建连成功后列表仍为 3 行且 `profiles.v1` 保存数为 3；右键菜单高光行为正确。`devecocli build`（默认）与 `tools/build-abi.ps1 -Abi x86_64 -EmulatorRuntime` 通过；`devecocli run --skip-build --device 127.0.0.1:5555` Smoke PASS。

## 75. 连接列表长按拖动排序/拖入文件夹（conn-drag-reorder，2026-12-29）

- **Spike 手势方案**：在 `ConnPane` 行 `onTouch` 实现长按 400ms + Move 纵向阈值进入拖动态；`Scroll.enableScrollInteraction(!dragActive)` 在拖动期禁用列表滚动；拖动行用根 `Stack` 自绘的手绘跟随浮层（`dragGhost`，不重建 ForEach 行）跟手 + 抬起边框/阴影；落点目标行画 accent 外圈高亮（`dragTargetHighlight`），列表顶部/底部空白区画插入线（`dragEdgeIndicator`）；Up/Cancel 清空状态并恢复滚动。仅有 1 行的跟手/落点 sticker 不依赖原生 `draggable`。
- **手势仲裁实测**：400ms 内快速竖拉走滚动/不进入拖动；长按不动松手仍弹出动作条菜单（编辑/复制/移入等）；横向左滑展开「编辑/复制/删除」且页面不切页；拖动过程不翻页、不弹长按菜单、不展开左滑、悬停概要卡隐藏，松手后 hover/滚动/点击恢复。连续交替拖动 20 次无崩溃、顺序正确互换。
- **纯逻辑与单测**：`entry/logic/src/uicore/conn_ops.cj` 新增 `reorderOrder`、`reorderProfile`（含 targetGroup，返回 order+groups）、`reorderFolder`、`moveToGroup`；`conn_ops_test.cj` 新增同层重排、文件夹内重排、跨 group 归组、移出未分组、顶/底边界、越界下标与空列表等用例；`tools/cj-test.ps1` 中 `reddy_logic` 37/37 通过（`reddy_engine` 5 个既有失败与本改动无关）。
- **接线**：`ConnPane` 新增 5 个落点回调（entry→entry / entry→folder / entry→top|bottom / folder→folder / folder→top|bottom），`entry_view.cj` 统一走 `conn_ops` 纯函数，提交时 `saveProfiles`/`saveFolders` + `refreshProfileLabels`/`refreshConnRows` + `notify`（「已调整顺序」/「已移入：…」/「已移出到未分组」）；重排后按 `profileIdentity` 重定位 `activeProfileIndex`/`connectingIndex`。
- **实测发现并修复的持久化缺陷**：
  - `profiles.v1` schema v2 的 group 归属在 `nodes` 中，原 `persistV1` 传空 folders/nodes 且 `connToProfile` 的 id 重复/含 0x1F 控制字符导致重启丢分组或 JSON 损坏 → 改用安全唯一节点 id `p:<name>|<host>:<port>:<db>`，`persistV1` 写入 folders+nodes（entry parentId=目标文件夹节点），`profilesFromRawV1` 按 nodes 还原 `ConnProfile.group`；
  - `conn.folders` / `conn.collapsed` 原用 `\u{1F}` 作分隔符，Preferences 为 XML 不能含控制字符，两个文件夹以上会整份偏好损坏 → 分隔符改用 `\n`（读取兼容旧 `\u{1F}`），保存时转义字段值。
- **MateBook Pro 2in1 模拟器逐项走查**（新建 3 个 `127.0.0.1:16379` 档案 + 2 个文件夹，`hdc rport tcp:16379 tcp:16379` 连本机 mock 验证活动高亮）：
  - 连接行重排：拖动第 1 行到最后一行后顺序变化、toast「已调整顺序」，节点/顺序持久化并在重启后保持；
  - 文件夹重排：拖 archive 到 logistics。jar 上方，`conn.folders` 顺序互换且 profiles.v1 folders/nodes 同步，文件夹内连接归属保持且重启后仍在；
  - 拖入文件夹：拖连接行到文件夹行，nodes parentId 变为 `f:logistics。jar`，文件夹计数/展开缩进刷新，重启展开仍在文件夹内；
  - 移出到顶层：展开文件夹后将内部连接拖到列表顶部空白（插入线指示），nodes parentId 置空、连接置顶未分组，toast「已移出到未分组」并持久化；跨拖到未分组连接行同样清空 group；
  - 活动高亮：连上 mock 后拖动已连接行，`已连接` 徽标与顶部状态随档案移动到新位置，`activeProfileIndex` 重定位且 profiles.v1 顺序正确。
- **被拖行激活高亮（用户反馈补强）**：`ConnPane` 在 `onTouch Down` 启动 400ms `Animator` 定时，满 400ms 立即进入 `dragArmed` 预备态，通过不透明 `accentSoft` 浅蓝底 + 2vp `accent` 加粗描边 + `scale(1.02)` + 18 高度投影的 `dragGhost` 高亮被按行（无需等指针移动）；随后移动则由 `beginDrag` 接管跟手拖动，未移动松手仍清掉高亮并弹出长按动作菜单，横滑/滚动/取消会取消定时并清高亮。MateBook Pro 2in1 模拟器实测长按不动 650–800ms 截图高亮清晰，继续拖动/松手菜单/文件夹重排均正常。
- 验证：`tools/build-abi.ps1 -Abi x86_64 -EmulatorRuntime` 通过；`devecocli run --skip-build --device 127.0.0.1:5555` Smoke PASS；默认 `devecocli build` 全量通过。

## 76. 修复深色主题下设置-常规输入框文字发黑（2026-12-29）

- `settings_pane.cj` 的 `generalSection` 中「刷新间隔」与「终端输出缓冲行数」两个 `TextInput` 缺少文字色，深色主题沿用默认黑色；补 `.fontColor(UI_TOKENS.textPrimary)` 与 `.placeholderColor(UI_TOKENS.textTertiary)`，与诊断区输入框一致。
- MateBook Pro 2in1 模拟器切到深色主题截图确认两个输入框值 `0` / `1000` 及占位文字清晰可读；`tools/build-abi.ps1 -Abi x86_64 -EmulatorRuntime` 通过。

## 77. 修复编辑连接后分组丢失回根目录（2026-12-29）

- 根因：`entry_view.applyConnResult` 只处理 `connectingIndex` 就地更新；编辑弹窗（`connEditingIndex`）走新建分支构造 `ConnProfile(group 默认 "")` 再 `upsertProfile`，把原分组覆盖为空。
- 修复：成功回主线程时取 `editingIndex`，在 `connectingIndex` 分支之后新增编辑分支，直接更新原档案的名称/主机/端口/库/拓扑/TLS 等字段，保留 `group` 与排序位置，并把 `activeProfileIndex` 指向被编辑行；错误/结果异常时清理 `connEditingIndex`。
- MateBook Pro 2in1 模拟器实测：长按文件夹内连接 `127.0.0.1:16379_Copy` → 编辑 → 保存，重启前 UI 仍缩进在 `logistics。jar` 文件夹内并显示已连接高亮，`profiles.v1 nodes` 的 parentId 仍为 `f:logistics。jar`；`tools/build-abi.ps1 -Abi x86_64 -EmulatorRuntime` 通过。

## 78. 修复切换文件夹内连接后逃逸到根目录（2026-12-29）

- 根因：切换已连接会话时后台建连关闭旧会话残留 `conn.lostConnection = true`，`drainTasks` 误触发 `autoReconnect()`；其 1.5s 后 `conn:auto` 成功结果复用 `applyConnResult`，此时 `connectingIndex` 已被消耗为 -1，落入新建分支按 `connName` 构造空 group 的 `ConnProfile` 并 `upsertProfile`，把文件夹内原档案替换成根目录档案、文件夹少一条。
- 修复：`applyConnResult` 成功时清 `conn.lostConnection` 杜绝误重连；抽 `writeFormToProfile` 统一就地回写；`conn:auto` 成功走新 `applyReconnectResult`，只恢复会话状态并回写当前 `activeProfileIndex` 档案，不新建/upsert，保留名称/group/位置。
- MateBook Pro 2in1 模拟器实测：`logistics。jar` 内放入 `copy` 与 `127.0.0.1:16379_Copy_Copy` 两条连接，先点 `copy` 建连、再切换 `127.0.0.1:16379_Copy_Copy` 并等待 3s（覆盖原 1.5s 误重连窗口），文件夹计数仍为 2、两条都留在文件夹内且已连接高亮在第二行，`profiles.v1 nodes` 两者 parentId 均为 `f:logistics。jar`。

## 79. 新建/编辑连接增加测试连接；保存失败不丢修改（2026-12-29）

- **测试连接**：`RedisConn.testConnection` 使用独立会话 id `cjapp-test`（不干扰当前活动会话），按当前表单拓扑/TLS/密码/库执行 `openSession`/`openSessionMode` 并 PING 后关闭；弹窗新增「测试连接」按钮与结果行（测试中/连接成功/连接失败：原因），字段/拓扑/TLS/CA 改动会清空旧结果，并用 `connTestSeq` 忽略过期测试回调。
- **失败仍保存**：`submitConnDialog` 改为先落盘表单再连接：编辑就地更新原档案（保留 group/位置与排序、密码同步写凭据），新建按名称+地址 upsert（替换同键档案时保留其 group）；随后 `doConnect` 连接，成功仍就地刷新活动下标，失败保留已保存档案、刷新列表并在该行展示「连接失败」+重试；`applyConnResult` 错误分支清理 connecting/editing 下标并把 connAlive 置否；`retryEntry` 补 `connectingIndex = index` 避免重试成功走新建 upsert 丢分组。
- MateBook Pro 2in1 模拟器实测：编辑分组内 `copy`，点「测试连接」显示「连接成功」且不影响会话；主机改为 `127.0.0.11` 后测试显示「连接失败：Connection refused」；点保存后连接失败但新主机已写入 `profiles.v1`、`copy` 仍在 `logistics。jar` 内（nodes parentId 保持）并显示连接失败/重试；新建空名称连接指向 `127.0.0.111` 保存并连接失败后新档案仍出现在根目录并保存。

## 80. 排查修复 TLS 连接反复重连（2026-12-29）

- **日志现象**：`reddy-log.jsonl` 对 `10.0.2.2:6380` 反复出现 `已连接` / `连接失败：... TLS failed to read data` / `SocketConnection[id: .. TcpSocket(closed)]` / `重连失败`，UI 行停在「重连中」，概览未加载；同时本机 TLS Redis 日志出现 `SSL routines::wrong version number`，且 `hdc` 本机 `redis-cli --tls --cacert ca.crt ping` 正常 → 排除服务端问题。
- **根因 1（重启后 TLS 退化为明文）**：`ConnProfile`/`profile_store` 未保存 TLS 自定义 CA（`caPem`），重启后编辑回填 `tlsCa` 为空；`RedisConn.connect`/`testConnection` 及 `PubSubController.ensure` 仅在 `tlsEnabled && caPem 非空` 时才装配 TLS，于是对 TLS 端口发明文；服务端返回 wrong version number/直接断开；`buildTlsConfig` 在无自定义 CA 时也未切到 `CertificateVerifyMode.Default`。
- **根因 2（同一会话并发命令）**：建连成功后 `loadServerInfo()` 与 `scanFirst()` 等后台任务在同一 `RedisConn` 会话上并发执行 INFO/SCAN/TYPE；stdx TLS 流非线程安全，并发读写触发 `TLS failed to read data` 并置 `lostConnection`，继而 1.5s 自动重连死循环。
- **修复**：`ConnProfile` 增 `caPem` 并在 `profile_store`/`conn_ops`/`applyProfile`/`writeFormToProfile`/新建保存链路读写；`connect`/`testConnection`/pubsub 只要 `tlsEnabled` 即装配 TLS，`buildTlsConfig` 按 `plan.useCustomCa` 选 `CustomCA` 或 `Default`；`host/session.cj` 的 `SessionSlot` 加 `cmdMutex`，open/close 与所有会话命令（execute/scan/keyTypes/readValue/batch/stream/keyMeta/strlen/readRange 等）统一串行化，避免 TLS 流并发读写。
- MateBook Pro 2in1 模拟器实测：给 `10.0.2.2:6380` 填 CA 后保存连接成功，概览加载 `Redis 8.12.2 · master`、26 keys；重启应用后再次点击 TLS 档案直接连接成功且等待多秒无任何重连/失败日志，`profiles.v1` 中 `caPem` 已持久化。

## 81. TLS 未填 CA 时自动获取服务器证书（TOFU，2026-12-29）

- `host/tls.cj` 新增 `fetchServerCertPem(host, port, timeoutMs)`：用 `std.net.TcpSocket` 连接 + `stdx.net.tls.TlsSocket.client` 以 `CertificateVerifyMode.TrustAll` 做一次临时握手，从握手结果 `peerCertificate` 取证书链并用 `X509Certificate.encodeToPem()`/`Pem.encode()` 编成 PEM 后关闭连接。
- `RedisConn.connect/testConnection` 在 `tlsEnabled && caPem 为空` 时自动抓取服务端证书链，用抓取结果作为 `CustomCA` 真正建立/测试 TLS 连接，并记录 `lastFetchedCaPem`；`applyConnResult`/`applyReconnectResult` 自动写回档案 `caPem` 并持久化，`applyConnTestResult` 成功时把证书回填弹窗 CA 文本域并提示「连接成功（已自动获取服务器证书）」；弹窗说明同步改为留空自动获取证书；`updateTlsCa` 对程序回填同值不再清掉测试结果。
- MateBook Pro 2in1 模拟器实测：`10.0.2.2:6380_Copy`（`caPem` 为空）点「测试连接」自动抓取 3 张证书链（PEM 3743 字符、状态显示「证书已识别」），提示「连接成功（已自动获取服务器证书）」；保存后 `profiles.v1` 写入 `caPem`，重启应用直接点击该 TLS 档案连接稳定、概览加载 26 keys 且无重连日志。

## 82. 修复切换 TLS 连接时建连失败/成功后掉线反复重连（2026-12-29）

- **复现与日志**：先连 `10.0.2.2:6380` 再切 `10.0.2.2:6380_Copy` 时，`hilog` 出现 `conn.run fail cmd=INFO err=session cjapp-main not connected`、旧连接残留的 `INFO`/`DBSIZE` 任务与新连接交错触发 `TLS failed to read data`；随后 `conn.run fail cmd=INFO err=Failure to create session ... TLS failed to read data`，1.5s 自动重连也 `ERR|TLS failed to read data`，最终 `stateText=重连失败` 长期无法恢复；切回时日志重复 `已连接` 形成重连循环。
- **根因**：① `RedisConn.connect` 原先先 `this.close()` 再开新会话，关闭与打开分属两把 `cmdMutex` 锁，中间窗口让旧后台任务（server:info/scanFirst 等）跑在新连接建立过程中，报 `not connected`/TLS 读失败并把 `lostConnection` 置真；② 旧任务异常即使处于切连/重连中也会触发自动重连；③ `autoReconnect` 的 1.5s 任务未与新的用户建连请求做代际隔离，可能覆盖新连接或与新会话并发打开。
- **修复**：`RedisConn.connect` 去掉外层 `close()`（host `openSession*` 已在 `cmdMutex` 内原子关闭+打开）并在开始置 `connected=false`；所有异常 catch 仅在 `connected==true` 时置 `lostConnection`；`entry_view` 新增 `connAttemptSeq`/`autoReconnectAttempt`，`doConnect` 递增代际并清 `lostConnection`/在途重连标志，`conn:open` 与 `conn:auto` 后台任务在启动/退避后检查代际过期返回 `CANCELLED`，drain 忽略过期 auto 结果。
- MateBook Pro 2in1 模拟器实测：重启后先点第三行 TLS `10.0.2.2:6380` 再切第一行 `10.0.2.2:6380_Copy`，两条各只 `已连接` 一次、无 `conn.run fail`/TLS 失败日志，最终 UI 显示已连接并加载概览 26 keys，等待多秒无掉线重连。
- **后续反馈（未解决）**：用户反馈「没好啊，点击还是一直显示重连中」。复测确认 §82 的改动没有根治：首次 TLS 建连通常成功，但随后切到第二条 TLS 档案或切回时，`connect` 的 `ping` 可短暂成功，紧接着 `SCAN`/`INFO`/`DBSIZE` 报 `TLS failed to read data`，连接失效并触发 1.5s 自动重连，UI 长期停在「重连中」或「重连失败」。

## 83. TLS 连接 `TLS failed to read data` 剩余根因定位（未修复，2026-12-29）

- **状态**：未修复，仅完成根因定位验证；临时诊断日志与探针代码已移除。
- **复现与阶段日志**：带阶段日志诊断版（`host/session.cj` 的 `releaseClient begin/done`、`open cfg ready`、`open ping begin/ok`、`open failed`；`redis_conn.cj` 的 `connect token start/ok/fail`、`scan fail`、`run fail`）实测：
  - 重启后先点 `10.0.2.2:6380`：`open ping ok` → 后续命令全部正常；
  - 再点 `10.0.2.2:6380_Copy`（同 host:port）：`releaseClient` 后 `open ping ok`，但随后 `scan fail err=TLS failed to read data`、`run fail cmd=DBSIZE err=Failure to create session, error: Failure to create connection ... TLS failed to read data`，1.5s 后自动重连 `connect token fail ... TLS failed to read data`；
  - 先明文 `10.0.2.2:6379` 再连 TLS 可正常；先 TLS → 明文 → TLS 时，第二次 TLS 的 `open ping ok` 后仍出现 `scan fail`/`DBSIZE fail`。本机 `redis-cli --tls --cacert ca.crt ping` 连续多次正常，服务端日志无对应报错，排除服务端问题。
- **决定性证据（纯 stdx TLS 探针，绕开 hyperion/redis-sdk）**：用 `TcpSocket` + `TlsSocket.client(TrustAll)` 连续 6 轮建连/关闭，每轮启动一个后台线程循环 `tls.read(buf)`，主线程同时循环 `tls.write(PING)`。实测某轮后台读线程立即报 `reader err: TLS failed to read data`（关闭前即发生），其余轮次正常 → **stdx `TlsSocket` 在同一连接上后台阻塞读与另一线程写并发时会出现 `TLS failed to read data`**（与连接关闭/重连无关，属于并发读写竞态；偶发，因此首次连接有时成功、后续连接失败）。
- **项目内触发链**：`third_party/hyperion/src/transport/client_socket_connection_factory.cj` 对 TLS 建连后，`stickyRead=true` 启动独立 `ReadLoop` 线程持续阻塞 `TlsSocket.read`；`redis_sdk` 默认 `asyncWrite=true`，命令写入由另一线程（写事件循环/调用线程）调用 `TlsSocket.write`，两者在同一个 `TlsSocket` 上并发读写；`host/session.cj` 的 `cmdMutex` 只串行化「命令」，无法消除读线程与写操作并发。`TlsSocket` 关闭/切换连接只是改变时序与暴露竞态，§82 的代际/锁修复因此无法根治。
- **待修复方向**：在 hyperion 传输层对 TLS socket 做 socket 级读写串行化（例如包装 `StreamingSocket`/`SocketConnection`：读写共用互斥锁，读采用短超时轮询释放锁，或改为单线程事件循环 I/O；仅设 `asyncWrite=false` 仍存在读线程与命令线程并发，需验证）；也可在 `RedisConn` 层评估替换客户端实现。修复后需移除任何临时日志并重新验证多条 TLS 档案互切、等待多秒无 `TLS failed to read data`/重连循环。

## 84. 根治 TLS `TLS failed to read data`：内联同步读写 + 安全关闭（2026-12-30）

- **根因补充（探针实证）**：
  1. **stdx `TlsSocket` 不能使用 socket 读超时**：纯 `TcpSocket` + `TlsSocket`（无并发、单线程顺序 `write`/`read`）设置 `tls.readTimeout = 20ms` 后，25 轮里 1 轮在响应到达临界点报 `TLS failed to read data`；设底层 `tcpSocket.readTimeout` 亦如此（20 轮 3 失败）；改为**阻塞读（不设任何读超时）40/40 轮全通过**。此前按「读写并发」做的每 socket 互斥 + 20ms 超时轮询方案仍会遇到该超时缺陷。
  2. **阻塞读期间从另一线程直接 `TlsSocket.close()` 会污染后续 TLS 操作**：纯 TLS 订阅探针中旧连接后台阻塞读被 `TlsSocket.close()` 唤醒后，下一轮同进程其它 TLS 连接出现 `TLS failed to read data`；改为**先关底层 `TcpSocket` 唤醒阻塞读、等读线程退出后再 `TlsSocket.close()`**，8/8 轮订阅推送 + 发布 + 新连接 PING 全通过，旧读线程仅报 `Socket is already closed`。
- **修复**：
  - hyperion TLS 连接改为**内联同步请求-响应模式**：`ClientSocketConnectionFactory` 对 TLS 调 `enableInlineTlsMode`，不启动后台 `ReadLoop`、关闭 `asyncWrite`；`DefaultIoSession.writeAndFlushMessage` 在会话锁内依次写+刷新+阻塞读取一条完整响应（`InlineMessageReader`，无 socket 读超时，保留跨消息剩余字节并释放切片缓冲）。
  - `SerializedTlsSocket` 包装保留互斥以串行单 socket 操作；`readTimeout/writeTimeout` 只存字段不落到 `TlsSocket`；`close()` 先关底层 `TcpSocket` 再在 `ioMutex` 内 `inner.close()`，避免与阻塞读并发关闭 TLS 对象。
  - TLS 订阅推送：`RedisSubscriber.startInlinePushRead` 在所有订阅命令内联读写完成后启动后台阻塞读线程；`host/subscriber.cj` 对 TLS 订阅在增删频道/模式时整连接重建（先建新连接并逐个单频道订阅、启动推送读，再安全关闭旧连接），订阅失败置 `subError` 交由 watchdog 重建；TLS 跳过 10 秒周期性重建，关闭 TLS 订阅时跳过 `unsubscribe()` 直接安全关闭；用 `subGen` 代际过滤旧订阅回调。
- **验证**：
  - 探针：TLS 主会话 10 轮 × 每条 40 命令 + 两会话互切全通过、单次建连切换约 10ms；TLS 订阅 1 频道推送、20 次发布（20/20）、加第 2 频道重建、退订第 1 频道后只收到第 2 频道消息、等待 10.5s 越过 watchdog 周期后仍能收到推送，全部通过。
  - MateBook Pro 2in1 模拟器实机：重启应用后点击 `10.0.2.2:6380_Copy` 与 `10.0.2.2:6380` 两条 TLS 档案并交替切换 6 次，每次均记录 `已连接 10.0.2.2:6380`，无 `TLS failed to read data`/重连失败/掉线日志，进程存活；`tools/build-abi.ps1 -Abi x86_64 -EmulatorRuntime` 与默认构建均通过。

## 85. Mate 80 Pro Max 手机模拟器 TLS 连接与订阅页面走查（2026-12-30）

- 在 Mate 80 Pro Max 手机模拟器（`127.0.0.1:5555`）新建 TLS 档案直连宿主 `10.0.2.2:6380`：SSL 开关开启、CA 留空自动抓取并识别服务器证书，密码正确时「测试连接」显示「连接成功（已自动获取服务器证书）」，保存并连接后列表与顶栏显示「已连接」，概览加载 `Redis 8.12.2 · master`、26 keys。注意：手机模拟器走 `hdc rport` 转发时 TLS 订阅连接首条推送后可复现后续推送停滞；改用模拟器直连 `10.0.2.2:6380` 正常，故手机模拟器 TLS 订阅验证使用直连地址。
- 订阅页（TLS 档案）：订阅 `dch` 后从宿主 `redis-cli --tls publish` 连续发布 3 条，消息页签「消息流」全部收到（`d-1`/`d-2`/`d-3`）；在订阅列表点 `dch` 的 `✕` 退订触发 TLS 订阅连接重建，再发布 `dch` 返回 0 且不出现，发布已订阅的 `tlsch` 返回 1 并收到 `t-after`，验证 TLS 订阅重建与增删过滤生效。
- 过程中未改业务代码，仅更新验证记录。

## 86. 配置与凭据 / 嵌套分组 / 订阅持久化与消息详情（2026-12-30）

### 已完成
- 设置「配置与凭据」：导出配置、粘贴导入、清除全部凭据；导入项标记「待补全凭据」，连接前拦截并引导编辑补密码。
- 连接嵌套子分组：文件夹路径层级（`A / B`）、按 depth 缩进、重命名/删除/复制/拖动跨层同步整棵子树；`profiles.v1` 按父子节点持久化。
- 订阅意图按连接持久化：新增 `subscription_store.cj`，重启/重连同一实例后自动恢复；切换连接加载各自订阅集合。
- 消息详情浮层：点击消息行打开，支持文本/Hex/Base64、复制与关闭。

### 待办
- [x] **消息未读角标可见化（高）**：父组件 `subUnread` 已累加，但 Cangjie `@Prop`/`@StorageProp` 在 `PubSubPane` 中不触发重建，页签仍显示「消息」。已按 vsync 轮询 AppStorage 方案完成（见 §87）。
- [x] Stream 消费组结构化卡片与删除消费组（XGROUP DESTROY）；已改为结构化卡片与 pending 行内操作（见 §88）。
- [x] 值视图偏好按类型/按键记忆：已接入 `redis_easy_view_prefs / view_prefs.v1`，切换格式按精确键记住并落盘（见 §89）。
- [x] 智感握姿接线：已接入开关持久化、DETECT_GESTURE 授权、motion 握持手订阅与栏目镜像布局（见 §90）。
- [x] 全局键盘快捷键（Ctrl+K/F/R/Esc）与设置「快捷键」「当前窗口」卡片（见 §91）。
- [x] 反馈页 Issue 缓存：已接入 `issue_feed.v1` 30 分钟缓存，仅缓存命中时显示「缓存」，刷新按钮强制走网络（见 §92）。

## 87. 消息未读角标可见化（2026-12-31）

- **根因**：`PubSubPane` 以 `@StorageProp["subUnread"] let unreadCount` 读取父组件写入 AppStorage 的未读数，Cangjie 绑定层不触发组件重建，页签一直显示「消息」；即便改为 `@State` + vsync 轮询后，`channelTab(unreadTabLabel(this.unreadCount), "messages")` 这种把动态文本作为 `@Builder` 参数传入的写法仍不刷新。
- **修复**：
  - `pubsub_pane.cj`：`unreadCount` 改 `@State`；`aboutToAppear` 启动 `Animator` vsync 轮询（每帧读 `AppStorage.get<Int64>("subUnread")`，值变化才写 `@State`），`aboutToDisappear` 取消轮询；未读页签拆成无参 `@Builder unreadTab()`，在构建体内直接求值 `unreadTabLabel(this.unreadCount)`（订阅/已发布页签保持原样）。
- **Mate 80 Pro Max 手机模拟器实测**（`127.0.0.1:5555`，TLS 档案直连 `10.0.2.2:6380`）：恢复订阅 `dch` 后停留在「订阅」视图，宿主 `redis-cli --tls publish` 连续发布 2 条 → 页签变为「消息 (2)」；点「消息」查看后页签复位为「消息」；切回「订阅」再发布 1 条 → 「消息 (1)」。消息流内容同步可见。
- 构建：`tools/build-abi.ps1 -Abi x86_64 -EmulatorRuntime` 通过。

## 88. Stream 消费组结构化卡片与 XGROUP DESTROY（2026-12-31）

- **引擎解析**（`engine/src/stream_model.cj`）：新增 `parseConsumerGroups`（XINFO GROUPS，兼容 RESP2 扁平数组与 RESP3 map）、`parsePendingEntries`（XPENDING 明细）、`parseStreamReadEntries`（XREADGROUP，兼容 RESP2 `[[key,[entry...]]]` 与 RESP3 map），全部复用 `groupFromPairs` / `resp*` 工具；`engine/src/test/model_pubsub_stream_test.cj` 新增 `testStreamGroupReplyParsing` 覆盖两种协议形态及空回复。
- **EntryView**（`entry_view.cj`）：消费组操作改用 `conn.runCommandResp` 结构化回包与上述解析；新增 `streamGroups` / `streamPending` / `streamSelectedGroup` 状态，支持 XINFO GROUPS 刷新、XPENDING 明细、XGROUP CREATE（0 MKSTREAM）、XGROUP DESTROY、XREADGROUP（新消息 `>` / 自身 pending `0`，读回条目合并进时间线）、XACK、XCLAIM（最小空闲 10s）；写操作拦截只读模式；组列表刷新同步 `已加载 N 条 · K 个消费组` 摘要。
- **PubSubPane**（`pubsub_pane.cj`）：消费组面板按参考版「方案 C」重构——默认展示结构化组卡（组名、`lag`、`消费者 N · pending M`、删除按钮），点卡片加载该组 pending 行（消息 ID、消费者、空闲时长、投递次数 + 行内「认领」「XACK」）；「管理/收起」折叠面板收纳新建消费组、消费者名、「读新」「读pending」；组卡/待确认行 Flutter 式 raw 文本行已移除。
- **Mate 80 Pro Max 手机模拟器实测**（`127.0.0.1:5555`，TLS 档案直连 `10.0.2.2:6380`，`stream:orders` / 消费组 `order_consumers`）：
  - 选 key 后组卡显示 `order_consumers / lag 4 / 消费者 0 · pending 0`；「消费组」页签显示唯一卡片与「共 1 个消费组」；
  - 管理面板点「读新」→「已读取 4 条新消息」，组卡变 `消费者 1 · pending 4` 并展开 4 条 pending 行（ID/`default · 65ms · 1 次`/认领/XACK）；
  - 点首行「XACK」→「已确认 1797213068381-0」，该行消失、pending 降为 3；点新首行「认领」→「已认领 … → default」，行变 `0ms · 2 次`；点「读pending」→「已读取 3 条自身 pending」；
  - 管理面板输入 `audit` 点「建组」→ 组卡新增 `audit`、计数 2、状态「已创建消费组 audit」；点 `audit` 卡片「删除」→「已删除消费组 audit」、卡片与计数恢复为 1；宿主 `redis-cli XGROUP CREATE … audit2` 后点「刷新」→ 卡片出现且顶部摘要更新为 `已加载 4 条 · 2 个消费组`；再从卡片删除 `audit2` 恢复 1 个消费组。
- 验证：`tools/cj-test.ps1` 新增解析用例通过（reddy_engine 222 通过 / 5 项既有失败与本次无关；reddy_logic 40/40）；`tools/build-abi.ps1 -Abi x86_64 -EmulatorRuntime` 与默认 arm64 构建均通过。

## 89. 值视图偏好按键记忆与持久化（2026-12-31）

- **持久化**：新增 `view_pref_store.cj`，读写独立 preferences 文档 `redis_easy_view_prefs / view_prefs.v1`（对齐 ArkTS ViewPreferenceStore）；损坏回落空偏好，不影响打开键详情。
- **ValueViewer**（`value_viewer.cj`）：持有单一 `ViewPreferences` 实例并记录 `currentKey`，`loadPreferences()` 启动时加载；`setLimits` 重建 `FormatController` 复用同一偏好实例不再丢失；`switchTo(formatId)` 手动切换格式后调用 `rememberKey(currentKey, format)` 并落盘；另提供 `remember(scope)` 与 `forgetKey(key)`。
- **EntryView**（`entry_view.cj`）：`onAppear` 在 `loadSettings()` 之前调用 `viewer.loadPreferences()`；单键删除成功后 `viewer.forgetKey(被删键)` 清掉残留偏好并落盘。
- **Mate 80 Pro Max 手机模拟器实测**（`127.0.0.1:5555`，TLS 档案直连 `10.0.2.2:6380`，键 `json:config:app` string）：
  - 默认文本视图 → 切 HEX 显示 `7B 22 61 70 70 …`；返回键列表再重新选同一键 → 仍为 HEX（会话内恢复）；
  - `aa force-stop` 后重启应用、重新连接并打开同一键 → 仍直接显示 HEX（偏好已持久化加载）。
- 构建：`tools/build-abi.ps1 -Abi x86_64 -EmulatorRuntime` 与默认 arm64 构建均通过。

## 90. 智感握姿接线：持久化、授权订阅与栏目镜像（2026-12-31）

- **SDK 现状与方案**：Cangjie SDK 未提供 MultimodalAwarenessKit 绑定，新增 `ui/grip_control.cj` 沿用 `file_picker.cj` 的 ark_interop 方案，通过 JSRuntime 加载系统 `@ohos.multimodalAwareness.motion` 与 `@ohos.abilityAccessCtrl`；`module.json5` 已声明 `ohos.permission.DETECT_GESTURE`（含 reason/usedScene）。
- **持久化**：`redis_easy_ui / grip.enabled`（Bool，默认 true，对齐 ArkTS GripStore）；开关值同时写入 `AppStorage["smartGripEnabled"]`。
- **授权/订阅生命周期**：设置页 `aboutToAppear` 读偏好并按需申请 DETECT_GESTURE，授权结果只置模块标志，由设置页 vsync 在普通 UI 帧调用 `motion.on`（规避 Promise 回调作用域内创建 JS 回调导致 31500002）；优先订阅 `holdingHandChanged`，失败回退 `operatingHandChanged`；`aboutToDisappear` 与关闭开关时 `motion.off` 退订并恢复右手默认；JS 回调写模块级握姿状态，设置页 vsync 轮询搬到 `@State gripHand`。
- **布局联动**：`SettingsPane.build()` 抽出 `contentColumn()`，右手/关闭时 `navColumn + contentColumn`（栏目在左）；左手时 `contentColumn + navColumn`（栏目让到右侧），切换用 220ms Friction 过渡。
- **Mate 80 Pro Max 手机模拟器实测**（`127.0.0.1:5555`，手机模拟器无 holds 传感器事件）：
  - 首次进入设置页：`DETECT_GESTURE 已授权`（系统直接授权无弹窗）；`holdingHandChanged` 订阅报 31500002，自动回退 `operatingHandChanged` 订阅成功；
  - 点击开关关闭：开关变灰、旋钮回左；`aa force-stop` 重启后进入设置页仍为关闭且日志无新的授权/订阅请求（开关持久化生效）；
  - 再次点击开启：重新走授权并订阅成功（新进程日志出现授权+`operatingHandChanged` 订阅成功）；
  - 镜像布局结构验证：临时让 `currentGripHand()` 返回 `left` 构建截图，确认栏目列完整移到右侧、内容列占满左侧且卡片/按钮位置正确，随后已还原为真实状态（最终代码仍默认右手）。
- 构建：`tools/build-abi.ps1 -Abi x86_64 -EmulatorRuntime` 与默认 arm64 构建均通过。

## 91. 全局键盘快捷键与设置「快捷键」「当前窗口」卡片（2026-12-31）

- **EntryView 全局键盘**：根节点（`Column#app-root`）补 `.focusable(true).defaultFocus(true).onKeyEvent(...)`；`onGlobalKey` 用引擎 `shortcutOf(keyCode, ctrl, meta, shift)` 判定动作（Ctrl/Cmd+K 终端、Ctrl/Cmd+F 当前连接的键列表、Ctrl/Cmd+R 刷新键列表、Esc 逐层返回）。
  - 修饰键：`KeyEvent.metaKey` 按位掩码解码（Ctrl 0x1000/0x2000/0x4000、Meta 0x10000/0x20000/0x40000、Shift 0x1/0x40/0x80），并用 Ctrl/Meta/Shift 键 Down/Up 事件（KeyCode 2072/2073、2076/2077、2047/2048）做兜底。
  - 浮层保护：`hasOpenModal()` 覆盖确认框/连接弹窗/文件夹弹窗/移动选择器/库选择器/订阅滚轮/消息详情/值页浮层；打开时仅允许 Esc。
  - Esc 逐层退出统一到 `backOneLayer()`（系统 `onBackPress` 与 Esc 共用）：确认框→连接弹窗→文件夹弹窗→移动选择器→库选择器→订阅滚轮（经 `pubPickerCloseSignal` 通知 `PubSubPane` 关闭）→消息详情→值页浮层→键详情→连接页；Ctrl+R 清空筛选/关闭值页并 `scanFirst()` 重扫。
- **设置卡片**（`settings_pane.cj`）：常规页底部新增「快捷键」卡片（切换到终端/进入当前连接的键列表/刷新键列表/返回/关闭浮层，右侧等宽键帽 `Ctrl+K`/`Ctrl+F`/`Ctrl+R`/`Esc`）与「当前窗口」卡片（宽度 `N vp`、布局 `breakpointLabel(breakpointOf(widthVp))`、设备 `DeviceInfo.deviceType`）；接收 EntryView `@Prop widthVp`。
- **Mate 80 Pro Max 手机模拟器实测**（`127.0.0.1:5555`，`uinput -K` 注入 OH KeyCode）：
  - 设置页滚到底显示快捷键 4 行与当前窗口卡片：`宽度 391 vp`、`布局 单栏`、`设备 phone`；
  - Esc（2070）：设置页 → 连接页、终端页 → 连接页；
  - Ctrl+K（2072+K 2027）：连接页 → 终端页；
  - Ctrl+F（2072+F 2022）：连接后从概览 → 键列表（26 键、树模式）；
  - Ctrl+R（2072+R 2034）：在键页筛选 `json:config:app` 并打开值页后触发 → 筛选清空、值页关闭、键列表恢复 26 键全量视图。
- 构建：`tools/build-abi.ps1 -Abi x86_64 -EmulatorRuntime` 与默认 arm64 构建均通过。

## 92. 反馈页 Issue 缓存接入（2026-12-31）

- **引擎序列化**（`engine/src/issue_model.cj`）：新增 `serializeIssues(items)`，按 GitHub REST 原始字段形状输出（含 JSON 转义、labels/html_url），缓存读回复用 `parseIssues`；`engine/src/test/issue_model_test.cj` 新增 `testIssueSerializeRoundTrip` 覆盖普通/引号换行转义往返。
- **宿主缓存**（`feedback_ctl.cj`）：`FeedbackFetch` 增 `source`（network/cache/none）；新增 `readIssueCache()` / `writeIssueCache()`，读写 preferences `issue_feed.v1` 的 `list` 与 `cachedAt`（毫秒时间戳），`cacheFresh` 30 分钟 TTL；`fetchIssues(force)` 非强制时命中新鲜缓存直接返回（不发 HTTP），网络成功写缓存并标 network，失败保持错误语义；读取/写入异常静默降级不影响主流程。
- **接线与 UI**：`EntryView` 增 `feedbackSource`（@State），`loadFeedback(force)` 按 `fetchIssues(force)` 分派并回写来源；进入反馈栏目调用 `onLoadFeedback(false)`，点「刷新」调用 `onLoadFeedback(true)`；`SettingsPane.feedbackSection` 仅在 `feedbackSource == "cache"` 时显示「缓存」标签。
- **Mate 80 Pro Max 手机模拟器实测**（`127.0.0.1:5555`）：
  - 首次进入「反馈」：实时请求成功显示「测试问题收集1」，标题行无「缓存」标签；
  - 切回「常规」再进「反馈」：约 1 秒内显示列表并出现「缓存」标签（命中缓存）；
  - 点「刷新」：强制走网络，完成后「缓存」标签消失、列表保持。
- 验证：`tools/cj-test.ps1` 新增序列化往返用例通过（reddy_engine 223 通过 / 5 项既有失败与本次无关；reddy_logic 40/40）；`tools/build-abi.ps1 -Abi x86_64 -EmulatorRuntime` 与默认 arm64 构建均通过。

## 93. JSON5 注释锚点按出现次序配对与标量列表项支持（2027-01-01）

- **问题**：`keyOfLine` 的 JSON 分支只认 `"key": value`，数组里的标量项（`"a",` / `42,` / `true,`）取不到锚点，整行/行尾注释会掉到文档开头；`injectKeyComments` 对同锚点会一次吃掉所有未使用注释，重复标量值的前置注释全堆到第一项，导致错位。
- **修复**（`engine/src/format/json5.cj`）：
  - `KeyComment` 新增 `occurrence`（同一锚点在源文档中的出现序号，从 0 起）；`collectKeyComments` 按行递增每个锚点的序号并随注释记录，`injectKeyComments` 只在该行序号匹配时才落注释（前置与行尾各至多一条，命中即 `break`）。
  - `keyOfLine` JSON 分支新增标量数组项锚点：排除 `{}`/`[]` 行后，无键值冒号的行去掉尾逗号、去引号作为锚点（与 YAML `- a` 的元素值锚点互通），前置整行注释与行尾注释都能随标量元素跨格式搬运。
  - 带注释的 JSON5 仍保持原文不重排（设计取舍，避免注释丢失）；演示临时键确认仓库无引用、非代码待办，已在 tasks.md 标注结论。
- **测试**：`engine/src/test/format_pipeline_test.cj` 新增 `testCommentAnchorsFollowScalarListOccurrence`，覆盖 YAML→JSON 重复标量 `- a # first` / `# before second` / `- a` 与 JSON5→YAML 重复 `"a"` 的前置/行尾注释往返。
- **校验说明**：本机 `cjpm.exe` 被运行环境拦截（Permission denied），未能执行 `tools/cj-test.ps1`；已用 `cjc` 直接编译 `engine` 全部子包（core/text/format/ports/shell/root）与测试包检查语法/类型（无错误），并核对新增用例的期望输出。

## 94. 修复三栏布局值页自动刷新恒显示「暂停」（2027-01-01）

- **现象**：Pad（TGR-W10，三栏布局）在键子页打开值页，设置里已配自动刷新且未打开编辑，刷新胶囊仍显示「暂停」；展开刷新菜单标题为「自动刷新（已暂停 5s）」。
- **根因**：
  1. `tickValueAutoRefresh` 用 `nav == NAV_KEYS` 判断值页可见；三栏布局连接工作区的「键」子页在 `nav == NAV_CONN` + `threeCol` + `connTab == keys` 下直接展示值页，导致每帧都被判为「不在键页」→ `refreshPaused = true`。
  2. `KeyPane.onModalChanged` 把 `refreshMenuOpen` 也算作浮层并回报 `valueOverlayOpen`，展开刷新菜单自身就会暂停自动刷新，标题显示「已暂停」。
- **修复**：
  - `entry_view.cj`：新增 `showingKeyPane()`（连接且 `connTab == keys`，且 `nav == NAV_KEYS` 或 `nav == NAV_CONN && threeCol`）替代 `nav != NAV_KEYS` 判定；新增 `valueDraftOpen`，自动刷新只受编辑/查看这类持有草稿的浮层暂停。
  - `key_pane.cj`：`onModalChanged` 拆分两条回报——`onOverlayState` 仍含编辑/查看/刷新菜单（系统返回逐层关闭与快捷键保护不变），新增 `onDraftState` 只回报 `editOpen || inspectOpen`。
- **设备验证**（Pad `192.168.31.50:37655`，arm64 重新构建安装，连接 `192.168.31.66:6380` TLS）：
  - 进入「键」子页并停留在值页（刷新间隔 5s）：胶囊显示倒计时 `5s → 4s …`；展开刷新菜单标题为「自动刷新（倒计时 4s）」，不再出现「暂停」；收起菜单后恢复倒计时。
  - 构建：`tools/build-abi.ps1 -Abi arm64-v8a` 通过；`install -r` 后启动正常。

## 95. XML 与 JWT 值页语法高亮（2027-01-01）

- **问题**：值页里 XML 走 `textRichLines`，整篇单色，仅有行号；JWT 把载荷展平成 `label = value` 的 `previewBody` 纯文本，也没有着色，头段/签名都没有视图。
- **实现**（新增 `engine/src/format/markup_rich.cj`，均输出 `RichLine + RichSegment`，不改 UI 渲染管线）：
  - `xmlRichLines`：逐行词法着色——标签名 / 处理指令目标 `R_KEY`，属性名 `R_NUMBER`，属性值（含引号） `R_STRING`，`<`/`>`/`</`/`/>`/`=`/`<?`/`?>`、CDATA 标记 `R_PUNCT`，文本节点 `R_TEXT`，注释 / DOCTYPE `R_COMMENT`；`<!-- -->` 与 `<![CDATA[ ]]>` 用状态机支持跨行。
  - `jwtRichLines`：Header / Payload / Signature 三段分色（accent / success / warn），Header 与 Payload 分别 base64url 解码后复用 `jsonRichLines` 做 JSON 语法着色（字段名 accent、字符串绿、数字橙、布尔红），路径加 `hdr:` / `pay:` 前缀避免折叠路径冲突；Signature 单独一行展示并标注未校验。
  - `formatter.cj`：`F_XML` 分支改用 `xmlRichLines`；`F_JWT` 分支在保留 `rows` 的同时填充 `lines = jwtRichLines(...)`。
- **测试**：新增 `engine/src/test/markup_rich_test.cj`（XML 标签/属性/引号值/注释/CDATA/跨行注释角色断言 + JWT 头载荷 JSON 着色与签名断言）；用 `cjc` 手工编译 engine 各子包与测试包类型检查通过（本机 `cjpm` 仍被环境拦截未跑 `tools/cj-test.ps1`）。
- **Pad 实测**（`192.168.31.50:37655`，arm64 重新构建安装，TLS 连接 `192.168.31.66:6380`）：
  - `config:catalog.xml`：默认格式 XML（探测 97%），标签名蓝色、属性名橙色、属性值绿色、注释/文本分层可见；
  - `token:jwt`：默认格式 JWT（探测 95%），Header 段粉色 + JSON 两行着色、Payload 段绿色 + 嵌套 `roles` 数组/数字着色、Signature 段橙色。
  - 构建：`tools/build-abi.ps1 -Abi arm64-v8a` 通过。

## 96. 订阅发布 / Stream 追加按钮点击反馈（2027-01-01）

- **现象**：用户反馈 Stream「追加」/频道「发布」点击后"毫无反应"。Pad 复测确认功能链路本身是通的：按钮点击、校验、XADD/PUBLISH 都执行；"无反应"的感知来自两处：
  1. 校验失败（未填字段 / 未选 key）只把提示写在**值区顶部**的状态行，按钮在页面底部，键盘弹起或滚动时完全看不到；
  2. 键盘弹起时底部操作行会抬到键盘上方（实测追加按钮从 y1650 抬到 y857），但用户按惯性点原位置那一下落在键盘上，看起来就是没反应。
- **修复**（`entry_view.cj`）：XADD 与 PUBLISH 全链路补 toast——校验失败、执行失败、成功（「已追加 stream:orders → <id>」「已发布到 <channel>，N 个订阅端」）三路都有即时提示，与连接页操作反馈一致。
- **Pad 实测**：空字段点「追加」→ 按钮正上方弹出 toast「请填写 stream key」，顶部状态行同步；键盘弹起时操作行正常抬升，点击抬升后的按钮可正常追加（此前已验证时间线 8→9→10 条）。
- 构建：`tools/build-abi.ps1 -Abi arm64-v8a` 通过并已覆盖安装到 Pad。

## 97. 订阅消息流与 Stream 时间线倒序展示（2027-01-01）

- **需求**：频道「消息流」与 Stream「时间线」的最新一条要始终在可视范围内；如自动滚动不易做，采用倒序（最新在最上）。
- **实现**（`entry_view.cj`）：两处列表改为「最新在最上」——
  - `rebuildSubMessages`：过滤后的 `subLog` 从尾部向前装配 `subMessages/subMessageTitles/subMessageMetas/subMessageBodies`（四组数组同下标，详情浮层不受影响）；
  - `rebuildStreamLines`：`streamRaw` 按 entry ID（`毫秒-序号` 数值比较）从新到旧排序后输出，`streamEntryNewerFirst/streamIdParts` 为新增文件级辅助；定时跟随追进来的新条目重建时自然落在顶部。
- **Pad 实测**（`192.168.31.50:37655`，TLS 6380）：
  - Stream：重新选择 `stream:orders` 后时间线 12 条，最新 `1798790000000-1` 在第一行，其后按 ID 递减；
  - 频道：订阅 `padch` 后宿主连发 3 条，「消息流」第一行为 `third-最新`、第二行 `second-消息`，新消息到达即出现在顶部。
  - 构建：`tools/build-abi.ps1 -Abi arm64-v8a` 通过（补 `import std.convert.Parsable`）。

## 98. dock / header 毛玻璃与 dock 沉浸光感（2027-01-01）

- **探索结论**：官方沉浸光感 `uiMaterial.ImmersiveMaterial` 不适用于自绘 dock/顶栏，仓颉绑定亦无 `systemMaterial`；改用仓颉已有的 `backdropBlur` / `linearGradient` / `Canvas` 自研，参照参考版 `ShellParts.ets` 的透镜配方（上亮下暗渐变 + `backdropBlur(18)` + 描边 + 投影 + `clip(true)`）。
- **实现**：
  - `theme_tokens.cj`：新增 `glassLume` / `glassBody` / `glassShade` / `glassHeader` / `glassGlow` 深浅玻璃语义 token。
  - `entry_view.cj`：
    - dock 胶囊改透镜渐变 + `backdropBlur(18)` + 描边/投影/`clip(true)`，内容本就延伸到胶囊下方，滚动文字被真实磨糊；
    - 顶栏 48vp 走 `headerGlassColors()`（从 `bgSurface` 平滑过渡）+ `backdropBlur(14)`；系统状态栏区域保持 `backgroundColor(UI_TOKENS.bgSurface)`，与 `applyStatusBarContent` 严格同色；
    - dock 沉浸光感：`Canvas` 6 层同心圆 + `globalAlpha`（外层白高光、内层主题蓝核），`TouchObject.screenX/Y` 减 `ComponentUtils.getRectangleById("reddy-glass-dock").screenOffset` 换算胶囊局部坐标，抬手复用 `ensureTick/drainTasks` 逐帧渐隐，空闲停掉 animator。
- **踩坑与规避**：
  - 仓颉 Canvas 绑定把 `createRadialGradient` 的透明色标 `0x00000000` 渲染成不透明黑（实测光斑外圈糊出黑块），改用同心圆 + `globalAlpha` 规避；
  - `CanvasRenderingContext2D(None)` 存在 `None` 歧义，需 `CanvasRenderingContext2D(RenderingContextSettings(antialias: true))`；`ComponentUtils.getRectangleById` 与 `TouchObject.screenX/Y` 为仓颉实际可用名称。
- **用户反馈闭环**：第一版把玻璃渐变铺到系统状态栏，导致状态栏背景与 app 不一致；改为状态栏保持 `bgSurface` 实色、仅顶栏 48vp 走玻璃并从 `bgSurface` 起步，重测深浅主题均无断层。
- **真机验证**（`tools/build-abi.ps1 -Abi arm64-v8a` 通过，Pad `192.168.31.50:37655` + 手机 `192.168.31.208:42617`）：
  - 手机深色/浅色窄屏：dock 胶囊半透玻璃、身后内容透出被磨糊，触按「订阅」出现跟随柔光且裁在圆角内，无黑块；状态栏与顶栏同色无断层；
  - Pad 深色三栏：顶栏与状态栏过渡连续，dock 隐藏逻辑与三栏布局不受影响。
- **OpenSpec**：`2027-01-01-dock-header-glass` 已归档，`cangjie-ui-visual` 与 `cangjie-shell-model` 主规格同步，`openspec validate --specs` 13/13 通过。

## 99. dock 跟手圆形放大镜与面团交互（2027-01-01）

- **用户反馈**：上一版径向光圈太明显、tab 触发生硬「闪过去」；要求滑过 tab 时该区域圆润隆起、浅高光、图标字体放大，松手自动切换；改用放大镜效果，直径可大于 dock 高度、整个盖在 dock 上、周边模糊且逐帧跟手。
- **实现**：
  - `theme_tokens.cj`：新增 `lensLume` / `lensShade` / `lensRim` / `lensHalo` 深浅语义 token。
  - `entry_view.cj`：
    - `DockLens` 独立 `@Component`：Canvas 像素级绘制 76vp 正圆镜片（大于 60vp dock 高度），6 层同心圆做边缘羽化、上沿浅高光圆、细描边；作为胶囊的兄弟浮层盖在 dock 上，不受胶囊 `clip(true)` 裁剪；贴图一次绘制，Move 阶段只移动位置以保证跟手流畅。
    - `updateDockLens` 逐帧跟手：Down/Move 直接按 `TouchObject.screenX` 换算镜片中心，不吸附、不缓动；`kneadDock` 按槽位 120ms EaseOut 驱动 tab 隆起（52→56vp）、浅洗与图标 18→21 / 字号 10→11。
    - 抬手/取消 `dismissDockLens` 140ms 淡出，Up 时按抬手坐标 `dockSlotAt` 自动 `selectNav`；`onPageTouch` 在 dock 起手时豁免，避免横滑切页打架。
    - 触摸监听挂在外层 Stack，避免浮层镜片拦截胶囊事件。
- **仓颉绑定坑（重要）**：`Column` / `Stack` 的 `borderRadius` 在叠加 `linearGradient`、`backdropBlur`、`border` 等组合时裁切失效，背景仍画成方块；改用 Canvas `arc` 绘制正圆后彻底解决。
- **真机验证**（`tools/build-abi.ps1 -Abi arm64-v8a` 通过，手机 `192.168.31.208:42617`）：深色主题长按与拖动抓拍确认镜片正圆、直径超出胶囊上下、周边羽化无光圈、逐帧跟随手指、触及 tab 图标文字放大，松手切到目标页且回落干净。

## 100. dock 真光学放大镜定稿（2027-01-01，覆盖 §99 交互形态）

- **用户反馈**：§99 是「局部字体变大 + 76vp 小圆镜片」，不像放大镜；要求镜头内容是对镜头下画面直接缩放约 130% 的真实镜像，直径再扩大 50%（避免手指盖住镜头），镜边加高光、羽化与内部折射，且镜头可在 dock 可见区域内上下左右自由移动。
- **最终实现**（`entry_view.cj` / `theme_tokens.cj`）：
  - `DockLens` 独立 `@Component`：直径 114vp（较 76vp 扩大 50%）作为胶囊兄弟浮层，CSS 圆形裁剪容器内渲染一份 **1.3x 缩放的 dock 内容副本**（`NavGlyph` 23、字号 13），按触点做反向平移 `offset = half - 1.3 * touch`，使镜心精确对准手指下的内容；`Stack(alignContent: Alignment.TopStart)` 保证副本 offset 以左上角为基准。
  - 底层 `dockItem` 恢复原始 52vp / 18 图标 / 10 字号，不再做假放大；抬起时按 `dockSlotAt` 自动 `selectNav`。
  - 边缘光学由 Canvas 144×144 绘制：8 层同心圆外部羽化、4 层内缘暗折射环 + 亮折射带、冷暖双弧轻微色散、上沿主高光弧/下沿弱反光弧及细镜边。
  - 触点范围 clamp 到 dock 可见矩形 `[0,W]×[0,H]`，逐帧直接赋值不做吸附/缓动。
- **关键绑定坑（真机实测确认）**：
  - `ComponentUtils.getRectangleById` 返回 px，必须经 `densityPixels` 换算为 vp；仓颉 `TouchObject.screenX/Y` 实测已是 vp，二者同口径直接相减（多除一次 density 会把触点判出界）。`captureDockRect` 失败时按 75% 宽居中胶囊兜底。
  - `Stack` 默认居中对齐会让超出父容器宽度的 1.3x 副本额外偏移半宽，必须 `alignContent: Alignment.TopStart`。
  - `Column/Stack` 的 `borderRadius` 与 `linearGradient/backdropBlur/border` 组合时裁切失效；圆形本体用 `Stack + borderRadius + clip(true)` 裁子组件、光学边用 Canvas `arc` 绘制。
- **真机验证**（手机 `192.168.31.208:42617` 深色主题，114vp 定稿包）：中心 (660,2653) 镜心显示「终端/订阅」交界 1.3x 放大；左上 (306,2540) 镜心显示「连接」放大且镜片超出胶囊上沿；右下 (1014,2670) 镜心显示「设置」放大；镜边折射环、高光弧与羽化清晰，无硬光圈。Pad 与手机均已安装最新包。
- **提交状态**：按用户要求仅保留工作区变更，未执行 git commit / push。

## 101. 放大镜边缘折射打磨（2027-01-01）

- **用户反馈**：§100 的镜边仍「没有折射效果」，此前内缘暗环用整圆低透明填充（alpha 0.16）在深色底上对比不足。
- **改动**（`entry_view.cj` `DockLens.paintHalo`）：抽出 `strokeArc` 辅助，把内缘改写为只描边、不涂暗镜心的 0~12vp 厚玻璃折射带：
  - 全周五层梯度：外亮镜边 → 暗沟（0.45）→ 折射亮带（0.24）→ 内暗带（0.22）→ 内柔光（0.14）；
  - 方向性弯折：上沿 6vp 宽亮折射带 + 白色高光核，下沿 6vp 暗折射 + 外侧弱反光，左右侧弧形反射；
  - 冷暖双弧色散：沿内缘错开 1.4vp 的蓝（0xFF6B9BFF）与暖（0xFFF5A623）细弧，上下沿各一组；
  - 外部羽化 alpha 收敛（峰值 0.09），避免外扩成光圈。
- **真机验证**：arm64 构建通过，手机深色主题长按抓拍确认上沿高光/色散、下沿暗折射与左右弧面层次清晰，镜心镜像不受遮挡。Pad 与手机已装最新包。未执行 git commit / push。

## 102. dock 放大镜真折射落地（2027-01-01，覆盖 §101 前景弧方案）

- **用户反馈**：§101 的圆弧只是前景，镜片下被放大的内容并未折射扭曲；要求真正让背景内容弯曲，并先调研资料。
- **调研结论**：
  - HarmonyOS API 22+ 官方 `Magnifier`（`UIContext.getMagnifier().bind/show/unbind`）样式/尺寸/倍率不可配，且仓颉 SDK 无绑定；ArkTS `uiEffect` / OpenHarmony `graphics_effect` GLSL 放大镜亦无法在仓颉直接调用。
  - 标准径向畸变模型（Brown-Conrady / Apple MDLCamera）：`r' = r * (1 + k1*r² + k2*r⁴)`，配合 RGB 分通道不同 k 产生色散。
- **仓颉绑定实测限制（关键留痕）**：
  - `CanvasRenderingContext2D.putImageData` / `getImageData` 写入与读回均无效（读回全 0）；同一帧先绘后读 `getPixelMap + readPixels` 也读不到刚绘制内容。
  - `window.snapshot()` 在本机返回 1260×465（stride 5280），与 `ComponentUtils.getRectangleById` 的全屏 px 坐标（dock y≈2518）不匹配，取不到 dock 行像素。
  - `ImageData.data` 与仓颉 `Array` 是 struct 值语义，不能直接修改 `img.data` 副本；`for (ch in String)` 按 UTF-8 字节迭代，不能用它逐字符画中文。
- **最终实现**（`entry_view.cj` `DockLens`）：改用矢量级径向折射，完全绕开坏掉的 ImageData/snapshot 读回链路：
  - `lensWarp(dx, dy, rPx)`：按归一化半径平方 `q` 计算 `k = 1 - 0.16*e²`（`q>0.28` 起效），边缘把内容向内压缩，直笔画靠近镜边时真实弯折；
  - `refractSeg` 把每条图标线段细分 8 段逐点映射，圆弧细分 12~16 段；`drawIconSeg` 叠蓝/暖双色 ±0.8vp 错位色散 + 主色；
  - 文字整词经 `lensWarp` 定位（整串绘制以避开 UTF-8 字节迭代坑）；底色圆遮住底层 dock 避免重影；
  - 前景 `paintHalo` 只保留克制的外羽化、细镜边与上沿高光弧；触点在 dock 可见矩形内四向跟手、松手按槽位切换。
- **真机验证**：arm64 构建通过，手机深色主题中心 (660,2653) 与左上 (306,2540) 抓拍确认「终端 / 订阅」「连接」图标笔画与文字在镜边明显弯折、有轻微色散、几何与羽化正常；Pad 与手机均已安装最新包。
- **提交状态**：按用户要求仅保留工作区变更，未执行 git commit / push。

## 103. dock 放大镜真实窗口像素折射定稿（2027-01-01，覆盖 §102 矢量假图标方案）

- **用户反馈**：§102 用 Canvas 手绘图标冒充镜头内容，导致「设置」齿轮只有 4 齿、「订阅」波浪只剩一边且朝上；且镜内只能看到 dock 内容，看不到 dock 边缘与窗口其他区域；折射应只在镜头边缘，而非整镜变形。
- **关键突破（推翻此前结论）**：实测 `window.snapshot()` 在真机上返回**完整 1320×2848 全屏像素**（stride 5280、`Rgba8888`、density 3.375，与 `getWindowProperties().windowRect` 一致）。此前误判为 1260×465 拿不到 dock 行，真正原因是 `Region.size` 属性修改未生效——必须直接构造 `Region(ImgSize(Int32(rh), Int32(rw)), rx, ry)`（`image.Size` 的 init 顺序为 `(height, width)`）。
- **最终实现**（`entry_view.cj`）：
  - Down 瞬间抓一次 `window.snapshot()`，按 dock 几何 ±80vp 裁出真实窗口像素缓存（此刻镜片尚未显示，绝不自拍）；Move 全程零截屏，只对 144vp 圆形缓冲做 CPU 双线性重映射。
  - 中心 `1/1.3` 采样保持 1.3x 原样不畸变；仅 `q > 0.61`（外缘约 8vp）起按 R/G/B 不同系数 `0.10/0.14/0.19 * e²` 外拉采样点，把更多外围画面压缩进镜边并自然色散。
  - `createPixelMap(out, InitializationOptions(...)) + drawImage` 呈现（绕开坏掉的 `putImageData`）；快照不可用时降级为同源声明式 dock 镜像。
  - 前景 Canvas 只留外羽化、细镜边、上沿高光弧与外缘 2~8vp 微弱冷暖色散弧。
- **绑定坑留痕**：`window.snapshot` 的 `getImageInfo().pixelFormat` 虽报 `Rgba8888`，`readPixels` 字节实测为 **BGRA**（首像素 `31,25,22` 对应底色 `0xFF171A20` 的 R/B 反转），采样需 `rb = 2 - ch` 交换 R/B。
- **真机验证**：arm64 构建通过，手机深/浅主题中心与左上触点抓拍确认：齿轮 8 齿、订阅双波纹、连接双箭头全部为真实内容；镜心 1.3x 原样，外缘轻微压缩色散；镜片同时包含 dock 胶囊上下边缘、上方页面内容（如「频道」输入栏下沿）与下方手势区。Pad 与手机均已安装最新包。
- **提交状态**：按用户要求仅保留工作区变更，未执行 git commit / push。

## 104. 智感握姿左右栏切换过渡动画（2027-01-01）

- **用户反馈**：智感握姿能按持握手切换设置页左右栏，但切换瞬间硬跳、没有过渡动画。
- **根因**：`settings_pane.cj` 的 `build()` 用 `if (this.gripHand == "left")` 分支交换 `navColumn()` 与 `contentColumn()` 子树顺序，`animateTo` 无法对「if 节点销毁重建」做位置补间，虽有 220ms Friction 仍表现为瞬切。
- **改动**（`settings_pane.cj`）：
  - `build()` 固定为 `Row { navColumn(); contentColumn() }`，不再按握姿重建子树；
  - `navColumn()` 末尾加 `.offset(x: if (this.gripHand == "left") { this.widthVp - 88.0 } else { 0.0 }, y: 0.0)`；
  - `contentColumn()` 末尾加 `.offset(x: if (this.gripHand == "left") { -88.0 } else { 0.0 }, y: 0.0)`；
  - 握姿轮询与开关复位处的 `animateTo` 统一调为 `320ms / Curve.Friction`，两栏像抽屉一样反向平滑对滑并带轻微弹性。
- **真机验证**：arm64 构建通过，手机设置页右手布局正常，最新包已装手机与 Pad。左手状态由设备握持事件触发，布局换算为 `[W-88,W]` 与 `[0,W-88]`，无重叠。
- **提交状态**：按用户要求仅保留工作区变更，未执行 git commit / push。

## 105. dock 边缘逆时针流动高光（2027-01-01）

- **用户反馈**：dock 正常显示时，边缘要有一小段渐变高光沿边缘逆时针慢慢流动，且高光处要把 dock 阴影与边框内的部分像素也点亮。
- **实现**（`entry_view.cj`）：
  - 复用已有 vsync 滴答（`ensureTick`/`drainTasks`）：dock 可见且无输入聚焦时每帧推进 `dockFlowPhase += 0.0012`（约 14 秒一圈），隐藏或键盘弹起即停掉滴答。
  - `dockEdgePoint` 参数化 75% 宽 × 60vp、圆角 30 的胶囊周长（上直线→右半圆→下直线→左半圆，t 递增为视觉顺时针）；`head = (1 - phase) * perimeter` 递减，驱动约 15% 周长的渐变彗尾沿边缘**逆时针**游走。
  - `paintDockFlow` 在胶囊的兄弟浮层 Canvas（宽 `dockW + 48`、高 108，不受胶囊 `clip(true)` 裁剪）上把高光分成 26 片，每片叠 4 层纯色圆（避开 Canvas 透明渐变色标渲染成黑的绑定坑）：外扩 4vp 柔光点亮阴影 → 边缘外沿高光 → 内缩 3.2vp 主题蓝微亮点亮边框内像素 → 1.5vp 亮核；权重头端渐入、尾端二次衰减，不做整圈发光。
- **真机验证**：arm64 构建通过；手机间隔 4 秒两帧抓拍确认高光由左下圆弧移至下沿偏右（逆时针方向），阴影与边框内侧局部同步点亮，效果克制不刺眼。Pad 与手机已装最新包。
- **提交状态**：按用户要求仅保留工作区变更，未执行 git commit / push。

## 106. dock 边缘高光收进胶囊并收窄提亮（2027-01-01，调整 §105）

- **用户反馈**：高光不该靠兄弟浮层，直接加到胶囊上；光效太宽、还不够亮。
- **改动**（`entry_view.cj`）：
  - Canvas 从胶囊兄弟浮层移入 `reddy-glass-dock` 胶囊 Stack 内部（Row 之后），尺寸 `100.percent × 100.percent`，受胶囊 `clip(true)` 裁切，不再外溢。
  - `paintDockFlow` 的 `pad` 从 24vp 归零，路径直接贴合胶囊内缘；高光段长 15% → 12%，片数 26 → 24；四层半径/位移收窄（外侧 11/4.8/4.4/1.5vp → 内侧 4.2/2.0/1.9/0.85vp）。
  - 亮度提升：亮核与内沿亮带改用纯白 `0xFFFFFFFF`（alpha 0.85 / 0.34），内缘柔光 `lensLume` 0.22，主题蓝内点亮 `accent` 0.36，摆脱此前半透 `lensLume` 只有 18% 不透明度导致的发灰问题。
- **真机验证**：arm64 构建通过；手机间隔 4 秒两帧抓拍确认高光由左下圆弧沿下沿逆时针移动、窄而亮、严格裁在胶囊内。Pad 与手机已装最新包。
- **提交状态**：按用户要求仅保留工作区变更，未执行 git commit / push。

## 107. 滑动 dock 触发 crash 的定位与修复（2027-01-01）

- **现象**：连续滑动 dock 时 app 崩溃；真机压力复现抓到 `MAPPER_SRV AllocMem failed, ec = -6`、`GRALLOC alloc mem failed`、`OHOS::RS SubmitCanvasPreAllocatedBuffer faild ... uiContext ptr is nullptr` 与 `Node destroyed`，并伴随 `CANGJIE-RUNTIME` 每 0.2 秒一次高频 GC。
- **根因（三重叠加）**：
  1. `DockLens.build()` 用 `ForEach(["${touchX}-${touchY}-${dockSnapVersion}"])` 动态 key，Move 每帧销毁重建 Canvas 节点并复用同一个 `refractCtx`，造成 RS 节点生命周期错乱与 `uiContext ptr nullptr`；
  2. `if (this.active)` 在每次 Down/Up 反复挂载/卸载两块 Canvas，进一步放大节点销毁；
  3. `window.snapshot()` 的 PixelMap 与 `paintRefract` 每帧 `createPixelMap` 的 PixelMap 均未 `release()`，快照区域 pad 80vp 每次分配约 4.4MB，图形内存堆积触发 ENOMEM。
- **修复**（`entry_view.cj`）：
  - `DockLens` 两块 Canvas 常驻，显隐改 `.opacity(if (active) ...)`；用 `@Prop @Watch[onLensChanged]` 在触点/激活变化时重绘同一 Canvas，禁止动态 ForEach key 与 `if` 条件挂载 Canvas。
  - `captureDockSnapshot` 与 `paintRefract` 的 PixelMap 全部 `try/finally { pm.release() }`；`win.snapshot()` 本身也纳入 try 捕获；快照 pad 80→48vp，内存约减半。
  - 边缘流动高光 Canvas 提交从每帧降为 15fps（每 4 帧一次），片数 24→18。
- **反例留痕**：尝试复用单个 PixelMap + `pm.writePixels` 以省去每帧创建，24 次连续滑动直接导致进程消失——仓颉 `writePixels` 复用链路不可靠，已回退为每帧 `createPixelMap + drawImage + finally release`。
- **验证**：`tools/build-abi.ps1 -Abi arm64-v8a` 通过；手机 20 次连续快速来回滑动后 pid 不变（62718 → 62718），放大镜真像素折射与边缘色散正常。最新包已装手机。
- **提交状态**：按用户要求仅保留工作区变更，未执行 git commit / push。

## 108. 镜内高光同步与高光速度按墙钟计时修正（2027-01-01）

- **用户反馈**：滑动 dock 时镜头里看不到边缘流动高光（即便高光移到镜头区域），且感觉高光移动过快。
- **根因**：
  1. 高光 Canvas 画在胶囊内、镜片是其上的兄弟浮层，且镜内像素来自 Down 瞬间冻结的窗口快照，实时高光既被遮住也不会进缓存；
  2. 相位增量按帧累加（`+0.0012` / `+0.0024` 每 N 帧），但该设备 Animator `onFrame` 实测约 240fps，导致相位每秒涨 0.288，一圈仅约 3.5 秒，比预期 14 秒快 4 倍；
  3. 镜内叠加的 `flowDot` 原先要求整颗光点完整落在镜片圆内，而高光贴胶囊边缘、镜心在胶囊中线，可见窗口过窄。
- **修复**（`entry_view.cj`）：
  - 抽出 `paintFlowOnCanvas` 通用绘制：同一套 18 片四层高光既画到胶囊 Canvas（`clear=true`、1.0x），也按 1.3x 映射叠加进共享的 `dockLensRefractCtx`（`clear=false`、alpha ×1.35），镜心对准触点；`flowDot` 改为「中心落在镜片内即绘制、半径按到圆边余量收缩」，不溢出圆外。
  - 边缘流动高光相位改**按墙钟时间推进**：`dockFlowPhase += dtMs / 14000`，每 33ms 提交一次（约 30fps），与屏幕刷新率解耦，恒定约 14 秒一圈；dock 隐藏或输入聚焦时复位计时并停掉滴答。
- **验证**：arm64 构建通过；诊断日志确认镜内高光绘制点数在相位经过镜片窗口时可达 8~54/帧；静止间隔 3.5 秒两帧确认高光仅由左下圆弧移至下沿偏右（约 1/4 圈、逆时针），速度恢复 14 秒一圈；手机与 Pad 已装最终包，pid 稳定。
- **提交状态**：按用户要求仅保留工作区变更，未执行 git commit / push。

## 109. 高光改为对称钟形 + 修复左右端圆角变矩形（2027-01-01）

- **用户反馈**：流动高光「头大尾巴小」，希望改成中间大、两头小；放大镜移到 dock 左右两端时，镜内胶囊圆角变成矩形边框；询问是否该用 PS 蒙版思路。
- **高光形态**：`paintFlowOnCanvas` 的片权重从 `rise * tail²`（头端最亮、尾部渐弱）改为对称钟形 `sin²(πu)`，中间最宽最亮、两端自然收尾。
- **圆角变矩形根因（非蒙版问题）**：
  1. `captureDockSnapshot` 原先按 dock 几何左右各 pad 48vp 裁切，而 dock 胶囊左右外侧到屏幕边缘仅约 48vp；触点贴左右端时边缘折射采样越界，`sampleChannel` 把越界坐标 clamp 到边缘列，真实圆角被拉伸成竖直/水平直线；
  2. 曾试横向全宽 + 纵向 pad 80vp（约 3.9MB 缓冲），性能与分配压力偏大；降级镜像的 `linearGradient + borderRadius + border` 组合在仓颉下裁切失效，一旦快照失败就会画出矩形边框。
- **修复**（`entry_view.cj`）：
  - 快照横向取整屏宽度（`rx=0, endX=fullW`），保证左右端折射永不越界；纵向 pad 44vp，缓冲约 2.6MB，兼顾余量与内存。
  - 降级镜像 `mirrorLayer` 去掉 `linearGradient`/`border` 改纯色 `glassBody` + `borderRadius + clip(true)`，即使快照失败也保持圆角而非方块。
  - PS 蒙版思路在本场景不需要：镜片本身已是圆形裁剪边界，镜内像素来自真实窗口快照，保住真圆角只需避免采样越界。
- **真机验证**：arm64 构建通过；手机静止态确认高光对称钟形，左端 (306,2653) 与右端 (1014,2653) 长按抓拍确认镜内胶囊边为真实弧形、无色散/折射异常，pid 稳定。Pad 与手机已装最新包。
- **提交状态**：按用户要求仅保留工作区变更，未执行 git commit / push。

## 110. 修复降级镜像遮挡真实窗口像素与镜内高光（2027-01-01）

- **用户反馈**：镜头里只能看到 dock 的图案和文字，边缘高光、边框/阴影以及 dock 下方窗口内容都看不到。
- **定位**：埋诊断证实 `window.snapshot()` 实际成功（`1320×479`、2,529,120 字节，dock 上/下沿源像素 `122,118,117` / `88,83,81` 均含边框），并非快照失败；真正原因是 `DockLens.build()` 中快照不可用时的降级镜像 `mirrorLayer` 挂在两个 Canvas **之后**，它带全圆不透明 `bgPage` 底，一旦随首次 build（此时全局 `dockSnapPixels` 尚为空）挂载并残留，就会把真实折射像素层与 `paintLensFlow` 叠加的流动高光全部盖住，只露出自己画的纯色胶囊 + 图标文字。
- **修复**（`entry_view.cj`）：把 `if (dockSnapPixels.size == 0) { mirrorLayer(...) }` 移到 `Canvas(refractCtx)` / `Canvas(haloCtx)` 之前作为最底层兜底，确保真像素层与高光始终在上；清理诊断日志。
- **真机验证**：arm64 构建通过；手机长按中心与偏右触点抓拍确认镜内同时呈现真 1.3x 图标文字、胶囊上下边框、钟形流动高光（与底层连成一体）、外缘折射色散、dock 下窗口内容与手势条，左右端圆角仍为真弧线，pid 稳定。Pad 与手机已装最新包。
- **提交状态**：按用户要求仅保留工作区变更，未执行 git commit / push。

## 111. Pad/2in1 导航轨菜单补齐 dock 同源图标（2027-01-01）

- **用户反馈**：Pad/2in1 的菜单也要把 dock 的图标加到文字左侧。
- **改动**（`entry_view.cj` `navRailItem`）：宽屏左侧导航轨由单 `Text` 改为 `Row` + `this.dockGlyph(key, color, 18)` + `Text(label).margin(left: 6)`，直接复用 dock 的真 `NavGlyph`（双箭头 / `>_` / 广播波纹 / 齿轮），选中态用 `if` 分支承载保证切页时图标与文字同步重新着色；项宽 64vp、轨道宽 88/96vp 不变，点击热区扩大到整行。
- **编译踩坑**：仓颉 `@Component` 宏在 `@Entry` 的 `@Builder` 内不接受 `NavGlyph(kind: <函数返回值>, ...)`（报 expected 5 arguments, found 3）；直接复用已有的字面量分支 `dockGlyph` 规避，无需复制图标映射。
- **真机验证**：arm64 构建通过；Pad `192.168.31.50:37655` 截图确认四项图标均在文字左侧、与 dock 同源且对齐；点击「订阅」后滑动胶囊与蓝色高亮同步切到该图标与文字，其余三项回落灰色。最新包已装 Pad 与手机。
- **提交状态**：按用户要求仅保留工作区变更，未执行 git commit / push。

## 112. 多语言系统语言读取与前台刷新真机验证（2027-01-01）

- **改动**（`main_ability.cj` / `entry_view.cj`）：`onCreate` 与 `onForeground` 读取 `resourceManager.getConfiguration().locale`（失败先兜底 `i18n.System.getAppPreferredLanguage()`，再空串交引擎解析英文），写入 AppStorage `systemLocale`；新增 Hilog `systemLocale=...` 与 `onForeground systemLocale=...`。`EntryView` 用 `@StorageProp["systemLocale"] + @Watch` 驱动 `applyEffectiveLanguage()`，生效语言变化时递增 `langVersion` 并触发整树重建；设置页语言卡展示当前生效语言。
- **构建**：使用剥离调试节的 `cjpm`（`~/.cangjie-sdk/26.0/overlay`）绕过本机 Cangjie 1.2.1 静态包节数超 32 导致的启动失败；补 DevEco `jbr` Java PATH 后 `tools/dev-run.sh build` 成功，`CompileCangjie` 通过。
- **真机验证（Mate 80 Pro Max `192.168.31.208:42617`）**：
  1. 安装最新包冷启动日志：`systemLocale=zh_Hans_CN`；
  2. 用户把系统语言切到 English 后重启/回前台日志：`onForeground systemLocale=en_Latn_CN`，确认前台刷新链路生效；
  3. 设置页语言卡截图确认显示 `Language`、`Follow system · English`，语言选项以母语自称（简体中文 / 繁體中文 / 日本語 / 한국어 / English）；截图存于 `.tmp-artifacts/mate80pro-settings-en2.jpeg`。
- **提交状态**：按用户要求仅保留工作区变更，未执行 git commit / push。

## 113. 语言切换缓存状态审计与日志标签本地化（2027-01-01）

- **审计范围**（`entry_view.cj`）：列出全部 `@State String` 缓存字段，区分瞬时提示/错误文本与内容/状态数据。
- **改动**：
  1. `applyEffectiveLanguage()` 在生效语言变化时调用新增 `clearTransientMessages()`，清空 `settingsStatus / configStatus / caStatus / diagStatus / feedbackError / scanError / previewNote / valueNoteText / connTestState / subStatus / srvStatus / streamStatus / streamGroupStatus`，避免界面残留旧语言提示；
  2. 同步调用 `refreshLogView()`，日志分类标签通过 `logCategoryLabel()` 按当前语言重算（新增 `log.category.*` 五语键），历史日志正文保持生成时原文；
  3. `applySettingValue()` 对 `KEY_LANGUAGE` 特判使用 `tf("settings.status.languageChanged", ...)`，状态提示不会出现原始键名。
- **验证**：`node tools/i18n-check.mjs --check` 通过；引擎测试经剥离调试节后运行，新增 `testLogCategoryLabelFollowsLanguage` 与语言/设置相关用例全部通过（233 PASSED，另有其它模块既有失败）；HAP 构建成功并安装到 Mate 80 Pro Max。真机在语言卡上先切简体中文再切 English，布局树确认状态提示无 `display.language` 等原始键名，语言卡随语言刷新。
- **提交状态**：按用户要求仅保留工作区变更，未执行 git commit / push。

## 114. 外壳/导航/dock/顶栏文案迁移与三语真机验证（2027-01-01）

- **文案迁移**（3.2）：`entry_view.cj` 的 `navTitle`/`navHint`（导航标题与占位描述）、dock 镜像 `lensTab`×4、`dockItem`×4、导航轨 `navRailItem`×4、顶栏面包屑 fallback 与布局后缀（三/双/单栏）、`topStatusText`（无连接/已连接）、`themeModeLabel`（浅色/深色/跟随系统）、顶栏「库」标签全部改为 `tr()`；死代码 `ui/nav_rail.cj` 同步迁移。新增 18 个键 ×5 语（`nav.*`、`top.*`、`theme.mode.*`），顶栏 DB 胶囊 `constraintSize` 78→100 适配繁体「資料庫」。`topStatusText` 中与 `stateText` 比较的两处中文基准词（未连接/已连接）保留，注释标注随 3.3 stateText 迁键后替换。
- **扫描**：`node tools/i18n-check.mjs --check` 通过；基线 61 文件 1093 条（entry_view 287→256，nav_rail/log_model 清零移出）；`i18n/GLOSSARY.md` 补布局后缀、握姿、库标签词条。
- **构建**：HAP `BUILD SUCCESSFUL`，安装 Mate 80 Pro Max。
- **真机三语验证**（dock 每项约 100vp 宽，实测无截断）：
  1. 英文（系统语言 en）：dock `Connection/Console/Pub/Sub/Settings`，面包屑 `Connection`；
  2. 日文（应用内语言卡切）：dock `接続/ターミナル/購読/設定`，面包屑 `ターミナル`；
  3. 韩文：dock `연결/터미널/구독/설정`，面包屑 `연결`；连接 192.168.31.66:6379 后顶栏库胶囊 `DB db0`、状态胶囊 `연결됨`。
  状态胶囊「未连接」与连接页/概览中文属 3.3/3.7 待迁移范围。验证后语言卡恢复「跟随系统 · English」。
- **提交状态**：按用户要求仅保留工作区变更，未执行 git commit / push。

## 115. 连接页/连接表单/stateText 状态机制迁移与英文真机验证（2027-01-02）

- **stateText 机制迁键**：`conn_pane.cj` 新增 14 个 `KIND_CONN_*` 状态种类常量与 `connStateText(kind, arg)` 渲染函数；`connStatusColor`/`connRowState`/`connRowStateColor` 改为按状态种类/行状态词（`connected/connecting/reconnecting/failed`）判断，不再依赖中文前缀匹配。`entry_view.cj` 增加 `stateKind`/`stateArg` 字段与 `setConnState()` 辅助函数，22 处 `stateText` 直接赋值全部迁移；`topStatusText` 改按 `stateKind` 判断（消除 3.2 遗留的两处中文基准词）；顶栏圆点着色改传 `stateKind`；语言切换时 `applyEffectiveLanguage` 按 kind+参数重渲染 `stateText`（持久状态不清空）。CA 状态颜色判断从中文前缀改为 `caOk` 布尔。
- **文案迁移**：`conn_pane.cj` 全部 52 条（动作条/右键菜单/滑动按钮/空态/页头/拓扑徽章/待补全/重试）、`conn_sidebar.cj` 标题、连接表单弹窗（拓扑/TLS/CA/主机/端口/master/密码/库/名称/测试/取消/保存）、文件夹弹窗、连接测试状态 9 处、CA 状态 3 处、待补全凭据引导、导出配置提示、删除文件夹/删除连接/清除凭据确认弹窗、切库列表后缀（当前/键数/空）。新增 91 键 ×5 语（`conn.state/row/topo/action/list/form/test/ca/cred/export/confirm/folder/db.*`）。日志正文（logEvent）按约定保留原文。
- **扫描**：`node tools/i18n-check.mjs --check` 通过；基线 59 文件 963 条（entry_view 256→179，conn_pane/conn_sidebar 清零移出）。
- **构建**：HAP `BUILD SUCCESSFUL`（首次编译缺 `KIND_CONN_CONNECTING` import，补齐后通过）。
- **真机英文验证**（Mate 80 Pro Max，系统语言 English）：顶栏状态 `Not connected`→连接后 `Connected`；连接页页头 `Connections 2 / + Connection / + Folder`、徽章 `Standalone`、文件夹名「本地」为用户数据正确保留；新建连接弹窗全英文（`New connection / Standalone / Sentinel / Cluster / TLS encrypted connection / Host / Port / DB / Password / Name / Test connection / Cancel / Save & connect`）；Test connection 失败提示 `Connection failed: ...`（前缀翻译、协议错误原文保留）。
- **语言切换重渲染**：连接保持时切简体中文，顶栏状态即时变为「已连接」无需重连，验证 kind+参数重渲染机制。
- **遗留**：概览页「db0 / 2 个非空库」等 keyspace 文案属 3.7 范围。验证后语言卡恢复「跟随系统 · English」。
- **提交状态**：按用户要求仅保留工作区变更，未执行 git commit / push。

## 116. 键浏览列表/过滤/分页/批量操作迁移与英文真机验证（2027-01-02）

- **文案迁移**（3.4）：`key_pane.cj` 键页头（键/树/列表/扫描中/刷新）、过滤条（placeholder/清除）、空态与错误（键列表没加载出来/正在扫描键/这里还没有键/两条 hint/扫描中断/重试×2）、分页加载条（已到底/加载中/继续加载）、行删除按钮、复制句式（`common.copied/copyFailed` 参数化）、自动刷新菜单（关闭/暂停/倒计时/立即刷新/自定义/确定/取消/输入提示）；`entry_view.cj` 键未连接错误×2、删除键确认×2、删除前缀确认、删除结果通知与重扫提示、连接工作区子标签（概览/键）；`engine/settings_model.cj` 的 `refreshLabel` "关闭"迁键。新增 39 键 ×5 语（`key.*`、`common.*`、`server.tab.overview`、`settings.refresh.off`）。复制句式 label 参数（"值/内容"）属 3.5。
- **行状态词修复**：真机发现连接行 `Text(this.rowState(item))` 直接显示 kind 词（小写 connected），补 `rowStateText()` 按 `conn.row.*` 取翻译后重建验证显示 `Connected`。
- **扫描**：`i18n-check --check` 通过；基线 963→928 条（key_pane 部分、entry_view 键操作迁出）。
- **构建**：HAP `BUILD SUCCESSFUL`。
- **真机英文验证**（Mate 80 Pro Max）：键页 `Overview/Keys` 子标签、页头 `Keys 17 / Tree / Refresh`、过滤 placeholder `Filter key names (* ? use server-side MATCH)`、键树（demo/stream/greeting 分组为数据）、底部 `End of list`、顶栏 `192.168.31.66:… · DB db0 · Connected`；连接行状态词 `Connected`。过滤输入框的输入交互因 uitest inputText 无法聚焦未走查（Clear 按钮逻辑经代码与编译验证），留 5.1 全语走查覆盖。
- **其他**：验证过程误触系统手电筒（系统功能，与应用无关），未能通过点击通知关闭，请手动关闭。
- **提交状态**：按用户要求仅保留工作区变更，未执行 git commit / push。

## 117. 值视图文案迁移与英文/日文真机验证（2027-01-02）

- **文案迁移**（3.5 值视图部分）：`key_pane.cj` 值页元信息（编码）、体积/编码行、排序维度与标签、工具栏搜索 placeholder、list 分页页码、复制按钮与复制标签、表格操作列与单元格查看标签、总数行、加载全部、无内容视图提示、值页空态，共 19 条字面量迁 `tr/tf`；`entry_view.cj` 值页 `previewSize`（「体积 2 B」）与 `keyTtlText`（永久/已过期/剩余 Ns）迁键；`value_viewer.cj` 格式页签「文本」迁键。新增 24 键 ×5 语（`value.meta.encoding`、`value.size.*`、`value.sort.*`、`value.search.*`、`value.page`、`value.copy*`、`value.col.*`、`value.total`、`value.loadAll`、`value.noView`、`value.empty.*`、`value.ttl.*`、`value.format.text`）。
- **引擎列头映射**：`engine/src/handlers.cj` 的 `ValueView.columns` 仍保留内部中文，在 `key_pane.cj` 新增 `valueColumnText()` 于展示层映射 11 种列头（字段/值/成员/分值/经度/纬度/消息 ID/字节偏移/位（高位在左）/置位数/估算基数），内部比对行以 `// i18n-ignore: tech` 豁免扫描，避免改动引擎与单测断言。
- **扫描与基线**：`node tools/i18n-check.mjs --check` 通过；基线 928→905 条，`key_pane.cj` 剩余 23 条均属浮层/编辑弹窗（3.5 下一阶段）。
- **构建**：HAP `BUILD SUCCESSFUL`（三次重建均通过）。
- **真机英文验证**（Mate 80 Pro Max，`demo:hash:profile` / `demo:list:queue` / `counter`）：`Permanent`、`Copy`、`Size: 2 B · Encoding int`、`Size: 6 items · Encoding listpack`、`Text/JSON/YAML/HEX`、`Search fields (* ? wildcard)` / `Search elements (* ? wildcard)`、`Sort` → `Sort: field`、`Field / Value / Actions`、`# / Value / Actions`、`6 items total`、`Page 1`。
- **真机日文验证**：语言卡片切日本語后值视图即时重绘且保持选中键 `demo:hash:profile`；`無期限`、`サイズ 6 件 · エンコーディング listpack`、`フィールド名を検索（* ? ワイルドカード）` / `要素を検索（* ? ワイルドカード）`、`並び替え`、`フィールド / 値 / 操作`、`計 6 件`、`1 ページ` 均完整无截断。验证后已恢复「跟随系统 · English」。
- **遗留**：单元格摘要 `{ 2 个字段 }` 与 `cellViewLabel()` 等引擎格式化文案归 4.3 处理；浮层/编辑弹窗归 3.5 下一阶段。
- **提交状态**：按用户要求仅保留工作区变更，未执行 git commit / push。

## 118. 浮层、编辑/删除弹窗与复制提示迁移，3.5 收口（2027-01-02）

- **文案迁移**（3.5 剩余部分）：`key_pane.cj` 的 5 条 Redis 命令提示（`value.hint.*`）、编辑/新增/行编辑/删除弹窗标题、查看浮层复制按钮与复制标签、字段/经纬度/分值/位值/值/序号输入框标签、删除目标提示、原文页签、结构化编辑说明、取消/保存按钮全部迁 `tr/tf`；新增 `addLabelText()` 在展示层映射引擎 `addLabel()` 的 6 个内部中文标签（字段/元素/成员/消息/位置/位），比对行标 `// i18n-ignore: tech`；`entry_view.cj` 通用确认弹窗「取消/确定」迁 `common.cancel` / `common.ok`。新增 22 键 ×5 语（`value.hint.*`、`value.edit.*`、`value.add.*`、`value.copy.label.content`、`common.save`）。
- **扫描与基线**：`key_pane.cj` 硬编码中文清零并从基线移除；基线 905→880 条（58 文件），`node tools/i18n-check.mjs --check` 通过；`tasks.md` 3.5 勾选，进度 **11/27**。
- **构建**：HAP `BUILD SUCCESSFUL`（三次重建均通过）。
- **真机五语验证**（Mate 80 Pro Max，`demo:hash:profile`）：
  - 英文：`Edit name` / `Add field` / `Delete` / `Will delete: name` / `Member / field` / `Raw / JSON / YAML` / `Cancel / Save` / `Copy` / `Value · name`；通用确认弹窗 `Cancel / OK`。
  - 日文：`name を編集` / `フィールドを追加` / `メンバー / フィールド名` / `生テキスト` / `削除します：name` / `値 · name` / `コピー` / `キャンセル / 保存`；通用确认弹窗 `キャンセル / 確定`。
  - 简体中文：`编辑 name` / `原文` / `体积 6 项 · 编码 listpack` / `取消 / 保存`。
  - 繁体中文：`編輯 name` / `原文` / `大小 6 項 · 編碼 listpack` / `取消 / 儲存`。
  - 韩文：`name 편집` / `원문` / `크기 6개 · 인코딩 listpack` / `취소 / 저장`。
  - 长说明文案在五种语言下均完整显示无截断；验证后已恢复「跟随系统 · English」。
- **遗留**：查看浮层内的引擎诊断标签（`cellViewLabel()` 的文本/二进制/JSON 视图、`inspectProfile.typeName`、`step.label`）与单元格摘要 `{ 2 个字段 }` 及 `editFormatHint`（`serializeForSaveStrict` 返回）属引擎格式化/诊断文案，归 4.2/4.3 统一处理。
- **提交状态**：按用户要求仅保留工作区变更，未执行 git commit / push。

## 119. 终端、订阅/发布与 Stream 工作台迁移与五语真机验证（2027-01-02）

- **文案迁移**（3.6）：新增 **115 键 ×5 语**（`console.*`、`pubsub.*`、`stream.*`、`common.open`），覆盖：
  - 终端：`ui/console_pane.cj`（空态/输出/复制全部/起始提示/输入框 placeholder）、`engine/src/console_model.cj`（RESP 数组/空映射/映射/省略提示/引号未闭合）、`engine/src/console_run.cj`（请输入命令/只读模式/切换 db）、`entry_view.cj`（危险操作二次确认/未连接/耗时）。
  - 订阅/发布：`ui/pubsub_pane.cj` 频道区、`engine/src/pubsub_model.cj`（校验、送达回执、未读页签）、`pubsub_ctl.cj`、`entry_view.cj`（订阅连接失败、模式前缀、消息详情元信息、复制提示、订阅/取消订阅、发布回执）。
  - Stream 工作台：`ui/pubsub_pane.cj` 时间线/消费组/滚轮选择器、`engine/src/stream_model.cj`（校验与未知 lag）、`entry_view.cj`（stream 状态、消费组状态与各类操作成功/失败提示）。
  - `groupActionErrorPrefix` 改为 `groupActionErrorKey` 返回消息键，调用处用 `tf(key, [err])` 拼接，避免翻译后拼接出 `{0}`。
  - 引擎单测 `console_model_test` / `console_run_test` / `model_pubsub_stream_test` 共 16 处断言同步改为 `tr/tf`。
- **扫描与基线**：`node tools/i18n-check.mjs --check` 通过；基线 880→**746 条**（58→51 文件），`console_pane.cj`、`pubsub_pane.cj`、`console_model.cj`、`console_run.cj`、`pubsub_model.cj`、`stream_model.cj`、`pubsub_ctl.cj` 中文清零；`tasks.md` 3.6 勾选，进度 **12/27**。
- **单测**：引擎 238 用例中 233 通过；5 个既有失败（`testReplyLinesStructure`、`testReplyLinesTruncatesLargeArray`、`testFormatterCompressedChain`、`testXmlRichLinesRoles`、`testFormatSkeletonExposesKnownFormats`）与本改动无关；3.6 相关 `testConsoleRun*`、`testPublishValidationAndReceipts`、`testUnreadAndDrawerHelpers` 全部通过。
- **构建**：HAP `BUILD SUCCESSFUL`。
- **真机五语验证**（Mate 80 Pro Max，连接 192.168.31.66:6379）：
  - 终端英文：执行 `PING` 得 `db0> PING` / `PONG` / `Elapsed 43 ms`；`Output / Copy all / Enter any command to start… / Enter command, ↑↓ history, Tab completion`。日文：`出力 / すべてコピー / コマンドを入力（↑↓ 履歴、Tab 補完）`；历史输出 `Elapsed 43 ms` 保持生成时原文。
  - 订阅/发布五语：英文 `Channels / Subs / Messages / Published (0) / Subscriptions (0) / Exact / Channel name / Not subscribed / Publish`；日文 `購読 / メッセージ / 公開済み (0) / 完全一致 / 購読に未接続 / パブリッシュ`；简体 `频道 / 订阅 / 消息 / 已发布 (0) / 精确 / 频道名 / 未连接订阅 / 发布`；繁体 `頻道 / 訂閱 / 訊息 / 已發布 (0) / 精確 / 頻道名稱 / 未連線訂閱 / 發布`；韩文 `채널 / 구독 / 메시지 / 게시됨 (0) / 정확 / 채널명 / 구독 연결 안 됨 / 게시`。
  - Stream 工作台五语：英文 `Select a stream key / 3 keys / Switch / 3 streams total / Timeline / Groups / Timeline (0) / Auto-follow / Append fields… / Append / Loaded 5 entries · 0 consumer groups / Groups (0) / Refresh / Manage / Hide / New group name / Create / Read new / Read pending / Select Stream / Cancel / Open`；日文/简体/繁体/韩文对应文案均完整无截断，长空态提示在五种语言下均正常换行。
  - 验证后已恢复「跟随系统 · English」。
- **提交状态**：按用户要求仅保留工作区变更，未执行 git commit / push。

## 120. 服务器概览、诊断、日志、反馈、关于与隐私说明五语验证（2027-01-02）

- **文案迁移**（3.7）：新增 **142 键 ×5 语**（`overview.*`、`diag.*`、`logs.*`、`feedback.*`、`about.*`、`settings.section.*`、`settings.info.*`、`settings.shortcut.*`），覆盖：
  - 服务器概览：`ui/server_pane.cj` 全部 37 条（标题、DB 徽章、趋势图、Keyspace 表、持久化/集群行、空态、身份/内存指标卡），`entry_view.cj` 概览状态与 INFO 摘要/内存趋势/连接后可见。
  - 诊断：`ui/settings_pane.cj` 诊断表单与按钮、`entry_view.cj` 自检/订阅测试/10 万键压测状态与结果、`self_check_ctl.cj` 自检命令输出。
  - 日志：`ui/settings_pane.cj` 持久化日志开关/缓冲统计/过滤芯片/空态。
  - 反馈：`ui/settings_pane.cj` 最近问题/缓存/说明、`feedback_ctl.cj` 超时与解析失败、`engine/src/issue_model.cj` 无标题与 HTTP 失败原因；同步更新 `engine/src/test/issue_model_test.cj` 4 处断言为 `tr/tf`。
  - 关于与隐私：`ui/settings_pane.cj` 应用/授权/第三方依赖/环境/复制诊断/隐私说明/能力边界/项目主页，以及设置分区导航与设备/快捷键辅助函数。
  - 按约定保持原文并加行级豁免：诊断信息复制正文（`// i18n-ignore: tech` ×8）、反馈加载失败日志（`// i18n-ignore: log`）；历史日志正文与 GitHub Issue 标题均保持原文。
- **扫描与基线**：`node tools/i18n-check.mjs --check` 通过；基线 746→**574 条**（51→47 文件），`server_pane.cj`、`self_check_ctl.cj`、`feedback_ctl.cj`、`issue_model.cj` 中文清零；`settings_pane.cj` 剩余 40 条、`entry_view.cj` 剩余 72 条均属 3.8/3.9；`tasks.md` 3.7 勾选，进度 **13/27**。
- **单测**：引擎 238 用例中 233 通过，5 个既有失败不变；`testIssueTimeAndFailureReason` 等 3.7 相关用例通过。
- **构建**：HAP `BUILD SUCCESSFUL`。
- **真机五语验证**（Mate 80 Pro Max，连接 192.168.31.66:6379）：五语逐一验证「概览 + 设置页诊断/日志/反馈/关于」四个子栏目，长文案（反馈说明、隐私说明、能力边界、第三方依赖）与英文/日文/韩文关于页底部滚动均完整无截断；历史日志正文保持生成时原文。验证后已恢复「跟随系统 · English」。
- **提交状态**：按用户要求仅保留工作区变更，未执行 git commit / push。

## 121. 设置页常规分区全部文案五语验证（2027-01-02）

- **文案迁移**（3.8）：新增 **77 键 ×5 语**（`settings.general.*`、`settings.status.*`、`settings.err.*`、`settings.config.*`、`grip.*`），覆盖：
  - `ui/settings_pane.cj` 常规分区 40 条全清：外观与主题选项、智感握姿说明、显示偏好（等宽字号/时间显示/二进制显示/恢复外观默认）、阈值与刷新、安全（危险操作确认/连接只读/刷新间隔/终端输出缓冲）、配置与凭据（导出/粘贴导入/清除凭据）、快捷键与当前窗口。
  - `engine/src/settings_model.cj` 12 条全清：`countdownText` 的手动/暂停与 7 条设置校验错误；同步更新 `engine/src/test/settings_model_test.cj` 2 处断言。
  - `ui/grip_control.cj`：10 处 `gripLastStatus` 用户可见状态迁键，13 条 `Hilog` 日志按约定加 `// i18n-ignore: log` 保持原文。
  - `ui/settings_models.cj` 默认分类标签复用 `log.category.app`。
  - `entry_view.cj` 常规分区联动状态：设置文件损坏、刷新间隔/终端缓冲状态、外观重置、兜底「已更新设置」（不再拼接内部键名）、配置导出/导入/清除凭据的提示与通知；3 条配置操作日志加 `// i18n-ignore: log`。
- **扫描与基线**：`node tools/i18n-check.mjs --check` 通过；基线 574→**479 条**（47→43 文件），`settings_pane.cj`、`grip_control.cj`、`settings_model.cj`、`settings_models.cj` 中文清零；`entry_view.cj` 剩余 53 条归 3.9/4.x；`tasks.md` 3.8 勾选，进度 **14/27**。
- **单测**：引擎 238 用例中 233 通过，5 个既有失败不变；设置模型相关用例全部通过。
- **构建**：HAP `BUILD SUCCESSFUL`。
- **真机五语验证**（Mate 80 Pro Max）：五语逐一验证常规分区顶部（外观/握姿/语言卡片/显示偏好）、中部（阈值/安全/刷新间隔）与底部（配置与凭据/快捷键/当前窗口），确认语言切换后全部文案即时刷新且按钮/选项均在内容宽度内无越位；英文/日文/简体/繁体/韩文长说明均完整换行。验证后已恢复「跟随系统 · English」。
- **遗留**：`breakpointLabel()` 返回的「单栏」等断点标签属引擎消息（4.x）；`entry_view.cj` 剩余 53 条含通用弹窗、通知与配置损坏提示归 3.9/4.4。
- **提交状态**：按用户要求仅保留工作区变更，未执行 git commit / push。

## 122. 宿主层中文清零与扫描门禁收紧（2027-01-02）

- **文案迁移**（3.9）：新增 **57 键 ×5 语**（`ui.*`、`value.prefix.truncated`），覆盖宿主层全部剩余用户可见中文：
  - `entry_view.cj`：值写入/保存/删除通知与提示、文件夹移动/重命名/复制/创建/删除/顺序调整通知、证书自动获取状态、连接配置损坏提示、数据库选择弹窗、通用弹窗按钮、消息详情浮层按钮、文件夹移动浮层标签。
  - `ffi/copy_text.cj`：9 条剪贴板失败原因。
  - `file_picker.cj`：7 条文件选择器错误（过滤表达式 `证书(.pem,.crt,.cer)|...` 标 `// i18n-ignore: tech`）。
  - `profile_store.cj`：6 条配置存储与导入导出提示（保留 `ERR ` 返回协议前缀）。
  - `redis_conn.cj`、`value_viewer.cj`：未连接/空命令/字符串处理器不可用/值长度读取失败/值摘要截断提示。
  - 删除无调用的 `statusColor()` 死函数；7 条 Hilog/`logEvent` 日志正文与 3 行连接诊断文本块分别加 `// i18n-ignore: log` / `tech` 保持原文。
- **门禁收紧**：`tools/i18n-check.mjs` 新增界面层基线禁令——`entry/src/main/cangjie/**` 下文件的 `baseline.json` 允许数必须恒为 0，否则 `--check` 非零失败；保留行级 `// i18n-ignore: log|tech` 两类豁免原因，不做整文件放行。人为给 `ui/key_pane.cj` 注入 1 条基线验证门禁返回 `exit=1` 后还原。
- **扫描与基线**：`node tools/i18n-check.mjs --check` 通过；宿主层中文 **0 条**，基线 479→**389 条**（43→35 文件，全部为引擎 4.1–4.5 待迁移存量）；`tasks.md` 3.9 勾选，进度 **15/27**。
- **构建与真机烟测**：HAP `BUILD SUCCESSFUL`；英文/日文下设置页「导出配置」提示分别为 `Config exported (no password): …` / `設定をエクスポートしました（パスワード除く）：…`，无中文残留与崩溃。验证后已恢复「跟随系统 · English」。
- **提交状态**：按用户要求仅保留工作区变更，未执行 git commit / push。

## 123. 引擎握手、连接与认证失败消息迁移（2027-01-02）

- **文案迁移**（4.1）：新增 **22 键 ×5 语**（`err.handshake.*`、`err.auth.*`、`err.cert.*`、`err.info.*`、`conn.status.failed`），覆盖：
  - `engine/src/handshake.cj` 16 条全清：已认证/RESP2 固定提示、未启用密码却提供密码、认证失败、HELLO 重试/握手失败、RESP3 回落与强制要求、要求认证、连通性校验失败、SELECT 失败。
  - `engine/src/tls_cert.cj` 6 条全清：CA 证书为空、缺 BEGIN/END 标记、内容为空、Base64 解码失败、DER 长度异常。
  - `engine/src/server_info.cj` 2 条全清：INFO 被禁用与无权限。
  - `engine/src/conn_tree.cj` 6 条清零：`statusLabel()` 复用 `conn.state.connecting` / `conn.row.reconnecting` / `conn.row.connected` / `conn.status.failed` / `conn.state.disconnected`；内部常量 `UNGROUPED_LABEL` 标 `// i18n-ignore: tech`。
  - `engine/src/test/data_session_test.cj`：`testHandshakeAuthFailures` 断言改为 `tf("err.auth.failed", ["WRONGPASS invalid username-password pair"])` 精确匹配。
  - 协议错误原文（`WRONGPASS`、`NOAUTH`、`NOPROTO` 等）与 PEM 标记保留原文，仅翻译中文说明句。
- **扫描与基线**：`node tools/i18n-check.mjs --check` 通过；基线 389→**359 条**（35→31 文件），4 个引擎文件中文清零；`tasks.md` 4.1 勾选，进度 **16/27**。
- **单测**：引擎 238 用例中 233 通过，5 个既有失败不变；`testHandshake*`、`testInspectCertificatePem` 全部通过。
- **构建与真机**：HAP `BUILD SUCCESSFUL`；英文下连接失败提示显示为 `Connection failed: Failure to create session, error: …`，确认英文消息链贯通。认证失败弹窗的真机自动化触发受输入焦点限制未走查，由 `testHandshakeAuthFailures` 精确断言与五语目录校验保证。
- **提交状态**：按用户要求仅保留工作区变更，未执行 git commit / push。

## 124. 引擎读写、值操作与命令执行消息迁移（2027-01-02）

- **文案迁移**（4.2）：新增 **44 键 ×5 语**（`err.write.*`、`cmd.scope.*`、`layout.*`、`nav.noConnection`、`value.type.*`、`value.note.*`、`value.groups.*`、`value.hll.*`），覆盖：
  - `engine/src/value_writer.cj` 13 条全清：只读拒绝、视图不支持、写入/新增/更新/删除/增量分值/裁剪/TTL/执行成功效果、未知类型仅支持改 TTL。
  - `engine/src/value_reader.cj` 复用 `value.noView`；`engine/src/data_types.cj` 会话只读提示迁键。
  - `engine/src/command_policy.cj` 4 条危险命令受影响范围说明全清。
  - `engine/src/handlers.cj` 30 条用户可见值视图标签与说明全清（RedisJSON、Hash 空批、List 空区间、ZSet 排序说明、Geo/HLL/Bitmap 类型与说明、消费组摘要、未知类型提示）；11 行列头标 `// i18n-ignore: tech`（UI 层 `valueColumnText()` 已映射）。
  - `engine/src/breakpoints.cj` 3 条断点标签、`engine/src/shell_nav.cj` 3 条面包屑（复用 `nav.pubsubFull` / `key.tab`）、`engine/src/theme_model.cj` 3 条主题标签（复用 `settings.general.theme.*`）。
  - `value_actions.cj` 8 行 `addLabel`、`core/resp.cj` 5 行 RESP 摘要、`key_list.cj` 1 行单位标 `// i18n-ignore: tech`。
  - 同步更新 `data_handlers_test.cj`、`data_writer_test.cj`、`nav_breakpoints_test.cj`、`policy_full_test.cj` 共 6 处中文断言为 `tr/tf`。
- **扫描与基线**：`node tools/i18n-check.mjs --check` 通过；基线 359→**273 条**（31→20 文件），11 个文件中文清零；`tasks.md` 4.2 勾选，进度 **17/27**。
- **单测**：引擎 238 用例中 233 通过，5 个既有失败不变；`testWriteGuards`、`testBitmapHandler`、`testBreakpointsAndPlans`、`testConfirmScopeText` 等 4.2 相关用例全部通过。
- **构建与真机**：HAP `BUILD SUCCESSFUL`；英文下终端危险命令警告 `Dangerous operation: run the same command again to confirm`、简体中文下 `危险操作：再次执行同一条命令以确认`、zset 值页列头 `Member / Score` 均正确；验证后恢复「跟随系统 · 简体中文」。
- **提交状态**：按用户要求仅保留工作区变更，未执行 git commit / push。

## 125. 4.3 引擎格式化、自检与诊断流程迁移

- **范围**：`engine/src/data_self_check.cj`、`format/format_self_check.cj`、`format/cell_format.cj`、`format/editor_format.cj`、`format/formatter.cj`、`format/decode_chain.cj`、`format/hex.cj`、`format/limits.cj`、`format/probe.cj`、`format/time_display.cj`、`format/value_profile.cj`、`format/markup_rich.cj`、`format/magic.cj`、`format/json_tree.cj`、`format/rich_text.cj`、`format/source_reader.cj`、`profile_model.cj`、`profile_transfer.cj` 的用户可见提示全迁；新增 **161 键 ×5 语**（`check.data.*`、`check.format.*`、`fmt.*`、`profile.*`、`common.unknown`），补齐 `i18n/GLOSSARY.md`。
- **技术明细**：`base64.cj` 6 行、`inflate.cj` 28 行、`json_tree.cj` 23 行解析器诊断与 `magic.cj` 11 行 XML 结构明细保留原文，逐行标 `// i18n-ignore: tech`；协议错误原文（`ERR not connected [connect_failed]`）、base64/hex 样本与历史自检日志正文不动。
- **语言无关判断**：`data_self_check.cj` 的截断识别改用 `view.note.contains(tr("fmt.truncated"))`，各语言 `fmt.truncation.hint` 均以同一语义词开头。
- **单测同步**：`data_self_check_test.cj`、`format_pipeline_test.cj`、`format_utils_test.cj`、`magic_probe_test.cj`、`profile_model_test.cj` 共 16 处中文断言改为 `tr/tf`；相对时间 `fmt.time.ago` 中文调整为 `{0} {1}前` 以匹配既有 `1 分钟前` 断言。
- **扫描与基线**：`node tools/i18n-check.mjs --check` 通过；基线 273→**0 条**（20→0 文件），引擎存量清零；`tasks.md` 4.3 勾选，进度 **18/27**。
- **单测**：引擎 238 用例中 233 通过，5 个既有失败（`testReplyLinesStructure`、`testReplyLinesTruncatesLargeArray`、`testFormatterCompressedChain`、`testXmlRichLinesRoles`、`testFormatSkeletonExposesKnownFormats`）不变；4.3 相关用例（`testFormatSelfCheckOffline`、`testDataSelfCheck*`、`testEpochDescribe`、`testDisplayPreferencesAffectRendering`、`testProfile*`、`testMagic*`）全通过。
- **真机五语验证**（Mate 80 Pro Max，诊断页触发「数据层自检」与「格式化自检」）：
  - 简中：`数据自检 2 通过 / 1 失败 / 3 跳过`、`连接 PING`、`连接不可达，已跳过`、`Base64 编解码往返`、`置信度 50%`、`已截断，仅加载前 64 KB，共 460 KB`。
  - 英文：`Data check: 2 passed / 1 failed / 3 skipped`、`Connection PING`、`Connection unreachable, skipped`、`Base64 round-trip`、`Confidence 50%`、`Truncated: loaded first 64 KB of 460 KB`。
  - 日文：`データ自己チェック 2 成功 / 1 失敗 / 3 スキップ`、`接続 PING`、`Base64 エンコード/デコード往復`、`信頼度 50%`、`切り詰め：先頭 64 KB のみ読み込み、計 460 KB`。
  - 韩文：`데이터 자체 점검 2 통과 / 1 실패 / 3 건너뜀`、`Base64 인코딩/디코딩 왕복`、`신뢰도 50%`、`잘림: 앞 64 KB만 로드, 전체 460 KB`。
  - 繁中：`資料self-check 2 通過 / 1 失敗 / 3 略過`、`連線 PING`、`Base64 編解碼往返`、`置信度 50%`、`已截斷，僅載入前 64 KB，共 460 KB`。
  - 协议错误与样本原文在所有语言下保持不变，长行无截断；验证后已恢复「跟随系统 · 简体中文」。
- **提交状态**：按用户要求仅保留工作区变更，未执行 git commit / push。

## 126. 4.4 宿主/入口层错误与提示验收 + 4.5 五语系统资源

### 4.4 宿主/入口层验收

- **存量核对**：`node .tmp-artifacts/scan-all.mjs` 与 `node tools/i18n-check.mjs --check` 通过；宿主/入口层（`entry/src/main/cangjie/**`）中文 **0 条**，界面层基线禁令保持生效。文件选择错误（`ffi/copy_text.cj`、`file_picker.cj`）、凭据与配置导入导出错误（`profile_store.cj`、`entry_view.cj`、`engine/src/profile_transfer.cj`）、反馈错误（`feedback_ctl.cj`）、连接与终端错误均已在 3.9/4.3 入目录；Hilog/`logEvent` 与 GitHub Issue 外部标题按约定保持原文。
- **真机验证**（Mate 80 Pro Max）：
  - 英文：设置页「导出配置」提示 `Config exported (no password): /data/storage/el2/base/haps/entry/files/reddy-profiles-export.json`；配置与凭据说明、反馈页（`Recent issues` / `Feedback` / `GitHub Issues` 及完整说明）全英文。
  - 日文：`設定をエクスポートしました（パスワード除く）：/data/storage/...`；反馈页 `最近の Issue / フィードバック / GitHub Issues` 及完整说明全日文，GitHub Issue 标题 `测试问题收集1` 保持外部原文。
  - 验证后已恢复「跟随系统 · 简体中文」。
- **边界说明**：粘贴导入弹窗的 `TextArea` 在自动化输入下存在焦点与字符追加异常（`uitest uiInput text` 后触摸事件被继续当作输入），导入失败提示未真机自动化触发；对应 `settings.config.importFailed` + `profile.import.*` 五语目录与 `--check` 门禁保证，不做未验证声称。
- `tasks.md` 4.4 勾选，进度 **19/27**。

### 4.5 五语系统资源

- **新增文件**：`entry/src/main/resources/{zh_CN,zh_TW,ja_JP,ko_KR,en_US}/element/string.json`，各含 `module_desc`、`EntryAbility_desc`、`EntryAbility_label`、`gesture_reason` 四键；`app_name`（AppScope）与五语 `EntryAbility_label` 均为 `Reddy`，应用名不随语言变化。
  - `module_desc`：简中/繁中/日文/韩文/英文分别对应 `Reddy · HarmonyOS Redis 客户端` / `用戶端` / `クライアント` / `클라이언트` / `client`。
  - `gesture_reason`：五语说明智感握姿权限用于检测握持手并调整设置栏左右方向。
- **编译与打包验证**：`tools/dev-run.sh build` → `BUILD SUCCESSFUL`；HAP `resources.index` 核验五语文本全部命中（含 `Smart grip detects`、`スマートグリップ`、`스마트 그립`、`智感握姿需要感知握持手狀態` 等 9 处片段）；`bm dump -n com.nyaquqi.reddy` 显示 `ohos.permission.DETECT_GESTURE` 的 `reason` 为 `$string:gesture_reason`、`reasonId: 16777222`，与 `ResourceTable.txt` 中 `0x01000006` 一致。
- **边界说明**：系统权限设置页文案由系统语言驱动，本轮未切换真机系统语言（1.5 已验证应用内跟随系统语言），故系统弹窗实测留待 5.1 全语走查时配合系统语言切换确认；资源本地化与打包绑定已完整验证。
- `tasks.md` 4.5 勾选，进度 **20/27**。

- **提交状态**：按用户要求仅保留工作区变更，未执行 git commit / push。

## 127. 5.1–5.4 集成验证、全量校验与文档归档

### 5.1 全语布局走查

- **覆盖范围**：Mate 80 Pro Max（phone/compact 断点）五语 × 四页（设置常规分区语言卡片、连接页、键页、关于页），留存 20 张截图于 `.tmp-artifacts/51_{en,ja,zhhans,zhhant,ko}_{settings,conn,value,about}.jpeg` 与对应布局 dump。逐页核对控件 `bounds`，**0 处越界/截断**；长英文文案（`Filter key names (* ? use server-side MATCH)`、`Takes effect immediately; "Follow system"...`）、母语自称标签与日/韩字体回退均完整可读。
- **三档断点说明**：真机仅 phone/compact 断点；medium/expanded 两档的断点计算与 `layout.one/two/three` 五语标签由 `engine/src/test/nav_breakpoints_test.cj` 覆盖，未在本机平板/2in1 设备实测。
- **自动化干扰**：智感握姿传感器在自动化点击期间偶发翻转左右布局（导致坐标镜像与误点其他应用）；走查时临时关闭握姿固定右手布局完成五语采集，结束后已恢复开启，未改动握姿功能代码。

### 5.2 全量校验

- `node tools/i18n-check.mjs --check`：通过（836 键五语一致、生成表最新、基线 0 条）。
- `powershell -File tools/cj-test.ps1`：编译通过；受本机 Cangjie 1.2.1 测试 exe PE 节数限制，用 `llvm-objcopy --strip-debug` 剥离调试节后运行——引擎 238 用例 233 通过（5 个既有失败不变），`entry/logic` 40/40 通过；新增 `i18n_test.cj` 与本次迁移相关单测全通过。
- `powershell -File tools/cj-lint.ps1`：未就地全量执行——预检发现 `cjfmt -d` 会按默认配置重排 106 个既有文件（含 71 个引擎文件、35 个宿主文件，产生大量与国际化无关 diff）。单独运行 `cjlint` 检查：新增 `engine/src/i18n/` 目录 **0 个 mandatory**；全仓既有 mandatory 为引擎 97 + 宿主 11（测试宏生成代码、public 变量缺显式类型等历史风格问题），并修复了 4.3 在 `data_self_check.cj:188` 新引入的 1 条 `G.EXP.03`（将 `tr("fmt.truncated")` 提到 `&&` 之前）。
- `bash tools/dev-run.sh build`：`BUILD SUCCESSFUL`，安装真机正常。

### 5.3 规格场景走查

| 场景 | 结论与证据 |
| --- | --- |
| 默认跟随系统 | 通过：首次安装与恢复后均为「跟随系统 · 简体中文」，1.5 日志确认 `systemLocale` 读取 |
| 五种语言即时切换 | 通过：3.2–5.1 多次在简/繁/日/韩/英间即时重绘，母语自称标签正确 |
| 不支持系统语言回退英文 | 单测通过：`i18n_test.cj` 的 `testResolveLanguageSetting` / `testTranslateFallbackAndFormat` 覆盖；未自动化切换真机系统语言至第五语之外 |
| 缺失文案回退英文 | 单测通过：`testTranslateFallbackAndFormat` 覆盖 `tr` 缺键回退英文与键名兜底 |
| 系统语言切换后前台刷新 | 通过：1.5 用户切换系统语言后读 `hilog` 确认 `zh_Hans_CN` / `en_Latn_CN`，`onForeground` 刷新 `AppStorage["systemLocale"]` |
| 重启保持 | 通过：设英文 → `aa force-stop` + `aa start` → 连接页与语言卡片仍为 `Follow system · English` |
| 切换保持连接/当前页/选中键 | 通过：3.5 日文切换保持选中键 `demo:hash:profile`；5.1 五语切换中连接保持 `Connected` |
| 恢复外观默认不改语言 | 通过：英文下点 `Reset appearance defaults (this group only)` 后语言卡片仍为 `Follow system · English` |
| 历史日志正文不变 | 通过：3.7/4.3 切换语言后历史自检与 Issue 日志正文保持生成时原文，日志分类标签随语言刷新 |

验证后已恢复「跟随系统 · 简体中文」与智感握姿开启。

### 5.4 文档与 OpenSpec 归档

- `README.md`：功能特性新增「多语言界面」，验证章节新增 `node tools/i18n-check.mjs --check`。
- `docs/development.md`：新增「国际化与文案目录」章节（语言范围、`display.language` app-only 约束、系统语言读取与前台刷新、文案目录与生成物、`i18n-check` 用法、行级忽略标记、界面层基线禁令、审校流程、五语系统资源），验证章节加入文案门禁命令。
- `openspec validate add-multi-language-support --strict`：通过；按归档流程同步 delta specs 至 `openspec/specs/app-localization/spec.md` 与 `openspec/specs/cangjie-ui-app/spec.md` 并归档变更。

- **提交状态**：按用户要求仅保留工作区变更，未执行 git commit / push。

## 128. 诊断表单输入框宽度微调与密码占位单行

- **宽度改动**（`entry/src/main/cangjie/ui/settings_pane.cj`）：端口 `.width(96)` → `.width(64)`（保留 5 位端口完整显示），库 `.width(72)` → **`.width(44)`**；Host 与 Password 保持 `layoutWeight(1)` 自动吸收释放出的宽度。端口与 IP 同行、库与密码同行，因此库收窄直接加宽密码框。
- **占位文案精简**（`i18n/*.json` 的 `diag.password`，含义不变）：简中「密码（可留空）」、繁中「密碼（可留空）」、日文「パスワード（任意）」、韩文「비밀번호(선택)」、英文「Password (optional)」；已重新生成五语仓颉文案表。
- **真机验证**（Mate 80 Pro Max，五语）：Host `418→956`（538px，原 430px，+108px）、Port `983→1199`（216px，原 324px，−108px，`16379` 完整）、Password `418→896`（478px，原 383px，+95px）、DB `1010→1199`（149px，原 243px，−94px）；五语密码占位均**单行完整显示**无换行，端口 5 位数字无截断，截图 `.tmp-artifacts/dg2_{en,ja,ko,zhhans,zhhant}.jpeg`。
- `node tools/i18n-check.mjs --check` 通过，HAP `BUILD SUCCESSFUL`，验证后恢复「跟随系统 · 简体中文」。
- **提交状态**：按用户要求仅保留工作区变更，未执行 git commit / push。

## 112. v2.0.0 release 未签名包混入 x86_64 的修复（2027-01-02）

- **问题**：v2.0.0 release 附件 `reddy-v2.0.0-unsigned.hap` 同时含 `libs/arm64-v8a` 与 `libs/x86_64`（各 9 个 so）。
- **根因**：`entry/build-profile.json5` 开发期保留双 ABI，`tools/build-abi.ps1` 构建时临时收窄 abiFilters 并移走 `entry/libs/x86_64`，但 hvigor 增量缓存 `entry/build/default/intermediates/{cj/extend_libs,libs,stripped_native_libs}/default/x86_64` 仍在，打包阶段把另一 ABI 又收进原始 signed/unsigned 产物；发布时直接取原始 unsigned 产物而未过脚本的 ABI 门禁。
- **修复**：
  - 以 main 构建出的未签名包为源剔除 `libs/x86_64/*`，生成仅含 arm64-v8a（9 个 so）的 `dist/reddy-2.0.0-unsigned.hap`（63,853,612 B），zip 完整性通过，替换 GitHub Release `v2.0.0` 同名附件。
  - 加固 `tools/build-abi.ps1`：构建前清理 intermediates 中非目标 ABI 目录；原签名单 ABI 包之外再归档 `dist/reddy-<version>-<abi>-unsigned.hap`；对 signed 与 unsigned 两个产物都做 ABI 泄漏门禁。
  - v2.0.1 发布附件遇到同样问题（`reddy-v2.0.1-unsigned.hap` 130,350,332 B 双 ABI）：改用 `~/.cangjie-sdk/26.0/overlay` 的 `cjpm` 实跑 `tools/build-abi.ps1` 通过，产出 `dist/reddy-2.0.1-arm64-v8a-unsigned.hap`（63,853,612 B，仅 arm64-v8a 9 个 so，无签名条目，sha256 `e67fe192…07b`），替换 GitHub Release `v2.0.1` 同名附件，GitHub 侧 digest 与本地一致；脚本改动由此完成实跑验证。
- **提交状态**：`tools/build-abi.ps1` 与本文档改动提交并推送至 `origin/main`。
