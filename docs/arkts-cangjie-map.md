# ArkTS → 仓颉结构映射表

> 对应变更：`openspec/changes/cangjie-parity-entry-consolidation` 任务 1.3。
> ArkTS 源码已归档到 `docs/reference/arkts-source/`（不参与构建），下表行号均指该目录下的文件；
> 仓颉实现位于 `entry/src/main/cangjie/` 与 `entry/logic/src/`。

## 1. 导航模型

- 主导航固定四项：**连接 / 终端 / 订阅 / 设置**（`ets/pages/Index.ets` 的 `railItems()`，约 3204–3216 行）。
- **键浏览**与**服务器概览**是「连接」工作区的子页，不占一级入口。
- **诊断 / 日志 / 反馈 / 关于**收编进「设置」子栏目。
- 图标沿用单色字形 `⇄ ›_ ◎ ⚙`；设置齿轮需用 SymbolGlyph 渲染（Unicode ⚙ 会被系统 emoji 字体接管）。

仓颉侧对应：`entry/src/main/cangjie/entry_view.cj`（`NAV_CONN/NAV_KEYS/NAV_CONSOLE/NAV_PUBSUB/NAV_SETTINGS`），
底部 dock 四项与 `ui/nav_rail.cj` 四项一致；`NAV_KEYS` 由连接页 `onOpenKeys` 进入。

## 2. 页面与视图

| ArkTS 结构 | 仓颉结构 | 状态 |
| --- | --- | --- |
| `pages/Index.ets` 外壳、导航编排、状态机 | `entry_view.cj`（`EntryView`） | 已承接；存量逻辑仍集中在此文件，后续可继续拆分 |
| `view/ShellParts.ets` TopBar / AppTabBar / AppRail | `entry_view.cj` 的 `topBar()` / `dockBar()` + `ui/nav_rail.cj` / `ui/nav_item.cj` | 已对齐四项导航；dock 与 rail 两档 |
| `view/ConnPane.ets` 连接列表/表单/分组/导入导出 | `ui/conn_pane.cj` + `ui/conn_sidebar.cj` + `entry_view.cj` 连接逻辑 | 已承接 |
| `view/KeyPane.ets` 键列表/树/过滤/预览入口 | `ui/key_pane.cj` + `key_browser.cj` | 已承接（列表/树、过滤、分页、列表类型着色） |
| `view/ValuePane.ets` 值视图与编辑 | `key_pane.cj` 内嵌 `ValueViewer`（`value_viewer.cj`） | 已承接主体；值面板并入键页 |
| `view/ValueOverlay.ets` / `ValueOverlayModel.ets` 结构化单元格浮层 | `value_viewer.cj` + `engine/src/value_actions.cj` | 部分：行内预览/整值写回；单元格级编辑未做 |
| `view/ServerPane.ets` 概览/趋势/集群节点 | 连接页内嵌 `serverLines`/`serverTrend`（`entry_view.cj`） | 已承接概览与趋势，服务器为连接页子区 |
| `view/ConsolePane.ets` 终端输出/输入/历史/补全 | `ui/console_pane.cj` + `cmd.cj` + `engine/src/console_*` | 已承接 |
| `view/PubSubPane.ets` 订阅/发布 | `ui/pubsub_pane.cj` + `pubsub_ctl.cj` | 已承接 |
| `view/PubSubDetail.ets` 消息详情浮层 | `ui/pubsub_pane.cj` 内详情区 | 已承接（按当前实现） |
| `view/XaddSheet.ets` XADD 表单 | `ui/pubsub_pane.cj` Stream 分区 | 已承接 |
| `view/SettingsPane.ets` 设置分区 + 卡片 | `ui/settings_pane.cj` + `entry_view.cj` 设置逻辑 | 已承接：左侧竖排五分区栏（常规/诊断/日志/反馈/关于）+ 右侧内容 |
| `view/DiagPane.ets` 自检与压测 | 设置页「诊断」分区（`runSelfCheck` / `self_check_ctl.cj`） | 已并入设置页 |
| `view/LogView.ets` 日志列表/清空 | `ui/settings_pane.cj` 日志区 + `engine/src/log_model.cj` | 已承接 |
| `view/ActionToast.ets` / `ErrorBanner.ets` / `EmptyState.ets` | `entry_view.cj` 的状态栏与提示区 | 已承接（以状态文本呈现） |
| `view/DockParticles.ets` / `BroadcastIcon.ets` 视觉件 | `ui/theme.cj` 品牌图形；dock 为纯色字形 | 视觉件未复刻，按「反 AI 味」取舍保留字形方案 |
| `view/GlassTokens.ets` / `UiMetrics.ets` | `ui/theme.cj`（`UI_TOKENS`）+ `entry/logic/src/uicore/theme_tokens.cj` | 已承接 token 与尺寸 |
| `view/OverlayFrame.ets` / `FloatingInput.ets` | 由各面板内联实现 | 部分 |

## 3. 二级页面与栏目

| 能力 | ArkTS 入口 | 仓颉入口 |
| --- | --- | --- |
| 键浏览 | 连接页进入 `KeyPane` | `NAV_KEYS` → `KeyPane`，宽屏三栏带 `ConnSidebar` |
| 服务器概览 | 连接页内概览卡片 | 连接页 `serverLines` + 趋势采样 |
| 值查看/编辑 | 键列表选中 → `ValuePane` | 键列表选中 → `ValueViewer` |
| 诊断 | 设置 › 诊断 | 设置页「诊断」段（`runSelfCheck`） |
| 日志 | 设置 › 日志 | 设置页「日志」段 |
| 反馈 | 设置 › 反馈（GitHub Issues） | 设置页「反馈与关于」段（`feedback_ctl.cj`） |
| 关于 | 设置 › 关于 | 设置页「关于」分区；四项构建信息读 `loadBuildInfo()` |

**关于页四项构建信息**：版本 / 构建时间 / 构建标识 / 目标 API，ArkTS 读 `BuildProfile`（`SettingsPane.ets:1257-1260`）；
仓颉侧由 `entry/src/main/cangjie/build_info.cj` 的 `loadBuildInfo()`（读 `rawfile/build_info.json`，
由 `entry/hvigorfile.ts` 构建期注入）提供，缺字段回落「未注入」，已接入设置页「关于」分区。

## 4. 逻辑层映射

| ArkTS | 仓颉 |
| --- | --- |
| `service/session/*`（Router/Handshake/Session/DbSwitch/CommandGuard…） | `entry/src/main/cangjie/host/*` + `engine/src/` |
| `service/settings/*` | `engine/src/settings_model.cj` + `entry/logic/src/host_core/` |
| `service/feedback/IssueService.ets` | `feedback_ctl.cj` + `engine/src/issue_model.cj` |
| `shell/ConnEntry.ets`、`ConnGroup.ets` | `entry/logic/src/uicore/conn_rows.cj` + `conn_profile.cj` |
| `shell/KeyListModel.ets`、`KeyTreeEngine.ets` | `engine/src/key_list.cj`、`key_tree.cj` |
| `shell/ConsoleEngine.ets`、`ConsoleShortcuts.ets` | `engine/src/console_model.cj` + `cmd.cj` |
| `shell/PubSubModel.ets`、`StreamModel.ets` | `engine/src/pubsub_model.cj`、`stream_model.cj` |
| `storage/ConnectionProfile.ets`、`ProfileStore.ets` | `profile_store.cj` + `conn_profile.cj` |
| `storage/CredentialStore.ets` | `cred_store.cj`（HUKS AES-GCM） |
| `storage/LogStore.ets`、`ViewPreferenceStore.ets` | `engine/src/log_model.cj`、`display_preferences.cj` |
| `format/*`（探测、解码、格式化） | `engine/src/format/*` |
| `theme/ThemeStore.ets`、`ThemeMode.ets` | `ui/theme.cj` + `entry/logic/src/uicore/theme_tokens.cj` |
| `theme/FontScale.ets` | `ui/theme.cj` 的 `fsz()` |
| `shell/Breakpoints.ets`、`ShellNav.ets` | `entry_view.cj` 的 `phoneDock/wideFlag/threeCol` 判定 |
| `common/logger/*`、`Redact.ets` | `engine/src/log_model.cj` |
| `cj/*` 互操作桥 | 已随迁移删除；仓颉直接持有会话 |

## 5. 当前差异与收口项

1. 设置页分区与关于页已按 ArkTS 源码落地（源码为 5 个分区：常规/诊断/日志/反馈/关于），叠图验收仍待任务 4.4。
2. 键列表已按类型着色；复制键名/目录前缀、单元格编辑等细项按任务 4.5 / 5.1 继续对齐。
3. 视觉件（DockParticles / BroadcastIcon / 玻璃动效）以单色字形与纯色 dock 替代，需在任务 5.5 走查记录中书面保留。

## 6. 连接页与 ArkTS 源码的能力差异（2026-12-23 核对）

对照 `docs/reference/arkts-source/ets/view/ConnPane.ets` 与 `entry/src/main/cangjie/ui/conn_pane.cj`：

**仓颉侧缺失**

- 拖拽排序：ArkTS 用 `onDrag` + 拖拽落点（含「拖到此处放到顶层」），仓颉只有 ↑/↓ 按钮。
- 长按/右键菜单：ArkTS 有「复制地址」「复制文件夹名」「重命名」「编辑连接」「连接信息」「删除连接/文件夹」
  「新建子分组」等 `MenuItem`；仓颉为行内「分组/改名/删除」按钮，没有复制与连接信息菜单。
- 嵌套文件夹：ArkTS 支持在子分组里新建子分组（`folderParent`），仓颉只有顶层文件夹。
- 编辑已有连接：ArkTS 表单复用「新建/编辑连接」两种意图；仓颉当前只有新建表单态。
- TLS 文案与提示：ArkTS 有「TLS 加密连接」「启用后走 rediss://…」「支持多行 PEM…」；仓颉只有字段，无这些说明。
- 待补全标记：导入缺少密码的连接在 ArkTS 行内显示「待补全」，仓颉没有。
- 错误重试条：ArkTS 用 `ErrorBanner` +「重试」，仓颉是顶栏状态文本 +「重连」。

**仓颉侧多出**

- 行内 ↑/↓ 排序与「分组」循环按钮（ArkTS 用拖拽 + 菜单）。
- 服务器概览直接铺在连接页：ArkTS 的服务器是连接工作区子页（默认落在服务器，键列表主动进入），
  仓颉把概览卡片、趋势和「浏览键」入口内嵌在连接页。
- 「最近连接」区块（ArkTS 连接列表本身承担该职责）。
- 顶栏没有 ArkTS 的库（DB）胶囊选择器；仓颉改为连接页内「DB 输入 + 应用 DB」。

**文案差异**

- ArkTS：单机 / Sentinel / Cluster；仓颉：单机 / 哨兵 / 集群。
- ArkTS 订阅页页签为「频道 / Stream」；仓颉为「订阅 / Stream」。