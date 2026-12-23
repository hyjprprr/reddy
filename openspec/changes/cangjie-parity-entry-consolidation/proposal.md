## Why

仓颉原生 UI（`cjapp`）已经能连通 Redis 跑通主流程，但页面结构、交互反馈与动效仍与 ArkTS 时期的应用存在肉眼可见差距；同时仓库里并存 `entry`（ArkTS 页面 + 仓颉核心桥）、`cjapp`、`hostkit`、`engine` 多个模块，日常改动要跨仓颉工程与 ArkTS 工程两套构建，维护成本与回归风险都很高。发布前需要一次「以 ArkTS 版为唯一真源」的完整对齐，并把应用收敛为单一模块。

## What Changes

- 把 `entry/src/main/ets/**` 的 ArkUI 源码作为布局与交互的唯一真源：逐页阅读源码解析结构、状态、事件与断点分支，再在仓颉 UI 中等价重建；截图叠图仅作为验收证据，不再作为唯一推断依据。
- 逐页对齐页面效果与操作逻辑：四个一级页（连接、终端、订阅、设置）加二级页（键浏览、值查看/编辑、Stream、诊断、关于），覆盖空态、加载态、错误态、按压反馈、列表惯性/回弹、页面切换与主题切换动效；行为语义必须与 ArkTS 版一致。
- 页面设计遵循「反 AI 味」视觉规范：真实的层级与留白、克制装饰、明确焦点与主次，不堆砌通用卡片/渐变/无意义图标；颜色、圆角、间距、字号、行高、阴影、动效时长全部收敛到统一 token 与共享组件。
- **BREAKING** 模块合并：`cjapp`、`cjapp/core`（`reddy_ui_core`）、`hostkit`（含 `hostkit/core`）的源码并入根 `entry`；`entry` 成为唯一应用模块（仓颉 UI + 宿主层 + UI 核心），`engine` 是唯一保留的外部仓颉模块，`third_party` 完全不动。
- 删除 `entry/src/main/ets` 下不再需要的 ArkTS 页面、服务、视图与跨语言桥接代码；删除前把作为真源的 ArkTS 源码与截图基线归档到文档目录，保证后续仍可追溯。
- 补齐 ArkTS 版「关于」页的构建信息（版本、构建时间、构建标识、目标 API）：由构建期生成资源注入，仓颉侧读取，避免合并后该页信息回退。
- 将原 `hostkit/core` 与 `cjapp/core` 的单测迁入 `entry` 并扩展测试脚本，保证合并后宿主机与 UI 核心断言仍可回归。
- 移除 `cjapp/`、`hostkit/` 两个独立工程目录及其构建入口；根工程只保留一个 HAP 产物。
- 取代并归档在途变更 `cangjie-ui-parity`（其视觉对齐目标并入本变更）。

## Capabilities

### New Capabilities

- `cangjie-ui-visual`: 定义仓颉 UI 与 ArkTS 参考版在视觉与交互上的外部行为契约——以源码为真源的布局映射、各级页面结构、设计 token、动效与滚动手感，以及叠图验收口径。
- `entry-consolidation`: 定义单一应用模块的仓库结构与依赖边界：什么必须并入 `entry`、什么保留为外部模块、哪些代码与目录必须清理，以及合并后仍须满足的可构建/可运行条件。

### Modified Capabilities

- `cangjie-ui-app`: 应用身份由「独立 `cjapp` 仓颉 HAP」改为「根 `entry` 单一应用模块」，功能需求保留，产物与目录约束随合并调整。
- `cangjie-toolchain`: 构建入口由 `cjapp` 独立工程收敛到根 `entry`，单一 HAP 构建；ABI 与发布口径要求保留。
- `interop-bridge`: 移除 ArkTS↔仓颉桥接相关需求（界面不再跨语言），仅保留引擎端口注入与纯逻辑可独立验证的边界语义。

## Impact

- 源码：`cjapp/entry/src/main/cangjie/**`、`cjapp/core/**`、`hostkit/src/**`、`hostkit/core/src/**` 迁入 `entry`（平台代码进 `entry/src/main/cangjie/**`，纯逻辑进 `entry/logic/**`）；`entry/src/main/cangjie/{index,host,*_bridge}.cj` 与 `entry/src/main/ets/**` 按合并结果删除或改写；`entry/src/main/cangjie/types/**` 与 `entry/oh-package.json5` 的 `.so` 依赖随互操作期结束移除；`adapters/**` 先审计端口引用再决定去留。
- 配置：`entry/cjpm.toml`（移除 `reddy_host`/`reddy_ui_core` 路径依赖，合并源码目录）、`entry/src/main/module.json5`（改为仓颉 Ability 与 `MyAbilityStage`）、`entry/build-profile.json5`、根 `build-profile.json5`、`AppScope/app.json5`、资源目录（合并 `cjapp/entry/src/main/resources`）。
- 对照物：`engine` 无需改动；`entry/src/main/ets/**` 在归档后删除；`cjapp/docs/reference/**` 截图基线保留并补充到 `docs/`。
- 构建：根工程一条命令产出单一 HAP；`x86_64` 仅用于模拟器开发验证，发布仍为 `arm64-v8a`。
- 不改变：Redis 协议行为、引擎纯逻辑、持久化格式与安全边界；`third_party/**` 保持原样。
