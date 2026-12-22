## Why

`cjapp`（原生仓颉 UI）功能已能连真 Redis 跑通，但界面与 ArkTS 版差距明显：顶栏品牌图形、状态胶囊、主题按钮、底部导航的项数与图标全不一致，设置页从「左侧分区栏 + 卡片分组」退化成了单列滚动，滚动/切换等动效也基本缺失。当前状态连半成品都算不上，直接发布会影响产品观感与可用性，因此需要在功能迁移之外单独立一条「视觉与交互一致性」的目标，以 ArkTS 版为唯一参照逐屏对齐。

## What Changes

- 建立可复现的**视觉基线**：同一台模拟器先后运行 ArkTS 参考版与 `cjapp`，同分辨率抓取 4 个一级页 × 深浅两套截图（已入库于 `cjapp/docs/reference/`），后续每屏对齐都以「叠图无阻塞差异」为验收。
- 重建**外壳与导航**：顶栏（品牌图形、标题字号、状态胶囊、主题/菜单按钮）与底部导航（ArkTS 为 4 项线性图标：连接/终端/订阅/设置）按参考版对齐；「键」不再作为一级入口，改为连接后进入键浏览的二级页面。
- 重建**页面骨架**：连接页（空态插画 + 主按钮 + 列表卡片）、终端、订阅、设置（左侧竖排分区栏「外观/常规/诊断/日志/反馈/关于」+ 卡片分组 + 竖排 REDDY 水印）按参考版布局重排。
- 补齐**动效与手感**：页面切换过渡、底部导航切换高亮、列表滚动惯性/回弹、卡片按压反馈、下拉刷新、主题切换过渡等，达到「体验有七七八八」的程度。
- 统一**组件级细节**：圆角、间距、字号/行高、描边、阴影、按钮尺寸与选中态，全部走 token 与共享组件，不再逐处硬编码。
- **BREAKING**（对内部结构而言）：`cjapp` 现有 `ui/*_pane.cj` 的布局与导航结构将被重写，`entry_view.cj` 的顶栏/底部导航 builder 与 `theme_tokens.cj` 的 token 集会被替换/扩充。

## Capabilities

### New Capabilities
- `cangjie-ui-visual`: 定义 `cjapp` 与 ArkTS 参考版在视觉与交互上的外部行为契约——外壳与导航结构、各一级页布局、设计 token、动效与滚动体验，以及「叠图对照无阻塞差异」的验收方式。

### Modified Capabilities

## Impact

- 代码：`cjapp/entry/src/main/cangjie/entry_view.cj`（外壳、导航）、`ui/*.cj`（各面板布局）、`ui/theme.cj` + `cjapp/core/src/theme_tokens.cj`（token 扩充：圆角/间距/字号/阴影/动效时长）、新增共享组件（顶栏、底部导航、卡片、分区栏、按钮）。
- 参照物：ArkTS `entry/src/main/ets/view/**`、`pages/Index.ets`、`resources/{base,dark}/element/color.json`；参考截图 `cjapp/docs/reference/arkts/*`。
- 构建：ArkTS 参考版需 `abiFilters` 含 `x86_64` 才能在模拟器运行（已在 `entry/build-profile.json5` 打开并注释说明）。
- 不影响：引擎、宿主层与 Redis 协议行为；不改变已验收的功能语义（数据、命令、持久化格式），只重排表现层。
- 前置：`cangjie-ui-migration` 的功能实现继续保留，本提案只重做表现层；两者并行期以本提案的基线截图作为视觉验收口径。
