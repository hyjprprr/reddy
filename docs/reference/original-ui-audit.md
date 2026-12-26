# 原 ArkTS 应用逐页审计（迁移前事实记录）

来源：`docs/reference/arkts-source/ets/**`（v1.0.2 源码归档）与
`docs/reference/baseline/arkts-v102/**`（同分辨率截图）。原始 v1.0.2 安装包不在仓库中，
本文件先按源码逐页固定结构与交互；能抓图的页面以截图复核，不能抓图的以源码为准。

## 0. 外壳（ShellParts.ets）

- 顶栏：18vp 兔子标 + 面包屑（12vp、次要色、可省略）；右侧胶囊组固定间距 6vp：
  - 已连接时「库 dbN ⌄」胶囊（accent 文字 + accent_soft 底，chevron 展开旋转 180°）；
  - 只读胶囊（warning 文字 + warning_soft 底）；
  - 状态胶囊（6vp 圆点 + 文案，按成功/告警/失败/次要着色）；
  - 主题胶囊（字形 + 文案）。
- 底部 dock：连接 / 终端 / 订阅 / 设置四项，图标 + 10vp 文字，选中 accent。
- 空态 EmptyState：大字形 + 标题 + 两行说明 + 主按钮，整体居中。
- 其它零件：FolderIcon、FolderHeader、ErrorBanner、SplitHandle、DockParticles。

## 1. 连接页（ConnPane.ets）

- 页头：`连接`（12.5vp Medium）+ 数量（10.5vp 次要）+ 右侧两个独立入口
  `+ 连接`、`+ 文件夹`（11vp accent，各自 6/3 内边距）。
- 空态仅在「无连接且无文件夹」时出现：`⇄` + 还没有任何连接 + 说明 + `新建连接`。
- 树形列表（平铺 depth 行）：
  - 文件夹行：展开箭头 + FolderIcon + 名称 + 数量；操作条含 子分组/重命名/删除；
  - 连接卡片两行：名称（12.5 Medium）+ 徽标（待补全/只读/危险）+ 状态圆点与文案 + `编辑`；
    第二行 `host:port / dbN`（10.5 次要）；失败/重连时追加错误详情 + `重试`；
  - 右键菜单（顶层受控）、左滑删除、悬停服务摘要卡、拖拽排序/移入文件夹、底部“放到顶层”落点。
- 新建/编辑连接是 **CustomDialog 弹窗**，不是内联表单：
  - 标题 `新建连接` / `编辑连接`；
  - 拓扑 chips：单机 / Sentinel / Cluster（30vp 高，选中 accent_soft + accent_border）；
  - TLS 开关行（标题 + 说明 + Switch）；开启后出现 CA PEM 多行输入与说明；
  - 主机 / 端口（80 宽）/ 密码 / 库（80 宽）/ 名称，全部 FloatingInput，30vp 高；
  - 错误提示行；`取消` 与 `保存并连接`（编辑态为 `保存`）。
- 文件夹弹窗：新建顶层 / 新建子分组 / 重命名，单输入框 + `取消` / `创建`（或 `重命名`）。

## 2. 服务器概览（ServerPane.ets）

- 页头：`Redis <version> · <role|mode>`（11vp 次要）+ `刷新` / `采集中…`。
- 未连接且无状态时整页空态（字形「库」+ 未连接 + 说明）。
- 已连接内容（最大宽 720，纵向滚动，间距 12）：
  - 当前库键数横幅：`当前库键数` + 大数字（22vp Bold accent）+ `dbN / N 库`；
  - 身份：2×2 指标卡（版本/角色/运行时长/操作系统）；
  - 内存与命中率：2×2 指标卡（已用/最大/碎片率/命中率）；
  - 趋势图（ServerTrend）；
  - Keyspace 表：库/键数/过期/平均 TTL，当前库高亮，无键时显示 `dbN · 当前 无键`；
  - 复制与持久化：副本 / 最近 RDB / 待写入 / AOF；
  - 集群节点列表（有节点时）。
- 指标卡：标签 10vp + 数值 16vp Medium + 来源 9vp，bg_code 底 + 1px 边框，圆角卡片。

## 3. 键浏览 / 值（KeyPane.ets、ValuePane.ets、ValueOverlay.ets）

- 键列表使用 LazyForEach + cachedCount，行内只做必要计算；行含类型徽标与键名，
  支持树/平铺、搜索、扫描进度/空态/错误态。
- 值面板：元信息 + 类型页（文本/十六进制；bitmap/hll 等 raw 页）+ 编辑/保存/删除、
  复制；大值截断与只读态；浮层查看（ValueOverlay）。
- 值页缺失项（raw 类型、复制/编辑/删除图标组）属于必须补齐的结构，而不是“书面保留”。

## 4. 终端（ConsolePane.ets）

- 输出区：按 cmd/err/warn/note 着色与缩进；空态/等待态。
- 快捷提示行 + 建议 chip + 历史行。
- 输入条：左侧 **可点击库胶囊 `dbN>`**（12vp Mono accent，accent_soft 底，圆角 4，
  点击打开库下拉）+ 右侧输入框（36vp、Mono、`输入命令，↑↓ 历史，Tab 补全`）+ 提交。
- 库胶囊与顶栏库选择器共用条目与展开状态，但展开状态分开维护；切库走 SELECT 并同步
  提示符、键列表、概览高亮与选择器。

## 5. 订阅 / Stream（PubSubPane.ets、PubSubDetail.ets、XaddSheet.ets）

- 一级切换：频道 / Stream；频道下二级：订阅 / 消息 / 已发布；
- 订阅连接独立于主会话（SUBSCRIBE 独占），发布走主会话；
- Stream：选择 stream key、时间线 / 消费组、XADD 表单（XaddSheet）、条目展开。

## 6. 设置（SettingsPane.ets）

- 两列：栏目列 **88vp**（窄屏同值），左右内边距 6，条目高 34、间距 4，贴底排列，
  底留白 130；滑块胶囊随选中项滑动。
- 栏目列水印：兔子 28×CONTROL_H + 五个字母 R/E/D/D/Y，每个 **rotate 90°**、
  18vp Bold、0.42 透明度，整体在上半区水平垂直居中、不参与命中测试。
- 常规卡片：外观（主题/智感握姿）、显示偏好（等宽字号/时间/二进制/恢复）、
  阈值与刷新（探测/展示/硬上限 + 自动刷新）、安全（危险确认/只读/刷新间隔）。
- 子栏目：诊断（DiagPane）、日志（LogView）、反馈、关于（构建信息 + 链接）。

## 7. 当前 Cangjie 版已确认的偏差（必须修）

1. 顶栏没有「库 dbN ⌄」胶囊，也没有库下拉面板，无法切库。
2. 终端输入条没有 `dbN>` 胶囊前缀，无法从终端切库。
3. 连接页新建/编辑使用内联表单，且字段/控件与弹窗版不一致；无文件夹弹窗、拖拽、右键菜单。
4. 连接卡片缺少徽标/状态/编辑/失败详情+重试；空态入口与页头规格不符。
5. 概览页只做了标题与两个按钮，缺指标网格、Keyspace 表、趋势、复制持久化、集群节点。
6. 设置页栏目过宽（当前约 120vp），水印过小且字母未 rotate 90°。
7. 其它页面（键/值/终端/订阅/Stream/诊断/日志/反馈/关于）只做了“有功能”，
   未按源码逐项核对结构、空态、错误态与操作路径。

## 8. 迁移前置限制

- 原版 v1.0.2 已从 tag 恢复为独立 git worktree（`tmp/reddy-v102`）并构建安装，实机截图为
  `docs/reference/original-v102-live/**`（浅/深共 14 张），作为验收真源。
- 每页迁移必须以该页截图 + `arkts-source` 源码共同核对，功能需在真实 Redis 上实测。

## 9. 迁移进度（逐页）

1. 连接页：已完成「新建连接/编辑连接」弹窗与「新建/重命名文件夹」弹窗（对照 02、11 截图），
   列表卡片、拖拽、右键、左滑删除、失败重试仍待补。

## 10. 0.1–0.3 执行记录（2026-12-26）

### 10.1 参考工程与运行环境（0.1）

- 参考工程：`D:\workspace\harmonyws\reddy-v102`（v1.0.2 独立 worktree，HEAD `c8775ff`），
  已产出签名包 `entry/build/default/outputs/default/entry-default-signed.hap`。
- 设备：Mate 80 Pro Max 模拟器（x86_64，`127.0.0.1:5555`，1320×2848）。
- 安装：先 `hdc uninstall com.nyaquqi.reddy` 再安装参考包；启动 `EntryAbility` 成功。
- 后端：本机 Redis 7.0.11（`127.0.0.1:6379`，37 键），模拟器内直连
  `10.0.2.2:6379` 成功（无需 `rport`）。

### 10.2 全页浅/深截图（0.2）

`docs/reference/baseline/arkts-v102/` 现为 12 页 × 浅/深成对（同设备、同分辨率 PNG）：

| 页面 | 文件 |
| --- | --- |
| 连接（已连接列表） | `conn-light.png` / `conn-dark.png` |
| 服务器概览 | `overview-light.png` / `overview-dark.png` |
| 键（平铺列表） | `keys-light.png` / `keys-dark.png` |
| 值（hash 表格） | `value-light.png` / `value-dark.png` |
| 终端 | `console-light.png` / `console-dark.png` |
| 订阅/发布 | `pubsub-light.png` / `pubsub-dark.png` |
| Stream | `stream-light.png` / `stream-dark.png` |
| 设置·常规 | `settings-light.png` / `settings-dark.png` |
| 设置·诊断 | `diag-light.png` / `diag-dark.png` |
| 设置·日志 | `logs-light.png` / `logs-dark.png` |
| 设置·反馈 | `feedback-light.png` / `feedback-dark.png` |
| 设置·关于 | `about-light.png` / `about-dark.png` |

> 本轮补抓了此前缺失的 `conn`、`overview`、`console` 三对，并统一刷新了其余页面的成对截图。
> 连接空态、新建连接弹窗、文件夹弹窗、库下拉面板等局部画面另见 `original-v102-live/`
> 与 `original-v102-ops/`。

### 10.3 逐页功能操作记录（0.3）

操作截图存于 `docs/reference/original-v102-ops/`（参考版实机）：

| 操作 | 观察到的参考版行为 | 截图 |
| --- | --- | --- |
| 新建连接 | 点击「新建连接」弹出弹窗，默认 `10.0.2.2` / `6379` / 库 `0`；「保存并连接」后直接进入概览，连接卡片显示 `redis://10.0.2.2:6379/0` 与「已连接」 | 见 `original-v102-live/02-conn-dialog-light.png`、`01-conn-light.png` |
| 文件夹 | 「+ 文件夹」弹窗仅输入框 + 取消/创建；创建后行尾出现「⋯」操作条（新建子分组/重命名/删除文件夹）；重命名弹窗预填原名；删除立即生效 | `01-folder-dialog.png`、`02-folder-created.png`、`03-folder-menu.png` |
| 顶栏切库 | 库胶囊展开列出 `db0…db15`（16 个逻辑库，含空库），当前库高亮；点 `db1` 后顶栏变 `db1`，终端输出 `db0>SELECT 1` / `已切换到 db1`，提示符变 `db1>`，键列表只剩 db1 的 `dbswitch:probe` | `05-db-picker.png`、`06-db-switched.png` |
| 扫描/键列表 | 键页支持树/列表切换；列表模式每行显示完整键名 + 类型徽标；刷新重新 SCAN | `original-v102-live/08-keys-light-v2.png`、`baseline/arkts-v102/keys-light.png` |
| 读写值 | 值页头右侧三枚图标依次为复制值/编辑/删除；编辑弹层标题「编辑键值」+ `原文/JSON/YAML` 页签 + RichEditor；把 `ok` 改成 `ok2` 保存后正文变 `ok2`、体积 2 B→3 B，Redis 中 `GET dbswitch:probe` 返回 `ok2` | `08-value-edit.png`、`09-value-saved.png` |
| 终端命令 | 输入 `PING` 回车（`onSubmit`）后输出 `db1>PING` / `PONG`；空输入显示快捷 chip；`↑↓` 翻历史、输入时出补全 chips | `10-console-ping.png` |
| 订阅/发布 | 频道页精确订阅 `reddy-ref-test` → 提示「已订阅 reddy-ref-test」并出现订阅条目；底部发布条发送 `hello-reddy` → `已发布 (1)`，切「消息」页显示时间戳 + 频道 + 内容，带「跟随中/清空」与频道/内容过滤框 | `11-subscribed.png`、`12-published.png`、`13-pubsub-message.png` |
| Stream | 切回 db0 后自动选中 `mystream`（`3 条 · 0 组`），时间线展示 3 条条目（时间戳 + 字段值）；「追加」打开 XADD 弹层：key 预填、字段/值成对输入、`+ 添加字段`、取消/追加 | `14-stream.png`、`15-stream-db0.png`、`16-xadd-sheet.png` |
| 主题切换 | 顶栏右侧胶囊点击在浅色/深色间即时切换（glyph `○`/`●`），全部页面与外壳一起重绘，不丢当前页与连接状态 | `baseline/arkts-v102/*-light.png` / `*-dark.png` |

### 10.4 对迁移实现的约束（由 0.3 反推）

- 连接成功后直接进概览；连接卡片第二行是 `redis://host:port/DB`，不是单独的 `host:port / dbN`。
- 库下拉要列出全部逻辑库（含空库）并标记当前库；切库必须联动顶栏胶囊、终端 `dbN>` 提示符 + 输出记录、键列表与概览。
- 值页头操作图标顺序固定为 复制 / 编辑 / 删除；编辑弹层支持原文/JSON/YAML 三页签并原样还原写回。
- 终端输入框通过回车提交；XADD 弹层默认带入当前选中的 stream key。
- 文件夹删除无二次确认；文件夹操作条内联在行尾展开。
