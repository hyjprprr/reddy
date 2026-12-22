## Context

现状见 `proposal.md - Why`。几处影响方案的事实（均已实测）：

- 参考版 ArkTS `entry` 的 Cangjie 库默认只打 `arm64-v8a`，x86_64 模拟器启动即加载失败；把 `entry/build-profile.json5` 的 `abiFilters` 加上 `x86_64` 后可在模拟器运行，从而在同一台设备上抓两版截图。
- `cjapp` 现有结构：`entry_view.cj` 里是「顶栏 + 导航轨/底部胶囊 + 单手写 ForEach 主题重建」，各面板 `ui/*_pane.cj` 各自排版；颜色 token 在 `reddy_ui_core/theme_tokens.cj`（12 个颜色槽），没有圆角/间距/字号/动效 token。
- 仓颉 ArkUI 侧两个已知限制：窗口回调/`aboutToAppear` 里写 `@State` 不会驱动 `ForEach` 条目重建（见 `cjapp/docs/ui-parity.md`）；`window.setWindowSystemBarProperties` 在模拟器上 SIGSEGV，系统栏透明不可用。
- 参考截图已入库 `cjapp/docs/reference/{arkts,cjapp}/`，8 张成对，1320×2848。

## Goals / Non-Goals

**Goals:**

- 让 `cjapp` 的四个一级页在结构、间距、字号、配色、导航与动效上与参考版达到「叠图无阻塞差异」。
- 把视觉参数收敛到一套 token + 一组共享组件，后续改样式只改一处。
- 动效落到仓颉 ArkUI 可用能力（`animateTo`/`transition`/`curves`/`Scroll` 惯性），不追求逐帧复刻。

**Non-Goals:**

- 不改引擎、宿主层、Redis 协议与持久化格式；不新增功能。
- 不重做 ArkTS 版，也不把 ArkTS 版下线（退役另立变更）。
- 不引入第三方 UI 组件库或新的仓颉依赖。
- 不复刻系统栏透明（仓颉 SDK 无可用通道），系统栏区域继续跟随系统深浅色。

## Decisions

### D1：以「叠图对照 + 差异清单」驱动，而不是照着 ArkTS 源码抄

先用 `compare_images` 对 8 组成对截图逐页出差异清单（区域 + 问题 + 严重度），按 high → medium → low 排序修复，每修完一页重新抓图叠验。备选「直接读 ArkTS 组件源码翻译成仓颉」否决：ArkTS 侧有大量布局细节（`Blank`/`layoutWeight`/`constraintSize` 组合）翻过来不一定等价，且容易抄错节奏；截图比对才是外部可见口径。

### D2：token 表扩到「颜色 + 尺寸 + 动效」三组

`reddy_ui_core/theme_tokens.cj` 现有 12 个颜色槽保留，新增 `Metrics`（圆角档位、间距档位、顶栏/导航高度、卡片内边距、字号档、行高）与 `Motion`（时长、曲线枚举），深浅两套只影响颜色，尺寸与参考版共用一套。备选「每页内联常量」否决：当前正是这么写坏的，改一处要翻十几个文件。

### D3：外壳重做成「顶栏组件 + 底部导航组件 + 内容槽」

`entry_view.cj` 只保留：主题/字号状态、导航状态、任务泵，以及 `<TopBar>` + `<内容页>` + `<BottomNav>` 三段式。顶栏与底部导航各抽成独立组件（`ui/top_bar.cj`、`ui/bottom_nav.cj`），图标用 ArkUI `SymbolGlyph` 或系统图标，避免用字符拼图标（当前 `⇄`/`⛃` 这类字符图标是「丑」的主要来源之一）。

### D4：一级入口按参考版收敛为四项，「键」改为二级页

底部导航只留连接/终端/订阅/设置；键浏览作为「连接成功后」的二级页面，用 `Navigation` + `NavDestination` 承载（符合 ArkTS 版「从连接进入键列表」的实际路径）。备选「保留五项」否决：与参考版外部可见结构冲突，且窄屏挤成五个图标本身就难看。

### D5：动效用 ArkUI 原生能力，先保证「顺滑」再谈「还原」

页面切换用 `Navigation` 默认转场或 `animateTo` + `opacity/translate`；导航高亮用 `animateTo` 200–250ms；列表用 `List` 默认惯性 + `edgeEffect`；卡片/按钮按压用 `.stateStyles` 或 `onTouch` 改背景色；主题切换用 `animateTo` 夹一次 token 重算。备选「自研动画框架」否决：收益极低，仓颉侧也没必要。

### D6：主题重建方式调整

当前靠 `themeVersion` 作为 ForEach key 整棵树重建（会丢滚动位置、闪一下）。改为：token 变化后按「组件级 @State 颜色快照」刷新，或在 `animateTo` 内一次更新；若仓颉侧全局 token 仍不响应，则保留 key 重建但把滚动锚点与输入态一并持久化，避免重建后跳回顶部。

## Risks / Trade-offs

- [仓颉 ArkUI 动效/手势能力缺口] → 每个动效点先用最小 demo 验能力（`animateTo`、`transition`、`Scroll` 惯性、`stateStyles`），缺的降级为「无动效但不错位」，并在任务里记录。
- [整树重建导致滚动位置丢失] → D6 的锚点方案；若仍不可行，接受重建但把重建限制在「颜色类变更」且不与滚动同时发生。
- [参考版截图随 ArkTS 侧改动漂移] → 基线截图入库并与 commit 绑定；ArkTS 侧功能冻结，只修 bug。
- [模拟器不稳定（自动锁屏、render_service 偶发冻屏）] → 抓图脚本先 `power-shell wakeup` 再截图，失败重试一次；关键页面同时保留两份截图。
- [视觉细节主观] → 一律以 `compare_images` 输出的差异清单为验收依据，不接受口头「看着差不多」。

## Migration Plan

1. 抓齐基线（已有 8 对，补「连接成功态」「键浏览页」两组）。
2. 按页推进：外壳（顶栏/底部导航）→ 连接页 → 终端 → 订阅 → 设置 → 键浏览二级页。
3. 每页完成即抓图叠验，差异清零后进下一页；`tasks.md` 里一页一组任务。
4. 全部完成后跑一次深浅两套 × 四个一级页的全量对照，作为本提案的收尾验收。
5. 回滚：表现层改动集中在 `entry_view.cj` 与 `ui/`，按页回滚；引擎与宿主层不受影响。

## Open Questions

- 顶栏品牌图形用 `SymbolGlyph` 还是内置 SVG 资源：取决于仓颉侧 `Image($r('app.media.reddy_mark'))` 与 `SymbolGlyph` 的渲染效果，实施时对比两张截图再定。
- 列表惯性/回弹在仓颉 `List` 上是否可调（`edgeEffect`/`friction`）：实施时用最小 demo 验证，不可调则接受系统默认。
