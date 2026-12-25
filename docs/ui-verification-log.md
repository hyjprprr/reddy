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
