# Tasks

## 0. 迁移前置

- [x] 0.1 用归档 ArkTS 源码在 `reference-app/` 恢复可构建参考工程（不接入 entry），构建并安装到模拟器；若不可行，记录原因并改用源码+既有截图验收
- [x] 0.2 抓齐参考版全页浅/深截图：连接、概览、键、值、终端、订阅、Stream、设置×5 子栏、关于
      - 12 页 × 浅/深成对入库 `docs/reference/baseline/arkts-v102/`（见 audit §10.2）
- [x] 0.3 逐页录制/记录功能操作：新建连接、文件夹、切库、扫描、读写值、终端命令、订阅、Stream、主题切换
      - 参考版实机操作与截图记录入库 `docs/reference/original-v102-ops/`（见 audit §10.3）
- [x] 0.4 把 0.1–0.3 的事实写入 `docs/reference/original-ui-audit.md`，作为唯一实现依据
      - 见 `original-ui-audit.md` §10（环境、截图清单、操作记录、实现约束）

## 1. 外壳与库切换

- [x] 1.1 顶栏：品牌 18vp、面包屑、库胶囊 `库 dbN ⌄`、只读胶囊、状态胶囊、主题胶囊按源码重排
      - 书面保留：参考版把连接地址/库选择放在标题栏中部，仓颉版沿用品牌标题 + 右侧状态胶囊，在 01-conn 验收时作为整体外壳设计保留（见走查日志 §14 / §34）；只读态由状态胶囊显示
- [x] 1.2 库下拉面板：条目=别名+键数，集群仅 db0，当前库高亮，锚点定位与互斥浮层
- [x] 1.3 切库链路：SELECT → 更新顶栏/终端提示符/键列表/概览高亮；失败保持原库并显示错误
      - 已落地：终端 `dbN>` 胶囊走统一 `doSelectDb`，成功后刷新 `loadServerInfo`/`scanFirst`，失败回滚原库并重连；点连接卡片复用当前会话不再重置 db（见 §21 / §34）；顶栏库胶囊位置按 1.1 书面保留
- [x] 1.4 底部 dock：四入口、图标线稿、选中态与按压缩放对齐参考
      - 75% 宽悬浮胶囊、Canvas 线稿图标、按下 scale 0.94，4.1 叠图只剩毛玻璃模糊书面保留（见 §5/§6/§16）
- [x] 1.5 外壳验收：浅/深截图 + 操作录像（打开/关闭库面板、切 db0→db1→db0）
      - 深浅截图与逐步操作图存 `docs/reference/ops-shell-1.5/`（见 §34）；模拟器无 screenrecord 能力，以操作截图序列替代录像

## 2. 连接页

- [x] 2.1 页头：`连接` + 数量 + `+ 连接` / `+ 文件夹` 两个独立文字入口（11vp accent）
- [x] 2.2 空态：`⇄` + 还没有任何连接 + 说明 + 新建连接，居中版式
- [x] 2.3 文件夹行：展开箭头 + 文件夹图标 + 名称 + 计数 + 操作条（子分组/重命名/删除）
- [x] 2.4 连接卡片：名称/徽标/状态/编辑、描述行、失败详情+重试、层级缩进与引导线
- [x] 2.5 新建/编辑连接弹窗：拓扑 chips、TLS 开关 + CA PEM、主机/端口/密码/库/名称、取消/保存并连接
- [x] 2.6 文件夹弹窗：新建顶层/子分组/重命名三态与校验提示
- [x] 2.7 交互：左滑删除、右键菜单、拖拽排序/移入/放到顶层、悬停摘要卡
      - 已落地：文件夹「⋯」内联操作条（新建子分组 / 重命名 / 删除文件夹，对应 reference `folderMenu`）；
        连接行内保留「编辑」，删除走编辑弹窗内的删除入口
      - 书面保留（真机验证）：`ListItem.swipeAction`、`bindContextMenu`、`draggable`、`bindPopup`
        的自定义 builder 在 `ListItem.doDeepRender` 会以失效 CustomView 重放，抛 `NoneValueException`；
        连接列表因此改为 `Scroll + Column(space:4)`（视觉等价），左滑/右键/拖拽/悬停卡片缺席
- [x] 2.8 连接页验收：浅/深截图 + 剧本（新建→保存并连接→编辑→建文件夹→拖入→重命名→删除）
      - 浅/深截图与弹窗、文件夹增改删操作图存 `docs/reference/ops-conn-2.8/`；拖入以文件夹内联入口等价替代（见 §35）

## 3. 服务器概览

- [x] 3.1 页头：`Redis version · role` + 刷新/采集中
- [x] 3.2 当前库键数横幅（大数字 + dbN / N 库）
- [x] 3.3 身份 2×2 指标卡与内存/命中率 2×2 指标卡（含来源/说明）
- [x] 3.4 趋势图（CPU/内存/连接等，按 ServerTrend 数据）
      - 说明：内存面积 + OPS 柱的双序列图，数据来自 `ServerTrend` 的 memory/ops 归一值；CPU/连接序列未采样
- [x] 3.5 Keyspace 表（库/键数/过期/平均 TTL、当前库高亮、空库行）
      - 书面保留：Redis 8 的 `dbN_distrib_*` 分布子行未展开，仅列真实库行
- [x] 3.6 复制与持久化行、集群节点列表
- [x] 3.7 状态覆盖：未连接空态、采集中、CONFIG 不可用降级
      - 降级：未取 CONFIG，逻辑库总数固定 -1，横幅退回「N 个非空库」；INFO 失败显示红色状态行
- [x] 3.8 概览验收：浅/深截图 + 真实 Redis 数据核对
      - 浅/深图见 `docs/reference/ops-shell-1.5/09-db0-overview-light.png`、`12-overview-dark.png`；数值核对见 §36

## 4. 键浏览

- [x] 4.1 工具条/页签：树/平铺、扫描、搜索、刷新，位置与参考一致
      - 刷新按 `loading` 显示「扫描中…」并禁用；过滤框有关键字时出现「清除」
- [x] 4.2 列表行：类型徽标、键名、选中态、层级/树形
- [x] 4.3 状态：扫描进度、0 键空态、网络错误与重试、只读
      - SCAN 错误已从 `RedisConn.lastScanError` → `KeyPage.error` → 面板错误态贯通
- [x] 4.4 验收：10 万键分页/滚动 + 浅深截图
      - db2 灌 10 万键实机验证首屏 201 键、继续加载 201→401、连续滚动正常；截图 `docs/reference/ops-keys-4.4/`（见 §37）

## 5. 值页

- [x] 5.1 元信息区：类型、长度、TTL、编码等字段与操作按钮
      - 元信息行「类型 · TTL · 编码」，操作按钮：编辑/保存、删除；复制因仓颉 SDK 未提供 pasteboard 绑定暂缺
- [x] 5.2 类型页：文本/十六进制 + 参考版 raw 类型页（bitmap/hll 等）
      - 书面保留：仅引擎 format pipeline 提供的 text/hex/base64/json/gzip 等；bitmap/hll 专属 raw 页未实现
- [x] 5.3 编辑/保存/删除/复制与只读禁用态，错误提示
      - 删除走 `DEL` 后关闭值页并重扫；只读时隐藏删除、保存按钮禁用；错误写入 `previewNote`
      - 书面保留：复制依赖 pasteboard，仓颉侧无绑定
- [x] 5.4 大值截断/加载更多与浮层查看
      - 已落地：截断体 + 「加载全部」；成员级查看/编辑浮层按参考版重做：
        查看 = 编码/类型徽章 + 文本/ASCII/二进制/JSON/Unicode/YAML/HEX 视图页签 + 行号/折叠/语义分色；
        编辑 = 标题带成员名 + 键路径 + 原文/JSON/YAML 页签 + RichEditor 多行编辑区（逐段语法着色）+ 保存按基线还原；
        表格单元格按 `cellSummary` 显示「{ N 个字段 } / [ N 项 ]」，值页摘要改为「体积 N 项 · 编码 …」
        - 单值键正文只读展示，标题栏提供独立铅笔入口打开「编辑键值」浮层
        - 值页页签固定含 文本/JSON/YAML/HEX（HEX 英文），Probe 增加 YAML 识别
        - JSON/YAML 探测命中仍默认「文本」原文；切换视图后按对应格式排版，正文富文本带行号/折叠/语义分色
- [x] 5.6 自动刷新接回值页
      - `refresh.interval` 设置驱动 1s 倒计时：手动刷新、暂停态、预设档 0/1/3/5/10 与自定义 1–3600s；
        编辑/查看浮层打开时暂停，关闭后恢复
- [x] 5.5 验收：string/hash/list/set/zset/stream 各一例 + 浅深截图
      - 六类型浅/深成对截图存 `docs/reference/ops-value-5.5/`；顺带修复 HLL 二进制 string 打开值页抛 Invalid utf8 崩溃（见 §38）
- [x] 5.7 值页工具条：字段搜索（MATCH）、排序、list 分页、复制入口
      - 已落地：hash/list 工具栏「搜索（*? 通配，服务端 MATCH）+ 排序（字段/值、索引/值）+ ↑↓」，
        排序只作用于当前页展示顺序，行编辑/删除仍按原始下标定位；
        list 底部「‹ 第 N 页 ›」按 `VALUE_PAGE_LIMIT` 偏移翻页（`LRANGE`）
      - 复制：仓颉 SDK 26.0 无 `ohos.pasteboard` 绑定，新增 `ffi/copy_text.cj` 直连 native
        `libpasteboard` + `libudmf`（UDMF 纯文本记录）；值页头「复制」复制单值正文，
        查看浮层头「复制」复制当前单元格原文，结果用 toast 反馈
      - YAML 识别、JSON/YAML 固定视图、HEX 命名已接回
- [x] 5.8 JSON5 与注释保真
      - 新增 `engine/src/format/json5.cj`：`json5ToStrict`/`parseJson5`/`json5HasComments`/`yamlHasComments`/
        `json5RichLines`/`collectKeyComments`/`injectKeyComments`/`json5TextToYamlPreserving`/`yamlTextToJsonPreserving`
      - Probe：`{`/`[` 开头严格 JSON 失败时回退 JSON5 判定（97%，含注释时标注「JSON5（含注释）」）
      - 视图：JSON/YAML 视图带注释时改走原文高亮/注释搬运，注释不再因切视图消失；纯 JSON 仍走折叠树
      - 编辑：`detectBaseFormat` 认 JSON5；`formatForEdit` 切 JSON/YAML 保注释；保存按基线做保留注释互转，转不动则原样保存
      - 实机验证：`demo:json5:test`/`demo:yaml:test`（JSON5→JSON/YAML 注释保留、YAML→JSON 注释保留、编辑保存后注释保留）
      - 修复：JSON5 数字归一化（`.015`→`0.015`、`+1024`→`1024`、`5.`→`5.0`）；此前 `.015` 原样输出导致严格 JSON 解析失败、JSON 视图回退纯文本无高亮
      - 修复：单元格 JSON 视图补 JSON5 分支（`cell_format`），带注释走 `json5RichLines` 原文高亮
      - 待办（TODO）
        - [ ] 标量列表项「整行注释」（锚点用元素值，行尾注释已支持；整行前置注释在值重复时可能错位）
        - [ ] 多行块注释 `/* ... */` 跨行搬运：目前按行首 `/*` 起 accumulate，跨行场景未逐行精确还原
        - [ ] 带注释的 JSON5 不做缩进重排（保持原文），如需格式化需实现注释感知的 token pretty-printer
        - [ ] 注释锚点是「键名」启发式：同名键在嵌套/数组重复时按出现顺序对齐，极端结构可能错位
        - [ ] 测试用的 `demo:json5:test` / `demo:yaml:test` / `demo:json5:compact` 为演示临时键，需清理或纳入 seed

## 6. 终端

- [x] 6.1 输入条：`dbN>` 可点胶囊 + Mono 输入框 + 提交，位置与配色对齐
- [x] 6.2 输出区：cmd/err/warn/note 着色与缩进、空态
- [x] 6.3 建议 chips、历史行、↑↓/Tab 行为
      - ↑↓ 走 `onKeyEvent`（KeyType.Down + keyCode 4096/2048）在历史里前后翻；Tab 沿用「输入即出补全 chips」，
        未单捕 Tab 键（参考版同样只提供 chips 点击）
      - 按参考版修正：删除独立「历史」行（历史只走 ↑↓）；快捷指令与补全候选互斥单行显示
        （空输入=快捷 Top5，输入中=补全）；新增「复制全部」；输出改 Scroll+Scroller 贴底、
        HarmonyOS Sans Mono 等宽；命令回显统一 `dbN> ` 前缀
      - 键盘态：输入条改为悬浮层（Stack 覆盖在输出区上），按键盘高度上浮；dock 自动收起；
        顶栏在输入时让位，输出区保持满高、最后一行始终在输入条之上。
        说明：系统对全屏窗口走 OFFSET 避让，仓颉 SDK 未暴露 `setKeyboardAvoidMode`，
        无法让顶栏在键盘态保留；故采用「收起顶栏 + 悬浮输入」的等价方案
- [x] 6.4 终端内切库与顶栏联动
      - `dbN>` 胶囊打开切库浮层，确认后走统一 `doSelectDb`，顶栏状态/键列表随之更新
- [x] 6.5 验收：PING/INFO/SCAN/SELECT 实测 + 浅深截图
      - PING/INFO/SCAN/SELECT 实测通过并同步提示符与键列表；浅深截图 `docs/reference/ops-console-6.5/`；修复见 §39

## 7. 订阅 / Stream

- [x] 7.1 频道 / Stream 一级切换与二级页签位置、计数
- [x] 7.2 频道：精确/模式订阅、已订阅列表、消息流、已发布、发布条
- [x] 7.3 Stream：key 选择、时间线/消费组、条目展开、XADD 表单
      - 消费组/ACK 见 §12；XADD 多字段表单见 README 功能特性
- [x] 7.4 状态：未连接订阅、空消息、错误
- [x] 7.5 验收：真实 PUBLISH/SUBSCRIBE、XADD/XRANGE + 浅深截图
      - 实机验证订阅/发布/消息流、Stream 时间线/XADD；浅深截图 `docs/reference/ops-pubsub-7.5/`；修复发布条被 dock 遮挡（见 §40）

## 8. 设置

- [x] 8.1 栏目列 88vp、条目 34/间距 4、贴底布局、滑块胶囊
- [x] 8.2 水印：兔子 28 + 五个字母 rotate 90°、18vp Bold、0.42 透明度
- [x] 8.3 常规：外观/显示偏好/阈值与刷新/安全 四卡与控件
- [x] 8.4 诊断 / 日志 / 反馈 / 关于 四栏逐项对齐
      - 诊断连接自检表单见 §13；四栏叠图见 §11/§14；书面保留：自检命令/订阅测试/压测合并为单个「自检」按钮
- [x] 8.5 验收：浅深截图 + 每栏操作记录
      - 五栏浅深成对截图 `docs/reference/ops-settings-8.5/`；栏目列修正为 88vp/34vp/间距4/底留130/水印 rotate90°，修复四栏卡片右侧溢出（见 §41）

## 9. 全页复核

- [ ] 9.1 全部页面浅/深成对截图归档，逐页叠图 high/medium 清零
      - 已归档 `docs/reference/final-parity-9.1/` 12 页 × 浅/深 24 张并完成叠图；
        剩余 high/medium 见 `docs/ui-verification-log.md` §47（全局顶栏、设置子页、Stream、值页、连接页）
      - 设置·日志 / 反馈 / 关于二级页已按参考版式重做（见 §48）；遗留待办：
        - [ ] 日志页浅/深截图复核，确认修复 ListItem 深渲染崩溃后的列表滚动与卡片样式
        - [ ] 日志「持久化日志」接入真实文件落盘与大小统计（当前仅 UI 开关 + 0.0 KB 占位）
        - [ ] 反馈页「最近问题」标题右侧补灰色「缓存」文本（low）
        - [ ] 设置·诊断仍缺独立页头外的多入口（订阅测试/数据层/格式化/10 万行压测）、状态说明与密码明文眼睛
        - [ ] 其余 §47 结构性差异：Stream 行/时间线/悬浮标签、值页工具条与「共 N 项」、连接页「未分组」分组行、设置时间按钮截断、pubsub dock 选中色、keys dock 图标、overview 标题
- [x] 9.2 完整功能剧本复跑：新建连接→切库→扫描→读写→终端→订阅→Stream→设置→关于
      - 2026-12-26 实机全链路复跑：新建连接/文件夹（§35）→切库与概览（§34/§36）→扫描与10万键分页（§37）→六类型值读写（§38）→终端 PING/INFO/SCAN/SELECT（§39）→订阅/发布与 Stream XADD（§40）→设置五栏与自检（§41）
- [ ] 9.3 记录最终差异清单；无“书面保留”项，除工具误判
      - 差异清单已写入 `docs/ui-verification-log.md` §47；仍有全局顶栏与设置子页等结构性差异待清零
